@tool
extends EditorPlugin

const AUTOLOAD := "FlyNotes"
const PATH := "res://addons/fly_notes/fly_notes.gd"


func _enable_plugin() -> void:
	add_autoload_singleton(AUTOLOAD, PATH)
	FlyNotesSettings.declare()
	ProjectSettings.save()


func _disable_plugin() -> void:
	remove_autoload_singleton(AUTOLOAD)
