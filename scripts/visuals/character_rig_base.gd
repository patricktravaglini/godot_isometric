class_name CharacterRigBase
extends Node3D

## Contratto astratto per lo scheletro/presentazione animata di un personaggio
## (giocatore, nemico o NPC).
##
## Separazione pulita:
## - Controller / AI passano solo stato logico a `update_pose(delta, motion)`.
## - Oggi usiamo `ProceduralHumanoidRig` (articolazioni low-poly procedurali).
## - Domani potremo sostituirlo con un `SkeletonCharacterRig` (.glb + Skeleton3D + AnimationTree)
##   implementando gli stessi metodi senza toccare combattimento, hitbox o fisica.


func build(_config: Dictionary) -> void:
	pass


## Aggiorna pose/animazioni in base allo stato logico del controller:
## {
##   "speed_ratio": float (0..1.3),
##   "local_vel": Vector2 (x = strafe DX/SX, y = avanti/indietro),
##   "is_grounded": bool,
##   "vel_y": float,
##   "state": String ("locomotion"|"airborne"|"roll"|"attack"|"telegraph"|"parry"|"blockstun"|"guard_break"|"use_item"|"staggered"|"talking"),
##   "is_sprinting": bool,
##   "is_blocking": bool,
##   "is_two_handed": bool,
##   "using_shield": bool,
##   "using_left_weapon": bool,
##   "holding_bow": bool,
##   "roll_progress": float (0..1),
##   "roll_heavy": bool,
##   "parry_progress": float (0..1),
##   "use_item_progress": float (0..1),
##   "use_item_id": String,
##   "attack_phase": String (""|"windup"|"active"|"recovery"),
##   "attack_progress": float (0..1),
##   "attack_hand": String ("right"|"left"),
##   "attack_is_thrust": bool,
##   "attack_is_ranged": bool,
##   "attack_is_heavy": bool,
##   "attack_swing_start": float,
##   "attack_swing_end": float,
##   "guard_break_ratio": float (0..1),
## }
func update_pose(_delta: float, _motion: Dictionary) -> void:
	pass


func get_right_hand_socket() -> Node3D:
	return null


func get_left_hand_socket() -> Node3D:
	return null


func get_back_socket() -> Node3D:
	return null


func get_head_socket() -> Node3D:
	return null


func get_left_forearm_socket() -> Node3D:
	var lh: Node3D = get_left_hand_socket()
	return lh.get_parent() as Node3D if lh != null else null


func configure_equipment_attachment(_slot: String, _pivot: Node3D, _context: Dictionary) -> bool:
	return false


func apply_armor_slot_scale(_slot_name: String, _scale_mult: float) -> void:
	pass


func set_visor_state(_visible: bool, _color: Color) -> void:
	pass


func set_equipped_armor(_equipped_armor: Dictionary, _materials: Dictionary) -> void:
	pass


func get_body_materials() -> Array[StandardMaterial3D]:
	return []
