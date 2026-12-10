class_name GameScreen
extends Control
## One level in play: HUD, board, helpers and the win / game-over panels.
## Rules live in GameController and Progress; this class only presents them.

signal menu_requested
signal next_requested(index: int)
## A tournament level was cleared and counted (the total may be sent).
signal tournament_cleared(kind: String)

const LOW_MOVES_RATIO := 0.25
const MID_MOVES_RATIO := 0.5
const OVERLAY_FADE_SECONDS := 0.2
const STAR_START_DELAY := 0.6
const STAR_STEP := 0.3
## A longer frame (app paused, debugger) never eats more than this much clock.
const MAX_TICK_SECONDS := 0.25
const LOW_TIME_RATIO := 0.3
const DEAD_END_NOTE := "No way out from here. Undo or retry."
const WRONG_COLOR_NOTE := "Wrong colour. Tap the colour marked NEXT."
const FLIP_HINT_NOTE := "Tap the highlighted arrow when it points to free space"

var controller := GameController.new()
var board_view: BoardView
## The colour order of this attempt (hidden on levels without one).
var color_strip: ColorSequenceView

var _levels: Array[Dictionary]
var _index: int
var _progress: Progress
var _save: SaveService
var _audio: AudioManager  ## optional; null in tests that do not need sound
var _ads: Ads  ## optional; null in tests and anywhere without ads
var _session: TournamentSession  ## null in Normal mode
var _reconnect_timer: Timer

var _title: Label
var _world_caption: Label
var _coins: Label
var _moves: Label
var _arrows: Label
var _moves_bar: ProgressPill
var _time_box: VBoxContainer
var _time_label: Label
var _time_bar: ProgressPill
var _note: Label
var _coach: PanelContainer
var _coach_label: Label
var _undo_button: ActionButton
var _hint_button: ActionButton
var _overlay: Control
var _overlay_title: Label
var _overlay_stars: StarRow
var _overlay_detail: Label
var _overlay_primary: Button
var _overlay_extra: Button
var _overlay_secondary: Button
var _confetti: Confetti
var _overlay_kind := ""


## Call after adding to the tree.
## `session` makes it a tournament round: `levels` and `index` come from it.
func setup(levels: Array[Dictionary], index: int, progress: Progress, save: SaveService, audio: AudioManager = null, ads: Ads = null, session: TournamentSession = null) -> void:
	_audio = audio
	_ads = ads
	_session = session
	_levels = session.levels if session != null else levels
	_index = index
	_progress = progress
	_save = save
	_build()
	_load_level()


## The tutorial tip currently on screen ("" when none).
func coach_text() -> String:
	return _coach_label.text if _coach.visible else ""


## The one-line note under the board (costs, hints, dead ends).
func note_text() -> String:
	return _note.text


func overlay_kind() -> String:
	return _overlay_kind


## Advances the countdown (if the level has one) and redraws the clock. Called
## every frame; tests call it directly.
func advance_time(delta: float) -> void:
	if _overlay_kind == "":
		controller.tick(minf(delta, MAX_TICK_SECONDS))
	_refresh_time()


## The clock line currently shown ("" when the level has no clock).
func time_text() -> String:
	return _time_label.text if _time_box.visible else ""


func _process(delta: float) -> void:
	advance_time(delta)


func tap_cell(cell: Vector2i) -> void:
	if _overlay_kind != "":
		return
	board_view.clear_hint()
	_note.text = ""
	controller.tap(cell)
	_refresh()


func use_undo() -> void:
	if not controller.can_undo():
		return
	if not _progress.spend(Economy.PRICE_UNDO):
		_note.text = "Undo costs %d coins" % Economy.PRICE_UNDO
		return
	board_view.clear_hint()
	controller.undo()
	_save.save_data()
	_refresh()


func use_hint() -> void:
	var id := controller.hint()
	if id == -1:
		# Only turners can paint a board into a corner; say so, free of charge.
		if controller.state == GameController.State.PLAYING and not controller.board.is_empty():
			_note.text = DEAD_END_NOTE
		return
	if not _progress.spend(Economy.PRICE_HINT):
		_note.text = "Hint costs %d coins" % Economy.PRICE_HINT
		return
	controller.refill_clock()
	board_view.show_hint(id)
	_sfx("hint")
	_note.text = FLIP_HINT_NOTE if controller.board.is_flipper(id) else "Tap the highlighted arrow"
	_save.save_data()
	_refresh()


func use_extra_moves() -> void:
	if controller.state != GameController.State.LOST or controller.lost_by_time or controller.extra_moves_granted > 0:
		return
	if not _progress.spend(Economy.PRICE_EXTRA_MOVES):
		_note.text = "Extra moves cost %d coins" % Economy.PRICE_EXTRA_MOVES
		return
	controller.grant_extra_moves(Economy.EXTRA_MOVES)
	_sfx("coin")
	_save.save_data()
	_hide_overlay()
	_refresh()


func restart() -> void:
	controller.restart()
	board_view.clear_animations()
	_hide_overlay()
	_note.text = ""
	_refresh()


func press_next() -> void:
	if _session != null and _session_gate() != TournamentService.GATE_OK:
		_session.service.fetch()
		return
	var next := _next_index()
	if next == -1:
		menu_requested.emit()
	else:
		next_requested.emit(next)


## Index of the next playable level, or -1 if there is none (end of the pack
## or the next world is still locked).
func _next_index() -> int:
	if _session != null:
		var next_one := _session.next_index(_index + 1)  # 1-based, -1 for none
		return next_one - 1 if next_one != -1 else -1
	var next := _index + 1
	if next < _levels.size() and _progress.is_level_unlocked(_levels[next]["id"]):
		return next
	return -1


func _build() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	add_child(root)
	root.add_child(_top_bar())
	root.add_child(_moves_card())

	_note = Label.new()
	_note.theme_type_variation = "Caption"
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.custom_minimum_size = Vector2(0, 20)
	root.add_child(_note)

	color_strip = ColorSequenceView.new()
	root.add_child(color_strip)

	_coach = PanelContainer.new()
	_coach.theme_type_variation = "Card"
	_coach.visible = false
	var coach_row := HBoxContainer.new()
	coach_row.add_theme_constant_override("separation", 12)
	_coach.add_child(coach_row)
	var bulb := GlyphView.new("bulb", Palette.GOLD, 28)
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coach_row.add_child(bulb)
	_coach_label = Label.new()
	_coach_label.theme_type_variation = "Muted"
	_coach_label.add_theme_color_override("font_color", Palette.TEXT)
	_coach_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_row.add_child(_coach_label)
	root.add_child(_coach)

	var board_card := PanelContainer.new()
	board_card.theme_type_variation = "Card"
	board_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(board_card)
	board_view = BoardView.new()
	board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_view.cell_tapped.connect(tap_cell)
	board_card.add_child(board_view)

	var helpers := HBoxContainer.new()
	helpers.add_theme_constant_override("separation", 10)
	root.add_child(helpers)
	_undo_button = ActionButton.new("undo", "Undo", Economy.PRICE_UNDO)
	_undo_button.pressed.connect(use_undo)
	helpers.add_child(_undo_button)
	_hint_button = ActionButton.new("bulb", "Hint", Economy.PRICE_HINT)
	_hint_button.pressed.connect(use_hint)
	helpers.add_child(_hint_button)
	var restart_button := ActionButton.new("restart", "Restart")
	restart_button.pressed.connect(restart)
	helpers.add_child(restart_button)
	_build_overlay()


func _top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	var back := IconButton.new("back", 52)
	back.pressed.connect(func() -> void: menu_requested.emit())
	bar.add_child(back)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_theme_constant_override("separation", 0)
	bar.add_child(names)
	_title = Label.new()
	_title.theme_type_variation = "Subheading"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(_title)
	_world_caption = Label.new()
	_world_caption.theme_type_variation = "Caption"
	_world_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(_world_caption)
	var chip := PanelContainer.new()
	chip.theme_type_variation = "Card"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 6)
	chip.add_child(chip_row)
	var coin := GlyphView.new("coin", Palette.GOLD, 22)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_row.add_child(coin)
	_coins = Label.new()
	_coins.theme_type_variation = "Subheading"
	chip_row.add_child(_coins)
	bar.add_child(chip)
	return bar


func _moves_card() -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", -4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var moves_caption := Label.new()
	moves_caption.text = "MOVES LEFT"
	moves_caption.theme_type_variation = "Caption"
	left.add_child(moves_caption)
	_moves = Label.new()
	_moves.theme_type_variation = "Heading"
	_moves.add_theme_font_size_override("font_size", 52)
	left.add_child(_moves)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", -4)
	row.add_child(right)
	var arrows_caption := Label.new()
	arrows_caption.text = "ARROWS"
	arrows_caption.theme_type_variation = "Caption"
	arrows_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(arrows_caption)
	_arrows = Label.new()
	_arrows.theme_type_variation = "Heading"
	_arrows.add_theme_font_size_override("font_size", 52)
	_arrows.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_arrows)
	_moves_bar = ProgressPill.new(10)
	box.add_child(_moves_bar)
	_time_box = VBoxContainer.new()
	_time_box.add_theme_constant_override("separation", 4)
	_time_box.visible = false
	box.add_child(_time_box)
	_time_label = Label.new()
	_time_label.theme_type_variation = "Caption"
	_time_box.add_child(_time_label)
	_time_bar = ProgressPill.new(10)
	_time_box.add_child(_time_bar)
	return card


func _build_overlay() -> void:
	# A full-screen dimmer absorbs taps so the board cannot be played behind a panel.
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	_confetti = Confetti.new()
	_overlay.add_child(_confetti)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	pad.add_child(box)
	_overlay_title = Label.new()
	_overlay_title.theme_type_variation = "Heading"
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	_overlay_stars = StarRow.new()
	_overlay_stars.custom_minimum_size = Vector2(0, 76)
	box.add_child(_overlay_stars)
	_overlay_detail = Label.new()
	_overlay_detail.theme_type_variation = "Muted"
	_overlay_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_detail.add_theme_font_size_override("font_size", 19)
	box.add_child(_overlay_detail)
	_overlay_primary = _panel_button(box)
	_overlay_extra = _panel_button(box)
	_overlay_secondary = _panel_button(box)


func _panel_button(parent: Control) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 60)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _load_level() -> void:
	var level: Dictionary = _levels[_index]
	controller = GameController.new()
	controller.completed.connect(_on_completed)
	controller.lost.connect(_on_lost)
	controller.arrow_removed.connect(func(_id: int, _info: Dictionary) -> void: _sfx("tap_clear"))
	controller.move_blocked.connect(func(_id: int, _blocker: int) -> void:
		_sfx("tap_blocked")
		Haptics.buzz(_progress, Haptics.BLOCKED_MS))
	controller.rng.randomize()
	controller.wrong_color.connect(func(_id: int) -> void:
		_sfx("tap_blocked")
		_note.text = WRONG_COLOR_NOTE
		Haptics.buzz(_progress, Haptics.BLOCKED_MS))
	var fixed_order: Array[int] = []
	fixed_order.assign(level.get("color_order", []))
	controller.fixed_color_order = fixed_order
	var countdown: float = level["countdown"] if _session != null else Difficulty.countdown_for(level["id"])
	var flip_period: float = level["flip_period"] if _session != null else Difficulty.flip_period_for(level["id"])
	if not controller.start(level["board"], level["moves_limit"], countdown, flip_period, int(level.get("colors", 0))):
		_note.text = "This level is misconfigured."
		return
	board_view.bind(controller)
	color_strip.bind(controller)
	var world := Progress.world_of(level["id"])
	_title.text = "%d  %s" % [Difficulty.local_id(level["id"]), level["name"]]
	var tier_prefix := "DIFFICULT  " if Difficulty.of_level(level["id"]) == Difficulty.DIFFICULT else ""
	_world_caption.text = "%sWORLD %d  %s" % [tier_prefix, world + 1, Palette.world_name(world).to_upper()]
	if _session != null:
		_world_caption.text = "%s TOURNAMENT  -  LEVEL %d OF %d" % [_session.kind.to_upper(), level["id"], _levels.size()]
	_world_caption.add_theme_color_override("font_color", Palette.world_color(world).lightened(0.4))
	_hide_overlay()
	_refresh()


func _refresh() -> void:
	var left := maxi(0, controller.moves_left())
	_moves.text = str(left)
	_arrows.text = str(controller.board.remaining_count())
	_coins.text = str(_progress.coins)
	var ratio := float(left) / maxf(1.0, controller.moves_limit)
	_moves_bar.ratio = ratio
	var tint := Palette.MINT
	if ratio <= LOW_MOVES_RATIO:
		tint = Palette.RED
	elif ratio <= MID_MOVES_RATIO:
		tint = Palette.GOLD
	_moves_bar.color = tint
	_moves.add_theme_color_override("font_color", tint if ratio <= LOW_MOVES_RATIO else Palette.TEXT)
	_undo_button.disabled = not controller.can_undo() or not _progress.can_afford(Economy.PRICE_UNDO)
	_hint_button.disabled = controller.state != GameController.State.PLAYING \
		or not _progress.can_afford(Economy.PRICE_HINT)
	_update_coach()
	_refresh_time()
	board_view.queue_redraw()
	color_strip.queue_redraw()


func _refresh_time() -> void:
	_time_box.visible = controller.has_clock()
	if not controller.has_clock():
		return
	var tint := Palette.CYAN
	if controller.lost_by_time:
		_time_bar.ratio = 0.0
		_time_label.text = "TIME  -  0.0 s"
		tint = Palette.RED
	elif not controller.clock_running():
		_time_bar.ratio = 1.0
		_time_label.text = "TIME  -  %d s per tap, starts on your first tap" % roundi(controller.countdown)
	else:
		var ratio := controller.time_left / controller.countdown
		_time_bar.ratio = ratio
		_time_label.text = "TIME  -  %.1f s" % controller.time_left
		tint = Palette.RED if ratio <= LOW_TIME_RATIO else (Palette.GOLD if ratio <= 0.6 else Palette.MINT)
	_time_bar.color = tint


## Shows the first-levels tutorial tip and points at an arrow when it has one.
func _update_coach() -> void:
	var step := {}
	if not controller.is_over():
		step = Tutorial.step_for(_levels[_index]["id"], controller.board, controller.moves_used, _progress.tips_enabled and _session == null)
	_coach.visible = not step.is_empty()
	if step.is_empty():
		board_view.set_coach(-1, "", -1)
		return
	_coach_label.text = step["text"]
	board_view.set_coach(step["target"], step["kind"], step["blocker"])


func _hide_overlay() -> void:
	_overlay_kind = ""
	_overlay.visible = false


func _show_overlay(kind: String) -> void:
	_overlay_kind = kind
	_overlay.modulate.a = 0.0
	_overlay.visible = true
	_overlay.create_tween().tween_property(_overlay, "modulate:a", 1.0, OVERLAY_FADE_SECONDS)


func _on_completed(moves: int) -> void:
	if _session != null:
		_on_tournament_completed(moves)
		return
	var level: Dictionary = _levels[_index]
	var result := _progress.record_result(
		level["id"], level["board"].remaining_count(), level["moves_limit"], moves, controller.wasted_taps,
		controller.elapsed, controller.wrong_moves)
	var detail := "%d moves  -  %d wasted  -  %s" % [moves, controller.wasted_taps, format_seconds(controller.elapsed)]
	var stars := 0
	var coins_earned := 0
	if not result.is_empty():
		stars = result["stars"]
		coins_earned = result["coins_earned"]
		detail += "\n%d points" % result["points"]
		detail += _score_note(level["board"].remaining_count())
		if result["new_best"] and not result["first_clear"]:
			detail += "  -  new best!"
		elif not result["new_best"]:
			detail += "  (best %d)" % result["best_points"]
		detail += "\n+%d coins" % coins_earned
		if result["world_bonus"] > 0:
			detail += "  (includes world bonus)"
		for badge in result["new_badges"]:
			detail += "\nNew badge: %s" % Progress.badge_title(badge)
	if not _save.save_data():
		detail += "\nProgress could not be saved"
	_overlay_title.text = "Level cleared!"
	_overlay_stars.visible = true
	_overlay_stars.animate_to(stars, STAR_START_DELAY, STAR_STEP)
	_overlay_detail.text = detail
	_set_button(_overlay_primary, "Next" if _next_index() != -1 else "Menu", _after_ad(press_next), true)
	_set_button(_overlay_extra, "Replay", _after_ad(restart))
	_set_button(_overlay_secondary, "Menu", _after_ad(func() -> void: menu_requested.emit()))
	_show_overlay("won")
	_confetti.burst()
	Haptics.buzz(_progress, Haptics.WIN_MS)
	_play_win_sounds(stars, coins_earned)
	_refresh()


func _on_lost(wasted: int) -> void:
	var timed_out := controller.lost_by_time
	_overlay_title.text = "Time's up" if timed_out else "Out of moves"
	_overlay_stars.visible = false
	_overlay_detail.text = "%d arrows left  -  %d wasted taps" % [controller.board.remaining_count(), wasted]
	if timed_out:
		_overlay_detail.text = "No tap for %d seconds
" % roundi(controller.countdown) + _overlay_detail.text
	_set_button(_overlay_primary, "Retry", _after_ad(restart), true)
	var can_continue := controller.extra_moves_granted == 0 and not timed_out
	_set_button(_overlay_extra, "+%d moves  (%d coins)" % [Economy.EXTRA_MOVES, Economy.PRICE_EXTRA_MOVES], use_extra_moves)
	_overlay_extra.visible = can_continue
	_overlay_extra.disabled = not _progress.can_afford(Economy.PRICE_EXTRA_MOVES)
	_set_button(_overlay_secondary, "Menu", _after_ad(func() -> void: menu_requested.emit()))
	_show_overlay("lost")
	_sfx("lose")
	Haptics.buzz(_progress, Haptics.LOSE_MS)
	_refresh()


## "ok" when the next tournament level may start, else why not: no answer from
## the server yet, stale data, or this period is over.
func _session_gate() -> String:
	if not _session.is_current():
		return "ended"
	return _session.service.gate()


## The score breakdown line of the win panel ("" when there is none).
func _score_note(arrow_count: int) -> String:
	var note := Economy.score_note(controller.wrong_moves,
		Economy.speed_bonus(controller.elapsed, arrow_count) if controller.wrong_moves <= 0 else 0)
	return "\n" + note if note != "" else ""


func _on_tournament_completed(moves: int) -> void:
	var level: Dictionary = _levels[_index]
	var result := _session.record(_index + 1, level["board"].remaining_count(), level["moves_limit"], moves,
		controller.wasted_taps, controller.elapsed, controller.wrong_moves)
	var detail := "%d moves  -  %d wasted  -  %s" % [moves, controller.wasted_taps, format_seconds(controller.elapsed)]
	var stars := 0
	if result["ended"]:
		if result.get("closed", false):
			detail += "\nWinners' hour has started. This score did not count."
		else:
			detail += "\nThis round has ended. This score did not count."
	else:
		stars = result["stars"]
		detail += "\n%d points" % result["points"]
		detail += _score_note(level["board"].remaining_count())
		if result["new_best"]:
			detail += "  -  new best!"
		else:
			detail += "  (best %d)" % result["best_points"]
		detail += "\nTournament total: %d" % result["total"]
		tournament_cleared.emit(_session.kind)
	_overlay_title.text = "Level cleared!"
	_overlay_stars.visible = true
	_overlay_stars.animate_to(stars, STAR_START_DELAY, STAR_STEP)
	_overlay_detail.text = detail
	_set_button(_overlay_primary, "Next", _after_ad(press_next), true)
	_set_button(_overlay_extra, "Replay", _after_ad(restart))
	_set_button(_overlay_secondary, "Menu", _after_ad(func() -> void: menu_requested.emit()))
	_update_next_button()
	_show_overlay("won")
	_confetti.burst()
	Haptics.buzz(_progress, Haptics.WIN_MS)
	_play_win_sounds(stars, 0)
	_refresh()


## The Next button of a tournament win panel: locked behind "Reconnect to
## continue" while the server cannot be reached, retried automatically.
func _update_next_button() -> void:
	var gate := _session_gate()
	var has_next := _next_index() != -1
	if gate == "ended":
		_overlay_primary.text = "Round closed  -  Menu"
		_set_button_handler(_overlay_primary, func() -> void: menu_requested.emit())
		return
	if not has_next:
		_overlay_primary.text = "Menu"
		_set_button_handler(_overlay_primary, func() -> void: menu_requested.emit())
		return
	if gate == TournamentService.GATE_OK:
		_overlay_primary.text = "Next"
		_overlay_primary.disabled = false
		if _reconnect_timer != null:
			_reconnect_timer.stop()
		return
	_overlay_primary.text = "Reconnect to continue"
	_overlay_primary.disabled = true
	if _reconnect_timer == null:
		_reconnect_timer = Timer.new()
		_reconnect_timer.wait_time = 5.0
		_reconnect_timer.timeout.connect(func() -> void: _session.service.fetch())
		add_child(_reconnect_timer)
		_session.service.refreshed.connect(func(_ok: bool) -> void:
			if _overlay_kind == "won":
				_update_next_button())
	_reconnect_timer.start()
	_session.service.fetch()


func _set_button_handler(button: Button, handler: Callable) -> void:
	for connection in button.pressed.get_connections():
		button.pressed.disconnect(connection["callable"])
	button.disabled = false
	button.pressed.connect(handler)


## Wraps an end-of-game panel button so leaving the panel first shows an
## interstitial when one is due (AdPolicy). Ads are only considered at this
## end-of-round transition, never mid-round. "+3 moves" is not wrapped: it
## continues the same game, so it is not a finished round.
func _after_ad(action: Callable) -> Callable:
	return func() -> void:
		if _ads == null:
			action.call()
		else:
			_ads.show_after_game(_levels[_index]["id"], action)


## "42.3 s" under a minute, "1:05.2" above.
static func format_seconds(seconds: float) -> String:
	if seconds < 60.0:
		return "%.1f s" % seconds
	var minutes := floori(seconds / 60.0)
	return "%d:%04.1f" % [minutes, seconds - minutes * 60.0]


func _sfx(sound_name: String) -> void:
	if _audio != null:
		_audio.play(sound_name)


## Fanfare, then one rising ding per star, then the coin sound if coins were paid.
func _play_win_sounds(stars: int, coins_earned: int) -> void:
	if _audio == null:
		return
	_audio.play("win")
	var at := STAR_START_DELAY
	for i in stars:
		_audio.play_later("star%d" % (i + 1), at)
		at += STAR_STEP
	if coins_earned > 0:
		_audio.play_later("coin", at + 0.1)


## Replaces the handler and look of a panel button (the same three buttons
## serve both panels).
func _set_button(button: Button, text: String, handler: Callable, primary: bool = false) -> void:
	for connection in button.pressed.get_connections():
		button.pressed.disconnect(connection["callable"])
	button.text = text
	button.theme_type_variation = "PrimaryButton" if primary else ""
	button.visible = true
	button.disabled = false
	button.pressed.connect(handler)
