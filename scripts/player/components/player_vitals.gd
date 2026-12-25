class_name PlayerVitals
extends Node

signal health_changed(current_hp: float, max_hp: float)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal flask_changed(charges: int, max_charges: int)

@export var stamina_regen_rate: float = 34.0
@export var stamina_regen_blocking_multiplier: float = 0.22
@export var stamina_regen_delay: float = 0.65
@export var stamina_exhausted_delay: float = 1.15
@export var sprint_stamina_cost_per_sec: float = 20.0
@export var sprint_resume_threshold: float = 20.0
@export var roll_stamina_cost: float = 18.0
@export var flask_heal_amount: float = 40.0

var max_hp: float = 100.0
var current_hp: float = 100.0
var max_stamina: float = 100.0
var current_stamina: float = 100.0
var max_flasks: int = 5
var flask_charges: int = 5
var sprint_exhausted: bool = false
var is_guard_broken: bool = false

var _stamina_regen_delay_timer: float = 0.0


func _ready() -> void:
	sync_from_gamestate(true)
	GameState.stats_changed.connect(func() -> void: sync_from_gamestate(false))


func sync_from_gamestate(fill_to_max: bool) -> void:
	var old_max_hp: float = max_hp
	var old_max_st: float = max_stamina
	max_hp = GameState.get_calculated_max_hp()
	max_stamina = GameState.get_calculated_max_stamina()

	if fill_to_max:
		current_hp = max_hp
		current_stamina = max_stamina
		flask_charges = max_flasks
		sprint_exhausted = false
	else:
		if max_hp > old_max_hp:
			current_hp += (max_hp - old_max_hp)
		if max_stamina > old_max_st:
			current_stamina += (max_stamina - old_max_st)
		current_hp = clampf(current_hp, 0.0, max_hp)
		current_stamina = clampf(current_stamina, 0.0, max_stamina)

	emit_all()


func emit_all() -> void:
	health_changed.emit(current_hp, max_hp)
	stamina_changed.emit(current_stamina, max_stamina)
	flask_changed.emit(flask_charges, max_flasks)


func restore_all() -> void:
	current_hp = max_hp
	current_stamina = max_stamina
	flask_charges = max_flasks
	sprint_exhausted = false
	is_guard_broken = false
	_stamina_regen_delay_timer = 0.0
	emit_all()


func heal(amount: float) -> int:
	var prev: float = current_hp
	current_hp = minf(max_hp, current_hp + amount)
	health_changed.emit(current_hp, max_hp)
	return int(roundf(current_hp - prev))


func heal_full() -> void:
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)


func apply_damage(raw_damage: float, armor_defense: float = 0.0, ignore_armor: bool = false) -> float:
	var mitigation: float = 1.0 if ignore_armor else maxf(0.35, 1.0 - armor_defense * 0.015)
	var final_dmg: float = raw_damage * mitigation
	current_hp = maxf(0.0, current_hp - final_dmg)
	health_changed.emit(current_hp, max_hp)
	return final_dmg


func consume_stamina(amount: float) -> bool:
	current_stamina = maxf(0.0, current_stamina - amount)
	var exhausted: bool = current_stamina <= 0.0
	_stamina_regen_delay_timer = stamina_exhausted_delay if exhausted else stamina_regen_delay
	if exhausted:
		sprint_exhausted = true
	stamina_changed.emit(current_stamina, max_stamina)
	return exhausted


func update_stamina(delta: float, is_sprinting: bool, pause_regen: bool, is_blocking: bool) -> bool:
	# Returns true if sprint was forced off due to exhaustion.
	if is_sprinting:
		current_stamina = maxf(0.0, current_stamina - sprint_stamina_cost_per_sec * delta)
		if current_stamina <= 0.0:
			sprint_exhausted = true
			_stamina_regen_delay_timer = stamina_exhausted_delay
			stamina_changed.emit(current_stamina, max_stamina)
			return true
		_stamina_regen_delay_timer = stamina_regen_delay
		stamina_changed.emit(current_stamina, max_stamina)
		return false

	if pause_regen:
		return false

	if _stamina_regen_delay_timer > 0.0:
		_stamina_regen_delay_timer = maxf(0.0, _stamina_regen_delay_timer - delta)
		return false

	if current_stamina < max_stamina:
		var rate: float = stamina_regen_rate * (stamina_regen_blocking_multiplier if is_blocking else 1.0)
		current_stamina = minf(max_stamina, current_stamina + rate * delta)
		if sprint_exhausted and current_stamina >= sprint_resume_threshold:
			sprint_exhausted = false
		stamina_changed.emit(current_stamina, max_stamina)
	return false


func use_flask_charge() -> int:
	if flask_charges <= 0:
		return -1
	flask_charges = maxi(0, flask_charges - 1)
	var healed: int = heal(flask_heal_amount)
	flask_changed.emit(flask_charges, max_flasks)
	return healed


func add_max_flask_charge(amount: int = 1) -> void:
	max_flasks += amount
	flask_charges = max_flasks
	flask_changed.emit(flask_charges, max_flasks)
