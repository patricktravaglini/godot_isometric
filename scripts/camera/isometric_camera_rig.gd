class_name IsometricCameraRig
extends Node3D

signal camera_mode_changed(is_ortho: bool)

@export var target_path: NodePath
@export var follow_speed: float = 8.0
@export var yaw_degrees: float = 45.0
@export var pitch_degrees: float = -42.0
@export var yaw_rotate_speed: float = 135.0
@export var pitch_rotate_speed: float = 65.0
@export var lock_on_yaw_speed: float = 5.5
@export var lock_on_pitch_degrees: float = -34.0
@export var min_pitch_degrees: float = -62.0
@export var max_pitch_degrees: float = -24.0
@export var mouse_rotate_sensitivity: float = 0.25
@export var camera_distance: float = 19.0
@export var perspective_fov: float = 34.0
@export var ortho_size: float = 15.0
@export var use_orthographic: bool = false

var _target: Node3D
var _pivot: Node3D
var _boom: Node3D
var _camera: Camera3D
var _mouse_rotating: bool = false


func _ready() -> void:
	_ensure_hierarchy()
	_apply_rig_settings()
	_resolve_target()
	if _target != null:
		global_position = _target.global_position
	camera_mode_changed.emit(use_orthographic)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera_mode"):
		toggle_camera_mode()
	elif GameState.is_ui_open:
		_mouse_rotating = false
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mouse_rotating = mb.pressed
	elif event is InputEventMouseMotion and _mouse_rotating:
		var locked: Node3D = _target.get("locked_target") as Node3D if _target != null else null
		if locked != null and is_instance_valid(locked):
			return
		var mm: InputEventMouseMotion = event
		yaw_degrees = wrapf(yaw_degrees - mm.relative.x * mouse_rotate_sensitivity, -180.0, 180.0)
		pitch_degrees = clampf(pitch_degrees - mm.relative.y * mouse_rotate_sensitivity * 0.65, min_pitch_degrees, max_pitch_degrees)
		_apply_rig_rotation()


func _physics_process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_resolve_target()
		if _target == null:
			return

	var locked: Node3D = _target.get("locked_target") as Node3D
	var is_locked: bool = (locked != null and is_instance_valid(locked))

	if is_locked:
		# In Lock-On la rotazione manuale e' bloccata (Stick DX cambia bersaglio)
		# e la camera segue dolcemente dietro le spalle del giocatore verso il bersaglio.
		_mouse_rotating = false
		var to_locked: Vector3 = locked.global_position - _target.global_position
		to_locked.y = 0.0
		if to_locked.length_squared() > 0.05:
			var desired_yaw_rad: float = atan2(-to_locked.x, -to_locked.z)
			var cur_yaw_rad: float = deg_to_rad(yaw_degrees)
			var w_rot: float = 1.0 - exp(-lock_on_yaw_speed * delta)
			yaw_degrees = wrapf(rad_to_deg(lerp_angle(cur_yaw_rad, desired_yaw_rad, w_rot)), -180.0, 180.0)
			pitch_degrees = lerpf(pitch_degrees, lock_on_pitch_degrees, w_rot * 0.65)
			_apply_rig_rotation()
	elif not GameState.is_ui_open:
		var stick: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length_squared() > 0.001:
			yaw_degrees = wrapf(yaw_degrees - stick.x * yaw_rotate_speed * delta, -180.0, 180.0)
			pitch_degrees = clampf(pitch_degrees - stick.y * pitch_rotate_speed * delta, min_pitch_degrees, max_pitch_degrees)
			_apply_rig_rotation()

	var desired_pos: Vector3 = _target.global_position
	if is_locked:
		desired_pos = _target.global_position.lerp(locked.global_position, 0.25)
	var weight: float = 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(desired_pos, weight)


func toggle_camera_mode() -> void:
	use_orthographic = not use_orthographic
	_apply_projection()
	camera_mode_changed.emit(use_orthographic)


func get_camera() -> Camera3D:
	return _camera


func _ensure_hierarchy() -> void:
	_pivot = get_node_or_null("Pivot") as Node3D
	if _pivot == null:
		_pivot = Node3D.new()
		_pivot.name = "Pivot"
		add_child(_pivot)

	_boom = _pivot.get_node_or_null("Boom") as Node3D
	if _boom == null:
		_boom = Node3D.new()
		_boom.name = "Boom"
		_pivot.add_child(_boom)

	_camera = _boom.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_boom.add_child(_camera)


func _apply_rig_settings() -> void:
	_apply_rig_rotation()
	_camera.position = Vector3(0.0, 0.0, camera_distance)
	_camera.current = true
	_apply_projection()


func _apply_rig_rotation() -> void:
	if _pivot != null:
		_pivot.rotation = Vector3(0.0, deg_to_rad(yaw_degrees), 0.0)
	if _boom != null:
		_boom.rotation = Vector3(deg_to_rad(pitch_degrees), 0.0, 0.0)


func _apply_projection() -> void:
	if _camera == null:
		return
	if use_orthographic:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = ortho_size
	else:
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_camera.fov = perspective_fov


func _resolve_target() -> void:
	if not target_path.is_empty():
		var node: Node = get_node_or_null(target_path)
		if node is Node3D:
			_target = node as Node3D
			return
	var player_node: Node = get_tree().get_first_node_in_group("player")
	if player_node is Node3D:
		_target = player_node as Node3D
