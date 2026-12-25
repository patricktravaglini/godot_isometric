class_name AttackData
extends Resource

@export var move_name: String = ""
@export var move_category: String = ""
@export var damage: float = 20.0
@export var stamina_cost: float = 16.0
@export var windup_time: float = 0.14
@export var active_time: float = 0.14
@export var recovery_time: float = 0.22
@export var lunge_speed: float = 3.2
@export var hitbox_size: Vector3 = Vector3(1.6, 1.0, 1.8)
@export var hitbox_offset: Vector3 = Vector3(0.0, 0.9, -1.2)
@export var swing_start_deg: float = -75.0
@export var swing_end_deg: float = 75.0
@export var is_thrust: bool = false
@export var is_ranged: bool = false
@export var projectile_speed: float = 30.0
