extends Camera

export(float) var move_speed = 4.0
export(float) var mouse_sensitivity = 0.003

var _yaw = 0.0
var _pitch = 0.0

func _ready():
	_yaw = rotation.y
	_pitch = rotation.x

func _input(event):
	if event is InputEventMouseMotion && Input.is_mouse_button_pressed(BUTTON_RIGHT):
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, -PI / 2.0 + 0.01, PI / 2.0 - 0.01)
		rotation = Vector3(_pitch, _yaw, 0)

func _process(delta):
	var dir = Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= transform.basis.z
	if Input.is_key_pressed(KEY_S): dir += transform.basis.z
	if Input.is_key_pressed(KEY_A): dir -= transform.basis.x
	if Input.is_key_pressed(KEY_D): dir += transform.basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP
	
	if dir != Vector3.ZERO:
		var speed = move_speed * (2.5 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		translation += dir.normalized() * speed * delta
