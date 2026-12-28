class_name TitleScreen
extends Control
## Title / main menu with brand skinning and AI status.

signal play_bot
signal host_game
signal join_game
signal open_settings
signal quit_game

var _ai_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	add_child(UiKit.bg_rect())
	var primary := UiKit.primary()
	var secondary := UiKit.secondary()
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()

	# left accent bar
	var bar := ColorRect.new()
	bar.color = primary
	bar.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	bar.offset_right = 14
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	# decorative soft circle behind logo
	var glow := ColorRect.new()
	glow.color = Color(primary, 0.06)
	glow.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	glow.offset_left = -200
	glow.offset_right = 520
	glow.offset_top = -360
	glow.offset_bottom = 360
	glow.rotation_degrees = 18
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	# left column: brand + title
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.offset_left = 96
	left.offset_right = 760
	left.offset_top = -270
	left.offset_bottom = 220
	left.add_theme_constant_override("separation", 6)
	add_child(left)

	var logo := TextureRect.new()
	logo.texture = Brand.logo_texture(256)
	logo.custom_minimum_size = Vector2(118, 118)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(logo)

	var store := UiKit.label(Brand.text("store_name", "MART"), 28, primary)
	left.add_child(store)

	var title := UiKit.label("CART RUSH", 82, text_col)
	title.add_theme_font_override("font", UiKit.display_font())
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.9))
	title.add_theme_constant_override("outline_size", 10)
	left.add_child(title)

	var tag := UiKit.label(Brand.text("tagline", ""), 30, secondary)
	left.add_child(tag)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	left.add_child(gap)

	var desc := UiKit.label("First-person 1v1 shopping-cart race. Name 3 products, let the local AI invent, price and stock them — then grab the most valuable cart before time runs out.", 19, muted)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(600, 0)
	left.add_child(desc)

	# right column: menu
	var menu := VBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	menu.offset_left = -480
	menu.offset_right = -84
	menu.offset_top = -196
	menu.offset_bottom = 196
	menu.add_theme_constant_override("separation", 14)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(menu)

	var b_play := UiKit.button("PLAY vs BOT", "primary", Vector2(380, 62))
	menu.add_child(b_play)
	b_play.pressed.connect(func() -> void: play_bot.emit())
	var b_host := UiKit.button("HOST 1v1 (LAN)", "secondary", Vector2(380, 54))
	menu.add_child(b_host)
	b_host.pressed.connect(func() -> void: host_game.emit())
	var b_join := UiKit.button("JOIN 1v1 (LAN)", "secondary", Vector2(380, 54))
	menu.add_child(b_join)
	b_join.pressed.connect(func() -> void: join_game.emit())
	var b_set := UiKit.button("SETTINGS", "ghost", Vector2(380, 50))
	menu.add_child(b_set)
	b_set.pressed.connect(func() -> void: open_settings.emit())
	var b_quit := UiKit.button("QUIT", "ghost", Vector2(380, 50))
	menu.add_child(b_quit)
	b_quit.pressed.connect(func() -> void: quit_game.emit())

	# brand switcher (bottom-left) — instant proof of ad swap
	var sw := UiKit.button("SPONSOR: %s  ▸  switch brand" % Brand.text("brand_name", "?"), "ghost", Vector2(360, 42))
	sw.add_theme_font_size_override("font_size", 16)
	sw.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	sw.offset_left = 96
	sw.offset_right = 456
	sw.offset_top = -74
	sw.offset_bottom = -28
	add_child(sw)
	sw.pressed.connect(func() -> void: Brand.next_brand())

	# AI status (bottom-right)
	_ai_label = UiKit.label("", 15, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	_ai_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ai_label.offset_left = -560
	_ai_label.offset_right = -84
	_ai_label.offset_top = -70
	_ai_label.offset_bottom = -46
	add_child(_ai_label)
	_refresh_ai("")

	# sponsor footer
	var foot := UiKit.label("Sponsored by %s — %s" % [Brand.text("brand_name", ""), Brand.text("ad_line", "")], 14, Color(primary, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -30
	foot.offset_bottom = -10
	add_child(foot)

	Ai.warmup_finished.connect(_on_warmup)


func _refresh_ai(prefix: String) -> void:
	if _ai_label == null or not is_instance_valid(_ai_label):
		return
	if Ai.provider == "offline":
		_ai_label.text = "AI: offline generator (no server needed)"
	else:
		_ai_label.text = "AI: %s%s" % [Ai.provider_label(), prefix]


func _on_warmup(ok: bool) -> void:
	_refresh_ai("  ● ready" if ok else "  ○ not reachable (offline fallback ready)")
