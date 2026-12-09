class_name FlyNotesLook
extends RefCounted

const INK := Color(0.08, 0.09, 0.11, 0.95)
const RAISED := Color(0.19, 0.21, 0.25)
const LIT := Color(0.27, 0.3, 0.36)
const ACCENT := Color(1.0, 0.76, 0.2)
const TEXT := Color(0.95, 0.95, 0.93)
const MUTED := Color(0.66, 0.68, 0.72)
const SIZE := 16


static func box(fill: Color, radius := 10, margin := 14.0, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(2)
	return style


static func theme() -> Theme:
	var made := Theme.new()
	made.default_font_size = SIZE
	made.set_stylebox(&"panel", &"PanelContainer", box(INK, 12, 18.0))
	for state in [&"normal", &"disabled"]:
		made.set_stylebox(state, &"Button", box(RAISED, 7, 8.0))
	made.set_stylebox(&"hover", &"Button", box(LIT, 7, 8.0))
	made.set_stylebox(&"pressed", &"Button", box(ACCENT, 7, 8.0))
	made.set_stylebox(&"focus", &"Button", box(Color.TRANSPARENT, 7, 8.0, ACCENT))
	made.set_color(&"font_color", &"Button", TEXT)
	made.set_color(&"font_hover_color", &"Button", TEXT)
	made.set_color(&"font_pressed_color", &"Button", Color(0.08, 0.09, 0.11))
	made.set_color(&"font_focus_color", &"Button", TEXT)
	made.set_color(&"font_color", &"Label", TEXT)
	made.set_stylebox(&"normal", &"TextEdit", box(Color(0.03, 0.035, 0.045), 8, 10.0))
	made.set_stylebox(&"focus", &"TextEdit", box(Color.TRANSPARENT, 8, 10.0, ACCENT))
	made.set_color(&"font_color", &"TextEdit", TEXT)
	made.set_color(&"caret_color", &"TextEdit", ACCENT)
	return made


static func label(text: String, colour := TEXT, font_size := SIZE) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_color_override(&"font_color", colour)
	made.add_theme_font_size_override(&"font_size", font_size)
	return made


static func button(text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.pressed.connect(action)
	return made
