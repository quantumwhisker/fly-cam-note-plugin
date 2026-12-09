extends Node

signal entered
signal left
signal note_saved(note: Dictionary)

const LAYER := 128
const PREFS := "user://fly_notes.cfg"
const WATCH := 1.5
const AIR := 8.0

var context_provider := Callable()
var on := false
var camera: FlyNotesCamera
var store: FlyNotesStore
var ray := FlyNotesRay.new()
var layer: CanvasLayer
var overlay: FlyNotesOverlay
var editor: FlyNotesEditor
var list: FlyNotesList
var game_camera: Camera3D
var was_paused := false
var was_mouse := Input.MOUSE_MODE_VISIBLE
var pending := {}
var pending_shot: Image
var watch_clock := 0.0
var last_reach := -1.0
var busy := false
var hidden_layers: Array[CanvasLayer] = []
var game_ui := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if not FlyNotesSettings.enabled():
		set_process_input(false)


func toggle_key() -> int:
	return int(FlyNotesSettings.value(FlyNotesSettings.TOGGLE_KEY))


func enter() -> void:
	if on or get_viewport().get_camera_3d() == null:
		return
	_build()
	on = true
	store = FlyNotesStore.new(FlyNotesSettings.folder())
	game_camera = get_viewport().get_camera_3d()
	was_paused = get_tree().paused
	was_mouse = Input.mouse_mode
	get_tree().paused = true
	camera.speed = _saved_speed()
	camera.take_view(game_camera)
	camera.current = true
	camera.frozen = false
	layer.visible = true
	game_ui = false
	hidden_layers.assign(get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(c: CanvasLayer) -> bool: return c.visible and c != layer))
	hidden_layers.map(func(c: CanvasLayer) -> void: c.visible = false)
	_refresh()
	_help()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().root.move_child(self, -1)
	set_process(true)
	overlay.say("Fly Notes: %d open notes here" % _here().filter(func(n: Dictionary) -> bool: return n.get("status", "open") == "open").size())
	entered.emit()


func leave() -> void:
	if not on:
		return
	_close_panels()
	_save_speed()
	camera.current = false
	if is_instance_valid(game_camera):
		game_camera.current = true
	get_tree().paused = was_paused
	Input.mouse_mode = was_mouse
	layer.visible = false
	hidden_layers.filter(func(c: CanvasLayer) -> bool: return is_instance_valid(c)).map(func(c: CanvasLayer) -> void: c.visible = true)
	hidden_layers.clear()
	on = false
	set_process(false)
	left.emit()


func pin() -> void:
	if busy:
		return
	var aimed := overlay.pin_under(_middle())
	if aimed >= 0:
		_edit(store.find(aimed), false)
		return
	busy = true
	var hit := ray.cast(camera, _middle(), [self])
	var forward := -camera.global_basis.z
	var reach := last_reach if last_reach > 0.0 else camera.speed * AIR
	var point: Vector3 = hit.get("position", camera.global_position + forward * reach)
	if not hit.is_empty():
		last_reach = float(hit["distance"])
	var normal: Vector3 = hit.get("normal", -forward)
	pending = {
		"id": store.next_id(),
		"created": Time.get_datetime_string_from_system(false, true),
		"scene": _scene_path(),
		"point": _list(point),
		"normal": _list(normal),
		"surface": not hit.is_empty(),
		"on": describe(hit.get("node")) if not hit.is_empty() else {},
		"near": (hit.get("near", []) as Array).map(func(n: Node) -> Dictionary: return describe(n)),
		"camera": {"position": _list(camera.global_position), "forward": _list(forward), "fov": camera.fov},
		"context": _context(),
		"status": "open",
		"text": "",
		"reply": "",
	}
	overlay.clean = true
	overlay.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	pending_shot = get_viewport().get_texture().get_image()
	overlay.clean = false
	var scale := pending_shot.get_width() / overlay.size.x
	FlyNotesOverlay.stamp_pin(pending_shot, camera.unproject_position(point) * scale, FlyNotesOverlay.OPEN)
	busy = false
	_edit(pending, true)


func describe(node: Variant) -> Dictionary:
	if not node is Node:
		return {}
	var found := node as Node
	var scene := get_tree().current_scene
	var where := String(scene.get_path_to(found)) if scene != null and (scene == found or scene.is_ancestor_of(found)) else String(found.get_path())
	var source := ""
	var walk := found
	while walk != null and walk != scene and source == "":
		source = walk.scene_file_path
		walk = walk.get_parent()
	if source == "" and found is MeshInstance3D and (found as MeshInstance3D).mesh != null:
		source = (found as MeshInstance3D).mesh.resource_path.get_slice("::", 0)
	return {"node": where, "source": source}


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.physical_keycode == toggle_key() or key.keycode == toggle_key()):
		get_viewport().set_input_as_handled()
		if on:
			leave()
		else:
			enter()
		return
	if not on:
		return
	if editor.visible:
		_editor_input(event)
		return
	if list.visible:
		if key != null and key.pressed and (key.keycode == KEY_TAB or key.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			_close_panels()
		elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			_close_panels()
		return
	_fly_input(event)
	get_viewport().set_input_as_handled()


func _fly_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.turn((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and event.pressed:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camera.faster(1)
				_help()
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.faster(-1)
				_help()
			MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					pin()
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_N, KEY_ENTER:
				pin()
			KEY_TAB:
				_open_list()
			KEY_H:
				overlay.show_pins = not overlay.show_pins
				overlay.say("Pins shown" if overlay.show_pins else "Pins hidden")
			KEY_U:
				game_ui = not game_ui
				hidden_layers.filter(func(c: CanvasLayer) -> bool: return is_instance_valid(c)).map(func(c: CanvasLayer) -> void: c.visible = game_ui)
				overlay.say("Game UI shown" if game_ui else "Game UI hidden")
			KEY_ESCAPE:
				leave()
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				pin()
			JOY_BUTTON_Y:
				_open_list()
			JOY_BUTTON_B:
				leave()


func _editor_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cancel()
	elif (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and not key.shift_pressed:
		get_viewport().set_input_as_handled()
		_save(editor.text())


func _process(delta: float) -> void:
	overlay.camera = camera
	overlay.hover = overlay.pin_under(_middle()) if not editor.visible and not list.visible else overlay.hover
	watch_clock += delta
	if watch_clock < WATCH or editor.visible:
		return
	watch_clock = 0.0
	if store.changed_on_disk():
		store.load_notes()
		_refresh()
		overlay.say("Notes changed on disk: reloaded")


func _edit(note: Dictionary, fresh: bool) -> void:
	if note.is_empty():
		return
	camera.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	list.visible = false
	editor.open(note, fresh)


func _save(text: String) -> void:
	var fresh := not pending.is_empty() and int(pending.get("id", 0)) == int(editor.note.get("id", -1))
	if text == "" and fresh:
		_cancel()
		return
	var note: Dictionary = pending if fresh else store.find(int(editor.note.get("id", 0)))
	note["text"] = text
	note["edited"] = Time.get_datetime_string_from_system(false, true)
	if fresh:
		note["shot"] = store.save_shot(int(note["id"]), pending_shot)
		store.add(note)
		overlay.say("Note #%d saved in %s" % [int(note["id"]), FlyNotesSettings.folder().trim_prefix("res://").path_join(FlyNotesStore.DIGEST)])
	else:
		store.save()
		overlay.say("Note #%d updated" % int(note["id"]))
	pending = {}
	pending_shot = null
	note_saved.emit(note)
	_refresh()
	_back_to_flying()


func _cancel() -> void:
	pending = {}
	pending_shot = null
	_back_to_flying()


func _set_status(note: Dictionary, status: String) -> void:
	var stored := store.find(int(note.get("id", 0)))
	if stored.is_empty():
		return
	stored["status"] = status
	store.save()
	_refresh()
	overlay.say("Note #%d %s" % [int(stored["id"]), "reopened" if status == "open" else "marked " + status])


func _delete(note: Dictionary) -> void:
	store.remove(int(note.get("id", 0)))
	_refresh()
	overlay.say("Note #%d deleted" % int(note.get("id", 0)))


func _open_list() -> void:
	camera.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	list.open(store.notes, _scene_path())


func _close_panels() -> void:
	editor.visible = false
	list.visible = false
	_back_to_flying()


func _back_to_flying() -> void:
	editor.visible = false
	if list.visible:
		list.fill(store.notes, _scene_path())
		return
	camera.frozen = false
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	overlay.notes = _here()
	if list.visible:
		list.fill(store.notes, _scene_path())


func _here() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	found.assign(store.notes.filter(func(n: Dictionary) -> bool: return String(n.get("scene", "")) == _scene_path()))
	return found


func _help() -> void:
	overlay.help = "FLY NOTES   speed %s   WASD + Q/E move   Shift fast   wheel speed   N or click: pin a note   Tab: notes   H: pins   U: game UI   %s or Esc: back to the game" % [String.num(camera.speed, 1), OS.get_keycode_string(toggle_key())]


func _middle() -> Vector2:
	return overlay.size * 0.5 if overlay != null else get_viewport().get_visible_rect().size * 0.5


func _scene_path() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func _context() -> Dictionary:
	var found := {}
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"fly_notes_context"):
		var given: Variant = scene.call(&"fly_notes_context")
		if given is Dictionary:
			found.merge(given)
	if context_provider.is_valid():
		var given: Variant = context_provider.call()
		if given is Dictionary:
			found.merge(given, true)
	return found


func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _saved_speed() -> float:
	var prefs := ConfigFile.new()
	prefs.load(PREFS)
	return float(prefs.get_value("fly", "speed", FlyNotesSettings.value(FlyNotesSettings.SPEED)))


func _save_speed() -> void:
	var prefs := ConfigFile.new()
	prefs.load(PREFS)
	prefs.set_value("fly", "speed", camera.speed)
	prefs.save(PREFS)


func _build() -> void:
	if layer != null:
		return
	camera = FlyNotesCamera.new()
	camera.name = &"FlyNotesCamera"
	add_child(camera)
	layer = CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var holder := Control.new()
	holder.theme = FlyNotesLook.theme()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(holder)
	overlay = FlyNotesOverlay.new()
	holder.add_child(overlay)
	editor = FlyNotesEditor.new()
	holder.add_child(editor)
	editor.saved.connect(_save)
	editor.cancelled.connect(_cancel)
	editor.status_changed.connect(func(status: String) -> void:
		_set_status(editor.note, status)
		_back_to_flying())
	editor.deleted.connect(func() -> void:
		_delete(editor.note)
		_back_to_flying())
	list = FlyNotesList.new()
	holder.add_child(list)
	list.closed.connect(_close_panels)
	list.go.connect(func(note: Dictionary) -> void:
		var eye: Dictionary = note.get("camera", {})
		camera.look_at_view(FlyNotesOverlay.vec(eye.get("position", [])), FlyNotesOverlay.vec(eye.get("forward", [0, 0, -1])))
		_close_panels())
	list.edit.connect(func(note: Dictionary) -> void: _edit(store.find(int(note.get("id", 0))), false))
	list.status_changed.connect(_set_status)
	list.deleted.connect(_delete)
	layer.visible = false
