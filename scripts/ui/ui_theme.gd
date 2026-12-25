class_name UITheme
extends RefCounted

const BG_PANEL: Color = Color(0.052, 0.056, 0.078, 0.97)
const BG_SUBPANEL: Color = Color(0.075, 0.08, 0.105, 0.94)
const BG_HUD: Color = Color(0.055, 0.06, 0.08, 0.88)
const BG_BTN: Color = Color(0.12, 0.125, 0.16, 0.96)
const BG_BTN_ACTIVE: Color = Color(0.24, 0.19, 0.10, 0.98)
const BG_BTN_CONFIRM: Color = Color(0.14, 0.28, 0.16, 0.98)
const BG_BTN_DANGER: Color = Color(0.28, 0.12, 0.12, 0.98)

const BORDER_GOLD: Color = Color(0.76, 0.60, 0.30, 0.95)
const BORDER_GOLD_BRIGHT: Color = Color(0.95, 0.78, 0.36, 1.0)
const BORDER_SUBTLE: Color = Color(0.42, 0.37, 0.28, 0.78)
const BORDER_CONFIRM: Color = Color(0.42, 0.82, 0.46, 1.0)
const BORDER_DANGER: Color = Color(0.86, 0.38, 0.34, 1.0)

const TEXT_PRIMARY: Color = Color(0.94, 0.92, 0.86)
const TEXT_GOLD: Color = Color(0.96, 0.84, 0.52)
const TEXT_MUTED: Color = Color(0.70, 0.70, 0.76)
const TEXT_GOOD: Color = Color(0.48, 0.96, 0.64)
const TEXT_BAD: Color = Color(1.0, 0.48, 0.44)
const TEXT_SOULS: Color = Color(0.84, 0.94, 1.0)


static func make_panel(
	bg: Color,
	border: Color,
	padding: int = 12,
	border_width: int = 2,
	corner_radius: int = 6
) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func style_button(
	btn: Button,
	bg: Color,
	border: Color,
	padding: int = 6,
	font_size: int = 15
) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(padding)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.14)
	hover.border_color = Color(0.95, 0.82, 0.48, 1.0)

	var focus: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focus.bg_color = bg.lightened(0.18)
	focus.border_color = Color(1.0, 0.86, 0.42, 1.0)
	focus.set_border_width_all(2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", focus)
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_font_size_override("font_size", font_size)


static func make_button(
	btn_name: String,
	label_text: String,
	min_size: Vector2 = Vector2(150, 42),
	font_size: int = 15
) -> Button:
	var btn: Button = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.custom_minimum_size = min_size
	style_button(btn, BG_BTN, BORDER_SUBTLE, 8, font_size)
	return btn


static func make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_bar_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(2)
	return s


static func clear_children(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()
