extends Node3D

var clock := 0.0


func _process(delta: float) -> void:
	clock += delta
	($Crate as Node3D).rotation.y = clock * 0.5


func fly_notes_context() -> Dictionary:
	return {"demo clock": snappedf(clock, 0.1)}
