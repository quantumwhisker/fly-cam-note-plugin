class_name FlyNotesStore
extends RefCounted

const VERSION := 1
const FILE := "notes.json"
const DIGEST := "NOTES.md"
const SHOTS := "shots"
const SHOT_WIDTH := 1280

var root := ""
var notes: Array[Dictionary] = []
var stamp := 0


func _init(folder: String) -> void:
	root = ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(root.path_join(SHOTS))
	var ignore := root.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		FileAccess.open(ignore, FileAccess.WRITE).store_string("")
	load_notes()


func path(name: String) -> String:
	return root.path_join(name)


func load_notes() -> void:
	stamp = _modified()
	var text := FileAccess.get_file_as_string(path(FILE))
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	notes.clear()
	if parsed is Dictionary and (parsed as Dictionary).get("notes") is Array:
		((parsed as Dictionary)["notes"] as Array).filter(func(n: Variant) -> bool: return n is Dictionary).map(func(n: Dictionary) -> void:
			n["id"] = int(n.get("id", 0))
			notes.append(n))


func changed_on_disk() -> bool:
	return _modified() != stamp


func save() -> void:
	var file := FileAccess.open(path(FILE), FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": VERSION, "game": String(ProjectSettings.get_setting("application/config/name", "")), "notes": notes}, "  ", false) + "\n")
	file.close()
	FileAccess.open(path(DIGEST), FileAccess.WRITE).store_string(digest())
	stamp = _modified()


func next_id() -> int:
	return notes.reduce(func(top: int, n: Dictionary) -> int: return maxi(top, int(n.get("id", 0))), 0) + 1


func find(id: int) -> Dictionary:
	var found := notes.filter(func(n: Dictionary) -> bool: return int(n.get("id", 0)) == id)
	return found[0] if not found.is_empty() else {}


func add(note: Dictionary) -> void:
	notes.append(note)
	save()


func remove(id: int) -> void:
	notes.assign(notes.filter(func(n: Dictionary) -> bool: return int(n.get("id", 0)) != id))
	var shot := path(SHOTS.path_join("%d.jpg" % id))
	if FileAccess.file_exists(shot):
		DirAccess.remove_absolute(shot)
	save()


func save_shot(id: int, image: Image) -> String:
	if image.get_width() > SHOT_WIDTH:
		image.resize(SHOT_WIDTH, int(image.get_height() * SHOT_WIDTH / float(image.get_width())), Image.INTERPOLATE_LANCZOS)
	var name := SHOTS.path_join("%d.jpg" % id)
	image.save_jpg(path(name), 0.86)
	return name


func digest() -> String:
	var open := notes.filter(func(n: Dictionary) -> bool: return n.get("status", "open") == "open")
	var rest := notes.filter(func(n: Dictionary) -> bool: return n.get("status", "open") != "open")
	var lines: Array[String] = ["# Notes", "",
		"Pinned in the game with Fly Notes. Each note is feedback from a player for the agent working on the game: the text, where it was pinned, what it sits on, a screenshot of the view.",
		"Answer a note by setting its \"status\" (\"done\" or \"wontfix\") and \"reply\" in notes.json, or with `python3 addons/fly_notes/notes.py done <id> \"what changed\"`. The game shows the reply on the pin.",
		"", "## Open (%d)" % open.size(), ""]
	open.map(func(n: Dictionary) -> void: lines.append_array(entry(n)))
	lines.append_array(["## Answered (%d)" % rest.size(), ""])
	rest.map(func(n: Dictionary) -> void: lines.append_array(entry(n)))
	return "\n".join(lines) + "\n"


static func entry(n: Dictionary) -> Array[String]:
	var out: Array[String] = ["### #%d · %s · %s" % [int(n.get("id", 0)), n.get("status", "open"), n.get("created", "")], ""]
	for line in String(n.get("text", "")).split("\n"):
		out.append("> " + line)
	out.append("")
	out.append("- Scene: `%s`" % n.get("scene", ""))
	var on: Dictionary = n.get("on", {})
	if not on.is_empty():
		out.append("- On: `%s`%s" % [on.get("node", ""), (" from `%s`" % on.get("source")) if String(on.get("source", "")) != "" else ""])
	var near: Array = n.get("near", [])
	if not near.is_empty():
		out.append("- Near: " + ", ".join(near.map(func(m: Dictionary) -> String: return "`%s`%s" % [m.get("node", ""), (" (`%s`)" % m.get("source")) if String(m.get("source", "")) != "" else ""])))
	out.append("- Point: %s, normal %s%s" % [_vec(n.get("point", [])), _vec(n.get("normal", [])), "" if n.get("surface", true) else " (in the air, no surface under the crosshair)"])
	var eye: Dictionary = n.get("camera", {})
	if not eye.is_empty():
		out.append("- Camera: at %s looking %s" % [_vec(eye.get("position", [])), _vec(eye.get("forward", []))])
	var context: Dictionary = n.get("context", {})
	if not context.is_empty():
		out.append("- Context: " + ", ".join(context.keys().map(func(k: Variant) -> String: return "%s %s" % [k, context[k]])))
	if String(n.get("shot", "")) != "":
		out.append("- Shot: `%s`" % n.get("shot"))
	if String(n.get("reply", "")) != "":
		out.append("- Reply: " + String(n.get("reply")).replace("\n", " "))
	out.append("")
	return out


static func _vec(v: Variant) -> String:
	if not v is Array or (v as Array).size() < 3:
		return "?"
	return "(%.1f, %.1f, %.1f)" % [float(v[0]), float(v[1]), float(v[2])]


func _modified() -> int:
	return FileAccess.get_modified_time(path(FILE)) if FileAccess.file_exists(path(FILE)) else 0
