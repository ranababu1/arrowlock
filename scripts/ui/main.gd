extends Control
## Root: owns the services and switches between the level-select and game
## screens. Presentation only.

## Pack folder for each tier, indexed by Difficulty constant.
const PACK_DIRS: Array[String] = ["res://data/packs", "res://data/packs_hard"]
const MIN_MARGIN := 16.0
const FADE_SECONDS := 0.2

var _repo := PuzzleRepository.new()  ## the tier on screen (one of _repos)
var _repos: Array[PuzzleRepository] = []
var _save := SaveService.new()
var _host: MarginContainer
var _current: Control
var _last_index := -1
## The tournament being played ("" in Normal mode).
var _tournament_kind := ""
var _audio := AudioManager.new()
var _backdrop: Backdrop
var _play_games := PlayGames.new()
var _ads := Ads.new()
var _tournaments := TournamentService.new()


func _ready() -> void:
	theme = AppTheme.build()
	_backdrop = Backdrop.new()
	add_child(_backdrop)
	# Android back goes to the menu from a level instead of quitting the app.
	get_tree().set_auto_accept_quit(false)
	_save.load_data()
	add_child(_audio)
	_audio.apply_progress(_save.progress)
	_audio.start_music()
	add_child(_play_games)
	_play_games.start(_save.progress, _save)
	add_child(_ads)
	_ads.start()
	# Tournament mode exists only where Play Games does (Android).
	if _play_games.tournaments_supported():
		add_child(_tournaments)
		_tournaments.start()
		_play_games.bind_tournaments(_tournaments)
	# Every button, present and future, gets the click sound.
	get_tree().node_added.connect(_on_node_added)
	_host = MarginContainer.new()
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_host)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	for tier in Difficulty.COUNT:
		var repo := PuzzleRepository.new()
		if not repo.load_dir(PACK_DIRS[tier], Difficulty.HARD_ID_BASE if tier == Difficulty.DIFFICULT else 0):
			push_error("Level load failed (%s): %s" % [Difficulty.name_of(tier), "; ".join(repo.errors)])
		_repos.append(repo)
		_save.progress.cap_leaderboard_sent(tier, repo.levels.size())
	if _repos[Difficulty.EASY].levels.is_empty():
		_repo = _repos[Difficulty.EASY]
	else:
		_select_tier(_save.progress.difficulty)
	if _repo.levels.is_empty():
		var message := Label.new()
		message.text = "No playable levels found."
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_host.add_child(message)
		return
	_show_select()


## Keeps content clear of notches and system bars. On desktop the safe area is
## the whole screen, so the margins fall back to MIN_MARGIN.
func _apply_safe_area() -> void:
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	# Notches and system bars exist only on phones and tablets. On a desktop with
	# several monitors the safe area can sit on another monitor, which would push
	# the content off the window.
	if not OS.has_feature("mobile") or safe.size.x <= 0 or safe.size.y <= 0:
		safe = Rect2i(Vector2i.ZERO, Vector2i(screen))
	var view := get_viewport_rect().size
	var ratio := Vector2(view.x / maxf(screen.x, 1.0), view.y / maxf(screen.y, 1.0))
	var left := maxf(MIN_MARGIN, safe.position.x * ratio.x)
	var top := maxf(MIN_MARGIN, safe.position.y * ratio.y)
	var right := maxf(MIN_MARGIN, (screen.x - safe.end.x) * ratio.x)
	var bottom := maxf(MIN_MARGIN, (screen.y - safe.end.y) * ratio.y)
	_host.add_theme_constant_override("margin_left", roundi(left))
	_host.add_theme_constant_override("margin_top", roundi(top))
	_host.add_theme_constant_override("margin_right", roundi(right))
	_host.add_theme_constant_override("margin_bottom", roundi(bottom))


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func() -> void: _audio.play("click"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _current is GameScreen and _tournament_kind != "":
			_show_tournament()
		elif _current is TournamentScreen:
			_show_select()
		elif _current is GameScreen or _current is SettingsScreen or _current is ProfileScreen:
			_show_select()
		else:
			get_tree().quit()


func _swap(screen: Control) -> void:
	if _current != null:
		_host.remove_child(_current)
		_current.queue_free()
	_current = screen
	# Decorative arrows would look like puzzle arrows behind the board, so they
	# only drift on menu screens.
	_backdrop.show_arrows = not (screen is GameScreen)
	_host.add_child(screen)
	screen.modulate.a = 0.0
	screen.create_tween().tween_property(screen, "modulate:a", 1.0, FADE_SECONDS)


## Points the menus at one tier's pack; falls back to Easy if that pack is missing.
func _select_tier(tier: int) -> void:
	if _repos[tier].levels.is_empty():
		tier = Difficulty.EASY
	_save.progress.difficulty = tier
	_repo = _repos[tier]


func _show_select() -> void:
	_tournament_kind = ""
	var select := LevelSelect.new()
	select.tournament_enabled = _play_games.tournaments_supported()
	_swap(select)
	select.tournament_requested.connect(_show_tournament)
	select.setup(_repo, _save.progress, _last_index if _last_index >= 0 else _first_uncleared_index())
	select.level_chosen.connect(_start_level)
	select.settings_requested.connect(_show_settings)
	select.profile_requested.connect(_show_profile)
	# Back on the menu after a level: post a new score if there is one.
	_play_games.sync(_save.progress.difficulty)


func _show_profile() -> void:
	var profile := ProfileScreen.new()
	_swap(profile)
	profile.setup(_save.progress, _play_games, _repo.levels.size(), _save)
	profile.back_requested.connect(_show_select)


func _show_settings() -> void:
	var settings := SettingsScreen.new()
	_swap(settings)
	settings.setup(_save.progress, _save, _audio)
	settings.back_requested.connect(_show_select)
	# Settings has already switched the mode; point the menus at its pack.
	settings.difficulty_switched.connect(func(_tier: int) -> void:
		_select_tier(_save.progress.difficulty)
		_last_index = -1)


## First level the player has not cleared yet (the last level if all are done).
func _first_uncleared_index() -> int:
	for i in _repo.levels.size():
		if not _save.progress.is_cleared(_repo.levels[i]["id"]):
			return i
	return _repo.levels.size() - 1


func _start_level(index: int) -> void:
	_last_index = index
	var screen := GameScreen.new()
	_swap(screen)
	screen.setup(_repo.levels, index, _save.progress, _save, _audio, _ads)
	screen.menu_requested.connect(_show_select)
	screen.next_requested.connect(_start_level)


func _show_tournament() -> void:
	_tournament_kind = ""
	var screen := TournamentScreen.new()
	_swap(screen)
	screen.setup(_tournaments, _play_games)
	screen.back_requested.connect(_show_select)
	screen.play_requested.connect(func(kind: String) -> void:
		_start_tournament_level(kind, _tournaments.state.next_index(kind) - 1))
	# Back on the tournament screen: send any total Play Games does not have.
	_play_games.sync_all_tournaments()


## `index` is 0-based into the tournament's level list. The period is checked
## before every level: with no fresh answer from the server the level does not
## start and the tournament screen asks for a connection.
func _start_tournament_level(kind: String, index: int) -> void:
	if _tournaments.gate() != TournamentService.GATE_OK:
		_show_tournament()
		return
	var session := TournamentSession.new(_tournaments, kind)
	if session.levels.is_empty() or not session.is_current():
		_show_tournament()
		return
	_tournament_kind = kind
	var screen := GameScreen.new()
	_swap(screen)
	screen.setup(session.levels, clampi(index, 0, session.levels.size() - 1), _save.progress, _save, _audio, _ads, session)
	screen.menu_requested.connect(_show_tournament)
	screen.next_requested.connect(func(next: int) -> void: _start_tournament_level(kind, next))
	screen.tournament_cleared.connect(func(cleared: String) -> void: _play_games.sync_tournament(cleared))
