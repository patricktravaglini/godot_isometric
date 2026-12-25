class_name PlayerController
extends CharacterBody3D

enum State { LOCOMOTION, AIRBORNE, ROLL, ATTACK, USE_ITEM, BLOCKSTUN, PARRY, GUARD_BREAK, DEAD }

const PlayerVitalsScript = preload("res://scripts/player/components/player_vitals.gd")
const PlayerEquipmentScript = preload("res://scripts/player/components/player_equipment.gd")
const PlayerCombatScript = preload("res://scripts/player/components/player_combat.gd")
const PlayerVisualsScript = preload("res://scripts/player/components/player_visuals.gd")
const SoulDropScene = preload("res://scenes/world/soul_drop.tscn")

signal state_changed(state_name: String)
signal invulnerability_changed(active: bool)
signal blocking_changed(active: bool)
signal parrying_changed(active: bool)
signal stance_changed(is_two_handed: bool)
signal health_changed(current_hp: float, max_hp: float)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal flask_changed(charges: int, max_charges: int)
signal attack_started(move_name: String, category: String)
signal dodge_feedback(message: String, was_iframe_dodge: bool)
signal weapon_changed(weapon_name: String, weapon_type: String)
signal interact_prompt_changed(prompt_text: String)
signal quickslots_changed()
signal lock_target_changed(target_name: String)

@export var walk_speed: float = 4.8
@export var sprint_speed: float = 7.8
@export var block_move_speed: float = 2.7
@export var use_item_move_speed: float = 1.9
@export var acceleration: float = 34.0
@export var deceleration: float = 28.0
@export var air_control: float = 12.0
@export var turn_speed: float = 14.0
@export var jump_velocity: float = 8.4
@export var gravity: float = 23.0
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.12
@export var sprint_hold_threshold: float = 0.20
@export var post_roll_attack_window: float = 0.25
@export var combo_reset_window: float = 0.65
@export var input_buffer_window: float = 0.20
@export var use_item_duration: float = 0.68
@export var use_item_trigger_time: float = 0.30
@export var block_angle_dot: float = -0.15
@export var perfect_block_window: float = 0.18
@export var blockstun_duration: float = 0.22
@export var perfect_blockstun_duration: float = 0.10
@export var two_hand_block_damage_reduction: float = 0.65
@export var two_hand_stamina_multiplier: float = 1.15
@export var shield_guard_stamina_multiplier: float = 0.75
@export var two_hand_guard_stamina_multiplier: float = 1.20
@export var perfect_block_stamina_multiplier: float = 0.35
@export var guard_break_duration: float = 1.15
@export var parry_windup: float = 0.08
@export var parry_active_1h: float = 0.22
@export var parry_active_left_weapon: float = 0.18
@export var parry_active_2h: float = 0.14
@export var parry_recovery: float = 0.34
@export var parry_success_recovery: float = 0.12
@export var bonfire_interact_distance: float = 2.4
@export var respawn_position: Vector3 = Vector3(-3.0, 0.05, 3.2)
@export var death_duration: float = 1.55
@export var lock_on_range: float = 16.0

# Public proxies (kept for HUD, UI, and MCP watch compatibility).
var current_hp: float:
	get: return _vitals.current_hp if _vitals != null else 100.0
var max_hp: float:
	get: return _vitals.max_hp if _vitals != null else 100.0
var current_stamina: float:
	get: return _vitals.current_stamina if _vitals != null else 100.0
var max_stamina: float:
	get: return _vitals.max_stamina if _vitals != null else 100.0
var flask_charges: int:
	get: return _vitals.flask_charges if _vitals != null else 5
var max_flasks: int:
	get: return _vitals.max_flasks if _vitals != null else 5
var is_guard_broken: bool:
	get: return _vitals.is_guard_broken if _vitals != null else false
var current_roll_tier_name: String:
	get: return _equipment.get_roll_tier_name() if _equipment != null else "Medium Roll"

var is_invulnerable: bool = false
var is_blocking: bool = false
var is_parrying: bool = false
var is_two_handed: bool = false
var locked_target: Node3D = null

var _vitals
var _equipment
var _combat
var _visuals

var _state: State = State.LOCOMOTION
var _is_sprinting: bool = false
var _dodge_button_held: bool = false
var _dodge_hold_time: float = 0.0
var _roll_elapsed: float = 0.0
var _roll_dir: Vector3 = Vector3.FORWARD
var _active_roll_duration: float = 0.46
var _active_roll_speed: float = 9.8
var _active_iframe_start: float = 0.04
var _active_iframe_end: float = 0.33
var _active_roll_label: String = "Medium Roll"
var _post_roll_timer: float = 0.0
var _block_elapsed: float = 0.0
var _blockstun_timer: float = 0.0
var _blockstun_dir: Vector3 = Vector3.ZERO
var _parry_elapsed: float = 0.0
var _parry_succeeded: bool = false
var _parry_success_timer: float = 0.0
var _guard_break_timer: float = 0.0
var _guard_break_dir: Vector3 = Vector3.ZERO
var _use_item_elapsed: float = 0.0
var _use_item_applied: bool = false
var _active_use_item_id: String = "flask"
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _buffered_action: StringName = &""
var _buffered_action_timer: float = 0.0
var _ui_close_cooldown: float = 0.0
var _last_interact_prompt: String = ""

var _damage_flash_timer: float = 0.0
var _iframe_flash_timer: float = 0.0
var _block_flash_timer: float = 0.0
var _perfect_block_flash_timer: float = 0.0
var _parry_flash_timer: float = 0.0
var _heal_flash_timer: float = 0.0
var _soul_recover_timer: float = 0.0
var _soul_recover_duration: float = 0.80
var _death_elapsed: float = 0.0
var _attack_seq_id: int = 0
var _lock_switch_armed: bool = true
var _lock_switch_cooldown: float = 0.0

var _weapon_hitbox: Area3D
var _weapon_hitbox_shape: CollisionShape3D
var _hurtbox: Area3D


func _ready() -> void:
	add_to_group("player")
	_setup_components()
	_setup_nodes()
	_visuals.setup(self)
	_refresh_equipment_visuals()

	GameState.ui_lock_changed.connect(_on_ui_lock_changed)
	GameState.equipment_changed.connect(_on_equipment_changed)
	GameState.bonfire_rested.connect(_on_bonfire_rested)

	_update_state_label()
	_vitals.emit_all()
	blocking_changed.emit(is_blocking)
	parrying_changed.emit(is_parrying)
	stance_changed.emit(is_two_handed)
	var w = _equipment.get_active_weapon()
	if w != null:
		weapon_changed.emit(str(w.weapon_name), str(w.weapon_type))
	quickslots_changed.emit()


func _setup_components() -> void:
	_vitals = PlayerVitalsScript.new()
	_vitals.name = "PlayerVitals"
	add_child(_vitals)
	_vitals.health_changed.connect(func(c: float, m: float) -> void: health_changed.emit(c, m))
	_vitals.stamina_changed.connect(func(c: float, m: float) -> void: stamina_changed.emit(c, m))
	_vitals.flask_changed.connect(func(c: int, m: int) -> void: flask_changed.emit(c, m))

	_equipment = PlayerEquipmentScript.new()
	_equipment.name = "PlayerEquipment"
	add_child(_equipment)
	_equipment.quickslots_changed.connect(func() -> void: quickslots_changed.emit())
	_equipment.weapon_changed.connect(func(n: String, t: String) -> void: weapon_changed.emit(n, t))

	_combat = PlayerCombatScript.new()
	_combat.name = "PlayerCombat"
	add_child(_combat)

	_visuals = PlayerVisualsScript.new()
	_visuals.name = "PlayerVisuals"
	add_child(_visuals)


func _setup_nodes() -> void:
	_weapon_hitbox = get_node_or_null("WeaponHitbox") as Area3D
	if _weapon_hitbox != null:
		_weapon_hitbox.monitoring = false
		_weapon_hitbox.monitorable = false
		_weapon_hitbox_shape = _weapon_hitbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_weapon_hitbox.area_entered.connect(_on_weapon_hitbox_area_entered)

	_hurtbox = get_node_or_null("Hurtbox") as Area3D
	if _hurtbox != null:
		_hurtbox.add_to_group("player_hurtbox")


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_update_lock_on()

	if GameState.is_ui_open or _ui_close_cooldown > 0.0:
		_is_sprinting = false
		_dodge_button_held = false
		_set_blocking(false)
		_set_parrying(false)
		_update_interactable_prompt()
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
		_vitals.update_stamina(delta, false, false, false)
		move_and_slide()
		_update_character_animation(delta)
		_update_visual_feedback()
		return

	if _state == State.DEAD:
		_process_death(delta)
		move_and_slide()
		_update_character_animation(delta)
		_update_visual_feedback()
		return

	_update_interactable_prompt()
	_gather_inputs(delta)
	_update_state(delta)
	var pause_regen: bool = (_state == State.ATTACK or _state == State.ROLL or _state == State.PARRY)
	if _vitals.update_stamina(delta, _state == State.LOCOMOTION and _is_sprinting, pause_regen, is_blocking):
		_is_sprinting = false
		_update_state_label()
	move_and_slide()
	_update_character_animation(delta)
	_update_visual_feedback()


func _on_ui_lock_changed(locked: bool) -> void:
	if not locked:
		_ui_close_cooldown = 0.18
	_update_interactable_prompt()


func _on_equipment_changed() -> void:
	_refresh_equipment_visuals()
	var w = _equipment.get_active_weapon()
	weapon_changed.emit(str(w.weapon_name) if w != null else "Mano Vuota", str(w.weapon_type) if w != null else "—")
	quickslots_changed.emit()


func _on_bonfire_rested() -> void:
	_vitals.restore_all()
	_clear_lock_on()
	_heal_flash_timer = 0.45
	dodge_feedback.emit("Falò: HP, Stamina e Fiaschette ricaricate!", true)


func get_equipment():
	return _equipment


func get_vitals():
	return _vitals


func add_max_flask_charge(amount: int = 1) -> void:
	_vitals.add_max_flask_charge(amount)
	_heal_flash_timer = 0.45
	dodge_feedback.emit("Fiaschetta potenziata! (Max %d cariche)" % _vitals.max_flasks, true)


func increase_max_hp(amount: float) -> void:
	GameState.add_bonus_max_hp(amount)
	_heal_flash_timer = 0.45
	dodge_feedback.emit("Vitalità aumentata! (Max %d HP)" % int(roundf(_vitals.max_hp)), true)


func heal_full() -> void:
	_vitals.heal_full()
	_heal_flash_timer = 0.45
	dodge_feedback.emit("HP completamente ripristinati!", true)


func on_souls_recovered(amount: int) -> void:
	_soul_recover_timer = _soul_recover_duration
	if _visuals != null and _visuals.has_method("play_soul_recovery_vfx"):
		_visuals.call("play_soul_recovery_vfx")
	dodge_feedback.emit("ANIME RECUPERATE! (+%d)" % amount, true)


func on_enemy_souls_absorbed(amount: int) -> void:
	_soul_recover_timer = 0.45
	dodge_feedback.emit("+%d Anime assorbite!" % amount, true)


func receive_hit(damage: float, source_name: String, source_position: Vector3 = Vector3.ZERO, attacker: Node = null, stamina_damage: float = -1.0) -> void:
	if _state == State.DEAD:
		return
	if is_parrying and _check_front_arc(source_position):
		_parry_succeeded = true
		_parry_success_timer = 0.0
		_parry_flash_timer = 0.35
		if _visuals != null and _visuals.has_method("play_parry_vfx"):
			_visuals.call("play_parry_vfx")
		if attacker != null and attacker.has_method("on_parried"):
			attacker.call("on_parried")
		dodge_feedback.emit("PARRY RIUSCITO! " + source_name + " stordito!", true)
		return

	if is_invulnerable:
		_iframe_flash_timer = 0.25
		dodge_feedback.emit("SCHIVATO (I-FRAMES)! " + source_name, true)
		return

	if is_blocking:
		var away_dir: Vector3 = -_get_forward_dir()
		if source_position != Vector3.ZERO:
			var to_s: Vector3 = source_position - global_position
			to_s.y = 0.0
			if to_s.length_squared() > 0.001:
				away_dir = -to_s.normalized()

		if _check_front_arc(source_position):
			var using_shield: bool = _is_using_shield()
			var is_perfect: bool = _block_elapsed <= perfect_block_window
			var reduction: float = float(_equipment.get_active_shield_block_reduction()) if using_shield else two_hand_block_damage_reduction
			var residual_raw: float = damage * (1.0 - clampf(reduction, 0.0, 1.0))
			if residual_raw > 0.0:
				_vitals.apply_damage(residual_raw, _equipment.get_total_defense())

			var base_stam: float = stamina_damage if stamina_damage >= 0.0 else damage * 2.2
			var stance_mult: float = shield_guard_stamina_multiplier if using_shield else two_hand_guard_stamina_multiplier
			var timing_mult: float = perfect_block_stamina_multiplier if is_perfect else 1.0
			var stam_cost: float = base_stam * stance_mult * timing_mult
			if _vitals.consume_stamina(stam_cost):
				_set_blocking(false)
				_vitals.is_guard_broken = true
				_guard_break_dir = away_dir
				_guard_break_timer = guard_break_duration
				_damage_flash_timer = 0.30
				_set_state(State.GUARD_BREAK)
				dodge_feedback.emit("GUARDIA SPEZZATA! (-%d Stamina) %s" % [int(roundf(stam_cost)), source_name], false)
			else:
				_blockstun_dir = away_dir
				_blockstun_timer = perfect_blockstun_duration if is_perfect else blockstun_duration
				_set_state(State.BLOCKSTUN)
				if _visuals != null and _visuals.has_method("play_block_vfx"):
					_visuals.call("play_block_vfx", is_perfect)
				if is_perfect:
					_perfect_block_flash_timer = 0.26
					dodge_feedback.emit("PARATA PERFETTA! (-%d Stamina) %s" % [int(roundf(stam_cost)), source_name], true)
				else:
					_block_flash_timer = 0.22
					dodge_feedback.emit("PARATO! (-%d Stamina) %s" % [int(roundf(stam_cost)), source_name], true)

			if _vitals.current_hp <= 0.0:
				_begin_death()
			return
		_apply_hit_damage(damage, true, "COLPITO ALLE SPALLE! (-%d HP)")
		return

	_apply_hit_damage(damage, false, "COLPITO da %s (-%%d HP)" % source_name)


func _apply_hit_damage(raw_damage: float, ignore_armor: bool, fmt: String) -> void:
	_damage_flash_timer = 0.22
	var actual: float = _vitals.apply_damage(raw_damage, _equipment.get_total_defense(), ignore_armor)
	dodge_feedback.emit(fmt % int(roundf(actual)), false)
	if _vitals.current_hp <= 0.0:
		_begin_death()


func _begin_death() -> void:
	if _state == State.DEAD:
		return
	var death_pos: Vector3 = global_position
	for old_drop: Node in get_tree().get_nodes_in_group("soul_drop"):
		old_drop.remove_from_group("soul_drop")
		old_drop.queue_free()

	var lost: int = GameState.drop_souls_at(death_pos)
	if lost > 0 and get_parent() != null:
		var drop: Node3D = SoulDropScene.instantiate() as Node3D
		get_parent().add_child(drop)
		drop.global_position = Vector3(death_pos.x, maxf(0.05, death_pos.y), death_pos.z)
		drop.set("souls_amount", lost)
		if drop.has_method("refresh_label"):
			drop.call("refresh_label")

	_death_elapsed = 0.0
	_is_sprinting = false
	_dodge_button_held = false
	_dodge_hold_time = 0.0
	_buffered_action = &""
	_buffered_action_timer = 0.0
	_combat.current_attack = null
	_combat.combo_index = 0
	_combat.left_combo_index = 0
	_set_hitbox_active(false)
	_set_blocking(false)
	_set_parrying(false)
	_set_invulnerable(false)
	_clear_lock_on()
	_set_state(State.DEAD)
	if lost > 0:
		dodge_feedback.emit("SEI MORTO — %d Anime lasciate sul punto di morte" % lost, false)
	else:
		dodge_feedback.emit("SEI MORTO — Respawn al Falò (Anime precedenti perse)", false)


func _process_death(delta: float) -> void:
	_death_elapsed += delta
	velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
	if _death_elapsed >= death_duration:
		_complete_respawn_at_bonfire()


func _complete_respawn_at_bonfire() -> void:
	global_position = respawn_position
	velocity = Vector3.ZERO
	_vitals.restore_all()
	_death_elapsed = 0.0
	if _visuals.visual_root != null:
		_visuals.visual_root.rotation = Vector3.ZERO
	_reset_weapon_poses()
	_set_state(State.LOCOMOTION)
	GameState.trigger_bonfire_rest()


func _check_front_arc(source_position: Vector3) -> bool:
	if source_position == Vector3.ZERO:
		return true
	var to_source: Vector3 = source_position - global_position
	to_source.y = 0.0
	return true if to_source.length_squared() < 0.001 else (_get_forward_dir().dot(to_source.normalized()) >= block_angle_dot)


func _is_holding_bow() -> bool:
	var w = _equipment.get_active_weapon()
	return w != null and bool(w.is_bow)


func _is_using_shield() -> bool:
	return (not _is_holding_bow()) and (not is_two_handed) and _equipment.has_shield_equipped()


func _is_using_left_weapon() -> bool:
	return (not _is_holding_bow()) and (not is_two_handed) and _equipment.has_left_weapon_equipped()


func get_state_display_name() -> String:
	match _state:
		State.LOCOMOTION:
			if is_blocking:
				return "Parata (Scudo)" if _is_using_shield() else "Parata (Arma)"
			if _is_sprinting:
				return "Scatto (Sprint)"
			if Vector2(velocity.x, velocity.z).length() > 0.35:
				return "Corsa"
			return "In attesa (Idle)"
		State.AIRBORNE: return "In aria (Salto)"
		State.ROLL: return ("%s (I-FRAMES)" % _active_roll_label) if is_invulnerable else ("%s (Recupero)" % _active_roll_label)
		State.ATTACK: return ("Attacco: " + _combat.current_attack.move_name) if _combat.current_attack != null else "Attacco"
		State.USE_ITEM: return "Uso Fiaschetta..." if _active_use_item_id == "flask" else "Uso Oggetto..."
		State.BLOCKSTUN: return "Parata (Rinculo)"
		State.PARRY: return "Parry (ATTIVO)" if is_parrying else "Parry (Recupero)"
		State.GUARD_BREAK: return "Guardia Spezzata!"
		State.DEAD: return "Sei Morto"
	return "Sconosciuto"


func _update_timers(delta: float) -> void:
	_coyote_timer = coyote_time if is_on_floor() else maxf(0.0, _coyote_timer - delta)
	_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if _buffered_action_timer > 0.0:
		_buffered_action_timer = maxf(0.0, _buffered_action_timer - delta)
		if _buffered_action_timer <= 0.0:
			_buffered_action = &""
	_post_roll_timer = maxf(0.0, _post_roll_timer - delta)
	if _combat.combo_reset_timer > 0.0 and _state != State.ATTACK:
		_combat.combo_reset_timer = maxf(0.0, _combat.combo_reset_timer - delta)
		if _combat.combo_reset_timer <= 0.0:
			_combat.combo_index = 0
			_combat.left_combo_index = 0
	_ui_close_cooldown = maxf(0.0, _ui_close_cooldown - delta)
	_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)
	_iframe_flash_timer = maxf(0.0, _iframe_flash_timer - delta)
	_block_flash_timer = maxf(0.0, _block_flash_timer - delta)
	_perfect_block_flash_timer = maxf(0.0, _perfect_block_flash_timer - delta)
	_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
	_heal_flash_timer = maxf(0.0, _heal_flash_timer - delta)
	_soul_recover_timer = maxf(0.0, _soul_recover_timer - delta)
	_lock_switch_cooldown = maxf(0.0, _lock_switch_cooldown - delta)


func _gather_inputs(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_inventory") and _state == State.LOCOMOTION:
		var inv_ui: Node = get_tree().get_first_node_in_group("inventory_ui")
		if inv_ui != null and inv_ui.has_method("open_inventory"):
			inv_ui.call("open_inventory")
			return

	if Input.is_action_just_pressed("lock_on"):
		_toggle_lock_on()

	if _state == State.LOCOMOTION:
		if Input.is_action_just_pressed("slot_right"):
			var nw = _equipment.cycle_right_hand()
			_combat.combo_index = 0
			_refresh_equipment_visuals()
			dodge_feedback.emit("Mano DX: " + (str(nw.weapon_name) if nw != null else "Mano Vuota"), true)
		elif Input.is_action_just_pressed("slot_left"):
			var lname: String = _equipment.cycle_left_hand()
			_combat.left_combo_index = 0
			_refresh_equipment_visuals()
			dodge_feedback.emit("Mano SX: " + lname, true)
		elif Input.is_action_just_pressed("slot_down"):
			var cid: String = _equipment.cycle_consumable()
			var clabel: String = "Fiaschetta" if cid == "flask" else ("Bomba Incendiaria" if cid == "firebomb" else ("Muschio del Vigore" if cid == "green_blossom" else "Vuoto"))
			dodge_feedback.emit("Oggetto: " + clabel, true)
		elif Input.is_action_just_pressed("slot_up"):
			dodge_feedback.emit("Slot Su riservato alle magie future", false)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	if Input.is_action_just_pressed("attack_light"):
		_buffer_action(&"attack_light")
	elif Input.is_action_just_pressed("attack_heavy"):
		_buffer_action(&"attack_heavy")
	elif Input.is_action_just_pressed("block") and _is_using_left_weapon():
		_buffer_action(&"attack_left_light")
	elif Input.is_action_just_pressed("parry"):
		_buffer_action(&"parry")
	elif Input.is_action_just_pressed("use_item"):
		_buffer_action(&"use_item")

	if Input.is_action_just_pressed("interact") and _state == State.LOCOMOTION and _has_any_interactable_in_range():
		_try_trigger_interact()
	elif Input.is_action_just_pressed("toggle_two_hand"):
		if _state == State.LOCOMOTION:
			_toggle_two_handed()
		else:
			_buffer_action(&"toggle_two_hand")

	if Input.is_action_just_pressed("dodge_sprint"):
		_dodge_button_held = true
		_dodge_hold_time = 0.0
	if Input.is_action_pressed("dodge_sprint") and _dodge_button_held:
		_dodge_hold_time += delta
	if Input.is_action_just_released("dodge_sprint"):
		var held: float = _dodge_hold_time
		_dodge_button_held = false
		_dodge_hold_time = 0.0
		if held < sprint_hold_threshold:
			if (_state == State.LOCOMOTION or _state == State.BLOCKSTUN) and is_on_floor():
				_set_blocking(false)
				_start_roll()
			else:
				_buffer_action(&"roll")


func _buffer_action(action_name: StringName) -> void:
	_buffered_action = action_name
	_buffered_action_timer = input_buffer_window


func _consume_buffered_action() -> StringName:
	var a: StringName = _buffered_action
	_buffered_action = &""
	_buffered_action_timer = 0.0
	return a


func _update_state(delta: float) -> void:
	match _state:
		State.LOCOMOTION: _process_locomotion(delta)
		State.AIRBORNE: _process_airborne(delta)
		State.ROLL: _process_roll(delta)
		State.ATTACK: _process_attack(delta)
		State.USE_ITEM: _process_use_item(delta)
		State.BLOCKSTUN: _process_blockstun(delta)
		State.PARRY: _process_parry(delta)
		State.GUARD_BREAK: _process_guard_break(delta)


func _process_locomotion(delta: float) -> void:
	var prev_sprinting: bool = _is_sprinting
	var move_dir: Vector3 = _get_camera_relative_move_dir()

	if _buffered_action == &"roll" and is_on_floor():
		_consume_buffered_action()
		_set_blocking(false)
		_start_roll()
		return
	if _buffered_action == &"parry" and is_on_floor():
		_consume_buffered_action()
		_start_parry()
		return
	if _buffered_action == &"toggle_two_hand":
		_consume_buffered_action()
		_toggle_two_handed()
	if _buffered_action == &"use_item" and is_on_floor():
		_consume_buffered_action()
		_set_blocking(false)
		_try_start_use_item()
		return
	if _buffered_action == &"attack_left_light" and is_on_floor():
		_consume_buffered_action()
		_set_blocking(false)
		_try_start_left_attack()
		return
	if _buffered_action == &"attack_light" or _buffered_action == &"attack_heavy":
		var a: StringName = _consume_buffered_action()
		_set_blocking(false)
		_try_start_attack(a)
		return
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		_set_blocking(false)
		_start_jump()
		return

	var want_block: bool = Input.is_action_pressed("block") and is_on_floor() and (not _is_holding_bow()) and (not _is_using_left_weapon())
	_set_blocking(want_block)
	if is_blocking:
		_block_elapsed += delta

	var overloaded: bool = not bool(_equipment.get_roll_profile()["can_roll"])
	_is_sprinting = (not is_blocking) and (not overloaded) and (not _vitals.sprint_exhausted) and _vitals.current_stamina > 0.0 and _dodge_button_held and _dodge_hold_time >= sprint_hold_threshold and move_dir.length_squared() > 0.01
	var base_walk: float = (walk_speed * 0.55) if overloaded else walk_speed
	var target_speed: float = block_move_speed if is_blocking else (sprint_speed if _is_sprinting else base_walk)
	var rate: float = acceleration if move_dir.length_squared() > 0.01 else deceleration
	velocity.x = move_toward(velocity.x, move_dir.x * target_speed, rate * delta)
	velocity.z = move_toward(velocity.z, move_dir.z * target_speed, rate * delta)

	if locked_target != null and is_instance_valid(locked_target) and not _is_sprinting:
		var to_lock: Vector3 = locked_target.global_position - global_position
		to_lock.y = 0.0
		if to_lock.length_squared() > 0.01:
			_face_direction(to_lock.normalized(), delta, turn_speed)
	elif move_dir.length_squared() > 0.01:
		_face_direction(move_dir, delta, turn_speed * (0.65 if is_blocking else 1.0))

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.1
	else:
		_set_blocking(false)
		velocity.y -= gravity * delta
		_set_state(State.AIRBORNE)
		return

	if prev_sprinting != _is_sprinting:
		_update_state_label()


func _process_airborne(delta: float) -> void:
	var move_dir: Vector3 = _get_camera_relative_move_dir()
	var max_air: float = sprint_speed if _is_sprinting else walk_speed
	velocity.x = move_toward(velocity.x, move_dir.x * max_air, air_control * delta)
	velocity.z = move_toward(velocity.z, move_dir.z * max_air, air_control * delta)
	if move_dir.length_squared() > 0.01:
		_face_direction(move_dir, delta, turn_speed * 0.5)
	if _buffered_action == &"attack_light" or _buffered_action == &"attack_heavy":
		_try_start_attack(_consume_buffered_action())
		return
	velocity.y -= gravity * delta
	if is_on_floor() and velocity.y <= 0.0:
		_set_state(State.LOCOMOTION)


func _start_jump() -> void:
	_jump_buffer_timer = 0.0
	_coyote_timer = 0.0
	velocity.y = jump_velocity
	_set_state(State.AIRBORNE)


func _start_roll() -> bool:
	var prof: Dictionary = _equipment.get_roll_profile()
	if not bool(prof["can_roll"]):
		dodge_feedback.emit("Sovraccarico! Impossibile fare Roll", false)
		return false
	if _vitals.current_stamina <= 0.0:
		dodge_feedback.emit("Stamina esaurita!", false)
		return false
	_vitals.consume_stamina(float(prof["stamina_cost"]))
	_active_roll_duration = float(prof["duration"])
	_active_roll_speed = float(prof["speed"])
	_active_iframe_start = float(prof["iframe_start"])
	_active_iframe_end = float(prof["iframe_end"])
	_active_roll_label = str(prof["label"])
	var move_dir: Vector3 = _get_camera_relative_move_dir()
	_roll_dir = move_dir.normalized() if move_dir.length_squared() > 0.01 else _get_forward_dir()
	_set_facing_immediate(_roll_dir)
	_is_sprinting = false
	_roll_elapsed = 0.0
	_post_roll_timer = 0.0
	_set_hitbox_active(false)
	_set_invulnerable(false)
	_set_state(State.ROLL)
	return true


func _process_roll(delta: float) -> void:
	_roll_elapsed += delta
	var t: float = clampf(_roll_elapsed / maxf(_active_roll_duration, 0.01), 0.0, 1.0)
	_set_invulnerable(_roll_elapsed >= _active_iframe_start and _roll_elapsed <= _active_iframe_end)
	var sf: float = lerpf(1.15, 0.25, t * t)
	velocity.x = _roll_dir.x * _active_roll_speed * sf
	velocity.z = _roll_dir.z * _active_roll_speed * sf
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta

	if _roll_elapsed >= _active_roll_duration * 0.78 and _buffered_action != &"":
		if _buffered_action == &"attack_light" or _buffered_action == &"attack_heavy":
			var a: StringName = _consume_buffered_action()
			if _vitals.current_stamina > 0.0:
				_end_roll()
				if _try_start_attack(a, true):
					return
			else:
				dodge_feedback.emit("Stamina esaurita!", false)
		elif _buffered_action == &"attack_left_light":
			_consume_buffered_action()
			if _vitals.current_stamina > 0.0 and _is_using_left_weapon():
				_end_roll()
				if _try_start_left_attack():
					return
		elif _buffered_action == &"use_item":
			_consume_buffered_action()
			if _can_use_active_consumable():
				_end_roll()
				if _try_start_use_item():
					return
		elif _buffered_action == &"parry":
			_consume_buffered_action()
			if not _is_holding_bow():
				_end_roll()
				if _start_parry():
					return
			else:
				dodge_feedback.emit("Non puoi fare Parry con l'arco!", false)

	if _roll_elapsed >= _active_roll_duration:
		_end_roll()
		_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)


func _end_roll() -> void:
	_set_invulnerable(false)
	_post_roll_timer = post_roll_attack_window


func _can_use_active_consumable() -> bool:
	var cid: String = _equipment.get_active_consumable_id()
	if cid == "flask":
		return _vitals.flask_charges > 0
	return GameState.get_item_count(cid) > 0 if (cid == "firebomb" or cid == "green_blossom") else false


func _try_start_use_item() -> bool:
	var cid: String = _equipment.get_active_consumable_id()
	if cid.is_empty():
		dodge_feedback.emit("Nessun oggetto nello slot rapido!", false)
		return false
	if not _can_use_active_consumable():
		dodge_feedback.emit("Oggetto esaurito!", false)
		return false
	_active_use_item_id = cid
	_is_sprinting = false
	_use_item_elapsed = 0.0
	_use_item_applied = false
	_set_state(State.USE_ITEM)
	return true


func _process_use_item(delta: float) -> void:
	_use_item_elapsed += delta
	var move_dir: Vector3 = _get_camera_relative_move_dir()
	velocity.x = move_toward(velocity.x, move_dir.x * use_item_move_speed, deceleration * delta)
	velocity.z = move_toward(velocity.z, move_dir.z * use_item_move_speed, deceleration * delta)
	if locked_target != null and is_instance_valid(locked_target):
		var to_l: Vector3 = locked_target.global_position - global_position
		to_l.y = 0.0
		if to_l.length_squared() > 0.01:
			_face_direction(to_l.normalized(), delta, turn_speed * 0.6)
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta

	if (not _use_item_applied) and _use_item_elapsed >= use_item_trigger_time:
		_use_item_applied = true
		if _active_use_item_id == "flask":
			var healed: int = _vitals.use_flask_charge()
			_heal_flash_timer = 0.36
			dodge_feedback.emit("Fiaschetta usata! (+%d HP, rimaste %d)" % [healed, _vitals.flask_charges], true)
		elif _active_use_item_id == "firebomb" and GameState.consume_item("firebomb", 1):
			var aim: Vector3 = _get_aim_direction()
			_set_facing_immediate(aim)
			_combat.spawn_firebomb(self, aim, locked_target)
			dodge_feedback.emit("Bomba Incendiaria lanciata! (rimaste %d)" % GameState.get_item_count("firebomb"), true)
		elif _active_use_item_id == "green_blossom" and GameState.consume_item("green_blossom", 1):
			_vitals.current_stamina = _vitals.max_stamina
			_vitals.sprint_exhausted = false
			_vitals.emit_all()
			_heal_flash_timer = 0.36
			dodge_feedback.emit("Muschio del Vigore usato! (Stamina al massimo, rimasti %d)" % GameState.get_item_count("green_blossom"), true)
		quickslots_changed.emit()

	if _use_item_elapsed >= use_item_duration:
		_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)


func _process_blockstun(delta: float) -> void:
	_blockstun_timer = maxf(0.0, _blockstun_timer - delta)
	var push: float = 3.2 * clampf(_blockstun_timer / maxf(blockstun_duration, 0.01), 0.0, 1.0)
	velocity.x = _blockstun_dir.x * push
	velocity.z = _blockstun_dir.z * push
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
	if _blockstun_timer <= 0.0:
		_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)
		if not Input.is_action_pressed("block"):
			_set_blocking(false)


func _start_parry() -> bool:
	if _is_holding_bow():
		dodge_feedback.emit("Non puoi fare Parry con l'arco!", false)
		return false
	_set_blocking(false)
	_is_sprinting = false
	_parry_elapsed = 0.0
	_parry_succeeded = false
	_parry_success_timer = 0.0
	_set_parrying(false)
	_set_state(State.PARRY)
	return true


func _process_parry(delta: float) -> void:
	_parry_elapsed += delta
	velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta

	var use_sh: bool = _is_using_shield()
	var use_lw: bool = _is_using_left_weapon()
	var active_dur: float = parry_active_1h if use_sh else (parry_active_left_weapon if use_lw else parry_active_2h)
	var active_end: float = parry_windup + active_dur
	var total_dur: float = active_end + parry_recovery
	_set_parrying(_parry_elapsed >= parry_windup and _parry_elapsed < active_end and (not _parry_succeeded))

	if _parry_succeeded:
		_parry_success_timer += delta
		if _parry_success_timer >= parry_success_recovery:
			_end_parry()
			return
	if _parry_elapsed >= total_dur:
		_end_parry()


func _end_parry() -> void:
	_set_parrying(false)
	_reset_weapon_poses()
	_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)


func _process_guard_break(delta: float) -> void:
	_guard_break_timer = maxf(0.0, _guard_break_timer - delta)
	var ratio: float = clampf(_guard_break_timer / maxf(guard_break_duration, 0.01), 0.0, 1.0)
	velocity.x = _guard_break_dir.x * (4.2 * ratio)
	velocity.z = _guard_break_dir.z * (4.2 * ratio)
	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
	if _guard_break_timer <= 0.0:
		_vitals.is_guard_broken = false
		_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)


func _toggle_two_handed() -> void:
	if _is_holding_bow():
		dodge_feedback.emit("L'arco si impugna sempre a due mani", false)
		return
	is_two_handed = not is_two_handed
	_reset_weapon_poses()
	stance_changed.emit(is_two_handed)
	quickslots_changed.emit()
	dodge_feedback.emit(
		"Impugnatura: Due Mani (+35% Danno)" if is_two_handed else "Impugnatura: Una Mano",
		true
	)
	_update_state_label()


func _try_start_attack(action_name: StringName, from_roll_cancel: bool = false) -> bool:
	var w = _equipment.get_active_weapon()
	if w == null:
		return false
	var was_air: bool = (_state == State.AIRBORNE) or (not is_on_floor())
	var was_roll: bool = from_roll_cancel or _post_roll_timer > 0.0
	var chosen = _combat.resolve_attack(w, action_name, was_air, was_roll, _is_sprinting)
	if chosen == null:
		return false
	if _vitals.current_stamina <= 0.0:
		dodge_feedback.emit("Stamina esaurita!", false)
		return false
	var stam_mult: float = two_hand_stamina_multiplier if (is_two_handed and not bool(w.is_bow)) else 1.0
	_vitals.consume_stamina(chosen.stamina_cost * stam_mult)
	return _launch_attack(chosen, "right")


func _try_start_left_attack() -> bool:
	if not _is_using_left_weapon():
		return false
	var lw = _equipment.get_active_left_weapon()
	var chosen = _combat.resolve_left_light_attack(lw)
	if chosen == null:
		return false
	if _vitals.current_stamina <= 0.0:
		dodge_feedback.emit("Stamina esaurita!", false)
		return false
	_vitals.consume_stamina(chosen.stamina_cost)
	return _launch_attack(chosen, "left")


func _launch_attack(chosen, hand: String) -> bool:
	var aim_dir: Vector3 = _get_aim_direction()
	_set_facing_immediate(aim_dir)
	_attack_seq_id += 1
	_combat.begin_attack(chosen, aim_dir, hand)
	_post_roll_timer = 0.0
	_is_sprinting = false
	if not bool(chosen.is_ranged):
		_configure_weapon_hitbox(chosen)
	_set_hitbox_active(false)
	_set_state(State.ATTACK)
	attack_started.emit(chosen.move_name, chosen.move_category)
	return true


func _process_attack(delta: float) -> void:
	var atk = _combat.current_attack
	if atk == null:
		_set_state(State.LOCOMOTION)
		return
	_combat.attack_elapsed += delta
	var w_end: float = atk.windup_time
	var a_end: float = w_end + atk.active_time
	var total: float = a_end + atk.recovery_time
	if _combat.attack_elapsed < w_end:
		_set_hitbox_active(false)
		velocity.x = move_toward(velocity.x, 0.0, deceleration * 0.7 * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * 0.7 * delta)
	elif _combat.attack_elapsed < a_end:
		var at: float = clampf((_combat.attack_elapsed - w_end) / maxf(atk.active_time, 0.001), 0.0, 1.0)
		if bool(atk.is_ranged):
			if not _combat.projectile_fired:
				_combat.projectile_fired = true
				var release_dir: Vector3 = _get_aim_direction()
				_combat.attack_dir = release_dir
				_set_facing_immediate(release_dir)
				var w = _equipment.get_active_weapon()
				var dmg: float = _combat.compute_damage(w, is_two_handed)
				_combat.spawn_arrow(self, release_dir, locked_target, dmg, atk.move_name, atk.move_category)
		else:
			_set_hitbox_active(true)
			_check_overlapping_hitboxes()
		var lunge: float = atk.lunge_speed * lerpf(1.0, 0.25, at)
		velocity.x = _combat.attack_dir.x * lunge
		velocity.z = _combat.attack_dir.z * lunge
	else:
		_set_hitbox_active(false)
		var rt: float = clampf((_combat.attack_elapsed - a_end) / maxf(atk.recovery_time, 0.001), 0.0, 1.0)
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
		if rt >= 0.35 and _buffered_action != &"" and _try_cancel_attack_recovery():
			return

	velocity.y = -0.1 if is_on_floor() else velocity.y - gravity * delta
	if _combat.attack_elapsed >= total:
		_set_hitbox_active(false)
		_reset_weapon_poses()
		_combat.current_attack = null
		_combat.combo_reset_timer = combo_reset_window
		_set_state(State.LOCOMOTION if is_on_floor() else State.AIRBORNE)


func _try_cancel_attack_recovery() -> bool:
	var next_a: StringName = _consume_buffered_action()
	var can_cancel: bool = false
	if next_a == &"roll":
		can_cancel = _vitals.current_stamina > 0.0 and bool(_equipment.get_roll_profile()["can_roll"])
	elif next_a == &"attack_light" or next_a == &"attack_heavy":
		can_cancel = _vitals.current_stamina > 0.0
	elif next_a == &"attack_left_light":
		can_cancel = _vitals.current_stamina > 0.0 and _is_using_left_weapon()
	elif next_a == &"use_item":
		can_cancel = _can_use_active_consumable()
	elif next_a == &"parry":
		can_cancel = not _is_holding_bow()

	if not can_cancel:
		if next_a == &"parry":
			dodge_feedback.emit("Non puoi fare Parry con l'arco!", false)
		elif next_a in [&"roll", &"attack_light", &"attack_heavy", &"attack_left_light"]:
			dodge_feedback.emit("Stamina esaurita!", false)
		return false

	_reset_weapon_poses()
	_combat.combo_reset_timer = combo_reset_window
	if next_a == &"roll":
		_combat.current_attack = null
		return _start_roll()
	if next_a == &"attack_light" or next_a == &"attack_heavy":
		return _try_start_attack(next_a)
	if next_a == &"attack_left_light":
		return _try_start_left_attack()
	if next_a == &"use_item":
		_combat.current_attack = null
		return _try_start_use_item()
	if next_a == &"parry":
		_combat.current_attack = null
		return _start_parry()
	return false


func _configure_weapon_hitbox(atk) -> void:
	if _weapon_hitbox == null or _weapon_hitbox_shape == null:
		return
	var box: BoxShape3D = _weapon_hitbox_shape.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
		_weapon_hitbox_shape.shape = box
	box.size = atk.hitbox_size
	_weapon_hitbox_shape.position = atk.hitbox_offset
	_visuals.configure_hitbox_preview(atk.hitbox_size, atk.hitbox_offset)


func _set_hitbox_active(active: bool) -> void:
	if _combat.hitbox_active == active:
		return
	_combat.hitbox_active = active
	if _weapon_hitbox != null:
		_weapon_hitbox.monitoring = active
	_visuals.set_hitbox_preview_visible(active)


func _check_overlapping_hitboxes() -> void:
	if _weapon_hitbox == null or not _weapon_hitbox.monitoring:
		return
	for area: Area3D in _weapon_hitbox.get_overlapping_areas():
		_try_hit_area(area)


func _on_weapon_hitbox_area_entered(area: Area3D) -> void:
	if _combat.hitbox_active:
		_try_hit_area(area)


func _try_hit_area(area: Area3D) -> void:
	if _combat.current_attack == null or area == null or not area.is_in_group("enemy_hurtbox"):
		return
	var target: Node = area.get_parent()
	if target == null:
		return
	var tid: int = target.get_instance_id()
	if _combat.hit_targets.has(tid):
		return
	_combat.hit_targets[tid] = true
	var is_left: bool = (_combat.active_hand == "left")
	var w = _equipment.get_active_left_weapon() if is_left else _equipment.get_active_weapon()
	if w == null:
		return
	var dmg: float = _combat.compute_damage(w, is_two_handed and not is_left)
	var tag: String = " [2M]" if (is_two_handed and not is_left and not bool(w.is_bow)) else ""
	var was_staggered: bool = bool(target.get("is_staggered")) if target.get("is_staggered") != null else false
	var is_heavy_hit: bool = _combat.current_attack.move_category.to_lower().contains("pesante") or is_two_handed
	if target.has_method("receive_hit"):
		target.call("receive_hit", dmg, _combat.current_attack.move_name + tag, _combat.current_attack.move_category)
	if _visuals != null and _visuals.has_method("play_hit_impact_vfx"):
		_visuals.call("play_hit_impact_vfx", area.global_position, is_heavy_hit, was_staggered)


# --- Lock-On System ---
func _toggle_lock_on() -> void:
	if locked_target != null:
		_clear_lock_on()
		return
	var best: Node3D = _find_lockable_target()
	if best != null:
		_set_lock_target(best)


func _find_lockable_target() -> Node3D:
	var best: Node3D = null
	var best_score: float = INF
	for node: Node in get_tree().get_nodes_in_group("lockable"):
		if not (node is Node3D):
			continue
		var n3: Node3D = node as Node3D
		if n3.has_method("is_lockable") and not bool(n3.call("is_lockable")):
			continue
		var dist: float = global_position.distance_to(n3.global_position)
		if dist <= lock_on_range and dist < best_score:
			best_score = dist
			best = n3
	return best


func _set_lock_target(target: Node3D) -> void:
	locked_target = target
	var tname: String = str(target.call("get_display_name")) if (target != null and target.has_method("get_display_name")) else (target.name if target != null else "")
	lock_target_changed.emit(tname)


func _clear_lock_on() -> void:
	if locked_target != null:
		locked_target = null
		lock_target_changed.emit("")
	_visuals.update_lock_reticle(null)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_ui_open or _state == State.DEAD or locked_target == null:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and _lock_switch_cooldown <= 0.0:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_switch_lock_target(1.0)
				_lock_switch_cooldown = 0.16
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_switch_lock_target(-1.0)
				_lock_switch_cooldown = 0.16


func _update_lock_on() -> void:
	if locked_target == null:
		_visuals.update_lock_reticle(null)
		_lock_switch_armed = true
		return
	if not is_instance_valid(locked_target) or (locked_target.has_method("is_lockable") and not bool(locked_target.call("is_lockable"))) or global_position.distance_to(locked_target.global_position) > lock_on_range + 4.0:
		_clear_lock_on()
		return
	_visuals.update_lock_reticle(locked_target)

	if not GameState.is_ui_open and _state != State.DEAD:
		var stick_x: float = Input.get_axis("aim_left", "aim_right")
		if absf(stick_x) < 0.30:
			_lock_switch_armed = true
		elif _lock_switch_armed and _lock_switch_cooldown <= 0.0 and absf(stick_x) >= 0.60:
			_switch_lock_target(1.0 if stick_x > 0.0 else -1.0)
			_lock_switch_armed = false
			_lock_switch_cooldown = 0.22


func _switch_lock_target(dir_sign: float) -> void:
	if locked_target == null or not is_instance_valid(locked_target):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var cur_screen: Vector2 = cam.unproject_position(locked_target.global_position + Vector3(0.0, 1.0, 0.0))
	var best: Node3D = null
	var best_score: float = INF
	var fallback: Node3D = null
	var fallback_score: float = INF
	for node: Node in get_tree().get_nodes_in_group("lockable"):
		if not (node is Node3D):
			continue
		var n3: Node3D = node as Node3D
		if n3 == locked_target:
			continue
		if n3.has_method("is_lockable") and not bool(n3.call("is_lockable")):
			continue
		var world_dist: float = global_position.distance_to(n3.global_position)
		if world_dist > lock_on_range:
			continue
		var p3: Vector3 = n3.global_position + Vector3(0.0, 1.0, 0.0)
		if cam.is_position_behind(p3):
			continue
		var sc: Vector2 = cam.unproject_position(p3)
		var dx: float = sc.x - cur_screen.x
		var score: float = absf(dx) + absf(sc.y - cur_screen.y) * 0.35 + world_dist * 8.0
		if dx * dir_sign > 8.0:
			if score < best_score:
				best_score = score
				best = n3
		elif absf(dx) <= 60.0:
			# Fallback pulito se due bersagli sono quasi allineati davanti/dietro sulla stessa linea visiva
			if world_dist < fallback_score:
				fallback_score = world_dist
				fallback = n3
	if best != null:
		_set_lock_target(best)
	elif fallback != null:
		_set_lock_target(fallback)


# --- Interactables ---
func _find_nearest_interactable() -> Node:
	var best: Node = null
	var best_d: float = INF
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		if node == null or not is_instance_valid(node) or not (node is Node3D):
			continue
		if node.has_method("can_interact") and bool(node.call("can_interact", self)):
			var d: float = global_position.distance_to((node as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = node
	return best


func _has_any_interactable_in_range() -> bool:
	return _find_nearest_interactable() != null


func _update_interactable_prompt() -> void:
	var prompt: String = ""
	if not GameState.is_ui_open:
		var nearest: Node = _find_nearest_interactable()
		if nearest != null and nearest.has_method("get_interact_prompt"):
			prompt = str(nearest.call("get_interact_prompt"))
	if prompt != _last_interact_prompt:
		_last_interact_prompt = prompt
		interact_prompt_changed.emit(prompt)


func _try_trigger_interact() -> void:
	var nearest: Node = _find_nearest_interactable()
	if nearest != null and nearest.has_method("interact"):
		_set_blocking(false)
		_is_sprinting = false
		nearest.call("interact", self)


# --- Helpers ---
func _set_invulnerable(active: bool) -> void:
	if is_invulnerable == active:
		return
	is_invulnerable = active
	invulnerability_changed.emit(active)
	_update_state_label()


func _set_blocking(active: bool) -> void:
	if is_blocking == active:
		return
	is_blocking = active
	if active:
		_block_elapsed = 0.0
	_reset_weapon_poses()
	blocking_changed.emit(active)
	_update_state_label()


func _set_parrying(active: bool) -> void:
	if is_parrying == active:
		return
	is_parrying = active
	parrying_changed.emit(active)
	_update_state_label()


func _set_state(new_state: State) -> void:
	if _state == new_state:
		return
	_state = new_state
	_update_state_label()


func _update_state_label() -> void:
	state_changed.emit(get_state_display_name())


func _get_camera_relative_move_dir() -> Vector3:
	var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if iv.length_squared() < 0.001:
		return Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(iv.x, 0.0, iv.y).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z
	fwd.y = 0.0
	var right: Vector3 = cam.global_transform.basis.x
	right.y = 0.0
	return (right.normalized() * iv.x + fwd.normalized() * (-iv.y)).normalized()


func _get_aim_direction() -> Vector3:
	if locked_target != null and is_instance_valid(locked_target):
		var to_l: Vector3 = locked_target.global_position - global_position
		to_l.y = 0.0
		if to_l.length_squared() > 0.01:
			return to_l.normalized()
	var move_dir: Vector3 = _get_camera_relative_move_dir()
	if InputSetup.current_device == InputSetup.InputDevice.GAMEPAD:
		return move_dir if move_dir.length_squared() > 0.04 else _get_forward_dir()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var mp: Vector2 = get_viewport().get_mouse_position()
		var hit: Variant = Plane(Vector3.UP, global_position.y + 1.15).intersects_ray(cam.project_ray_origin(mp), cam.project_ray_normal(mp))
		if hit is Vector3:
			var to_hit: Vector3 = (hit as Vector3) - global_position
			to_hit.y = 0.0
			if to_hit.length_squared() > 0.01:
				return to_hit.normalized()
	return move_dir if move_dir.length_squared() > 0.01 else _get_forward_dir()


func _get_forward_dir() -> Vector3:
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD


func _face_direction(dir: Vector3, delta: float, speed: float) -> void:
	if dir.length_squared() >= 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(speed * delta, 0.0, 1.0))


func _set_facing_immediate(dir: Vector3) -> void:
	if dir.length_squared() >= 0.001:
		rotation.y = atan2(-dir.x, -dir.z)


func _refresh_equipment_visuals() -> void:
	_visuals.refresh_equipment(_equipment, is_two_handed, is_blocking)


func _reset_weapon_poses() -> void:
	var rh_w = _equipment.get_active_weapon()
	_visuals.reset_weapon_pose(rh_w, is_two_handed, is_blocking)
	_visuals.update_left_hand_pose(_equipment, rh_w, is_two_handed, is_blocking)


func _update_character_animation(delta: float) -> void:
	if _visuals == null:
		return
	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var spd: float = horiz.length()
	var max_ref: float = maxf(sprint_speed, 0.1)
	var speed_ratio: float = clampf(spd / maxf(walk_speed, 0.1), 0.0, 1.4)
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.001:
		right = right.normalized()
	var local_vel: Vector2 = Vector2(horiz.dot(right) / max_ref, horiz.dot(fwd) / max_ref)

	var st_tag: String = "locomotion"
	match _state:
		State.AIRBORNE: st_tag = "airborne"
		State.ROLL: st_tag = "roll"
		State.ATTACK: st_tag = "attack"
		State.USE_ITEM: st_tag = "use_item"
		State.BLOCKSTUN: st_tag = "blockstun"
		State.PARRY: st_tag = "parry"
		State.GUARD_BREAK: st_tag = "guard_break"
		State.DEAD: st_tag = "dead"

	if st_tag == "locomotion" and _soul_recover_timer > 0.0 and spd < 1.2 and not is_blocking:
		st_tag = "recover_souls"

	var atk_phase: String = ""
	var atk_prog: float = 0.0
	var atk_style: String = "slash"
	var atk_sw_start: float = 80.0
	var atk_sw_end: float = -75.0
	if _state == State.ATTACK and _combat.current_attack != null:
		var atk = _combat.current_attack
		var w_end: float = atk.windup_time
		var a_end: float = w_end + atk.active_time
		if _combat.attack_elapsed < w_end:
			atk_phase = "windup"
			atk_prog = clampf(_combat.attack_elapsed / maxf(w_end, 0.001), 0.0, 1.0)
		elif _combat.attack_elapsed < a_end:
			atk_phase = "active"
			atk_prog = clampf((_combat.attack_elapsed - w_end) / maxf(atk.active_time, 0.001), 0.0, 1.0)
		else:
			atk_phase = "recovery"
			atk_prog = clampf((_combat.attack_elapsed - a_end) / maxf(atk.recovery_time, 0.001), 0.0, 1.0)
		atk_style = _resolve_attack_style(atk)
		atk_sw_start = float(atk.swing_start_deg)
		atk_sw_end = float(atk.swing_end_deg)

	var use_sh: bool = _is_using_shield()
	var use_lw: bool = _is_using_left_weapon()
	var parry_tot: float = parry_windup + (parry_active_1h if use_sh else (parry_active_left_weapon if use_lw else parry_active_2h)) + parry_recovery
	var atk_total_dur: float = 0.50
	if _state == State.ATTACK and _combat.current_attack != null:
		atk_total_dur = _combat.current_attack.windup_time + _combat.current_attack.active_time + _combat.current_attack.recovery_time

	_visuals.update_animation(delta, {
		"speed_ratio": speed_ratio,
		"local_vel": local_vel,
		"is_grounded": is_on_floor(),
		"vel_y": velocity.y,
		"state": st_tag,
		"is_sprinting": _is_sprinting,
		"is_blocking": is_blocking,
		"is_two_handed": is_two_handed,
		"using_shield": use_sh,
		"using_left_weapon": use_lw,
		"holding_bow": _is_holding_bow(),
		"roll_progress": clampf(_roll_elapsed / maxf(_active_roll_duration, 0.01), 0.0, 1.0),
		"roll_duration": _active_roll_duration,
		"roll_heavy": _active_roll_label == "Fat Roll",
		"parry_progress": clampf(_parry_elapsed / maxf(parry_tot, 0.01), 0.0, 1.0),
		"parry_duration": parry_tot,
		"use_item_progress": clampf(_use_item_elapsed / maxf(use_item_duration, 0.01), 0.0, 1.0),
		"use_item_duration": use_item_duration,
		"use_item_id": _active_use_item_id,
		"soul_recover_progress": clampf(1.0 - _soul_recover_timer / maxf(_soul_recover_duration, 0.01), 0.0, 1.0),
		"death_progress": clampf(_death_elapsed / maxf(death_duration * 0.78, 0.01), 0.0, 1.0),
		"attack_phase": atk_phase,
		"attack_progress": atk_prog,
		"attack_hand": _combat.active_hand,
		"attack_style": atk_style,
		"attack_swing_start": atk_sw_start,
		"attack_swing_end": atk_sw_end,
		"attack_sequence_id": _attack_seq_id,
		"attack_combo_index": _combat.left_combo_index if _combat.active_hand == "left" else _combat.combo_index,
		"attack_total_duration": atk_total_dur,
		"guard_break_ratio": clampf(_guard_break_timer / maxf(guard_break_duration, 0.01), 0.0, 1.0),
	})


func _resolve_attack_style(atk) -> String:
	if bool(atk.is_ranged):
		return "bow"
	if bool(atk.is_thrust):
		return "thrust"
	var mn: String = str(atk.move_name).to_lower()
	var mc: String = str(atk.move_category).to_lower()
	if mn.contains("schianto") or mn.contains("mannaia") or mn.contains("caduta") or mc.contains("salto pesante"):
		return "slam"
	var arc: float = absf(float(atk.swing_start_deg) - float(atk.swing_end_deg))
	if arc >= 195.0 or mn.contains("spazzat") or mn.contains("rovescio") or mn.contains("pesante"):
		return "sweep"
	return "slash"


func _update_visual_feedback() -> void:
	_visuals.update_feedback({
		"damage_flash": _damage_flash_timer > 0.0,
		"soul_recover_flash": _soul_recover_timer > 0.0,
		"is_parrying": is_parrying,
		"parry_flash": _parry_flash_timer > 0.0,
		"is_invulnerable": is_invulnerable,
		"iframe_flash": _iframe_flash_timer > 0.0,
		"heal_flash": _heal_flash_timer > 0.0,
		"using_item": _state == State.USE_ITEM,
		"perfect_block_flash": _perfect_block_flash_timer > 0.0,
		"block_flash": _block_flash_timer > 0.0,
		"is_blocking": is_blocking,
		"using_shield": _is_using_shield(),
		"using_left_weapon": _is_using_left_weapon(),
	})
