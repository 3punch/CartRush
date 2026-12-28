class_name ResultsScreen
extends Control
## End-of-round screen: winner, both cart breakdowns and the sponsor ad panel.

signal play_again
signal main_menu

var result: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	add_child(UiKit.bg_rect())
	var primary := UiKit.primary()
	var secondary := UiKit.secondary()
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()
	var winner := str(result.get("winner", "draw"))
	var pdata: Dictionary = result.get("player", {})
	var rdata: Dictionary = result.get("rival", {})
	var pv := float(pdata.get("value", 0.0))
	var rv := float(rdata.get("value", 0.0))

	# headline
	var title_text := "YOU WIN!"
	var title_col := primary
	if winner == "rival":
		title_text = "RIVAL WINS"
		title_col = secondary
	elif winner == "draw":
		title_text = "DRAW"
		title_col = text_col
	var title := UiKit.label(title_text, 70, title_col, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_font_override("font", UiKit.display_font())
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -520
	title.offset_right = 520
	title.offset_top = 8
	title.offset_bottom = 104
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.95))
	title.add_theme_constant_override("outline_size", 16)
	add_child(title)
	var score := UiKit.label("YOU  $%.2f      —      RIVAL  $%.2f" % [pv, rv], 26, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	score.set_anchors_preset(Control.PRESET_CENTER_TOP)
	score.offset_left = -520
	score.offset_right = 520
	score.offset_top = 106
	score.offset_bottom = 144
	add_child(score)

	# cart columns
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cols.offset_left = -610
	cols.offset_right = 610
	cols.offset_top = 150
	cols.offset_bottom = 500
	cols.add_theme_constant_override("separation", 24)
	add_child(cols)
	cols.add_child(_cart_panel("YOUR CART", primary, pdata, winner == "player"))
	cols.add_child(_cart_panel("RIVAL'S CART", secondary, rdata, winner == "rival"))

	# sponsor ad panel
	var ad := PanelContainer.new()
	ad.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.95), 16, Color(primary, 0.65), 2, 16))
	ad.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ad.offset_left = -560
	ad.offset_right = 560
	ad.offset_top = -204
	ad.offset_bottom = -112
	add_child(ad)
	var ad_row := HBoxContainer.new()
	ad_row.add_theme_constant_override("separation", 16)
	ad.add_child(ad_row)
	var logo := TextureRect.new()
	logo.texture = Brand.logo_texture(128)
	logo.custom_minimum_size = Vector2(60, 60)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ad_row.add_child(logo)
	var ad_text := VBoxContainer.new()
	ad_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_text.add_theme_constant_override("separation", 0)
	ad_text.alignment = BoxContainer.ALIGNMENT_CENTER
	ad_row.add_child(ad_text)
	ad_text.add_child(UiKit.label("%s — %s" % [Brand.text("brand_name", ""), Brand.text("tagline", "")], 22, primary))
	ad_text.add_child(UiKit.label(Brand.text("ad_line", ""), 15, muted))
	var slot := UiKit.label("AD SLOT\nbrands/%s.json" % Brand.brand_id, 13, Color(muted, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	ad_row.add_child(slot)

	# buttons
	var btns := HBoxContainer.new()
	btns.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btns.offset_left = -340
	btns.offset_right = 340
	btns.offset_top = -98
	btns.offset_bottom = -36
	btns.add_theme_constant_override("separation", 18)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(btns)
	var b_again := UiKit.button("PLAY AGAIN", "primary", Vector2(310, 56))
	btns.add_child(b_again)
	b_again.pressed.connect(func() -> void: play_again.emit())
	var b_menu := UiKit.button("MAIN MENU", "ghost", Vector2(310, 56))
	btns.add_child(b_menu)
	b_menu.pressed.connect(func() -> void: main_menu.emit())

	# AI source note
	var src := str(result.get("source", "offline"))
	var ai_note := "AI products: offline generator"
	if src == "ollama":
		ai_note = "AI products: local %s" % Ai.ollama_model
	elif src == "openai":
		ai_note = "AI products: %s" % Ai.openai_model
	var an := UiKit.label(ai_note, 14, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	an.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	an.offset_left = -460
	an.offset_right = -20
	an.offset_top = 16
	an.offset_bottom = 36
	add_child(an)


func _cart_panel(header: String, accent: Color, data: Dictionary, is_winner: bool) -> PanelContainer:
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.86), 16, Color(accent, 0.8 if is_winner else 0.35), 3 if is_winner else 2, 20))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head_row := HBoxContainer.new()
	v.add_child(head_row)
	var h := UiKit.label(header, 22, accent)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(h)
	if is_winner:
		head_row.add_child(UiKit.label("★ WINNER", 18, accent))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 190)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var items: Array = data.get("items", [])
	if items.is_empty():
		list.add_child(UiKit.label("Empty cart. Bold strategy.", 18, muted))
	else:
		for it in items:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var nm := UiKit.label(str(it.get("name", "?")), 17, text_col)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.clip_text = true
			row.add_child(nm)
			var pr := UiKit.label("$%.2f" % float(it.get("price", 0.0)), 17, text_col, HORIZONTAL_ALIGNMENT_RIGHT)
			pr.custom_minimum_size = Vector2(78, 0)
			row.add_child(pr)
			var vo := UiKit.label("%.2f L" % float(it.get("volume_l", 0.0)), 15, muted, HORIZONTAL_ALIGNMENT_RIGHT)
			vo.custom_minimum_size = Vector2(70, 0)
			row.add_child(vo)
			var dens := float(it.get("price", 0.0)) / maxf(float(it.get("volume_l", 0.01)), 0.01)
			var de := UiKit.label("$%.0f/L" % dens, 15, muted, HORIZONTAL_ALIGNMENT_RIGHT)
			de.custom_minimum_size = Vector2(70, 0)
			row.add_child(de)
			list.add_child(row)
	var sep := HSeparator.new()
	v.add_child(sep)
	var total := "TOTAL  $%.2f   ·   %.1f / %.0f L   ·   %d items" % [float(data.get("value", 0.0)), float(data.get("used", 0.0)), float(result.get("capacity", 48.0)), items.size()]
	v.add_child(UiKit.label(total, 19, text_col))
	return panel
