class_name Hud
extends CanvasLayer
## In-round HUD: timer, cart meter, rival value, crosshair, grab prompt, toasts, countdown.

signal go
signal time_up

const BAR_W := 264.0
const BAR_H := 14.0

var player: Player
var bot  # Bot in solo mode, RemoteCart in LAN mode

var _state := "idle"  # countdown | running | ended
var _countdown := 3.0
var _time_left := 90.0
var _total := 90.0
var _focus_data: Dictionary = {}

var _timer: Label
var _value: Label
var _used: Label
var _bar_fill: ColorRect
var _rival_value: Label
var _rival_items: Label
var _prompt: PanelContainer
var _prompt_label: Label
var _toast: Label
var _big: Label
var _toast_tween: Tween


func _ready() -> void:
	layer = 5
	_build()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	var text_col := Color("#f2f4f8")
	var muted := Color("#9aa3b2")

	# timer (top center)
	_timer = UiKit.label("1:30", 54, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	_timer.add_theme_font_override("font", UiKit.display_font())
	_timer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer.offset_left = -200
	_timer.offset_right = 200
	_timer.offset_top = 8
	_timer.offset_bottom = 84
	_timer.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.95))
	_timer.add_theme_constant_override("outline_size", 12)
	root.add_child(_timer)
	var sub := UiKit.label("90s · 48 L cart · highest cart value wins", 15, muted, HORIZONTAL_ALIGNMENT_CENTER)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.offset_left = -260
	sub.offset_right = 260
	sub.offset_top = 88
	sub.offset_bottom = 108
	root.add_child(sub)

	# left panel: YOU
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", UiKit.stylebox(Color(Brand.color("color_bg", Color("#0e1320")), 0.82), 14, Color(primary, 0.55), 2, 16))
	lp.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lp.offset_left = 18
	lp.offset_right = 18 + 312
	lp.offset_top = 18
	lp.offset_bottom = 160
	root.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lp.add_child(lv)
	lv.add_child(UiKit.label("YOU", 16, primary))
	_value = UiKit.label("$0.00", 36, text_col)
	lv.add_child(_value)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(1, 1, 1, 0.12)
	bar_bg.custom_minimum_size = Vector2(BAR_W, BAR_H)
	lv.add_child(bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.color = primary
	_bar_fill.size = Vector2(0, BAR_H)
	bar_bg.add_child(_bar_fill)
	_used = UiKit.label("0.0 / 48 L · 0 items", 16, muted)
	lv.add_child(_used)

	# right panel: RIVAL
	var rp := PanelContainer.new()
	rp.add_theme_stylebox_override("panel", UiKit.stylebox(Color(Brand.color("color_bg", Color("#0e1320")), 0.82), 14, Color(secondary, 0.55), 2, 16))
	rp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rp.offset_left = -18 - 280
	rp.offset_right = -18
	rp.offset_top = 18
	rp.offset_bottom = 132
	root.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rp.add_child(rv)
	rv.add_child(UiKit.label("RIVAL", 16, secondary))
	_rival_value = UiKit.label("$0.00", 32, text_col)
	rv.add_child(_rival_value)
	_rival_items = UiKit.label("0 items", 15, muted)
	rv.add_child(_rival_items)

	# crosshair
	var cross := ColorRect.new()
	cross.color = Color(1, 1, 1, 0.85)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -3
	cross.offset_right = 3
	cross.offset_top = -3
	cross.offset_bottom = 3
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)

	# grab prompt (below crosshair)
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UiKit.stylebox(Color(Brand.color("color_bg", Color("#0e1320")), 0.86), 12, Color(primary, 0.6), 2, 18))
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.offset_left = -320
	_prompt.offset_right = 320
	_prompt.offset_top = 86
	_prompt.offset_bottom = 134
	_prompt.visible = false
	root.add_child(_prompt)
	_prompt_label = UiKit.label("", 21, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.add_child(_prompt_label)

	# toast (feedback line)
	_toast = UiKit.label("", 26, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = 150
	_toast.offset_bottom = 190
	_toast.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# big center text (countdown / GO / TIME'S UP)
	_big = UiKit.label("", 116, primary, HORIZONTAL_ALIGNMENT_CENTER)
	_big.add_theme_font_override("font", UiKit.display_font())
	_big.set_anchors_preset(Control.PRESET_CENTER)
	_big.offset_left = -460
	_big.offset_right = 460
	_big.offset_top = -120
	_big.offset_bottom = 120
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.95))
	_big.add_theme_constant_override("outline_size", 22)
	root.add_child(_big)

	# bottom hints
	var hints := UiKit.label("WASD move · Shift sprint · Space jump · E / LMB grab · Q drop last · Esc release mouse", 14, muted, HORIZONTAL_ALIGNMENT_CENTER)
	hints.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hints.offset_top = -58
	hints.offset_bottom = -36
	root.add_child(hints)

	# brand corner (bottom-left)
	var sp := UiKit.label("Sponsored by %s — %s" % [Brand.text("brand_name", ""), Brand.text("tagline", "")], 14, Color(primary, 0.9))
	sp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	sp.offset_left = 18
	sp.offset_right = 640
	sp.offset_top = -34
	sp.offset_bottom = -12
	root.add_child(sp)

	# AI note (bottom-right)
	var ai_note := "AI products: offline generator"
	if Game.ai_source == "ollama":
		ai_note = "AI products: local %s" % Ai.ollama_model
	elif Game.ai_source == "openai":
		ai_note = "AI products: %s" % Ai.openai_model
	var an := UiKit.label(ai_note, 14, muted, HORIZONTAL_ALIGNMENT_RIGHT)
	an.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	an.offset_left = -480
	an.offset_right = -18
	an.offset_top = -34
	an.offset_bottom = -12
	root.add_child(an)


# ---------------------------------------------------------------- wiring

func setup(p: Player, b) -> void:
	player = p
	bot = b
	player.cart_changed.connect(_on_player_cart)
	player.focus_changed.connect(_on_focus)
	player.grab_result.connect(_on_grab_result)
	player.item_dropped.connect(_on_dropped)
	bot.cart_changed.connect(_on_bot_cart)
	if bot.has_signal("bot_grabbed"):
		bot.bot_grabbed.connect(_on_bot_grabbed)
	_refresh_player(player.cart)
	_refresh_bot(bot.cart)


func begin(countdown: float = 3.0, round_time: float = 90.0) -> void:
	_total = round_time
	_time_left = round_time
	_countdown = countdown
	_state = "countdown"
	_big.text = str(int(ceil(countdown)))
	_update_timer()


func _process(delta: float) -> void:
	if _state == "countdown":
		_countdown -= delta
		if _countdown > 0.0:
			_big.text = str(int(ceil(_countdown)))
		else:
			_state = "running"
			_time_left = _total
			_big.text = "GO!"
			var tw := create_tween()
			tw.tween_interval(0.6)
			tw.tween_callback(func() -> void:
				if _state == "running":
					_big.text = ""
			)
			go.emit()
	elif _state == "running":
		_time_left = maxf(0.0, _time_left - delta)
		_update_timer()
		if _time_left <= 0.0:
			_state = "ended"
			_big.text = "TIME'S UP!"
			time_up.emit()


func _update_timer() -> void:
	var t := int(ceil(_time_left))
	_timer.text = "%d:%02d" % [int(t / 60.0), t % 60]
	if _time_left <= 10.5 and _state == "running":
		_timer.add_theme_color_override("font_color", Color("#ff6b6b"))
	else:
		_timer.add_theme_color_override("font_color", Color("#f2f4f8"))


# ---------------------------------------------------------------- updates

func _on_player_cart(cart: Cart) -> void:
	_refresh_player(cart)
	_refresh_prompt()


func _refresh_player(cart: Cart) -> void:
	_value.text = "$%.2f" % cart.value
	_used.text = "%.1f / %.0f L · %d items" % [cart.used, cart.capacity, cart.items.size()]
	var ratio := clampf(cart.used / maxf(cart.capacity, 0.01), 0.0, 1.0)
	_bar_fill.size = Vector2(BAR_W * ratio, BAR_H)
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	if ratio >= 0.999:
		_bar_fill.color = Color("#ff5a5a")
	elif ratio >= 0.8:
		_bar_fill.color = Color("#ffb020")
	else:
		_bar_fill.color = primary


func _on_bot_cart(cart: Cart) -> void:
	_refresh_bot(cart)


func _refresh_bot(cart: Cart) -> void:
	_rival_value.text = "$%.2f" % cart.value
	_rival_items.text = "%d items" % cart.items.size()


func _on_focus(data: Dictionary) -> void:
	_focus_data = data
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _focus_data.is_empty() or player == null:
		_prompt.visible = false
		return
	_prompt.visible = true
	var d := _focus_data
	var price := float(d.get("price", 0.0))
	var vol := float(d.get("volume_l", 0.0))
	var dens := price / maxf(vol, 0.01)
	if player.cart.fits(d):
		_prompt_label.text = "[E] Grab  %s  ·  $%.2f  ·  %.2f L  ($%.1f/L)" % [str(d.get("name", "?")), price, vol, dens]
		_prompt_label.add_theme_color_override("font_color", Color("#f2f4f8"))
	else:
		_prompt_label.text = "%s needs %.2f L — only %.1f L free (press Q to drop last)" % [str(d.get("name", "?")), vol, player.cart.remaining()]
		_prompt_label.add_theme_color_override("font_color", Color("#ff8080"))


func _on_grab_result(ok: bool, data: Dictionary, reason: String) -> void:
	if ok:
		_toast_msg("+$%.2f  %s" % [float(data.get("price", 0.0)), str(data.get("name", ""))], Color("#7dff9b"))
	elif reason == "full":
		_toast_msg("Cart full! %s needs %.2f L" % [str(data.get("name", "")), float(data.get("volume_l", 0.0))], Color("#ff8080"))
	elif reason == "gone":
		_toast_msg("Too late — %s was just taken!" % str(data.get("name", "that item")), Color("#ff8080"))
	elif reason == "empty":
		_toast_msg("Nothing to drop", Color("#ffb020"))


func _on_dropped(data: Dictionary) -> void:
	_toast_msg("-$%.2f  %s removed" % [float(data.get("price", 0.0)), str(data.get("name", ""))], Color("#ffb020"))


func _on_bot_grabbed(data: Dictionary) -> void:
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	_toast_msg("RIVAL took %s  (+$%.2f)" % [str(data.get("name", "")), float(data.get("price", 0.0))], secondary.lightened(0.2))


func _toast_msg(text: String, color: Color) -> void:
	_toast.text = text
	_toast.modulate = Color(color.r, color.g, color.b, 1.0)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.5)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.45)
