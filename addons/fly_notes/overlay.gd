class_name FlyNotesOverlay
extends Control

const OPEN := Color(1.0, 0.76, 0.2)
const DONE := Color(0.42, 0.85, 0.55)
const SKIPPED := Color(0.62, 0.64, 0.7)
const INK := Color(0.08, 0.09, 0.11)
const PAPER := Color(0.97, 0.97, 0.95)
const HEAD := 13.0
const STEM := 22.0
const HOVER := 26.0

var camera: Camera3D
var notes: Array[Dictionary] = []
var show_pins := true
var clean := false
var hover := -1
var help := ""
var toast := ""
var toast_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func say(text: String, seconds := 2.6) -> void:
	toast = text
	toast_left = seconds
	queue_redraw()


func _process(delta: float) -> void:
	if toast_left > 0.0:
		toast_left -= delta
	queue_redraw()


static func colour(note: Dictionary) -> Color:
	match String(note.get("status", "open")):
		"done":
			return DONE
		"wontfix":
			return SKIPPED
	return OPEN


func head_of(note: Dictionary) -> Variant:
	if camera == null:
		return null
	var point := FlyNotesOverlay.vec(note.get("point", []))
	if camera.is_position_behind(point):
		return null
	return camera.unproject_position(point) + Vector2(0.0, -STEM - HEAD)


func pin_under(screen_point: Vector2) -> int:
	var best := -1
	var best_distance := HOVER
	for note in notes:
		var head: Variant = head_of(note)
		if head == null:
			continue
		var foot := (head as Vector2) + Vector2(0.0, STEM + HEAD)
		var away := Geometry2D.get_closest_point_to_segment(screen_point, head, foot).distance_to(screen_point)
		if away < best_distance:
			best_distance = away
			best = int(note.get("id", -1))
	return best


func _draw() -> void:
	if clean:
		return
	var font := get_theme_default_font()
	var middle := size * 0.5
	if show_pins:
		notes.map(func(note: Dictionary) -> void: _pin(font, note))
	draw_arc(middle, 7.0, 0.0, TAU, 24, Color(INK, 0.6), 3.0, true)
	draw_arc(middle, 7.0, 0.0, TAU, 24, Color(PAPER, 0.9), 1.5, true)
	draw_circle(middle, 1.6, PAPER)
	if help != "":
		var width := font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_rect(Rect2(Vector2(14, 14), Vector2(width + 24, 32)), Color(INK, 0.78))
		draw_string(font, Vector2(26, 36), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER)
	if toast_left > 0.0 and toast != "":
		var width := font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var at := Vector2((size.x - width) * 0.5, 84.0)
		draw_rect(Rect2(at - Vector2(16, 26), Vector2(width + 32, 38)), Color(INK, 0.85 * clampf(toast_left * 2.0, 0.0, 1.0)))
		draw_string(font, at, toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(PAPER, clampf(toast_left * 2.0, 0.0, 1.0)))


func _pin(font: Font, note: Dictionary) -> void:
	var head: Variant = head_of(note)
	if head == null:
		return
	var id := int(note.get("id", 0))
	var lit := id == hover
	var tint := colour(note)
	var radius := HEAD * (1.25 if lit else 1.0)
	var foot := (head as Vector2) + Vector2(0.0, STEM + HEAD)
	draw_line(foot, (head as Vector2) + Vector2(0.0, radius), Color(INK, 0.85), 3.0, true)
	draw_circle(foot, 3.0, Color(INK, 0.85))
	draw_circle(head, radius + 2.0, Color(INK, 0.9))
	draw_circle(head, radius, tint)
	var label := str(id)
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
	draw_string(font, (head as Vector2) + Vector2(-text_size.x * 0.5, 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	if lit:
		var lines: Array[String] = [_short(String(note.get("text", "")), 70)]
		if String(note.get("reply", "")) != "":
			lines.append("Reply: " + _short(String(note.get("reply", "")), 64))
		var at := (head as Vector2) + Vector2(radius + 10.0, -6.0)
		var width := lines.reduce(func(w: float, line: String) -> float: return maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x), 0.0)
		draw_rect(Rect2(at - Vector2(8, 18), Vector2(width + 16, 22.0 * lines.size() + 8)), Color(INK, 0.86))
		for k in lines.size():
			draw_string(font, at + Vector2(0, 22.0 * k), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, PAPER if k == 0 else DONE)


static func _short(text: String, limit: int) -> String:
	var line := text.replace("\n", " ")
	return line if line.length() <= limit else line.substr(0, limit - 1) + "…"


static func vec(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return Vector3.ZERO


static func stamp_pin(image: Image, at: Vector2, tint: Color) -> void:
	var radius := maxf(8.0, image.get_width() / 120.0)
	var head := at + Vector2(0.0, -radius * 2.6)
	for y in range(int(head.y - radius - 3), int(at.y + 4)):
		for x in range(int(head.x - radius - 3), int(head.x + radius + 4)):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var p := Vector2(x, y)
			var d := p.distance_to(head)
			if d <= radius:
				image.set_pixel(x, y, tint)
			elif d <= radius + 2.5:
				image.set_pixel(x, y, INK)
			elif absf(x - at.x) <= 1.5 and y > head.y and y <= at.y + 3:
				image.set_pixel(x, y, INK)
