class_name LevelManager
extends Node3D

@export var area_name: String = ""
@export var area_subtitle: String = ""
@export var show_title_on_enter: bool = true


func _ready() -> void:
	call_deferred("_initialize_level")


func _initialize_level() -> void:
	var desired_tag: String = GameState.pending_spawn_tag
	if desired_tag.is_empty():
		desired_tag = "default"

	var spawn: Node3D = _find_spawn_point(desired_tag)
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if spawn != null and player != null:
		player.global_position = spawn.global_position
		player.rotation.y = spawn.rotation.y
		player.set("respawn_position", spawn.global_position)
		var cam_rig: Node3D = get_tree().current_scene.find_child("IsometricCameraRig", true, false) as Node3D
		if cam_rig != null:
			cam_rig.global_position = spawn.global_position

	GameState.pending_spawn_tag = ""

	if show_title_on_enter and not area_name.is_empty():
		GameState.request_banner(area_name, area_subtitle, Color(0.95, 0.82, 0.48), 2.6)


func _find_spawn_point(tag: String) -> Node3D:
	var fallback_default: Node3D = null
	var first_any: Node3D = null
	for node: Node in get_tree().get_nodes_in_group("spawn_point"):
		if not (node is Node3D):
			continue
		var n3: Node3D = node as Node3D
		if first_any == null:
			first_any = n3
		var sp_tag: String = str(node.get("spawn_tag"))
		if sp_tag == tag:
			return n3
		if sp_tag == "default":
			fallback_default = n3
	return fallback_default if fallback_default != null else first_any
