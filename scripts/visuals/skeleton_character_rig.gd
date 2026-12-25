class_name SkeletonCharacterRig
extends "res://scripts/visuals/character_rig_base.gd"

## Rig umanoide skinned basato su Skeleton3D + AnimationTree (Quaternius UAL 1 + UAL 2, CC0).
## Implementa lo stesso contratto `CharacterRigBase` di `ProceduralHumanoidRig`,
## cosi' logica di combattimento, hitbox, inventario e AI restano intatti.
##
## Architettura AnimationTree:
## - LocomotionSM (StateMachine): locomotion (BlendSpace1D Idle -> Walk -> Jog_Fwd -> Sprint),
##   jump_start, jump_loop, jump_land, dead.
## - LocomotionScale (TimeScale): inversione fluida in retromarcia (lock-on) e leggero boost in sprint.
## - UpperOverlay (Blend2 con maschera ossa busto/braccia): Idle_Shield, Sword_Block,
##   Pistol_Aim_Neutral, Consume (a 1.65x mentre si cammina).
## - ActionSlotTransition (ping-pong dual-slot A/B con xfade = 0.11s) + ActionBlend (Blend2 full-body):
##   elimina ogni scatto secco tra combo 1->2->3, attacco->roll, parry->attacco e rientro in locomozione.

const UAL1_PATH: String = "res://assets/characters/ual/UAL1_Standard.glb"
const UAL2_PATH: String = "res://assets/characters/ual/UAL2_Standard.glb"
const ModularArmorBuilderScript = preload("res://scripts/visuals/modular_armor_builder.gd")
const TwoHandArmIKScript = preload("res://scripts/visuals/two_hand_arm_ik.gd")

# Nomi reali importati da Godot GLTF (il suffisso "_Loop" viene rimosso in import) + varianti legacy
const LOOP_CLIPS: PackedStringArray = [
	"Idle", "Idle_Loop",
	"Idle_Lantern", "Idle_Lantern_Loop",
	"Idle_Talking", "Idle_Talking_Loop",
	"Zombie_Idle", "Zombie_Idle_Loop",
	"Zombie_Walk_Fwd", "Zombie_Walk_Fwd_Loop",
	"Sword_Idle",
	"Walk", "Walk_Loop",
	"Jog_Fwd", "Jog_Fwd_Loop",
	"Sprint", "Sprint_Loop",
	"Jump", "Jump_Loop",
	"Idle_Shield", "Idle_Shield_Loop",
	"Sword_Block_Hold",
	"Sword_2H_Block_Hold",
	"Spell_Simple_Idle", "Spell_Simple_Idle_Loop",
	"Pistol_Idle", "Pistol_Idle_Loop",
	"Pistol_Aim_Neutral",
	"Crouch_Idle", "Crouch_Idle_Loop",
	"Crouch_Fwd", "Crouch_Fwd_Loop",
]

const ONESHOT_CLIPS: PackedStringArray = [
	"Roll",
	"Jump_Start",
	"Jump_Land",
	"Sword_Regular_A",
	"Sword_Regular_B",
	"Sword_Regular_C",
	"Sword_Left_A",
	"Sword_Left_B",
	"Sword_Left_Dash",
	"Sword_Attack",
	"Sword_Heavy_Combo",
	"Sword_Dash",
	"Melee_Hook",
	"Punch_Jab",
	"Punch_Cross",
	"Shield_OneShot",
	"Shield_Dash",
	"Idle_Shield_Break",
	"Consume",
	"OverhandThrow",
	"Hit_Chest",
	"Hit_Knockback",
	"Death01",
	"Interact",
	"Spell_Simple_Enter",
	"Spell_Simple_Shoot",
	"Pistol_Shoot",
]

const UPPER_BODY_CORE_BONES: PackedStringArray = [
	"spine_01",
	"spine_02",
	"spine_03",
	"neck_01",
	"Head",
	"clavicle_l",
	"upperarm_l",
	"lowerarm_l",
	"hand_l",
	"clavicle_r",
	"upperarm_r",
	"lowerarm_r",
	"hand_r",
]

const FINGER_PREFIXES: PackedStringArray = [
	"thumb_",
	"index_",
	"middle_",
	"ring_",
	"pinky_",
]

static var _cached_ual2_anims: Dictionary = {}
static var _cached_mirrored_anims: Dictionary = {}
static var _cached_hold_anims: Dictionary = {}

var archetype: String = "knight"
var _is_merchant_npc: bool = false
var rig_scale: float = 1.0
var mat_torso: StandardMaterial3D
var mat_legs: StandardMaterial3D
var _undersuit_mat: StandardMaterial3D
var _joints_mat: StandardMaterial3D
var _armor_builder

var _valid: bool = false
var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _anim_tree: AnimationTree
var _anim_lib: AnimationLibrary
var _action_anim_a: AnimationNodeAnimation
var _action_anim_b: AnimationNodeAnimation
var _skel_rel_path: String = ""

# BoneAttachment3D + Socket Node3D per armi/scudo/schiena/testa
var _attach_hand_r: BoneAttachment3D
var _attach_hand_l: BoneAttachment3D
var _attach_forearm_l: BoneAttachment3D
var _attach_back: BoneAttachment3D
var _attach_head: BoneAttachment3D

var right_hand_socket: Node3D
var left_hand_socket: Node3D
var left_forearm_socket: Node3D
var back_socket: Node3D
var head_socket: Node3D

# Stato interno per transizioni fluide nell'AnimationTree
var _last_state: String = ""
var _last_attack_seq_id: int = -1
var _was_grounded: bool = true
var _last_vel_y: float = 0.0
var _peak_fall_speed: float = 0.0
var _airborne_time: float = 0.0
var _jump_land_timer: float = 0.0
var _overlay_blend: float = 0.0
var _current_overlay_name: String = "shield_block"
var _active_action_slot: int = 0
var _action_blend: float = 0.0
var _action_active: bool = false
var _action_remaining: float = 0.0
var _enemy_swing_active: bool = false
var _two_hand_ik
var _two_hand_ik_weight: float = 0.0
var _current_rh_weapon_xform: Transform3D = Transform3D.IDENTITY

# Offset calibrati per equipaggiamento (impugnatura centrata DENTRO il palmo e le dita chiuse!)
var rh_weapon_pos: Vector3 = Vector3(-0.030, 0.095, -0.035)
var rh_weapon_rot_deg: Vector3 = Vector3(90.0, 0.0, 0.0)
var rh_weapon_2h_pos: Vector3 = Vector3(-0.030, 0.095, -0.035)
var rh_weapon_2h_rot_deg: Vector3 = Vector3(110.0, 0.0, 8.0)
var rh_weapon_2h_block_pos: Vector3 = Vector3(-0.030, 0.095, -0.035)
var rh_weapon_2h_block_rot_deg: Vector3 = Vector3(94.0, 0.0, 52.0)
var bow_pos: Vector3 = Vector3(0.0, 0.08, -0.02)
var bow_rot_deg: Vector3 = Vector3(56.17, 105.10, 57.29)
var lh_weapon_pos: Vector3 = Vector3(0.030, 0.095, -0.035)
var lh_weapon_rot_deg: Vector3 = Vector3(90.0, 0.0, 0.0)
var lh_weapon_stowed_pos: Vector3 = Vector3(0.16, 0.18, -0.175)
var lh_weapon_stowed_rot_deg: Vector3 = Vector3(4.0, 0.0, 142.0)
var shield_pos: Vector3 = Vector3(-0.07, 0.14, 0.0)
var shield_rot_deg: Vector3 = Vector3(0.0, 90.0, 0.0)
var shield_block_pos: Vector3 = Vector3(-0.09, 0.10, 0.03)
var shield_block_rot_deg: Vector3 = Vector3(0.0, -90.0, -90.0)
var shield_parry_pos: Vector3 = Vector3(-0.10, 0.10, 0.04)
var shield_parry_rot_deg: Vector3 = Vector3(0.0, -75.0, -90.0)
var shield_stowed_pos: Vector3 = Vector3(0.0, -0.02, -0.22)
var shield_stowed_rot_deg: Vector3 = Vector3(0.0, 0.0, -12.0)


func is_ready_and_valid() -> bool:
	return _valid


func build(config: Dictionary) -> void:
	_valid = false
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	archetype = str(config.get("archetype", "knight"))
	_is_merchant_npc = bool(config.get("is_merchant", false))
	rig_scale = float(config.get("scale", 1.0))
	scale = Vector3(rig_scale, rig_scale, rig_scale)

	mat_torso = config.get("torso_mat") as StandardMaterial3D
	mat_legs = config.get("legs_mat") as StandardMaterial3D
	if mat_torso == null:
		mat_torso = StandardMaterial3D.new()
		mat_torso.albedo_color = Color(0.32, 0.34, 0.39)
		mat_torso.metallic = 0.45
		mat_torso.roughness = 0.55
		VisualStyle.register_entity_material(mat_torso, "armor")
	if mat_legs == null:
		mat_legs = StandardMaterial3D.new()
		mat_legs.albedo_color = Color(0.18, 0.19, 0.22)
		mat_legs.metallic = 0.25
		mat_legs.roughness = 0.72
		VisualStyle.register_entity_material(mat_legs, "cloth")

	_model_root = _load_glb_scene(UAL1_PATH)
	if _model_root == null:
		push_warning("SkeletonCharacterRig: impossibile caricare %s" % UAL1_PATH)
		return
	_model_root.name = "UALModel"
	# I personaggi glTF guardano verso +Z; in Godot/PlayerController il fronte e' -Z.
	_model_root.rotation.y = PI
	add_child(_model_root)

	_skeleton = _find_first_typed(_model_root, "Skeleton3D") as Skeleton3D
	_anim_player = _find_first_typed(_model_root, "AnimationPlayer") as AnimationPlayer
	if _skeleton == null or _anim_player == null:
		push_warning("SkeletonCharacterRig: Skeleton3D o AnimationPlayer mancante in %s" % UAL1_PATH)
		return

	var us_col: Color = Color(0.78, 0.61, 0.49)
	var us_kind: String = "skin"
	var us_met: float = 0.0
	var us_rough: float = 0.78
	var jn_col: Color = Color(0.68, 0.51, 0.40)
	var jn_kind: String = "skin"
	var jn_met: float = 0.0
	var jn_rough: float = 0.82
	if archetype == "hollow":
		us_col = Color(0.24, 0.22, 0.24)
		us_kind = "chainmail"
		us_met = 0.42
		us_rough = 0.56
		jn_col = Color(0.24, 0.19, 0.16)
		jn_kind = "leather"
		jn_met = 0.10
		jn_rough = 0.78
	elif archetype == "robed" and mat_torso != null:
		us_col = mat_torso.albedo_color.darkened(0.22)
		us_kind = "cloth"
		us_met = 0.05
		us_rough = 0.90
		jn_col = Color(0.24, 0.19, 0.16)
		jn_kind = "leather"
		jn_met = 0.10
		jn_rough = 0.78

	_undersuit_mat = StandardMaterial3D.new()
	_undersuit_mat.albedo_color = us_col
	_undersuit_mat.metallic = us_met
	_undersuit_mat.roughness = us_rough
	VisualStyle.register_entity_material(_undersuit_mat, us_kind)

	_joints_mat = StandardMaterial3D.new()
	_joints_mat.albedo_color = jn_col
	_joints_mat.metallic = jn_met
	_joints_mat.roughness = jn_rough
	VisualStyle.register_entity_material(_joints_mat, jn_kind)

	_apply_body_materials()
	_build_bone_sockets()
	_current_rh_weapon_xform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(rh_weapon_rot_deg.x), deg_to_rad(rh_weapon_rot_deg.y), deg_to_rad(rh_weapon_rot_deg.z))), rh_weapon_pos)
	if archetype == "knight":
		_two_hand_ik = TwoHandArmIKScript.new()
		_two_hand_ik.name = "TwoHandArmIK"
		_skeleton.add_child(_two_hand_ik)
		_two_hand_ik.call("setup", _skeleton)
		_two_hand_ik.set("weapon_local_xform", _current_rh_weapon_xform)
	_armor_builder = ModularArmorBuilderScript.new()
	_armor_builder.call("setup", _skeleton)
	if archetype == "hollow" or archetype == "robed":
		_armor_builder.call("build_archetype_preset", archetype, config)
	_build_unified_animation_library()
	_build_animation_tree()

	_valid = true


func get_right_hand_socket() -> Node3D:
	return right_hand_socket


func get_left_hand_socket() -> Node3D:
	return left_hand_socket


func get_left_forearm_socket() -> Node3D:
	return left_forearm_socket


func get_back_socket() -> Node3D:
	return back_socket


func get_head_socket() -> Node3D:
	return head_socket


func get_body_materials() -> Array[StandardMaterial3D]:
	var mats: Array[StandardMaterial3D] = []
	if _undersuit_mat != null:
		mats.append(_undersuit_mat)
	if _joints_mat != null:
		mats.append(_joints_mat)
	if _armor_builder != null and _armor_builder.has_method("get_all_materials"):
		for m_v: Variant in _armor_builder.call("get_all_materials"):
			if m_v is StandardMaterial3D:
				mats.append(m_v as StandardMaterial3D)
	return mats


func apply_armor_slot_scale(_slot_name: String, _scale_mult: float) -> void:
	# Con mesh skinned + pezzi armatura modulari non scaliamo le ossa.
	pass


func set_visor_state(_visible: bool, _color: Color) -> void:
	pass


func set_equipped_armor(equipped_armor: Dictionary, materials: Dictionary) -> void:
	if _armor_builder != null and _armor_builder.has_method("rebuild_all"):
		_armor_builder.call("rebuild_all", equipped_armor, materials)


func configure_equipment_attachment(slot: String, pivot: Node3D, context: Dictionary) -> bool:
	if not _valid or pivot == null:
		return false

	match slot:
		"weapon_right":
			var is_bow: bool = bool(context.get("is_bow", false))
			var is_2h: bool = bool(context.get("is_two_handed", false))
			var is_block: bool = bool(context.get("is_blocking", false))
			if is_bow:
				_reparent_clean(pivot, left_hand_socket)
				pivot.position = bow_pos
				pivot.rotation_degrees = bow_rot_deg
			else:
				_reparent_clean(pivot, right_hand_socket)
				if is_2h and is_block:
					pivot.position = rh_weapon_2h_block_pos
					pivot.rotation_degrees = rh_weapon_2h_block_rot_deg
				elif is_2h:
					pivot.position = rh_weapon_2h_pos
					pivot.rotation_degrees = rh_weapon_2h_rot_deg
				else:
					pivot.position = rh_weapon_pos
					pivot.rotation_degrees = rh_weapon_rot_deg
				_current_rh_weapon_xform = pivot.transform
				if _two_hand_ik != null:
					_two_hand_ik.set("weapon_local_xform", _current_rh_weapon_xform)
			return true

		"weapon_left":
			var stowed_w: bool = bool(context.get("stowed", false))
			if stowed_w:
				_reparent_clean(pivot, back_socket)
				pivot.position = lh_weapon_stowed_pos
				pivot.rotation_degrees = lh_weapon_stowed_rot_deg
			else:
				_reparent_clean(pivot, left_hand_socket)
				pivot.position = lh_weapon_pos
				pivot.rotation_degrees = lh_weapon_rot_deg
			return true

		"shield":
			var stowed_s: bool = bool(context.get("stowed", false))
			var is_parry: bool = bool(context.get("shield_parry", false))
			var is_block_s: bool = bool(context.get("is_blocking", false))
			if stowed_s:
				_reparent_clean(pivot, back_socket)
				pivot.position = shield_stowed_pos
				pivot.rotation_degrees = shield_stowed_rot_deg
			else:
				_reparent_clean(pivot, left_forearm_socket)
				if is_parry:
					pivot.position = shield_parry_pos
					pivot.rotation_degrees = shield_parry_rot_deg
				elif is_block_s:
					pivot.position = shield_block_pos
					pivot.rotation_degrees = shield_block_rot_deg
				else:
					pivot.position = shield_pos
					pivot.rotation_degrees = shield_rot_deg
			return true

	return false


func update_pose(delta: float, motion: Dictionary) -> void:
	if not _valid or _anim_tree == null:
		return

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
	var use_item_id: String = str(motion.get("use_item_id", "flask"))

	var state_entered: bool = (state != _last_state)
	var just_landed: bool = is_grounded and (not _was_grounded)
	var playback: AnimationNodeStateMachinePlayback = _anim_tree.get("parameters/LocomotionSM/playback") as AnimationNodeStateMachinePlayback

	# 1) Blend locomotion 1D (Sword_Idle -> Walk -> Jog_Fwd -> Sprint) + retromarcia in lock-on
	var blend_speed_val: float = speed_ratio
	if is_sprinting and speed_ratio > 0.5:
		blend_speed_val = maxf(blend_speed_val, 1.32)
	var cur_bs_v: Variant = _anim_tree.get("parameters/LocomotionSM/locomotion/blend_position")
	var cur_bs: float = float(cur_bs_v) if (cur_bs_v is float or cur_bs_v is int) else blend_speed_val
	_anim_tree.set("parameters/LocomotionSM/locomotion/blend_position", lerpf(cur_bs, blend_speed_val, clampf(12.0 * delta, 0.0, 1.0)))

	var moving_backward: bool = (local_vel.y < -0.20) and (speed_ratio > 0.08) and (not is_sprinting)
	var loco_scale: float = -0.90 if moving_backward else (1.08 if (is_sprinting and speed_ratio > 0.5) else 1.0)
	var cur_ls_v: Variant = _anim_tree.get("parameters/LocomotionScale/scale")
	var cur_ls: float = float(cur_ls_v) if (cur_ls_v is float or cur_ls_v is int) else loco_scale
	_anim_tree.set("parameters/LocomotionScale/scale", lerpf(cur_ls, loco_scale, clampf(14.0 * delta, 0.0, 1.0)))

	# 2) LocomotionSM: dead / airborne / landing / locomotion
	if playback != null:
		if state == "dead":
			if state_entered:
				_action_active = false
				_action_remaining = 0.0
				_action_blend = 0.0
				_anim_tree.set("parameters/ActionBlend/blend_amount", 0.0)
				_overlay_blend = 0.0
				_anim_tree.set("parameters/UpperOverlay/blend_amount", 0.0)
				playback.travel(&"dead")
		elif _last_state == "dead":
			_airborne_time = 0.0
			_jump_land_timer = 0.0
			_action_active = false
			_action_blend = 0.0
			_anim_tree.set("parameters/ActionBlend/blend_amount", 0.0)
			playback.start(&"locomotion")
		elif state == "airborne":
			if state_entered:
				_airborne_time = 0.0
				_peak_fall_speed = 0.0
				_jump_land_timer = 0.0
				playback.travel(&"jump_start" if vel_y > 1.0 else &"jump_loop")
			else:
				_airborne_time += delta
				_peak_fall_speed = minf(_peak_fall_speed, vel_y)
				if playback.get_current_node() == &"jump_start" and (vel_y <= 1.5 or _airborne_time >= 0.28):
					playback.travel(&"jump_loop")
		elif (just_landed or _last_state == "airborne") and state == "locomotion":
			_airborne_time = 0.0
			if speed_ratio > 0.18:
				_jump_land_timer = 0.0
				playback.travel(&"locomotion")
			elif _peak_fall_speed < -4.0 or _last_vel_y < -4.0:
				_jump_land_timer = 0.24
				playback.travel(&"jump_land")
			else:
				_jump_land_timer = 0.0
				playback.travel(&"locomotion")
			_peak_fall_speed = 0.0
		elif state == "talking":
			if state_entered or playback.get_current_node() != &"talking":
				playback.travel(&"talking")
		elif state == "locomotion":
			if _jump_land_timer > 0.0:
				if speed_ratio > 0.18:
					_jump_land_timer = 0.0
				else:
					_jump_land_timer = maxf(0.0, _jump_land_timer - delta)
			if _jump_land_timer <= 0.0 and playback.get_current_node() != &"locomotion":
				playback.travel(&"locomotion")

	# 3) Upper-body overlay (parata scudo / parata spada 1M o 2M / mira arco / stance 2M / uso fiaschetta)
	var target_overlay: float = 0.0
	if state != "dead":
		if state == "use_item" and use_item_id != "firebomb":
			target_overlay = 1.0
			_set_overlay_clip("consume")
		elif state == "locomotion" and is_blocking:
			target_overlay = 1.0
			if using_shield:
				_set_overlay_clip("shield_block")
			elif is_two_handed:
				_set_overlay_clip("sword_2h_block")
			else:
				_set_overlay_clip("sword_block")
		elif state == "locomotion" and holding_bow:
			target_overlay = 1.0
			_set_overlay_clip("bow_aim")
		elif state == "locomotion" and is_two_handed:
			target_overlay = 1.0
			_set_overlay_clip("sword_2h_stance")

	_overlay_blend = lerpf(_overlay_blend, target_overlay, clampf(11.0 * delta, 0.0, 1.0))
	_anim_tree.set("parameters/UpperOverlay/blend_amount", _overlay_blend)

	# 4) Dual-slot full-body Action Layer (ping-pong A/B con xfade fluido = 0.11s)
	var atk_seq_id: int = int(motion.get("attack_sequence_id", -1))
	var in_action_state: bool = false
	if state != "telegraph" and state != "attack":
		_enemy_swing_active = false

	match state:
		"roll":
			in_action_state = true
			if state_entered:
				var roll_dur: float = maxf(float(motion.get("roll_duration", 0.46)), 0.25)
				_play_action("Roll", roll_dur, 0.8, 4.0)
		"telegraph":
			in_action_state = true
			if state_entered:
				var tele_dur: float = maxf(float(motion.get("telegraph_duration", 0.65)), 0.25)
				_play_action("Sword_Attack", tele_dur * (1.53 / 0.30), 0.35, 1.2)
				_enemy_swing_active = true
		"attack":
			in_action_state = true
			if _enemy_swing_active:
				# Prosegue la stessa Sword_Attack avviata in telegraph accelerando sull'impatto!
				var phase: String = str(motion.get("attack_phase", "active"))
				var dyn_scale: float = 1.0
				if phase == "active":
					var act_dur: float = maxf(float(motion.get("active_duration", 0.16)), 0.10)
					dyn_scale = clampf(0.28 / act_dur, 1.15, 2.35)
				elif phase == "recovery":
					var rec_dur: float = maxf(float(motion.get("recovery_duration", 0.85)), 0.30)
					dyn_scale = clampf(0.95 / rec_dur, 0.72, 1.80)
				_set_active_action_scale(dyn_scale)
			elif state_entered or (atk_seq_id != _last_attack_seq_id):
				var atk_clip: String = _choose_attack_clip(motion)
				var atk_dur: float = maxf(float(motion.get("attack_total_duration", 0.50)), 0.25)
				_play_action(atk_clip, atk_dur, 0.55, 3.6)
				_last_attack_seq_id = atk_seq_id
		"parry":
			in_action_state = true
			if state_entered:
				var parry_clip: String = "Shield_OneShot" if using_shield else ("Sword_Left_B" if using_left_weapon else "Sword_Regular_B")
				var parry_dur: float = maxf(float(motion.get("parry_duration", 0.56)), 0.25)
				_play_action(parry_clip, parry_dur, 0.65, 2.8)
		"blockstun":
			in_action_state = true
			if state_entered:
				_play_action("Hit_Chest", 0.28, 0.85, 2.4)
		"guard_break":
			in_action_state = true
			if state_entered:
				_play_action("Idle_Shield_Break", 1.10, 0.65, 2.0)
		"staggered":
			in_action_state = true
			if state_entered:
				var stag_dur: float = maxf(float(motion.get("stagger_duration", 1.2)), 0.65)
				_play_action("Idle_Shield_Break", stag_dur, 0.32, 1.2)
		"use_item":
			if use_item_id == "firebomb":
				in_action_state = true
				if state_entered:
					var item_dur: float = maxf(float(motion.get("use_item_duration", 0.68)), 0.30)
					_play_action("OverhandThrow", item_dur, 0.65, 2.4)
		"recover_souls":
			in_action_state = true
			if state_entered:
				_play_action("Spell_Simple_Enter", 0.78, 0.65, 2.2)

	if state != "dead":
		if in_action_state:
			_action_active = true
			_action_remaining = maxf(0.0, _action_remaining - delta)
			_action_blend = lerpf(_action_blend, 1.0, clampf(16.0 * delta, 0.0, 1.0))
		else:
			_action_active = false
			_action_remaining = 0.0
			_action_blend = lerpf(_action_blend, 0.0, clampf(9.5 * delta, 0.0, 1.0))
			if _action_blend < 0.005:
				_action_blend = 0.0
		_anim_tree.set("parameters/ActionBlend/blend_amount", _action_blend)

	_last_state = state
	_was_grounded = is_grounded
	_last_vel_y = vel_y

	if _two_hand_ik != null:
		var want_2h_ik: bool = is_two_handed and (not holding_bow) and (state == "locomotion" or state == "attack" or state == "blockstun")
		var target_ik: float = 1.0 if want_2h_ik else 0.0
		_two_hand_ik_weight = lerpf(_two_hand_ik_weight, target_ik, clampf(14.0 * delta, 0.0, 1.0))
		if _two_hand_ik_weight < 0.004:
			_two_hand_ik_weight = 0.0
		_two_hand_ik.set("ik_weight", _two_hand_ik_weight)
		_two_hand_ik.set("weapon_local_xform", _current_rh_weapon_xform)

	if _armor_builder != null and _armor_builder.has_method("update_secondary_motion"):
		_armor_builder.call("update_secondary_motion", delta, motion)


func _choose_attack_clip(motion: Dictionary) -> String:
	var style: String = str(motion.get("attack_style", "slash"))
	var hand: String = str(motion.get("attack_hand", "right"))
	var sw_start: float = float(motion.get("attack_swing_start", 80.0))
	var total_dur: float = float(motion.get("attack_total_duration", 0.50))

	if hand == "left":
		if style == "thrust":
			return _resolve_clip(["Sword_Left_Dash", "Punch_Jab", "Sword_Left_A"])
		if sw_start < 0.0:
			return _resolve_clip(["Sword_Left_A", "Sword_Left_B"])
		return _resolve_clip(["Sword_Left_B", "Sword_Left_A"])

	match style:
		"bow":
			return _resolve_clip(["Pistol_Shoot", "Spell_Simple_Shoot", "Sword_Regular_A"])
		"thrust":
			return _resolve_clip(["Sword_Dash", "Sword_Regular_C", "Sword_Regular_A"])
		"slam":
			return _resolve_clip(["Sword_Attack", "Sword_Regular_C", "Sword_Regular_A"])
		"sweep":
			if sw_start < 0.0:
				return _resolve_clip(["Sword_Regular_B", "Sword_Attack", "Sword_Regular_A"])
			if total_dur >= 0.95:
				return _resolve_clip(["Sword_Regular_C", "Sword_Attack", "Sword_Regular_A"])
			return _resolve_clip(["Sword_Attack", "Sword_Regular_C", "Sword_Regular_A"])
		_:
			if sw_start < 0.0:
				return _resolve_clip(["Sword_Regular_B", "Sword_Regular_A", "Sword_Attack"])
			return _resolve_clip(["Sword_Regular_A", "Sword_Regular_B", "Sword_Attack"])


func _resolve_clip(candidates: Array[String]) -> String:
	if _anim_lib != null:
		for c: String in candidates:
			if _anim_lib.has_animation(c):
				return c
			var no_loop: String = c.trim_suffix("_Loop")
			if no_loop != c and _anim_lib.has_animation(no_loop):
				return no_loop
			var with_loop: String = c + "_Loop"
			if _anim_lib.has_animation(with_loop):
				return with_loop
	push_warning("SkeletonCharacterRig: clip non trovata tra %s" % str(candidates))
	return candidates[0]


func _set_overlay_clip(clip_slot_name: String) -> void:
	if _current_overlay_name == clip_slot_name:
		return
	_current_overlay_name = clip_slot_name
	_anim_tree.set("parameters/OverlayTransition/transition_request", clip_slot_name)


func _play_action(clip_name: String, target_duration: float, min_scale: float, max_scale: float) -> void:
	var resolved: String = _resolve_clip([clip_name])
	if _anim_lib == null or not _anim_lib.has_animation(resolved):
		return
	var anim: Animation = _anim_lib.get_animation(resolved)
	var clip_len: float = anim.length if anim != null else target_duration
	var speed_scale: float = clampf(clip_len / maxf(target_duration, 0.15), min_scale, max_scale)

	# Ping-pong tra slot A e slot B cosi' la transizione tra due azioni consecutive ha xfade reale di 0.11s!
	_active_action_slot = 1 - _active_action_slot
	if _active_action_slot == 0:
		if _action_anim_a != null:
			_action_anim_a.animation = StringName(resolved)
		_anim_tree.set("parameters/ActionScaleA/scale", speed_scale)
		_anim_tree.set("parameters/ActionSlotTransition/transition_request", "slot_a")
	else:
		if _action_anim_b != null:
			_action_anim_b.animation = StringName(resolved)
		_anim_tree.set("parameters/ActionScaleB/scale", speed_scale)
		_anim_tree.set("parameters/ActionSlotTransition/transition_request", "slot_b")

	_action_remaining = target_duration
	_action_active = true


func _set_active_action_scale(speed_scale: float) -> void:
	if _anim_tree == null:
		return
	var param_path: String = "parameters/ActionScaleA/scale" if _active_action_slot == 0 else "parameters/ActionScaleB/scale"
	_anim_tree.set(param_path, speed_scale)


func _apply_body_materials() -> void:
	var meshes: Array[Node] = _model_root.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var sc: int = mi.mesh.get_surface_count()
		if sc >= 1 and _undersuit_mat != null:
			mi.set_surface_override_material(0, _undersuit_mat)
		if sc >= 2 and _joints_mat != null:
			mi.set_surface_override_material(1, _joints_mat)


func _build_bone_sockets() -> void:
	_attach_hand_r = _make_bone_attach("hand_r", "RightHandAttach")
	right_hand_socket = _make_socket(_attach_hand_r, "RightHandSocket")

	_attach_hand_l = _make_bone_attach("hand_l", "LeftHandAttach")
	left_hand_socket = _make_socket(_attach_hand_l, "LeftHandSocket")

	_attach_forearm_l = _make_bone_attach("lowerarm_l", "LeftForearmAttach")
	left_forearm_socket = _make_socket(_attach_forearm_l, "LeftForearmSocket")

	_attach_back = _make_bone_attach("spine_03", "BackAttach")
	back_socket = _make_socket(_attach_back, "BackSocket")

	_attach_head = _make_bone_attach("Head", "HeadAttach")
	head_socket = _make_socket(_attach_head, "HeadSocket")


func _make_bone_attach(bone_name: String, node_name: String) -> BoneAttachment3D:
	var ba: BoneAttachment3D = BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone_name
	_skeleton.add_child(ba)
	return ba


func _make_socket(parent_node: Node3D, sock_name: String) -> Node3D:
	var s: Node3D = Node3D.new()
	s.name = sock_name
	parent_node.add_child(s)
	return s


func _build_unified_animation_library() -> void:
	var anim_root: Node = _anim_player.get_node_or_null(_anim_player.root_node)
	if anim_root == null:
		anim_root = _anim_player.get_parent()
	_skel_rel_path = str(anim_root.get_path_to(_skeleton))

	_anim_lib = AnimationLibrary.new()

	# 1) Copia e normalizza tutte le clip di UAL1
	for anim_name: StringName in _anim_player.get_animation_list():
		var src: Animation = _anim_player.get_animation(anim_name)
		if src == null:
			continue
		var dup: Animation = _normalize_animation(src)
		_apply_loop_mode(str(anim_name), dup)
		_anim_lib.add_animation(anim_name, dup)

	# 2) Carica (con cache statica) e fonde tutte le clip di UAL2
	_ensure_ual2_cache()
	for anim_key: Variant in _cached_ual2_anims.keys():
		var aname_str: String = str(anim_key)
		var aname: StringName = StringName(aname_str)
		if _anim_lib.has_animation(aname):
			continue
		var cached_src: Animation = _cached_ual2_anims[anim_key] as Animation
		if cached_src == null:
			continue
		var dup2: Animation = _normalize_animation(cached_src)
		_apply_loop_mode(aname_str, dup2)
		_anim_lib.add_animation(aname, dup2)

	# 3) Sintetizza (con cache statica) animazioni specchiate vere per la spada secondaria (mano SX)
	var mirror_pairs: Dictionary = {
		"Sword_Left_A": "Sword_Regular_A",
		"Sword_Left_B": "Sword_Regular_B",
		"Sword_Left_Dash": "Sword_Dash",
	}
	for dst_name_v: Variant in mirror_pairs.keys():
		var dst_name: String = str(dst_name_v)
		var src_name: String = str(mirror_pairs[dst_name_v])
		if _anim_lib.has_animation(dst_name):
			continue
		if not _cached_mirrored_anims.has(dst_name) and _anim_lib.has_animation(src_name):
			var built_mir: Animation = _create_mirrored_animation(_anim_lib.get_animation(src_name))
			if built_mir != null:
				_cached_mirrored_anims[dst_name] = built_mir
		if _cached_mirrored_anims.has(dst_name):
			var dup_mir: Animation = _normalize_animation(_cached_mirrored_anims[dst_name] as Animation)
			dup_mir.loop_mode = Animation.LOOP_NONE
			_anim_lib.add_animation(StringName(dst_name), dup_mir)

	# 4) Sintetizza (con cache statica) pose fisse in loop per parata statica 1M e 2M
	var hold_specs: Array = [
		["Sword_Block_Hold", "Sword_Block", 0.36],
		["Sword_2H_Block_Hold", "Pistol_Idle", 0.0],
	]
	for spec_v: Variant in hold_specs:
		var spec: Array = spec_v as Array
		var h_dst: String = str(spec[0])
		var h_src: String = str(spec[1])
		var h_time: float = float(spec[2])
		if _anim_lib.has_animation(h_dst):
			continue
		if not _cached_hold_anims.has(h_dst) and _anim_lib.has_animation(h_src):
			var built_hold: Animation = _create_static_hold_animation(_anim_lib.get_animation(h_src), h_time)
			if built_hold != null:
				_cached_hold_anims[h_dst] = built_hold
		if _cached_hold_anims.has(h_dst):
			var dup_hold: Animation = _normalize_animation(_cached_hold_anims[h_dst] as Animation)
			dup_hold.loop_mode = Animation.LOOP_LINEAR
			_anim_lib.add_animation(StringName(h_dst), dup_hold)

	# Sostituisci la libreria di default "" sull'AnimationPlayer
	for lib_name: StringName in _anim_player.get_animation_library_list():
		_anim_player.remove_animation_library(lib_name)
	_anim_player.add_animation_library(&"", _anim_lib)


## Crea una versione specchiata orizzontalmente (asse X) di una clip umanoide usando
## la simmetria esatta *_l <-> *_r dello Skeleton3D, con continuita' quaternione per evitare flip di 360 gradi.
func _create_mirrored_animation(src: Animation) -> Animation:
	if src == null or _skeleton == null:
		return null

	var bone_count: int = _skeleton.get_bone_count()
	var mirror_idx: PackedInt32Array = PackedInt32Array()
	mirror_idx.resize(bone_count)
	var rot_track_for_bone: PackedInt32Array = PackedInt32Array()
	rot_track_for_bone.resize(bone_count)
	var pos_track_for_bone: PackedInt32Array = PackedInt32Array()
	pos_track_for_bone.resize(bone_count)

	for i: int in range(bone_count):
		rot_track_for_bone[i] = -1
		pos_track_for_bone[i] = -1
		var bname: String = _skeleton.get_bone_name(i)
		var partner: String = bname
		if bname.ends_with("_l"):
			partner = bname.substr(0, bname.length() - 2) + "_r"
		elif bname.ends_with("_r"):
			partner = bname.substr(0, bname.length() - 2) + "_l"
		var pidx: int = _skeleton.find_bone(partner)
		mirror_idx[i] = pidx if pidx >= 0 else i

	for t: int in range(src.get_track_count()):
		var sub: String = src.track_get_path(t).get_concatenated_subnames()
		if sub.is_empty():
			continue
		var bidx: int = _skeleton.find_bone(sub)
		if bidx < 0:
			continue
		var tt: Animation.TrackType = src.track_get_type(t)
		if tt == Animation.TYPE_ROTATION_3D:
			rot_track_for_bone[bidx] = t
		elif tt == Animation.TYPE_POSITION_3D:
			pos_track_for_bone[bidx] = t

	# Ordine topologico (padri prima dei figli)
	var topo_order: Array[int] = []
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(bone_count)
	var queue: Array[int] = []
	for i: int in range(bone_count):
		if _skeleton.get_bone_parent(i) < 0:
			queue.append(i)
			visited[i] = 1
	var head: int = 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		topo_order.append(cur)
		for child_i: int in _skeleton.get_bone_children(cur):
			if visited[child_i] == 0:
				visited[child_i] = 1
				queue.append(child_i)
	for i: int in range(bone_count):
		if visited[i] == 0:
			topo_order.append(i)

	var dst: Animation = Animation.new()
	dst.length = src.length
	dst.step = 1.0 / 30.0
	dst.loop_mode = Animation.LOOP_NONE

	var dst_rot_tracks: PackedInt32Array = PackedInt32Array()
	dst_rot_tracks.resize(bone_count)
	var dst_pos_tracks: PackedInt32Array = PackedInt32Array()
	dst_pos_tracks.resize(bone_count)
	var prev_quats: Array[Quaternion] = []
	prev_quats.resize(bone_count)

	for m: int in range(bone_count):
		dst_rot_tracks[m] = -1
		dst_pos_tracks[m] = -1
		prev_quats[m] = Quaternion.IDENTITY
		var orig: int = mirror_idx[m]
		var bpath: NodePath = NodePath(_skel_rel_path + ":" + _skeleton.get_bone_name(m))
		if rot_track_for_bone[orig] >= 0:
			var drt: int = dst.add_track(Animation.TYPE_ROTATION_3D)
			dst.track_set_path(drt, bpath)
			dst_rot_tracks[m] = drt
		if pos_track_for_bone[orig] >= 0:
			var dpt: int = dst.add_track(Animation.TYPE_POSITION_3D)
			dst.track_set_path(dpt, bpath)
			dst_pos_tracks[m] = dpt

	var reflect_x: Basis = Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	var orig_skel_b: Array[Basis] = []
	orig_skel_b.resize(bone_count)
	var mir_skel_b: Array[Basis] = []
	mir_skel_b.resize(bone_count)

	var sample_count: int = maxi(2, int(ceilf(src.length * 30.0)) + 1)
	for k: int in range(sample_count):
		var ts: float = minf(src.length, float(k) / 30.0)
		for i: int in topo_order:
			var rt: int = rot_track_for_bone[i]
			var q_loc: Quaternion = src.rotation_track_interpolate(rt, ts) if rt >= 0 else _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
			var p_idx: int = _skeleton.get_bone_parent(i)
			orig_skel_b[i] = (orig_skel_b[p_idx] * Basis(q_loc)) if p_idx >= 0 else Basis(q_loc)

		for i: int in range(bone_count):
			var m: int = mirror_idx[i]
			mir_skel_b[m] = (reflect_x * orig_skel_b[i] * reflect_x).orthonormalized()

		for m: int in topo_order:
			var drt: int = dst_rot_tracks[m]
			if drt >= 0:
				var pm: int = _skeleton.get_bone_parent(m)
				var loc_b: Basis = (mir_skel_b[pm].inverse() * mir_skel_b[m]).orthonormalized() if pm >= 0 else mir_skel_b[m]
				var q: Quaternion = loc_b.get_rotation_quaternion().normalized()
				if k > 0 and q.dot(prev_quats[m]) < 0.0:
					q = -q
				prev_quats[m] = q
				dst.rotation_track_insert_key(drt, ts, q)

			var dpt: int = dst_pos_tracks[m]
			if dpt >= 0:
				var orig_i: int = mirror_idx[m]
				var orig_pos: Vector3 = src.position_track_interpolate(pos_track_for_bone[orig_i], ts)
				var p_orig: int = _skeleton.get_bone_parent(orig_i)
				var p_mir: int = _skeleton.get_bone_parent(m)
				var skel_pos: Vector3 = (orig_skel_b[p_orig] * orig_pos) if p_orig >= 0 else orig_pos
				var mir_skel_pos: Vector3 = Vector3(-skel_pos.x, skel_pos.y, skel_pos.z)
				var mir_loc_pos: Vector3 = (mir_skel_b[p_mir].inverse() * mir_skel_pos) if p_mir >= 0 else mir_skel_pos
				dst.position_track_insert_key(dpt, ts, mir_loc_pos)

	return dst


func _create_static_hold_animation(src: Animation, sample_time: float) -> Animation:
	if src == null:
		return null
	var ts: float = clampf(sample_time, 0.0, src.length)
	var dst: Animation = Animation.new()
	dst.length = 1.0
	dst.step = 1.0
	dst.loop_mode = Animation.LOOP_LINEAR
	for t: int in range(src.get_track_count()):
		var tt: Animation.TrackType = src.track_get_type(t)
		if tt == Animation.TYPE_ROTATION_3D:
			var drt: int = dst.add_track(Animation.TYPE_ROTATION_3D)
			dst.track_set_path(drt, src.track_get_path(t))
			var q: Quaternion = src.rotation_track_interpolate(t, ts)
			dst.rotation_track_insert_key(drt, 0.0, q)
			dst.rotation_track_insert_key(drt, 1.0, q)
		elif tt == Animation.TYPE_POSITION_3D:
			var dpt: int = dst.add_track(Animation.TYPE_POSITION_3D)
			dst.track_set_path(dpt, src.track_get_path(t))
			var p: Vector3 = src.position_track_interpolate(t, ts)
			dst.position_track_insert_key(dpt, 0.0, p)
			dst.position_track_insert_key(dpt, 1.0, p)
	return dst


func _ensure_ual2_cache() -> void:
	if not _cached_ual2_anims.is_empty():
		return
	var ual2_root: Node3D = _load_glb_scene(UAL2_PATH)
	if ual2_root == null:
		push_warning("SkeletonCharacterRig: impossibile caricare %s" % UAL2_PATH)
		return
	var ap2: AnimationPlayer = _find_first_typed(ual2_root, "AnimationPlayer") as AnimationPlayer
	if ap2 != null:
		for anim_name: StringName in ap2.get_animation_list():
			var a: Animation = ap2.get_animation(anim_name)
			if a != null:
				_cached_ual2_anims[str(anim_name)] = a.duplicate(true)
	ual2_root.free()


func _normalize_animation(src: Animation) -> Animation:
	var dup: Animation = src.duplicate(true) as Animation
	var track_count: int = dup.get_track_count()
	for i: int in range(track_count):
		var tp: NodePath = dup.track_get_path(i)
		var sub: String = tp.get_concatenated_subnames()
		if not sub.is_empty() and _skeleton.find_bone(sub) >= 0:
			dup.track_set_path(i, NodePath(_skel_rel_path + ":" + sub))
	return dup


func _apply_loop_mode(clip_name: String, anim: Animation) -> void:
	if LOOP_CLIPS.has(clip_name):
		anim.loop_mode = Animation.LOOP_LINEAR
	elif ONESHOT_CLIPS.has(clip_name):
		anim.loop_mode = Animation.LOOP_NONE


func _build_animation_tree() -> void:
	_anim_tree = AnimationTree.new()
	_anim_tree.name = "CharacterAnimationTree"
	_model_root.add_child(_anim_tree)

	var root_bt: AnimationNodeBlendTree = AnimationNodeBlendTree.new()

	# 1) LocomotionSM
	var loco_sm: AnimationNodeStateMachine = AnimationNodeStateMachine.new()

	var bs1d: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
	bs1d.min_space = 0.0
	bs1d.max_space = 1.45
	bs1d.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED
	bs1d.sync = false

	var idle_candidates: Array[String] = ["Sword_Idle", "Idle"]
	var walk_candidates: Array[String] = ["Walk", "Jog_Fwd"]
	if archetype == "hollow":
		idle_candidates.assign(["Zombie_Idle", "Sword_Idle", "Idle"])
		walk_candidates.assign(["Zombie_Walk_Fwd", "Walk", "Jog_Fwd"])
	elif archetype == "robed":
		idle_candidates.assign(["Idle_Lantern", "Idle"] if _is_merchant_npc else ["Idle", "Sword_Idle"])
		walk_candidates.assign(["Walk", "Jog_Fwd"])

	var p_idle: AnimationNodeAnimation = _make_anim_node(_resolve_clip(idle_candidates))
	bs1d.add_blend_point(p_idle, 0.00, -1, &"idle")

	var p_walk: AnimationNodeAnimation = _make_anim_node(_resolve_clip(walk_candidates))
	bs1d.add_blend_point(p_walk, 0.42, -1, &"walk")

	var p_jog: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Jog_Fwd", "Jog_Fwd_Loop", "Walk"]))
	bs1d.add_blend_point(p_jog, 0.95, -1, &"jog")

	var p_sprint: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Sprint", "Sprint_Loop", "Jog_Fwd"]))
	bs1d.add_blend_point(p_sprint, 1.35, -1, &"sprint")

	loco_sm.add_node(&"locomotion", bs1d, Vector2(0, 0))
	loco_sm.add_node(&"talking", _make_anim_node(_resolve_clip(["Idle_Talking", "Idle"])), Vector2(0, 140))
	loco_sm.add_node(&"jump_start", _make_anim_node(_resolve_clip(["Jump_Start"])), Vector2(220, -120))
	loco_sm.add_node(&"jump_loop", _make_anim_node(_resolve_clip(["Jump", "Jump_Loop"])), Vector2(440, -120))
	loco_sm.add_node(&"jump_land", _make_anim_node(_resolve_clip(["Jump_Land"])), Vector2(440, 40))
	loco_sm.add_node(&"dead", _make_anim_node(_resolve_clip(["Death01"])), Vector2(220, 140))

	_add_sm_xfade(loco_sm, &"Start", &"locomotion", 0.0, true)
	_add_sm_xfade(loco_sm, &"locomotion", &"talking", 0.20)
	_add_sm_xfade(loco_sm, &"talking", &"locomotion", 0.20)
	_add_sm_xfade(loco_sm, &"talking", &"dead", 0.12)
	_add_sm_xfade(loco_sm, &"locomotion", &"jump_start", 0.08)
	_add_sm_xfade(loco_sm, &"locomotion", &"jump_loop", 0.12)
	_add_sm_xfade(loco_sm, &"jump_start", &"jump_loop", 0.12)
	_add_sm_xfade(loco_sm, &"jump_start", &"locomotion", 0.12)
	_add_sm_xfade(loco_sm, &"jump_start", &"jump_land", 0.06)
	_add_sm_xfade(loco_sm, &"jump_loop", &"jump_land", 0.06)
	_add_sm_xfade(loco_sm, &"jump_loop", &"locomotion", 0.12)
	_add_sm_xfade(loco_sm, &"jump_land", &"locomotion", 0.14)
	_add_sm_xfade(loco_sm, &"locomotion", &"dead", 0.12)
	_add_sm_xfade(loco_sm, &"jump_loop", &"dead", 0.12)
	_add_sm_xfade(loco_sm, &"jump_start", &"dead", 0.12)
	_add_sm_xfade(loco_sm, &"jump_land", &"dead", 0.12)

	root_bt.add_node(&"LocomotionSM", loco_sm, Vector2(-720, 0))

	# 2) LocomotionScale
	var loco_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	root_bt.add_node(&"LocomotionScale", loco_scale, Vector2(-480, 0))
	root_bt.connect_node(&"LocomotionScale", 0, &"LocomotionSM")

	# 3) Upper-body overlay (Shield Block / Sword Block / Bow Aim / Consume / 2H Stance / 2H Block)
	var overlay_tr: AnimationNodeTransition = AnimationNodeTransition.new()
	overlay_tr.xfade_time = 0.14
	overlay_tr.input_count = 6
	overlay_tr.set_input_name(0, &"shield_block")
	overlay_tr.set_input_reset(0, false)
	overlay_tr.set_input_name(1, &"sword_block")
	overlay_tr.set_input_reset(1, false)
	overlay_tr.set_input_name(2, &"bow_aim")
	overlay_tr.set_input_reset(2, false)
	overlay_tr.set_input_name(3, &"consume")
	overlay_tr.set_input_reset(3, true)
	overlay_tr.set_input_name(4, &"sword_2h_stance")
	overlay_tr.set_input_reset(4, false)
	overlay_tr.set_input_name(5, &"sword_2h_block")
	overlay_tr.set_input_reset(5, false)
	root_bt.add_node(&"OverlayTransition", overlay_tr, Vector2(-480, 220))

	var n_sh: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Idle_Shield", "Idle_Shield_Loop", "Sword_Block_Hold"]))
	var n_sw: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Sword_Block_Hold", "Sword_Block"]))
	var n_bow: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Pistol_Aim_Neutral", "Pistol_Idle", "Sword_Idle"]))
	var n_con: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Consume", "Interact", "Sword_Idle"]))
	var n_2h_st: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Pistol_Idle", "Sword_Idle"]))
	var n_2h_bl: AnimationNodeAnimation = _make_anim_node(_resolve_clip(["Sword_2H_Block_Hold", "Pistol_Idle"]))
	var con_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	root_bt.add_node(&"OverlayShield", n_sh, Vector2(-780, 140))
	root_bt.add_node(&"OverlaySword", n_sw, Vector2(-780, 220))
	root_bt.add_node(&"OverlayBow", n_bow, Vector2(-780, 300))
	root_bt.add_node(&"OverlayConsume", n_con, Vector2(-920, 380))
	root_bt.add_node(&"OverlayConsumeScale", con_scale, Vector2(-740, 380))
	root_bt.add_node(&"OverlaySword2H", n_2h_st, Vector2(-780, 460))
	root_bt.add_node(&"OverlaySword2HBlock", n_2h_bl, Vector2(-780, 540))
	root_bt.connect_node(&"OverlayConsumeScale", 0, &"OverlayConsume")
	root_bt.connect_node(&"OverlayTransition", 0, &"OverlayShield")
	root_bt.connect_node(&"OverlayTransition", 1, &"OverlaySword")
	root_bt.connect_node(&"OverlayTransition", 2, &"OverlayBow")
	root_bt.connect_node(&"OverlayTransition", 3, &"OverlayConsumeScale")
	root_bt.connect_node(&"OverlayTransition", 4, &"OverlaySword2H")
	root_bt.connect_node(&"OverlayTransition", 5, &"OverlaySword2HBlock")

	var upper_blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	upper_blend.filter_enabled = true
	_populate_upper_body_filter(upper_blend)
	root_bt.add_node(&"UpperOverlay", upper_blend, Vector2(-200, 60))
	root_bt.connect_node(&"UpperOverlay", 0, &"LocomotionScale")
	root_bt.connect_node(&"UpperOverlay", 1, &"OverlayTransition")

	# 4) Dual-slot Ping-Pong Full-Body Action Layer (xfade fluido tra azioni consecutive!)
	_action_anim_a = _make_anim_node(_resolve_clip(["Sword_Regular_A", "Roll"]))
	_action_anim_b = _make_anim_node(_resolve_clip(["Sword_Regular_B", "Roll"]))
	var scale_a: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	var scale_b: AnimationNodeTimeScale = AnimationNodeTimeScale.new()

	var slot_tr: AnimationNodeTransition = AnimationNodeTransition.new()
	slot_tr.xfade_time = 0.11
	slot_tr.allow_transition_to_self = false
	slot_tr.input_count = 2
	slot_tr.set_input_name(0, &"slot_a")
	slot_tr.set_input_reset(0, true)
	slot_tr.set_input_name(1, &"slot_b")
	slot_tr.set_input_reset(1, true)

	root_bt.add_node(&"ActionAnimA", _action_anim_a, Vector2(-500, 440))
	root_bt.add_node(&"ActionScaleA", scale_a, Vector2(-320, 440))
	root_bt.add_node(&"ActionAnimB", _action_anim_b, Vector2(-500, 540))
	root_bt.add_node(&"ActionScaleB", scale_b, Vector2(-320, 540))
	root_bt.add_node(&"ActionSlotTransition", slot_tr, Vector2(-100, 480))
	root_bt.connect_node(&"ActionScaleA", 0, &"ActionAnimA")
	root_bt.connect_node(&"ActionScaleB", 0, &"ActionAnimB")
	root_bt.connect_node(&"ActionSlotTransition", 0, &"ActionScaleA")
	root_bt.connect_node(&"ActionSlotTransition", 1, &"ActionScaleB")

	var action_blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
	action_blend.filter_enabled = false
	root_bt.add_node(&"ActionBlend", action_blend, Vector2(180, 120))
	root_bt.connect_node(&"ActionBlend", 0, &"UpperOverlay")
	root_bt.connect_node(&"ActionBlend", 1, &"ActionSlotTransition")

	root_bt.connect_node(&"output", 0, &"ActionBlend")

	_anim_tree.tree_root = root_bt
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.active = true

	_anim_tree.set("parameters/LocomotionSM/locomotion/blend_position", 0.0)
	_anim_tree.set("parameters/LocomotionScale/scale", 1.0)
	_anim_tree.set("parameters/UpperOverlay/blend_amount", 0.0)
	_anim_tree.set("parameters/OverlayTransition/transition_request", "shield_block")
	_anim_tree.set("parameters/OverlayConsumeScale/scale", 1.65)
	_anim_tree.set("parameters/ActionScaleA/scale", 1.0)
	_anim_tree.set("parameters/ActionScaleB/scale", 1.0)
	_anim_tree.set("parameters/ActionSlotTransition/transition_request", "slot_a")
	_anim_tree.set("parameters/ActionBlend/blend_amount", 0.0)

	var playback: AnimationNodeStateMachinePlayback = _anim_tree.get("parameters/LocomotionSM/playback") as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.start(&"locomotion")


func _populate_upper_body_filter(blend_node: AnimationNodeBlend2) -> void:
	for bname: String in UPPER_BODY_CORE_BONES:
		if _skeleton.find_bone(bname) >= 0:
			blend_node.set_filter_path(NodePath(_skel_rel_path + ":" + bname), true)

	for i: int in range(_skeleton.get_bone_count()):
		var bname: String = _skeleton.get_bone_name(i)
		for pref: String in FINGER_PREFIXES:
			if bname.begins_with(pref):
				blend_node.set_filter_path(NodePath(_skel_rel_path + ":" + bname), true)
				break


func _make_anim_node(clip_name: String) -> AnimationNodeAnimation:
	var n: AnimationNodeAnimation = AnimationNodeAnimation.new()
	n.animation = StringName(clip_name)
	return n


func _add_sm_xfade(sm: AnimationNodeStateMachine, from_n: StringName, to_n: StringName, xfade: float, auto_adv: bool = false) -> void:
	var tr: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
	tr.xfade_time = xfade
	if auto_adv:
		tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(from_n, to_n, tr)


func _load_glb_scene(res_path: String) -> Node3D:
	if FileAccess.file_exists(res_path + ".import") and ResourceLoader.exists(res_path):
		var ps: PackedScene = load(res_path) as PackedScene
		if ps != null:
			var inst: Node = ps.instantiate()
			if inst is Node3D:
				return inst as Node3D

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		push_warning("SkeletonCharacterRig: file non trovato: %s" % abs_path)
		return null

	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	if err != OK:
		push_warning("SkeletonCharacterRig: GLTFDocument error %d su %s" % [err, res_path])
		return null
	var generated: Node = doc.generate_scene(state)
	return generated as Node3D


func _find_first_typed(root: Node, target_class: String) -> Node:
	var found: Array[Node] = root.find_children("*", target_class, true, false)
	return found[0] if not found.is_empty() else null


func _reparent_clean(node: Node3D, new_parent: Node3D) -> void:
	if node == null or new_parent == null:
		return
	if node.get_parent() == new_parent:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	new_parent.add_child(node)
