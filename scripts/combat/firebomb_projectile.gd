class_name FirebombProjectile
extends Area3D

@export var blast_radius: float = 3.2
@export var damage: float = 55.0

var _velocity: Vector3 = Vector3.ZERO
var _gravity: float = 18.0
var _lifetime: float = 1.25
var _exploded: bool = false
var _mesh: MeshInstance3D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 33 # World (1) | Hurtbox (32)
	monitoring = true
	monitorable = false

	var col: CollisionShape3D = CollisionShape3D.new()
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.20
	col.shape = sph
	add_child(col)

	_mesh = MeshInstance3D.new()
	var m: SphereMesh = SphereMesh.new()
	m.radius = 0.18
	m.height = 0.36
	_mesh.mesh = m
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.42, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.48, 0.1)
	mat.emission_energy_multiplier = 2.4
	_mesh.material_override = mat
	add_child(_mesh)

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func launch(direction: Vector3, throw_speed: float = 12.5, upward_speed: float = 5.4) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	_velocity = flat.normalized() * throw_speed + Vector3.UP * upward_speed


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_lifetime -= delta
	if _lifetime <= 0.0:
		_explode()
		return
	_velocity.y -= _gravity * delta
	global_position += _velocity * delta
	if global_position.y <= 0.12:
		_explode()


func _on_area_entered(area: Area3D) -> void:
	if _exploded:
		return
	if area != null and area.is_in_group("enemy_hurtbox"):
		_explode()


func _on_body_entered(_body: Node3D) -> void:
	if not _exploded:
		_explode()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	set_deferred("monitoring", false)

	var hit_ids: Dictionary = {}
	for area_node: Node in get_tree().get_nodes_in_group("enemy_hurtbox"):
		if not (area_node is Node3D):
			continue
		var target: Node = area_node.get_parent()
		if target == null or not (target is Node3D):
			continue
		var tid: int = target.get_instance_id()
		if hit_ids.has(tid):
			continue
		var dist: float = global_position.distance_to((target as Node3D).global_position)
		if dist <= blast_radius and target.has_method("receive_hit"):
			hit_ids[tid] = true
			target.call("receive_hit", damage, "Bomba Incendiaria", "Consumabile")

	_spawn_explosion_fx()
	queue_free()


func _spawn_explosion_fx() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var fx: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = blast_radius
	sm.height = blast_radius * 2.0
	fx.mesh = sm
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.45, 0.08, 0.55)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx.material_override = fmat
	parent_node.add_child(fx)
	fx.global_position = global_position

	var tw: Tween = fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(1.15, 1.15, 1.15), 0.22)
	tw.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.26)
	tw.tween_callback(fx.queue_free)
