class_name PlayGames
extends Node
## Online gaming service: sign-in, the player's profile (gamer name and
## picture, for the Profile screen) and the online score leaderboards.
##
## Android: Google Play Games, through the Android singleton of the
## GodotPlayGameServices plugin (addons/GodotPlayGameServices, MIT, v3.4.0).
## iOS: Apple Game Center, through `GameCenterBridge`, which gives the
## GameCenterKit plugin the same calls and signals. On desktop, in tests, or when a
## leaderboard id is missing, everything here quietly does nothing, so the game
## stays fully playable offline and signed out. Sign-in is optional.
##
## Leaderboard ids are set in data/play_games.json once the Play Console game
## services project exists (see docs/release.md), and for Game Center in
## data/game_center.json (docs/release-ios.md §8).

signal auth_changed(signed_in: bool)
## The signed-in player's name or picture arrived (or changed).
signal player_changed

const SINGLETON := "GodotPlayGameServices"
const CONFIG_PATH := "res://data/play_games.json"
## Config key per tier, indexed by Difficulty constant.
const TIER_KEYS: Array[String] = ["score_easy", "score_difficult"]

var signed_in := false
## Leaderboard id per tier ("" = not configured).
var leaderboard_ids: Array[String] = ["", ""]
## Play Games gamer name of the signed-in player ("" until loaded). This is the
## name other players see on the leaderboard.
var player_name := ""
## Play Games profile picture, or null until it has been downloaded (always
## null on Game Center).
var player_picture: Texture2D
## Names used on screen for the service of this build.
var service_name := "Play Games"
var service_full_name := "Google Play Games"
## Where the player changes the name and picture the service shows.
var profile_note := "Google Play Games profile. Change your name and picture in the Play Games app."
## Added after the sign-in offer. Game Center shows its sheet only once per
## launch, so a second tap may do nothing.
var sign_in_hint := ""

## Daily and weekly tournament leaderboard ids ("" = not configured).
## Monthly ids come from the tournament server, one board per month.
var tournament_ids: Dictionary = {"daily": "", "weekly": ""}

const TOURNAMENT_KEYS: Dictionary = {"daily": "tournament_daily", "weekly": "tournament_weekly"}
## Play Games time spans (PlayGamesLeaderboardVariant.TimeSpan). Monthly has
## no span of its own: each month is a fresh board read as ALL_TIME.
const TOURNAMENT_SPANS: Dictionary = {"daily": 0, "weekly": 1, "monthly": 2}
## Seconds between tries of a result that could not be sent.
const TOURNAMENT_RETRY_SECONDS := 30.0

## Winners' hour data per kind: {"top": [{"rank","name","score"}], "mine": {"rank","score"} or {}, "loaded": bool}.
var _results: Dictionary = {}
## Leaderboard id -> kind of a results request in flight.
var _results_for: Dictionary = {}

## The top scores and the player's own score arrived for a tournament.
signal tournament_results_changed(kind: String)

var _plugin: Object
var _tournaments: TournamentService
## Leaderboard id -> [kind, period_id, score] of a tournament submit in flight.
var _t_in_flight: Dictionary = {}
var _progress: Progress
var _save: SaveService
## Leaderboard id -> [tier, score] of a submit waiting for its answer.
var _in_flight: Dictionary = {}
## user:// file the plugin saves the profile picture to.
var _picture_path := ""


## `plugin` is for tests; normally the Android singleton is looked up.
func start(progress: Progress, save: SaveService, plugin: Object = null, config_path: String = CONFIG_PATH) -> void:
	_progress = progress
	_save = save
	if plugin == null:
		var kit := GameCenterBridge.find_kit()
		if kit != null:
			plugin = GameCenterBridge.new(kit)
			config_path = GameCenterBridge.CONFIG_PATH
	if plugin is GameCenterBridge:
		service_name = "Game Center"
		service_full_name = "Game Center"
		profile_note = "Game Center profile. Change your name in Settings > Game Center."
		sign_in_hint = " If nothing opens, sign in under Settings > Game Center."
	_load_config(config_path)
	if plugin == null and Engine.has_singleton(SINGLETON):
		plugin = Engine.get_singleton(SINGLETON)
	_plugin = plugin
	if _plugin == null:
		return
	_plugin.initialize()
	_plugin.userAuthenticated.connect(_on_authenticated)
	_plugin.scoreSubmitted.connect(_on_score_submitted)
	_plugin.currentPlayerLoaded.connect(_on_current_player_loaded)
	if tournaments_supported():
		_plugin.topScoresLoaded.connect(_on_top_scores_loaded)
		_plugin.scoreLoaded.connect(_on_player_score_loaded)
	_plugin.imageStored.connect(_on_image_stored)
	# Play Games v2 signs returning players in silently; this asks for the result.
	# Game Center shows Apple's sign-in sheet or a "Welcome back" banner.
	_plugin.isAuthenticated()


## True when the plugin is present and `tier` has a leaderboard id.
func available(tier: int) -> bool:
	return _plugin != null and tier >= 0 and tier < leaderboard_ids.size() and leaderboard_ids[tier] != ""


## True when Play Games is set up in this build (plugin present and at least
## one leaderboard id configured), so offering sign-in makes sense.
func is_configured() -> bool:
	return _plugin != null and leaderboard_ids.any(func(id: String) -> bool: return id != "")


func sign_in() -> void:
	if _plugin != null:
		_plugin.signIn()


## Opens Google's leaderboard screen for `tier`. Returns false if it cannot.
func show_leaderboard(tier: int) -> bool:
	if not available(tier) or not signed_in:
		return false
	_plugin.showLeaderboard(leaderboard_ids[tier])
	return true


## Sends the score for `tier` if the leaderboard does not have it yet.
## Returns true when a submit was started.
func sync(tier: int) -> bool:
	if not available(tier) or not signed_in or _progress == null:
		return false
	var score := LeaderboardSync.score_to_submit(_progress, tier)
	var id := leaderboard_ids[tier]
	if score < 0 or _in_flight.has(id):
		return false
	_in_flight[id] = [tier, score]
	_plugin.submitScore(id, score)
	return true


## Tournament mode needs the Google Play Games plugin: it is hidden on iOS
## (Game Center), on desktop and anywhere the plugin is missing.
func tournaments_supported() -> bool:
	return _plugin != null and not (_plugin is GameCenterBridge)


## Leaderboard id of a tournament: daily and weekly are ours, monthly comes
## from the server ("" = not available, the card says "Coming soon").
func tournament_board(kind: String) -> String:
	if kind == "monthly":
		return _tournaments.schedule.periods[kind]["leaderboard_id"] if _tournaments != null and _tournaments.schedule.periods.has(kind) else ""
	return str(tournament_ids.get(kind, ""))


## Starts the periodic retry of unsent tournament results.
func bind_tournaments(service: TournamentService) -> void:
	_tournaments = service
	var timer := Timer.new()
	timer.wait_time = TOURNAMENT_RETRY_SECONDS
	timer.timeout.connect(sync_all_tournaments)
	add_child(timer)
	timer.start()


## Opens Google's leaderboard screen for a tournament. False if it cannot.
func show_tournament_leaderboard(kind: String) -> bool:
	var id := tournament_board(kind)
	if not tournaments_supported() or not signed_in or id == "":
		return false
	_plugin.showLeaderboardForTimeSpan(id, TOURNAMENT_SPANS[kind])
	return true


## Sends the period total of `kind` if Play Games does not have it yet. Only
## while the same period is still running: a result of an ended period is
## never sent. Returns true when a submit was started.
func sync_tournament(kind: String) -> bool:
	if _tournaments == null or not tournaments_supported() or not signed_in:
		return false
	var id := tournament_board(kind)
	var state := _tournaments.state
	var period := state.period_id(kind)
	var score := state.score_to_submit(kind)
	if id == "" or score < 0 or _t_in_flight.has(id) or not _tournaments.accepting(kind, period):
		return false
	_t_in_flight[id] = [kind, period, score]
	_plugin.submitScore(id, score)
	return true


## What was last loaded for the winners' hour of `kind`.
func tournament_results(kind: String) -> Dictionary:
	return _results.get(kind, {"top": [], "mine": {}, "loaded": false})


## Asks Play Games for the top 3 and the player's own rank on the tournament's
## board, with the same time span the leaderboard screen uses (DAILY, WEEKLY,
## or ALL_TIME for the monthly board). False if it cannot ask.
func load_tournament_results(kind: String) -> bool:
	var id := tournament_board(kind)
	if not tournaments_supported() or not signed_in or id == "":
		return false
	_results_for[id] = kind
	var span: int = TOURNAMENT_SPANS[kind]
	_plugin.loadTopScores(id, span, 0, 3, true)
	_plugin.loadPlayerScore(id, span, 0)
	return true


func _on_top_scores_loaded(leaderboard_id: String, json: String) -> void:
	if not _results_for.has(leaderboard_id):
		return
	var kind: String = _results_for[leaderboard_id]
	var data: Variant = JSON.parse_string(json)
	var top: Array[Dictionary] = []
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("scores")) == TYPE_ARRAY:
		for raw in data["scores"]:
			if typeof(raw) == TYPE_DICTIONARY and top.size() < 3:
				top.append({"rank": int(raw.get("rank", top.size() + 1)),
					"name": str(raw.get("scoreHolderDisplayName", "Player")), "score": int(raw.get("rawScore", 0))})
	var entry := tournament_results(kind).duplicate()
	entry["top"] = top
	entry["loaded"] = true
	_results[kind] = entry
	tournament_results_changed.emit(kind)


func _on_player_score_loaded(leaderboard_id: String, json: String) -> void:
	if not _results_for.has(leaderboard_id):
		return
	var kind: String = _results_for[leaderboard_id]
	var data: Variant = JSON.parse_string(json)
	var mine := {}
	if typeof(data) == TYPE_DICTIONARY and int(data.get("rank", 0)) > 0:
		mine = {"rank": int(data["rank"]), "score": int(data.get("rawScore", 0))}
	var entry := tournament_results(kind).duplicate()
	entry["mine"] = mine
	_results[kind] = entry
	tournament_results_changed.emit(kind)


func sync_all_tournaments() -> void:
	for kind in TournamentSchedule.KINDS:
		sync_tournament(kind)


func _on_authenticated(is_authenticated: bool) -> void:
	signed_in = is_authenticated
	auth_changed.emit(signed_in)
	if signed_in:
		# Name and picture of the gamer profile; the plugin downloads the picture
		# through Google's ImageManager into the app's private files.
		_plugin.loadCurrentPlayer(false)
	if signed_in and _progress != null:
		sync(_progress.difficulty)


## `json` is the plugin's player record: displayName, hiResImageUri /
## iconImageUri (already user:// file paths), hasHiResImage, ...
func _on_current_player_loaded(json: String) -> void:
	var data: Variant = JSON.parse_string(json)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("PlayGames: current player record is not a JSON object")
		return
	player_name = str(data.get("displayName", "")).strip_edges()
	var key := "hiResImageUri" if bool(data.get("hasHiResImage", false)) else "iconImageUri"
	var path := str(data.get(key, ""))
	_picture_path = path if path.begins_with("user://") else ""
	# A picture saved on an earlier launch can be shown right away.
	_load_picture()
	player_changed.emit()


func _on_image_stored(file_path: String) -> void:
	if file_path != "" and file_path == _picture_path:
		_load_picture()
		player_changed.emit()


func _load_picture() -> void:
	if _picture_path == "" or not FileAccess.file_exists(_picture_path):
		return
	var image := Image.load_from_file(_picture_path)
	if image == null or image.is_empty():
		push_warning("PlayGames: could not read the profile picture")
		return
	player_picture = ImageTexture.create_from_image(image)


func _on_score_submitted(is_submitted: bool, leaderboard_id: String) -> void:
	if _t_in_flight.has(leaderboard_id):
		var sent: Array = _t_in_flight[leaderboard_id]
		_t_in_flight.erase(leaderboard_id)
		if is_submitted and _tournaments != null:
			_tournaments.state.mark_sent(sent[0], sent[1], sent[2])  # ignored if the period moved on
		return
	if not _in_flight.has(leaderboard_id):
		return
	var entry: Array = _in_flight[leaderboard_id]
	_in_flight.erase(leaderboard_id)
	if not is_submitted or _progress == null:
		return  # retried on the next sync
	LeaderboardSync.mark_submitted(_progress, entry[0], entry[1])
	if _save != null:
		_save.save_data()


func _load_config(path: String) -> void:
	leaderboard_ids = ["", ""]
	tournament_ids = {"daily": "", "weekly": ""}
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("%s is not a JSON object" % path)
		return
	var boards: Variant = data.get("leaderboards", {})
	if typeof(boards) != TYPE_DICTIONARY:
		return
	for tier in TIER_KEYS.size():
		leaderboard_ids[tier] = str(boards.get(TIER_KEYS[tier], "")).strip_edges()
	for kind in TOURNAMENT_KEYS:
		tournament_ids[kind] = str(boards.get(TOURNAMENT_KEYS[kind], "")).strip_edges()
