class_name PlayerVisuals
extends Node

const ProceduralHumanoidRigScript = preload("res://scripts/visuals/procedural_humanoid_rig.gd")
const SkeletonCharacterRigScript = preload("res://scripts/visuals/skeleton_character_rig.gd")
const WeaponMeshFactoryScript = preload("res://scripts/visuals/weapon_mesh_factory.gd")
const CombatVFXManagerScript = preload("res://scripts/visuals/combat_vfx_manager.gd")

@export var use_skeleton_rig: bool = true

var visual_root: Node3D
var rig: Node3D # CharacterRigBase (SkeletonCharacterRig o ProceduralHumanoidRig)
var vfx: Node3D # CombatVFXManager
var weapon_pivot: Node3D
var left_weapon_pivot: Node3D
var shield_pivot: Node3D
var hitbox_preview: MeshInstance3D
var lock_reticle: MeshInstance3D

var torso_material: StandardMaterial3D
var head_material: StandardMaterial3D
var shoulders_material: StandardMaterial3D
var legs_material: StandardMaterial3D
var blade_material: StandardMaterial3D
var guard_material: StandardMaterial3D
var left_blade_material: StandardMaterial3D
var left_guard_material: StandardMaterial3D
var shield_material: StandardMaterial3D

# Effetto visivo recupero Anime (anello + sfere/scie ascendenti + luce smeraldo)
var _owner_body: Node3D
var _was_grounded_vfx: bool = true
var _last_state_vfx: String = ""
var _step_dust_timer: float = 0.0
var _soul_vfx_root: Node3D
var _soul_vfx_timer: float = 0.0
var _soul_vfx_duration: float = 1.05
var _soul_ring: MeshInstance3D
var _soul_ring_mat: StandardMaterial3D
var _soul_light: OmniLight3D
var _soul_wisps: Array[Dictionary] = []


func setup(owner_body: Node3D) -> void:
	_owner_body = owner_body
	visual_root = owner_body.get_node_or_null("VisualRoot") as Node3D
	if visual_root == null:
		visual_root = Node3D.new()
		visual_root.name = "VisualRoot"
		owner_body.add_child(visual_root)

	torso_material = _make_armor_mat(Color(0.32, 0.34, 0.39))
	head_material = _make_armor_mat(Color(0.34, 0.36, 0.41))
	shoulders_material = _make_armor_mat(Color(0.62, 0.18, 0.16))
	legs_material = _make_armor_mat(Color(0.30, 0.32, 0.37))

	blade_material = _make_metal_mat(Color(0.76, 0.80, 0.86), 0.88, 0.28)
	guard_material = _make_metal_mat(Color(0.62, 0.18, 0.16), 0.2, 0.65)
	left_blade_material = _make_metal_mat(Color(0.82, 0.85, 0.90), 0.88, 0.28)
	left_guard_material = _make_metal_mat(Color(0.28, 0.50, 0.68), 0.2, 0.60)
	shield_material = _make_metal_mat(Color(0.28, 0.36, 0.48), 0.78, 0.35)

	var rig_config: Dictionary = {
		"archetype": "knight",
		"scale": 1.0,
		"torso_mat": torso_material,
		"head_mat": head_material,
		"shoulders_mat": shoulders_material,
		"legs_mat": legs_material,
		"accent_mat": shoulders_material,
		"visor_color": Color(0.62, 0.18, 0.16),
	}

	if use_skeleton_rig:
		var skel_rig: Node3D = SkeletonCharacterRigScript.new()
		skel_rig.name = "CharacterRig"
		visual_root.add_child(skel_rig)
		skel_rig.call("build", rig_config)
		if skel_rig.has_method("is_ready_and_valid") and bool(skel_rig.call("is_ready_and_valid")):
			rig = skel_rig
		else:
			visual_root.remove_child(skel_rig)
			skel_rig.queue_free()

	if rig == null:
		rig = ProceduralHumanoidRigScript.new()
		rig.name = "CharacterRig"
		visual_root.add_child(rig)
		rig.call("build", rig_config)

	weapon_pivot = Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	var rh_sock: Node3D = rig.call("get_right_hand_socket") as Node3D
	(rh_sock if rh_sock != null else visual_root).add_child(weapon_pivot)

	left_weapon_pivot = Node3D.new()
	left_weapon_pivot.name = "LeftWeaponPivot"
	left_weapon_pivot.visible = false
	var lh_sock: Node3D = rig.call("get_left_hand_socket") as Node3D
	(lh_sock if lh_sock != null else visual_root).add_child(left_weapon_pivot)

	_build_shield_pivot()
	_build_hitbox_preview(owner_body)
	_build_lock_reticle(owner_body)
	_build_soul_recovery_vfx(owner_body)

	vfx = CombatVFXManagerScript.new()
	vfx.name = "CombatVFX"
	owner_body.add_child(vfx)


func update_animation(delta: float, motion: Dictionary) -> void:
	if rig != null and rig.has_method("update_pose"):
		rig.call("update_pose", delta, motion)
	_update_bow_draw(motion)
	_update_shield_parry_orientation(motion)
	_update_soul_recovery_vfx(delta)
	_update_combat_vfx(delta, motion)


func _update_combat_vfx(delta: float, motion: Dictionary) -> void:
	if vfx == null or _owner_body == null:
		return
	var st: String = str(motion.get("state", "locomotion"))
	var phase: String = str(motion.get("attack_phase", ""))
	var ap: float = float(motion.get("attack_progress", 0.0))
	var hand: String = str(motion.get("attack_hand", "right"))
	var style: String = str(motion.get("attack_style", "slash"))
	var is_2h: bool = bool(motion.get("is_two_handed", false))
	var is_grounded: bool = bool(motion.get("is_grounded", true))
	var is_sprinting: bool = bool(motion.get("is_sprinting", false))

	var is_slashing: bool = (st == "attack" and style != "bow" and (phase == "active" or (phase == "windup" and ap >= 0.72)))
	var trail_col: Color = Color(0.75, 0.88, 1.0)
	if style == "sweep" or style == "slam" or is_2h:
		trail_col = Color(1.0, 0.76, 0.34)
	elif hand == "left":
		trail_col = Color(0.42, 0.90, 1.0)

	var r_len: float = 1.65 if is_2h else 1.25
	vfx.call("update_weapon_trail", delta, "right", weapon_pivot, is_slashing and hand == "right", trail_col, r_len)
	vfx.call("update_weapon_trail", delta, "left", left_weapon_pivot, is_slashing and hand == "left", trail_col, 1.05)

	# Polvere leggera su atterraggio, inizio roll e passi in scatto
	if is_grounded and not _was_grounded_vfx:
		vfx.call("spawn_dust", _owner_body.global_position, 5, 1.15)
	if st == "roll" and _last_state_vfx != "roll":
		vfx.call("spawn_dust", _owner_body.global_position, 6, 1.10)
	if st == "locomotion" and is_grounded and is_sprinting:
		_step_dust_timer -= delta
		if _step_dust_timer <= 0.0:
			_step_dust_timer = 0.25
			vfx.call("spawn_dust", _owner_body.global_position, 2, 0.75)
	else:
		_step_dust_timer = 0.08

	_was_grounded_vfx = is_grounded
	_last_state_vfx = st


func play_parry_vfx() -> void:
	if vfx == null or _owner_body == null:
		return
	var fwd: Vector3 = -_owner_body.global_transform.basis.z
	var pos: Vector3 = _owner_body.global_position + Vector3(0.0, 1.18, 0.0) + fwd * 0.55
	vfx.call("spawn_sparks", pos, Color(1.0, 0.90, 0.32), 16, 9.5, 4.8)
	vfx.call("trigger_hitstop", 0.11, 0.05)


func play_block_vfx(is_perfect: bool) -> void:
	if vfx == null or _owner_body == null:
		return
	var fwd: Vector3 = -_owner_body.global_transform.basis.z
	var pos: Vector3 = _owner_body.global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.55
	var col: Color = Color(1.0, 0.85, 0.28) if is_perfect else Color(0.55, 0.78, 1.0)
	vfx.call("spawn_sparks", pos, col, 12 if is_perfect else 7, 8.2 if is_perfect else 5.8, 3.8 if is_perfect else 2.4)
	vfx.call("trigger_hitstop", 0.06 if is_perfect else 0.035, 0.08)


func play_hit_impact_vfx(hit_pos: Vector3, is_heavy: bool, is_riposte: bool) -> void:
	if vfx == null:
		return
	var col: Color = Color(1.0, 0.84, 0.24) if is_riposte else (Color(1.0, 0.55, 0.20) if is_heavy else Color(1.0, 0.76, 0.42))
	var cnt: int = 18 if is_riposte else (12 if is_heavy else 8)
	var spd: float = 10.0 if is_riposte else (8.2 if is_heavy else 6.6)
	var dur: float = 0.11 if is_riposte else (0.072 if is_heavy else 0.042)
	vfx.call("spawn_sparks", hit_pos + Vector3(0.0, 0.1, 0.0), col, cnt, spd, 4.5 if is_riposte else 3.0)
	vfx.call("trigger_hitstop", dur, 0.06)


func play_enemy_soul_absorb_vfx(from_pos: Vector3, amount: int) -> void:
	if vfx == null or _owner_body == null:
		return
	vfx.call("spawn_soul_absorb", from_pos, _owner_body, amount)


func play_soul_recovery_vfx() -> void:
	if _soul_vfx_root == null:
		return
	_soul_vfx_timer = _soul_vfx_duration
	_soul_vfx_root.visible = true
	for entry: Dictionary in _soul_wisps:
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		if node != null:
			node.visible = true


func refresh_equipment(equipment, is_two_handed: bool, is_blocking: bool) -> void:
	equipment.apply_armor_visuals(rig if rig != null else visual_root, torso_material, head_material, shoulders_material, legs_material)
	equipment.rebuild_weapon_visual(weapon_pivot, blade_material, guard_material)
	equipment.rebuild_left_weapon_visual(left_weapon_pivot, left_blade_material, left_guard_material)
	equipment.update_shield_style(shield_pivot, shield_material, guard_material)
	var rh_weapon = equipment.get_active_weapon()
	reset_weapon_pose(rh_weapon, is_two_handed, is_blocking)
	update_left_hand_pose(equipment, rh_weapon, is_two_handed, is_blocking)


func reset_weapon_pose(weapon, is_two_handed: bool, is_blocking: bool) -> void:
	if weapon_pivot == null or rig == null:
		return
	var is_bow: bool = (weapon != null and bool(weapon.is_bow))
	if rig.has_method("configure_equipment_attachment") and bool(rig.call("configure_equipment_attachment", "weapon_right", weapon_pivot, {
		"is_bow": is_bow,
		"is_two_handed": is_two_handed,
		"is_blocking": is_blocking,
	})):
		return
	if is_bow:
		var lh_sock: Node3D = rig.call("get_left_hand_socket") as Node3D
		_reparent_clean(weapon_pivot, lh_sock if lh_sock != null else visual_root)
		weapon_pivot.position = Vector3(0.0, 0.0, -0.06)
		weapon_pivot.rotation = Vector3(deg_to_rad(-90.0), 0.0, 0.0)
	else:
		var rh_sock: Node3D = rig.call("get_right_hand_socket") as Node3D
		_reparent_clean(weapon_pivot, rh_sock if rh_sock != null else visual_root)
		weapon_pivot.position = Vector3.ZERO
		if is_two_handed and is_blocking:
			# Spada di traverso davanti al petto (da mano DX verso spalla SX, inclinata ~26°)
			weapon_pivot.position = Vector3(0.0, 0.0, -0.04)
			weapon_pivot.rotation = Vector3(deg_to_rad(-90.0), deg_to_rad(64.0), 0.0)
		elif is_two_handed:
			# Guardia a 2 mani stile Dark Souls: lama inclinata avanti-alto leggermente verso destra/centro
			weapon_pivot.position = Vector3(0.0, 0.0, 0.0)
			weapon_pivot.rotation = Vector3(deg_to_rad(-98.0), deg_to_rad(18.0), deg_to_rad(-16.0))
		else:
			weapon_pivot.rotation = Vector3(deg_to_rad(-104.0), 0.0, 0.0)


func update_left_hand_pose(equipment, active_rh_weapon, is_two_handed: bool, is_blocking: bool) -> void:
	if rig == null:
		return
	var stowed: bool = is_two_handed or (active_rh_weapon != null and bool(active_rh_weapon.is_bow))
	var lh_sock: Node3D = rig.call("get_left_hand_socket") as Node3D
	var back_sock: Node3D = rig.call("get_back_socket") as Node3D

	if equipment.has_shield_equipped():
		if left_weapon_pivot != null:
			left_weapon_pivot.visible = false
		if shield_pivot != null:
			shield_pivot.visible = true
			if rig.has_method("configure_equipment_attachment") and bool(rig.call("configure_equipment_attachment", "shield", shield_pivot, {
				"stowed": stowed,
				"is_blocking": is_blocking,
				"shield_parry": false,
			})):
				return
			if stowed:
				_reparent_clean(shield_pivot, back_sock if back_sock != null else visual_root)
				shield_pivot.position = Vector3(0.0, 0.02, 0.05)
				shield_pivot.rotation = Vector3(deg_to_rad(6.0), deg_to_rad(180.0), deg_to_rad(-14.0))
			else:
				var forearm_anchor: Node3D = rig.call("get_left_forearm_socket") as Node3D if rig.has_method("get_left_forearm_socket") else (lh_sock.get_parent() as Node3D if lh_sock != null else visual_root)
				if forearm_anchor == null:
					forearm_anchor = visual_root
				_reparent_clean(shield_pivot, forearm_anchor)
				if is_blocking:
					# Avambraccio SX a 90° -> X = -90° porta lo scudo DRITTO verticale rivolto frontalmente (-Z)!
					shield_pivot.position = Vector3(0.06, -0.26, -0.06)
					shield_pivot.basis = Basis(Vector3.RIGHT, deg_to_rad(-90.0)) * Basis(Vector3.UP, deg_to_rad(-10.0))
				else:
					# A riposo: scudo verticale e aderente sul lato esterno dell'avambraccio sinistro
					shield_pivot.position = Vector3(-0.12, -0.18, 0.0)
					shield_pivot.basis = Basis(Vector3.RIGHT, deg_to_rad(-66.0)) * Basis(Vector3.UP, deg_to_rad(90.0))
	elif equipment.has_left_weapon_equipped():
		if shield_pivot != null:
			shield_pivot.visible = false
		if left_weapon_pivot != null:
			left_weapon_pivot.visible = true
			if rig.has_method("configure_equipment_attachment") and bool(rig.call("configure_equipment_attachment", "weapon_left", left_weapon_pivot, {
				"stowed": stowed,
				"is_blocking": is_blocking,
			})):
				return
			if stowed:
				_reparent_clean(left_weapon_pivot, back_sock if back_sock != null else visual_root)
				left_weapon_pivot.position = Vector3(-0.12, 0.10, 0.04)
				left_weapon_pivot.rotation = Vector3(deg_to_rad(165.0), deg_to_rad(10.0), deg_to_rad(-28.0))
			else:
				_reparent_clean(left_weapon_pivot, lh_sock if lh_sock != null else visual_root)
				left_weapon_pivot.position = Vector3.ZERO
				left_weapon_pivot.rotation = Vector3(deg_to_rad(-104.0), 0.0, 0.0)
	else:
		if shield_pivot != null:
			shield_pivot.visible = false
		if left_weapon_pivot != null:
			left_weapon_pivot.visible = false


func configure_hitbox_preview(size: Vector3, offset: Vector3) -> void:
	if hitbox_preview == null:
		return
	var pm: BoxMesh = hitbox_preview.mesh as BoxMesh
	if pm != null:
		pm.size = size
	hitbox_preview.position = offset


func set_hitbox_preview_visible(active: bool) -> void:
	if hitbox_preview != null:
		hitbox_preview.visible = active


func update_lock_reticle(locked_target: Node3D) -> void:
	if lock_reticle == null:
		return
	if locked_target == null or not is_instance_valid(locked_target):
		lock_reticle.visible = false
		return
	lock_reticle.visible = true
	lock_reticle.global_position = locked_target.global_position + Vector3(0.0, 1.38, 0.0)
	lock_reticle.rotation.y += 0.05


func update_feedback(flags: Dictionary) -> void:
	var em_on: bool = false
	var em_col: Color = Color.BLACK
	var em_mul: float = 0.0

	if bool(flags.get("damage_flash", false)):
		em_on = true; em_col = Color(1.0, 0.16, 0.16); em_mul = 2.6
	elif bool(flags.get("soul_recover_flash", false)):
		em_on = true; em_col = Color(0.28, 0.96, 0.68); em_mul = 2.2
	elif bool(flags.get("is_parrying", false)) or bool(flags.get("parry_flash", false)):
		em_on = true; em_col = Color(1.0, 0.92, 0.35); em_mul = 2.8 if bool(flags.get("parry_flash", false)) else 1.8
	elif bool(flags.get("is_invulnerable", false)) or bool(flags.get("iframe_flash", false)):
		em_on = true; em_col = Color(0.15, 0.9, 1.0); em_mul = 2.2 if bool(flags.get("iframe_flash", false)) else 1.5
	elif bool(flags.get("heal_flash", false)) or bool(flags.get("using_item", false)):
		em_on = true; em_col = Color(1.0, 0.78, 0.22); em_mul = 1.9 if bool(flags.get("heal_flash", false)) else 1.0
	elif bool(flags.get("perfect_block_flash", false)):
		em_on = true; em_col = Color(1.0, 0.85, 0.28); em_mul = 2.4

	var body_mats: Array[StandardMaterial3D] = [torso_material, head_material, shoulders_material, legs_material]
	if rig != null and rig.has_method("get_body_materials"):
		for rm_v: Variant in rig.call("get_body_materials"):
			if rm_v is StandardMaterial3D and not body_mats.has(rm_v):
				body_mats.append(rm_v as StandardMaterial3D)
	for m: StandardMaterial3D in body_mats:
		if m != null:
			m.emission_enabled = em_on
			m.emission = em_col
			m.emission_energy_multiplier = em_mul

	var using_shield: bool = bool(flags.get("using_shield", false))
	var using_left_weapon: bool = bool(flags.get("using_left_weapon", false))
	var is_blocking: bool = bool(flags.get("is_blocking", false))
	var is_parrying: bool = bool(flags.get("is_parrying", false))
	var parry_flash: bool = bool(flags.get("parry_flash", false))
	var block_flash: bool = bool(flags.get("block_flash", false))

	if shield_material != null:
		if parry_flash or (is_parrying and using_shield):
			shield_material.emission_enabled = true
			shield_material.emission = Color(1.0, 0.92, 0.35)
			shield_material.emission_energy_multiplier = 2.8
		elif (block_flash or is_blocking) and using_shield:
			shield_material.emission_enabled = true
			shield_material.emission = Color(0.35, 0.65, 1.0)
			shield_material.emission_energy_multiplier = 2.2 if block_flash else 0.75
		else:
			shield_material.emission_enabled = false

	if left_blade_material != null:
		if using_left_weapon and (is_parrying or parry_flash):
			left_blade_material.emission_enabled = true
			left_blade_material.emission = Color(1.0, 0.92, 0.35)
			left_blade_material.emission_energy_multiplier = 2.6
		else:
			left_blade_material.emission_enabled = false

	if blade_material != null:
		if (not using_shield) and (not using_left_weapon) and (is_blocking or is_parrying or parry_flash):
			blade_material.emission_enabled = true
			blade_material.emission = Color(1.0, 0.92, 0.35) if (is_parrying or parry_flash) else Color(0.35, 0.65, 1.0)
			blade_material.emission_energy_multiplier = 2.4 if (is_parrying or parry_flash) else 0.9
		else:
			blade_material.emission_enabled = false


func _update_shield_parry_orientation(motion: Dictionary) -> void:
	if shield_pivot == null or not shield_pivot.visible or not bool(motion.get("using_shield", false)):
		return
	if str(motion.get("state", "")) == "parry":
		if rig != null and rig.has_method("configure_equipment_attachment") and bool(rig.call("configure_equipment_attachment", "shield", shield_pivot, {
			"stowed": false,
			"is_blocking": false,
			"shield_parry": true,
		})):
			return
		# Durante il parry lo scudo espone la faccia esterna per deviare la lama verso l'alto-sinistra
		shield_pivot.position = Vector3(-0.04, -0.24, -0.06)
		shield_pivot.basis = Basis(Vector3.RIGHT, deg_to_rad(-82.0)) * Basis(Vector3.UP, deg_to_rad(18.0))


func _update_bow_draw(motion: Dictionary) -> void:
	if weapon_pivot == null or not bool(motion.get("holding_bow", false)):
		return
	var top_piv: Node3D = weapon_pivot.get_node_or_null("BowStringTopPivot") as Node3D
	var bot_piv: Node3D = weapon_pivot.get_node_or_null("BowStringBotPivot") as Node3D
	var arrow_piv: Node3D = weapon_pivot.get_node_or_null("NockedArrow") as Node3D
	if top_piv == null or bot_piv == null or arrow_piv == null:
		return

	var st: String = str(motion.get("state", "locomotion"))
	var phase: String = str(motion.get("attack_phase", ""))
	var ap: float = clampf(float(motion.get("attack_progress", 0.0)), 0.0, 1.0)

	var pull: float = 0.0
	var show_arrow: bool = true
	if st == "attack" and str(motion.get("attack_style", "")) == "bow":
		if phase == "windup":
			pull = 1.0 - (1.0 - ap) * (1.0 - ap)
			show_arrow = true
		elif phase == "active":
			pull = 0.0
			show_arrow = false
		else:
			pull = 0.0
			show_arrow = (ap > 0.55)

	# Tira indietro la corda e la freccia incoccata fino a +0.36m
	var pull_dist: float = pull * 0.36
	var angle: float = atan2(pull_dist, 0.64)
	var stretch: float = sqrt(0.64 * 0.64 + pull_dist * pull_dist) / 0.64
	top_piv.rotation = Vector3(angle, 0.0, 0.0)
	top_piv.scale = Vector3(1.0, stretch, 1.0)
	bot_piv.rotation = Vector3(-angle, 0.0, 0.0)
	bot_piv.scale = Vector3(1.0, stretch, 1.0)

	arrow_piv.visible = show_arrow
	arrow_piv.position = Vector3(0.04, 0.0, -0.18 + pull_dist)


func _build_soul_recovery_vfx(owner_body: Node3D) -> void:
	_soul_vfx_root = Node3D.new()
	_soul_vfx_root.name = "SoulRecoveryVFX"
	_soul_vfx_root.visible = false
	owner_body.add_child(_soul_vfx_root)

	_soul_ring = MeshInstance3D.new()
	_soul_ring.name = "SoulRing"
	var rm: CylinderMesh = CylinderMesh.new()
	rm.top_radius = 1.15
	rm.bottom_radius = 1.15
	rm.height = 0.05
	rm.radial_segments = 16
	_soul_ring.mesh = rm
	_soul_ring.position = Vector3(0.0, 0.06, 0.0)
	_soul_ring_mat = StandardMaterial3D.new()
	_soul_ring_mat.albedo_color = Color(0.32, 0.98, 0.72, 0.65)
	_soul_ring_mat.emission_enabled = true
	_soul_ring_mat.emission = Color(0.28, 0.98, 0.68)
	_soul_ring_mat.emission_energy_multiplier = 2.8
	_soul_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soul_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_soul_ring.material_override = _soul_ring_mat
	_soul_vfx_root.add_child(_soul_ring)

	_soul_light = OmniLight3D.new()
	_soul_light.name = "SoulPulseLight"
	_soul_light.position = Vector3(0.0, 1.2, 0.0)
	_soul_light.light_color = Color(0.32, 0.98, 0.72)
	_soul_light.light_energy = 0.0
	_soul_light.omni_range = 7.5
	_soul_vfx_root.add_child(_soul_light)

	_soul_wisps.clear()
	var wisp_mat: StandardMaterial3D = StandardMaterial3D.new()
	wisp_mat.albedo_color = Color(0.76, 1.0, 0.90)
	wisp_mat.emission_enabled = true
	wisp_mat.emission = Color(0.32, 0.98, 0.70)
	wisp_mat.emission_energy_multiplier = 3.4
	wisp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i: int in range(10):
		var wisp: MeshInstance3D = MeshInstance3D.new()
		wisp.name = "SoulWisp_%d" % i
		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(0.10, 0.14, 0.10)
		wisp.mesh = wm
		wisp.material_override = wisp_mat
		_soul_vfx_root.add_child(wisp)
		_soul_wisps.append({
			"node": wisp,
			"angle": (float(i) / 10.0) * TAU,
			"radius": 0.95 + (float(i % 3) * 0.28),
			"height_mult": 1.6 + float(i % 4) * 0.32,
		})


func _update_soul_recovery_vfx(delta: float) -> void:
	if _soul_vfx_root == null or _soul_vfx_timer <= 0.0:
		return
	_soul_vfx_timer = maxf(0.0, _soul_vfx_timer - delta)
	var p: float = 1.0 - (_soul_vfx_timer / maxf(_soul_vfx_duration, 0.01))
	var fade: float = 1.0 - p * p

	if _soul_ring != null and _soul_ring_mat != null:
		var s: float = lerpf(0.35, 1.85, p)
		_soul_ring.scale = Vector3(s, 1.0, s)
		_soul_ring_mat.albedo_color.a = fade * 0.68

	if _soul_light != null:
		_soul_light.light_energy = sin(p * PI) * 4.2

	for entry: Dictionary in _soul_wisps:
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		if node == null:
			continue
		var a: float = float(entry["angle"]) + p * 5.2
		# Le scie convergono a spirale verso il petto del cavaliere mentre salgono!
		var rad: float = lerpf(float(entry["radius"]), 0.12, p)
		var y: float = 0.20 + p * float(entry["height_mult"])
		node.position = Vector3(cos(a) * rad, y, sin(a) * rad)
		var ws: float = maxf(0.05, sin(p * PI) * 1.15)
		node.scale = Vector3(ws, ws * 1.4, ws)
		node.rotation.y = a

	if _soul_vfx_timer <= 0.0:
		_soul_vfx_root.visible = false
		if _soul_light != null:
			_soul_light.light_energy = 0.0


func _build_shield_pivot() -> void:
	shield_pivot = Node3D.new()
	shield_pivot.name = "ShieldPivot"
	visual_root.add_child(shield_pivot)
	WeaponMeshFactoryScript.build_shield(shield_pivot, shield_material, guard_material, "knight_shield")


func _build_hitbox_preview(owner_body: Node3D) -> void:
	hitbox_preview = MeshInstance3D.new()
	hitbox_preview.name = "HitboxPreview"
	var pb: BoxMesh = BoxMesh.new()
	pb.size = Vector3(1.6, 1.0, 1.8)
	hitbox_preview.mesh = pb
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_color = Color(1.0, 0.2, 0.15, 0.24)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hitbox_preview.material_override = pmat
	hitbox_preview.visible = false
	owner_body.add_child(hitbox_preview)


func _build_lock_reticle(owner_body: Node3D) -> void:
	lock_reticle = MeshInstance3D.new()
	lock_reticle.name = "LockOnReticle"
	lock_reticle.top_level = true
	var rm: SphereMesh = SphereMesh.new()
	rm.radius = 0.14; rm.height = 0.28
	lock_reticle.mesh = rm
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.98, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.35, 0.92, 1.0)
	rmat.emission_energy_multiplier = 3.0
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.no_depth_test = true
	lock_reticle.material_override = rmat
	lock_reticle.visible = false
	owner_body.add_child(lock_reticle)


func _reparent_clean(node: Node3D, new_parent: Node3D) -> void:
	if node == null or new_parent == null:
		return
	if node.get_parent() == new_parent:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	new_parent.add_child(node)


func _make_armor_mat(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = _make_metal_mat(col, 0.45, 0.55)
	VisualStyle.register_entity_material(m, "armor")
	return m


func _make_metal_mat(col: Color, metallic_v: float, rough_v: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic_v
	m.roughness = rough_v
	VisualStyle.register_entity_material(m, "metal")
	return m
