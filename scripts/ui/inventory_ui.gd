class_name InventoryUI
extends CanvasLayer

const ItemCatalogScript = preload("res://resources/items/item_catalog.gd")
const ItemIconFactoryScript = preload("res://scripts/ui/item_icon_factory.gd")
const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

const INV_CATEGORIES: Array[String] = ["weapons", "armor", "items"]

var is_open: bool = false
var active_tab: String = "equip" # equip | inventory
var active_category: String = "weapons" # weapons | armor | items
var selected_item_id: String = ""

var _picker_target_kind: String = "" # "" | "rh" | "lh" | "quick" | "head" | "chest" | "shoulders" | "legs"
var _picker_target_index: int = -1
var _focused_equip_slot: Dictionary = {} # { "kind", "index", "item_id", "btn_name" }
var _restore_focus_btn_name: String = ""

var _lt_held: bool = false
var _rt_held: bool = false

var _backdrop: ColorRect
var _panel: PanelContainer
var _tab_equip_btn: Button
var _tab_inv_btn: Button
var _header_stats_label: Label

var _equip_view: VBoxContainer
var _equip_slots_box: VBoxContainer

var _inv_view: VBoxContainer
var _picker_banner: Label
var _cat_weapons_btn: Button
var _cat_armor_btn: Button
var _cat_items_btn: Button
var _item_grid: GridContainer

var _detail_name: Label
var _detail_cat: Label
var _detail_icon: TextureRect
var _detail_stats: Label
var _detail_desc: Label
var _detail_action_box: VBoxContainer
var _detail_feedback: Label
var _close_button: Button


func _ready() -> void:
	layer = 22
	add_to_group("inventory_ui")
	_build_ui()
	GameState.equipment_changed.connect(func() -> void: if is_open: _refresh_all())
	GameState.stats_changed.connect(func() -> void: if is_open: _refresh_header_stats())
	GameState.inventory_changed.connect(func(_i: String, _q: int) -> void: if is_open: _refresh_all())
	close_inventory()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return

	# Start / I / Tab / Esc ALWAYS close immediately.
	if event.is_action_pressed("toggle_inventory") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE):
		close_inventory()
		get_viewport().set_input_as_handled()
		return

	# Main tab switching with LB / RB, and instant unequip in Equip tab with X.
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event
		if jb.pressed and jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_switch_tab("equip")
			get_viewport().set_input_as_handled()
			return
		elif jb.pressed and jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_switch_tab("inventory")
			get_viewport().set_input_as_handled()
			return
		elif jb.pressed and jb.button_index == JOY_BUTTON_X and active_tab == "equip":
			if _try_instant_unequip_focused():
				get_viewport().set_input_as_handled()
				return

	# Sub-tab switching with LT / RT when inside Inventario.
	if event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event
		if jm.axis == JOY_AXIS_TRIGGER_LEFT:
			if jm.axis_value > 0.55 and not _lt_held:
				_lt_held = true
				if active_tab == "inventory":
					_cycle_subtab(-1)
					get_viewport().set_input_as_handled()
					return
			elif jm.axis_value < 0.25:
				_lt_held = false
		elif jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			if jm.axis_value > 0.55 and not _rt_held:
				_rt_held = true
				if active_tab == "inventory":
					_cycle_subtab(1)
					get_viewport().set_input_as_handled()
					return
			elif jm.axis_value < 0.25:
				_rt_held = false

	# Keyboard sub-tab cycling fallback: [ / ], and unequip with Delete/Backspace/use_item (R/X).
	if event is InputEventKey and (event as InputEventKey).pressed:
		var pk: Key = (event as InputEventKey).physical_keycode
		if active_tab == "inventory" and pk == KEY_BRACKETLEFT:
			_cycle_subtab(-1)
			get_viewport().set_input_as_handled()
			return
		elif active_tab == "inventory" and pk == KEY_BRACKETRIGHT:
			_cycle_subtab(1)
			get_viewport().set_input_as_handled()
			return
		elif active_tab == "equip" and (pk == KEY_DELETE or pk == KEY_BACKSPACE):
			if _try_instant_unequip_focused():
				get_viewport().set_input_as_handled()
				return

	if active_tab == "equip" and event.is_action_pressed("use_item"):
		if _try_instant_unequip_focused():
			get_viewport().set_input_as_handled()
			return

	# B (ui_cancel): strictly cancels picker or closes inventory immediately.
	if event.is_action_pressed("ui_cancel"):
		if active_tab == "inventory" and not _picker_target_kind.is_empty():
			_switch_tab("equip")
			get_viewport().set_input_as_handled()
			return
		close_inventory()
		get_viewport().set_input_as_handled()


func open_inventory() -> void:
	if GameState.is_ui_open:
		return
	is_open = true
	_picker_target_kind = ""
	_picker_target_index = -1
	_focused_equip_slot.clear()
	_restore_focus_btn_name = ""
	_lt_held = false
	_rt_held = false
	GameState.set_ui_open(true)
	_backdrop.visible = true
	_panel.visible = true
	_switch_tab("equip")


func close_inventory() -> void:
	var was_open: bool = is_open
	is_open = false
	_picker_target_kind = ""
	_picker_target_index = -1
	_focused_equip_slot.clear()
	_restore_focus_btn_name = ""
	_lt_held = false
	_rt_held = false
	_backdrop.visible = false
	_panel.visible = false
	if was_open:
		GameState.set_ui_open(false)


func _switch_tab(tab_name: String) -> void:
	active_tab = tab_name
	_detail_feedback.text = ""
	_focused_equip_slot.clear()
	_equip_view.visible = (tab_name == "equip")
	_inv_view.visible = (tab_name == "inventory")
	_style_tab_btn(_tab_equip_btn, tab_name == "equip")
	_style_tab_btn(_tab_inv_btn, tab_name == "inventory")
	if tab_name == "equip":
		_picker_target_kind = ""
		_picker_target_index = -1
	_refresh_all()


func _switch_category(cat: String) -> void:
	active_category = cat
	_detail_feedback.text = ""
	_refresh_inventory_grid()


func _cycle_subtab(step: int) -> void:
	var idx: int = INV_CATEGORIES.find(active_category)
	if idx < 0:
		idx = 0
	var next_idx: int = posmod(idx + step, INV_CATEGORIES.size())
	_switch_category(INV_CATEGORIES[next_idx])


func _try_instant_unequip_focused() -> bool:
	if _focused_equip_slot.is_empty():
		return false
	var item_id: String = str(_focused_equip_slot.get("item_id", ""))
	if item_id.is_empty():
		return false
	var kind: String = str(_focused_equip_slot.get("kind", ""))
	var idx: int = int(_focused_equip_slot.get("index", -1))
	var bname: String = str(_focused_equip_slot.get("btn_name", ""))
	_unequip_equip_slot(kind, idx, bname)
	return true


func _unequip_equip_slot(kind: String, idx: int, bname: String) -> void:
	var prev_id: String = _get_equip_slot_item_id(kind, idx)
	if prev_id.is_empty():
		return
	var info: Dictionary = ItemCatalogScript.get_item(prev_id)
	var label: String = str(info.get("name", prev_id))
	_restore_focus_btn_name = bname
	match kind:
		"rh": GameState.unequip_right_hand(idx)
		"lh": GameState.unequip_left_hand(idx)
		"quick": GameState.unequip_quick_item(idx)
		"head", "chest", "shoulders", "legs": GameState.unequip_armor(kind)
	_detail_feedback.text = "Disequipaggiato: %s" % label


func _get_equip_slot_item_id(kind: String, idx: int) -> String:
	match kind:
		"rh": return str(GameState.right_hand_slots[idx]) if idx >= 0 and idx < GameState.right_hand_slots.size() else ""
		"lh": return str(GameState.left_hand_slots[idx]) if idx >= 0 and idx < GameState.left_hand_slots.size() else ""
		"quick": return str(GameState.quick_item_slots[idx]) if idx >= 0 and idx < GameState.quick_item_slots.size() else ""
		"head", "chest", "shoulders", "legs": return str(GameState.equipped_armor.get(kind, ""))
	return ""


func _refresh_all() -> void:
	_refresh_header_stats()
	if active_tab == "equip":
		_refresh_equip_tab()
	else:
		_refresh_inventory_grid()
	_refresh_detail_card(selected_item_id, false)


func _refresh_header_stats() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	var w: float = 0.0
	var mx: float = GameState.get_calculated_max_equip_load()
	var pct: int = 0
	var tier: String = "Medium Roll"
	var def_v: float = 0.0
	if player != null and player.has_method("get_equipment"):
		var eq = player.call("get_equipment")
		w = float(eq.call("get_total_weight"))
		mx = float(eq.call("get_max_equip_load"))
		pct = int(roundf(float(eq.call("get_equip_load_ratio")) * 100.0))
		tier = str(eq.call("get_roll_tier_name"))
		def_v = float(eq.call("get_total_defense"))
	_header_stats_label.text = "Lv.%d  |  Anime: %d  |  Dif: %.0f  |  Carico: %.1f/%.1f (%d%% — %s)" % [
		GameState.level, GameState.souls, def_v, w, mx, pct, tier
	]


# --- TAB 1: EQUIPAGGIAMENTO ---
func _refresh_equip_tab() -> void:
	UIThemeScript.clear_children(_equip_slots_box)

	var first_btn: Button = null
	var focus_target: Button = null

	_equip_slots_box.add_child(UIThemeScript.make_label("MANO DESTRA (2 Slot — D-Pad Destra)", 14, Color(0.92, 0.78, 0.46)))
	var rh_row: HBoxContainer = HBoxContainer.new()
	rh_row.add_theme_constant_override("separation", 12)
	_equip_slots_box.add_child(rh_row)
	for i: int in range(2):
		var iid: String = str(GameState.right_hand_slots[i])
		var b: Button = _make_slot_tile("EquipSlot_rh_%d" % i, "DX %d" % (i + 1), iid, "sword", "rh", i)
		rh_row.add_child(b)
		if first_btn == null:
			first_btn = b
		if b.name == _restore_focus_btn_name:
			focus_target = b

	_equip_slots_box.add_child(UIThemeScript.make_label("MANO SINISTRA / SCUDI (2 Slot — D-Pad Sinistra)", 14, Color(0.92, 0.78, 0.46)))
	var lh_row: HBoxContainer = HBoxContainer.new()
	lh_row.add_theme_constant_override("separation", 12)
	_equip_slots_box.add_child(lh_row)
	for i: int in range(2):
		var iid: String = str(GameState.left_hand_slots[i])
		var b: Button = _make_slot_tile("EquipSlot_lh_%d" % i, "SX %d" % (i + 1), iid, "shield", "lh", i)
		lh_row.add_child(b)
		if b.name == _restore_focus_btn_name:
			focus_target = b

	_equip_slots_box.add_child(UIThemeScript.make_label("ARMATURA (4 Slot)", 14, Color(0.92, 0.78, 0.46)))
	var ar_row: HBoxContainer = HBoxContainer.new()
	ar_row.add_theme_constant_override("separation", 12)
	_equip_slots_box.add_child(ar_row)
	var armor_defs: Array = [
		["head", "Testa", "helm"],
		["chest", "Busto", "chest"],
		["shoulders", "Spalle", "shoulders"],
		["legs", "Gambali", "legs"],
	]
	for ad: Array in armor_defs:
		var sl: String = str(ad[0])
		var iid: String = str(GameState.equipped_armor.get(sl, ""))
		var b: Button = _make_slot_tile("EquipSlot_" + sl, str(ad[1]), iid, str(ad[2]), sl, -1)
		ar_row.add_child(b)
		if b.name == _restore_focus_btn_name:
			focus_target = b

	_equip_slots_box.add_child(UIThemeScript.make_label("RICHIAMO RAPIDO OGGETTI (5 Slot — D-Pad Giù, usa con X / R)", 14, Color(0.92, 0.78, 0.46)))
	var q_row: HBoxContainer = HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 10)
	_equip_slots_box.add_child(q_row)
	for i: int in range(5):
		var iid: String = str(GameState.quick_item_slots[i])
		var b: Button = _make_slot_tile("EquipSlot_q_%d" % i, "Q%d" % (i + 1), iid, "flask", "quick", i)
		q_row.add_child(b)
		if b.name == _restore_focus_btn_name:
			focus_target = b

	if selected_item_id.is_empty():
		selected_item_id = str(GameState.right_hand_slots[0])

	var target: Button = focus_target if focus_target != null else first_btn
	_restore_focus_btn_name = ""
	if target != null:
		target.grab_focus()


func _make_slot_tile(btn_name: String, slot_label: String, item_id: String, empty_kind: String, target_kind: String, target_idx: int) -> Button:
	var btn: Button = Button.new()
	btn.name = btn_name
	btn.custom_minimum_size = Vector2(118, 122)
	var is_filled: bool = not item_id.is_empty()
	_style_tile_btn(btn, is_filled, false)

	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	btn.add_child(v)

	var tag: Label = UIThemeScript.make_label(slot_label, 12, Color(0.78, 0.76, 0.68))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tag)

	var tex_rect: TextureRect = TextureRect.new()
	tex_rect.texture = ItemIconFactoryScript.get_icon(item_id) if is_filled else ItemIconFactoryScript.get_empty_slot_icon(empty_kind)
	tex_rect.custom_minimum_size = Vector2(68, 68)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tex_rect)

	var short_name: String = "Vuoto"
	if is_filled:
		var info: Dictionary = ItemCatalogScript.get_item(item_id)
		short_name = str(info.get("short_name", info.get("name", item_id)))
	var nm: Label = UIThemeScript.make_label(short_name, 12, Color(0.95, 0.90, 0.76) if is_filled else Color(0.55, 0.55, 0.60))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)

	var on_enter: Callable = func() -> void:
		_focused_equip_slot = { "kind": target_kind, "index": target_idx, "item_id": item_id, "btn_name": btn_name }
		_preview_item(item_id)
	btn.mouse_entered.connect(on_enter)
	btn.focus_entered.connect(on_enter)
	btn.pressed.connect(func() -> void: _on_equip_slot_clicked(target_kind, target_idx, slot_label))
	btn.gui_input.connect(func(ev: InputEvent) -> void:
		if is_filled and ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				_unequip_equip_slot(target_kind, target_idx, btn_name)
				btn.accept_event()
	)
	return btn


func _on_equip_slot_clicked(target_kind: String, target_idx: int, slot_label: String) -> void:
	_picker_target_kind = target_kind
	_picker_target_index = target_idx
	if target_kind == "rh" or target_kind == "lh":
		active_category = "weapons"
	elif target_kind == "quick":
		active_category = "items"
	else:
		active_category = "armor"
	active_tab = "inventory"
	_focused_equip_slot.clear()
	_equip_view.visible = false
	_inv_view.visible = true
	_style_tab_btn(_tab_equip_btn, false)
	_style_tab_btn(_tab_inv_btn, true)
	_picker_banner.text = "Seleziona un oggetto per lo slot: %s (B per annullare)" % slot_label
	_picker_banner.visible = true
	_refresh_inventory_grid()


# --- TAB 2: INVENTARIO (GRIGLIA) ---
func _refresh_inventory_grid() -> void:
	UIThemeScript.clear_children(_item_grid)
	_style_cat_btn(_cat_weapons_btn, active_category == "weapons")
	_style_cat_btn(_cat_armor_btn, active_category == "armor")
	_style_cat_btn(_cat_items_btn, active_category == "items")
	_picker_banner.visible = not _picker_target_kind.is_empty()

	var owned_ids: Array[String] = _get_owned_ids_for_category(active_category)
	var first_tile: Button = null
	for iid: String in owned_ids:
		var info: Dictionary = ItemCatalogScript.get_item(iid)
		if info.is_empty():
			continue
		var tile: Button = _make_inventory_tile(iid, info)
		_item_grid.add_child(tile)
		if first_tile == null:
			first_tile = tile

	if owned_ids.size() > 0 and (selected_item_id.is_empty() or not owned_ids.has(selected_item_id)):
		selected_item_id = owned_ids[0]
	elif owned_ids.is_empty():
		selected_item_id = ""
	_refresh_detail_card(selected_item_id, false)
	if first_tile != null:
		first_tile.grab_focus()


func _get_owned_ids_for_category(cat: String) -> Array[String]:
	var out: Array[String] = []
	if cat == "weapons":
		for wid: String in GameState.owned_weapon_ids:
			if _picker_target_kind.is_empty() or ItemCatalogScript.can_equip_in_slot(wid, _picker_target_kind):
				out.append(wid)
	elif cat == "armor":
		for aid: String in GameState.owned_armor_ids:
			if _picker_target_kind.is_empty() or ItemCatalogScript.can_equip_in_slot(aid, _picker_target_kind):
				out.append(aid)
	elif cat == "items":
		var cand: Array[String] = ["flask"]
		for iid: String in GameState.inventory.keys():
			if int(GameState.inventory[iid]) > 0:
				var info: Dictionary = ItemCatalogScript.get_item(iid)
				if not info.is_empty() and str(info["tab"]) == "items" and not cand.has(iid):
					cand.append(iid)
		for iid: String in cand:
			if _picker_target_kind.is_empty() or ItemCatalogScript.can_equip_in_slot(iid, _picker_target_kind):
				out.append(iid)
	return out


func _make_inventory_tile(item_id: String, info: Dictionary) -> Button:
	var btn: Button = Button.new()
	btn.name = "InvTile_" + item_id
	btn.custom_minimum_size = Vector2(114, 114)
	var badge_txt: String = GameState.get_equipped_badge(item_id)
	var is_eq: bool = not badge_txt.is_empty()
	_style_tile_btn(btn, is_eq, item_id == selected_item_id)

	var icon: TextureRect = TextureRect.new()
	icon.texture = ItemIconFactoryScript.get_icon(item_id)
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -33; icon.offset_right = 33
	icon.offset_top = -38; icon.offset_bottom = 28
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(icon)

	var short_lbl: Label = UIThemeScript.make_label(str(info.get("short_name", info.get("name", item_id))), 12, UIThemeScript.TEXT_PRIMARY)
	short_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	short_lbl.offset_left = 4; short_lbl.offset_right = -4
	short_lbl.offset_top = -22; short_lbl.offset_bottom = -4
	short_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short_lbl.clip_text = true
	short_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	short_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(short_lbl)

	if is_eq:
		var dot_panel: PanelContainer = UIThemeScript.make_panel(Color(0.86, 0.64, 0.16, 0.98), Color(1.0, 0.88, 0.45), 2, 0, 8)
		dot_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot_panel.offset_left = -42; dot_panel.offset_right = -5
		dot_panel.offset_top = 5; dot_panel.offset_bottom = 26
		dot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dl: Label = UIThemeScript.make_label(badge_txt, 11, Color(0.08, 0.06, 0.02))
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_panel.add_child(dl)
		btn.add_child(dot_panel)

	if item_id == "flask":
		var pl: Node = get_tree().get_first_node_in_group("player")
		var fc: int = int(pl.get("flask_charges")) if pl != null else 5
		var fm: int = int(pl.get("max_flasks")) if pl != null else 5
		btn.add_child(_make_qty_label("%d/%d" % [fc, fm]))
	elif str(info["tab"]) == "items":
		var qty: int = GameState.get_item_count(item_id)
		if qty > 0:
			btn.add_child(_make_qty_label("x%d" % qty))

	btn.mouse_entered.connect(func() -> void: _preview_item(item_id))
	btn.focus_entered.connect(func() -> void: _preview_item(item_id))
	btn.pressed.connect(func() -> void: _on_item_tile_pressed(item_id))
	return btn


func _make_qty_label(txt: String) -> Label:
	var l: Label = UIThemeScript.make_label(txt, 12, Color(0.98, 0.92, 0.62))
	l.position = Vector2(7, 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _preview_item(item_id: String) -> void:
	if item_id.is_empty():
		_detail_name.text = "Slot Vuoto"
		_detail_cat.text = ""
		_detail_icon.texture = ItemIconFactoryScript.get_empty_slot_icon("empty")
		_detail_stats.text = "Nessun oggetto equipaggiato."
		_detail_desc.text = "Clicca lo slot per scegliere un oggetto dall'inventario."
		UIThemeScript.clear_children(_detail_action_box)
		return
	selected_item_id = item_id
	_refresh_detail_card(item_id, false)


func _on_item_tile_pressed(item_id: String) -> void:
	selected_item_id = item_id
	_detail_feedback.text = ""
	_refresh_detail_card(item_id, true)


func _refresh_detail_card(item_id: String, show_actions: bool) -> void:
	UIThemeScript.clear_children(_detail_action_box)
	if item_id.is_empty():
		_detail_name.text = "Seleziona un oggetto"
		_detail_cat.text = ""
		_detail_icon.texture = ItemIconFactoryScript.get_empty_slot_icon("empty")
		_detail_stats.text = ""
		_detail_desc.text = "Passa sopra un oggetto per vedere statistiche e descrizione."
		return

	var info: Dictionary = ItemCatalogScript.get_item(item_id)
	if info.is_empty():
		return

	var eq_badge: String = GameState.get_equipped_badge(item_id)
	_detail_name.text = str(info["name"]) + (("  [EQUIP: %s]" % eq_badge) if not eq_badge.is_empty() else "")
	_detail_cat.text = _equip_type_label(str(info["equip_type"]))
	_detail_icon.texture = ItemIconFactoryScript.get_icon(item_id)
	_detail_stats.text = str(info["stats"])
	_detail_desc.text = str(info["description"])

	if not show_actions and active_tab == "equip":
		return

	var etype: String = str(info["equip_type"])
	var can_rh: bool = bool(info.get("can_equip_right", false))
	var can_lh: bool = bool(info.get("can_equip_left", false))
	var first_action_btn: Button = null

	if can_rh or can_lh:
		if _picker_target_kind == "rh" and can_rh and _picker_target_index >= 0:
			first_action_btn = _add_action_btn("ActionEquipTarget", "Equipaggia in Mano DX %d" % (_picker_target_index + 1), func() -> void:
				GameState.equip_right_hand(_picker_target_index, item_id)
				_finish_picker("Equipaggiato in Mano DX %d: %s" % [_picker_target_index + 1, str(info["name"])])
			)
		elif _picker_target_kind == "lh" and can_lh and _picker_target_index >= 0:
			first_action_btn = _add_action_btn("ActionEquipTarget", "Equipaggia in Mano SX %d" % (_picker_target_index + 1), func() -> void:
				GameState.equip_left_hand(_picker_target_index, item_id)
				_finish_picker("Equipaggiato in Mano SX %d: %s" % [_picker_target_index + 1, str(info["name"])])
			)
		else:
			if can_rh:
				var rh_row: HBoxContainer = HBoxContainer.new()
				rh_row.add_theme_constant_override("separation", 8)
				_detail_action_box.add_child(rh_row)
				for i: int in range(2):
					var b: Button = _make_action_btn("ActionEquipRH_%d" % i, "Mano DX %d" % (i + 1), func() -> void:
						GameState.equip_right_hand(i, item_id)
						_detail_feedback.text = "Equipaggiato in Mano DX %d!" % (i + 1)
					, true)
					rh_row.add_child(b)
					if first_action_btn == null:
						first_action_btn = b
			if can_lh:
				var lh_row: HBoxContainer = HBoxContainer.new()
				lh_row.add_theme_constant_override("separation", 8)
				_detail_action_box.add_child(lh_row)
				for i: int in range(2):
					var b: Button = _make_action_btn("ActionEquipLH_%d" % i, "Mano SX %d" % (i + 1), func() -> void:
						GameState.equip_left_hand(i, item_id)
						_detail_feedback.text = "Equipaggiato in Mano SX %d!" % (i + 1)
					, true)
					lh_row.add_child(b)
					if first_action_btn == null:
						first_action_btn = b
	elif etype in ["head", "chest", "shoulders", "legs"]:
		var already_eq: bool = (str(GameState.equipped_armor.get(etype, "")) == item_id)
		if already_eq:
			first_action_btn = _add_action_btn("ActionUnequipButton", "Rimuovi Armatura", func() -> void:
				GameState.unequip_armor(etype)
				_detail_feedback.text = "Rimosso: " + str(info["name"])
			)
		else:
			first_action_btn = _add_action_btn("ActionEquipButton", "Equipaggia", func() -> void:
				GameState.equip_armor(etype, item_id)
				if _picker_target_kind == etype:
					_finish_picker("Equipaggiato: " + str(info["name"]))
				else:
					_detail_feedback.text = "Equipaggiato: " + str(info["name"])
			)
	elif etype == "consumable":
		if _picker_target_kind == "quick" and _picker_target_index >= 0:
			first_action_btn = _add_action_btn("ActionEquipTarget", "Metti in Slot Rapido Q%d" % (_picker_target_index + 1), func() -> void:
				GameState.equip_quick_item(_picker_target_index, item_id)
				_finish_picker("Assegnato a Q%d: %s" % [_picker_target_index + 1, str(info["name"])])
			)
		else:
			var q_row: HBoxContainer = HBoxContainer.new()
			q_row.add_theme_constant_override("separation", 6)
			_detail_action_box.add_child(q_row)
			for i: int in range(5):
				var qb: Button = _make_action_btn("QuickAssign_%d" % i, "Q%d" % (i + 1), func() -> void:
					GameState.equip_quick_item(i, item_id)
					_detail_feedback.text = "Assegnato a Slot Rapido Q%d!" % (i + 1)
				, true)
				qb.custom_minimum_size = Vector2(54, 36)
				q_row.add_child(qb)
				if first_action_btn == null:
					first_action_btn = qb

	if not eq_badge.is_empty() and not (etype in ["head", "chest", "shoulders", "legs"]):
		_add_action_btn("ActionUnequipItem", "Disequipaggia", func() -> void:
			_unequip_item_everywhere(item_id)
			_detail_feedback.text = "Disequipaggiato: " + str(info["name"])
		)

	_add_action_btn("ActionExamineButton", "Esamina", func() -> void:
		_detail_feedback.text = "Esaminato: %s — %s" % [str(info["name"]), str(info["description"])]
	)

	if show_actions and first_action_btn != null:
		first_action_btn.grab_focus()


func _unequip_item_everywhere(item_id: String) -> void:
	for i: int in range(GameState.right_hand_slots.size()):
		if GameState.right_hand_slots[i] == item_id:
			GameState.unequip_right_hand(i)
	for i: int in range(GameState.left_hand_slots.size()):
		if GameState.left_hand_slots[i] == item_id:
			GameState.unequip_left_hand(i)
	for i: int in range(GameState.quick_item_slots.size()):
		if GameState.quick_item_slots[i] == item_id:
			GameState.unequip_quick_item(i)


func _finish_picker(msg: String) -> void:
	_picker_target_kind = ""
	_picker_target_index = -1
	_picker_banner.visible = false
	_switch_tab("equip")
	_detail_feedback.text = msg


func _add_action_btn(bname: String, txt: String, cb: Callable) -> Button:
	var is_eq_action: bool = bname.begins_with("ActionEquip")
	var is_unequip: bool = bname.begins_with("ActionUnequip")
	var b: Button = _make_action_btn(bname, txt, cb, is_eq_action, is_unequip)
	_detail_action_box.add_child(b)
	return b


func _make_action_btn(bname: String, txt: String, cb: Callable, is_eq: bool = false, is_danger: bool = false) -> Button:
	var b: Button = Button.new()
	b.name = bname
	b.text = txt
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: Color = UIThemeScript.BG_BTN_CONFIRM if is_eq else (UIThemeScript.BG_BTN_DANGER if is_danger else UIThemeScript.BG_BTN)
	var border: Color = UIThemeScript.BORDER_CONFIRM if is_eq else (UIThemeScript.BORDER_DANGER if is_danger else UIThemeScript.BORDER_SUBTLE)
	UIThemeScript.style_button(b, bg, border, 6, 14)
	b.pressed.connect(cb)
	return b


func _equip_type_label(et: String) -> String:
	match et:
		"weapon": return "Arma (Mano DX o SX)"
		"rh_weapon": return "Arma Pesante / Arco (Solo Mano DX)"
		"lh_shield": return "Scudo (Solo Mano SX)"
		"head": return "Armatura — Testa"
		"chest": return "Armatura — Busto"
		"shoulders": return "Armatura — Spallacci"
		"legs": return "Armatura — Gambali"
		"consumable": return "Oggetto di Richiamo Rapido"
		"material": return "Oggetto / Potenziamento"
	return et


# --- UI BUILD (1080p) ---
func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "InventoryRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.022, 0.03, 0.68)
	root.add_child(_backdrop)

	_panel = UIThemeScript.make_panel(UIThemeScript.BG_PANEL, UIThemeScript.BORDER_GOLD, 20, 2, 8)
	_panel.name = "InventoryPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -630; _panel.offset_right = 630
	_panel.offset_top = -370; _panel.offset_bottom = 370
	root.add_child(_panel)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 14)
	_panel.add_child(main_v)

	# Header Tabs + Stats Strip
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	main_v.add_child(hdr)

	_tab_equip_btn = UIThemeScript.make_button("TabEquipButton", "EQUIPAGGIAMENTO", Vector2(220, 42), 15)
	_tab_equip_btn.pressed.connect(func() -> void: _switch_tab("equip"))
	hdr.add_child(_tab_equip_btn)

	_tab_inv_btn = UIThemeScript.make_button("TabInventoryButton", "INVENTARIO", Vector2(190, 42), 15)
	_tab_inv_btn.pressed.connect(func() -> void: _switch_tab("inventory"))
	hdr.add_child(_tab_inv_btn)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)

	_header_stats_label = UIThemeScript.make_label("", 15, Color(0.88, 0.86, 0.78))
	_header_stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(_header_stats_label)

	# Split: Left (Equip or Inventory Grid) + Right (Detail Card)
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 20)
	main_v.add_child(split)

	var left_wrap: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_SUBPANEL, UIThemeScript.BORDER_SUBTLE, 16, 1, 6)
	left_wrap.custom_minimum_size = Vector2(740, 560)
	left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left_wrap)

	_equip_view = VBoxContainer.new()
	_equip_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_equip_view.add_theme_constant_override("separation", 12)
	left_wrap.add_child(_equip_view)

	_equip_slots_box = VBoxContainer.new()
	_equip_slots_box.add_theme_constant_override("separation", 10)
	_equip_view.add_child(_equip_slots_box)

	_inv_view = VBoxContainer.new()
	_inv_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_view.add_theme_constant_override("separation", 12)
	_inv_view.visible = false
	left_wrap.add_child(_inv_view)

	_picker_banner = UIThemeScript.make_label("", 14, Color(0.45, 0.96, 0.72))
	_picker_banner.visible = false
	_inv_view.add_child(_picker_banner)

	var cat_row: HBoxContainer = HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 10)
	_inv_view.add_child(cat_row)

	_cat_weapons_btn = UIThemeScript.make_button("CatBtn_weapons", "Armi & Scudi", Vector2(158, 38), 14)
	_cat_weapons_btn.pressed.connect(func() -> void: _switch_category("weapons"))
	cat_row.add_child(_cat_weapons_btn)

	_cat_armor_btn = UIThemeScript.make_button("CatBtn_armor", "Armature", Vector2(138, 38), 14)
	_cat_armor_btn.pressed.connect(func() -> void: _switch_category("armor"))
	cat_row.add_child(_cat_armor_btn)

	_cat_items_btn = UIThemeScript.make_button("CatBtn_items", "Oggetti", Vector2(126, 38), 14)
	_cat_items_btn.pressed.connect(func() -> void: _switch_category("items"))
	cat_row.add_child(_cat_items_btn)

	var sub_hint: Label = UIThemeScript.make_label("LT / RT", 12, UIThemeScript.TEXT_MUTED)
	sub_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cat_row.add_child(sub_hint)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inv_view.add_child(scroll)

	_item_grid = GridContainer.new()
	_item_grid.name = "InventoryGrid"
	_item_grid.columns = 5
	_item_grid.add_theme_constant_override("h_separation", 14)
	_item_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_item_grid)

	# Right Detail Card
	var right_card: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_SUBPANEL, UIThemeScript.BORDER_SUBTLE, 18, 1, 6)
	right_card.custom_minimum_size = Vector2(440, 560)
	split.add_child(right_card)

	var dbox: VBoxContainer = VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 10)
	right_card.add_child(dbox)

	_detail_name = UIThemeScript.make_label("Seleziona un oggetto", 21, UIThemeScript.TEXT_GOLD)
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dbox.add_child(_detail_name)

	_detail_cat = UIThemeScript.make_label("", 13, Color(0.68, 0.78, 0.90))
	dbox.add_child(_detail_cat)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(104, 104)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dbox.add_child(_detail_icon)

	_detail_stats = UIThemeScript.make_label("", 14, Color(0.94, 0.88, 0.68))
	_detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dbox.add_child(_detail_stats)

	_detail_desc = UIThemeScript.make_label("", 15, Color(0.86, 0.88, 0.92))
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dbox.add_child(_detail_desc)

	_detail_action_box = VBoxContainer.new()
	_detail_action_box.name = "DetailActions"
	_detail_action_box.add_theme_constant_override("separation", 7)
	dbox.add_child(_detail_action_box)

	_detail_feedback = UIThemeScript.make_label("", 13, UIThemeScript.TEXT_GOOD)
	_detail_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dbox.add_child(_detail_feedback)

	# Footer
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	main_v.add_child(foot)
	var hint: Label = UIThemeScript.make_label("LB/RB: Schede  |  LT/RT: Sottoschede  |  X / Click DX: Disequipaggia  |  B: Chiudi  |  ● = Equipaggiato", 13, UIThemeScript.TEXT_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(hint)

	_close_button = UIThemeScript.make_button("CloseInventoryButton", "Chiudi (B / Esc)", Vector2(200, 42), 14)
	_close_button.pressed.connect(close_inventory)
	_close_button.focus_entered.connect(func() -> void: _focused_equip_slot.clear())
	foot.add_child(_close_button)


func _style_tab_btn(b: Button, active: bool) -> void:
	UIThemeScript.style_button(
		b,
		UIThemeScript.BG_BTN_ACTIVE if active else UIThemeScript.BG_BTN,
		UIThemeScript.BORDER_GOLD_BRIGHT if active else UIThemeScript.BORDER_SUBTLE,
		8, 15
	)


func _style_cat_btn(b: Button, active: bool) -> void:
	UIThemeScript.style_button(
		b,
		Color(0.18, 0.16, 0.10, 0.98) if active else UIThemeScript.BG_BTN,
		Color(0.88, 0.70, 0.30) if active else UIThemeScript.BORDER_SUBTLE,
		6, 14
	)


func _style_tile_btn(b: Button, is_eq: bool, is_sel: bool) -> void:
	var border: Color = Color(0.95, 0.76, 0.30) if is_eq else (Color(0.72, 0.66, 0.48) if is_sel else Color(0.36, 0.34, 0.30))
	var bg: Color = Color(0.14, 0.13, 0.10, 0.98) if is_eq else Color(0.095, 0.10, 0.13, 0.96)
	UIThemeScript.style_button(b, bg, border, 5, 13)
