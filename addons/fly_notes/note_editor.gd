class_name FlyNotesEditor
extends PanelContainer

signal saved(text: String)
signal cancelled
signal status_changed(status: String)
signal deleted

const WIDTH := 640.0

var heading: Label
var reply: Label
var field: TextEdit
var done_button: Button
var delete_button: Button
var note := {}
var sure := false


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(WIDTH, 0.0)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	heading = FlyNotesLook.label("", FlyNotesLook.ACCENT, 17)
	column.add_child(heading)
	reply = FlyNotesLook.label("", FlyNotesOverlay.DONE)
	reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(reply)
	field = TextEdit.new()
	field.custom_minimum_size = Vector2(WIDTH - 36.0, 150.0)
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.placeholder_text = "What should change here?"
	column.add_child(field)
	column.add_child(FlyNotesLook.label("Enter saves   Shift+Enter new line   Esc cancels", FlyNotesLook.MUTED, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	column.add_child(row)
	row.add_child(FlyNotesLook.button("Save", func() -> void: saved.emit(field.text.strip_edges())))
	row.add_child(FlyNotesLook.button("Cancel", func() -> void: cancelled.emit()))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	done_button = FlyNotesLook.button("Mark done", func() -> void: status_changed.emit("open" if note.get("status", "open") != "open" else "done"))
	row.add_child(done_button)
	delete_button = FlyNotesLook.button("Delete", _delete)
	row.add_child(delete_button)


func open(for_note: Dictionary, fresh: bool) -> void:
	note = for_note
	sure = false
	delete_button.text = "Delete"
	var on: Dictionary = note.get("on", {})
	var place := "on " + String(on.get("node", "")).get_file() if not on.is_empty() else "in the air"
	var near: Array = note.get("near", [])
	if not near.is_empty():
		place += ", near " + String((near[0] as Dictionary).get("node", "")).get_file()
	heading.text = "%s #%d   %s" % ["New note" if fresh else "Note", int(note.get("id", 0)), place]
	reply.text = ("Reply: " + String(note.get("reply", ""))) if String(note.get("reply", "")) != "" else ""
	reply.visible = reply.text != ""
	field.text = String(note.get("text", ""))
	done_button.visible = not fresh
	delete_button.visible = not fresh
	done_button.text = "Mark done" if note.get("status", "open") == "open" else "Reopen"
	visible = true
	reset_size()
	position = Vector2((get_viewport_rect().size.x - size.x) * 0.5, get_viewport_rect().size.y - size.y - 40.0)
	field.grab_focus.call_deferred()
	field.set_caret_line.call_deferred(field.get_line_count() - 1)
	field.set_caret_column.call_deferred(field.get_line(field.get_line_count() - 1).length())


func text() -> String:
	return field.text.strip_edges()


func _delete() -> void:
	if not sure:
		sure = true
		delete_button.text = "Really delete?"
		return
	deleted.emit()
