class_name UiKit
extends RefCounted
## Shared UI styling helpers built on the active Brand colors.


static func bg() -> Color:
	return Brand.color("color_bg", Color("#0e1320"))


static func panel_col() -> Color:
	return Brand.color("color_panel", Color("#1a2236"))


static func primary() -> Color:
	return Brand.color("color_primary", Color("#e8ff3a"))


static func secondary() -> Color:
	return Brand.color("color_secondary", Color("#ff5a1f"))


static func text_col() -> Color:
	return Color("#f2f4f8")


static func muted() -> Color:
	return Color("#9aa3b2")


static func stylebox(bg_color: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), border_w: int = 0, margin: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.set_border_width_all(border_w)
		sb.border_color = border
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	return sb


static func label(text: String, size: int = 20, color: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func button(text: String, kind: String = "secondary", min_size: Vector2 = Vector2(320, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 22)
	var normal_bg: Color
	var hover_bg: Color
	var fg: Color
	match kind:
		"primary":
			normal_bg = primary()
			hover_bg = primary().lightened(0.18)
			fg = Color("#0e1320")
		"ghost":
			normal_bg = Color(1, 1, 1, 0.06)
			hover_bg = Color(1, 1, 1, 0.14)
			fg = text_col()
		_:
			normal_bg = panel_col()
			hover_bg = panel_col().lightened(0.12)
			fg = text_col()
	b.add_theme_stylebox_override("normal", stylebox(normal_bg, 12))
	b.add_theme_stylebox_override("hover", stylebox(hover_bg, 12, primary(), 2))
	b.add_theme_stylebox_override("pressed", stylebox(hover_bg.darkened(0.15), 12))
	b.add_theme_stylebox_override("focus", stylebox(Color(0, 0, 0, 0), 12, primary(), 2))
	b.add_theme_stylebox_override("disabled", stylebox(normal_bg.darkened(0.3), 12))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	return b


static func line_edit(placeholder: String, min_size: Vector2 = Vector2(320, 52)) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = min_size
	e.add_theme_font_size_override("font_size", 22)
	var normal := stylebox(panel_col(), 10, Color(1, 1, 1, 0.14), 1, 14)
	var focus := stylebox(panel_col().lightened(0.06), 10, primary(), 2, 14)
	e.add_theme_stylebox_override("normal", normal)
	e.add_theme_stylebox_override("focus", focus)
	e.add_theme_color_override("font_color", text_col())
	e.add_theme_color_override("font_placeholder_color", muted())
	return e


static func display_font() -> Font:
	return load("res://assets/fonts/Bungee-Regular.ttf")


static func bg_rect() -> ColorRect:
	var r := ColorRect.new()
	r.color = bg()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
