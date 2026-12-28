extends Node
## Headless smoke test for Cart Rush core systems.
## Run: godot --headless --path project res://tests/smoke.tscn

var fails := 0
var _gen_result: Array = []
var _gen_done := false
var _offline_products: Array = []


func _ready() -> void:
	await get_tree().process_frame
	await _test_offline_ai()
	await _test_round_sim()
	await _test_ollama_ai()
	print("SMOKE RESULT: %s (fails=%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok: " + msg)
	else:
		fails += 1
		print("  FAIL: " + msg)


func _on_gen(products: Array, source: String) -> void:
	_gen_result = [products, source]
	_gen_done = true


func _generate_and_wait(player_reqs: Array, rival_reqs: Array, timeout: float) -> Array:
	_gen_result = []
	_gen_done = false
	Ai.generation_finished.connect(_on_gen, CONNECT_ONE_SHOT)
	Ai.generate_products(player_reqs, rival_reqs)
	var t := 0.0
	while not _gen_done and t < timeout:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	if not _gen_done:
		if Ai.generation_finished.is_connected(_on_gen):
			Ai.generation_finished.disconnect(_on_gen)
		return []
	return _gen_result


func _test_offline_ai() -> void:
	print("== offline AI generator ==")
	Ai.provider = "offline"
	var res: Array = await _generate_and_wait(["running shoes", "energy drink", "watermelon"], ["milk chocolate bar", "perfume", "wireless headphones"], 5.0)
	_check(res.size() == 2, "generation_finished emitted")
	if res.size() != 2:
		return
	var products: Array = res[0]
	_offline_products = products
	_check(products.size() == 6, "6 products")
	_check(str(res[1]) == "offline", "source offline")
	var cats: Array = []
	var ranges_ok := true
	for p in products:
		cats.append(str(p["category"]))
		var pr := float(p["price"])
		var vo := float(p["volume_l"])
		if pr < 0.5 or pr > 5000.0 or vo < 0.05 or vo > 30.0:
			ranges_ok = false
		print("    [%s] %s / %s | %s %s | $%.2f | %.2fL" % [p["for"], p["name"], p["brand"], p["category"], p["color"], pr, vo])
	_check(ranges_ok, "price/volume clamped in range")
	_check(cats == ["sneaker", "can", "fruit", "bar", "bottle", "box"], "keyword categories: %s" % str(cats))


func _test_round_sim() -> void:
	print("== round simulation ==")
	var store := Store.new()
	add_child(store)
	store.build(_offline_products)
	_check(store.items.size() > 100, "store items: %d" % store.items.size())
	var requested := 0
	for id in store.items.keys():
		if str(id).begins_with("p"):
			requested += 1
	_check(requested == 6, "6 requested items on island")
	var player := Player.new()
	player.store = store
	player.position = Vector3(-1.7, 0.05, 7.2)
	add_child(player)
	var bot := Bot.new()
	bot.store = store
	bot.position = Vector3(1.7, 0.05, 7.2)
	add_child(bot)
	var hud := Hud.new()
	add_child(hud)
	hud.setup(player, bot)
	var go_fired := [false]
	var timeup_fired := [false]
	hud.go.connect(func() -> void: go_fired[0] = true)
	hud.time_up.connect(func() -> void: timeup_fired[0] = true)
	hud.begin(0.3, 1.0)
	for i in 12:
		await get_tree().physics_frame
	player.frozen = false
	bot.frozen = false
	# player grabs the first requested item directly
	player.focused_id = "p0"
	player._try_grab()
	_check(player.cart.items.size() == 1, "player grabbed p0")
	if player.cart.items.size() > 0:
		print("    grabbed: %s ($%.2f, %.2f L)" % [str(player.cart.items[0]["name"]), float(player.cart.items[0]["price"]), float(player.cart.items[0]["volume_l"])])
	# fill the cart with everything that fits
	for id in store.items.keys():
		if player.cart.remaining() <= 0.06:
			break
		if store.items[id]["taken"]:
			continue
		if not player.cart.fits(store.items[id]["data"]):
			continue
		player.focused_id = id
		player._try_grab()
	_check(player.cart.used <= player.cart.capacity + 0.001, "cart used %.2f <= %.0f" % [player.cart.used, player.cart.capacity])
	_check(player.cart.used > player.cart.capacity - 1.0, "cart filled near capacity (%.2f L, %d items, $%.2f)" % [player.cart.used, player.cart.items.size(), player.cart.value])
	# try an item that does not fit
	var full_hit := [0]
	player.grab_result.connect(func(ok: bool, _d: Dictionary, reason: String) -> void:
		if not ok and reason == "full":
			full_hit[0] += 1
	)
	var oversize_id := ""
	for id in store.items.keys():
		if not store.items[id]["taken"] and not player.cart.fits(store.items[id]["data"]):
			oversize_id = id
			break
	if oversize_id != "":
		player.focused_id = oversize_id
		player._try_grab()
		_check(full_hit[0] == 1, "oversize grab rejected with 'full'")
		_check(not store.items[oversize_id]["taken"], "rejected item stays in store")
	else:
		print("  note: no oversize item available to test rejection")
	# drop last
	var before_n: int = player.cart.items.size()
	var before_v: float = player.cart.value
	player._drop_last()
	_check(player.cart.items.size() == before_n - 1, "drop last works")
	_check(player.cart.value < before_v, "value decreased after drop")
	# wait for countdown + timer to finish (1.6s total)
	await get_tree().create_timer(1.8).timeout
	_check(go_fired[0], "hud go emitted")
	_check(timeup_fired[0], "hud time_up emitted")
	# let bot keep shopping for a while
	var frames := 0
	while frames < 540:
		await get_tree().physics_frame
		frames += 1
	_check(bot.cart.items.size() > 0, "bot grabbed %d items worth $%.2f (%.1f L)" % [bot.cart.items.size(), bot.cart.value, bot.cart.used])
	_check(bot.cart.used <= bot.cart.capacity + 0.001, "bot cart within capacity")
	store.queue_free()
	player.queue_free()
	bot.queue_free()
	hud.queue_free()
	await get_tree().process_frame


func _test_ollama_ai() -> void:
	print("== local Ollama generation ==")
	Ai.provider = "ollama"
	Ai.ollama_url = "http://127.0.0.1:11434"
	Ai.ollama_model = "qwen3.5:4b"
	var t0 := Time.get_ticks_msec()
	var res: Array = await _generate_and_wait(["running shoes", "energy drink", "watermelon"], ["milk chocolate bar", "perfume", "wireless headphones"], 80.0)
	var dt := float(Time.get_ticks_msec() - t0) / 1000.0
	_check(res.size() == 2 and str(res[1]) == "ollama", "ollama generation returned (%.1fs)" % dt)
	if res.size() == 2 and res[0].size() == 6:
		var cats: Array = []
		for p in res[0]:
			cats.append(str(p["category"]))
			print("    [%s] %s / %s | %s %s | $%.2f | %.2fL | $%.1f/L | %s" % [p["for"], p["name"], p["brand"], p["category"], p["color"], float(p["price"]), float(p["volume_l"]), float(p["price"]) / maxf(float(p["volume_l"]), 0.01), p["slogan"]])
		_check(cats == ["sneaker", "can", "fruit", "bar", "bottle", "box"], "category heuristics applied: %s" % str(cats))
	else:
		print("    raw result: %s" % str(res))
