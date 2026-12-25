class_name PlayerEquipment
extends Node

const WeaponDataScript = preload("res://resources/weapons/weapon_data.gd")
const ArmorPieceDataScript = preload("res://resources/armor/armor_piece_data.gd")
const ItemCatalogScript = preload("res://resources/items/item_catalog.gd")
const WeaponMeshFactoryScript = preload("res://scripts/visuals/weapon_mesh_factory.gd")

enum RollTier { FAST, MEDIUM, FAT, OVERLOADED }

signal quickslots_changed()
signal weapon_changed(weapon_name: String, weapon_type: String)

var weapon_catalog: Dictionary = {}
var right_hand_index: int = 0
var left_hand_index: int = 0
var consumable_index: int = 0


func _ready() -> void:
	weapon_catalog = {
		"longsword": WeaponDataScript.create_default_longsword(),
		"short_sword": WeaponDataScript.create_default_shortsword(),
		"greatsword": WeaponDataScript.create_default_greatsword(),
		"bow": WeaponDataScript.create_default_bow(),
	}


func get_active_weapon_id() -> String:
	if right_hand_index < 0 or right_hand_index >= GameState.right_hand_slots.size():
		return ""
	return str(GameState.right_hand_slots[right_hand_index])


func get_active_weapon():
	var wid: String = get_active_weapon_id()
	if wid.is_empty() or not weapon_catalog.has(wid):
		return null
	return weapon_catalog[wid]


func get_active_left_id() -> String:
	if left_hand_index < 0 or left_hand_index >= GameState.left_hand_slots.size():
		return ""
	return str(GameState.left_hand_slots[left_hand_index])


func get_active_left_name() -> String:
	var lid: String = get_active_left_id()
	if lid.is_empty():
		return "Mano Libera"
	var info: Dictionary = ItemCatalogScript.get_item(lid)
	return str(info["name"]) if not info.is_empty() else lid


func has_shield_equipped() -> bool:
	var lid: String = get_active_left_id()
	return lid == "knight_shield" or lid == "buckler_shield"


func get_active_left_weapon():
	var lid: String = get_active_left_id()
	if lid.is_empty() or not weapon_catalog.has(lid):
		return null
	return weapon_catalog[lid]


func has_left_weapon_equipped() -> bool:
	return get_active_left_weapon() != null


func get_active_shield_block_reduction() -> float:
	if get_active_left_id() == "buckler_shield":
		return 0.85
	return 1.0


func get_active_consumable_id() -> String:
	if consumable_index < 0 or consumable_index >= GameState.quick_item_slots.size():
		return ""
	var cid: String = str(GameState.quick_item_slots[consumable_index])
	if not cid.is_empty():
		return cid
	# Fallback to first non-empty quick slot if active one was removed.
	for i: int in range(GameState.quick_item_slots.size()):
		if not str(GameState.quick_item_slots[i]).is_empty():
			consumable_index = i
			return str(GameState.quick_item_slots[i])
	return ""


func get_active_consumable_label(flask_charges: int, max_flasks: int) -> String:
	var cid: String = get_active_consumable_id()
	match cid:
		"flask":
			return "Fiaschetta\n%d / %d" % [flask_charges, max_flasks]
		"firebomb":
			return "Bomba Fuoco\nx%d" % GameState.get_item_count("firebomb")
		"green_blossom":
			return "Muschio Vig.\nx%d" % GameState.get_item_count("green_blossom")
		"":
			return "Vuoto"
	var info: Dictionary = ItemCatalogScript.get_item(cid)
	return str(info.get("name", cid))


func cycle_right_hand():
	right_hand_index = (right_hand_index + 1) % GameState.right_hand_slots.size()
	var w = get_active_weapon()
	weapon_changed.emit(str(w.weapon_name) if w != null else "Mano Vuota", str(w.weapon_type) if w != null else "—")
	quickslots_changed.emit()
	return w


func cycle_left_hand() -> String:
	left_hand_index = (left_hand_index + 1) % GameState.left_hand_slots.size()
	quickslots_changed.emit()
	return get_active_left_name()


func cycle_consumable() -> String:
	var sz: int = GameState.quick_item_slots.size()
	for step: int in range(1, sz + 1):
		var idx: int = (consumable_index + step) % sz
		if not str(GameState.quick_item_slots[idx]).is_empty():
			consumable_index = idx
			break
	quickslots_changed.emit()
	return get_active_consumable_id()


func get_total_defense() -> float:
	var catalog: Dictionary = ArmorPieceDataScript.get_catalog()
	var total: float = 0.0
	for slot: String in GameState.equipped_armor.keys():
		var aid: String = str(GameState.equipped_armor[slot])
		if catalog.has(aid):
			total += float(catalog[aid]["defense"])
	return total


func get_total_weight() -> float:
	var catalog: Dictionary = ArmorPieceDataScript.get_catalog()
	var total: float = 0.0
	for slot: String in GameState.equipped_armor.keys():
		var aid: String = str(GameState.equipped_armor[slot])
		if catalog.has(aid):
			total += float(catalog[aid]["weight"])
	for wid: String in GameState.right_hand_slots:
		if not wid.is_empty():
			var wi: Dictionary = ItemCatalogScript.get_item(wid)
			total += float(wi.get("weight", 0.0))
	for lid: String in GameState.left_hand_slots:
		if not lid.is_empty():
			var li: Dictionary = ItemCatalogScript.get_item(lid)
			total += float(li.get("weight", 0.0))
	return total


func get_max_equip_load() -> float:
	return GameState.get_calculated_max_equip_load()


func get_equip_load_ratio() -> float:
	return get_total_weight() / maxf(1.0, get_max_equip_load())


func get_roll_tier() -> RollTier:
	var ratio: float = get_equip_load_ratio()
	if ratio <= 0.30:
		return RollTier.FAST
	elif ratio <= 0.70:
		return RollTier.MEDIUM
	elif ratio <= 1.00:
		return RollTier.FAT
	return RollTier.OVERLOADED


func get_roll_tier_name() -> String:
	match get_roll_tier():
		RollTier.FAST: return "Fast Roll"
		RollTier.MEDIUM: return "Medium Roll"
		RollTier.FAT: return "Fat Roll"
		RollTier.OVERLOADED: return "Sovraccarico"
	return "Medium Roll"


func get_roll_profile() -> Dictionary:
	match get_roll_tier():
		RollTier.FAST:
			return {
				"duration": 0.38,
				"speed": 11.4,
				"iframe_start": 0.02,
				"iframe_end": 0.32,
				"stamina_cost": 15.0,
				"can_roll": true,
				"label": "Fast Roll",
			}
		RollTier.MEDIUM:
			return {
				"duration": 0.46,
				"speed": 9.8,
				"iframe_start": 0.04,
				"iframe_end": 0.33,
				"stamina_cost": 18.0,
				"can_roll": true,
				"label": "Medium Roll",
			}
		RollTier.FAT:
			return {
				"duration": 0.64,
				"speed": 6.8,
				"iframe_start": 0.07,
				"iframe_end": 0.28,
				"stamina_cost": 24.0,
				"can_roll": true,
				"label": "Fat Roll",
			}
		_:
			return {
				"duration": 0.64,
				"speed": 0.0,
				"iframe_start": 0.0,
				"iframe_end": 0.0,
				"stamina_cost": 0.0,
				"can_roll": false,
				"label": "Sovraccarico",
			}


func apply_armor_visuals(
	rig_or_root: Node3D,
	torso_mat: StandardMaterial3D,
	head_mat: StandardMaterial3D,
	shoulders_mat: StandardMaterial3D,
	legs_mat: StandardMaterial3D
) -> void:
	var catalog: Dictionary = ArmorPieceDataScript.get_catalog()
	_apply_slot_color(catalog, "chest", rig_or_root, torso_mat)
	_apply_slot_color(catalog, "head", rig_or_root, head_mat)
	_apply_slot_color(catalog, "shoulders", rig_or_root, shoulders_mat)
	_apply_slot_color(catalog, "legs", rig_or_root, legs_mat)

	var hid: String = str(GameState.equipped_armor.get("head", ""))
	if rig_or_root != null and rig_or_root.has_method("set_visor_state"):
		if catalog.has(hid):
			rig_or_root.call("set_visor_state", true, catalog[hid]["accent_color"] as Color)
		else:
			rig_or_root.call("set_visor_state", false, Color.BLACK)

	if rig_or_root != null and rig_or_root.has_method("set_equipped_armor"):
		rig_or_root.call("set_equipped_armor", GameState.equipped_armor, {
			"chest": torso_mat,
			"head": head_mat,
			"shoulders": shoulders_mat,
			"legs": legs_mat,
		})


func _apply_slot_color(catalog: Dictionary, slot_name: String, rig_or_root: Node3D, mat: StandardMaterial3D) -> void:
	var aid: String = str(GameState.equipped_armor.get(slot_name, ""))
	if not catalog.has(aid):
		if mat != null:
			mat.albedo_color = Color(0.24, 0.22, 0.21, 1.0)
		if rig_or_root != null and rig_or_root.has_method("apply_armor_slot_scale"):
			rig_or_root.call("apply_armor_slot_scale", slot_name, 0.92)
		return
	var info: Dictionary = catalog[aid]
	if mat != null:
		mat.albedo_color = info["primary_color"] as Color
	if rig_or_root != null and rig_or_root.has_method("apply_armor_slot_scale"):
		rig_or_root.call("apply_armor_slot_scale", slot_name, float(info["scale_mult"]))


func update_shield_style(shield_pivot: Node3D, shield_mat: StandardMaterial3D, trim_mat: StandardMaterial3D = null) -> void:
	if shield_pivot == null or shield_mat == null:
		return
	var lid: String = get_active_left_id()
	if lid == "buckler_shield":
		shield_mat.albedo_color = Color(0.54, 0.46, 0.34)
	else:
		shield_mat.albedo_color = Color(0.28, 0.36, 0.48)
	WeaponMeshFactoryScript.build_shield(shield_pivot, shield_mat, trim_mat, lid)


func rebuild_weapon_visual(weapon_pivot: Node3D, blade_mat: StandardMaterial3D, guard_mat: StandardMaterial3D) -> void:
	if weapon_pivot == null:
		return
	var w = get_active_weapon()
	if w == null:
		for child: Node in weapon_pivot.get_children():
			weapon_pivot.remove_child(child)
			child.queue_free()
		return

	blade_mat.albedo_color = w.blade_color
	guard_mat.albedo_color = w.guard_color

	if bool(w.is_bow):
		WeaponMeshFactoryScript.build_bow(weapon_pivot, blade_mat, guard_mat)
	else:
		WeaponMeshFactoryScript.build_melee_sword(weapon_pivot, str(w.weapon_id), w.blade_size, blade_mat, guard_mat)


func rebuild_left_weapon_visual(left_weapon_pivot: Node3D, blade_mat: StandardMaterial3D, guard_mat: StandardMaterial3D) -> void:
	if left_weapon_pivot == null:
		return
	var lw = get_active_left_weapon()
	if lw == null:
		for child: Node in left_weapon_pivot.get_children():
			left_weapon_pivot.remove_child(child)
			child.queue_free()
		return
	blade_mat.albedo_color = lw.blade_color
	guard_mat.albedo_color = lw.guard_color
	WeaponMeshFactoryScript.build_melee_sword(left_weapon_pivot, str(lw.weapon_id), lw.blade_size, blade_mat, guard_mat)
