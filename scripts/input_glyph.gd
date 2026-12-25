extends Control
## Draws the binding of one action for one device: keycaps, gamepad buttons,
## and drawn marks for arrows, stick, D-pad and mouse.

enum Mark { WORDS, KEY, ARROW, BUTTON, STICK, DPAD, MOUSE }

const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const STEER: StringName = &"steer"
## Each mark with its text, or the direction of an arrow.
const GLYPHS: Dictionary[SteeringInput.Device, Dictionary] = {
	SteeringInput.Device.KEYBOARD: {
		STEER: [
			[Mark.KEY, "W"], [Mark.KEY, "A"], [Mark.KEY, "S"], [Mark.KEY, "D"], [Mark.WORDS, "or"],
			[Mark.ARROW, Vector2.LEFT], [Mark.ARROW, Vector2.UP],
			[Mark.ARROW, Vector2.DOWN], [Mark.ARROW, Vector2.RIGHT],
		],
		&"action_primary": [[Mark.KEY, "Space"]],
		&"action_secondary": [[Mark.WORDS, "hold"], [Mark.KEY, "Shift"]],
	},
	SteeringInput.Device.GAMEPAD: {
		STEER: [
			[Mark.STICK, ""], [Mark.WORDS, "left stick or"], [Mark.DPAD, ""], [Mark.WORDS, "D-pad"],
		],
		&"action_primary": [[Mark.BUTTON, "A"], [Mark.WORDS, "south button"]],
		&"action_secondary": [
			[Mark.WORDS, "hold"], [Mark.BUTTON, "X"], [Mark.WORDS, "west button"],
		],
	},
	SteeringInput.Device.MOUSE: {
		STEER: [[Mark.WORDS, "hold"], [Mark.MOUSE, ""], [Mark.WORDS, "left button on the floor"]],
		&"action_primary": [[Mark.KEY, "Space"]],
		&"action_secondary": [[Mark.WORDS, "hold"], [Mark.KEY, "Shift"]],
	},
}
const HEIGHT: float = 28.0
const GAP: float = 6.0
const KEY_PADDING: float = 8.0
const STROKE_WIDTH: float = 1.5
const CIRCLE_POINTS: int = 33
const THEME_TYPE: StringName = &"InputGlyph"

@export var action: StringName
## Leaves out the words around the marks.
@export var is_compact: bool = false

var device: SteeringInput.Device = SteeringInput.Device.KEYBOARD:
	set(value):
		if value == device:
			return
		device = value
		update_minimum_size()
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var width: float = 0.0
	for glyph: Array in _get_glyphs():
		width += _get_width(glyph) + GAP
	return Vector2(maxf(width - GAP, 0.0), HEIGHT)


func _draw() -> void:
	var x: float = 0.0
	for glyph: Array in _get_glyphs():
		var width: float = _get_width(glyph)
		_draw_glyph(glyph, Rect2(x, (size.y - HEIGHT) / 2.0, width, HEIGHT))
		x += width + GAP


func _get_glyphs() -> Array:
	var glyphs: Array = GLYPHS[device].get(action, [])
	if is_compact:
		return glyphs.filter(func(glyph: Array) -> bool: return glyph[0] != Mark.WORDS)
	return glyphs


func _get_width(glyph: Array) -> float:
	match glyph[0]:
		Mark.WORDS:
			return _get_text_size(glyph).x
		Mark.KEY:
			return maxf(_get_text_size(glyph).x + KEY_PADDING * 2.0, HEIGHT)
		Mark.MOUSE:
			return HEIGHT * 0.7
	return HEIGHT


func _draw_glyph(glyph: Array, area: Rect2) -> void:
	var color: Color = get_theme_color(&"color", THEME_TYPE)
	var center: Vector2 = area.get_center()
	var outline: Rect2 = area.grow(-STROKE_WIDTH / 2.0)
	match glyph[0]:
		Mark.WORDS:
			_draw_text(glyph, center, color)
		Mark.KEY:
			draw_style_box(get_theme_stylebox(&"key", THEME_TYPE), area)
			_draw_text(glyph, center, color)
		Mark.ARROW:
			draw_style_box(get_theme_stylebox(&"key", THEME_TYPE), area)
			_draw_arrow(center, glyph[1], color)
		Mark.BUTTON:
			_draw_circle_line(center, outline.size.x / 2.0, color)
			_draw_text(glyph, center, color)
		Mark.STICK:
			_draw_circle_line(center, outline.size.x / 2.0, color)
			draw_circle(center, HEIGHT * 0.25, color, true, -1.0, true)
		Mark.DPAD:
			var arm: Vector2 = Vector2(HEIGHT, HEIGHT / 3.0)
			draw_rect(Rect2(center - arm / 2.0, arm), color)
			draw_rect(Rect2(center - Vector2(arm.y, arm.x) / 2.0, Vector2(arm.y, arm.x)), color)
		Mark.MOUSE:
			# The filled corner is the left button.
			draw_style_box(get_theme_stylebox(&"mouse_button", THEME_TYPE), Rect2(
				area.position, area.size * Vector2(0.5, 0.45)
			))
			draw_style_box(get_theme_stylebox(&"mouse", THEME_TYPE), area)


func _draw_circle_line(center: Vector2, radius: float, color: Color) -> void:
	draw_arc(center, radius, 0.0, TAU, CIRCLE_POINTS, color, STROKE_WIDTH, true)


func _draw_arrow(center: Vector2, direction: Vector2, color: Color) -> void:
	var side: Vector2 = direction.orthogonal() * 4.5
	var tip: Vector2 = center + direction * 7.0
	var neck: Vector2 = center + direction * 1.0
	draw_line(center - direction * 7.0, neck, color, 2.5)
	draw_colored_polygon([tip, neck + side, neck - side], color)


func _draw_text(glyph: Array, center: Vector2, color: Color) -> void:
	var font: Font = _get_font(glyph)
	var font_size: int = _get_font_size(glyph)
	var text_width: float = _get_text_size(glyph).x
	var baseline: float = center.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(
		font, Vector2(center.x - text_width / 2.0, baseline), glyph[1],
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color
	)


func _get_text_size(glyph: Array) -> Vector2:
	return _get_font(glyph).get_string_size(
		glyph[1], HORIZONTAL_ALIGNMENT_LEFT, -1, _get_font_size(glyph)
	)


func _get_font(glyph: Array) -> Font:
	return get_theme_font(&"words" if glyph[0] == Mark.WORDS else &"key", THEME_TYPE)


func _get_font_size(glyph: Array) -> int:
	return get_theme_font_size(&"words" if glyph[0] == Mark.WORDS else &"key", THEME_TYPE)
