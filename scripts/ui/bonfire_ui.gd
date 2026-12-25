class_name BonfireUI
extends CanvasLayer

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var is_open: bool = false
var mode: String = "closed" # closed | menu | level_up

var _add_vig: int = 0
var _add_end: int = 0
var _add_str: int = 0
var _add_dex: int = 0

var _backdrop: ColorRect
var _menu_panel: PanelContainer
var _rest_button: Button
var _level_up_button: Button
var _leave_button: Button
var _menu_status_label: Label

var _lvl_panel: PanelContainer
var _lvl_header_label: Label
var _vig_label: Label
var _end_label: Label
var _str_label: Label
var _dex_label: Label
var _preview_label: Label
var _confirm_button: Button
var _back_button: Button


func _ready() -> void:
	layer = 21
	add_to_group("bonfire_ui")
	_build_ui()
	_close_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		if mode == "level_up":
			_show_menu()
		else:
			_close_ui()
		get_viewport().set_input_as_handled()


func open_bonfire(_interactor: Node = null) -> void:
	if GameState.is_ui_open:
		return
	is_open = true
	GameState.set_ui_open(true)
	_backdrop.visible = true
	_menu_status_label.text = ""
	_show_menu()


func _show_menu() -> void:
	mode = "menu"
	_lvl_panel.visible = false
	_menu_panel.visible = true
	_rest_button.grab_focus()


func _show_level_up() -> void:
	mode = "level_up"
	_add_vig = 0; _add_end = 0; _add_str = 0; _add_dex = 0
	_menu_panel.visible = false
	_lvl_panel.visible = true
	_refresh_level_up()
	_confirm_button.grab_focus()


func _on_rest_pressed() -> void:
	GameState.trigger_bonfire_rest()
	_menu_status_label.text = "Hai riposato: HP, Stamina, Fiaschette e nemici ripristinati."


func _on_confirm_pressed() -> void:
	if GameState.apply_level_up(_add_vig, _add_end, _add_str, _add_dex):
		_add_vig = 0; _add_end = 0; _add_str = 0; _add_dex = 0
		_refresh_level_up()


func _adjust_stat(stat_key: String, delta: int) -> void:
	match stat_key:
		"vig": _add_vig = maxi(0, _add_vig + delta)
		"end": _add_end = maxi(0, _add_end + delta)
		"str": _add_str = maxi(0, _add_str + delta)
		"dex": _add_dex = maxi(0, _add_dex + delta)
	_refresh_level_up()


func _refresh_level_up() -> void:
	var total_add: int = _add_vig + _add_end + _add_str + _add_dex
	var cost: int = GameState.get_multi_level_cost(total_add)
	_lvl_header_label.text = "Livello %d → %d   |   Anime: %d   |   Costo: %d" % [
		GameState.level, GameState.level + total_add, GameState.souls, cost
	]
	_vig_label.text = "Vitalità (VIG): %d → %d" % [GameState.vigor, GameState.vigor + _add_vig]
	_end_label.text = "Tempra (END): %d → %d" % [GameState.endurance, GameState.endurance + _add_end]
	_str_label.text = "Forza (STR): %d → %d" % [GameState.strength, GameState.strength + _add_str]
	_dex_label.text = "Destrezza (DEX): %d → %d" % [GameState.dexterity, GameState.dexterity + _add_dex]

	_preview_label.text = (
		"HP Max: %.0f → %.0f   |   Stamina Max: %.0f → %.0f\n" % [
			GameState.get_calculated_max_hp(), GameState.get_calculated_max_hp(GameState.vigor + _add_vig),
			GameState.get_calculated_max_stamina(), GameState.get_calculated_max_stamina(GameState.endurance + _add_end)
		]
		+ "Carico Max: %.0f → %.0f\n" % [
			GameState.get_calculated_max_equip_load(),
			GameState.get_calculated_max_equip_load(GameState.endurance + _add_end)
		]
		+ "Scala Forza: %d%% → %d%%   |   Scala Destrezza: %d%% → %d%%" % [
			int(roundf(GameState.get_damage_multiplier("str") * 100.0)),
			int(roundf(GameState.get_damage_multiplier("str", GameState.strength + _add_str, GameState.dexterity + _add_dex) * 100.0)),
			int(roundf(GameState.get_damage_multiplier("dex") * 100.0)),
			int(roundf(GameState.get_damage_multiplier("dex", GameState.strength + _add_str, GameState.dexterity + _add_dex) * 100.0)),
		]
	)
	_confirm_button.disabled = (total_add == 0) or (not GameState.can_afford(cost))


func _close_ui() -> void:
	var was_open: bool = is_open
	is_open = false
	mode = "closed"
	_backdrop.visible = false
	_menu_panel.visible = false
	_lvl_panel.visible = false
	if was_open:
		GameState.set_ui_open(false)


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.02, 0.03, 0.62)
	root.add_child(_backdrop)

	# --- Menu Panel (1080p) ---
	_menu_panel = _make_centered_panel(Vector2(460, 300))
	_menu_panel.name = "BonfireMenuPanel"
	root.add_child(_menu_panel)
	var mbox: VBoxContainer = VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 12)
	_menu_panel.add_child(mbox)
	mbox.add_child(UIThemeScript.make_label("FALÒ", 26, Color(1.0, 0.72, 0.32)))

	_rest_button = UIThemeScript.make_button("RestButton", "Riposa al Falò", Vector2(180, 44), 16)
	_rest_button.pressed.connect(_on_rest_pressed)
	mbox.add_child(_rest_button)

	_level_up_button = UIThemeScript.make_button("LevelUpButton", "Aumenta Livello", Vector2(180, 44), 16)
	_level_up_button.pressed.connect(_show_level_up)
	mbox.add_child(_level_up_button)

	_leave_button = UIThemeScript.make_button("LeaveBonfireButton", "Alzati", Vector2(180, 44), 16)
	_leave_button.pressed.connect(_close_ui)
	mbox.add_child(_leave_button)

	_menu_status_label = UIThemeScript.make_label("", 14, Color(0.95, 0.84, 0.52))
	_menu_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mbox.add_child(_menu_status_label)

	# --- Level-Up Panel (1080p) ---
	_lvl_panel = _make_centered_panel(Vector2(680, 470))
	_lvl_panel.name = "LevelUpPanel"
	root.add_child(_lvl_panel)
	var lbox: VBoxContainer = VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 14)
	_lvl_panel.add_child(lbox)
	lbox.add_child(UIThemeScript.make_label("AUMENTA LIVELLO", 25, Color(1.0, 0.76, 0.36)))
	_lvl_header_label = UIThemeScript.make_label("", 18, UIThemeScript.TEXT_SOULS)
	lbox.add_child(_lvl_header_label)

	_vig_label = _add_stat_row(lbox, "vig", "VigMinusButton", "VigPlusButton")
	_end_label = _add_stat_row(lbox, "end", "EndMinusButton", "EndPlusButton")
	_str_label = _add_stat_row(lbox, "str", "StrMinusButton", "StrPlusButton")
	_dex_label = _add_stat_row(lbox, "dex", "DexMinusButton", "DexPlusButton")

	_preview_label = UIThemeScript.make_label("", 16, UIThemeScript.TEXT_GOOD)
	lbox.add_child(_preview_label)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 12)
	lbox.add_child(foot)
	_back_button = UIThemeScript.make_button("BackBonfireButton", "Indietro", Vector2(150, 44), 16)
	_back_button.pressed.connect(_show_menu)
	foot.add_child(_back_button)
	_confirm_button = UIThemeScript.make_button("ConfirmLevelUpButton", "Conferma Level-Up", Vector2(210, 44), 16)
	UIThemeScript.style_button(_confirm_button, UIThemeScript.BG_BTN_CONFIRM, UIThemeScript.BORDER_CONFIRM, 8, 16)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	foot.add_child(_confirm_button)


func _add_stat_row(parent: VBoxContainer, stat_key: String, minus_name: String, plus_name: String) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl: Label = UIThemeScript.make_label("", 18, UIThemeScript.TEXT_PRIMARY)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var mb: Button = UIThemeScript.make_button(minus_name, " - ", Vector2(54, 40), 17)
	mb.pressed.connect(func() -> void: _adjust_stat(stat_key, -1))
	row.add_child(mb)
	var pb: Button = UIThemeScript.make_button(plus_name, " + ", Vector2(54, 40), 17)
	pb.pressed.connect(func() -> void: _adjust_stat(stat_key, 1))
	row.add_child(pb)
	return lbl


func _make_centered_panel(sz: Vector2) -> PanelContainer:
	var p: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_PANEL, Color(0.92, 0.66, 0.28, 0.95), 22, 2, 8)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -sz.x * 0.5; p.offset_right = sz.x * 0.5
	p.offset_top = -sz.y * 0.5; p.offset_bottom = sz.y * 0.5
	return p
