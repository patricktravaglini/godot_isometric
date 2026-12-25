class_name GameHUD
extends CanvasLayer

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var _hp_bar: ProgressBar
var _hp_label: Label
var _stamina_bar: ProgressBar
var _stamina_fill: StyleBoxFlat
var _stamina_label: Label

var _slot_up_label: Label
var _slot_left_label: Label
var _slot_right_label: Label
var _slot_down_label: Label

var _souls_label: Label
var _souls_delta_label: Label
var _souls_delta_timer: float = 0.0

var _interact_panel: PanelContainer
var _interact_label: Label
var _current_prompt: String = ""

var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_timer: float = 0.0

var _player: Node


func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_signals()
	_refresh_quickslots()
	_on_souls_changed(GameState.souls, 0)


func _process(delta: float) -> void:
	if _souls_delta_timer > 0.0:
		_souls_delta_timer = maxf(0.0, _souls_delta_timer - delta)
		if _souls_delta_timer <= 0.0 and _souls_delta_label != null:
			_souls_delta_label.text = ""
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		if _banner_panel != null:
			_banner_panel.modulate.a = clampf(_banner_timer / 0.55, 0.0, 1.0)
			if _banner_timer <= 0.0:
				_banner_panel.visible = false


func _connect_signals() -> void:
	GameState.souls_changed.connect(_on_souls_changed)
	GameState.player_died.connect(_on_player_died)
	GameState.souls_recovered.connect(_on_souls_recovered)
	GameState.banner_requested.connect(_show_banner)
	GameState.equipment_changed.connect(_refresh_quickslots)
	GameState.ui_lock_changed.connect(func(_l: bool) -> void: _refresh_interact_prompt())
	GameState.inventory_changed.connect(func(_i: String, _q: int) -> void: _refresh_quickslots())
	InputSetup.input_device_changed.connect(func(_d: InputSetup.InputDevice) -> void:
		_refresh_quickslots()
		_refresh_interact_prompt()
	)

	_player = get_tree().get_first_node_in_group("player")
	if _player != null:
		if _player.has_signal("health_changed"):
			_player.connect("health_changed", _on_health_changed)
		if _player.has_signal("stamina_changed"):
			_player.connect("stamina_changed", _on_stamina_changed)
		if _player.has_signal("flask_changed"):
			_player.connect("flask_changed", func(_c: int, _m: int) -> void: _refresh_quickslots())
		if _player.has_signal("quickslots_changed"):
			_player.connect("quickslots_changed", _refresh_quickslots)
		if _player.has_signal("stance_changed"):
			_player.connect("stance_changed", func(_th: bool) -> void: _refresh_quickslots())
		if _player.has_signal("interact_prompt_changed"):
			_player.connect("interact_prompt_changed", func(p: String) -> void:
				_current_prompt = p
				_refresh_interact_prompt()
			)
		_on_health_changed(float(_player.get("current_hp")), float(_player.get("max_hp")))
		_on_stamina_changed(float(_player.get("current_stamina")), float(_player.get("max_stamina")))


func _on_health_changed(cur: float, mx: float) -> void:
	_hp_bar.max_value = maxf(1.0, mx)
	_hp_bar.value = cur
	_hp_label.text = "%d / %d" % [int(roundf(cur)), int(roundf(mx))]


func _on_stamina_changed(cur: float, mx: float) -> void:
	_stamina_bar.max_value = maxf(1.0, mx)
	_stamina_bar.value = cur
	_stamina_label.text = "%d / %d" % [int(roundf(cur)), int(roundf(mx))]
	_stamina_fill.bg_color = Color(0.55, 0.42, 0.16) if cur <= 0.0 else Color(0.18, 0.62, 0.28)


func _on_souls_changed(new_amount: int, delta: int) -> void:
	_souls_label.text = "Anime: %d" % new_amount
	if delta != 0:
		_souls_delta_label.text = ("+%d" % delta) if delta > 0 else str(delta)
		_souls_delta_label.add_theme_color_override(
			"font_color", UIThemeScript.TEXT_GOOD if delta > 0 else UIThemeScript.TEXT_BAD
		)
		_souls_delta_timer = 1.6


func _on_player_died(lost_souls: int) -> void:
	var sub: String = ("Anime lasciate sul luogo della morte: %d" % lost_souls) if lost_souls > 0 else "Le Anime precedenti sono andate perdute..."
	_show_banner("SEI MORTO", sub, Color(0.88, 0.16, 0.16), 2.8)


func _on_souls_recovered(amount: int) -> void:
	_show_banner("ANIME RECUPERATE", "+%d Anime" % amount, Color(0.42, 0.96, 0.72), 2.4)


func _show_banner(title_text: String, sub_text: String, accent_col: Color, duration: float) -> void:
	if _banner_panel == null:
		return
	_banner_title.text = title_text
	_banner_title.add_theme_color_override("font_color", accent_col)
	_banner_sub.text = sub_text
	_banner_panel.modulate.a = 1.0
	_banner_panel.visible = true
	_banner_timer = duration


func _refresh_quickslots() -> void:
	if _player == null or not _player.has_method("get_equipment"):
		return
	var eq = _player.call("get_equipment")
	if eq == null:
		return

	var w = eq.call("get_active_weapon")
	var wname: String = str(w.weapon_name) if w != null else "Mano Vuota"
	var two_h: bool = bool(_player.get("is_two_handed"))
	var bow: bool = (w != null and bool(w.is_bow))
	var tag: String = " [2M]" if (two_h and not bow and w != null) else ""
	_slot_right_label.text = "DX\n%s%s" % [wname, tag]

	var lname: String = str(eq.call("get_active_left_name"))
	var short_l: String = "Libera"
	if lname.begins_with("Scudo"):
		short_l = "Scudo"
	elif lname.begins_with("Broccolo"):
		short_l = "Broccolo"
	elif lname != "Mano Libera" and not lname.is_empty():
		short_l = lname
	_slot_left_label.text = "SX\n%s" % short_l

	var f_cur: int = int(_player.get("flask_charges"))
	var f_max: int = int(_player.get("max_flasks"))
	var use_key: String = "X" if InputSetup.current_device == InputSetup.InputDevice.GAMEPAD else "R"
	var c_txt: String = str(eq.call("get_active_consumable_label", f_cur, f_max))
	_slot_down_label.text = "[%s] %s" % [use_key, c_txt]

	_slot_up_label.text = "SU\n(—)"


func _refresh_interact_prompt() -> void:
	if _current_prompt.is_empty() or GameState.is_ui_open:
		_interact_panel.visible = false
		return
	var btn: String = "Y" if InputSetup.current_device == InputSetup.InputDevice.GAMEPAD else "E"
	_interact_label.text = "[%s] %s" % [btn, _current_prompt]
	_interact_panel.visible = true


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "GameHUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP-LEFT: Dark Souls HP & Stamina bars (1080p) ---
	var vit_box: VBoxContainer = VBoxContainer.new()
	vit_box.position = Vector2(28, 26)
	vit_box.add_theme_constant_override("separation", 8)
	vit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vit_box)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	vit_box.add_child(hp_row)
	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(340, 24)
	_hp_bar.add_theme_stylebox_override("background", UIThemeScript.make_bar_style(Color(0.11, 0.04, 0.04, 0.92), Color(0.55, 0.46, 0.30, 0.95), 1))
	_hp_bar.add_theme_stylebox_override("fill", UIThemeScript.make_bar_style(Color(0.70, 0.14, 0.14, 1.0), Color.TRANSPARENT, 0))
	hp_row.add_child(_hp_bar)
	_hp_label = UIThemeScript.make_label("100 / 100", 15, Color(0.95, 0.88, 0.84))
	hp_row.add_child(_hp_label)

	var st_row: HBoxContainer = HBoxContainer.new()
	st_row.add_theme_constant_override("separation", 10)
	vit_box.add_child(st_row)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.show_percentage = false
	_stamina_bar.custom_minimum_size = Vector2(300, 18)
	_stamina_fill = UIThemeScript.make_bar_style(Color(0.18, 0.62, 0.28, 1.0), Color.TRANSPARENT, 0)
	_stamina_bar.add_theme_stylebox_override("background", UIThemeScript.make_bar_style(Color(0.05, 0.10, 0.06, 0.92), Color(0.42, 0.46, 0.32, 0.92), 1))
	_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill)
	st_row.add_child(_stamina_bar)
	_stamina_label = UIThemeScript.make_label("100 / 100", 14, Color(0.84, 0.94, 0.86))
	st_row.add_child(_stamina_label)

	# --- BOTTOM-LEFT: Dark Souls Cross Quick-Slot Widget (1080p) ---
	var qs_grid: Control = Control.new()
	qs_grid.name = "QuickSlotsCross"
	qs_grid.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	qs_grid.offset_left = 26
	qs_grid.offset_right = 370
	qs_grid.offset_top = -302
	qs_grid.offset_bottom = -24
	qs_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(qs_grid)

	var slot_up: PanelContainer = _make_slot_box(Vector2(114, 0), Vector2(112, 74), Color(0.32, 0.30, 0.28, 0.72))
	qs_grid.add_child(slot_up)
	_slot_up_label = UIThemeScript.make_label("SU\n(—)", 13, Color(0.55, 0.55, 0.60))
	_slot_up_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_up_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_up.add_child(_slot_up_label)

	var slot_left: PanelContainer = _make_slot_box(Vector2(0, 82), Vector2(112, 88), Color(0.55, 0.48, 0.34, 0.92))
	qs_grid.add_child(slot_left)
	_slot_left_label = UIThemeScript.make_label("SX\nScudo", 14, Color(0.88, 0.90, 0.95))
	_slot_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_left_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_slot_left_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_left.add_child(_slot_left_label)

	var slot_right: PanelContainer = _make_slot_box(Vector2(228, 82), Vector2(118, 88), Color(0.75, 0.58, 0.30, 0.98))
	qs_grid.add_child(slot_right)
	_slot_right_label = UIThemeScript.make_label("DX\nSpada", 14, Color(0.98, 0.90, 0.66))
	_slot_right_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_right_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_slot_right_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slot_right.add_child(_slot_right_label)

	var slot_down: PanelContainer = _make_slot_box(Vector2(106, 178), Vector2(128, 86), Color(0.78, 0.62, 0.30, 0.98))
	qs_grid.add_child(slot_down)
	_slot_down_label = UIThemeScript.make_label("[X] Fiaschetta\n5 / 5", 14, Color(0.98, 0.86, 0.46))
	_slot_down_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slot_down_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_down.add_child(_slot_down_label)

	# --- BOTTOM-RIGHT: Souls (Anime) Counter (1080p) ---
	var br_panel: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_HUD, Color(0.55, 0.48, 0.32, 0.9), 10, 2, 5)
	br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_panel.offset_left = -300
	br_panel.offset_right = -26
	br_panel.offset_top = -92
	br_panel.offset_bottom = -24
	root.add_child(br_panel)

	var br_row: HBoxContainer = HBoxContainer.new()
	br_row.add_theme_constant_override("separation", 12)
	br_row.alignment = BoxContainer.ALIGNMENT_CENTER
	br_panel.add_child(br_row)
	_souls_label = UIThemeScript.make_label("Anime: 350", 24, UIThemeScript.TEXT_SOULS)
	br_row.add_child(_souls_label)
	_souls_delta_label = UIThemeScript.make_label("", 17, UIThemeScript.TEXT_GOOD)
	br_row.add_child(_souls_delta_label)

	# --- BOTTOM-CENTER: Contextual Interact Prompt (1080p) ---
	_interact_panel = UIThemeScript.make_panel(UIThemeScript.BG_HUD, Color(0.78, 0.64, 0.34, 0.95), 8, 2, 5)
	_interact_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_panel.offset_left = -220
	_interact_panel.offset_right = 220
	_interact_panel.offset_top = -205
	_interact_panel.offset_bottom = -153
	_interact_panel.visible = false
	root.add_child(_interact_panel)
	_interact_label = UIThemeScript.make_label("", 18, Color(0.98, 0.88, 0.58))
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_panel.add_child(_interact_label)

	# --- CENTER: Dark Souls Death / Recovery Banner (1080p) ---
	_banner_panel = UIThemeScript.make_panel(Color(0.03, 0.03, 0.04, 0.84), Color(0.45, 0.36, 0.24, 0.7), 16, 1, 6)
	_banner_panel.name = "CenterBannerPanel"
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
	_banner_panel.offset_left = -380
	_banner_panel.offset_right = 380
	_banner_panel.offset_top = -155
	_banner_panel.offset_bottom = -37
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	root.add_child(_banner_panel)

	var bbox: VBoxContainer = VBoxContainer.new()
	bbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(bbox)
	_banner_title = UIThemeScript.make_label("", 44, Color(0.88, 0.16, 0.16))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bbox.add_child(_banner_title)
	_banner_sub = UIThemeScript.make_label("", 18, Color(0.88, 0.88, 0.90))
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bbox.add_child(_banner_sub)


func _make_slot_box(pos: Vector2, sz: Vector2, border_col: Color) -> PanelContainer:
	var p: PanelContainer = UIThemeScript.make_panel(UIThemeScript.BG_HUD, border_col, 8, 2, 5)
	p.position = pos
	p.custom_minimum_size = sz
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
