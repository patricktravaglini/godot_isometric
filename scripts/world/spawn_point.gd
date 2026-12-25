class_name SpawnPoint
extends Marker3D

@export var spawn_tag: String = "default"


func _ready() -> void:
	add_to_group("spawn_point")
