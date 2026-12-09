class_name FlyNotesList
extends PanelContainer

signal go(note: Dictionary)
signal edit(note: Dictionary)
signal status_changed(note: Dictionary, status: String)
signal deleted(note: Dictionary)
signal closed

const WIDTH := 520.0

var heading: Label
var scope_button: Button
var rows: VBoxContainer
var scene := ""
var everywhere := false
var notes: Array[Dictionary] = []
var sure := -1


func _ready() -> void:
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	heading = FlyNotesLook.label("Notes", FlyNotesLook.ACCENT, 18)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	scope_button = FlyNotesLook.button("All scenes", func() -> void:
		everywhere = not everywhere
		fill(notes, scene))
	top.add_child(scope_button)
	top.add_child(FlyNotesLook.button("Close", func() -> void: closed.emit()))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 8)
	scroll.add_child(rows)
	column.add_child(FlyNotesLook.label("Tab or Esc closes", FlyNotesLook.MUTED, 14))


func open(all_notes: Array[Dictionary], current_scene: String) -> void:
	sure = -1
	visible = true
	var view := get_viewport_rect().size
	position = Vector2(view.x - WIDTH - 24.0, 24.0)
	size = Vector2(WIDTH, view.y - 48.0)
	fill(all_notes, current_scene)


func fill(all_notes: Array[Dictionary], current_scene: String) -> void:
	notes = all_notes
	scene = current_scene
	scope_button.text = "This scene" if everywhere else "All scenes"
	rows.get_children().map(func(c: Node) -> void: c.queue_free())
	var shown := notes.filter(func(n: Dictionary) -> bool: return everywhere or String(n.get("scene", "")) == scene)
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_open: bool = a.get("status", "open") == "open"
		var b_open: bool = b.get("status", "open") == "open"
		return a_open if a_open != b_open else int(a.get("id", 0)) > int(b.get("id", 0)))
	var open_count := shown.filter(func(n: Dictionary) -> bool: return n.get("status", "open") == "open").size()
	heading.text = "Notes   %d open of %d" % [open_count, shown.size()]
	if shown.is_empty():
		rows.add_child(FlyNotesLook.label("No notes yet. Aim at something and press N.", FlyNotesLook.MUTED))
	shown.map(func(n: Dictionary) -> void: rows.add_child(_row(n)))


func _row(note: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", FlyNotesLook.box(Color(0.14, 0.15, 0.18), 8, 10.0))
	var column := VBoxContainer.new()
	card.add_child(column)
	var status := String(note.get("status", "open"))
	var title := FlyNotesLook.label("#%d   %s   %s" % [int(note.get("id", 0)), status, String(note.get("created", "")).replace("T", " ").substr(0, 16)], FlyNotesOverlay.colour(note), 14)
	column.add_child(title)
	var body := FlyNotesLook.label(String(note.get("text", "")))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.max_lines_visible = 3
	body.custom_minimum_size = Vector2(WIDTH - 80.0, 0.0)
	column.add_child(body)
	if String(note.get("reply", "")) != "":
		var answer := FlyNotesLook.label("Reply: " + String(note.get("reply", "")), FlyNotesOverlay.DONE, 14)
		answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		answer.custom_minimum_size = Vector2(WIDTH - 80.0, 0.0)
		column.add_child(answer)
	if String(note.get("scene", "")) != scene:
		column.add_child(FlyNotesLook.label(String(note.get("scene", "")), FlyNotesLook.MUTED, 13))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	column.add_child(buttons)
	var here := String(note.get("scene", "")) == scene
	var go_button := FlyNotesLook.button("Go there", func() -> void: go.emit(note))
	go_button.disabled = not here
	buttons.add_child(go_button)
	buttons.add_child(FlyNotesLook.button("Edit", func() -> void: edit.emit(note)))
	buttons.add_child(FlyNotesLook.button("Reopen" if status != "open" else "Done", func() -> void: status_changed.emit(note, "open" if status != "open" else "done")))
	var id := int(note.get("id", 0))
	var remove := Button.new()
	remove.text = "Delete"
	remove.pressed.connect(func() -> void:
		if sure != id:
			sure = id
			remove.text = "Really?"
			return
		deleted.emit(note))
	buttons.add_child(remove)
	return card
