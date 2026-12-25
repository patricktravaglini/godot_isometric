class_name EventTrigger
extends Area3D

@export_group("Identità & Condizioni")
@export var trigger_id: String = ""
@export var one_shot: bool = true
@export var require_interact: bool = false
@export var interact_prompt: String = "Attiva"
@export var interact_radius: float = 2.4
@export var show_pedestal: bool = false
@export var pedestal_color: Color = Color(0.32, 0.82, 0.96, 1.0)
@export var required_flag: String = ""
@export var forbidden_flag: String = ""
@export var trigger_size: Vector3 = Vector3(3.0, 2.5, 3.0)

@export_group("Flag & Messaggio Banner")
@export var set_flag: String = ""
@export var banner_title: String = ""
@export var banner_subtitle: String = ""
@export var banner_color: Color = Color(0.96, 0.84, 0.52, 1.0)

@export_group("Dialogo / Lore")
@export var dialogue_speaker: String = ""
@export var dialogue_role: String = ""
@export var dialogue_lines: PackedStringArray = PackedStringArray()

@export_group("Mondo & Ricompense")
@export var open_gate_path: NodePath
@export var activate_node_paths: Array[NodePath] = []
@export var grant_souls: int = 0
@export var grant_item_id: String = ""
@export var grant_item_count: int = 1

@export_group("Cambio Mappa (Portale)")
@export_file("*.tscn") var change_scene_path: String = ""
@export var target_spawn_tag: String = "default"

var _consumed: bool = false
var _col_shape: CollisionShape3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_col_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _col_shape != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = trigger_size
		_col_shape.shape = box
		_col_shape.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)

	var done_flag: String = _get_done_flag()
	if one_shot and not done_flag.is_empty() and GameState.has_flag(done_flag):
		_consumed = true
		monitoring = false

	if require_interact:
		add_to_group("interactable")
		monitoring = false
	else:
		body_entered.connect(_on_body_entered)

	if show_pedestal:
		_build_pedestal()


func can_interact(player: Node3D) -> bool:
	if (not require_interact) or _consumed or player == null:
		return false
	if not _conditions_met():
		return false
	return global_position.distance_to(player.global_position) <= interact_radius


func get_interact_prompt() -> String:
	return interact_prompt


func interact(_interactor: Node) -> void:
	if (not require_interact) or _consumed or not _conditions_met():
		return
	_execute_trigger()


func _on_body_entered(body: Node3D) -> void:
	if _consumed or body == null or not body.is_in_group("player"):
		return
	if not _conditions_met():
		return
	_execute_trigger()


func _conditions_met() -> bool:
	if not required_flag.is_empty() and not GameState.has_flag(required_flag):
		return false
	if not forbidden_flag.is_empty() and GameState.has_flag(forbidden_flag):
		return false
	return true


func _execute_trigger() -> void:
	if one_shot:
		_consumed = true
		set_deferred("monitoring", false)
		var done_flag: String = _get_done_flag()
		if not done_flag.is_empty():
			GameState.set_flag(done_flag, true)

	if not set_flag.is_empty():
		GameState.set_flag(set_flag, true)

	if grant_souls > 0:
		GameState.add_souls(grant_souls)
	if not grant_item_id.is_empty():
		GameState.add_item(grant_item_id, maxi(1, grant_item_count))

	if not open_gate_path.is_empty():
		var gate: Node = get_node_or_null(open_gate_path)
		if gate != null and gate.has_method("open_gate"):
			gate.call("open_gate", banner_title.is_empty())

	for np: NodePath in activate_node_paths:
		if np.is_empty():
			continue
		var target: Node = get_node_or_null(np)
		if target == null:
			continue
		if target.has_method("activate"):
			target.call("activate")
		elif target.has_method("open_gate"):
			target.call("open_gate", false)
		elif target is Node3D:
			(target as Node3D).visible = true

	if not banner_title.is_empty():
		GameState.request_banner(banner_title, banner_subtitle, banner_color, 2.8)

	if not dialogue_lines.is_empty():
		var npc_ui: Node = get_tree().get_first_node_in_group("npc_interaction_ui")
		if npc_ui != null and npc_ui.has_method("open_quick_dialogue"):
			npc_ui.call("open_quick_dialogue", dialogue_speaker, dialogue_role, dialogue_lines)

	GameState.trigger_fired.emit(trigger_id, set_flag)

	if not change_scene_path.is_empty():
		GameState.request_scene_change(change_scene_path, target_spawn_tag)


func _get_done_flag() -> String:
	return ("trigger_done_" + trigger_id) if not trigger_id.is_empty() else ""


func _build_pedestal() -> void:
	if get_node_or_null("PedestalVisual") != null:
		return
	var root: Node3D = Node3D.new()
	root.name = "PedestalVisual"
	add_child(root)

	var col: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.46, 1.35, 0.46)
	col.mesh = cm
	col.position = Vector3(0.0, 0.675, 0.0)
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color(0.24, 0.25, 0.29)
	cmat.roughness = 0.85
	col.material_override = cmat
	root.add_child(col)

	var rune: MeshInstance3D = MeshInstance3D.new()
	var rm: SphereMesh = SphereMesh.new()
	rm.radius = 0.14; rm.height = 0.28
	rune.mesh = rm
	rune.position = Vector3(0.0, 1.56, 0.0)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = pedestal_color
	rmat.emission_enabled = true
	rmat.emission = pedestal_color
	rmat.emission_energy_multiplier = 2.6
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune.material_override = rmat
	root.add_child(rune)

	var gl: OmniLight3D = OmniLight3D.new()
	gl.position = Vector3(0.0, 1.56, 0.0)
	gl.light_color = pedestal_color
	gl.light_energy = 1.6
	gl.omni_range = 5.0
	root.add_child(gl)
