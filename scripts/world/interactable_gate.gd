class_name InteractableGate
extends StaticBody3D

@export var gate_id: String = "gate_01"
@export var display_name: String = "Cancello di Ferro"
@export var interact_radius: float = 2.8
@export var required_flag: String = "" # "__TRIGGER_ONLY__" to allow opening only via EventTrigger
@export var locked_message: String = "Bloccato. Trova il meccanismo per aprirlo."
@export var open_height: float = 3.8
@export var open_speed: float = 3.4
@export var start_open: bool = false

var is_open: bool = false
var _body_node: Node3D
var _col_shape: CollisionShape3D
var _closed_y: float = 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("gate")
	_body_node = get_node_or_null("GateVisual") as Node3D
	_col_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _body_node != null:
		_closed_y = _body_node.position.y

	var persisted: bool = (not gate_id.is_empty()) and GameState.has_flag("gate_open_" + gate_id)
	if start_open or persisted:
		_set_open_immediate()


func _process(delta: float) -> void:
	if is_open and _body_node != null:
		var target_y: float = _closed_y + open_height
		if absf(_body_node.position.y - target_y) > 0.02:
			_body_node.position.y = move_toward(_body_node.position.y, target_y, open_speed * delta)


func can_interact(player: Node3D) -> bool:
	if is_open or player == null:
		return false
	return global_position.distance_to(player.global_position) <= interact_radius


func get_interact_prompt() -> String:
	if required_flag == "__TRIGGER_ONLY__":
		return display_name + " (Bloccato)"
	if not required_flag.is_empty() and not GameState.has_flag(required_flag):
		return "Esamina " + display_name
	return "Apri " + display_name


func interact(_interactor: Node) -> void:
	if is_open:
		return
	if required_flag == "__TRIGGER_ONLY__" or (not required_flag.is_empty() and not GameState.has_flag(required_flag)):
		GameState.request_banner(display_name.to_upper(), locked_message, Color(0.92, 0.44, 0.36), 2.2)
		return
	open_gate(true)


func open_gate(show_banner: bool = true) -> void:
	if is_open:
		return
	is_open = true
	if not gate_id.is_empty():
		GameState.set_flag("gate_open_" + gate_id, true)
	if _col_shape != null:
		_col_shape.set_deferred("disabled", true)
	if show_banner:
		GameState.request_banner("CANCELLO APERTO", display_name, Color(0.95, 0.82, 0.44), 2.4)


func _set_open_immediate() -> void:
	is_open = true
	if _body_node != null:
		_body_node.position.y = _closed_y + open_height
	if _col_shape != null:
		_col_shape.set_deferred("disabled", true)
