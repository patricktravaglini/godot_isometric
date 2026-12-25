class_name DebugOverlay
extends CanvasLayer

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var _panel: PanelContainer
var _state_label: Label
var _weapon_label: Label
var _load_label: Label
var _attack_label: Label
var _lock_label: Label
var _badges_label: Label
var _log_label: Label
var _camera_label: Label
var _style_label: Label
var _hazard_label: Label
var _device_label: Label
var _controls_label: Label

var _has_iframe: bool = false
var _has_block: bool = false
var _has_parry: bool = false


func _ready() -> void:
	layer = 12
	_build_ui()
	_connect_signals()
	_update_device(InputSetup.current_device)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug_overlay"):
		_panel.visible = not _panel.visible


func _connect_signals() -> void:
	InputSetup.input_device_changed.connect(_update_device)
	GameState.equipment_changed.connect(_refresh_load_label)
	GameState.stats_changed.connect(_refresh_load_label)

	var player: Node = get_tree().get_first_node_in_group("player")
	if player != null:
		player.connect("state_changed", func(s: String) -> void: _state_label.text = "Stato: " + s)
		player.connect("weapon_changed", func(n: String, t: String) -> void: _weapon_label.text = "Arma: %s (%s)" % [n, t])
		player.connect("quickslots_changed", _refresh_load_label)
		player.connect("attack_started", func(m: String, c: String) -> void: _attack_label.text = "Mossa: %s [%s]" % [m, c])
		player.connect("lock_target_changed", func(t: String) -> void: _lock_label.text = "Lock-On: " + (t if not t.is_empty() else "—"))
		player.connect("dodge_feedback", _on_log)
		player.connect("invulnerability_changed", func(a: bool) -> void: _has_iframe = a; _refresh_badges())
		player.connect("blocking_changed", func(a: bool) -> void: _has_block = a; _refresh_badges())
		player.connect("parrying_changed", func(a: bool) -> void: _has_parry = a; _refresh_badges())
		_state_label.text = "Stato: " + str(player.call("get_state_display_name"))
		var eq = player.call("get_equipment")
		if eq != null:
			var w = eq.call("get_active_weapon")
			if w != null:
				_weapon_label.text = "Arma: %s (%s)" % [str(w.weapon_name), str(w.weapon_type)]
		_refresh_load_label()

	var dummy: Node = get_tree().get_first_node_in_group("training_dummy")
	if dummy != null:
		dummy.connect("dummy_hit", func(m: String, _c: String, d: float) -> void: _on_log("Manichino: %s (%.0f dmg)" % [m, d], true))
		dummy.connect("hazard_toggled", func(en: bool) -> void: _hazard_label.text = "Onda Dummy: " + ("ON" if en else "OFF"))

	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if enemy.has_signal("enemy_hit_feedback"):
			enemy.connect("enemy_hit_feedback", func(msg: String) -> void: _on_log(msg, true))
		if enemy.has_signal("enemy_died"):
			enemy.connect("enemy_died", func(en: String, s: int) -> void: _on_log("%s sconfitto! (+%d Anime)" % [en, s], true))

	var cam_rig: Node = get_parent().get_node_or_null("IsometricCameraRig")
	if cam_rig != null and cam_rig.has_signal("camera_mode_changed"):
		cam_rig.connect("camera_mode_changed", func(o: bool) -> void: _camera_label.text = "Camera: " + ("Ortografica" if o else "Prospettiva 34°"))

	VisualStyle.style_changed.connect(func(_id: String, dname: String) -> void:
		if _style_label != null:
			_style_label.text = "Stile (F4): " + dname
	)
	if _style_label != null:
		_style_label.text = "Stile (F4): " + VisualStyle.get_active_style_name()


func _refresh_load_label() -> void:
	if _load_label == null:
		return
	var player: Node = get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("get_equipment"):
		return
	var eq = player.call("get_equipment")
	if eq == null:
		return
	var w: float = float(eq.call("get_total_weight"))
	var mx: float = float(eq.call("get_max_equip_load"))
	var pct: int = int(roundf(float(eq.call("get_equip_load_ratio")) * 100.0))
	var tier: String = str(eq.call("get_roll_tier_name"))
	_load_label.text = "Carico: %.1f / %.1f (%d%% — %s)" % [w, mx, pct, tier]


func _refresh_badges() -> void:
	var tags: Array[String] = []
	if _has_iframe: tags.append("I-FRAMES")
	if _has_block: tags.append("PARATA")
	if _has_parry: tags.append("PARRY")
	_badges_label.text = "Flag: " + (", ".join(tags) if not tags.is_empty() else "—")
	_badges_label.add_theme_color_override("font_color", Color(0.35, 0.96, 1.0) if _has_iframe else (Color(1.0, 0.90, 0.30) if _has_parry else Color(0.75, 0.85, 0.95)))


func _on_log(msg: String, good: bool) -> void:
	_log_label.text = msg
	_log_label.add_theme_color_override("font_color", UIThemeScript.TEXT_GOOD if good else UIThemeScript.TEXT_BAD)


func _update_device(device: InputSetup.InputDevice) -> void:
	if device == InputSetup.InputDevice.GAMEPAD:
		_device_label.text = "Input: Controller"
		_controls_label.text = (
			"Start: Inventario  |  R3: Lock-On\n"
			+ "D-Pad DX/SX/Giù: Arma/SX/Item\n"
			+ "RB/RT: Att. DX  |  LB: Parata / Att. SX\n"
			+ "LT: Parry  |  X: Item  |  Y: 1M/2M o Interag.\n"
			+ "B: Roll/Scatto  |  A: Salto  |  F3: Log"
		)
	else:
		_device_label.text = "Input: Tastiera + Mouse"
		_controls_label.text = (
			"I/Tab: Inventario  |  V: Lock-On\n"
			+ "1/2/3: SX/DX/Item  |  F3: Log\n"
			+ "SX/DX: Att. DX  |  Q: Parata / Att. SX\n"
			+ "F: Parry  |  R: Item  |  T: 1M/2M  |  E: Interag.\n"
			+ "Shift: Roll/Scatto  |  Spazio: Salto"
		)


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "DebugRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = UIThemeScript.make_panel(Color(0.05, 0.055, 0.075, 0.78), Color(0.38, 0.36, 0.30, 0.75), 14, 1, 6)
	_panel.name = "DebugLogPanel"
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -430
	_panel.offset_right = -20
	_panel.offset_top = 20
	_panel.offset_bottom = 390
	root.add_child(_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)

	box.add_child(UIThemeScript.make_label("DEBUG / LOG (F3 per nascondere)", 14, Color(0.84, 0.72, 0.46)))
	_state_label = UIThemeScript.make_label("Stato: —", 13, Color(0.92, 0.92, 0.95)); box.add_child(_state_label)
	_weapon_label = UIThemeScript.make_label("Arma: —", 13, Color(0.84, 0.86, 0.90)); box.add_child(_weapon_label)
	_load_label = UIThemeScript.make_label("Carico: —", 13, Color(0.88, 0.82, 0.62)); box.add_child(_load_label)
	_attack_label = UIThemeScript.make_label("Mossa: —", 13, Color(0.82, 0.82, 0.86)); box.add_child(_attack_label)
	_lock_label = UIThemeScript.make_label("Lock-On: —", 13, Color(0.68, 0.92, 1.0)); box.add_child(_lock_label)
	_badges_label = UIThemeScript.make_label("Flag: —", 13, Color(0.75, 0.85, 0.95)); box.add_child(_badges_label)
	_log_label = UIThemeScript.make_label("Log: Pronto", 13, Color(0.76, 0.92, 0.78))
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_log_label)
	_camera_label = UIThemeScript.make_label("Camera: Prospettiva 34°", 13, Color(0.78, 0.80, 0.86)); box.add_child(_camera_label)
	_style_label = UIThemeScript.make_label("Stile (F4): —", 13, Color(0.84, 0.78, 0.96)); box.add_child(_style_label)
	_hazard_label = UIThemeScript.make_label("Onda Dummy: ON", 13, Color(0.92, 0.68, 0.42)); box.add_child(_hazard_label)
	_device_label = UIThemeScript.make_label("Input: Controller", 13, Color(0.74, 0.86, 0.94)); box.add_child(_device_label)
	_controls_label = UIThemeScript.make_label("", 12, Color(0.72, 0.72, 0.78)); box.add_child(_controls_label)
