class_name NPCController
extends StaticBody3D

const ProceduralHumanoidRigScript = preload("res://scripts/visuals/procedural_humanoid_rig.gd")
const SkeletonCharacterRigScript = preload("res://scripts/visuals/skeleton_character_rig.gd")

@export var npc_data: Resource
@export var interact_radius: float = 2.8
@export var use_skeleton_rig: bool = true

var _visual_root: Node3D
var _rig: Node3D
var _nameplate: Label3D
var _runtime_stock: Dictionary = {}
var _active_interactor: Node3D
var _player_ref: Node3D
var _is_merchant: bool = false
var _prev_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group("npc")
	add_to_group("interactable")

	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	_nameplate = get_node_or_null("Nameplate3D") as Label3D
	_init_stock_cache()
	_setup_visuals()
	_update_nameplate_text()
	_prev_pos = global_position


func _physics_process(delta: float) -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		var found: Node = get_tree().get_first_node_in_group("player")
		if found is Node3D:
			_player_ref = found as Node3D

	if _nameplate != null and _player_ref != null:
		var dist: float = global_position.distance_to(_player_ref.global_position)
		_nameplate.visible = (dist <= interact_radius * 2.2) and (not GameState.is_ui_open)

	if _active_interactor != null and is_instance_valid(_active_interactor):
		var to_target: Vector3 = _active_interactor.global_position - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.01:
			var target_yaw: float = atan2(-to_target.x, -to_target.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(8.0 * delta, 0.0, 1.0))

	if _rig != null and _rig.has_method("update_pose"):
		var talking: bool = (_active_interactor != null and is_instance_valid(_active_interactor))
		var disp: Vector3 = global_position - _prev_pos
		disp.y = 0.0
		var move_spd: float = disp.length() / maxf(delta, 0.001)
		var speed_ratio: float = clampf(move_spd / 3.4, 0.0, 1.0)
		var fwd: Vector3 = -global_transform.basis.z
		fwd.y = 0.0
		var right: Vector3 = global_transform.basis.x
		right.y = 0.0
		var lvel: Vector2 = Vector2(disp.dot(right), disp.dot(fwd)) / maxf(delta * 3.4, 0.001)
		_rig.call("update_pose", delta, {
			"speed_ratio": speed_ratio,
			"local_vel": lvel,
			"is_grounded": true,
			"vel_y": 0.0,
			"state": "talking" if (talking and speed_ratio < 0.05) else "locomotion",
			"is_merchant": _is_merchant,
		})
	_prev_pos = global_position


func can_interact(player: Node3D) -> bool:
	if npc_data == null or player == null:
		return false
	return global_position.distance_to(player.global_position) <= interact_radius


func get_interact_prompt() -> String:
	if npc_data == null:
		return "Parla"
	var dname: String = str(npc_data.get("display_name"))
	return "Parla con " + dname


func interact(interactor: Node) -> void:
	if npc_data == null:
		return
	if interactor is Node3D:
		_active_interactor = interactor as Node3D
	var ui: Node = get_tree().get_first_node_in_group("npc_interaction_ui")
	if ui != null and ui.has_method("open_npc"):
		ui.call("open_npc", self, interactor)


func clear_interactor() -> void:
	_active_interactor = null


func get_item_stock(item_id: String, default_stock: int) -> int:
	if default_stock < 0:
		return -1
	if _runtime_stock.has(item_id):
		return int(_runtime_stock[item_id])
	return default_stock


func consume_item_stock(item_id: String, default_stock: int) -> void:
	if default_stock < 0:
		return
	var cur: int = get_item_stock(item_id, default_stock)
	_runtime_stock[item_id] = maxi(0, cur - 1)


func _init_stock_cache() -> void:
	_runtime_stock.clear()
	if npc_data == null:
		return
	var items_val: Variant = npc_data.get("shop_items")
	if items_val is Array:
		for item_res: Variant in (items_val as Array):
			if item_res is Resource:
				var res: Resource = item_res as Resource
				var iid: String = str(res.get("item_id"))
				var stk: int = int(res.get("stock"))
				if not iid.is_empty() and stk >= 0:
					_runtime_stock[iid] = stk


func _update_nameplate_text() -> void:
	if _nameplate == null or npc_data == null:
		return
	var dname: String = str(npc_data.get("display_name"))
	var rtitle: String = str(npc_data.get("role_title"))
	if rtitle.is_empty():
		_nameplate.text = dname
	else:
		_nameplate.text = "%s\n%s" % [dname, rtitle]


func _setup_visuals() -> void:
	var robe_col: Color = Color(0.24, 0.28, 0.34)
	var accent_col: Color = Color(0.75, 0.58, 0.28)
	var is_merch: bool = false
	if npc_data != null:
		var rc: Variant = npc_data.get("robe_color")
		if rc is Color:
			robe_col = rc as Color
		var ac: Variant = npc_data.get("accent_color")
		if ac is Color:
			accent_col = ac as Color
		is_merch = bool(npc_data.get("is_merchant"))

	var robe_mat: StandardMaterial3D = StandardMaterial3D.new()
	robe_mat.albedo_color = robe_col
	robe_mat.roughness = 0.88
	VisualStyle.register_entity_material(robe_mat, "cloth")

	var accent_mat: StandardMaterial3D = StandardMaterial3D.new()
	accent_mat.albedo_color = accent_col
	accent_mat.metallic = 0.35
	accent_mat.roughness = 0.55
	VisualStyle.register_entity_material(accent_mat, "armor")

	_is_merchant = is_merch

	if _rig != null:
		return

	var rig_config: Dictionary = {
		"archetype": "robed",
		"is_merchant": is_merch,
		"scale": 0.98,
		"torso_mat": robe_mat,
		"head_mat": robe_mat,
		"shoulders_mat": accent_mat,
		"legs_mat": robe_mat,
		"accent_mat": accent_mat,
	}

	var is_skeletal: bool = false
	if use_skeleton_rig:
		var skel_rig: Node3D = SkeletonCharacterRigScript.new()
		skel_rig.name = "CharacterRig"
		_visual_root.add_child(skel_rig)
		skel_rig.call("build", rig_config)
		if skel_rig.has_method("is_ready_and_valid") and bool(skel_rig.call("is_ready_and_valid")):
			_rig = skel_rig
			is_skeletal = true
		else:
			_visual_root.remove_child(skel_rig)
			skel_rig.queue_free()

	if _rig == null:
		_rig = ProceduralHumanoidRigScript.new()
		_rig.name = "CharacterRig"
		_visual_root.add_child(_rig)
		_rig.call("build", rig_config)

	var rh_sock: Node3D = _rig.call("get_right_hand_socket") as Node3D
	var back_sock: Node3D = _rig.call("get_back_socket") as Node3D

	if is_merch:
		var leather_mat: StandardMaterial3D = StandardMaterial3D.new()
		leather_mat.albedo_color = Color(0.28, 0.20, 0.14)
		leather_mat.roughness = 0.82
		VisualStyle.register_entity_material(leather_mat, "leather")

		var iron_mat: StandardMaterial3D = StandardMaterial3D.new()
		iron_mat.albedo_color = Color(0.22, 0.22, 0.25)
		iron_mat.metallic = 0.72
		iron_mat.roughness = 0.42
		VisualStyle.register_entity_material(iron_mat, "armor")

		# Zaino scolpito con sacco arrotolato e fibbie (sul retro: -Z per SkeletonCharacterRig, +Z per procedurale!)
		var pack_root: Node3D = Node3D.new()
		pack_root.name = "MerchantPack"
		pack_root.position = Vector3(0.0, 0.02, -0.25 if is_skeletal else 0.14)
		(back_sock if back_sock != null else _visual_root).add_child(pack_root)

		var pack_body: MeshInstance3D = MeshInstance3D.new()
		var pbm: BoxMesh = BoxMesh.new()
		pbm.size = Vector3(0.42, 0.46, 0.22)
		pack_body.mesh = pbm
		pack_body.material_override = leather_mat
		pack_root.add_child(pack_body)

		var bedroll: MeshInstance3D = MeshInstance3D.new()
		var brm: CylinderMesh = CylinderMesh.new()
		brm.top_radius = 0.095
		brm.bottom_radius = 0.095
		brm.height = 0.46
		brm.radial_segments = 8
		bedroll.mesh = brm
		bedroll.position = Vector3(0.0, 0.27, 0.01)
		bedroll.rotation = Vector3(0.0, 0.0, PI * 0.5)
		bedroll.material_override = robe_mat
		pack_root.add_child(bedroll)

		for sx: float in [-0.12, 0.12]:
			var strap: MeshInstance3D = MeshInstance3D.new()
			var stm: BoxMesh = BoxMesh.new()
			stm.size = Vector3(0.045, 0.48, 0.24)
			strap.mesh = stm
			strap.position = Vector3(sx, 0.01, 0.0)
			strap.material_override = accent_mat
			pack_root.add_child(strap)

		# Lanterna in ferro con gabbia e luce calda sospesa dalla mano DX alzata (Idle_Lantern)
		var lantern_root: Node3D = Node3D.new()
		lantern_root.name = "MerchantLanternRoot"
		lantern_root.position = Vector3(0.0, 0.08, 0.02)
		if is_skeletal:
			lantern_root.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		(rh_sock if rh_sock != null else _visual_root).add_child(lantern_root)

		var handle: MeshInstance3D = MeshInstance3D.new()
		var hm: CylinderMesh = CylinderMesh.new()
		hm.top_radius = 0.012; hm.bottom_radius = 0.012; hm.height = 0.14; hm.radial_segments = 6
		handle.mesh = hm; handle.position = Vector3(0.0, -0.04, 0.0); handle.material_override = iron_mat
		lantern_root.add_child(handle)

		var cap: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.03; cm.bottom_radius = 0.105; cm.height = 0.075; cm.radial_segments = 6
		cap.mesh = cm; cap.position = Vector3(0.0, -0.13, 0.0); cap.material_override = iron_mat
		lantern_root.add_child(cap)

		var base_l: MeshInstance3D = MeshInstance3D.new()
		var blm: CylinderMesh = CylinderMesh.new()
		blm.top_radius = 0.095; blm.bottom_radius = 0.08; blm.height = 0.04; blm.radial_segments = 6
		base_l.mesh = blm; base_l.position = Vector3(0.0, -0.32, 0.0); base_l.material_override = iron_mat
		lantern_root.add_child(base_l)

		var orb: MeshInstance3D = MeshInstance3D.new()
		orb.name = "LanternOrb"
		var orb_mesh: CylinderMesh = CylinderMesh.new()
		orb_mesh.top_radius = 0.068; orb_mesh.bottom_radius = 0.062; orb_mesh.height = 0.15; orb_mesh.radial_segments = 6
		orb.mesh = orb_mesh
		orb.position = Vector3(0.0, -0.23, 0.0)
		var orb_mat: StandardMaterial3D = StandardMaterial3D.new()
		orb_mat.albedo_color = Color(1.0, 0.85, 0.45)
		orb_mat.emission_enabled = true
		orb_mat.emission = Color(1.0, 0.68, 0.20)
		orb_mat.emission_energy_multiplier = 3.0
		orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		orb.material_override = orb_mat
		lantern_root.add_child(orb)

		var lantern: OmniLight3D = OmniLight3D.new()
		lantern.name = "MerchantLantern"
		lantern.position = Vector3(0.0, -0.23, 0.0)
		lantern.light_color = Color(1.0, 0.72, 0.30)
		lantern.light_energy = 2.2
		lantern.omni_range = 7.0
		lantern_root.add_child(lantern)
	else:
		# Bastone scolpito da pellegrina con punta in ferro e gemma di cenere luminosa
		var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
		wood_mat.albedo_color = Color(0.32, 0.24, 0.16)
		wood_mat.roughness = 0.85
		VisualStyle.register_entity_material(wood_mat, "wood")

		var staff_root: Node3D = Node3D.new()
		staff_root.name = "PilgrimStaff"
		if is_skeletal:
			staff_root.position = Vector3(0.02, 0.08, 0.0)
			staff_root.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		else:
			staff_root.position = Vector3(0.0, 0.05, -0.04)
			staff_root.rotation = Vector3(deg_to_rad(-62.0), 0.0, 0.0)
		(rh_sock if rh_sock != null else _visual_root).add_child(staff_root)

		var shaft: MeshInstance3D = MeshInstance3D.new()
		var sm: CylinderMesh = CylinderMesh.new()
		sm.top_radius = 0.026; sm.bottom_radius = 0.032; sm.height = 1.72; sm.radial_segments = 8
		shaft.mesh = sm; shaft.position = Vector3(0.0, 0.12, 0.0); shaft.material_override = wood_mat
		staff_root.add_child(shaft)

		var finial: MeshInstance3D = MeshInstance3D.new()
		var fm: CylinderMesh = CylinderMesh.new()
		fm.top_radius = 0.085; fm.bottom_radius = 0.032; fm.height = 0.14; fm.radial_segments = 6
		finial.mesh = fm; finial.position = Vector3(0.0, 0.99, 0.0); finial.material_override = accent_mat
		staff_root.add_child(finial)

		var gem: MeshInstance3D = MeshInstance3D.new()
		var gm: SphereMesh = SphereMesh.new()
		gm.radius = 0.048; gm.height = 0.12; gm.radial_segments = 6; gm.rings = 4
		gem.mesh = gm; gem.position = Vector3(0.0, 1.07, 0.0)
		var gmat: StandardMaterial3D = StandardMaterial3D.new()
		gmat.albedo_color = Color(0.75, 0.90, 1.0)
		gmat.emission_enabled = true
		gmat.emission = Color(0.45, 0.72, 1.0)
		gmat.emission_energy_multiplier = 2.4
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gem.material_override = gmat
		staff_root.add_child(gem)
