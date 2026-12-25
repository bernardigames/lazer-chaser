extends RefCounted
## Shared HUD palette, fonts and small drawn widgets.

const CREAM: Color = Color("f7ecd8")
const CREAM_DEEP: Color = Color("ead8ba")
const IVORY: Color = Color("fffaf0")
const WALNUT: Color = Color("6a4834")
const WALNUT_DEEP: Color = Color("4a3024")
const PAW: Color = Color("e9b98c")
const CORAL: Color = Color("ee6a5b")
const GOLD: Color = Color("f6b93f")
const TEAL: Color = Color("3f8f8e")
const BOLD: FontFile = preload("res://assets/fonts/AtkinsonHyperlegible-Bold.ttf")


## A chunky, rounded-looking cut of the bundled bold face.
static func heavy_font() -> FontVariation:
	var font: FontVariation = FontVariation.new()
	font.base_font = BOLD
	font.variation_embolden = 0.55
	font.opentype_features = {"tnum": 1}
	font.spacing_glyph = 1
	return font


static func label(
	text: String, size: int, color: Color = WALNUT_DEEP, outline: int = 0,
	outline_color: Color = WALNUT_DEEP
) -> Label:
	var result: Label = Label.new()
	result.text = text
	result.add_theme_font_override(&"font", heavy_font())
	result.add_theme_font_size_override(&"font_size", size)
	result.add_theme_color_override(&"font_color", color)
	if outline > 0:
		result.add_theme_constant_override(&"outline_size", outline)
		result.add_theme_color_override(&"font_outline_color", outline_color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Glossy cream card with a soft shadow.
static func card(radius: int, border: int = 5) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = CREAM
	box.set_corner_radius_all(radius)
	box.corner_detail = 16
	box.set_border_width_all(border)
	box.border_color = IVORY
	box.border_blend = true
	box.shadow_color = Color(0.22, 0.12, 0.06, 0.38)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 6)
	box.anti_aliasing_size = 1.2
	return box


## Round slider handle.
static func knob(color: Color) -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.width = 38
	texture.height = 38
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var ramp: Gradient = Gradient.new()
	ramp.offsets = [0.0, 0.66, 0.74, 0.92, 1.0]
	ramp.colors = [color, color, WALNUT, WALNUT, Color(WALNUT, 0.0)]
	texture.gradient = ramp
	return texture


static func button(text: String, primary: bool) -> Button:
	var result: Button = Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(420, 78)
	result.add_theme_font_override(&"font", heavy_font())
	result.add_theme_font_size_override(&"font_size", 34)
	var base: Color = TEAL if primary else CREAM_DEEP
	var ink: Color = IVORY if primary else WALNUT_DEEP
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(39)
		box.corner_detail = 14
		box.bg_color = base
		if state == &"hover":
			box.bg_color = base.lightened(0.10)
		elif state == &"pressed":
			box.bg_color = base.darkened(0.10)
		elif state == &"focus":
			box.draw_center = false
			box.set_border_width_all(5)
			box.border_color = GOLD
			box.set_expand_margin_all(4)
			box.set_corner_radius_all(43)
		result.add_theme_stylebox_override(state, box)
	for item: StringName in [
		&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color",
		&"font_hover_pressed_color",
	]:
		result.add_theme_color_override(item, ink)
	return result


## Outlined paw that can pulse and tint.
class PawIcon:
	extends Control

	var tint: Color = PAW:
		set(value):
			tint = value
			queue_redraw()

	func _draw() -> void:
		var unit: float = minf(size.x, size.y)
		var middle: Vector2 = size * 0.5
		# Position and radius of each pad, as fractions of the icon.
		var pads: Array[Vector4] = [
			Vector4(0.0, 0.17, 0.25, 0.20), Vector4(-0.33, -0.05, 0.105, 0.14),
			Vector4(-0.13, -0.27, 0.115, 0.15), Vector4(0.13, -0.27, 0.115, 0.15),
			Vector4(0.33, -0.05, 0.105, 0.14),
		]
		for ring: Vector2 in [Vector2(0.055, 0.0), Vector2(0.0, 1.0)]:
			for pad: Vector4 in pads:
				var points: PackedVector2Array = []
				for step: int in 32:
					var angle: float = TAU * step / 32.0
					points.append(middle + Vector2(
						pad.x + cos(angle) * (pad.z + ring.x), pad.y + sin(angle) * (pad.w + ring.x)
					) * unit)
				var color: Color = tint if ring.y > 0.5 else WALNUT
				draw_colored_polygon(points, color)
				points.append(points[0])
				draw_polyline(points, color, 1.5, true)
		draw_circle(middle + Vector2(-0.07, 0.09) * unit, unit * 0.045, Color(1, 1, 1, 0.45), true, -1.0, true)


## A key cap or a gamepad face button.
class Glyph:
	extends Control

	var text: String = "Space":
		set(value):
			text = value
			_resize()
	var round_button: bool = false:
		set(value):
			round_button = value
			_resize()
	var _font: FontVariation = FontVariation.new()

	func _init() -> void:
		_font.base_font = BOLD
		_font.variation_embolden = 0.55
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_resize()

	func _resize() -> void:
		var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		custom_minimum_size = Vector2(54.0 if round_button else maxf(width + 32.0, 54.0), 54.0)
		queue_redraw()

	func _draw() -> void:
		var area: Rect2 = Rect2(Vector2.ZERO, size)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = WALNUT if round_button else IVORY
		box.border_color = WALNUT_DEEP if round_button else WALNUT
		box.set_border_width_all(3)
		box.border_width_bottom = 7
		box.set_corner_radius_all(27 if round_button else 13)
		draw_style_box(box, area)
		var ink: Color = IVORY if round_button else WALNUT_DEEP
		var width: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(
			_font, Vector2((size.x - width) * 0.5, size.y * 0.5 + 8.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink
		)
