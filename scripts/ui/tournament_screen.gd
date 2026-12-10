class_name TournamentScreen
extends Control
## Tournament home: three cards (Daily, Weekly, Monthly) with time left (from
## server time), the player's period score, Play and Leaderboard. Internet is
## required: without it the screen says so and offers Normal mode.
## Presentation only; rules live in TournamentService / TournamentState.

signal back_requested
signal play_requested(kind: String)

const RETRY_SECONDS := 5.0
const COMING_SOON := "Coming soon"
const NEEDS_INTERNET := "Tournament needs internet"

var status_label: Label
var offline_box: Control
var cards_box: Control
var sign_in_button: Button
## kind -> {"card", "time", "score", "play", "board"}
var cards: Dictionary = {}

var _service: TournamentService
var _play_games: PlayGames
var _retry := 0.0
var _tick := 0.0
## kind -> seconds since results were last requested.
var _results_age: Dictionary = {}

const RESULTS_REFRESH_SECONDS := 60.0
const WINNERS_HOUR := "Winners' hour"


func setup(service: TournamentService, play_games: PlayGames) -> void:
	_service = service
	_play_games = play_games
	_build()
	service.refreshed.connect(func(_ok: bool) -> void: _refresh())
	play_games.auth_changed.connect(func(_s: bool) -> void:
		_results_age.clear()
		_refresh())
	play_games.tournament_results_changed.connect(func(_k: String) -> void: _refresh())
	_refresh()
	service.fetch()


func _process(delta: float) -> void:
	if _service == null:
		return
	# Time left follows server time; retry while there is no connection.
	_refresh_times()
	# Phases flip by server time, so look again once a second.
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		_refresh()
	if _service.gate() != TournamentService.GATE_OK:
		_retry += delta
		if _retry >= RETRY_SECONDS:
			_retry = 0.0
			_service.fetch()


func _build() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	var back := IconButton.new("back", 52)
	back.pressed.connect(func() -> void: back_requested.emit())
	bar.add_child(back)
	var title := Label.new()
	title.text = "Tournament"
	title.theme_type_variation = "Heading"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(title)
	root.add_child(bar)

	status_label = Label.new()
	status_label.theme_type_variation = "Caption"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status_label)

	offline_box = VBoxContainer.new()
	offline_box.add_theme_constant_override("separation", 10)
	var offline_text := Label.new()
	offline_text.text = NEEDS_INTERNET
	offline_text.theme_type_variation = "Subheading"
	offline_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	offline_box.add_child(offline_text)
	var normal := _button("Play Normal mode", true)
	normal.pressed.connect(func() -> void: back_requested.emit())
	offline_box.add_child(normal)
	var retry := _button("Try again", false)
	retry.pressed.connect(func() -> void: _service.fetch())
	offline_box.add_child(retry)
	root.add_child(offline_box)

	sign_in_button = _button("Sign in with %s to play" % _play_games.service_name, true)
	sign_in_button.pressed.connect(func() -> void: _play_games.sign_in())
	root.add_child(sign_in_button)

	cards_box = VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 12)
	cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cards_box)
	for kind in TournamentSchedule.KINDS:
		cards_box.add_child(_card(kind))


func _card(kind: String) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var name_label := Label.new()
	name_label.text = TournamentSchedule.KIND_TITLES[kind]
	name_label.theme_type_variation = "Subheading"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var time := Label.new()
	time.theme_type_variation = "Caption"
	head.add_child(time)
	var score := Label.new()
	score.theme_type_variation = "Muted"
	box.add_child(score)
	var winners := Label.new()
	winners.theme_type_variation = "Muted"
	winners.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	winners.visible = false
	box.add_child(winners)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var play := _button("Play", true)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func() -> void: play_requested.emit(kind))
	row.add_child(play)
	var board := _button("Leaderboard", false)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.pressed.connect(func() -> void: _play_games.show_tournament_leaderboard(kind))
	row.add_child(board)
	cards[kind] = {"card": card, "name": name_label, "time": time, "score": score, "winners": winners, "play": play, "board": board}
	return card


func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "PrimaryButton" if primary else ""
	b.custom_minimum_size = Vector2(0, 56)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _refresh() -> void:
	var loaded := _service.schedule.is_loaded()
	var online := _service.gate() == TournamentService.GATE_OK
	offline_box.visible = not loaded
	cards_box.visible = loaded
	sign_in_button.visible = loaded and not _play_games.signed_in
	status_label.text = "" if online else ("Reconnecting..." if loaded else "")
	for kind in TournamentSchedule.KINDS:
		var c: Dictionary = cards[kind]
		var board := _play_games.tournament_board(kind)
		var coming := loaded and board == ""
		var playable := loaded and online and not coming and _play_games.signed_in
		var results := loaded and _service.phase(kind) == TournamentSchedule.PHASE_RESULTS
		c["score"].visible = not results
		c["winners"].visible = results
		c["score"].text = COMING_SOON if coming else "Your score: %d" % (_service.state.total(kind) if loaded else 0)
		if results:
			c["winners"].text = _winners_text(kind, coming)
			_request_results(kind)
		c["play"].disabled = not playable or results
		c["board"].disabled = coming or not _play_games.signed_in
	_refresh_times()


func _refresh_times() -> void:
	for kind in TournamentSchedule.KINDS:
		var t: Label = cards[kind]["time"]
		if not _service.schedule.is_loaded():
			t.text = ""
		elif _service.phase(kind) == TournamentSchedule.PHASE_RESULTS:
			t.text = "%s  -  next round in %s" % [WINNERS_HOUR, TournamentSchedule.format_left(_service.time_left(kind))]
		else:
			t.text = TournamentSchedule.format_left(_service.time_left(kind)) + " left"


## Top 3 and the player's own rank for the winners' hour, from Play Games.
func _winners_text(kind: String, coming: bool) -> String:
	if coming:
		return COMING_SOON
	if not _play_games.signed_in:
		return "Sign in to see the winners."
	var r := _play_games.tournament_results(kind)
	if not r["loaded"]:
		return "Loading the winners..."
	var lines: Array[String] = []
	var medals := ["1st", "2nd", "3rd"]
	for i in r["top"].size():
		var e: Dictionary = r["top"][i]
		lines.append("%s  %s  -  %d" % [medals[i], e["name"], e["score"]])
	if lines.is_empty():
		lines.append("No scores this round.")
	lines.append("You: rank %d  -  %d" % [r["mine"]["rank"], r["mine"]["score"]] if not r["mine"].is_empty() else "You: no score this round")
	return "\n".join(lines)


## Asks Play Games for the winners now, then at most once a minute.
func _request_results(kind: String) -> void:
	var age: float = _results_age.get(kind, RESULTS_REFRESH_SECONDS)
	_results_age[kind] = age + 1.0 if age < RESULTS_REFRESH_SECONDS else 0.0
	if age >= RESULTS_REFRESH_SECONDS:
		_play_games.load_tournament_results(kind)
