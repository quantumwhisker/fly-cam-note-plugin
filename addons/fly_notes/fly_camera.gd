class_name FlyNotesCamera
extends Camera3D

const LOOK := 0.0025
const STICK_LOOK := 2.6
const DEAD := 0.18
const FAST := 4.0
const SLOW := 0.25
const EASE := 10.0
const STEP := 1.25

var speed := 10.0
var yaw := 0.0
var pitch := 0.0
var velocity := Vector3.ZERO
var frozen := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS


func take_view(from: Camera3D) -> void:
	if from != null:
		global_transform = from.global_transform
		fov = from.fov
		near = from.near
		far = maxf(from.far, 4000.0)
		keep_aspect = from.keep_aspect
		cull_mask = from.cull_mask
		environment = from.environment
		attributes = from.attributes
	var forward := -global_basis.z
	yaw = atan2(-forward.x, -forward.z)
	pitch = asin(clampf(forward.y, -1.0, 1.0))
	velocity = Vector3.ZERO
	_apply()


func look_at_view(position_value: Vector3, forward: Vector3) -> void:
	global_position = position_value
	yaw = atan2(-forward.x, -forward.z)
	pitch = asin(clampf(forward.normalized().y, -1.0, 1.0))
	velocity = Vector3.ZERO
	_apply()


func turn(relative: Vector2) -> void:
	yaw -= relative.x * LOOK
	pitch = clampf(pitch - relative.y * LOOK, -1.55, 1.55)
	_apply()


func faster(steps: int) -> void:
	speed = clampf(speed * pow(STEP, steps), 0.05, 100000.0)


func _process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > DEAD:
		yaw -= stick.x * STICK_LOOK * delta
		pitch = clampf(pitch - stick.y * STICK_LOOK * delta, -1.55, 1.55)
		_apply()
	var wish := Vector3(_axis(KEY_D, KEY_A) + _stick(JOY_AXIS_LEFT_X), _axis(KEY_E, KEY_Q) + _axis(KEY_SPACE, KEY_C) + Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), _axis(KEY_S, KEY_W) + _stick(JOY_AXIS_LEFT_Y))
	wish.x += _axis(KEY_RIGHT, KEY_LEFT)
	wish.z += _axis(KEY_DOWN, KEY_UP)
	var rate := speed * (FAST if Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) else 1.0) * (SLOW if Input.is_physical_key_pressed(KEY_ALT) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER) else 1.0)
	var flat := Basis(Vector3.UP, yaw)
	var target := (global_basis * Vector3(wish.x, 0.0, wish.z) + flat * Vector3(0.0, wish.y, 0.0)).limit_length(1.0) * rate
	velocity = velocity.lerp(target, clampf(EASE * delta, 0.0, 1.0))
	global_position += velocity * delta


func _apply() -> void:
	global_basis = Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)


func _axis(positive: Key, negative: Key) -> float:
	return (1.0 if Input.is_physical_key_pressed(positive) else 0.0) - (1.0 if Input.is_physical_key_pressed(negative) else 0.0)


func _stick(axis: JoyAxis) -> float:
	var value := Input.get_joy_axis(0, axis)
	return value if absf(value) > DEAD else 0.0
