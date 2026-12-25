class_name SoulDrop
extends Node3D

@export var interact_radius: float = 2.6

var souls_amount: int = 0

var _orb: MeshInstance3D
var _wisps: Array[Dictionary] = []
var _nameplate: Label3D
var _player_ref: Node3D
var _time: float = 0.0


func _ready() -> void:
	add_to_group("soul_drop")
	add_to_group("interactable")
	_build_visuals()
	refresh_label()


func _process(delta: float) -> void:
	_time += delta
	if _orb != null:
		_orb.position.y = 0.90 + sin(_time * 3.0) * 0.14
		_orb.rotation.y += delta * 1.8
		_orb.rotation.x = sin(_time * 1.6) * 0.22
	for w: Dictionary in _wisps:
		var mi: MeshInstance3D = w["node"] as MeshInstance3D
		if mi == null:
			continue
		var ang: float = float(w["angle"]) + _time * float(w["speed"])
		var r: float = float(w["radius"])
		mi.position = Vector3(cos(ang) * r, 0.65 + sin(_time * 2.5 + float(w["phase"])) * 0.45 + float(w["y_off"]), sin(ang) * r)
		mi.rotation.y = ang

	if _player_ref == null or not is_instance_valid(_player_ref):
		var found: Node = get_tree().get_first_node_in_group("player")
		if found is Node3D:
			_player_ref = found as Node3D

	if _nameplate != null and _player_ref != null:
		var dist: float = global_position.distance_to(_player_ref.global_position)
		_nameplate.visible = (dist <= interact_radius * 2.4) and (not GameState.is_ui_open)


func refresh_label() -> void:
	if _nameplate != null:
		_nameplate.text = "Anime perdute (%d)" % souls_amount


func can_interact(player: Node3D) -> bool:
	if souls_amount <= 0 or player == null:
		return false
	return global_position.distance_to(player.global_position) <= interact_radius


func get_interact_prompt() -> String:
	return "Recupera Anime (%d)" % souls_amount


func interact(interactor: Node) -> void:
	var recovered: int = GameState.recover_dropped_souls()
	if interactor != null and interactor.has_method("on_souls_recovered"):
		interactor.call("on_souls_recovered", recovered)
	queue_free()


func _build_visuals() -> void:
	var glow_color: Color = Color(0.32, 0.96, 0.68)

	_orb = MeshInstance3D.new()
	_orb.name = "SoulOrb"
	var orb_mesh: CylinderMesh = CylinderMesh.new()
	orb_mesh.top_radius = 0.02
	orb_mesh.bottom_radius = 0.24
	orb_mesh.height = 0.34
	orb_mesh.radial_segments = 6
	_orb.mesh = orb_mesh
	_orb.position = Vector3(0.0, 0.90, 0.0)
	var orb_mat: StandardMaterial3D = StandardMaterial3D.new()
	orb_mat.albedo_color = Color(0.75, 1.0, 0.88)
	orb_mat.emission_enabled = true
	orb_mat.emission = glow_color
	orb_mat.emission_energy_multiplier = 3.4
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_orb.material_override = orb_mat
	add_child(_orb)

	var orb_low: MeshInstance3D = MeshInstance3D.new()
	var ol_mesh: CylinderMesh = CylinderMesh.new()
	ol_mesh.top_radius = 0.24; ol_mesh.bottom_radius = 0.02; ol_mesh.height = 0.34; ol_mesh.radial_segments = 6
	orb_low.mesh = ol_mesh; orb_low.position = Vector3(0.0, -0.34, 0.0); orb_low.material_override = orb_mat
	_orb.add_child(orb_low)

	_wisps.clear()
	var wm: SphereMesh = SphereMesh.new()
	wm.radius = 0.07; wm.height = 0.14; wm.radial_segments = 6; wm.rings = 3
	for i: int in range(4):
		var wi: MeshInstance3D = MeshInstance3D.new()
		wi.mesh = wm; wi.material_override = orb_mat
		add_child(wi)
		_wisps.append({
			"node": wi,
			"angle": (float(i) / 4.0) * TAU,
			"radius": 0.42 + float(i % 2) * 0.16,
			"speed": 2.4 + float(i % 2) * 0.7,
			"phase": float(i) * 1.6,
			"y_off": float(i) * 0.15,
		})

	var pillar: MeshInstance3D = MeshInstance3D.new()
	pillar.name = "SoulPillar"
	var pil_mesh: CylinderMesh = CylinderMesh.new()
	pil_mesh.top_radius = 0.08
	pil_mesh.bottom_radius = 0.22
	pil_mesh.height = 2.6
	pillar.mesh = pil_mesh
	pillar.position = Vector3(0.0, 1.3, 0.0)
	var pil_mat: StandardMaterial3D = StandardMaterial3D.new()
	pil_mat.albedo_color = Color(0.35, 0.96, 0.70, 0.28)
	pil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar.material_override = pil_mat
	add_child(pillar)

	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "GroundRing"
	var r_mesh: CylinderMesh = CylinderMesh.new()
	r_mesh.top_radius = 0.82
	r_mesh.bottom_radius = 0.82
	r_mesh.height = 0.04
	ring.mesh = r_mesh
	ring.position = Vector3(0.0, 0.04, 0.0)
	var r_mat: StandardMaterial3D = StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.30, 0.96, 0.68, 0.42)
	r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = r_mat
	add_child(ring)

	var light: OmniLight3D = OmniLight3D.new()
	light.name = "SoulLight"
	light.position = Vector3(0.0, 1.0, 0.0)
	light.light_color = glow_color
	light.light_energy = 2.2
	light.omni_range = 6.0
	add_child(light)

	_nameplate = Label3D.new()
	_nameplate.name = "Nameplate3D"
	_nameplate.position = Vector3(0.0, 2.05, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.font_size = 28
	_nameplate.outline_size = 6
	_nameplate.modulate = Color(0.75, 1.0, 0.86)
	_nameplate.visible = false
	add_child(_nameplate)
