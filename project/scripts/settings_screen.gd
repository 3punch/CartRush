class_name SettingsScreen
extends Control
## Settings: sponsor brand switcher + local AI (Ollama) configuration.

signal back

var _status: Label
var _url_edit: LineEdit
var _model_edit: LineEdit
var _provider_opt: OptionButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	add_child(UiKit.bg_rect())
	var primary := UiKit.primary()
	var secondary := UiKit.secondary()
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()

	var title := UiKit.label("SETTINGS", 54, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -300
	title.offset_right = 300
	title.offset_top = 22
	title.offset_bottom = 96
	add_child(title)

	# ---- brand panel
	var bp := PanelContainer.new()
	bp.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.9), 16, Color(primary, 0.4), 2, 22))
	bp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bp.offset_left = -560
	bp.offset_right = 560
	bp.offset_top = 108
	bp.offset_bottom = 256
	add_child(bp)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bp.add_child(bv)
	bv.add_child(UiKit.label("SPONSOR BRAND — swaps the store, banners, cart, HUD and results skin from one file (brands/*.json)", 16, muted))
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	bv.add_child(brow)
	for id in Brand.list_brands():
		var b := UiKit.button("%s  (%s)" % [str(id).to_upper(), str(id)], "primary" if id == Brand.brand_id else "secondary", Vector2(200, 48))
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(func() -> void: Brand.set_brand(str(id)))
		brow.add_child(b)
	var bnote := UiKit.label("Drop a new brands/<name>.json (brand_name, tagline, store_name, colors, logo, ad_line) and it shows up here automatically.", 14, muted)
	bv.add_child(bnote)

	# ---- AI panel
	var ap := PanelContainer.new()
	ap.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.9), 16, Color(secondary, 0.4), 2, 22))
	ap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ap.offset_left = -560
	ap.offset_right = 560
	ap.offset_top = 276
	ap.offset_bottom = 596
	add_child(ap)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 12)
	ap.add_child(av)
	av.add_child(UiKit.label("AI PRODUCT GENERATOR", 17, secondary))

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 14)
	av.add_child(prow)
	var pl := UiKit.label("Provider", 18, text_col)
	pl.custom_minimum_size = Vector2(130, 0)
	prow.add_child(pl)
	_provider_opt = OptionButton.new()
	_provider_opt.custom_minimum_size = Vector2(420, 48)
	_provider_opt.add_theme_font_size_override("font_size", 19)
	_provider_opt.add_theme_stylebox_override("normal", UiKit.stylebox(UiKit.panel_col(), 10, Color(1, 1, 1, 0.14), 1, 14))
	_provider_opt.add_theme_stylebox_override("hover", UiKit.stylebox(UiKit.panel_col().lightened(0.08), 10, primary, 2, 14))
	_provider_opt.add_theme_stylebox_override("focus", UiKit.stylebox(UiKit.panel_col(), 10, primary, 2, 14))
	_provider_opt.add_item("Local Ollama (recommended)")
	_provider_opt.add_item("Offline generator (no AI server)")
	_provider_opt.selected = 0 if Ai.provider == "ollama" else 1
	_provider_opt.item_selected.connect(func(idx: int) -> void:
		Ai.provider = "ollama" if idx == 0 else "offline"
	)
	prow.add_child(_provider_opt)

	var urow := HBoxContainer.new()
	urow.add_theme_constant_override("separation", 14)
	av.add_child(urow)
	var ul := UiKit.label("Ollama URL", 18, text_col)
	ul.custom_minimum_size = Vector2(130, 0)
	urow.add_child(ul)
	_url_edit = UiKit.line_edit("http://127.0.0.1:11434", Vector2(420, 48))
	_url_edit.text = Ai.ollama_url
	urow.add_child(_url_edit)
	var ml := UiKit.label("Model", 18, text_col)
	ml.custom_minimum_size = Vector2(80, 0)
	urow.add_child(ml)
	_model_edit = UiKit.line_edit("qwen3.5:4b", Vector2(220, 48))
	_model_edit.text = Ai.ollama_model
	urow.add_child(_model_edit)

	var brow2 := HBoxContainer.new()
	brow2.add_theme_constant_override("separation", 14)
	av.add_child(brow2)
	var b_save := UiKit.button("SAVE", "secondary", Vector2(150, 48))
	b_save.add_theme_font_size_override("font_size", 18)
	brow2.add_child(b_save)
	b_save.pressed.connect(_apply_and_save)
	var b_test := UiKit.button("TEST CONNECTION", "secondary", Vector2(250, 48))
	b_test.add_theme_font_size_override("font_size", 18)
	brow2.add_child(b_test)
	b_test.pressed.connect(_on_test)

	_status = UiKit.label("Click TEST CONNECTION to check the local model.", 18, muted)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(_status)
	var note := UiKit.label("The game always works: if the local model is unreachable or a key is missing, the built-in offline generator fills the shelves. A cloud OpenAI-compatible API can also be set in user://settings.cfg (provider=openai).", 14, muted)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(note)

	# back
	var b_back := UiKit.button("BACK", "ghost", Vector2(240, 52))
	b_back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	b_back.offset_left = -120
	b_back.offset_right = 120
	b_back.offset_top = -76
	b_back.offset_bottom = -24
	add_child(b_back)
	b_back.pressed.connect(func() -> void:
		_apply_and_save()
		back.emit()
	)


func _apply_and_save() -> void:
	Ai.ollama_url = _url_edit.text.strip_edges().trim_suffix("/")
	if Ai.ollama_url == "":
		Ai.ollama_url = "http://127.0.0.1:11434"
	Ai.ollama_model = _model_edit.text.strip_edges()
	if Ai.ollama_model == "":
		Ai.ollama_model = "qwen3.5:4b"
	Ai.provider = "ollama" if _provider_opt.selected == 0 else "offline"
	Ai.save_settings()


func _on_test() -> void:
	_apply_and_save()
	_status.text = "Testing…"
	_status.add_theme_color_override("font_color", UiKit.muted())
	Ai.test_connection(func(ok: bool, msg: String) -> void:
		if not is_instance_valid(_status):
			return
		_status.text = ("●  " if ok else "○  ") + msg
		_status.add_theme_color_override("font_color", Color("#7dff9b") if ok else Color("#ffb020"))
	)
