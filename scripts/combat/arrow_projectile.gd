class_name ArrowProjectile
extends Area3D

var _velocity: Vector3 = Vector3.ZERO
var _gravity: float = 0.35
var _flight_time: float = 0.0
var _damage: float = 24.0
var _move_name: String = "Freccia"
var _move_category: String = "Tiro"
var _lifetime: float = 2.5
var _spent: bool = false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 33 # World (1) | Hurtbox (32)
	monitoring = true
	monitorable = false

	var col: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.14
	col.shape = sph
	add_child(col)

	var shaft: MeshInstance3D = MeshInstance3D.new()
	var shaft_mesh: CylinderMesh = CylinderMesh.new()
	shaft_mesh.top_radius = 0.022
	shaft_mesh.bottom_radius = 0.022
	shaft_mesh.height = 0.95
	shaft.mesh = shaft_mesh
	shaft.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.55, 0.38, 0.22)
	shaft.material_override = wood_mat
	add_child(shaft)

	var tip: MeshInstance3D = MeshInstance3D.new()
	var tip_mesh: CylinderMesh = CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.055
	tip_mesh.height = 0.18
	tip.mesh = tip_mesh
	tip.position = Vector3(0.0, 0.0, -0.52)
	tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var steel_mat: StandardMaterial3D = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.86, 0.90, 0.96)
	steel_mat.metallic = 0.85
	steel_mat.emission_enabled = true
	steel_mat.emission = Color(0.65, 0.78, 1.0)
	steel_mat.emission_energy_multiplier = 0.8
	tip.material_override = steel_mat
	add_child(tip)

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(direction: Vector3, speed: float, damage: float, move_name: String, category: String) -> void:
	var dir: Vector3 = direction.normalized()
	_velocity = dir * speed
	_damage = damage
	_move_name = move_name
	_move_category = category
	if dir.length_squared() > 0.001 and absf(dir.dot(Vector3.UP)) < 0.99:
		look_at(global_position + dir, Vector3.UP)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return
	_flight_time += delta
	if _flight_time > 0.45:
		_velocity.y -= _gravity * delta
	global_position += _velocity * delta
	if _velocity.length_squared() > 0.1:
		var ndir: Vector3 = _velocity.normalized()
		if absf(ndir.dot(Vector3.UP)) < 0.99:
			look_at(global_position + ndir, Vector3.UP)


func _on_area_entered(area: Area3D) -> void:
	if _spent or area == null:
		return
	if not area.is_in_group("enemy_hurtbox"):
		return
	var target: Node = area.get_parent()
	if target != null and target.has_method("receive_hit"):
		_spent = true
		set_deferred("monitoring", false)
		target.call("receive_hit", _damage, _move_name, _move_category)
		queue_free()


func _on_body_entered(_body: Node3D) -> void:
	if _spent:
		return
	_spent = true
	set_deferred("monitoring", false)
	queue_free()
