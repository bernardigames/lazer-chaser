extends CanvasLayer
## Warm rounded HUD in the corners, plus title, pause and recap cards.
## Sizes are the GDD's 1344 x 756 reference scaled to the 1080p canvas.

signal resume_pressed
signal restart_pressed
signal quit_pressed
signal music_level_changed(level: float)
signal effects_level_changed(level: float)
signal reduced_motion_changed(enabled: bool)

const RECAP_WIDTH: float = 760.0
const HudArt: GDScript = preload("res://scripts/hud_art.gd")
const BAR_SHADER: Shader = preload("res://shaders/rainbow_bar.gdshader")
const DOT_SHADER: Shader = preload("res://shaders/red_dot_ui.gdshader")

const LOGO: Texture2D = preload("res://assets/art/branding/logo_1920.png")

const INSET: float = 57.0
const PILL_HEIGHT: float = 112.0
const CALLOUT_TIME: float = 0.65
const CALLOUT_FADE: float = 0.22
const RECAP_ROLL: float = 0.7

enum Priority { TRICK, ZOOMIES, ALMOST, FINISH }

## Title line, for keyboard and gamepad. Short enough to stay clear of Ozzie.
const CONTROL_HINTS: PackedStringArray = [
	"WASD or arrows to steer",
	"Left stick to steer",
]

## Prompt words and their keyboard and gamepad glyphs.
const ACTIONS: Dictionary[StringName, Array] = {
	&"jump": ["Jump", "Space", "A"],
	&"pounce": ["Pounce!", "E", "X"],
}

var using_gamepad: bool = false

var _play_layer: Control
var _bar: ShaderMaterial
var _paw: HudArt.PawIcon
var _score_label: Label
var _score_pill: PanelContainer
var _dot: ShaderMaterial
var _combo_chip: PanelContainer
var _combo_label: Label
var _streak_label: Label
var _timer_label: Label
var _timer_pill: PanelContainer
var _callout: Control
var _callout_label: Label
var _callout_points: Label
var _callout_left: float = 0.0
var _callout_priority: Priority = Priority.TRICK
var _callout_age: float = 0.0
var _prompt: PanelContainer
var _prompt_glyph: HudArt.Glyph
var _prompt_label: Label
var _prompt_action: StringName = &""
var _title: Control
var _title_glyph: HudArt.Glyph
var _title_hint: Label
var _title_best: Label
var _pause: Control
var _resume: Button
var _recap: Control
var _recap_card: PanelContainer
var _recap_score: Label
var _recap_best: Label
var _recap_rows: Dictionary[String, Label] = {}
var _recap_glyph: HudArt.Glyph
var _recap_badge: Label
var _chain_paws: Array[HudArt.PawIcon] = []
var _chain_time: float = 0.0
var _shown_score: float = 0.0
var _bar_fill: float = 0.0
var _pulse: float = 0.0
var _clock: float = 0.0
var _music_slider: HSlider
var _effects_slider: HSlider
var _motion_toggle: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_play_layer = _full_rect("Play")
	_build_meter()
	_build_score()
	_build_timer()
	_build_callout()
	_build_prompt()
	_build_title()
	_build_recap()
	_build_pause()
	show_title(0)


func _input(event: InputEvent) -> void:
	# The pause key closes the card again. The game itself is stopped then.
	if _pause.visible and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()
		return
	var pad: bool = using_gamepad
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.4:
			pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if pad != using_gamepad:
		using_gamepad = pad
		_refresh_glyphs()


# --- Screens ----------------------------------------------------------------


func show_title(best: int) -> void:
	_title.visible = true
	_title.modulate.a = 1.0
	_play_layer.visible = false
	_recap.visible = false
	_pause.visible = false
	_title_best.text = "Best %s" % group_digits(best) if best > 0 else ""


## Draws the play HUD once, too faint to see. See main.gd.
func warm_up(active: bool) -> void:
	_play_layer.visible = active
	_play_layer.modulate.a = 0.01 if active else 1.0
	# Big outlined letters are the slowest part of the first callout.
	_callout.visible = active
	_callout_label.text = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!" if active else ""
	_callout_points.text = "+0123456789" if active else ""


func show_play() -> void:
	_play_layer.visible = true
	_play_layer.modulate.a = 1.0
	_recap.visible = false
	_pause.visible = false
	_shown_score = 0.0
	_bar_fill = 0.0
	_callout_left = 0.0
	_callout.visible = false
	set_prompt(&"", Vector2.ZERO)
	if _title.visible:
		var fade: Tween = create_tween()
		fade.tween_property(_title, "modulate:a", 0.0, 0.25)
		fade.tween_callback(_title.hide)


func show_pause(paused: bool) -> void:
	_pause.visible = paused
	if paused:
		_resume.grab_focus()


func is_recap_visible() -> bool:
	return _recap.visible


## `stats` keys: score, best, is_best, streak, favorite, favorite_count,
## bursts, tricks, almosts.
func show_recap(stats: Dictionary) -> void:
	_play_layer.visible = false
	_recap.visible = true
	var is_best: bool = stats["is_best"]
	_recap_best.text = "Best %s" % group_digits(stats["best"])
	_recap_badge.visible = is_best
	_recap_badge.modulate.a = 0.0
	_roll_recap(0.0, is_best)
	_recap_rows["streak"].text = "%.1f s" % stats["streak"]
	var favorite: String = stats["favorite"]
	_recap_rows["favorite"].text = (
		"%s  ×%d" % [favorite.trim_suffix("!"), stats["favorite_count"]]
		if not favorite.is_empty() else "Free running"
	)
	_recap_rows["tricks"].text = "%d" % stats["tricks"]
	_recap_rows["almosts"].text = "%d" % stats["almosts"]
	_recap_rows["bursts"].text = "%d" % stats["bursts"]
	_recap.modulate.a = 0.0
	# Refit: the card is shorter without the badge.
	_recap_card.reset_size()
	var rest: Vector2 = Vector2(-RECAP_WIDTH - 110.0, -_recap_card.size.y * 0.5)
	_recap_card.position = rest + Vector2(60.0, 0.0)
	var show: Tween = create_tween().set_parallel()
	show.tween_property(_recap, "modulate:a", 1.0, 0.25)
	show.tween_property(_recap_card, "position:x", rest.x, 0.35).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)
	show.tween_method(
		_roll_recap.bind(is_best), 0.0, float(stats["score"]), RECAP_ROLL
	).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	# The badge has its place from the start, but waits for the final score.
	show.tween_property(_recap_badge, "modulate:a", 1.0, 0.2).set_delay(RECAP_ROLL)


## A new best climbs together with the score, so the two always agree.
func _roll_recap(value: float, is_best: bool) -> void:
	_recap_score.text = group_digits(roundi(value))
	if is_best:
		_recap_best.text = "Best %s" % _recap_score.text


func apply_settings(music: float, effects: float, reduced: bool) -> void:
	_music_slider.set_value_no_signal(music)
	_effects_slider.set_value_no_signal(effects)
	_motion_toggle.set_pressed_no_signal(reduced)
	_label_motion_toggle(reduced)


# --- Play -------------------------------------------------------------------


func update_play(
	score: int, meter: float, zoomies: bool, multiplier: int, combo_left: float,
	streak: float, time_left: float, hot: bool, delta: float
) -> void:
	_clock += delta
	_shown_score = move_toward(
		_shown_score, score, maxf(absf(score - _shown_score) * 12.0, 30.0) * delta
	)
	_score_label.text = group_digits(roundi(_shown_score))
	_bar_fill = lerpf(_bar_fill, meter, minf(delta * 14.0, 1.0))
	_bar.set_shader_parameter(&"fill", _bar_fill)
	_bar.set_shader_parameter(&"burst", 1.0 if zoomies else 0.0)
	_pulse = maxf(_pulse - delta * 3.0, 0.0)
	var beat: float = 0.5 + 0.5 * sin(_clock * 13.0) if zoomies else 0.0
	_paw.scale = Vector2.ONE * (1.0 + 0.10 * beat + 0.16 * _pulse)
	_paw.tint = (
		Color.from_hsv(fmod(_clock * 0.9, 1.0), 0.45, 1.0) if zoomies else HudArt.PAW
	)
	_dot.set_shader_parameter(&"pulse", (0.5 + 0.5 * sin(_clock * 9.0)) if hot else 0.0)

	var show_combo: bool = multiplier > 1
	_combo_label.text = "×%d" % multiplier
	_combo_label.visible = show_combo
	_combo_label.modulate.a = 1.0 if combo_left > 0.3 or zoomies else 0.55
	_streak_label.text = "%.1fs hot" % streak
	_streak_label.visible = streak >= 1.0
	_combo_chip.visible = show_combo or streak >= 1.0

	var seconds: int = ceili(maxf(time_left, 0.0))
	_timer_label.text = "%d" % seconds
	var close: float = 0.0
	if time_left < 5.0 and time_left > 0.0:
		close = 0.22 + 0.10 * (1.0 - fmod(5.0 - time_left, 1.0))
	_timer_pill.scale = _timer_pill.scale.lerp(Vector2.ONE * (1.0 + close), minf(delta * 9.0, 1.0))

	_chain_time = maxf(_chain_time - delta, 0.0)
	for index: int in _chain_paws.size():
		var paw_age: float = 0.9 - _chain_time - index * 0.12
		var shown: float = clampf(paw_age * 8.0, 0.0, 1.0) if _chain_time > 0.0 else 0.0
		_chain_paws[index].modulate.a = shown * clampf(_chain_time * 4.0, 0.0, 1.0)
		_chain_paws[index].scale = Vector2.ONE * (0.6 + 0.4 * shown)


func pulse_meter() -> void:
	_pulse = 1.0


## Three quick paws for a complete Over, Under, Around chain.
func flash_chain() -> void:
	_chain_time = 0.9


## Shows one callout at a time. A lower priority never replaces a higher one.
func call_out(text: String, points: int, priority: Priority, color: Color) -> void:
	if _callout_left > 0.0 and priority < _callout_priority:
		return
	_callout_label.text = text
	_callout_label.add_theme_color_override(&"font_color", color)
	_callout_points.text = "+%d" % points if points > 0 else ""
	_callout_points.visible = points > 0
	_callout_priority = priority
	_callout_left = CALLOUT_TIME + CALLOUT_FADE
	if priority >= Priority.ALMOST:
		_callout_left += 0.25
	_callout_age = 0.0
	_callout.visible = true
	_callout.reset_size()


func current_callout() -> String:
	return _callout_label.text if _callout_left > 0.0 else ""


## `ozzie_at` and `laser_at` are canvas positions.
func place_callout(ozzie_at: Vector2, laser_at: Vector2, delta: float) -> void:
	if _callout_left <= 0.0:
		return
	_callout_left -= delta
	_callout_age += delta
	if _callout_left <= 0.0:
		_callout.visible = false
		return
	var area: Vector2 = _callout.size
	# Sit beside Ozzie on whichever side the laser is not.
	var side: float = -1.0 if laser_at.x > ozzie_at.x else 1.0
	var at: Vector2 = ozzie_at + Vector2(side * (area.x * 0.5 + 40.0), -60.0 - _callout_age * 34.0)
	at -= area * 0.5
	var view: Vector2 = _play_layer.size
	at.x = clampf(at.x, INSET, view.x - area.x - INSET)
	at.y = clampf(at.y, INSET + PILL_HEIGHT + 40.0, view.y - area.y - INSET)
	_callout.position = at
	var pop: float = 1.0 + 0.45 * exp(-_callout_age * 16.0) * cos(_callout_age * 26.0)
	_callout.pivot_offset = area * 0.5
	_callout.scale = Vector2.ONE * pop
	_callout.modulate.a = clampf(_callout_left / CALLOUT_FADE, 0.0, 1.0)


## Shows a key hint beside an obstacle. An empty action hides it.
func set_prompt(action: StringName, at: Vector2) -> void:
	_prompt.visible = action != &""
	if action == &"":
		_prompt_action = &""
		return
	if action != _prompt_action:
		_prompt_action = action
		_refresh_glyphs()
	_prompt.reset_size()
	var view: Vector2 = _play_layer.size
	var place: Vector2 = at - Vector2(_prompt.size.x * 0.5, _prompt.size.y + 30.0)
	_prompt.position = place.clamp(
		Vector2(INSET, INSET + PILL_HEIGHT + 30.0), view - _prompt.size - Vector2(INSET, INSET)
	)


func prompt_action() -> StringName:
	return _prompt_action


static func group_digits(value: int) -> String:
	var digits: String = str(absi(value))
	var result: String = ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return digits + result


func _refresh_glyphs() -> void:
	var slot: int = 2 if using_gamepad else 1
	for glyph: HudArt.Glyph in [_title_glyph, _recap_glyph]:
		glyph.round_button = using_gamepad
		glyph.text = ACTIONS[&"jump"][slot]
	_title_hint.text = CONTROL_HINTS[slot - 1]
	if _prompt_action != &"":
		_prompt_glyph.round_button = using_gamepad
		_prompt_glyph.text = ACTIONS[_prompt_action][slot]
		_prompt_label.text = ACTIONS[_prompt_action][0]


# --- Construction -----------------------------------------------------------


func _full_rect(node_name: String) -> Control:
	var layer: Control = Control.new()
	layer.name = node_name
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _pill(radius: int, margin: Vector2) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = HudArt.card(radius)
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	pill.add_theme_stylebox_override(&"panel", box)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pill


func _build_meter() -> void:
	var pill: PanelContainer = _pill(56, Vector2(26, 16))
	pill.name = "ZoomiesPill"
	pill.position = Vector2(INSET, INSET)
	pill.custom_minimum_size = Vector2(471, PILL_HEIGHT)
	_play_layer.add_child(pill)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	pill.add_child(row)
	_paw = HudArt.PawIcon.new()
	_paw.custom_minimum_size = Vector2(80, 80)
	_paw.pivot_offset = Vector2(40, 40)
	row.add_child(_paw)
	var fill: ColorRect = ColorRect.new()
	fill.custom_minimum_size = Vector2(320, 62)
	fill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar = ShaderMaterial.new()
	_bar.shader = BAR_SHADER
	_bar.set_shader_parameter(&"aspect", 320.0 / 62.0)
	fill.material = _bar
	row.add_child(fill)

	for index: int in 3:
		var paw: HudArt.PawIcon = HudArt.PawIcon.new()
		paw.size = Vector2(54, 54)
		paw.pivot_offset = paw.size * 0.5
		paw.position = Vector2(INSET + 26 + index * 62, INSET + PILL_HEIGHT + 18)
		paw.tint = [HudArt.TEAL.lightened(0.3), HudArt.GOLD, HudArt.CORAL][index]
		paw.modulate.a = 0.0
		paw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_play_layer.add_child(paw)
		_chain_paws.append(paw)


func _build_score() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.offset_left = -INSET
	column.offset_right = -INSET
	column.offset_top = INSET
	column.add_theme_constant_override(&"separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_layer.add_child(column)

	_score_pill = _pill(56, Vector2(24, 10))
	_score_pill.name = "ScorePill"
	_score_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_score_pill.custom_minimum_size = Vector2(270, PILL_HEIGHT)
	column.add_child(_score_pill)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	_score_pill.add_child(row)
	var dot: ColorRect = ColorRect.new()
	dot.custom_minimum_size = Vector2(84, 84)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot = ShaderMaterial.new()
	_dot.shader = DOT_SHADER
	dot.material = _dot
	row.add_child(dot)
	_score_label = HudArt.label("0", 66, HudArt.IVORY, 16)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_score_label)

	_combo_chip = _pill(30, Vector2(20, 4))
	_combo_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	column.add_child(_combo_chip)
	var chip: HBoxContainer = HBoxContainer.new()
	chip.add_theme_constant_override(&"separation", 14)
	_combo_chip.add_child(chip)
	_combo_label = HudArt.label("×2", 38, HudArt.CORAL)
	chip.add_child(_combo_label)
	_streak_label = HudArt.label("0.0s hot", 28, HudArt.WALNUT)
	chip.add_child(_streak_label)
	_combo_chip.visible = false


func _build_timer() -> void:
	var holder: CenterContainer = CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = INSET + 6.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_layer.add_child(holder)
	_timer_pill = _pill(38, Vector2(24, 4))
	_timer_pill.name = "Timer"
	_timer_pill.custom_minimum_size = Vector2(116, 74)
	_timer_pill.pivot_offset = Vector2(58, 37)
	holder.add_child(_timer_pill)
	_timer_label = HudArt.label("60", 44)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_pill.add_child(_timer_label)


func _build_callout() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Callout"
	row.add_theme_constant_override(&"separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_layer.add_child(row)
	_callout_label = HudArt.label("", 58, HudArt.IVORY, 20)
	row.add_child(_callout_label)
	_callout_points = HudArt.label("", 42, HudArt.GOLD, 16)
	row.add_child(_callout_points)
	_callout = row
	_callout.visible = false


func _build_prompt() -> void:
	_prompt = _pill(40, Vector2(18, 10))
	_prompt.name = "Prompt"
	_play_layer.add_child(_prompt)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_prompt.add_child(row)
	_prompt_glyph = HudArt.Glyph.new()
	row.add_child(_prompt_glyph)
	_prompt_label = HudArt.label("Jump", 34)
	row.add_child(_prompt_label)
	_prompt.visible = false


func _press_row(words: String, size: int, ink: Color, outline: int) -> Array[Control]:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 16)
	row.add_child(HudArt.label("Press", size, ink, outline))
	var glyph: HudArt.Glyph = HudArt.Glyph.new()
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	row.add_child(HudArt.label(words, size, ink, outline))
	return [row, glyph]


func _build_title() -> void:
	_title = _full_rect("Title")
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_TOP_LEFT)
	column.offset_left = INSET
	column.offset_top = INSET - 8.0
	column.add_theme_constant_override(&"separation", 14)
	_title.add_child(column)
	var logo: TextureRect = TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.custom_minimum_size = Vector2(980, 170)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(logo)
	var words: String = "or click to chase" if OS.has_feature("web") else "to chase"
	var prompt: Array[Control] = _press_row(words, 44, HudArt.IVORY, 16)
	(prompt[0] as HBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN
	_title_glyph = prompt[1] as HudArt.Glyph
	column.add_child(prompt[0])
	_title_hint = HudArt.label(CONTROL_HINTS[0], 30, HudArt.IVORY, 12)
	column.add_child(_title_hint)
	_title_best = HudArt.label("", 34, HudArt.GOLD, 14)
	column.add_child(_title_best)


func _build_recap() -> void:
	_recap = _full_rect("Recap")
	var holder: Control = Control.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recap.add_child(holder)
	_recap_card = _pill(54, Vector2(56, 40))
	_recap_card.custom_minimum_size = Vector2(RECAP_WIDTH, 0)
	_recap_card.position = Vector2(-RECAP_WIDTH - 110.0, -400.0)
	holder.add_child(_recap_card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	_recap_card.add_child(column)
	var heading: Label = HudArt.label("What a chase!", 58, HudArt.CORAL)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_recap_score = HudArt.label("0", 124, HudArt.IVORY, 30)
	_recap_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_recap_score)
	_recap_badge = HudArt.label("New personal best!", 38, HudArt.GOLD, 14)
	_recap_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_recap_badge)
	_recap_best = HudArt.label("Best 0", 34, HudArt.WALNUT)
	_recap_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_recap_best)
	column.add_child(HSeparator.new())
	for row_info: PackedStringArray in [
		PackedStringArray(["favorite", "Favorite trick"]),
		PackedStringArray(["tricks", "Tricks landed"]),
		PackedStringArray(["streak", "Longest hot streak"]),
		PackedStringArray(["almosts", "Almosts"]),
		PackedStringArray(["bursts", "Zoomies"]),
	]:
		var row: HBoxContainer = HBoxContainer.new()
		var caption: Label = HudArt.label(row_info[1], 32, HudArt.WALNUT)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var value: Label = HudArt.label("", 34)
		row.add_child(value)
		column.add_child(row)
		_recap_rows[row_info[0]] = value
	column.add_child(HSeparator.new())
	var prompt: Array[Control] = _press_row("to chase again", 34, HudArt.WALNUT_DEEP, 0)
	_recap_glyph = prompt[1] as HudArt.Glyph
	column.add_child(prompt[0])


func _build_pause() -> void:
	_pause = _full_rect("Pause")
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.24, 0.15, 0.10, 0.50)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var card: PanelContainer = _pill(54, Vector2(60, 44))
	center.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 20)
	card.add_child(column)
	var heading: Label = HudArt.label("Paws!", 72, HudArt.CORAL)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_resume = HudArt.button("Resume", true)
	_resume.pressed.connect(resume_pressed.emit)
	column.add_child(_resume)
	var restart: Button = HudArt.button("Restart", false)
	restart.pressed.connect(restart_pressed.emit)
	column.add_child(restart)
	_music_slider = _add_slider(column, "Music", music_level_changed)
	_effects_slider = _add_slider(column, "Effects", effects_level_changed)
	_motion_toggle = HudArt.button("", false)
	_motion_toggle.toggle_mode = true
	_motion_toggle.add_theme_font_size_override(&"font_size", 28)
	_motion_toggle.toggled.connect(_label_motion_toggle)
	_motion_toggle.toggled.connect(reduced_motion_changed.emit)
	_label_motion_toggle(false)
	column.add_child(_motion_toggle)
	var quit: Button = HudArt.button("Quit", false)
	quit.pressed.connect(quit_pressed.emit)
	quit.visible = not OS.has_feature("web")
	column.add_child(quit)
	var hint: Label = HudArt.label("F for fullscreen", 26, HudArt.WALNUT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _label_motion_toggle(on: bool) -> void:
	_motion_toggle.text = "Reduced motion: %s" % ("On" if on else "Off")


func _add_slider(column: VBoxContainer, caption: String, changed: Signal) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	var label: Label = HudArt.label(caption, 30)
	label.custom_minimum_size.x = 130.0
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(270, 40)
	var groove: StyleBoxFlat = StyleBoxFlat.new()
	groove.bg_color = HudArt.CREAM_DEEP
	groove.set_corner_radius_all(8)
	groove.content_margin_top = 8.0
	groove.content_margin_bottom = 8.0
	slider.add_theme_stylebox_override(&"slider", groove)
	var filled: StyleBoxFlat = groove.duplicate()
	filled.bg_color = HudArt.TEAL
	slider.add_theme_stylebox_override(&"grabber_area", filled)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", filled)
	slider.add_theme_icon_override(&"grabber", HudArt.knob(HudArt.IVORY))
	slider.add_theme_icon_override(&"grabber_highlight", HudArt.knob(HudArt.GOLD))
	slider.value_changed.connect(func(value: float) -> void: changed.emit(value))
	row.add_child(slider)
	column.add_child(row)
	return slider
