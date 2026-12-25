class_name NPCInteractionUI
extends CanvasLayer

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var is_open: bool = false
var mode: String = "closed" # closed | dialogue | shop
var current_npc_name: String = ""

var _current_npc: Node
var _interactor: Node
var _active_stage: Resource = null
var _quick_mode: bool = false
var _quick_speaker: String = ""
var _quick_role: String = ""
var _active_lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0
var _shop_items: Array[Resource] = []
var _selected_item_index: int = 0

var _backdrop: ColorRect
var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _role_label: Label
var _dialogue_text_label: Label
var _line_counter_label: Label
var _continue_button: Button
var _merchant_choice_row: HBoxContainer
var _open_shop_button: Button
var _talk_again_button: Button
var _leave_button: Button

var _shop_panel: PanelContainer
var _shop_title_label: Label
var _shop_souls_label: Label
var _shop_greeting_label: Label
var _item_list_box: VBoxContainer
var _item_buttons: Array[Button] = []
var _item_title_label: Label
var _item_category_label: Label
var _item_desc_label: Label
var _item_meta_label: Label
var _shop_status_label: Label
var _buy_button: Button
var _back_to_dialogue_button: Button
var _close_shop_button: Button


func _ready() -> void:
	layer = 20
	add_to_group("npc_interaction_ui")
	_build_ui()
	GameState.souls_changed.connect(_on_souls_changed)
	_close_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		if mode == "shop":
			_return_to_dialogue()
		else:
			_close_ui()
		get_viewport().set_input_as_handled()


func open_npc(npc: Node, interactor: Node) -> void:
	if GameState.is_ui_open or npc == null:
		return
	var data: Resource = npc.get("npc_data") as Resource
	if data == null:
		return

	_quick_mode = false
	_active_stage = null
	_current_npc = npc
	_interactor = interactor
	current_npc_name = str(data.get("display_name"))
	is_open = true
	GameState.set_ui_open(true)
	_backdrop.visible = true

	var matched_stage: Resource = _find_matching_stage(data)
	if matched_stage != null:
		_active_stage = matched_stage
		_active_lines = matched_stage.get("lines") as PackedStringArray
	else:
		var npc_id: String = str(data.get("npc_id"))
		var talked_flag: String = "npc_met_" + npc_id
		var greeting_val: PackedStringArray = data.get("greeting_lines") as PackedStringArray
		var repeat_val: PackedStringArray = data.get("repeat_lines") as PackedStringArray

		if GameState.has_flag(talked_flag) and repeat_val.size() > 0:
			_active_lines = repeat_val
		elif greeting_val.size() > 0:
			_active_lines = greeting_val
			GameState.set_flag(talked_flag, true)
		else:
			_active_lines = PackedStringArray(["..."])

	_line_index = 0
	_show_dialogue_mode()


func open_quick_dialogue(speaker_name: String, role_title: String, lines: PackedStringArray) -> void:
	if GameState.is_ui_open or lines.is_empty():
		return
	_quick_mode = true
	_active_stage = null
	_current_npc = null
	_interactor = null
	_quick_speaker = speaker_name
	_quick_role = role_title
	current_npc_name = speaker_name
	_active_lines = lines
	_line_index = 0
	is_open = true
	GameState.set_ui_open(true)
	_backdrop.visible = true
	_show_dialogue_mode()


func _find_matching_stage(data: Resource) -> Resource:
	var stages_val: Variant = data.get("dialogue_stages")
	if not (stages_val is Array):
		return null
	for entry: Variant in (stages_val as Array):
		if not (entry is Resource):
			continue
		var st: Resource = entry as Resource
		var req: String = str(st.get("required_flag"))
		var forb: String = str(st.get("forbidden_flag"))
		var st_lines: PackedStringArray = st.get("lines") as PackedStringArray
		if st_lines.is_empty():
			continue
		if not req.is_empty() and not GameState.has_flag(req):
			continue
		if not forb.is_empty() and GameState.has_flag(forb):
			continue
		return st
	return null


func _apply_active_stage_rewards() -> void:
	if _active_stage == null:
		return
	var st: Resource = _active_stage
	_active_stage = null
	var flag_after: String = str(st.get("set_flag_after"))
	if not flag_after.is_empty():
		GameState.set_flag(flag_after, true)
	var r_souls: int = int(st.get("reward_souls"))
	var r_item: String = str(st.get("reward_item_id"))
	var r_count: int = maxi(1, int(st.get("reward_item_count")))
	if r_souls > 0:
		GameState.add_souls(r_souls)
	if not r_item.is_empty():
		GameState.add_item(r_item, r_count)
	if r_souls > 0 or not r_item.is_empty():
		var parts: Array[String] = []
		if r_souls > 0:
			parts.append("+%d Anime" % r_souls)
		if not r_item.is_empty():
			parts.append("%s x%d" % [r_item, r_count])
		GameState.request_banner("RICOMPENSA RICEVUTA", ", ".join(parts), Color(0.95, 0.84, 0.42), 2.4)


func _show_dialogue_mode() -> void:
	mode = "dialogue"
	_shop_panel.visible = false
	_dialogue_panel.visible = true

	if _quick_mode or _current_npc == null:
		_speaker_label.text = _quick_speaker
		_role_label.text = _quick_role
	else:
		var data: Resource = _current_npc.get("npc_data") as Resource
		_speaker_label.text = str(data.get("display_name"))
		_role_label.text = str(data.get("role_title"))
	_role_label.visible = not _role_label.text.is_empty()
	_refresh_dialogue_line()


func _refresh_dialogue_line() -> void:
	var total: int = maxi(1, _active_lines.size())
	_line_index = clampi(_line_index, 0, total - 1)
	_dialogue_text_label.text = _active_lines[_line_index]
	_line_counter_label.text = "%d / %d" % [_line_index + 1, total]

	var is_last_line: bool = (_line_index >= total - 1)
	var is_merch: bool = false
	if (not _quick_mode) and _current_npc != null:
		var data: Resource = _current_npc.get("npc_data") as Resource
		is_merch = bool(data.get("is_merchant"))

	if is_last_line and _active_stage != null:
		_apply_active_stage_rewards()

	if is_last_line and is_merch:
		_continue_button.visible = false
		_merchant_choice_row.visible = true
		_open_shop_button.grab_focus()
	else:
		_merchant_choice_row.visible = false
		_continue_button.visible = true
		_continue_button.text = "Chiudi" if is_last_line else "Continua"
		_continue_button.grab_focus()


func _on_continue_pressed() -> void:
	if _line_index < _active_lines.size() - 1:
		_line_index += 1
		_refresh_dialogue_line()
	else:
		_apply_active_stage_rewards()
		_close_ui()


func _on_talk_again_pressed() -> void:
	if _current_npc == null:
		return
	var data: Resource = _current_npc.get("npc_data") as Resource
	var greeting_val: PackedStringArray = data.get("greeting_lines") as PackedStringArray
	if greeting_val.size() > 0:
		_active_lines = greeting_val
	_line_index = 0
	_refresh_dialogue_line()


func _on_open_shop_pressed() -> void:
	var data: Resource = _current_npc.get("npc_data") as Resource
	mode = "shop"
	_dialogue_panel.visible = false
	_shop_panel.visible = true

	_shop_title_label.text = "MERCANZIA — " + str(data.get("display_name"))
	_shop_greeting_label.text = str(data.get("shop_greeting"))
	_shop_status_label.text = ""
	_refresh_souls_label()

	_shop_items.clear()
	var items_val: Variant = data.get("shop_items")
	if items_val is Array:
		for item_res: Variant in (items_val as Array):
			if item_res is Resource:
				_shop_items.append(item_res as Resource)

	_selected_item_index = 0
	_rebuild_shop_item_buttons()
	_refresh_selected_item_details()

	if _item_buttons.size() > 0:
		_item_buttons[0].grab_focus()
	else:
		_close_shop_button.grab_focus()


func _return_to_dialogue() -> void:
	_show_dialogue_mode()


func _close_ui() -> void:
	if _current_npc != null and _current_npc.has_method("clear_interactor"):
		_current_npc.call("clear_interactor")
	_current_npc = null
	_interactor = null
	_active_stage = null
	_quick_mode = false
	current_npc_name = ""
	is_open = false
	mode = "closed"
	_backdrop.visible = false
	_dialogue_panel.visible = false
	_shop_panel.visible = false
	GameState.set_ui_open(false)


func _rebuild_shop_item_buttons() -> void:
	UIThemeScript.clear_children(_item_list_box)
	_item_buttons.clear()

	for i: int in range(_shop_items.size()):
		var item: Resource = _shop_items[i]
		var btn: Button = Button.new()
		btn.name = "ItemBtn_" + str(i)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(440, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.pressed.connect(_on_item_selected.bind(i))
		btn.focus_entered.connect(_on_item_selected.bind(i))
		UIThemeScript.style_button(btn, Color(0.11, 0.115, 0.145, 0.96), Color(0.45, 0.39, 0.28, 0.9), 8, 15)
		_item_list_box.add_child(btn)
		_item_buttons.append(btn)

	_refresh_item_button_texts()


func _refresh_item_button_texts() -> void:
	for i: int in range(_item_buttons.size()):
		if i >= _shop_items.size():
			break
		var item: Resource = _shop_items[i]
		var item_id: String = str(item.get("item_id"))
		var dname: String = str(item.get("display_name"))
		var price: int = int(item.get("price_souls"))
		var def_stock: int = int(item.get("stock"))
		var cur_stock: int = _get_item_stock(item_id, def_stock)
		var suffix: String = "ESAURITO" if cur_stock == 0 else "%d Anime" % price
		_item_buttons[i].text = "%s  —  %s" % [dname, suffix]


func _on_item_selected(idx: int) -> void:
	if idx < 0 or idx >= _shop_items.size():
		return
	_selected_item_index = idx
	_refresh_selected_item_details()


func _refresh_selected_item_details() -> void:
	if _shop_items.is_empty():
		_item_title_label.text = "Nessun oggetto in vendita"
		_item_category_label.text = ""
		_item_desc_label.text = ""
		_item_meta_label.text = ""
		_buy_button.disabled = true
		return

	var item: Resource = _shop_items[_selected_item_index]
	var item_id: String = str(item.get("item_id"))
	var price: int = int(item.get("price_souls"))
	var def_stock: int = int(item.get("stock"))
	var cur_stock: int = _get_item_stock(item_id, def_stock)
	var owned: int = GameState.get_item_count(item_id)

	_item_title_label.text = str(item.get("display_name"))
	_item_category_label.text = str(item.get("category"))
	_item_desc_label.text = str(item.get("description"))

	var stock_str: String = "Illimitata" if cur_stock < 0 else str(cur_stock)
	_item_meta_label.text = "Prezzo: %d Anime  |  Scorta: %s  |  Posseduti: %d" % [price, stock_str, owned]

	if cur_stock == 0:
		_buy_button.text = "Esaurito"
		_buy_button.disabled = true
	elif not GameState.can_afford(price):
		_buy_button.text = "Anime insufficienti (%d)" % price
		_buy_button.disabled = true
	else:
		_buy_button.text = "Acquista (%d Anime)" % price
		_buy_button.disabled = false


func _on_buy_pressed() -> void:
	if _shop_items.is_empty() or _current_npc == null:
		return
	var item: Resource = _shop_items[_selected_item_index]
	var item_id: String = str(item.get("item_id"))
	var dname: String = str(item.get("display_name"))
	var price: int = int(item.get("price_souls"))
	var def_stock: int = int(item.get("stock"))
	var cur_stock: int = _get_item_stock(item_id, def_stock)

	if cur_stock == 0:
		_set_shop_status("Scorta esaurita!", Color(0.95, 0.45, 0.45))
		return

	if not GameState.spend_souls(price):
		_set_shop_status("Anime insufficienti!", Color(0.95, 0.45, 0.45))
		return

	if _current_npc.has_method("consume_item_stock"):
		_current_npc.call("consume_item_stock", item_id, def_stock)
	GameState.add_item(item_id, 1)
	_apply_item_effect(item)
	_refresh_souls_label()
	_refresh_item_button_texts()
	_refresh_selected_item_details()
	_set_shop_status("Acquistato: %s (-%d Anime)" % [dname, price], Color(0.45, 0.95, 0.58))


func _apply_item_effect(item: Resource) -> void:
	if _interactor == null:
		return
	var eff_type: String = str(item.get("effect_type"))
	var eff_val: float = float(item.get("effect_value"))
	match eff_type:
		"add_flask_charge":
			if _interactor.has_method("add_max_flask_charge"):
				_interactor.call("add_max_flask_charge", maxi(1, int(roundf(eff_val))))
		"increase_max_hp":
			if _interactor.has_method("increase_max_hp"):
				_interactor.call("increase_max_hp", eff_val)
		"heal_full":
			if _interactor.has_method("heal_full"):
				_interactor.call("heal_full")


func _get_item_stock(item_id: String, default_stock: int) -> int:
	if _current_npc != null and _current_npc.has_method("get_item_stock"):
		return int(_current_npc.call("get_item_stock", item_id, default_stock))
	return default_stock


func _on_souls_changed(_new_amount: int, _delta: int) -> void:
	if mode == "shop":
		_refresh_souls_label()
		_refresh_selected_item_details()


func _refresh_souls_label() -> void:
	_shop_souls_label.text = "Anime: %d" % GameState.souls


func _set_shop_status(text: String, color: Color) -> void:
	_shop_status_label.text = text
	_shop_status_label.add_theme_color_override("font_color", color)


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "NPCUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.022, 0.03, 0.55)
	_backdrop.visible = false
	root.add_child(_backdrop)

	# --- DIALOGUE PANEL (bottom-center, 1080p) ---
	_dialogue_panel = UIThemeScript.make_panel(Color(0.06, 0.065, 0.088, 0.96), Color(0.68, 0.56, 0.34, 0.95), 22, 2, 8)
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.offset_left = -490
	_dialogue_panel.offset_right = 490
	_dialogue_panel.offset_top = -296
	_dialogue_panel.offset_bottom = -36
	_dialogue_panel.visible = false
	root.add_child(_dialogue_panel)

	var d_box: VBoxContainer = VBoxContainer.new()
	d_box.add_theme_constant_override("separation", 12)
	_dialogue_panel.add_child(d_box)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	d_box.add_child(header_row)

	_speaker_label = UIThemeScript.make_label("Nome NPC", 24, Color(0.95, 0.82, 0.52))
	header_row.add_child(_speaker_label)

	_role_label = UIThemeScript.make_label("Ruolo", 15, Color(0.72, 0.74, 0.82))
	_role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_role_label)

	var spacer_d: Control = Control.new()
	spacer_d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer_d)

	_line_counter_label = UIThemeScript.make_label("1 / 1", 14, Color(0.68, 0.68, 0.74))
	header_row.add_child(_line_counter_label)

	_dialogue_text_label = UIThemeScript.make_label("...", 19, Color(0.92, 0.92, 0.95))
	_dialogue_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text_label.custom_minimum_size = Vector2(900, 96)
	d_box.add_child(_dialogue_text_label)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.add_theme_constant_override("separation", 12)
	d_box.add_child(action_row)

	_continue_button = UIThemeScript.make_button("ContinueButton", "Continua", Vector2(160, 44), 16)
	_continue_button.pressed.connect(_on_continue_pressed)
	action_row.add_child(_continue_button)

	_merchant_choice_row = HBoxContainer.new()
	_merchant_choice_row.name = "MerchantChoices"
	_merchant_choice_row.add_theme_constant_override("separation", 12)
	_merchant_choice_row.visible = false
	action_row.add_child(_merchant_choice_row)

	_open_shop_button = UIThemeScript.make_button("OpenShopButton", "Apri Mercanzia", Vector2(180, 44), 16)
	_open_shop_button.pressed.connect(_on_open_shop_pressed)
	UIThemeScript.style_button(_open_shop_button, UIThemeScript.BG_BTN_ACTIVE, UIThemeScript.BORDER_GOLD_BRIGHT, 8, 16)
	_merchant_choice_row.add_child(_open_shop_button)

	_talk_again_button = UIThemeScript.make_button("TalkAgainButton", "Parla ancora", Vector2(160, 44), 16)
	_talk_again_button.pressed.connect(_on_talk_again_pressed)
	_merchant_choice_row.add_child(_talk_again_button)

	_leave_button = UIThemeScript.make_button("LeaveButton", "Congedati", Vector2(150, 44), 16)
	_leave_button.pressed.connect(_close_ui)
	_merchant_choice_row.add_child(_leave_button)

	# --- SHOP PANEL (center, 1080p) ---
	_shop_panel = UIThemeScript.make_panel(Color(0.055, 0.06, 0.082, 0.97), Color(0.75, 0.58, 0.30, 0.95), 24, 2, 8)
	_shop_panel.name = "ShopPanel"
	_shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	_shop_panel.offset_left = -550
	_shop_panel.offset_right = 550
	_shop_panel.offset_top = -280
	_shop_panel.offset_bottom = 280
	_shop_panel.visible = false
	root.add_child(_shop_panel)

	var s_box: VBoxContainer = VBoxContainer.new()
	s_box.add_theme_constant_override("separation", 14)
	_shop_panel.add_child(s_box)

	var s_header: HBoxContainer = HBoxContainer.new()
	s_box.add_child(s_header)

	_shop_title_label = UIThemeScript.make_label("MERCANZIA", 24, Color(0.95, 0.80, 0.46))
	s_header.add_child(_shop_title_label)

	var spacer_s: Control = Control.new()
	spacer_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_header.add_child(spacer_s)

	_shop_souls_label = UIThemeScript.make_label("Anime: 250", 20, UIThemeScript.TEXT_SOULS)
	s_header.add_child(_shop_souls_label)

	_shop_greeting_label = UIThemeScript.make_label("", 15, Color(0.78, 0.78, 0.84))
	_shop_greeting_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_box.add_child(_shop_greeting_label)

	var s_split: HBoxContainer = HBoxContainer.new()
	s_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s_split.add_theme_constant_override("separation", 22)
	s_box.add_child(s_split)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(490, 310)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s_split.add_child(scroll)

	_item_list_box = VBoxContainer.new()
	_item_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_item_list_box)

	var detail_panel: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_SUBPANEL, UIThemeScript.BORDER_SUBTLE, 18, 1, 6)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_split.add_child(detail_panel)

	var det_box: VBoxContainer = VBoxContainer.new()
	det_box.add_theme_constant_override("separation", 12)
	detail_panel.add_child(det_box)

	_item_title_label = UIThemeScript.make_label("", 22, UIThemeScript.TEXT_GOLD)
	det_box.add_child(_item_title_label)

	_item_category_label = UIThemeScript.make_label("", 14, Color(0.68, 0.78, 0.9))
	det_box.add_child(_item_category_label)

	_item_desc_label = UIThemeScript.make_label("", 16, Color(0.88, 0.88, 0.92))
	_item_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_box.add_child(_item_desc_label)

	_item_meta_label = UIThemeScript.make_label("", 15, Color(0.95, 0.82, 0.5))
	det_box.add_child(_item_meta_label)

	_buy_button = UIThemeScript.make_button("BuyButton", "Acquista", Vector2(0, 46), 16)
	UIThemeScript.style_button(_buy_button, UIThemeScript.BG_BTN_CONFIRM, UIThemeScript.BORDER_CONFIRM, 8, 16)
	_buy_button.pressed.connect(_on_buy_pressed)
	det_box.add_child(_buy_button)

	_shop_status_label = UIThemeScript.make_label("", 15, UIThemeScript.TEXT_GOOD)
	det_box.add_child(_shop_status_label)

	var s_footer: HBoxContainer = HBoxContainer.new()
	s_footer.alignment = BoxContainer.ALIGNMENT_END
	s_footer.add_theme_constant_override("separation", 12)
	s_box.add_child(s_footer)

	_back_to_dialogue_button = UIThemeScript.make_button("BackToDialogueButton", "Torna al Dialogo", Vector2(180, 42), 15)
	_back_to_dialogue_button.pressed.connect(_return_to_dialogue)
	s_footer.add_child(_back_to_dialogue_button)

	_close_shop_button = UIThemeScript.make_button("CloseShopButton", "Chiudi", Vector2(140, 42), 15)
	_close_shop_button.pressed.connect(_close_ui)
	s_footer.add_child(_close_shop_button)
