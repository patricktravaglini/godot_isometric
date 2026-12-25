class_name PlayerCombat
extends Node

const AttackDataScript = preload("res://resources/weapons/attack_data.gd")
const ArrowProjectileScript = preload("res://scripts/combat/arrow_projectile.gd")
const FirebombProjectileScript = preload("res://scripts/combat/firebomb_projectile.gd")

var current_attack: AttackDataScript
var active_hand: String = "right"
var attack_elapsed: float = 0.0
var attack_dir: Vector3 = Vector3.FORWARD
var combo_index: int = 0
var left_combo_index: int = 0
var combo_reset_timer: float = 0.0
var hitbox_active: bool = false
var projectile_fired: bool = false
var hit_targets: Dictionary = {}


func resolve_attack(weapon, action_name: StringName, was_airborne: bool, was_rolling: bool, is_sprinting: bool) -> AttackDataScript:
	if weapon == null:
		return null
	var chosen: AttackDataScript = null
	if action_name == &"attack_heavy":
		if was_airborne and weapon.jump_heavy_attack != null:
			chosen = weapon.jump_heavy_attack
		elif was_rolling and weapon.rolling_heavy_attack != null:
			chosen = weapon.rolling_heavy_attack
		elif is_sprinting and weapon.running_heavy_attack != null:
			chosen = weapon.running_heavy_attack
		else:
			chosen = weapon.heavy_attack
		combo_index = 0
	else:
		if was_airborne and weapon.jump_light_attack != null:
			chosen = weapon.jump_light_attack
			combo_index = 0
		elif was_rolling and weapon.rolling_light_attack != null:
			chosen = weapon.rolling_light_attack
			combo_index = 0
		elif is_sprinting and weapon.running_light_attack != null:
			chosen = weapon.running_light_attack
			combo_index = 0
		elif weapon.light_combo.size() > 0:
			chosen = weapon.light_combo[combo_index % weapon.light_combo.size()]
			combo_index = (combo_index + 1) % weapon.light_combo.size()
	return chosen


func resolve_left_light_attack(left_weapon) -> AttackDataScript:
	if left_weapon == null or left_weapon.light_combo.is_empty():
		return null
	var pool_size: int = mini(2, left_weapon.light_combo.size())
	var src: AttackDataScript = left_weapon.light_combo[left_combo_index % pool_size]
	left_combo_index = (left_combo_index + 1) % pool_size
	var copy: AttackDataScript = src.duplicate() as AttackDataScript
	copy.move_name = src.move_name + " (SX)"
	copy.move_category = "Attacco Mano SX"
	copy.swing_start_deg = -src.swing_start_deg
	copy.swing_end_deg = -src.swing_end_deg
	return copy


func begin_attack(atk: AttackDataScript, dir: Vector3, hand: String = "right") -> void:
	current_attack = atk
	active_hand = hand
	attack_elapsed = 0.0
	attack_dir = dir
	projectile_fired = false
	hit_targets.clear()


func compute_damage(weapon, is_two_handed: bool) -> float:
	if current_attack == null or weapon == null:
		return 0.0
	var base_dmg: float = current_attack.damage
	var scale_mult: float = GameState.get_damage_multiplier(str(weapon.scaling_stat))
	var use_2h_bonus: bool = is_two_handed and active_hand == "right" and not bool(weapon.is_bow)
	var stance_mult: float = 1.35 if use_2h_bonus else 1.0
	return base_dmg * scale_mult * stance_mult


func spawn_arrow(player: Node3D, aim_dir: Vector3, locked_target: Node3D, damage: float, move_name: String, category: String) -> void:
	var scene_root: Node = player.get_parent()
	if scene_root == null or current_attack == null:
		return
	var flat_aim: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_aim.length_squared() < 0.001:
		flat_aim = Vector3.FORWARD
	flat_aim = flat_aim.normalized()
	var spawn_pos: Vector3 = player.global_position + Vector3(0.0, 1.18, 0.0) + flat_aim * 0.75
	var shoot_dir: Vector3 = flat_aim
	if locked_target != null and is_instance_valid(locked_target):
		var target_pos: Vector3 = locked_target.global_position + Vector3(0.0, 1.18, 0.0)
		shoot_dir = (target_pos - spawn_pos).normalized()
	var arrow: Area3D = ArrowProjectileScript.new()
	scene_root.add_child(arrow)
	arrow.global_position = spawn_pos
	arrow.call("launch", shoot_dir, current_attack.projectile_speed, damage, move_name, category)


func spawn_firebomb(player: Node3D, aim_dir: Vector3, locked_target: Node3D) -> void:
	var scene_root: Node = player.get_parent()
	if scene_root == null:
		return
	var spawn_pos: Vector3 = player.global_position + Vector3(0.0, 1.35, 0.0) + aim_dir * 0.65
	var throw_dir: Vector3 = aim_dir
	var speed: float = 11.5
	if locked_target != null and is_instance_valid(locked_target):
		var to_t: Vector3 = locked_target.global_position - player.global_position
		to_t.y = 0.0
		if to_t.length_squared() > 0.1:
			throw_dir = to_t.normalized()
			speed = clampf(to_t.length() * 1.45, 5.5, 16.0)
	var bomb: Area3D = FirebombProjectileScript.new()
	scene_root.add_child(bomb)
	bomb.global_position = spawn_pos
	bomb.call("launch", throw_dir, speed, 5.2)


func animate_weapon_windup(weapon_pivot: Node3D, t: float) -> void:
	if weapon_pivot == null or current_attack == null:
		return
	var side: float = -1.0 if active_hand == "left" else 1.0
	if current_attack.is_ranged:
		weapon_pivot.position = Vector3(0.0, 1.22, lerpf(-0.14, -0.30, t))
		weapon_pivot.rotation = Vector3(0.0, 0.0, 0.0)
	elif current_attack.is_thrust:
		weapon_pivot.position = Vector3(0.45 * side, 1.05, lerpf(0.0, 0.38, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(-20.0, -90.0, t)), 0.0, 0.0)
	else:
		weapon_pivot.position = Vector3(0.0, 1.05, 0.0)
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(-20.0, -82.0, t)), deg_to_rad(lerpf(0.0, current_attack.swing_start_deg, t)), 0.0)


func animate_weapon_active(weapon_pivot: Node3D, t: float) -> void:
	if weapon_pivot == null or current_attack == null:
		return
	var side: float = -1.0 if active_hand == "left" else 1.0
	if current_attack.is_ranged:
		weapon_pivot.position = Vector3(0.0, 1.22, lerpf(-0.30, -0.18, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(0.0, -5.0, t)), 0.0, 0.0)
	elif current_attack.is_thrust:
		weapon_pivot.position = Vector3(0.25 * side, 1.02, lerpf(0.38, -0.95, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(-90.0), deg_to_rad(lerpf(current_attack.swing_start_deg, current_attack.swing_end_deg, t)), 0.0)
	else:
		weapon_pivot.position = Vector3(0.0, 1.05, -0.15)
		weapon_pivot.rotation = Vector3(deg_to_rad(-88.0), deg_to_rad(lerpf(current_attack.swing_start_deg, current_attack.swing_end_deg, t)), 0.0)


func animate_weapon_recovery(weapon_pivot: Node3D, t: float) -> void:
	if weapon_pivot == null or current_attack == null:
		return
	var side: float = -1.0 if active_hand == "left" else 1.0
	if current_attack.is_ranged:
		weapon_pivot.position = Vector3(0.0, lerpf(1.22, 1.12, t), lerpf(-0.18, -0.14, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(-5.0, 0.0, t)), 0.0, 0.0)
	elif current_attack.is_thrust:
		weapon_pivot.position = Vector3(lerpf(0.25 * side, 0.0, t), 1.05, lerpf(-0.95, 0.0, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(-90.0, -20.0, t)), deg_to_rad(lerpf(current_attack.swing_end_deg, 0.0, t)), 0.0)
	else:
		weapon_pivot.position = Vector3(0.0, 1.05, lerpf(-0.15, 0.0, t))
		weapon_pivot.rotation = Vector3(deg_to_rad(lerpf(-88.0, -20.0, t)), deg_to_rad(lerpf(current_attack.swing_end_deg, 0.0, t)), 0.0)
