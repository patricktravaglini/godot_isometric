class_name NPCData
extends Resource

@export_group("Identità")
@export var npc_id: String = ""
@export var display_name: String = "Viandante"
@export var role_title: String = ""

@export_group("Aspetto")
@export var robe_color: Color = Color(0.24, 0.28, 0.34, 1.0)
@export var accent_color: Color = Color(0.75, 0.58, 0.28, 1.0)

@export_group("Dialoghi Semplici")
@export var greeting_lines: PackedStringArray = PackedStringArray()
@export var repeat_lines: PackedStringArray = PackedStringArray()

@export_group("Dialoghi Condizionali / Quest")
@export var dialogue_stages: Array[Resource] = []

@export_group("Mercante")
@export var is_merchant: bool = false
@export var shop_greeting: String = "Mostrami le tue anime..."
@export var shop_items: Array[Resource] = []
