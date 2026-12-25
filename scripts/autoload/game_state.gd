extends Node

const ArmorPieceDataScript = preload("res://resources/armor/armor_piece_data.gd")
const ItemCatalogScript = preload("res://resources/items/item_catalog.gd")

signal souls_changed(new_amount: int, delta: int)
signal souls_dropped(amount: int, world_pos: Vector3)
signal souls_recovered(amount: int)
signal player_died(lost_souls: int)
signal inventory_changed(item_id: String, new_quantity: int)
signal ui_lock_changed(locked: bool)
signal stats_changed()
signal equipment_changed()
signal bonfire_rested()
signal banner_requested(title: String, subtitle: String, color: Color, duration: float)
signal trigger_fired(trigger_id: String, flag_name: String)

# --- Economy & Inventory ---
var souls: int = 350
var dropped_souls: int = 0
var dropped_souls_position: Vector3 = Vector3.ZERO
var has_dropped_souls: bool = false
var inventory: Dictionary = {"firebomb": 3, "green_blossom": 3}
var flags: Dictionary = {}
var is_ui_open: bool = false
var pending_spawn_tag: String = ""

# --- Character Stats & Progression ---
var level: int = 1
var vigor: int = 10
var endurance: int = 10
var strength: int = 10
var dexterity: int = 10
var bonus_max_hp: float = 0.0

# --- Modular Armor Equipment ---
var owned_armor_ids: Array[String] = [
	"starter_helm",
	"starter_chest",
	"starter_shoulders",
	"starter_legs",
	"ashen_helm",
	"ashen_chest",
	"ashen_shoulders",
	"ashen_legs",
]

var equipped_armor: Dictionary = {
	"head": "starter_helm",
	"chest": "starter_chest",
	"shoulders": "starter_shoulders",
	"legs": "starter_legs",
}

# --- Weapons, Shields & 5-Slot Quick-Items ---
var owned_weapon_ids: Array[String] = [
	"longsword",
	"short_sword",
	"greatsword",
	"bow",
	"knight_shield",
	"buckler_shield",
]
var right_hand_slots: Array[String] = ["longsword", "bow"]
var left_hand_slots: Array[String] = ["knight_shield", "short_sword"]
var quick_item_slots: Array[String] = ["flask", "firebomb", "green_blossom", "", ""]


func add_souls(amount: int) -> void:
	if amount <= 0:
		return
	souls += amount
	souls_changed.emit(souls, amount)


func can_afford(cost: int) -> bool:
	return souls >= cost


func spend_souls(cost: int) -> bool:
	if cost < 0 or souls < cost:
		return false
	souls -= cost
	souls_changed.emit(souls, -cost)
	return true


func drop_souls_at(world_pos: Vector3) -> int:
	var lost: int = souls
	if lost > 0:
		souls = 0
		dropped_souls = lost
		dropped_souls_position = world_pos
		has_dropped_souls = true
		souls_changed.emit(0, -lost)
	else:
		# Classic Dark Souls: dying again with 0 souls permanently erases the prior bloodstain.
		dropped_souls = 0
		dropped_souls_position = Vector3.ZERO
		has_dropped_souls = false
	souls_dropped.emit(dropped_souls, world_pos)
	player_died.emit(lost)
	return lost


func recover_dropped_souls() -> int:
	if (not has_dropped_souls) or dropped_souls <= 0:
		return 0
	var amt: int = dropped_souls
	dropped_souls = 0
	dropped_souls_position = Vector3.ZERO
	has_dropped_souls = false
	add_souls(amt)
	souls_recovered.emit(amt)
	return amt


func add_item(item_id: String, count: int = 1) -> void:
	if item_id.is_empty() or count <= 0:
		return
	var current: int = int(inventory.get(item_id, 0))
	var updated: int = current + count
	inventory[item_id] = updated
	var catalog: Dictionary = ArmorPieceDataScript.get_catalog()
	if catalog.has(item_id):
		unlock_armor(item_id)
	inventory_changed.emit(item_id, updated)


func consume_item(item_id: String, count: int = 1) -> bool:
	if item_id.is_empty() or count <= 0:
		return false
	var current: int = int(inventory.get(item_id, 0))
	if current < count:
		return false
	var updated: int = current - count
	inventory[item_id] = updated
	inventory_changed.emit(item_id, updated)
	return true


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func set_flag(flag_name: String, value: bool = true) -> void:
	if flag_name.is_empty():
		return
	flags[flag_name] = value


func has_flag(flag_name: String) -> bool:
	return bool(flags.get(flag_name, false))


func set_ui_open(open: bool) -> void:
	if is_ui_open == open:
		return
	is_ui_open = open
	ui_lock_changed.emit(is_ui_open)


# --- Stats & Level-Up ---
func get_level_up_cost(for_level: int = -1) -> int:
	var lv: int = level if for_level < 0 else for_level
	return 100 + maxi(0, lv - 1) * 50


func get_multi_level_cost(levels_to_add: int) -> int:
	var total: int = 0
	for i: int in range(maxi(0, levels_to_add)):
		total += get_level_up_cost(level + i)
	return total


func get_calculated_max_hp(vig_override: int = -1) -> float:
	var v: int = vigor if vig_override < 0 else vig_override
	return 100.0 + float(v - 10) * 15.0 + bonus_max_hp


func get_calculated_max_stamina(end_override: int = -1) -> float:
	var e: int = endurance if end_override < 0 else end_override
	return 100.0 + float(e - 10) * 10.0


func get_calculated_max_equip_load(end_override: int = -1) -> float:
	var e: int = endurance if end_override < 0 else end_override
	return 48.0 + float(e - 10) * 3.0


func get_damage_multiplier(scaling_stat: String, str_override: int = -1, dex_override: int = -1) -> float:
	var s: int = strength if str_override < 0 else str_override
	var d: int = dexterity if dex_override < 0 else dex_override
	match scaling_stat:
		"str":
			return 1.0 + float(s - 10) * 0.06
		"dex":
			return 1.0 + float(d - 10) * 0.06
		_:
			return 1.0 + float((s - 10) + (d - 10)) * 0.035


func apply_level_up(add_vig: int, add_end: int, add_str: int, add_dex: int) -> bool:
	var total_levels: int = add_vig + add_end + add_str + add_dex
	if total_levels <= 0 or add_vig < 0 or add_end < 0 or add_str < 0 or add_dex < 0:
		return false
	var cost: int = get_multi_level_cost(total_levels)
	if not spend_souls(cost):
		return false
	level += total_levels
	vigor += add_vig
	endurance += add_end
	strength += add_str
	dexterity += add_dex
	stats_changed.emit()
	return true


func add_bonus_max_hp(amount: float) -> void:
	bonus_max_hp += amount
	stats_changed.emit()


func trigger_bonfire_rest() -> void:
	bonfire_rested.emit()


func request_banner(
	title: String,
	subtitle: String = "",
	color: Color = Color(0.96, 0.84, 0.52),
	duration: float = 2.6
) -> void:
	banner_requested.emit(title, subtitle, color, duration)


func request_scene_change(scene_path: String, spawn_tag: String = "default") -> void:
	if scene_path.is_empty():
		return
	pending_spawn_tag = spawn_tag
	set_ui_open(false)
	get_tree().call_deferred("change_scene_to_file", scene_path)


# --- Armor Ownership & Equip ---
func unlock_armor(armor_id: String) -> void:
	if armor_id.is_empty():
		return
	if not owned_armor_ids.has(armor_id):
		owned_armor_ids.append(armor_id)
		equipment_changed.emit()


func equip_armor(slot: String, armor_id: String) -> void:
	if not equipped_armor.has(slot):
		return
	if not armor_id.is_empty() and not owned_armor_ids.has(armor_id):
		return
	equipped_armor[slot] = armor_id
	equipment_changed.emit()


func unequip_armor(slot: String) -> void:
	if equipped_armor.has(slot):
		equipped_armor[slot] = ""
		equipment_changed.emit()


func equip_right_hand(slot_idx: int, item_id: String) -> void:
	if slot_idx < 0 or slot_idx >= right_hand_slots.size():
		return
	if not item_id.is_empty():
		if not ItemCatalogScript.can_equip_in_slot(item_id, "rh"):
			return
		for i: int in range(right_hand_slots.size()):
			if i != slot_idx and right_hand_slots[i] == item_id:
				right_hand_slots[i] = ""
		for i: int in range(left_hand_slots.size()):
			if left_hand_slots[i] == item_id:
				left_hand_slots[i] = ""
	right_hand_slots[slot_idx] = item_id
	equipment_changed.emit()


func equip_left_hand(slot_idx: int, item_id: String) -> void:
	if slot_idx < 0 or slot_idx >= left_hand_slots.size():
		return
	if not item_id.is_empty():
		if not ItemCatalogScript.can_equip_in_slot(item_id, "lh"):
			return
		for i: int in range(left_hand_slots.size()):
			if i != slot_idx and left_hand_slots[i] == item_id:
				left_hand_slots[i] = ""
		for i: int in range(right_hand_slots.size()):
			if right_hand_slots[i] == item_id:
				right_hand_slots[i] = ""
	left_hand_slots[slot_idx] = item_id
	equipment_changed.emit()


func unequip_right_hand(slot_idx: int) -> void:
	equip_right_hand(slot_idx, "")


func unequip_left_hand(slot_idx: int) -> void:
	equip_left_hand(slot_idx, "")


func unequip_quick_item(slot_idx: int) -> void:
	equip_quick_item(slot_idx, "")


func equip_quick_item(slot_idx: int, item_id: String) -> void:
	if slot_idx < 0 or slot_idx >= quick_item_slots.size():
		return
	if not item_id.is_empty():
		for i: int in range(quick_item_slots.size()):
			if i != slot_idx and quick_item_slots[i] == item_id:
				quick_item_slots[i] = ""
	quick_item_slots[slot_idx] = item_id
	equipment_changed.emit()


func is_item_equipped(item_id: String) -> bool:
	return not get_equipped_badge(item_id).is_empty()


func get_equipped_badge(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	for i: int in range(right_hand_slots.size()):
		if right_hand_slots[i] == item_id:
			return "DX%d" % (i + 1)
	for i: int in range(left_hand_slots.size()):
		if left_hand_slots[i] == item_id:
			return "SX%d" % (i + 1)
	for i: int in range(quick_item_slots.size()):
		if quick_item_slots[i] == item_id:
			return "Q%d" % (i + 1)
	for slot: String in equipped_armor.keys():
		if str(equipped_armor[slot]) == item_id:
			return "●"
	return ""
