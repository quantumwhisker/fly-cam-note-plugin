class_name FlyNotesSettings
extends RefCounted

const TOGGLE_KEY := "fly_notes/toggle_key"
const SPEED := "fly_notes/speed"
const FOLDER := "fly_notes/folder"
const IN_EXPORTS := "fly_notes/in_exports"
const DEFAULTS := {TOGGLE_KEY: KEY_F10, SPEED: 10.0, FOLDER: "res://notes", IN_EXPORTS: false}


static func declare() -> void:
	DEFAULTS.keys().map(func(name: String) -> void:
		if not ProjectSettings.has_setting(name):
			ProjectSettings.set_setting(name, DEFAULTS[name])
		ProjectSettings.set_initial_value(name, DEFAULTS[name]))


static func value(name: String) -> Variant:
	return ProjectSettings.get_setting(name, DEFAULTS[name])


static func enabled() -> bool:
	if not OS.has_feature("template"):
		return true
	if bool(value(IN_EXPORTS)):
		return true
	if OS.has_feature("web"):
		var query: Variant = JavaScriptBridge.eval("window.location.search", true)
		return query is String and ((query as String).contains("notes") or (query as String).contains("debug"))
	return false


static func folder() -> String:
	return "user://fly_notes" if OS.has_feature("template") else String(value(FOLDER))
