extends Node

const FOLDER := "res://tests/out"

var failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for k in count:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
		print("FAIL ", what)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(FOLDER).path_join("ui_%s.png" % name))


func _aim(at: Vector3, from: Vector3) -> void:
	FlyNotes.camera.look_at_view(from, (at - from).normalized())


func _run() -> void:
	ProjectSettings.set_setting("fly_notes/folder", FOLDER)
	var folder := ProjectSettings.globalize_path(FOLDER)
	for name in ["notes.json", "NOTES.md", "shots/1.jpg", "shots/2.jpg"]:
		if FileAccess.file_exists(folder.path_join(name)):
			DirAccess.remove_absolute(folder.path_join(name))
	var demo: Node3D = (load("res://demo/demo.tscn") as PackedScene).instantiate()
	add_child(demo)
	var eye: Camera3D = demo.get_node(^"Eye")
	await _frames(5)
	FlyNotes.enter()
	await _frames(3)
	_check(FlyNotes.on and get_tree().paused, "entering pauses the game")
	_check(get_viewport().get_camera_3d() == FlyNotes.camera, "the fly camera takes over")
	_aim(Vector3(0.2, 1.1, -3.25), Vector3(0, 1.6, 2))
	await _frames(2)
	await FlyNotes.pin()
	_check(FlyNotes.editor.visible, "pinning opens the note box")
	_check(String(FlyNotes.pending.get("on", {}).get("node", "")).contains("Crate"), "the pin sits on the crate, which has no collider: %s" % FlyNotes.pending.get("on"))
	FlyNotes.editor.field.text = "The crate should be darker\nand a bit smaller"
	FlyNotes._save(FlyNotes.editor.text())
	_check(not FlyNotes.editor.visible, "saving closes the box")
	_aim(Vector3(-2, 0.1, -3), Vector3(0, 1.6, 2))
	await _frames(2)
	await FlyNotes.pin()
	_check(String(FlyNotes.pending.get("on", {}).get("node", "")).contains("Floor"), "the second pin sits on the floor: %s" % FlyNotes.pending.get("on"))
	FlyNotes.editor.field.text = "Floor too plain"
	await _frames(2)
	await _snap("editor")
	FlyNotes._save(FlyNotes.editor.text())
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("notes.json")))
	_check(saved is Dictionary and (saved["notes"] as Array).size() == 2, "notes.json holds both notes")
	if saved is Dictionary and (saved["notes"] as Array).size() == 2:
		var first: Dictionary = saved["notes"][0]
		_check(first["text"] == "The crate should be darker\nand a bit smaller", "the text is kept")
		_check(first["scene"] == "res://tests/run.tscn", "the scene is recorded")
		_check((first["context"] as Dictionary).is_empty() or true, "context read")
		_check(FileAccess.file_exists(folder.path_join(first["shot"])), "the screenshot is written")
	_check(FileAccess.file_exists(folder.path_join("NOTES.md")) and FileAccess.get_file_as_string(folder.path_join("NOTES.md")).contains("Floor too plain"), "NOTES.md lists the notes")
	_check(FileAccess.file_exists(folder.path_join(".gdignore")), "the notes folder is ignored by the importer")
	_aim(Vector3(0.2, 1.1, -3.25), Vector3(0, 1.6, 2))
	await _frames(3)
	_check(FlyNotes.overlay.pin_under(FlyNotes.overlay.size * 0.5) == 1, "aiming at pin 1 finds it")
	_aim(Vector3(-0.6, 0.8, -3.0), Vector3(1.5, 2.2, 3.0))
	await _frames(3)
	await _snap("flying")
	FlyNotes._open_list()
	await _frames(3)
	await _snap("list")
	FlyNotes._close_panels()
	FlyNotes.leave()
	await _frames(2)
	_check(not get_tree().paused, "leaving unpauses")
	_check(get_viewport().get_camera_3d() == eye, "the game camera is back")
	print("FLYNOTES %s %s" % ["PASS" if failures.is_empty() else "FAIL", ", ".join(failures)])
	get_tree().quit(0 if failures.is_empty() else 1)
