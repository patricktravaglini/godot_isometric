class_name DialogueStage
extends Resource

@export var stage_name: String = ""

@export_group("Condizioni")
@export var required_flag: String = ""
@export var forbidden_flag: String = ""

@export_group("Battute")
@export var lines: PackedStringArray = PackedStringArray()

@export_group("Effetti a Fine Dialogo")
@export var set_flag_after: String = ""
@export var reward_souls: int = 0
@export var reward_item_id: String = ""
@export var reward_item_count: int = 1
