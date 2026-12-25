class_name Bonfire
extends StaticBody3D

@export var bonfire_id: String = "bonfire_main"
@export var bonfire_name: String = "Falò"
@export var interact_radius: float = 2.6
@export var respawn_offset: Vector3 = Vector3(2.0, 0.05, 1.2)

var _light: OmniLight3D
var _flame_core: MeshInstance3D
var _flame_tongues: Array[MeshInstance3D] = []
var _embers: Array[Dictionary] = []
var _time: float = 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("bonfire")
	_build_visuals()


func _process(delta: float) -> void:
	_time += delta
	if _light != null:
		_light.light_energy = 3.6 + sin(_time * 6.5) * 0.48 + sin(_time * 13.7) * 0.20
	if _flame_core != null:
		var pulse: float = 1.0 + sin(_time * 8.5) * 0.14
		_flame_core.scale = Vector3(1.0 + sin(_time * 11.0) * 0.08, pulse, 1.0 + cos(_time * 9.5) * 0.08)

	for i: int in range(_flame_tongues.size()):
		var ft: MeshInstance3D = _flame_tongues[i]
		if ft == null:
			continue
		var phase: float = _time * (9.5 + float(i) * 1.9) + float(i) * 2.1
		ft.scale = Vector3(0.92 + sin(phase) * 0.14, 0.90 + cos(phase * 1.15) * 0.24, 0.92 + cos(phase) * 0.14)
		ft.rotation.z = sin(phase * 0.8) * 0.12

	for e: Dictionary in _embers:
		var mi: MeshInstance3D = e["node"] as MeshInstance3D
		if mi == null:
			continue
		var t: float = fmod(_time * float(e["speed"]) + float(e["offset"]), 1.0)
		var ang: float = float(e["angle"]) + t * 2.8
		var rad: float = lerpf(float(e["radius"]), 0.08, t * 0.4)
		mi.position = Vector3(cos(ang) * rad, 0.36 + t * 2.15, sin(ang) * rad)
		var sc: float = sin(t * PI) * 1.15
		mi.scale = Vector3.ONE * maxf(0.05, sc)


func can_interact(player: Node3D) -> bool:
	if player == null:
		return false
	return global_position.distance_to(player.global_position) <= interact_radius


func get_interact_prompt() -> String:
	return "Riposa al " + bonfire_name


func interact(interactor: Node) -> void:
	if interactor != null and interactor.get("respawn_position") != null:
		interactor.set("respawn_position", global_position + respawn_offset)
	GameState.set_flag("bonfire_discovered_" + bonfire_id, true)
	var bf_ui: Node = get_tree().get_first_node_in_group("bonfire_ui")
	if bf_ui != null and bf_ui.has_method("open_bonfire"):
		bf_ui.call("open_bonfire", interactor)
	else:
		GameState.trigger_bonfire_rest()


func _build_visuals() -> void:
	if get_node_or_null("VisualRoot") != null:
		_light = get_node_or_null("VisualRoot/BonfireLight") as OmniLight3D
		_flame_core = get_node_or_null("VisualRoot/FlameCore") as MeshInstance3D
		return

	var vr: Node3D = Node3D.new()
	vr.name = "VisualRoot"
	add_child(vr)

	var ash_mat: StandardMaterial3D = _make_mat(Color(0.20, 0.17, 0.16), 0.0, 0.96, "ash")
	var stone_mat: StandardMaterial3D = _make_mat(Color(0.26, 0.25, 0.28), 0.08, 0.88, "ash")
	var wood_mat: StandardMaterial3D = _make_mat(Color(0.18, 0.12, 0.09), 0.0, 0.92, "wood")
	var bone_mat: StandardMaterial3D = _make_mat(Color(0.68, 0.64, 0.56), 0.0, 0.78, "ash")
	var steel_mat: StandardMaterial3D = _make_mat(Color(0.58, 0.59, 0.65), 0.86, 0.34, "metal")
	var iron_mat: StandardMaterial3D = _make_mat(Color(0.28, 0.26, 0.28), 0.72, 0.48, "armor")

	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.36, 0.08)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.30, 0.06)
	ember_mat.emission_energy_multiplier = 2.6
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1) Cumulo di cenere scolpito + letto di braci ardenti
	vr.add_child(_make_cyl("AshBase", 0.60, 0.90, 0.26, 10, Vector3(0.0, 0.13, 0.0), Vector3.ZERO, ash_mat))
	vr.add_child(_make_cyl("EmberBed", 0.42, 0.54, 0.10, 10, Vector3(0.0, 0.24, 0.0), Vector3.ZERO, ember_mat))

	# 2) Anello di 9 pietre del focolare
	for i: int in range(9):
		var a: float = (float(i) / 9.0) * TAU
		var r: float = 0.78 + sin(float(i) * 2.7) * 0.06
		var rock: MeshInstance3D = _make_sphere("HearthRock_%d" % i, 0.15 + float(i % 3) * 0.03, Vector3(1.25, 0.72, 1.0), Vector3(cos(a) * r, 0.10, sin(a) * r), stone_mat, 7, 4)
		rock.rotation.y = a + float(i) * 0.4
		vr.add_child(rock)

	# 3) Ceppi bruciati incrociati e 2 frammenti d'osso sbiancato
	for i: int in range(5):
		var a: float = (float(i) / 5.0) * TAU + 0.3
		var log_m: MeshInstance3D = _make_cyl("Log_%d" % i, 0.052, 0.068, 0.88, 6, Vector3(cos(a) * 0.24, 0.28, sin(a) * 0.24), Vector3(0.0, -a, 0.95), wood_mat)
		vr.add_child(log_m)
	for b_idx: int in range(2):
		var ba: float = float(b_idx) * 2.4 + 0.8
		vr.add_child(_make_cyl("Bone_%d" % b_idx, 0.022, 0.030, 0.46, 6, Vector3(cos(ba) * 0.46, 0.22, sin(ba) * 0.46), Vector3(0.18, -ba, 1.18), bone_mat))

	# 4) Spada Attorcigliata (Coiled Sword) piantata diagonalmente nelle ceneri!
	var sword_root: Node3D = Node3D.new()
	sword_root.name = "CoiledSword"
	sword_root.position = Vector3(0.0, 0.22, 0.0)
	sword_root.rotation_degrees = Vector3(9.0, 24.0, -11.0)
	vr.add_child(sword_root)

	# 3 segmenti ritorti a spirale lungo la lama
	sword_root.add_child(_make_cyl("CoilSeg0", 0.048, 0.056, 0.42, 4, Vector3(0.015, 0.20, 0.0), Vector3(0.0, 0.35, 0.06), steel_mat, Vector3(0.45, 1.0, 1.0)))
	sword_root.add_child(_make_cyl("CoilSeg1", 0.040, 0.048, 0.42, 4, Vector3(-0.018, 0.54, 0.012), Vector3(0.0, 1.05, -0.07), steel_mat, Vector3(0.45, 1.0, 1.0)))
	sword_root.add_child(_make_cyl("CoilSeg2", 0.032, 0.042, 0.30, 4, Vector3(0.010, 0.84, -0.008), Vector3(0.0, 1.75, 0.05), steel_mat, Vector3(0.45, 1.0, 1.0)))
	# Guardia avvolta e impugnatura curva
	sword_root.add_child(_make_cyl("CoilGuard", 0.055, 0.055, 0.38, 6, Vector3(0.0, 0.99, 0.0), Vector3(0.0, 0.2, PI * 0.5 + 0.22), iron_mat, Vector3(0.65, 1.0, 0.72)))
	sword_root.add_child(_make_cyl("CoilGrip", 0.028, 0.032, 0.30, 6, Vector3(0.0, 1.15, 0.0), Vector3(0.0, 0.0, 0.08), wood_mat))
	sword_root.add_child(_make_sphere("CoilPommel", 0.056, Vector3(1.0, 0.9, 1.0), Vector3(-0.015, 1.32, 0.0), iron_mat, 8, 4))

	# 5) Fiamme multi-strato animate (nucleo bianco-oro + 3 lingue esterne arancioni)
	var core_mat: StandardMaterial3D = StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.94, 0.58)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.82, 0.34)
	core_mat.emission_energy_multiplier = 3.8
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tongue_mat: StandardMaterial3D = StandardMaterial3D.new()
	tongue_mat.albedo_color = Color(1.0, 0.48, 0.10, 0.90)
	tongue_mat.emission_enabled = true
	tongue_mat.emission = Color(1.0, 0.38, 0.08)
	tongue_mat.emission_energy_multiplier = 3.1
	tongue_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tongue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_flame_core = _make_cyl("FlameCore", 0.02, 0.20, 0.58, 7, Vector3(0.0, 0.50, 0.0), Vector3.ZERO, core_mat)
	vr.add_child(_flame_core)

	_flame_tongues.clear()
	for i: int in range(3):
		var fa: float = (float(i) / 3.0) * TAU
		var ft: MeshInstance3D = _make_cyl("FlameTongue_%d" % i, 0.015, 0.16, 0.72 + float(i) * 0.08, 6, Vector3(cos(fa) * 0.11, 0.56, sin(fa) * 0.11), Vector3(sin(fa) * 0.14, fa, cos(fa) * 0.14), tongue_mat)
		vr.add_child(ft)
		_flame_tongues.append(ft)

	# 6) Scintille/braci ascendenti
	_embers.clear()
	var sp_mesh: BoxMesh = BoxMesh.new()
	sp_mesh.size = Vector3(0.045, 0.065, 0.045)
	for i: int in range(6):
		var em: MeshInstance3D = MeshInstance3D.new()
		em.name = "Ember_%d" % i
		em.mesh = sp_mesh
		em.material_override = core_mat
		vr.add_child(em)
		_embers.append({
			"node": em,
			"angle": (float(i) / 6.0) * TAU,
			"radius": 0.22 + float(i % 3) * 0.10,
			"speed": 0.34 + float(i % 3) * 0.12,
			"offset": float(i) / 6.0,
		})

	_light = OmniLight3D.new()
	_light.name = "BonfireLight"
	_light.position = Vector3(0.0, 1.85, 0.0)
	_light.light_color = Color(1.0, 0.52, 0.18)
	_light.light_energy = 3.6
	_light.shadow_enabled = true
	_light.omni_range = 12.5
	vr.add_child(_light)


func _make_mat(col: Color, met: float, rough: float, kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = met
	m.roughness = rough
	VisualStyle.register_entity_material(m, kind)
	return m


func _make_cyl(n: String, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, rot: Vector3, mat: Material, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs; cm.rings = 1
	mi.mesh = cm; mi.position = pos; mi.rotation = rot; mi.scale = sc; mi.material_override = mat
	return mi


func _make_sphere(n: String, r: float, sc: Vector3, pos: Vector3, mat: Material, r_segs: int = 8, rings: int = 4) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = n
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r; sm.height = r * 2.0; sm.radial_segments = r_segs; sm.rings = rings
	mi.mesh = sm; mi.position = pos; mi.scale = sc; mi.material_override = mat
	return mi
