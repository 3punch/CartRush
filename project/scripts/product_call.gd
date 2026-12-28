class_name ProductCall
extends Control
## Pre-round screen: each player names 3 products; the AI invents, prices and stocks them.
## Modes: "bot" (solo), "host" (LAN host: generates for both), "join" (LAN client: sends its list).

signal done(products: Array, source: String)
signal back

const SUGGESTIONS := ["running shoes", "energy drink", "watermelon", "perfume", "wireless headphones", "milk chocolate bar", "potato chips", "toothpaste", "instant coffee", "strawberry jam", "cereal box", "olive oil"]
const RIVAL_POOL := ["milk chocolate bar", "perfume", "wireless headphones", "spicy instant noodles", "protein bar", "designer sunglasses", "energy drink", "toothpaste", "matcha tin", "running shoes", "pizza box", "bath bombs"]
const TIPS := ["Reading your requests…", "Inventing brand names…", "Estimating realistic prices…", "Measuring cart volume…", "Writing silly slogans…", "Placing items on the New Arrivals island…"]

var debug_reqs: Array = []

var _edits: Array = []
var _rival_reqs: Array = []
var _rival_labels: Array = []
var _rival_note: Label
var _sub: Label
var _b_go: Button
var _busy := false
var _peer_ready := false
var _host_ready := false
var _debug_pending := false
var _overlay: Control
var _ov_title: Label
var _ov_tip: Label
var _ov_model: Label
var _dots_t := 0.0
var _tip_i := 0
var _tip_t := 0.0
var _ov_mode := "ai"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Game.mode == "host":
		_peer_ready = multiplayer.get_peers().size() > 0
	else:
		_pick_rival_requests()
	_build()
	_connect_net()
	_refresh_online_ui()
	if not debug_reqs.is_empty():
		call_deferred("_debug_start")


func _pick_rival_requests() -> void:
	var pool := RIVAL_POOL.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := randi() % (i + 1)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	_rival_reqs = pool.slice(0, 3)


func _connect_net() -> void:
	if Game.mode == "host":
		Net.peer_connected.connect(_on_peer_connected)
		Net.requests_received.connect(_on_requests_received)
	elif Game.mode == "join":
		Net.begin_received.connect(_on_begin_received)


func _build() -> void:
	add_child(UiKit.bg_rect())
	var primary := UiKit.primary()
	var secondary := UiKit.secondary()
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()

	# header
	var head := VBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_CENTER_TOP)
	head.offset_left = -640
	head.offset_right = 640
	head.offset_top = 30
	head.offset_bottom = 140
	head.add_theme_constant_override("separation", 6)
	add_child(head)
	var step_title := "STEP 1 — NAME YOUR 3 PRODUCTS"
	if Game.mode == "host":
		step_title = "STEP 1 — HOST: NAME YOUR 3 PRODUCTS"
	elif Game.mode == "join":
		step_title = "STEP 1 — NAME YOUR 3 PRODUCTS"
	head.add_child(UiKit.label(step_title, 42, text_col, HORIZONTAL_ALIGNMENT_CENTER))
	_sub = UiKit.label("", 18, muted, HORIZONTAL_ALIGNMENT_CENTER)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size = Vector2(1180, 0)
	head.add_child(_sub)
	if Game.mode == "bot":
		_sub.text = "Type anything. The local AI invents each product, prices it and stocks it on the New Arrivals island. Highest cart value after 90s wins."

	# main row
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.offset_left = -600
	row.offset_right = 600
	row.offset_top = -205
	row.offset_bottom = 215
	row.add_theme_constant_override("separation", 40)
	add_child(row)

	# left: inputs + suggestions
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)
	for i in range(3):
		left.add_child(UiKit.label("PRODUCT %d" % (i + 1), 15, primary))
		var e := UiKit.line_edit("e.g. %s" % SUGGESTIONS[(i * 3) % SUGGESTIONS.size()], Vector2(560, 50))
		e.max_length = 40
		left.add_child(e)
		_edits.append(e)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	left.add_child(gap)
	left.add_child(UiKit.label("QUICK IDEAS — click to fill the next empty box", 14, muted))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	left.add_child(flow)
	for s in SUGGESTIONS:
		var chip := UiKit.button(str(s), "ghost", Vector2(0, 34))
		chip.add_theme_font_size_override("font_size", 15)
		chip.pressed.connect(_fill_next.bind(str(s)))
		flow.add_child(chip)

	# right: rival card
	var rival_panel := PanelContainer.new()
	rival_panel.custom_minimum_size = Vector2(400, 0)
	rival_panel.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.9), 16, Color(secondary, 0.6), 2, 20))
	row.add_child(rival_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	rival_panel.add_child(rv)
	rv.add_child(UiKit.label("RIVAL'S LIST", 20, secondary))
	_rival_note = UiKit.label("", 14, muted)
	_rival_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_rival_note)
	for i in range(3):
		var rl := UiKit.label("•  ???", 21, text_col)
		rv.add_child(rl)
		_rival_labels.append(rl)
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 4)
	rv.add_child(sp2)
	var rnote2 := UiKit.label("Both carts share the same 48 L limit. Value density ($ per liter) is everything: a $450/L perfume beats a $1/L watermelon.", 14, muted)
	rnote2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(rnote2)

	if Game.mode == "host":
		_rival_note.text = "The rival's 3 requests arrive from the joining player. Only ONE of each item is stocked — first to grab it wins."
	elif Game.mode == "join":
		_rival_note.text = "The host's 3 products stay secret until the round begins. Your items get the lime ring on the island; the host's get the orange ring."
	else:
		_rival_note.text = "The rival shopper already called in these three requests. The AI stocks them too — and there is only ONE of each in the store."
		_set_rival_labels(_rival_reqs)

	# bottom buttons
	var btns := HBoxContainer.new()
	btns.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btns.offset_left = -380
	btns.offset_right = 380
	btns.offset_top = -100
	btns.offset_bottom = -42
	btns.add_theme_constant_override("separation", 16)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(btns)
	var b_back := UiKit.button("BACK", "ghost", Vector2(170, 56))
	btns.add_child(b_back)
	b_back.pressed.connect(func() -> void:
		if _busy and not Net.online:
			return
		if Net.online:
			Net.leave()
		back.emit()
	)
	_b_go = UiKit.button("GENERATE & STOCK  ✨", "primary", Vector2(480, 56))
	btns.add_child(_b_go)
	_b_go.pressed.connect(_on_generate)

	# AI info line
	var info := ""
	if Game.mode == "join":
		info = "AI runs on the host's machine — products, prices and volumes are generated there"
	elif Ai.provider == "ollama":
		info = "AI: %s — runs locally, no internet needed" % Ai.provider_label()
	else:
		info = "AI: %s" % Ai.provider_label()
	var info_lbl := UiKit.label(info, 14, muted, HORIZONTAL_ALIGNMENT_CENTER)
	info_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	info_lbl.offset_left = -520
	info_lbl.offset_right = 520
	info_lbl.offset_top = -32
	info_lbl.offset_bottom = -12
	add_child(info_lbl)

	_build_overlay()


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	_ov_title = UiKit.label("AI is stocking the shelves", 48, UiKit.primary(), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_ov_title)
	_ov_tip = UiKit.label(TIPS[0], 22, UiKit.text_col(), HORIZONTAL_ALIGNMENT_CENTER)
	_ov_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ov_tip.custom_minimum_size = Vector2(760, 0)
	v.add_child(_ov_tip)
	var model_line := "local model: %s" % Ai.ollama_model if Ai.provider == "ollama" else Ai.provider_label()
	if Game.mode == "join":
		model_line = "host's local model — this window waits for the shelves to be stocked"
	_ov_model = UiKit.label(model_line, 16, UiKit.muted(), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_ov_model)


func _set_rival_labels(reqs: Array) -> void:
	for i in range(_rival_labels.size()):
		var t := str(reqs[i]) if i < reqs.size() else "???"
		(_rival_labels[i] as Label).text = "•  %s" % t


func _refresh_online_ui() -> void:
	if _b_go == null:
		return
	if Game.mode == "host":
		if _peer_ready:
			_sub.text = "RIVAL CONNECTED ✓ — type your 3 products and press GENERATE. Your rival's list appears on the right."
			_b_go.disabled = false
		else:
			_sub.text = "HOSTING on %s : %d — waiting for the rival to join…  (same Wi-Fi: the rival enters this IP in JOIN 1v1)" % [Net.local_ip(), Net.DEFAULT_PORT]
			_b_go.disabled = true
	elif Game.mode == "join":
		_sub.text = "Type your 3 products. When you press GENERATE, your list goes to the host and the host's local AI stocks the shelves for both players."
		_b_go.disabled = false
	else:
		_b_go.disabled = false


# ---------------------------------------------------------------- network events

func _on_peer_connected() -> void:
	_peer_ready = true
	_refresh_online_ui()
	if _debug_pending:
		_debug_pending = false
		_on_generate()


func _on_requests_received(reqs: Array) -> void:
	_rival_reqs = reqs.duplicate()
	Game.rival_requests = _rival_reqs.duplicate()
	_set_rival_labels(_rival_reqs)
	if _host_ready:
		_host_ready = false
		_start_ai()


func _on_begin_received(products: Array, source: String, _countdown: float, _round_time: float) -> void:
	_busy = false
	if _overlay != null:
		_overlay.visible = false
	var swapped: Array = []
	for p in products:
		var q: Dictionary = p.duplicate(true)
		q["for"] = "rival" if str(q.get("for", "player")) == "player" else "player"
		swapped.append(q)
	var rival_reqs: Array = []
	for q in swapped:
		if str(q.get("for", "")) == "rival":
			rival_reqs.append(str(q.get("request", "")))
	Game.rival_requests = rival_reqs
	done.emit(swapped, source)


# ---------------------------------------------------------------- actions

func _debug_start() -> void:
	for i in range(3):
		if i < debug_reqs.size():
			(_edits[i] as LineEdit).text = str(debug_reqs[i])
	if Game.mode == "host":
		if _peer_ready:
			_on_generate()
		else:
			_debug_pending = true
	else:
		_on_generate()


func _fill_next(text: String) -> void:
	for e in _edits:
		var le := e as LineEdit
		if le.text.strip_edges() == "":
			le.text = text
			le.grab_focus()
			return
	(_edits[0] as LineEdit).text = text


func _on_generate() -> void:
	if _busy:
		return
	if Game.mode == "host" and not _peer_ready:
		return
	_busy = true
	var reqs: Array = []
	for e in _edits:
		reqs.append((e as LineEdit).text.strip_edges())
	for i in range(3):
		if str(reqs[i]) == "":
			reqs[i] = SUGGESTIONS[randi() % SUGGESTIONS.size()]
			(_edits[i] as LineEdit).text = reqs[i]
	Game.player_requests = reqs
	if Game.mode == "join":
		Game.rival_requests = []
		_show_overlay("join_wait")
		Net.submit_requests(reqs)
		return
	if Game.mode == "host":
		if _rival_reqs.size() < 3:
			_host_ready = true
			_show_overlay("wait_rival")
			return
		Game.rival_requests = _rival_reqs.duplicate()
		_start_ai()
		return
	Game.rival_requests = _rival_reqs.duplicate()
	_show_overlay("ai")
	Ai.generation_finished.connect(_on_ai_done, CONNECT_ONE_SHOT)
	Ai.generate_products(reqs, _rival_reqs)


func _start_ai() -> void:
	_show_overlay("ai")
	Ai.generation_finished.connect(_on_ai_done_host, CONNECT_ONE_SHOT)
	Ai.generate_products(Game.player_requests, Game.rival_requests)


func _on_ai_done(products: Array, source: String) -> void:
	_busy = false
	_overlay.visible = false
	done.emit(products, source)


func _on_ai_done_host(products: Array, source: String) -> void:
	_busy = false
	_overlay.visible = false
	Net.send_begin(products, source, 3.0, Game.round_time)
	done.emit(products, source)


func _show_overlay(mode: String) -> void:
	_ov_mode = mode
	_overlay.visible = true
	_dots_t = 0.0
	_tip_i = 0
	_tip_t = 0.0
	if mode == "ai":
		_ov_tip.text = TIPS[0]
	elif mode == "wait_rival":
		_ov_tip.text = "Your rival is connected — their 3 requests will arrive in a moment."
	else:
		_ov_tip.text = "Your list was sent to the host. The host's AI is inventing products, prices and volumes for both of you…"


func _process(delta: float) -> void:
	if _overlay == null or not _overlay.visible:
		return
	_dots_t += delta
	var dots := ".".repeat(1 + int(_dots_t * 2.0) % 3)
	if _ov_mode == "ai":
		_tip_t += delta
		if _tip_t > 2.0:
			_tip_t = 0.0
			_tip_i = (_tip_i + 1) % TIPS.size()
			_ov_tip.text = TIPS[_tip_i]
		var base := "AI is stocking the shelves" if Ai.provider != "offline" else "Stocking the shelves"
		_ov_title.text = base + dots
	elif _ov_mode == "wait_rival":
		_ov_title.text = "Waiting for rival's list" + dots
	else:
		_ov_title.text = "Waiting for the host's AI" + dots
