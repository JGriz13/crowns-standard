class_name CameraRig
extends Node3D
## Orthographic isometric camera. WASD/arrows pan, Q/E rotate 90°, mouse wheel zooms.

const PITCH := 35.264  # true isometric angle
const DISTANCE := 40.0
const PAN_SPEED := 1.2  # in camera-size units per second

var camera: Camera3D
var rim: DirectionalLight3D
var _yaw := 45.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 21.0
	camera.near = 0.1
	camera.far = 200.0
	add_child(camera)
	camera.rotation_degrees = Vector3(-PITCH, 0, 0)
	camera.position = Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH))) * DISTANCE
	rotation_degrees.y = _yaw
	# The edge light: always behind the figures as seen from here, so they stand out from the ground.
	# It reaches nothing but the figures.
	rim = DirectionalLight3D.new()
	rim.light_cull_mask = UnitModel.RIM_LAYER
	rim.light_energy = 1.5  # set per land when a map loads
	rim.light_specular = 0.6
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(rim)
	rim.basis = Basis.looking_at(Vector3(0.40, -0.55, 1.0))


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.z -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.z += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1
	if dir != Vector3.ZERO:
		position += (transform.basis * dir).normalized() * camera.size * PAN_SPEED * delta


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = clampf(camera.size - 1.0, 6.0, 36.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = clampf(camera.size + 1.0, 6.0, 36.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_Q:
			_rotate_by(-90.0)
		elif event.physical_keycode == KEY_E:
			_rotate_by(90.0)


func _rotate_by(deg: float) -> void:
	_yaw += deg
	create_tween().tween_property(self, "rotation_degrees:y", _yaw, 0.25).set_trans(Tween.TRANS_SINE)
