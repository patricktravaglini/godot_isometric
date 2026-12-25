class_name EnemyAI
extends CharacterBody3D

const ProceduralHumanoidRigScript = preload("res://scripts/visuals/procedural_humanoid_rig.gd")
const SkeletonCharacterRigScript = preload("res://scripts/visuals/skeleton_character_rig.gd")
const WeaponMeshFactoryScript = preload("res://scripts/visuals/weapon_mesh_factory.gd")

@export var use_skeleton_rig: bool = true

enum State { IDLE, CHASE, TELEGRAPH, ATTACK, RECOVERY, STAGGERED, DEAD }

signal enemy_died(enemy_name: String, souls_reward: int)
signal enemy_hit_feedback(message: String)

@export var enemy_data: Resource
@export var gravity: float = 23.0
@export var turn_speed: float = 9.0
@export var parry_stagger_duration: float = 3.0
@export var riposte_multiplier: float = 2.5
@export var death_anim_duration: float = 1.05
@export var corpse_linger_duration: float = 1.4

var current_hp: float = 130.0
var max_hp: float = 130.0
var is_staggered: bool = false

var _state: State = State.IDLE
var _spawn_position: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _death_elapsed: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_player_this_swing: bool = false
var _player_ref: Node3D

var _visual_root: Node3D
var _rig: Node3D
var _weapon_pivot: Node3D
var _attack_hitbox: Area3D
var _body_col: CollisionShape3D
var _hurtbox: Area3D
var _status_label: Label3D
var _armor_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _blade_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("lockable")
	_spawn_position = global_position

	_body_col = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	_hurtbox = get_node_or_null("Hurtbox") as Area3D
	if _hurtbox != null:
		_hurtbox.add_to_group("enemy_hurtbox")

	_attack_hitbox = get_node_or_null("AttackHitbox") as Area3D
	if _attack_hitbox != null:
		_attack_hitbox.monitoring = false

	_status_label = get_node_or_null("StatusLabel3D") as Label3D

	if enemy_data != null:
		max_hp = float(enemy_data.get("max_hp"))
	current_hp = max_hp

	_setup_visuals()
	_refresh_status_label()
	GameState.bonfire_rested.connect(_respawn)


func is_lockable() -> bool:
	return _state != State.DEAD


func get_display_name() -> String:
	return str(enemy_data.get("display_name")) if enemy_data != null else "Nemico"


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		_process_dead(delta)
		return

	if _player_ref == null or not is_instance_valid(_player_ref):
		var p: Node = get_tree().get_first_node_in_group("player")
		if p is Node3D:
			_player_ref = p as Node3D

	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	if GameState.is_ui_open:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
		move_and_slide()
		_update_visuals(delta)
		return

	match _state:
		State.IDLE: _process_idle(delta)
		State.CHASE: _process_chase(delta)
		State.TELEGRAPH: _process_telegraph(delta)
		State.ATTACK: _process_attack(delta)
		State.RECOVERY: _process_recovery(delta)
		State.STAGGERED: _process_staggered(delta)

	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	_update_visuals(delta)


func receive_hit(damage: float, move_name: String, _category: String) -> void:
	if _state == State.DEAD:
		return

	var final_dmg: float = damage
	var msg: String = ""
	if _state == State.STAGGERED:
		is_staggered = false
		final_dmg = damage * riposte_multiplier
		msg = "RIPOSTE su %s! (%s, -%.0f HP)" % [get_display_name(), move_name, final_dmg]
		_state = State.RECOVERY
		_state_timer = 0.55
		_visual_root.rotation.x = 0.0
	else:
		msg = "%s colpito: %s (-%.0f HP)" % [get_display_name(), move_name, final_dmg]

	current_hp = maxf(0.0, current_hp - final_dmg)
	_hit_flash_timer = 0.20
	_refresh_status_label()
	enemy_hit_feedback.emit(msg)

	if current_hp <= 0.0:
		_die()
	elif _state == State.IDLE:
		_state = State.CHASE


func on_parried() -> void:
	if _state == State.DEAD:
		return
	if _attack_hitbox != null:
		_attack_hitbox.set_deferred("monitoring", false)
	_hit_player_this_swing = false
	_state = State.STAGGERED
	is_staggered = true
	_state_timer = parry_stagger_duration


func _die() -> void:
	_state = State.DEAD
	_death_elapsed = 0.0
	is_staggered = false
	if _attack_hitbox != null:
		_attack_hitbox.set_deferred("monitoring", false)
	if _hurtbox != null:
		_hurtbox.set_deferred("monitorable", false)
	if _body_col != null:
		_body_col.set_deferred("disabled", true)
	if _status_label != null:
		_status_label.visible = false
	if _armor_mat != null:
		_armor_mat.emission_enabled = false

	var reward: int = int(enemy_data.get("souls_reward")) if enemy_data != null else 90
	GameState.add_souls(reward)
	if _player_ref != null and is_instance_valid(_player_ref):
		var pvis: Node = _player_ref.get_node_or_null("PlayerVisuals")
		if pvis != null and pvis.has_method("play_enemy_soul_absorb_vfx"):
			pvis.call("play_enemy_soul_absorb_vfx", global_position + Vector3(0.0, 1.15, 0.0), reward)
	enemy_died.emit(get_display_name(), reward)


func _process_dead(delta: float) -> void:
	_death_elapsed += delta
	if _visual_root == null or not _visual_root.visible:
		return
	var dp: float = clampf(_death_elapsed / maxf(death_anim_duration, 0.01), 0.0, 1.0)
	if _rig != null and _rig.has_method("update_pose"):
		_rig.call("update_pose", delta, {
			"state": "dead",
			"death_progress": dp,
		})
	if _death_elapsed >= death_anim_duration + corpse_linger_duration:
		_visual_root.visible = false


func _respawn() -> void:
	global_position = _spawn_position
	velocity = Vector3.ZERO
	current_hp = max_hp
	is_staggered = false
	_state = State.IDLE
	_state_timer = 0.0
	_death_elapsed = 0.0
	_hit_player_this_swing = false
	if _attack_hitbox != null:
		_attack_hitbox.set_deferred("monitoring", false)
	if _hurtbox != null:
		_hurtbox.set_deferred("monitorable", true)
	if _body_col != null:
		_body_col.set_deferred("disabled", false)
	if _visual_root != null:
		_visual_root.visible = true
		_visual_root.rotation = Vector3.ZERO
	_reset_weapon_pose()
	_refresh_status_label()


func _process_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	_reset_weapon_pose()
	if _player_ref != null and global_position.distance_to(_player_ref.global_position) <= _get_f("aggro_radius", 10.5):
		_state = State.CHASE


func _process_chase(delta: float) -> void:
	if _player_ref == null:
		_state = State.IDLE
		return
	var to_p: Vector3 = _player_ref.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	if dist > _get_f("aggro_radius", 10.5) * 1.45:
		_state = State.IDLE
		return
	if dist <= _get_f("attack_range", 2.3):
		_state = State.TELEGRAPH
		_state_timer = _get_f("telegraph_time", 0.65)
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir: Vector3 = to_p.normalized()
	var spd: float = _get_f("move_speed", 3.6)
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	_face_dir(dir, delta)
	_reset_weapon_pose()


func _process_telegraph(delta: float) -> void:
	_state_timer -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _player_ref != null:
		var to_p: Vector3 = _player_ref.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			_face_dir(to_p.normalized(), delta)
	var total: float = maxf(_get_f("telegraph_time", 0.65), 0.01)
	var _t: float = clampf(1.0 - _state_timer / total, 0.0, 1.0)
	if _state_timer <= 0.0:
		_state = State.ATTACK
		_state_timer = _get_f("active_time", 0.16)
		_hit_player_this_swing = false
		if _attack_hitbox != null:
			_attack_hitbox.monitoring = true


func _process_attack(delta: float) -> void:
	_state_timer -= delta
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	velocity.x = fwd.normalized().x * 2.2
	velocity.z = fwd.normalized().z * 2.2
	var total: float = maxf(_get_f("active_time", 0.16), 0.01)
	var _t: float = clampf(1.0 - _state_timer / total, 0.0, 1.0)

	if not _hit_player_this_swing and _attack_hitbox != null:
		for area: Area3D in _attack_hitbox.get_overlapping_areas():
			if area.is_in_group("player_hurtbox"):
				var pl: Node = area.get_parent()
				if pl != null and pl.has_method("receive_hit"):
					_hit_player_this_swing = true
					pl.call("receive_hit", _get_f("attack_damage", 22.0), get_display_name(), global_position, self, _get_f("attack_stamina_damage", 38.0))
					break

	if _state_timer <= 0.0:
		if _attack_hitbox != null:
			_attack_hitbox.monitoring = false
		_state = State.RECOVERY
		_state_timer = _get_f("recovery_time", 0.85)


func _process_recovery(delta: float) -> void:
	_state_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	_reset_weapon_pose()
	if _state_timer <= 0.0:
		_state = State.CHASE


func _process_staggered(delta: float) -> void:
	_state_timer -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _state_timer <= 0.0:
		is_staggered = false
		_state = State.CHASE


func _update_visuals(delta: float) -> void:
	if _status_label != null and _player_ref != null:
		var dist: float = global_position.distance_to(_player_ref.global_position)
		_status_label.visible = (current_hp < max_hp) or (dist <= 10.5)
	var body_mats: Array[StandardMaterial3D] = []
	if _armor_mat != null:
		body_mats.append(_armor_mat)
	if _accent_mat != null:
		body_mats.append(_accent_mat)
	if _rig != null and _rig.has_method("get_body_materials"):
		for m_v: Variant in _rig.call("get_body_materials"):
			if m_v is StandardMaterial3D:
				var sm: StandardMaterial3D = m_v as StandardMaterial3D
				if sm.has_meta("keep_emission") and bool(sm.get_meta("keep_emission")):
					continue
				if not body_mats.has(sm):
					body_mats.append(sm)

	var em_on: bool = false
	var em_col: Color = Color.BLACK
	var em_mul: float = 0.0
	if _hit_flash_timer > 0.0:
		em_on = true; em_col = Color(1.0, 0.72, 0.2); em_mul = 2.0
	elif _state == State.STAGGERED:
		em_on = true; em_col = Color(1.0, 0.86, 0.22); em_mul = 1.6
	elif _state == State.TELEGRAPH:
		em_on = true; em_col = Color(1.0, 0.28, 0.12); em_mul = 1.25

	for bm: StandardMaterial3D in body_mats:
		bm.emission_enabled = em_on
		bm.emission = em_col
		bm.emission_energy_multiplier = em_mul

	if _rig != null and _rig.has_method("update_pose"):
		var spd: float = Vector2(velocity.x, velocity.z).length()
		var move_spd: float = maxf(_get_f("move_speed", 3.6), 0.1)
		var st_tag: String = "locomotion"
		var atk_phase: String = ""
		var atk_prog: float = 0.0
		match _state:
			State.TELEGRAPH:
				st_tag = "telegraph"
				atk_prog = clampf(1.0 - _state_timer / maxf(_get_f("telegraph_time", 0.65), 0.01), 0.0, 1.0)
			State.ATTACK:
				st_tag = "attack"
				atk_phase = "active"
				atk_prog = clampf(1.0 - _state_timer / maxf(_get_f("active_time", 0.16), 0.01), 0.0, 1.0)
			State.RECOVERY:
				st_tag = "attack"
				atk_phase = "recovery"
				atk_prog = clampf(1.0 - _state_timer / maxf(_get_f("recovery_time", 0.85), 0.01), 0.0, 1.0)
			State.STAGGERED:
				st_tag = "staggered"
		_rig.call("update_pose", delta, {
			"speed_ratio": clampf(spd / move_spd, 0.0, 1.0),
			"local_vel": Vector2(0.0, clampf(spd / move_spd, 0.0, 1.0)),
			"is_grounded": is_on_floor(),
			"vel_y": velocity.y,
			"state": st_tag,
			"is_sprinting": false,
			"is_blocking": false,
			"is_two_handed": false,
			"using_shield": false,
			"using_left_weapon": false,
			"holding_bow": false,
			"attack_phase": atk_phase,
			"attack_progress": atk_prog,
			"attack_hand": "right",
			"attack_style": "sweep",
			"attack_swing_start": 108.0,
			"attack_swing_end": -95.0,
			"telegraph_duration": _get_f("telegraph_time", 0.65),
			"active_duration": _get_f("active_time", 0.16),
			"recovery_duration": _get_f("recovery_time", 0.85),
			"stagger_duration": parry_stagger_duration,
		})


func _refresh_status_label() -> void:
	if _status_label == null:
		return
	_status_label.text = "%s\nHP: %d / %d" % [get_display_name(), int(roundf(current_hp)), int(roundf(max_hp))]


func _reset_weapon_pose() -> void:
	if _weapon_pivot == null:
		return
	if _rig != null and _rig.has_method("configure_equipment_attachment") and bool(_rig.call("configure_equipment_attachment", "weapon_right", _weapon_pivot, {
		"is_bow": false,
		"is_two_handed": false,
		"is_blocking": false,
	})):
		return
	_weapon_pivot.position = Vector3.ZERO
	_weapon_pivot.rotation = Vector3(deg_to_rad(-104.0), 0.0, 0.0)


func _face_dir(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(turn_speed * delta, 0.0, 1.0))


func _get_f(prop: String, fallback: float) -> float:
	if enemy_data == null:
		return fallback
	var v: Variant = enemy_data.get(prop)
	return float(v) if (v is float or v is int) else fallback


func _setup_visuals() -> void:
	var a_col: Color = Color(0.24, 0.22, 0.25)
	var acc_col: Color = Color(0.64, 0.16, 0.14)
	if enemy_data != null:
		var v1: Variant = enemy_data.get("armor_color")
		if v1 is Color: a_col = v1 as Color
		var v2: Variant = enemy_data.get("accent_color")
		if v2 is Color: acc_col = v2 as Color

	_armor_mat = StandardMaterial3D.new(); _armor_mat.albedo_color = a_col; _armor_mat.metallic = 0.55; _armor_mat.roughness = 0.58
	_accent_mat = StandardMaterial3D.new(); _accent_mat.albedo_color = acc_col; _accent_mat.roughness = 0.72
	_blade_mat = StandardMaterial3D.new(); _blade_mat.albedo_color = Color(0.60, 0.58, 0.56); _blade_mat.metallic = 0.85; _blade_mat.roughness = 0.4
	VisualStyle.register_entity_material(_armor_mat, "armor")
	VisualStyle.register_entity_material(_accent_mat, "cloth")
	VisualStyle.register_entity_material(_blade_mat, "metal")

	var rig_config: Dictionary = {
		"archetype": "hollow",
		"scale": 1.08,
		"torso_mat": _armor_mat,
		"head_mat": _armor_mat,
		"shoulders_mat": _accent_mat,
		"legs_mat": _armor_mat,
		"accent_mat": _accent_mat,
	}
	if use_skeleton_rig:
		var skel_rig: Node3D = SkeletonCharacterRigScript.new()
		skel_rig.name = "CharacterRig"
		_visual_root.add_child(skel_rig)
		skel_rig.call("build", rig_config)
		if skel_rig.has_method("is_ready_and_valid") and bool(skel_rig.call("is_ready_and_valid")):
			_rig = skel_rig
		else:
			_visual_root.remove_child(skel_rig)
			skel_rig.queue_free()

	if _rig == null:
		_rig = ProceduralHumanoidRigScript.new()
		_rig.name = "CharacterRig"
		_visual_root.add_child(_rig)
		_rig.call("build", rig_config)

	_weapon_pivot = Node3D.new()
	_weapon_pivot.name = "WeaponPivot"
	var rh_sock: Node3D = _rig.call("get_right_hand_socket") as Node3D
	(rh_sock if rh_sock != null else _visual_root).add_child(_weapon_pivot)
	WeaponMeshFactoryScript.build_melee_sword(_weapon_pivot, "hollow", Vector3(0.11, 1.38, 0.16), _blade_mat, _accent_mat)
	_reset_weapon_pose()
