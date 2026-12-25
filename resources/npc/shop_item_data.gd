class_name ShopItemData
extends Resource

@export var item_id: String = ""
@export var display_name: String = "Oggetto"
@export_multiline var description: String = ""
@export var category: String = "Consumabile"
@export var price_souls: int = 50
@export var stock: int = -1 # -1 = infinito, >= 0 = scorta limitata
@export var effect_type: String = "inventory" # inventory | add_flask_charge | increase_max_hp | heal_full
@export var effect_value: float = 0.0
