class_name TrainingDummy
extends StaticBody3D

signal dummy_hit(move_name: String, category: String, damage: float)
signal hazard_toggled(enabled: bool)

@export var hazard_enabled: bool = true
@export var hazard_idle_time: float = 2.2
@export var hazard_telegraph_time: float = 1.1
@export var hazard_active_time: float = 0.18
@export var hazard_radius: float = 4.2
@export var hazard_damage: float = 15.0
@export var hazard_stamina_damage: float = 35.0
@export var parry_stagger_duration: float = 3.0
@export var riposte_multiplier: float = 2.5
@export var souls_per_hit: int = 10
@export var souls_per_riposte: int = 50

var is_staggered: bool = false
var _stagger_timer: float = 0.0

var _visual_root: Node3D
var _hazard_hitbox: Area3D
var _hazard_ring: MeshInstance3D
var _hazard_ring_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _hit_mats: Array[StandardMaterial3D] = []

var _phase: int = 0 # 0 = idle, 1 = telegraph, 2 = active
var _phase_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _recoil_timer: float = 0.0
var _hit_players_this_burst: Dictionary = {}


func _ready() -> void:
	add_to_group("training_dummy")
	add_to_group("lockable")
	var hurtbox: Area3D = get_node_or_null("Hurtbox") as Area3D
	if hurtbox != null:
		hurtbox.add_to_group("enemy_hurtbox")

	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	_hazard_hitbox = get_node_or_null("HazardHitbox") as Area3D
	if _hazard_hitbox != null:
		_hazard_hitbox.set_deferred("monitoring", false)

	_setup_visuals()
	hazard_toggled.emit(hazard_enabled)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_dummy_hazard"):
		hazard_enabled = not hazard_enabled
		if not hazard_enabled:
			_reset_hazard()
		hazard_toggled.emit(hazard_enabled)


func is_lockable() -> bool:
	return true


func get_display_name() -> String:
	return "Manichino d'Allenamento"


func _physics_process(delta: float) -> void:
	if GameState.is_ui_open:
		return
	_update_hit_reaction(delta)
	_update_hazard(delta)


func receive_hit(damage: float, move_name: String, category: String) -> void:
	if is_staggered:
		is_staggered = false
		_stagger_timer = 0.0
		_hit_flash_timer = 0.32
		_recoil_timer = 0.36
		GameState.add_souls(souls_per_riposte)
		dummy_hit.emit("RIPOSTE! " + move_name, "Critico", damage * riposte_multiplier)
		return
	_hit_flash_timer = 0.18
	_recoil_timer = 0.22
	GameState.add_souls(souls_per_hit)
	dummy_hit.emit(move_name, category, damage)


func on_parried() -> void:
	_reset_hazard()
	is_staggered = true
	_stagger_timer = parry_stagger_duration
	_recoil_timer = 0.30


func _update_hit_reaction(delta: float) -> void:
	if is_staggered:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
		_visual_root.rotation.x = deg_to_rad(-24.0)
		_set_flash(true, Color(1.0, 0.85, 0.2), 1.6 + sin(_stagger_timer * 10.0) * 0.5)
		if _stagger_timer <= 0.0:
			is_staggered = false
			_visual_root.rotation.x = 0.0
	else:
		_visual_root.rotation.x = 0.0
		if _hit_flash_timer > 0.0:
			_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
			_set_flash(true, Color(1.0, 0.72, 0.2), 2.0)
		else:
			_set_flash(false, Color.BLACK, 0.0)

	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		var amount: float = sin(_recoil_timer * 34.0) * (_recoil_timer / 0.22) * 0.18
		_visual_root.rotation.z = amount
	else:
		_visual_root.rotation.z = 0.0


func _update_hazard(delta: float) -> void:
	if not hazard_enabled or is_staggered:
		return

	_phase_timer += delta
	match _phase:
		0:
			if _hazard_ring != null:
				_hazard_ring.visible = false
			if _phase_timer >= hazard_idle_time:
				_phase = 1
				_phase_timer = 0.0
		1:
			var t: float = clampf(_phase_timer / maxf(hazard_telegraph_time, 0.01), 0.0, 1.0)
			if _hazard_ring != null and _hazard_ring_mat != null:
				_hazard_ring.visible = true
				var s: float = lerpf(0.25, 1.0, t)
				_hazard_ring.scale = Vector3(s, 1.0, s)
				_hazard_ring_mat.albedo_color = Color(1.0, lerpf(0.65, 0.12, t), 0.08, lerpf(0.18, 0.55, t))
			if _phase_timer >= hazard_telegraph_time:
				_phase = 2
				_phase_timer = 0.0
				_hit_players_this_burst.clear()
				if _hazard_hitbox != null:
					_hazard_hitbox.monitoring = true
		2:
			if _hazard_ring != null and _hazard_ring_mat != null:
				_hazard_ring.visible = true
				_hazard_ring.scale = Vector3(1.04, 1.0, 1.04)
				_hazard_ring_mat.albedo_color = Color(1.0, 0.1, 0.06, 0.8)
			_check_hazard_hits()
			if _phase_timer >= hazard_active_time:
				_reset_hazard()


func _check_hazard_hits() -> void:
	if _hazard_hitbox == null or not _hazard_hitbox.monitoring:
		return
	for area: Area3D in _hazard_hitbox.get_overlapping_areas():
		if not area.is_in_group("player_hurtbox"):
			continue
		var player: Node = area.get_parent()
		if player == null:
			continue
		var pid: int = player.get_instance_id()
		if _hit_players_this_burst.has(pid):
			continue
		_hit_players_this_burst[pid] = true
		if player.has_method("receive_hit"):
			player.call("receive_hit", hazard_damage, "Onda del Manichino", global_position, self, hazard_stamina_damage)


func _reset_hazard() -> void:
	_phase = 0
	_phase_timer = 0.0
	_hit_players_this_burst.clear()
	if _hazard_hitbox != null:
		_hazard_hitbox.set_deferred("monitoring", false)
	if _hazard_ring != null:
		_hazard_ring.visible = false


func _set_flash(on: bool, col: Color, energy: float) -> void:
	for m: StandardMaterial3D in _hit_mats:
		if m != null:
			m.emission_enabled = on
			m.emission = col
			m.emission_energy_multiplier = energy


func _setup_visuals() -> void:
	_body_mat = _make_mat(Color(0.58, 0.46, 0.32), 0.02, 0.88, "cloth")
	var wood_mat: StandardMaterial3D = _make_mat(Color(0.36, 0.25, 0.16), 0.0, 0.86, "wood")
	var leather_mat: StandardMaterial3D = _make_mat(Color(0.24, 0.17, 0.12), 0.08, 0.82, "leather")
	var dark_iron: StandardMaterial3D = _make_mat(Color(0.28, 0.29, 0.33), 0.76, 0.40, "armor")
	var target_red: StandardMaterial3D = _make_mat(Color(0.62, 0.18, 0.15), 0.05, 0.78, "cloth")
	_hit_mats = [_body_mat, wood_mat, leather_mat, dark_iron, target_red]

	if _visual_root.get_node_or_null("Post") == null:
		# Base pesante in legno e ferro con 3 saette oblique di rinforzo
		_visual_root.add_child(_make_cyl("PlinthBase", 0.56, 0.64, 0.16, 10, Vector3(0.0, 0.08, 0.0), Vector3.ZERO, wood_mat))
		_visual_root.add_child(_make_cyl("PlinthRim", 0.58, 0.60, 0.06, 10, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, dark_iron))
		for i: int in range(3):
			var a: float = (float(i) / 3.0) * TAU + 0.5
			_visual_root.add_child(_make_cyl("Strut_%d" % i, 0.045, 0.055, 0.58, 6, Vector3(cos(a) * 0.28, 0.34, sin(a) * 0.28), Vector3(sin(a) * 0.62, 0.0, -cos(a) * 0.62), wood_mat))

		# Palo centrale in legno stagionato + fascette metalliche
		_visual_root.add_child(_make_cyl("Post", 0.095, 0.125, 1.88, 8, Vector3(0.0, 0.94, 0.0), Vector3.ZERO, wood_mat))
		_visual_root.add_child(_make_cyl("PostBandLow", 0.125, 0.125, 0.06, 8, Vector3(0.0, 0.45, 0.0), Vector3.ZERO, dark_iron))

		# Busto imbottito di paglia/juta con cinghie incrociate e scudo bersaglio
		_visual_root.add_child(_make_cyl("Torso", 0.34, 0.25, 0.80, 10, Vector3(0.0, 1.12, 0.0), Vector3.ZERO, _body_mat, Vector3(1.06, 1.0, 0.86)))
		_visual_root.add_child(_make_cyl("WaistRope", 0.28, 0.28, 0.08, 10, Vector3(0.0, 0.80, 0.0), Vector3.ZERO, leather_mat, Vector3(1.06, 1.0, 0.88)))
		_visual_root.add_child(_make_box("Strap1", Vector3(0.065, 0.82, 0.56), Vector3(0.0, 1.12, 0.0), Vector3(0.0, 0.0, 0.42), leather_mat))
		_visual_root.add_child(_make_box("Strap2", Vector3(0.065, 0.82, 0.56), Vector3(0.0, 1.12, 0.0), Vector3(0.0, 0.0, -0.42), leather_mat))

		# Bersaglio tondo appeso sul petto (-Z/+Z visibile da entrambi i lati!)
		for sz: float in [-1.0, 1.0]:
			_visual_root.add_child(_make_cyl("TargetOuter_" + ("F" if sz < 0.0 else "B"), 0.20, 0.20, 0.04, 10, Vector3(0.0, 1.16, sz * 0.29), Vector3(PI * 0.5, 0.0, 0.0), wood_mat))
			_visual_root.add_child(_make_cyl("TargetRing_" + ("F" if sz < 0.0 else "B"), 0.125, 0.125, 0.052, 10, Vector3(0.0, 1.16, sz * 0.295), Vector3(PI * 0.5, 0.0, 0.0), target_red))

		# Traversa delle braccia con legature in cuoio e spallaccio di ferro ammaccato
		_visual_root.add_child(_make_cyl("Crossbar", 0.068, 0.072, 1.24, 6, Vector3(0.0, 1.34, 0.0), Vector3(0.0, 0.0, PI * 0.5), wood_mat))
		_visual_root.add_child(_make_cyl("ArmCapL", 0.088, 0.088, 0.10, 6, Vector3(-0.62, 1.34, 0.0), Vector3(0.0, 0.0, PI * 0.5), dark_iron))
		_visual_root.add_child(_make_cyl("ArmCapR", 0.088, 0.088, 0.10, 6, Vector3(0.62, 1.34, 0.0), Vector3(0.0, 0.0, PI * 0.5), dark_iron))
		_visual_root.add_child(_make_sphere("DummyPauldron", 0.18, Vector3(0.85, 1.0, 1.05), Vector3(-0.38, 1.40, 0.0), dark_iron, 8, 5))

		# Testa a sacco di juta con cordino al collo e pentolone/elmo inclinato
		_visual_root.add_child(_make_sphere("Head", 0.21, Vector3(0.96, 1.08, 0.96), Vector3(0.0, 1.76, 0.0), _body_mat, 10, 6))
		_visual_root.add_child(_make_cyl("NeckCord", 0.155, 0.165, 0.065, 8, Vector3(0.0, 1.56, 0.0), Vector3.ZERO, leather_mat))
		_visual_root.add_child(_make_cyl("PracticeHelm", 0.205, 0.242, 0.19, 10, Vector3(0.02, 1.90, -0.02), Vector3(-0.14, 0.0, -0.18), dark_iron))
		_visual_root.add_child(_make_cyl("PracticeHelmBrim", 0.265, 0.275, 0.036, 10, Vector3(0.01, 1.82, -0.01), Vector3(-0.14, 0.0, -0.18), dark_iron))

	if _visual_root.get_node_or_null("HazardRingMesh") == null:
		_hazard_ring = _make_cyl("HazardRingMesh", hazard_radius, hazard_radius, 0.06, 24, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, null)
		_hazard_ring_mat = StandardMaterial3D.new()
		_hazard_ring_mat.albedo_color = Color(1.0, 0.3, 0.1, 0.25)
		_hazard_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hazard_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hazard_ring.material_override = _hazard_ring_mat
		_hazard_ring.visible = false
		_visual_root.add_child(_hazard_ring)


func _make_mat(col: Color, met: float, rough: float, kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = met; m.roughness = rough
	VisualStyle.register_entity_material(m, kind)
	return m


func _make_cyl(n: String, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, rot: Vector3, mat: Material, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.name = n
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs; cm.rings = 1
	mi.mesh = cm; mi.position = pos; mi.rotation = rot; mi.scale = sc; mi.material_override = mat
	return mi


func _make_sphere(n: String, r: float, sc: Vector3, pos: Vector3, mat: Material, r_segs: int = 8, rings: int = 4) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.name = n
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r; sm.height = r * 2.0; sm.radial_segments = r_segs; sm.rings = rings
	mi.mesh = sm; mi.position = pos; mi.scale = sc; mi.material_override = mat
	return mi


func _make_box(n: String, sz: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new(); mi.name = n
	var bm: BoxMesh = BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.position = pos; mi.rotation = rot; mi.material_override = mat
	return mi
