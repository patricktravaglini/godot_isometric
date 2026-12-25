class_name ProceduralHumanoidRig
extends "res://scripts/visuals/character_rig_base.gd"

## Rig umanoide low-poly articolato (stile PSX / Neo-PSX):
## Gerarchia completa Hips -> Spine -> Head / ShoulderL+R -> ElbowL+R -> HandSocketL+R
## e HipL+R -> KneeL+R -> Shin/Boot (anche sotto la veste degli NPC per camminate future!).
##
## Usa orientamento vettoriale quaternion-safe (`_aim_limb_quat`) per braccia e polsi,
## eliminando il gimbal lock e garantendo moveset nettamente distinti:
## - Fendente normale (diagonale DX->SX e ritorno SX->DX)
## - Spazzata ampia orizzontale (Spadone / pesanti)
## - Affondo dritto in estensione con lama allineata a -Z
## - Schianto dall'alto (salto pesante / carica pesante)
## - Tiro con l'arco (trazione corda verso la guancia + rilascio)
## - Morte (crollo sulle ginocchia -> caduta a terra)
## - Recupero Anime (posa di assorbimento verso l'alto)

var archetype: String = "knight"
var rig_scale: float = 1.0

# Nodi articolari principali
var hips: Node3D
var spine: Node3D
var head_pivot: Node3D
var shoulder_r: Node3D
var elbow_r: Node3D
var shoulder_l: Node3D
var elbow_l: Node3D
var hip_l: Node3D
var knee_l: Node3D
var hip_r: Node3D
var knee_r: Node3D

# Socket per armi, scudo, oggetti sulla schiena
var right_hand_socket: Node3D
var left_hand_socket: Node3D
var back_socket: Node3D
var head_socket: Node3D

# Riferimenti per scaling armatura live e visiera
var _torso_group: Node3D
var _head_mesh_group: Node3D
var _visor_mesh: MeshInstance3D
var _visor_mat: StandardMaterial3D
var _pauldron_l: Node3D
var _pauldron_r: Node3D
var _legs_scale_nodes: Array[Node3D] = []
var _robe_skirt: Node3D

# Materiali condivisi registrati nel VisualStyle
var mat_torso: StandardMaterial3D
var mat_head: StandardMaterial3D
var mat_shoulders: StandardMaterial3D
var mat_legs: StandardMaterial3D
var mat_accent: StandardMaterial3D
var mat_dark_joint: StandardMaterial3D

# Stato animazione interna (smorzato nel tempo)
var _walk_phase: float = 0.0
var _idle_time: float = 0.0
var _was_grounded: bool = true
var _landing_squash: float = 0.0
var _base_hips_y: float = 0.86


func build(config: Dictionary) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_legs_scale_nodes.clear()

	archetype = str(config.get("archetype", "knight"))
	rig_scale = float(config.get("scale", 1.0))
	scale = Vector3(rig_scale, rig_scale, rig_scale)

	mat_torso = config.get("torso_mat") as StandardMaterial3D
	mat_head = config.get("head_mat") as StandardMaterial3D
	mat_shoulders = config.get("shoulders_mat") as StandardMaterial3D
	mat_legs = config.get("legs_mat") as StandardMaterial3D
	mat_accent = config.get("accent_mat") as StandardMaterial3D

	if mat_torso == null:
		mat_torso = _make_mat(Color(0.32, 0.34, 0.39), 0.45, 0.55, "armor")
	if mat_head == null:
		mat_head = mat_torso
	if mat_shoulders == null:
		mat_shoulders = _make_mat(Color(0.62, 0.18, 0.16), 0.35, 0.62, "armor")
	if mat_legs == null:
		mat_legs = mat_torso
	if mat_accent == null:
		mat_accent = mat_shoulders

	mat_dark_joint = _make_mat(Color(0.16, 0.17, 0.20), 0.25, 0.78, "cloth")

	_base_hips_y = 0.86
	hips = Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0.0, _base_hips_y, 0.0)
	add_child(hips)

	# Tutti gli archetipi (inclusi gli NPC "robed") hanno gambe e stivali articolati,
	# cosi' qualsiasi NPC che cammina/pattuglia in futuro fa vere falcate sotto la veste!
	_build_articulated_legs()
	if archetype == "robed":
		_build_robe_skirt_overlay()

	_build_torso_and_head(config)
	_build_articulated_arms()
	_build_sockets()


func _build_articulated_legs() -> void:
	if archetype != "robed":
		var pelvis: MeshInstance3D = _make_box("Pelvis", Vector3(0.42, 0.18, 0.26), Vector3(0.0, 0.02, 0.0), mat_legs)
		hips.add_child(pelvis)
		_legs_scale_nodes.append(pelvis)
		var belt: MeshInstance3D = _make_box("Belt", Vector3(0.45, 0.07, 0.29), Vector3(0.0, 0.09, 0.0), mat_dark_joint)
		hips.add_child(belt)

	hip_l = _create_leg_chain("Left", -0.145)
	hip_r = _create_leg_chain("Right", 0.145)
	hips.add_child(hip_l)
	hips.add_child(hip_r)


func _create_leg_chain(side_name: String, x_off: float) -> Node3D:
	var hip_piv: Node3D = Node3D.new()
	hip_piv.name = "Hip" + side_name
	hip_piv.position = Vector3(x_off, -0.02, 0.0)

	var leg_mat: StandardMaterial3D = mat_dark_joint if archetype == "robed" else mat_legs
	var thigh_w: float = 0.13 if archetype == "robed" else 0.165
	var thigh: MeshInstance3D = _make_box("Thigh" + side_name, Vector3(thigh_w, 0.42, thigh_w + 0.02), Vector3(0.0, -0.21, 0.0), leg_mat)
	hip_piv.add_child(thigh)
	_legs_scale_nodes.append(thigh)

	var knee_piv: Node3D = Node3D.new()
	knee_piv.name = "Knee" + side_name
	knee_piv.position = Vector3(0.0, -0.41, 0.0)
	hip_piv.add_child(knee_piv)

	if archetype != "robed":
		var knee_cap: MeshInstance3D = _make_box("KneeCap" + side_name, Vector3(0.15, 0.11, 0.17), Vector3(0.0, -0.01, -0.02), mat_dark_joint)
		knee_piv.add_child(knee_cap)

	var shin_w: float = 0.115 if archetype == "robed" else 0.14
	var shin: MeshInstance3D = _make_box("Shin" + side_name, Vector3(shin_w, 0.39, shin_w + 0.015), Vector3(0.0, -0.20, 0.0), leg_mat)
	knee_piv.add_child(shin)
	_legs_scale_nodes.append(shin)

	var boot: MeshInstance3D = _make_box("Boot" + side_name, Vector3(0.15, 0.12, 0.24), Vector3(0.0, -0.37, -0.045), mat_dark_joint)
	knee_piv.add_child(boot)

	if side_name == "Left":
		knee_l = knee_piv
	else:
		knee_r = knee_piv
	return hip_piv


func _build_robe_skirt_overlay() -> void:
	_robe_skirt = Node3D.new()
	_robe_skirt.name = "RobeSkirt"
	hips.add_child(_robe_skirt)

	# Tunica che lascia appena intravedere gli stivali alla base e oscilla sul passo
	var skirt: MeshInstance3D = MeshInstance3D.new()
	skirt.name = "SkirtMesh"
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 0.37
	cm.height = 0.70
	cm.radial_segments = 8
	cm.rings = 1
	skirt.mesh = cm
	skirt.position = Vector3(0.0, -0.33, 0.0)
	skirt.material_override = mat_torso
	_robe_skirt.add_child(skirt)

	var sash: MeshInstance3D = _make_box("RobeSash", Vector3(0.46, 0.10, 0.35), Vector3(0.0, 0.04, 0.0), mat_accent)
	_robe_skirt.add_child(sash)


func _build_torso_and_head(config: Dictionary) -> void:
	spine = Node3D.new()
	spine.name = "Spine"
	spine.position = Vector3(0.0, 0.08, 0.0)
	hips.add_child(spine)

	_torso_group = Node3D.new()
	_torso_group.name = "SlotTorso"
	spine.add_child(_torso_group)

	var chest_w: float = 0.52 if archetype == "hollow" else (0.44 if archetype == "robed" else 0.48)
	var chest_h: float = 0.56 if archetype == "hollow" else 0.52
	var chest: MeshInstance3D = _make_box("ChestMesh", Vector3(chest_w, chest_h, 0.29), Vector3(0.0, chest_h * 0.5, 0.0), mat_torso)
	_torso_group.add_child(chest)

	if archetype != "robed":
		var plate: MeshInstance3D = _make_box("Breastplate", Vector3(chest_w * 0.86, chest_h * 0.52, 0.07), Vector3(0.0, chest_h * 0.62, -0.15), mat_torso)
		_torso_group.add_child(plate)
		var surcoat: MeshInstance3D = _make_box("SurcoatStrip", Vector3(0.14, 0.34, 0.05), Vector3(0.0, 0.16, -0.155), mat_accent)
		_torso_group.add_child(surcoat)
	else:
		var mantle: MeshInstance3D = _make_box("CloakMantle", Vector3(0.62, 0.22, 0.38), Vector3(0.0, chest_h - 0.06, 0.02), mat_accent)
		_torso_group.add_child(mantle)

	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, chest_h + 0.04, 0.0)
	spine.add_child(head_pivot)

	var neck: MeshInstance3D = _make_box("Neck", Vector3(0.14, 0.10, 0.14), Vector3(0.0, 0.02, 0.0), mat_dark_joint)
	head_pivot.add_child(neck)

	_head_mesh_group = Node3D.new()
	_head_mesh_group.name = "SlotHead"
	_head_mesh_group.position = Vector3(0.0, 0.18, 0.0)
	head_pivot.add_child(_head_mesh_group)

	if archetype == "robed":
		var hood: MeshInstance3D = _make_box("HoodMesh", Vector3(0.32, 0.34, 0.34), Vector3.ZERO, mat_head)
		_head_mesh_group.add_child(hood)
		var hood_tail: MeshInstance3D = _make_box("HoodTail", Vector3(0.22, 0.16, 0.18), Vector3(0.0, -0.02, 0.19), mat_head)
		_head_mesh_group.add_child(hood_tail)
		var mask_mat: StandardMaterial3D = _make_mat(Color(0.07, 0.07, 0.09), 0.1, 0.9, "cloth")
		var face: MeshInstance3D = _make_box("FaceMask", Vector3(0.22, 0.18, 0.06), Vector3(0.0, -0.02, -0.155), mask_mat)
		_head_mesh_group.add_child(face)
	else:
		var helm: MeshInstance3D = _make_box("HelmBase", Vector3(0.30, 0.31, 0.31), Vector3.ZERO, mat_head)
		_head_mesh_group.add_child(helm)
		var crown: MeshInstance3D = _make_box("HelmCrown", Vector3(0.24, 0.07, 0.25), Vector3(0.0, 0.17, 0.0), mat_head)
		_head_mesh_group.add_child(crown)

		_visor_mat = StandardMaterial3D.new()
		if archetype == "hollow":
			_visor_mat.albedo_color = Color(1.0, 0.34, 0.12)
			_visor_mat.emission_enabled = true
			_visor_mat.emission = Color(1.0, 0.32, 0.10)
			_visor_mat.emission_energy_multiplier = 2.6
		else:
			var vcol: Color = config.get("visor_color", Color(0.62, 0.18, 0.16)) as Color
			_visor_mat.albedo_color = vcol
			_visor_mat.roughness = 0.5
			VisualStyle.register_entity_material(_visor_mat, "armor")

		_visor_mesh = _make_box("HelmVisor", Vector3(0.26, 0.065, 0.08), Vector3(0.0, 0.01, -0.145), _visor_mat)
		_head_mesh_group.add_child(_visor_mesh)

		if archetype == "hollow":
			var crest: MeshInstance3D = _make_box("HollowCrest", Vector3(0.07, 0.18, 0.26), Vector3(0.0, 0.22, 0.02), mat_accent)
			_head_mesh_group.add_child(crest)

	head_socket = Node3D.new()
	head_socket.name = "HeadSocket"
	head_socket.position = Vector3(0.0, 0.18, 0.0)
	head_pivot.add_child(head_socket)


func _build_articulated_arms() -> void:
	var sx: float = 0.34 if archetype == "hollow" else (0.29 if archetype == "robed" else 0.32)
	var sy: float = 0.50 if archetype == "hollow" else 0.46

	shoulder_r = _create_arm_chain("Right", sx, sy)
	shoulder_l = _create_arm_chain("Left", -sx, sy)
	spine.add_child(shoulder_r)
	spine.add_child(shoulder_l)


func _create_arm_chain(side_name: String, x_off: float, y_off: float) -> Node3D:
	var sh_piv: Node3D = Node3D.new()
	sh_piv.name = "Shoulder" + side_name
	sh_piv.position = Vector3(x_off, y_off, 0.0)

	if archetype != "robed":
		var pauldron: MeshInstance3D = _make_box("Pauldron" + side_name, Vector3(0.22, 0.18, 0.25), Vector3(0.03 * signf(x_off), 0.02, 0.0), mat_shoulders)
		sh_piv.add_child(pauldron)
		if side_name == "Left":
			_pauldron_l = pauldron
		else:
			_pauldron_r = pauldron

	var u_arm_mat: StandardMaterial3D = mat_torso if archetype == "robed" else mat_dark_joint
	var upper: MeshInstance3D = _make_box("UpperArm" + side_name, Vector3(0.135, 0.32, 0.145), Vector3(0.0, -0.15, 0.0), u_arm_mat)
	sh_piv.add_child(upper)

	var el_piv: Node3D = Node3D.new()
	el_piv.name = "Elbow" + side_name
	el_piv.position = Vector3(0.0, -0.30, 0.0)
	sh_piv.add_child(el_piv)

	var forearm: MeshInstance3D = _make_box("Forearm" + side_name, Vector3(0.125, 0.30, 0.135), Vector3(0.0, -0.14, 0.0), mat_torso)
	el_piv.add_child(forearm)

	var hand: MeshInstance3D = _make_box("Hand" + side_name, Vector3(0.105, 0.105, 0.115), Vector3(0.0, -0.30, -0.01), mat_dark_joint)
	el_piv.add_child(hand)

	var sock: Node3D = Node3D.new()
	sock.name = side_name + "HandSocket"
	sock.position = Vector3(0.0, -0.32, -0.03)
	el_piv.add_child(sock)

	if side_name == "Right":
		elbow_r = el_piv
		right_hand_socket = sock
	else:
		elbow_l = el_piv
		left_hand_socket = sock
	return sh_piv


func _build_sockets() -> void:
	back_socket = Node3D.new()
	back_socket.name = "BackSocket"
	back_socket.position = Vector3(0.0, 0.30, 0.21)
	spine.add_child(back_socket)


func get_right_hand_socket() -> Node3D:
	return right_hand_socket


func get_left_hand_socket() -> Node3D:
	return left_hand_socket


func get_back_socket() -> Node3D:
	return back_socket


func get_head_socket() -> Node3D:
	return head_socket


func get_body_materials() -> Array[StandardMaterial3D]:
	return [mat_torso, mat_head, mat_shoulders, mat_legs]


func apply_armor_slot_scale(slot_name: String, scale_mult: float) -> void:
	var s: Vector3 = Vector3(scale_mult, scale_mult, scale_mult)
	match slot_name:
		"chest":
			if _torso_group != null:
				_torso_group.scale = s
		"head":
			if _head_mesh_group != null:
				_head_mesh_group.scale = s
		"shoulders":
			if _pauldron_l != null:
				_pauldron_l.scale = s
			if _pauldron_r != null:
				_pauldron_r.scale = s
		"legs":
			for n: Node3D in _legs_scale_nodes:
				if is_instance_valid(n):
					n.scale = Vector3(scale_mult, 1.0, scale_mult)


func set_visor_state(vis: bool, col: Color) -> void:
	if _visor_mesh != null:
		_visor_mesh.visible = vis
	if _visor_mat != null:
		_visor_mat.albedo_color = col


## Orienta un arto (asse locale -Y) verso `dir` nello spazio genitore, con twist `roll_rad`
## attorno all'asse dell'arto: zero gimbal lock su qualsiasi fendente, spazzata o affondo!
func _aim_limb_quat(dir: Vector3, roll_rad: float = 0.0) -> Quaternion:
	var d: Vector3 = dir.normalized()
	if d.length_squared() < 0.0001:
		return Quaternion.IDENTITY
	var y_axis: Vector3 = -d # l'arto punta lungo -Y
	var ref_up: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x_axis: Vector3 = ref_up.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var b: Basis = Basis(x_axis, y_axis, z_axis).orthonormalized()
	var q: Quaternion = b.get_rotation_quaternion()
	if absf(roll_rad) > 0.0001:
		q = q * Quaternion(Vector3.UP, roll_rad)
	return q.normalized()


func _euler_quat(rot: Vector3) -> Quaternion:
	return Basis.from_euler(rot).get_rotation_quaternion()


## IK analitico a 2 ossa (legge dei coseni) nello spazio locale di `spine`.
## Garantisce che una mano raggiunga esattamente il punto target (es. mano SX sul pomolo in 2M)
## senza mai lasciare spazio vuoto tra le due mani!
func _solve_arm_ik(shoulder_pos: Vector3, target_pos: Vector3, pole_dir: Vector3, l1: float = 0.30, l2: float = 0.32) -> Dictionary:
	var to_tgt: Vector3 = target_pos - shoulder_pos
	var raw_dist: float = to_tgt.length()
	if raw_dist < 0.001:
		return {"sh_q": Quaternion.IDENTITY, "el_x": 0.4}

	var d: float = clampf(raw_dist, 0.08, l1 + l2 - 0.004)
	var dir: Vector3 = to_tgt / raw_dist

	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var alpha: float = acos(cos_a)

	var cos_b: float = clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0)
	var elbow_bend: float = clampf(PI - acos(cos_b), 0.06, 2.35)

	var pole_perp: Vector3 = pole_dir - dir * pole_dir.dot(dir)
	if pole_perp.length_squared() < 0.0001:
		pole_perp = Vector3.BACK - dir * Vector3.BACK.dot(dir)
	pole_perp = pole_perp.normalized()

	var upper_dir: Vector3 = (dir * cos(alpha) + pole_perp * sin(alpha)).normalized()
	var elbow_pos: Vector3 = shoulder_pos + upper_dir * l1
	var forearm_dir: Vector3 = (target_pos - elbow_pos).normalized()

	# L'arto punta lungo -Y e il gomito flette positivamente attorno a +X (portando -Y verso -Z)
	var y_axis: Vector3 = -upper_dir
	var bend_fwd: Vector3 = forearm_dir - upper_dir * forearm_dir.dot(upper_dir)
	if bend_fwd.length_squared() < 0.0001:
		bend_fwd = -pole_perp
	var z_axis: Vector3 = -bend_fwd.normalized()
	var x_axis: Vector3 = y_axis.cross(z_axis).normalized()
	z_axis = x_axis.cross(y_axis).normalized()

	return {
		"sh_q": Basis(x_axis, y_axis, z_axis).orthonormalized().get_rotation_quaternion(),
		"el_x": elbow_bend,
	}


## Calcola in spazio `spine` la posizione target del pomolo (sotto la mano destra) data la posa del braccio DX.
func _estimate_right_pommel_in_spine(sh_r_q: Quaternion, el_r_x: float, rh_sock_rot: Vector3, is_blocking: bool) -> Vector3:
	var sh_b: Basis = Basis(sh_r_q)
	var el_pos: Vector3 = shoulder_r.position + sh_b * Vector3(0.0, -0.30, 0.0)
	var el_b: Basis = sh_b * Basis(Vector3.RIGHT, el_r_x)
	var hand_pos: Vector3 = el_pos + el_b * Vector3(0.0, -0.32, -0.03)
	var sock_b: Basis = el_b * Basis.from_euler(rh_sock_rot)
	var wp_euler: Vector3 = Vector3(deg_to_rad(-90.0), deg_to_rad(64.0), 0.0) if is_blocking else Vector3(deg_to_rad(-98.0), deg_to_rad(18.0), deg_to_rad(-16.0))
	var wp_b: Basis = sock_b * Basis.from_euler(wp_euler)
	# Il pomolo si trova circa 0.15m sotto l'impugnatura DX lungo -Y della spada
	return hand_pos + wp_b * Vector3(0.0, -0.15, 0.0)


func update_pose(delta: float, motion: Dictionary) -> void:
	if hips == null or spine == null:
		return

	_idle_time += delta
	var state: String = str(motion.get("state", "locomotion"))
	var speed_ratio: float = clampf(float(motion.get("speed_ratio", 0.0)), 0.0, 1.45)
	var local_vel: Vector2 = motion.get("local_vel", Vector2.ZERO) as Vector2
	var is_grounded: bool = bool(motion.get("is_grounded", true))
	var vel_y: float = float(motion.get("vel_y", 0.0))
	var is_sprinting: bool = bool(motion.get("is_sprinting", false))
	var is_blocking: bool = bool(motion.get("is_blocking", false))
	var is_two_handed: bool = bool(motion.get("is_two_handed", false))
	var using_shield: bool = bool(motion.get("using_shield", false))
	var using_left_weapon: bool = bool(motion.get("using_left_weapon", false))
	var holding_bow: bool = bool(motion.get("holding_bow", false))

	if is_grounded and not _was_grounded:
		_landing_squash = 1.0
	_was_grounded = is_grounded
	_landing_squash = maxf(0.0, _landing_squash - delta * 5.5)

	# Trasformazioni target di default (Idle)
	var target_hips_pos: Vector3 = Vector3(0.0, _base_hips_y, 0.0)
	var target_hips_rot: Vector3 = Vector3.ZERO
	var target_spine_rot: Vector3 = Vector3.ZERO
	var target_head_rot: Vector3 = Vector3.ZERO

	var target_hip_l: Vector3 = Vector3(deg_to_rad(3.0), 0.0, deg_to_rad(-2.5))
	var target_knee_l: Vector3 = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
	var target_hip_r: Vector3 = Vector3(deg_to_rad(-3.0), 0.0, deg_to_rad(2.5))
	var target_knee_r: Vector3 = Vector3(deg_to_rad(-6.0), 0.0, 0.0)

	# Braccia espresse in Quaternion (niente gimbal lock!) + flessione gomito + orientamento polso arma
	var target_sh_r_q: Quaternion = _aim_limb_quat(Vector3(0.16, -0.94, -0.28), 0.0)
	var target_el_r: Vector3 = Vector3(deg_to_rad(26.0), 0.0, 0.0)
	var target_sh_l_q: Quaternion = _aim_limb_quat(Vector3(-0.16, -0.94, -0.25), 0.0)
	var target_el_l: Vector3 = Vector3(deg_to_rad(22.0), 0.0, 0.0)

	# Orientamento polso per arma DX e SX (default: lama inclinata naturalmente avanti-alto)
	var target_rh_sock_rot: Vector3 = Vector3.ZERO
	var target_lh_sock_rot: Vector3 = Vector3.ZERO
	var lock_left_to_pommel: bool = false

	var blend_speed: float = 17.0

	# 1) Respiro base in Idle
	var breath: float = sin(_idle_time * 2.4)
	if state != "dead":
		target_hips_pos.y += breath * 0.012 - _landing_squash * 0.11
		target_spine_rot.x += breath * 0.028 - _landing_squash * 0.10

	# 2) Locomozione gambe (funziona anche per NPC "robed" se si muovono!)
	var moving: bool = speed_ratio > 0.06 and is_grounded and state != "roll" and state != "staggered" and state != "guard_break" and state != "dead"
	if moving:
		var freq: float = lerpf(6.5, 11.8, clampf(speed_ratio, 0.0, 1.2))
		_walk_phase = fmod(_walk_phase + delta * freq, TAU)
		var s: float = sin(_walk_phase)
		var c: float = cos(_walk_phase)
		var amp: float = clampf(speed_ratio, 0.0, 1.15)
		var dir_sign: float = -1.0 if local_vel.y < -0.25 else 1.0
		var strafe: float = clampf(local_vel.x, -1.0, 1.0)

		target_hips_pos.y = _base_hips_y + absf(c) * 0.075 * amp - 0.03 * amp - _landing_squash * 0.11
		target_hips_rot.y = s * 0.12 * amp * dir_sign
		target_hips_rot.z = -strafe * 0.06 + s * 0.035 * amp

		var lean_fwd: float = (0.28 if is_sprinting else 0.13) * amp * dir_sign
		target_spine_rot.x = -lean_fwd
		target_spine_rot.y = -s * 0.14 * amp * dir_sign
		target_head_rot.x = lean_fwd * 0.65

		var stride_fwd: float = (0.78 if is_sprinting else 0.56) * amp * dir_sign
		var stride_side: float = strafe * 0.28
		target_hip_l = Vector3(s * stride_fwd, 0.0, -0.04 + s * stride_side)
		target_hip_r = Vector3(-s * stride_fwd, 0.0, 0.04 - s * stride_side)

		var lift_l: float = clampf(-c * dir_sign * 0.5 + 0.5, 0.0, 1.0)
		var lift_r: float = clampf(c * dir_sign * 0.5 + 0.5, 0.0, 1.0)
		var knee_max: float = (1.18 if is_sprinting else 0.82) * amp
		target_knee_l = Vector3(-0.08 - lift_l * knee_max, 0.0, 0.0)
		target_knee_r = Vector3(-0.08 - lift_r * knee_max, 0.0, 0.0)

		var arm_swing: float = (0.55 if is_sprinting else 0.34) * amp * dir_sign
		target_sh_r_q = _aim_limb_quat(Vector3(0.18, -0.88, -0.26 - (-s) * arm_swing), 0.0)
		target_el_r = Vector3(deg_to_rad(32.0 + maxf(0.0, -s) * 26.0 * amp), 0.0, 0.0)
		target_sh_l_q = _aim_limb_quat(Vector3(-0.18, -0.88, -0.24 - s * arm_swing), 0.0)
		target_el_l = Vector3(deg_to_rad(30.0 + maxf(0.0, s) * 26.0 * amp), 0.0, 0.0)

		if _robe_skirt != null:
			_robe_skirt.rotation.x = sin(_walk_phase) * 0.09 * amp
			_robe_skirt.rotation.z = cos(_walk_phase) * 0.04 * amp
	elif _robe_skirt != null:
		_robe_skirt.rotation.x = lerpf(_robe_skirt.rotation.x, breath * 0.018, clampf(6.0 * delta, 0.0, 1.0))
		_robe_skirt.rotation.z = lerpf(_robe_skirt.rotation.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))

	# 3) Pose NPC (lanterna / bastone / dialogo)
	if archetype == "robed":
		var is_merch: bool = bool(motion.get("is_merchant", false))
		var talking: bool = (state == "talking")
		if is_merch:
			target_sh_r_q = _aim_limb_quat(Vector3(0.20, -0.55, -0.80 + breath * 0.03), 0.0)
			target_el_r = Vector3(deg_to_rad(44.0), 0.0, 0.0)
		else:
			target_sh_r_q = _aim_limb_quat(Vector3(0.24, -0.82, -0.52 + breath * 0.02), 0.0)
			target_el_r = Vector3(deg_to_rad(34.0), 0.0, 0.0)
		if talking:
			target_head_rot.x = sin(_idle_time * 4.2) * 0.08 - 0.05
			target_sh_l_q = _aim_limb_quat(Vector3(-0.26, -0.58, -0.76 - sin(_idle_time * 3.4) * 0.12), 0.0)
			target_el_l = Vector3(deg_to_rad(56.0), 0.0, 0.0)

	# 4) Stance arma base (Arco / 2 Mani / Scudo / Dual-Wield)
	if archetype != "robed" and state != "dead":
		if holding_bow:
			target_spine_rot.y = deg_to_rad(-36.0)
			target_head_rot.y = deg_to_rad(32.0)
			# Braccio SX steso in avanti a reggere l'arco, braccio DX pronto vicino alla corda
			target_sh_l_q = _aim_limb_quat(Vector3(0.18, 0.04, -0.98), 0.0)
			target_el_l = Vector3(deg_to_rad(8.0), 0.0, 0.0)
			target_sh_r_q = _aim_limb_quat(Vector3(0.32, -0.22, -0.92), 0.0)
			target_el_r = Vector3(deg_to_rad(82.0), 0.0, 0.0)
		elif is_two_handed:
			lock_left_to_pommel = true
			if is_blocking:
				# Guardia con spada a 2 mani: entrambe le mani sul petto, lama di traverso
				target_spine_rot.x = -0.08
				target_spine_rot.y = deg_to_rad(8.0)
				target_sh_r_q = _aim_limb_quat(Vector3(-0.08, -0.52, -0.85), 0.0)
				target_el_r = Vector3(deg_to_rad(32.0), 0.0, 0.0)
				target_rh_sock_rot = Vector3.ZERO
			else:
				# Guardia a 2 mani stile Dark Souls: entrambe le mani unite sull'elsa davanti al fianco DX
				var sway_x: float = sin(_walk_phase) * 0.035 * clampf(speed_ratio, 0.0, 1.0) if moving else 0.0
				var sway_y: float = cos(_walk_phase * 2.0) * 0.02 * clampf(speed_ratio, 0.0, 1.0) if moving else breath * 0.012
				target_spine_rot.y += deg_to_rad(-16.0)
				target_head_rot.y += deg_to_rad(14.0)
				var rh_target: Vector3 = Vector3(0.12 + sway_x, 0.16 + sway_y, -0.44 if not is_sprinting else -0.38)
				var ik_r: Dictionary = _solve_arm_ik(shoulder_r.position, rh_target, Vector3(0.82, -0.25, 0.55))
				target_sh_r_q = ik_r["sh_q"] as Quaternion
				target_el_r = Vector3(float(ik_r["el_x"]), 0.0, 0.0)
		else:
			if using_shield:
				if is_blocking:
					# Parata con scudo: braccio SX alzato davanti al petto a 90° esatti cosi' lo scudo sta dritto frontale!
					target_spine_rot.y = deg_to_rad(14.0)
					target_spine_rot.x -= 0.07
					target_sh_l_q = _aim_limb_quat(Vector3(0.24, -0.52, -0.82), 0.0)
					target_el_l = Vector3(deg_to_rad(32.4), 0.0, 0.0)
				else:
					target_sh_l_q = _aim_limb_quat(Vector3(-0.28, -0.82, -0.48), 0.0)
					target_el_l = Vector3(deg_to_rad(36.0), 0.0, 0.0)
			elif using_left_weapon and not moving:
				target_sh_l_q = _aim_limb_quat(Vector3(-0.22, -0.82, -0.52), 0.0)
				target_el_l = Vector3(deg_to_rad(36.0), 0.0, 0.0)

	# 5) Stati d'azione prioritari
	match state:
		"airborne":
			var rise: float = clampf(vel_y / 8.0, -1.0, 1.0)
			target_hips_pos.y = _base_hips_y + 0.04
			target_spine_rot.x = -0.14 if rise > 0.0 else 0.08
			target_hip_l = Vector3(deg_to_rad(42.0 if rise > 0.0 else 22.0), 0.0, deg_to_rad(-6.0))
			target_knee_l = Vector3(deg_to_rad(-68.0 if rise > 0.0 else -38.0), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(-14.0 if rise > 0.0 else 10.0), 0.0, deg_to_rad(6.0))
			target_knee_r = Vector3(deg_to_rad(-32.0 if rise > 0.0 else -24.0), 0.0, 0.0)
			if not holding_bow and not is_two_handed:
				target_sh_r_q = _aim_limb_quat(Vector3(0.42, -0.45, -0.78), 0.0)
				target_sh_l_q = _aim_limb_quat(Vector3(-0.42, -0.45, -0.78), 0.0)

		"roll":
			var rp: float = clampf(float(motion.get("roll_progress", 0.0)), 0.0, 1.0)
			var heavy: bool = bool(motion.get("roll_heavy", false))
			var tuck: float = sin(rp * PI)
			target_hips_pos.y = _base_hips_y - (0.34 if heavy else 0.28) * tuck
			target_hips_rot = Vector3(-rp * TAU, 0.0, 0.0)
			target_spine_rot = Vector3(deg_to_rad(-38.0 * tuck), 0.0, 0.0)
			target_head_rot = Vector3(deg_to_rad(-28.0 * tuck), 0.0, 0.0)
			target_hip_l = Vector3(deg_to_rad(86.0 * tuck), 0.0, 0.0)
			target_knee_l = Vector3(deg_to_rad(-112.0 * tuck), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(82.0 * tuck), 0.0, 0.0)
			target_knee_r = Vector3(deg_to_rad(-108.0 * tuck), 0.0, 0.0)
			target_sh_r_q = _aim_limb_quat(Vector3(0.28, -0.35, -0.89), 0.0)
			target_el_r = Vector3(deg_to_rad(94.0 * tuck), 0.0, 0.0)
			target_sh_l_q = _aim_limb_quat(Vector3(-0.28, -0.35, -0.89), 0.0)
			target_el_l = Vector3(deg_to_rad(94.0 * tuck), 0.0, 0.0)
			hips.rotation = target_hips_rot
			blend_speed = 30.0

		"telegraph":
			# Caricamento alto sopra la spalla del Cavaliere Vuoto
			var tp: float = clampf(float(motion.get("attack_progress", 0.0)), 0.0, 1.0)
			var arm_dir: Vector3 = Vector3(lerpf(0.45, 0.62, tp), lerpf(-0.35, 0.92, tp), lerpf(-0.50, 0.35, tp))
			target_spine_rot = Vector3(deg_to_rad(lerpf(0.0, 16.0, tp)), deg_to_rad(lerpf(0.0, -48.0, tp)), 0.0)
			target_head_rot.y = deg_to_rad(lerpf(0.0, 38.0, tp))
			target_sh_r_q = _aim_limb_quat(arm_dir, deg_to_rad(-25.0 * tp))
			target_el_r = Vector3(deg_to_rad(lerpf(30.0, 52.0, tp)), 0.0, 0.0)
			target_rh_sock_rot = Vector3(deg_to_rad(28.0 * tp), 0.0, deg_to_rad(-30.0 * tp))
			target_hip_l = Vector3(deg_to_rad(24.0 * tp), 0.0, deg_to_rad(-8.0))
			target_knee_l = Vector3(deg_to_rad(-26.0 * tp), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(-20.0 * tp), 0.0, deg_to_rad(8.0))
			blend_speed = 24.0

		"attack":
			var phase: String = str(motion.get("attack_phase", "active"))
			var ap: float = clampf(float(motion.get("attack_progress", 0.0)), 0.0, 1.0)
			var hand: String = str(motion.get("attack_hand", "right"))
			var style: String = str(motion.get("attack_style", "slash"))
			var sw_start: float = float(motion.get("attack_swing_start", 80.0))
			var sw_end: float = float(motion.get("attack_swing_end", -75.0))
			var side_sign: float = -1.0 if hand == "left" else 1.0

			match style:
				"bow":
					# Tiro con l'arco: braccio SX teso sull'arco, braccio DX tira la corda alla guancia poi rilascia con rinculo!
					var pull: float = 0.0
					var recoil: float = 0.0
					if phase == "windup":
						pull = _ease_out(ap)
					elif phase == "active":
						pull = lerpf(1.0, -0.15, _ease_out(ap))
						recoil = sin(ap * PI)
					else:
						pull = lerpf(-0.15, 0.0, ap)
						recoil = (1.0 - ap) * 0.25

					target_spine_rot = Vector3(deg_to_rad(4.0 * recoil), deg_to_rad(-44.0), 0.0)
					target_head_rot = Vector3(0.0, deg_to_rad(40.0), 0.0)
					# Mano SX ferma in mira con lieve rinculo in su allo scocco
					target_sh_l_q = _aim_limb_quat(Vector3(0.26, 0.08 + recoil * 0.14, -0.96), 0.0)
					target_el_l = Vector3(deg_to_rad(6.0), 0.0, 0.0)
					# Mano DX arretra verso la spalla/guancia in trazione e scatta indietro al rilascio
					var draw_dir: Vector3 = Vector3(lerpf(0.32, 0.72, maxf(0.0, pull)), lerpf(-0.08, 0.18, maxf(0.0, pull)), lerpf(-0.88, 0.34, clampf(pull, 0.0, 1.0)))
					if pull < 0.0:
						draw_dir = Vector3(0.76, 0.22, 0.56)
					target_sh_r_q = _aim_limb_quat(draw_dir, 0.0)
					target_el_r = Vector3(deg_to_rad(lerpf(62.0, 118.0, clampf(pull, 0.0, 1.0)) - recoil * 48.0), 0.0, 0.0)
					if not moving:
						target_hip_l = Vector3(deg_to_rad(18.0), 0.0, deg_to_rad(-8.0))
						target_knee_l = Vector3(deg_to_rad(-18.0), 0.0, 0.0)
						target_hip_r = Vector3(deg_to_rad(-16.0), 0.0, deg_to_rad(10.0))

				"thrust":
					# AFFONDO VERO: carica arretrata sul fianco, poi stoccata dritta a braccio teso con spada orizzontale su -Z!
					var ext: float = 0.0
					if phase == "windup":
						ext = lerpf(0.0, -1.0, _ease_out(ap))
					elif phase == "active":
						ext = lerpf(-1.0, 1.0, _ease_out(ap))
					else:
						ext = lerpf(1.0, 0.0, ap)

					var lunge_fwd: float = clampf(ext, 0.0, 1.0)
					var coil_back: float = clampf(-ext, 0.0, 1.0)
					target_hips_pos.y = _base_hips_y - 0.14 * lunge_fwd - 0.06 * coil_back
					target_spine_rot = Vector3(deg_to_rad(-22.0 * lunge_fwd + 8.0 * coil_back), deg_to_rad((-42.0 * coil_back + 24.0 * lunge_fwd) * side_sign), 0.0)
					target_head_rot = Vector3(deg_to_rad(16.0 * lunge_fwd), deg_to_rad((34.0 * coil_back - 18.0 * lunge_fwd) * side_sign), 0.0)

					var thrust_dir: Vector3 = Vector3(
						lerpf(0.36 * side_sign, 0.02 * side_sign, clampf(ext * 0.5 + 0.5, 0.0, 1.0)),
						lerpf(-0.28, 0.06, clampf(ext * 0.5 + 0.5, 0.0, 1.0)),
						lerpf(0.84, -0.99, clampf(ext * 0.5 + 0.5, 0.0, 1.0))
					)
					var thrust_elbow: float = lerpf(98.0, 4.0, clampf(ext * 0.5 + 0.5, 0.0, 1.0))
					# Polso disteso: la lama prosegue DRITTA lungo il braccio verso -Z!
					var thrust_wrist: Vector3 = Vector3(deg_to_rad(lerpf(22.0, -76.0, clampf(ext * 0.5 + 0.5, 0.0, 1.0))), 0.0, 0.0)

					if hand == "left":
						target_sh_l_q = _aim_limb_quat(thrust_dir, 0.0)
						target_el_l = Vector3(deg_to_rad(thrust_elbow), 0.0, 0.0)
						target_lh_sock_rot = thrust_wrist
					else:
						target_sh_r_q = _aim_limb_quat(thrust_dir, 0.0)
						target_el_r = Vector3(deg_to_rad(thrust_elbow), 0.0, 0.0)
						target_rh_sock_rot = thrust_wrist
						if is_two_handed:
							target_sh_l_q = _aim_limb_quat(Vector3(lerpf(0.45, 0.25, lunge_fwd), -0.12, lerpf(0.25, -0.92, lunge_fwd)), 0.0)
							target_el_l = Vector3(deg_to_rad(lerpf(92.0, 26.0, lunge_fwd)), 0.0, 0.0)
						else:
							# Braccio opposto bilancia indietro durante l'affondo
							target_sh_l_q = _aim_limb_quat(Vector3(-0.55, -0.45, 0.65 * lunge_fwd - 0.35), 0.0)
							target_el_l = Vector3(deg_to_rad(42.0), 0.0, 0.0)

					# Affondo profondo delle gambe
					target_hip_l = Vector3(deg_to_rad(46.0 * lunge_fwd - 10.0 * coil_back), 0.0, deg_to_rad(-6.0))
					target_knee_l = Vector3(deg_to_rad(-54.0 * lunge_fwd - 14.0 * coil_back), 0.0, 0.0)
					target_hip_r = Vector3(deg_to_rad(-42.0 * lunge_fwd + 18.0 * coil_back), 0.0, deg_to_rad(6.0))
					target_knee_r = Vector3(deg_to_rad(-22.0 * lunge_fwd - 18.0 * coil_back), 0.0, 0.0)

				"slam":
					# SCHIANTO DALL'ALTO (Salto pesante / Mannaia dal cielo / Carica pesante)
					var pitch_t: float = 0.0
					if phase == "windup":
						pitch_t = lerpf(0.25, 1.0, _ease_out(ap))
					elif phase == "active":
						pitch_t = lerpf(1.0, -1.0, _ease_out(ap))
					else:
						pitch_t = lerpf(-1.0, -0.25, ap)

					var up_amt: float = clampf(pitch_t, 0.0, 1.0)
					var down_amt: float = clampf(-pitch_t, 0.0, 1.0)
					target_hips_pos.y = _base_hips_y - 0.18 * down_amt
					target_spine_rot = Vector3(deg_to_rad(22.0 * up_amt - 34.0 * down_amt), deg_to_rad(-16.0 * up_amt + 12.0 * down_amt), 0.0)
					target_head_rot = Vector3(deg_to_rad(-14.0 * up_amt + 24.0 * down_amt), 0.0, 0.0)

					var slam_dir: Vector3 = Vector3(0.16 * side_sign, lerpf(-0.68, 0.96, clampf(pitch_t * 0.5 + 0.5, 0.0, 1.0)), lerpf(-0.72, 0.24, clampf(pitch_t * 0.5 + 0.5, 0.0, 1.0)))
					target_sh_r_q = _aim_limb_quat(slam_dir, 0.0)
					target_el_r = Vector3(deg_to_rad(lerpf(12.0, 46.0, up_amt)), 0.0, 0.0)
					target_rh_sock_rot = Vector3(deg_to_rad(lerpf(-76.0, -35.0, up_amt)), 0.0, 0.0)
					target_sh_l_q = _aim_limb_quat(Vector3(-0.14, slam_dir.y, slam_dir.z), 0.0)
					target_el_l = Vector3(deg_to_rad(lerpf(22.0, 52.0, up_amt)), 0.0, 0.0)
					target_hip_l = Vector3(deg_to_rad(36.0 * down_amt), 0.0, deg_to_rad(-8.0))
					target_knee_l = Vector3(deg_to_rad(-48.0 * down_amt), 0.0, 0.0)
					target_hip_r = Vector3(deg_to_rad(-26.0 * down_amt), 0.0, deg_to_rad(8.0))
					target_knee_r = Vector3(deg_to_rad(-28.0 * down_amt), 0.0, 0.0)

				"sweep":
					# SPAZZATA AMPIA ORIZZONTALE (Spadone / Fendente pesante): arco largo ~210° col piatto orizzontale!
					var az_deg: float = 0.0
					if phase == "windup":
						az_deg = lerpf(25.0 * signf(sw_start), sw_start, _ease_out(ap))
					elif phase == "active":
						az_deg = lerpf(sw_start, sw_end, _ease_in_out(ap))
					else:
						az_deg = lerpf(sw_end, 15.0 * side_sign, ap)

					var az: float = deg_to_rad(az_deg)
					var elev: float = 0.16 if phase == "windup" else (-0.06 if phase == "active" else -0.22)
					var arm_dir: Vector3 = Vector3(sin(az), elev, -cos(az))
					var sweep_dir_sign: float = signf(sw_start - sw_end) # +1 da DX a SX, -1 da SX a DX
					var torso_yaw: float = clampf(-az_deg * 0.48, -56.0, 56.0)

					target_hips_pos.y = _base_hips_y - 0.12
					target_spine_rot = Vector3(deg_to_rad(-16.0 if phase == "active" else -4.0), deg_to_rad(torso_yaw), deg_to_rad(-10.0 * sweep_dir_sign if phase == "active" else 0.0))
					target_head_rot.y = deg_to_rad(-torso_yaw * 0.72)

					# Lama distesa verso l'esterno lungo il braccio per un arco di spazzata pieno e leggibile!
					var wrist_rot: Vector3 = Vector3(deg_to_rad(-76.0), 0.0, 0.0)
					if hand == "left":
						target_sh_l_q = _aim_limb_quat(arm_dir, deg_to_rad(-18.0 * sweep_dir_sign))
						target_el_l = Vector3(deg_to_rad(28.0 if phase == "windup" else 6.0), 0.0, 0.0)
						target_lh_sock_rot = wrist_rot
					else:
						target_sh_r_q = _aim_limb_quat(arm_dir, deg_to_rad(-18.0 * sweep_dir_sign))
						target_el_r = Vector3(deg_to_rad(28.0 if phase == "windup" else 6.0), 0.0, 0.0)
						target_rh_sock_rot = wrist_rot
						if is_two_handed:
							var l_az: float = deg_to_rad(clampf(az_deg - 18.0, -100.0, 105.0))
							target_sh_l_q = _aim_limb_quat(Vector3(sin(l_az) + 0.18, elev - 0.04, -cos(l_az)), 0.0)
							target_el_l = Vector3(deg_to_rad(38.0 if phase == "windup" else 20.0), 0.0, 0.0)

					target_hip_l = Vector3(deg_to_rad(28.0), 0.0, deg_to_rad(-14.0))
					target_knee_l = Vector3(deg_to_rad(-34.0), 0.0, 0.0)
					target_hip_r = Vector3(deg_to_rad(-24.0), 0.0, deg_to_rad(14.0))
					target_knee_r = Vector3(deg_to_rad(-24.0), 0.0, 0.0)

				_:
					# COLPO NORMALE (Fendente diagonale nitido DX->SX o rovescio SX->DX)
					var az_deg: float = 0.0
					var elev_deg: float = 0.0
					var from_right: bool = (sw_start >= sw_end)
					if phase == "windup":
						az_deg = lerpf(20.0 * side_sign, sw_start, _ease_out(ap))
						elev_deg = lerpf(5.0, 44.0 if from_right else -12.0, _ease_out(ap))
					elif phase == "active":
						az_deg = lerpf(sw_start, sw_end, _ease_in_out(ap))
						elev_deg = lerpf(44.0 if from_right else -12.0, -28.0 if from_right else 36.0, _ease_in_out(ap))
					else:
						az_deg = lerpf(sw_end, 18.0 * side_sign, ap)
						elev_deg = lerpf(-28.0 if from_right else 36.0, -24.0, ap)

					var az: float = deg_to_rad(az_deg)
					var el: float = deg_to_rad(elev_deg)
					var arm_dir: Vector3 = Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
					var slash_sign: float = 1.0 if from_right else -1.0
					var torso_yaw: float = clampf(-az_deg * 0.44, -42.0, 42.0)

					target_spine_rot = Vector3(deg_to_rad(-12.0 if phase == "active" else 2.0), deg_to_rad(torso_yaw), 0.0)
					target_head_rot.y = deg_to_rad(-torso_yaw * 0.7)

					var slash_wrist: Vector3 = Vector3(deg_to_rad(-72.0), 0.0, 0.0)
					if hand == "left":
						target_sh_l_q = _aim_limb_quat(arm_dir, deg_to_rad(-14.0 * slash_sign))
						target_el_l = Vector3(deg_to_rad(36.0 if phase == "windup" else 8.0), 0.0, 0.0)
						target_lh_sock_rot = slash_wrist
					else:
						target_sh_r_q = _aim_limb_quat(arm_dir, deg_to_rad(-14.0 * slash_sign))
						target_el_r = Vector3(deg_to_rad(36.0 if phase == "windup" else 8.0), 0.0, 0.0)
						target_rh_sock_rot = slash_wrist
						if is_two_handed:
							var l_az: float = deg_to_rad(clampf(az_deg - 15.0, -90.0, 95.0))
							target_sh_l_q = _aim_limb_quat(Vector3(sin(l_az) * cos(el) + 0.14, sin(el) - 0.05, -cos(l_az) * cos(el)), 0.0)
							target_el_l = Vector3(deg_to_rad(48.0 if phase == "windup" else 24.0), 0.0, 0.0)

					if not moving:
						target_hip_l = Vector3(deg_to_rad(22.0 if phase == "active" else 10.0), 0.0, deg_to_rad(-7.0))
						target_knee_l = Vector3(deg_to_rad(-24.0 if phase == "active" else -12.0), 0.0, 0.0)
						target_hip_r = Vector3(deg_to_rad(-18.0 if phase == "active" else -8.0), 0.0, deg_to_rad(7.0))
			blend_speed = 34.0

		"parry":
			# Parry pulito stile Dark Souls (zero doppio movimento / zero arretramento del gomito):
			# 0.00..0.20 = affonda SUBITO in basso a destra in diagonale (gomito disteso davanti al busto)
			# 0.20..0.62 = arco unico continuo dal basso-destra verso l'alto e poi esterno a sinistra
			# 0.62..1.00 = rientro fluido in guardia
			var pp: float = clampf(float(motion.get("parry_progress", 0.0)), 0.0, 1.0)
			var f_t: float = _ease_out(clampf((pp - 0.20) / 0.42, 0.0, 1.0))
			var r_t: float = clampf((pp - 0.62) / 0.38, 0.0, 1.0)

			var low_right: Vector3 = Vector3(0.54, -0.68, -0.50)
			var high_left: Vector3 = Vector3(-0.84, 0.58, -0.22)

			if using_shield or using_left_weapon:
				var p_dir: Vector3
				var el_deg: float
				var yaw_deg: float
				if pp < 0.20:
					# Punta subito in basso a destra senza piegare indietro il gomito!
					p_dir = low_right
					el_deg = 22.0
					yaw_deg = 20.0
				elif pp < 0.62:
					# Arco continuo verso l'alto-frontale e poi esterno a sinistra
					var mid_front: float = sin(f_t * PI)
					p_dir = low_right.lerp(high_left, f_t) + Vector3(0.0, mid_front * 0.28, -mid_front * 0.52)
					el_deg = lerpf(22.0, 10.0, f_t)
					yaw_deg = lerpf(20.0, -36.0, f_t)
				else:
					p_dir = high_left.lerp(Vector3(-0.28, -0.82, -0.48), r_t)
					el_deg = lerpf(10.0, 36.0, r_t)
					yaw_deg = lerpf(-36.0, 0.0, r_t)

				target_hips_pos.y = _base_hips_y - 0.06 * (1.0 - r_t)
				target_spine_rot = Vector3(deg_to_rad(-6.0 * (1.0 - r_t)), deg_to_rad(yaw_deg), deg_to_rad(-7.0 * f_t * (1.0 - r_t)))
				target_head_rot.y = deg_to_rad(-yaw_deg * 0.65)
				target_sh_l_q = _aim_limb_quat(p_dir, deg_to_rad(lerpf(12.0, -34.0, f_t) * (1.0 - r_t)))
				target_el_l = Vector3(deg_to_rad(el_deg), 0.0, 0.0)
				if using_left_weapon:
					target_lh_sock_rot = Vector3(deg_to_rad(-74.0 * (1.0 - r_t)), 0.0, 0.0)
			else:
				# Parry Spada (2 Mani o 1M): subito giu' in basso a destra in diagonale, poi tira su in un arco unico!
				var sw_low_right: Vector3 = Vector3(0.58, -0.68, -0.45)
				var sw_high_left: Vector3 = Vector3(-0.74, 0.64, -0.26)
				var p_dir: Vector3
				var el_deg: float
				var yaw_deg: float
				if pp < 0.20:
					p_dir = sw_low_right
					el_deg = 16.0
					yaw_deg = -22.0
				elif pp < 0.62:
					var mid_front: float = sin(f_t * PI)
					p_dir = sw_low_right.lerp(sw_high_left, f_t) + Vector3(0.0, mid_front * 0.26, -mid_front * 0.50)
					el_deg = lerpf(16.0, 10.0, f_t)
					yaw_deg = lerpf(-22.0, 34.0, f_t)
				else:
					p_dir = sw_high_left.lerp(Vector3(-0.12, -0.62, -0.78), r_t)
					el_deg = lerpf(10.0, 52.0, r_t)
					yaw_deg = lerpf(34.0, -14.0 if is_two_handed else 0.0, r_t)

				target_hips_pos.y = _base_hips_y - 0.06 * (1.0 - r_t)
				target_spine_rot = Vector3(deg_to_rad(-6.0 * (1.0 - r_t)), deg_to_rad(yaw_deg), deg_to_rad(-6.0 * f_t * (1.0 - r_t)))
				target_head_rot.y = deg_to_rad(-yaw_deg * 0.65)
				target_sh_r_q = _aim_limb_quat(p_dir, deg_to_rad(lerpf(14.0, -28.0, f_t) * (1.0 - r_t)))
				target_el_r = Vector3(deg_to_rad(el_deg), 0.0, 0.0)
				# Lama allineata dritta verso l'esterno fin dall'inizio (niente scatto inverso del polso)
				target_rh_sock_rot = Vector3(deg_to_rad(-74.0 * (1.0 - r_t)), 0.0, 0.0)
				if is_two_handed:
					var l_dir: Vector3 = Vector3(clampf(p_dir.x + 0.22, -0.58, 0.78), p_dir.y - 0.04, p_dir.z - 0.06)
					target_sh_l_q = _aim_limb_quat(l_dir, 0.0)
					target_el_l = Vector3(deg_to_rad(clampf(el_deg + 16.0, 18.0, 58.0)), 0.0, 0.0)
			blend_speed = 42.0

		"use_item":
			lock_left_to_pommel = false
			var up: float = clampf(float(motion.get("use_item_progress", 0.0)), 0.0, 1.0)
			var uid: String = str(motion.get("use_item_id", "flask"))
			var raise: float = sin(up * PI)
			if uid == "firebomb":
				var throw_dir: Vector3 = Vector3(0.32, lerpf(0.88, -0.18, up), lerpf(0.38, -0.94, up))
				target_spine_rot.x = deg_to_rad(lerpf(16.0, -22.0, up))
				target_sh_r_q = _aim_limb_quat(throw_dir, 0.0)
				target_el_r = Vector3(deg_to_rad(lerpf(62.0, 10.0, up)), 0.0, 0.0)
			else:
				target_head_rot.x = deg_to_rad(20.0 * raise)
				target_sh_l_q = _aim_limb_quat(Vector3(0.28 * raise - 0.12, lerpf(-0.85, 0.25, raise), -0.82), 0.0)
				target_el_l = Vector3(deg_to_rad(lerpf(28.0, 108.0, raise)), 0.0, 0.0)
			blend_speed = 22.0

		"recover_souls":
			lock_left_to_pommel = false
			# Posa breve di assorbimento Anime: petto aperto verso l'alto e braccia che richiamano energia
			var sp: float = clampf(float(motion.get("soul_recover_progress", 0.5)), 0.0, 1.0)
			var lift: float = sin(sp * PI)
			target_hips_pos.y = _base_hips_y + 0.03 * lift
			target_spine_rot = Vector3(deg_to_rad(18.0 * lift), 0.0, 0.0)
			target_head_rot = Vector3(deg_to_rad(22.0 * lift), 0.0, 0.0)
			target_sh_l_q = _aim_limb_quat(Vector3(-0.62, lerpf(-0.6, 0.55, lift), -0.52), 0.0)
			target_el_l = Vector3(deg_to_rad(lerpf(28.0, 54.0, lift)), 0.0, 0.0)
			target_sh_r_q = _aim_limb_quat(Vector3(0.62, lerpf(-0.6, 0.45, lift), -0.52), 0.0)
			target_el_r = Vector3(deg_to_rad(lerpf(28.0, 48.0, lift)), 0.0, 0.0)
			blend_speed = 18.0

		"blockstun":
			target_spine_rot.x = deg_to_rad(14.0)
			target_hips_pos.y = _base_hips_y - 0.06
			blend_speed = 24.0

		"guard_break":
			lock_left_to_pommel = false
			var gb: float = clampf(float(motion.get("guard_break_ratio", 0.5)), 0.0, 1.0)
			var wobble: float = sin(_idle_time * 20.0) * 0.14 * gb
			target_hips_pos.y = _base_hips_y - 0.12
			target_spine_rot = Vector3(deg_to_rad(18.0), 0.0, wobble)
			target_head_rot = Vector3(deg_to_rad(16.0), 0.0, -wobble)
			target_sh_r_q = _aim_limb_quat(Vector3(0.74, -0.58, -0.34), 0.0)
			target_el_r = Vector3(deg_to_rad(32.0), 0.0, 0.0)
			target_sh_l_q = _aim_limb_quat(Vector3(-0.74, -0.58, -0.34), 0.0)
			target_el_l = Vector3(deg_to_rad(32.0), 0.0, 0.0)
			target_hip_l = Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(-10.0))
			target_knee_l = Vector3(deg_to_rad(-28.0), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(10.0))
			target_knee_r = Vector3(deg_to_rad(-28.0), 0.0, 0.0)

		"staggered":
			lock_left_to_pommel = false
			var sw: float = sin(_idle_time * 8.0) * 0.08
			target_hips_pos.y = _base_hips_y - 0.16
			target_spine_rot = Vector3(deg_to_rad(24.0), 0.0, sw)
			target_head_rot = Vector3(deg_to_rad(14.0), 0.0, -sw)
			target_sh_r_q = _aim_limb_quat(Vector3(0.84, -0.42, 0.34), 0.0)
			target_el_r = Vector3(deg_to_rad(26.0), 0.0, 0.0)
			target_sh_l_q = _aim_limb_quat(Vector3(-0.82, -0.44, 0.34), 0.0)
			target_el_l = Vector3(deg_to_rad(24.0), 0.0, 0.0)
			target_hip_l = Vector3(deg_to_rad(26.0), 0.0, deg_to_rad(-12.0))
			target_knee_l = Vector3(deg_to_rad(-44.0), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(22.0), 0.0, deg_to_rad(12.0))
			target_knee_r = Vector3(deg_to_rad(-40.0), 0.0, 0.0)

		"dead":
			lock_left_to_pommel = false
			# Morte in 2 tempi: 0..0.38 crollo sulle ginocchia, 0.38..1.0 caduta in avanti/lato a terra
			var dp: float = clampf(float(motion.get("death_progress", 1.0)), 0.0, 1.0)
			var kneel: float = clampf(dp / 0.38, 0.0, 1.0)
			var fall: float = _ease_in_out(clampf((dp - 0.34) / 0.66, 0.0, 1.0))

			target_hips_pos = Vector3(0.0, lerpf(lerpf(_base_hips_y, 0.42, kneel), 0.18, fall), lerpf(0.0, -0.18, fall))
			target_hips_rot = Vector3(deg_to_rad(lerpf(0.0, -84.0, fall)), deg_to_rad(lerpf(0.0, 14.0, fall)), deg_to_rad(lerpf(0.0, 18.0, fall)))
			target_spine_rot = Vector3(deg_to_rad(lerpf(-26.0, -8.0, fall) * kneel), 0.0, deg_to_rad(10.0 * fall))
			target_head_rot = Vector3(deg_to_rad(-28.0 * kneel), deg_to_rad(24.0 * fall), 0.0)

			# Ginocchia che cedono e poi restano distese/piegate a terra
			target_hip_l = Vector3(deg_to_rad(lerpf(62.0 * kneel, 16.0, fall)), 0.0, deg_to_rad(-12.0))
			target_knee_l = Vector3(deg_to_rad(lerpf(-118.0 * kneel, -22.0, fall)), 0.0, 0.0)
			target_hip_r = Vector3(deg_to_rad(lerpf(56.0 * kneel, 8.0, fall)), 0.0, deg_to_rad(14.0))
			target_knee_r = Vector3(deg_to_rad(lerpf(-112.0 * kneel, -14.0, fall)), 0.0, 0.0)

			# Braccia che si abbandonano lungo il terreno
			target_sh_r_q = _aim_limb_quat(Vector3(lerpf(0.28, 0.65, fall), lerpf(-0.88, -0.25, fall), lerpf(-0.35, -0.72, fall)), 0.0)
			target_el_r = Vector3(deg_to_rad(lerpf(38.0, 18.0, fall)), 0.0, 0.0)
			target_sh_l_q = _aim_limb_quat(Vector3(lerpf(-0.28, -0.72, fall), lerpf(-0.88, -0.20, fall), lerpf(-0.35, -0.66, fall)), 0.0)
			target_el_l = Vector3(deg_to_rad(lerpf(36.0, 22.0, fall)), 0.0, 0.0)
			blend_speed = 18.0

	# In impugnatura a 2 mani (idle, corsa, parata, attacchi, parry), la mano SX si aggancia via IK al pomolo della spada!
	if lock_left_to_pommel and state != "roll" and state != "airborne":
		var pommel_pos: Vector3 = _estimate_right_pommel_in_spine(target_sh_r_q, target_el_r.x, target_rh_sock_rot, is_blocking and state == "locomotion")
		var ik_l: Dictionary = _solve_arm_ik(shoulder_l.position, pommel_pos, Vector3(-0.82, -0.30, 0.52))
		target_sh_l_q = ik_l["sh_q"] as Quaternion
		target_el_l = Vector3(float(ik_l["el_x"]), 0.0, 0.0)

	# Applicazione fluida delle trasformazioni
	var k: float = clampf(blend_speed * delta, 0.0, 1.0)
	hips.position = hips.position.lerp(target_hips_pos, k)
	if state != "roll":
		hips.rotation = _lerp_rot(hips.rotation, target_hips_rot, k)
	spine.rotation = _lerp_rot(spine.rotation, target_spine_rot, k)
	head_pivot.rotation = _lerp_rot(head_pivot.rotation, target_head_rot, k)

	shoulder_r.quaternion = shoulder_r.quaternion.slerp(target_sh_r_q, k)
	elbow_r.rotation = _lerp_rot(elbow_r.rotation, target_el_r, k)
	shoulder_l.quaternion = shoulder_l.quaternion.slerp(target_sh_l_q, k)
	elbow_l.rotation = _lerp_rot(elbow_l.rotation, target_el_l, k)

	if right_hand_socket != null:
		right_hand_socket.rotation = _lerp_rot(right_hand_socket.rotation, target_rh_sock_rot, k)
	if left_hand_socket != null:
		left_hand_socket.rotation = _lerp_rot(left_hand_socket.rotation, target_lh_sock_rot, k)

	if hip_l != null and knee_l != null and hip_r != null and knee_r != null:
		hip_l.rotation = _lerp_rot(hip_l.rotation, target_hip_l, k)
		knee_l.rotation = _lerp_rot(knee_l.rotation, target_knee_l, k)
		hip_r.rotation = _lerp_rot(hip_r.rotation, target_hip_r, k)
		knee_r.rotation = _lerp_rot(knee_r.rotation, target_knee_r, k)


func _ease_out(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u


func _ease_in_out(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _lerp_rot(cur: Vector3, tgt: Vector3, w: float) -> Vector3:
	return Vector3(
		lerp_angle(cur.x, tgt.x, w),
		lerp_angle(cur.y, tgt.y, w),
		lerp_angle(cur.z, tgt.z, w)
	)


func _make_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi


func _make_mat(col: Color, metallic_v: float, rough_v: float, style_kind: String) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic_v
	m.roughness = rough_v
	VisualStyle.register_entity_material(m, style_kind)
	return m
