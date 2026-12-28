extends Node
## Root router: title -> (join screen) -> product call -> store round -> results.
## Handles solo-vs-bot and host-authoritative LAN 1v1.
## Debug args for automated tests:
##   --autohost | --autoclient=IP | --autobot   [--roundtime=N] [--offline] [--autoquit]

var _ui_layer: CanvasLayer
var _world: Node3D
var _screen: Control
var store: Store
var player: Player
var bot                    # Bot (solo) or RemoteCart (LAN)
var rival_avatar: RemoteAvatar
var client_cart: Cart      # host-side authoritative cart of the joining client
var hud: Hud
var _round_active := false
var _online := false

var _debug_mode := ""
var _debug_client_ip := "127.0.0.1"
var _debug_quit := false


func _ready() -> void:
	get_window().title = "Cart Rush"
	ThemeDB.fallback_font = load("res://assets/fonts/Poppins-SemiBold.ttf")
	_parse_debug_args()
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	Brand.brand_changed.connect(_on_brand_changed)
	Net.take_requested.connect(_on_net_take_requested)
	Net.take_result.connect(_on_net_take_result)
	Net.take_rejected.connect(_on_net_take_rejected)
	Net.cart_update.connect(_on_net_cart_update)
	Net.pose_received.connect(_on_net_pose)
	Net.finish_received.connect(_on_net_finish)
	Net.peer_disconnected.connect(_on_net_peer_disconnected)
	Net.connection_failed.connect(_on_net_connection_failed)
	match _debug_mode:
		"host":
			call_deferred("_debug_start_host")
		"client":
			call_deferred("_debug_start_client")
		"bot":
			call_deferred("_debug_start_bot")
		_:
			goto_title()
			Ai.warmup()


func _parse_debug_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autohost":
			_debug_mode = "host"
		elif arg.begins_with("--autoclient="):
			_debug_mode = "client"
			_debug_client_ip = arg.get_slice("=", 1)
		elif arg == "--autobot":
			_debug_mode = "bot"
		elif arg.begins_with("--roundtime="):
			Game.round_time = float(arg.get_slice("=", 1))
		elif arg == "--offline":
			Ai.provider = "offline"
		elif arg == "--autoquit":
			_debug_quit = true


func _debug_start_host() -> void:
	if not Net.host_game():
		print("AUTO HOST FAILED: port busy")
		get_tree().quit(1)
		return
	goto_product_call("host")


func _debug_start_client() -> void:
	Net.connected_to_host.connect(func() -> void: goto_product_call("join"), CONNECT_ONE_SHOT)
	if not Net.join_game(_debug_client_ip):
		print("AUTO CLIENT FAILED: bad address")
		get_tree().quit(1)


func _debug_start_bot() -> void:
	goto_product_call("bot")


# ---------------------------------------------------------------- screens

func _on_brand_changed() -> void:
	if _screen is TitleScreen:
		goto_title()
	elif _screen is SettingsScreen:
		goto_settings()


func _clear_round() -> void:
	_round_active = false
	if hud != null and is_instance_valid(hud):
		hud.queue_free()
	hud = null
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = null
	if bot != null and is_instance_valid(bot):
		bot.queue_free()
	bot = null
	if rival_avatar != null and is_instance_valid(rival_avatar):
		rival_avatar.queue_free()
	rival_avatar = null
	client_cart = null
	if store != null and is_instance_valid(store):
		store.queue_free()
	store = null


func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null


func goto_title() -> void:
	_clear_round()
	_clear_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var s := TitleScreen.new()
	_screen = s
	_ui_layer.add_child(s)
	s.play_bot.connect(func() -> void: goto_product_call("bot"))
	s.host_game.connect(_on_host)
	s.join_game.connect(_on_join)
	s.open_settings.connect(goto_settings)
	s.quit_game.connect(func() -> void:
		Net.leave()
		get_tree().quit()
	)


func goto_settings() -> void:
	_clear_round()
	_clear_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var s := SettingsScreen.new()
	_screen = s
	_ui_layer.add_child(s)
	s.back.connect(goto_title)


func _on_host() -> void:
	if Net.host_game():
		goto_product_call("host")
	else:
		_notice("Could not open port %d. Close the other host window and try again." % Net.DEFAULT_PORT)


func _on_join() -> void:
	_clear_round()
	_clear_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var s := JoinScreen.new()
	_screen = s
	_ui_layer.add_child(s)
	s.joined.connect(func() -> void: goto_product_call("join"))
	s.back.connect(goto_title)


func goto_product_call(mode: String) -> void:
	_clear_round()
	_clear_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_online = mode == "host" or mode == "join"
	if not _online:
		Net.leave()
	Game.mode = mode
	Game.reset_match()
	var s := ProductCall.new()
	if _debug_mode != "":
		if mode == "join":
			s.debug_reqs = ["perfume", "milk chocolate bar", "wireless headphones"]
		else:
			s.debug_reqs = ["running shoes", "energy drink", "watermelon"]
	_screen = s
	_ui_layer.add_child(s)
	s.back.connect(_on_product_call_back)
	s.done.connect(_on_products_ready)


func _on_product_call_back() -> void:
	if Net.online:
		Net.leave()
	goto_title()


func _on_products_ready(products: Array, source: String) -> void:
	Game.products = products
	Game.ai_source = source
	start_round()


# ---------------------------------------------------------------- round

func start_round() -> void:
	_clear_screen()
	_clear_round()
	store = Store.new()
	_world.add_child(store)
	store.build(Game.products)
	if _online:
		var host_side := Game.mode == "host"
		player = Player.new()
		player.store = store
		player.online = true
		player.position = Vector3(-1.7, 0.05, 7.2) if host_side else Vector3(1.7, 0.05, 7.2)
		player.net_take_requested.connect(_on_player_take_requested)
		_world.add_child(player)
		rival_avatar = RemoteAvatar.new()
		rival_avatar.position = Vector3(1.7, 0.05, 7.2) if host_side else Vector3(-1.7, 0.05, 7.2)
		_world.add_child(rival_avatar)
		var rc := RemoteCart.new()
		add_child(rc)
		bot = rc
		client_cart = Cart.new(Game.cart_capacity) if host_side else null
		hud = Hud.new()
		add_child(hud)
		hud.setup(player, bot)
		hud.go.connect(_on_go)
		if host_side:
			hud.time_up.connect(_end_round)
		_round_active = true
		hud.begin(3.0, Game.round_time)
	else:
		player = Player.new()
		player.store = store
		player.position = Vector3(-1.7, 0.05, 7.2)
		_world.add_child(player)
		var b := Bot.new()
		b.store = store
		b.position = Vector3(1.7, 0.05, 7.2)
		_world.add_child(b)
		bot = b
		hud = Hud.new()
		add_child(hud)
		hud.setup(player, bot)
		hud.go.connect(_on_go)
		hud.time_up.connect(_end_round)
		_round_active = true
		hud.begin(3.0, Game.round_time)
	if _debug_mode != "":
		print("AUTO ROUND START role=%s products=%d online=%s source=%s" % [Game.mode, Game.products.size(), str(_online), Game.ai_source])


func _on_go() -> void:
	if player != null and is_instance_valid(player):
		player.frozen = false
	if not _online and bot != null and bot is Bot:
		(bot as Bot).frozen = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if _debug_mode != "":
		_debug_autotake()


func _debug_autotake() -> void:
	for i in range(10):
		await get_tree().create_timer(0.6).timeout
		if not _round_active or store == null or player == null:
			return
		var ids: Array = []
		for id in store.items.keys():
			if not store.items[id]["taken"]:
				ids.append(str(id))
		if ids.is_empty():
			return
		# prefer requested items ("p*") that still fit
		var pick := str(ids[0])
		for id in ids:
			if id.begins_with("p") and player.cart.fits(store.items[id]["data"]):
				pick = id
				break
		player.focused_id = pick
		player._try_grab()
		await get_tree().physics_frame


func _end_round() -> void:
	if not _round_active:
		return
	_round_active = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _online and Game.mode != "host":
		return  # client waits for the host's finish message
	var pv: float = player.cart.value
	var rv: float
	var rival_used: float
	var rival_items: Array
	if _online:
		rv = client_cart.value
		rival_used = client_cart.used
		rival_items = client_cart.items.duplicate(true)
	else:
		rv = bot.cart.value
		rival_used = bot.cart.used
		rival_items = bot.cart.items.duplicate(true)
	var winner := "draw"
	if pv > rv + 0.0001:
		winner = "player"
	elif rv > pv + 0.0001:
		winner = "rival"
	var res := {
		"winner": winner,
		"player": {"value": pv, "used": player.cart.used, "items": player.cart.items.duplicate(true)},
		"rival": {"value": rv, "used": rival_used, "items": rival_items},
		"capacity": player.cart.capacity,
		"source": Game.ai_source,
	}
	if _online:
		Net.send_finish(res)
	_clear_round()
	goto_results(res)


func goto_results(res: Dictionary) -> void:
	_clear_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var s := ResultsScreen.new()
	s.result = res
	_screen = s
	_ui_layer.add_child(s)
	s.play_again.connect(func() -> void:
		if _online:
			goto_product_call("host" if Game.mode == "host" else "join")
		else:
			goto_product_call("bot")
	)
	s.main_menu.connect(func() -> void:
		Net.leave()
		goto_title()
	)
	if _debug_mode != "":
		print("AUTO RESULT: " + JSON.stringify({
			"role": Game.mode,
			"winner": res.get("winner"),
			"player": res.get("player", {}).get("value"),
			"rival": res.get("rival", {}).get("value"),
			"p_items": res.get("player", {}).get("items", []).size(),
			"r_items": res.get("rival", {}).get("items", []).size(),
		}))
		if _debug_quit:
			await get_tree().create_timer(1.0).timeout
			Net.leave()
			await get_tree().process_frame
			get_tree().quit(0)


# ---------------------------------------------------------------- LAN net handlers

func _on_player_take_requested(id: String) -> void:
	Net.request_take(id)


func _on_net_take_requested(sender: int, id: String) -> void:
	if not _round_active or store == null or not _online:
		return
	var data: Dictionary = store.get_item_data(id)
	if data.is_empty():
		Net.send_take_reject(id, sender)
		return
	if sender == 1:
		if player == null or not player.cart.fits(data):
			Net.send_take_reject(id, sender)
			return
		Net.send_take_result(id, 1)
		# the local take_result handler ran synchronously and updated player.cart
		Net.send_cart_update(1, player.cart.value, player.cart.used, player.cart.items.size())
	else:
		if client_cart == null or not client_cart.fits(data):
			Net.send_take_reject(id, sender)
			return
		Net.send_take_result(id, sender)
		client_cart.add(data)
		Net.send_cart_update(sender, client_cart.value, client_cart.used, client_cart.items.size())


func _on_net_take_result(id: String, who: int) -> void:
	if not _round_active or store == null:
		return
	if who == Net.my_id():
		if player != null:
			player.apply_taken(id)
	else:
		var data: Dictionary = store.get_item_data(id)
		if data.is_empty():
			return
		store.take_item(id)
		if hud != null and is_instance_valid(hud):
			hud._on_bot_grabbed(data)


func _on_net_take_rejected(id: String) -> void:
	if _round_active and player != null:
		player.reject_take(id)


func _on_net_cart_update(who: int, value: float, used: float, count: int) -> void:
	if not _round_active or bot == null or not (bot is RemoteCart):
		return
	if who != Net.my_id():
		(bot as RemoteCart).set_stats(value, used, count)


func _on_net_pose(pos: Vector3, yaw: float, pitch: float) -> void:
	if rival_avatar != null and is_instance_valid(rival_avatar):
		rival_avatar.set_target(pos, yaw, pitch)


func _on_net_finish(result: Dictionary) -> void:
	if not _online or Game.mode != "join" or not _round_active:
		return
	var w := str(result.get("winner", "draw"))
	var flipped := "draw"
	if w == "player":
		flipped = "rival"
	elif w == "rival":
		flipped = "player"
	var swapped := {
		"winner": flipped,
		"player": result.get("rival", {}),
		"rival": result.get("player", {}),
		"capacity": result.get("capacity", Game.cart_capacity),
		"source": result.get("source", "offline"),
	}
	_round_active = false
	_clear_round()
	goto_results(swapped)


func _on_net_peer_disconnected() -> void:
	# deferred: never close the ENet peer from inside its own disconnect signal
	call_deferred("_handle_peer_disconnect")


func _handle_peer_disconnect() -> void:
	if not is_inside_tree():
		return
	var was_round := _round_active
	if was_round:
		_clear_round()
	Net.leave()
	if was_round or not (_screen is TitleScreen):
		_notice("Rival disconnected — back to the menu." if was_round else "Connection closed.")
		goto_title()


func _on_net_connection_failed() -> void:
	if _debug_mode == "client":
		print("AUTO CLIENT FAILED: connection failed")
		get_tree().quit(1)


# ---------------------------------------------------------------- misc

func _notice(text: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "Cart Rush"
	dlg.dialog_text = text
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_back"):
		if _round_active:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return
	if _round_active and Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE and event is InputEventMouseButton and event.pressed:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		get_viewport().set_input_as_handled()
