extends Node
## Visual screenshot harness (windowed, not headless). Saves PNGs into <workspace>/shots.
## Run: godot --path project res://tests/shot.tscn

var _ui: CanvasLayer
var _world: Node3D
var _out_dir := ""


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	_out_dir = ProjectSettings.globalize_path("res://").path_join("../shots").simplify_path() + "/"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	_world = Node3D.new()
	add_child(_world)
	await get_tree().process_frame
	await _shot_title()
	await _shot_call()
	await _shot_round()
	print("SHOTS DONE")
	get_tree().quit(0)


func _save(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out_dir + name + ".png"
	var err := img.save_png(path)
	print("saved %s (err=%s, %dx%d)" % [path, str(err), img.get_width(), img.get_height()])


func _shot_title() -> void:
	var s := TitleScreen.new()
	_ui.add_child(s)
	await get_tree().create_timer(0.35).timeout
	await _save("01_title")
	s.queue_free()
	await get_tree().process_frame


func _shot_call() -> void:
	var s := ProductCall.new()
	_ui.add_child(s)
	await get_tree().create_timer(0.35).timeout
	await _save("02_product_call")
	s.queue_free()
	await get_tree().process_frame


func _make_products() -> Array:
	Ai.provider = "offline"
	Ai.generate_products(["running shoes", "energy drink", "watermelon"], ["milk chocolate bar", "perfume", "wireless headphones"])
	var res: Array = await Ai.generation_finished
	return res[0]


func _shot_round() -> void:
	var products: Array = await _make_products()
	var store := Store.new()
	_world.add_child(store)
	store.build(products)
	var player := Player.new()
	player.store = store
	player.position = Vector3(-1.7, 0.05, 7.2)
	_world.add_child(player)
	var bot := Bot.new()
	bot.store = store
	bot.position = Vector3(1.7, 0.05, 7.2)
	_world.add_child(bot)
	var hud := Hud.new()
	add_child(hud)
	hud.setup(player, bot)
	hud.begin(0.3, 90.0)
	await get_tree().create_timer(0.2).timeout
	await _save("03_countdown")
	await get_tree().create_timer(0.9).timeout
	await _save("04_store_spawn")

	# walk up to the New Arrivals island and look at the front item (p0)
	var target_node: Node3D = null
	for id in store.items.keys():
		if str(id).begins_with("p"):
			target_node = store.items[id]["node"]
			break
	if target_node != null:
		var tp: Vector3 = target_node.global_position
		player.position = Vector3(tp.x, 0.05, tp.z + 1.9)
		player.frozen = false
		await get_tree().physics_frame
		await get_tree().physics_frame
		_aim(player, tp + Vector3(0, 0.12, 0))
		await get_tree().create_timer(0.3).timeout
		await _save("05_island_prompt")
		player._try_grab()
		await get_tree().create_timer(0.35).timeout
		await _save("06_after_grab")
		player.frozen = true

	# look at a shelf item
	var shelf_item: Dictionary = {}
	for id in store.items.keys():
		var rec: Dictionary = store.items[id]
		if rec["taken"] or str(id).begins_with("p"):
			continue
		var np: Vector3 = rec["node"].global_position
		if np.x < -4.6 and np.x > -5.2 and np.y > 0.9 and np.y < 1.2:
			shelf_item = rec
			break
	if not shelf_item.is_empty():
		var sp: Vector3 = shelf_item["node"].global_position
		player.position = Vector3(sp.x + 2.1, 0.05, sp.z)
		player.frozen = false
		await get_tree().physics_frame
		await get_tree().physics_frame
		_aim(player, sp + Vector3(0, 0.1, 0))
		await get_tree().create_timer(0.3).timeout
		await _save("07_shelf_prompt")
		player.frozen = true

	# extra map views: bakery stand, checkout + café cart, entrance arch
	player.frozen = true
	player.position = Vector3(1.6, 0.05, 5.9)
	await get_tree().physics_frame
	_aim(player, Vector3(5.2, 0.85, 3.95))
	await get_tree().create_timer(0.25).timeout
	await _save("10_bakery_stand")
	player.position = Vector3(3.6, 0.05, 5.2)
	await get_tree().physics_frame
	_aim(player, Vector3(9.6, 1.0, 7.4))
	await get_tree().create_timer(0.25).timeout
	await _save("11_checkout_cafe")
	player.position = Vector3(0.0, 0.05, 0.6)
	await get_tree().physics_frame
	_aim(player, Vector3(0.0, 1.9, 8.6))
	await get_tree().create_timer(0.25).timeout
	await _save("12_entrance")

	# let the bot run a bit, then show results
	bot.frozen = false
	await get_tree().create_timer(2.2).timeout
	await _save("08_bot_running")

	var pv: float = player.cart.value
	var rv: float = bot.cart.value
	var winner := "player" if pv >= rv else "rival"
	var res := {
		"winner": winner,
		"player": {"value": pv, "used": player.cart.used, "items": player.cart.items.duplicate(true)},
		"rival": {"value": rv, "used": bot.cart.used, "items": bot.cart.items.duplicate(true)},
		"capacity": player.cart.capacity,
		"source": "offline",
	}
	store.queue_free()
	player.queue_free()
	bot.queue_free()
	hud.queue_free()
	await get_tree().process_frame
	var r := ResultsScreen.new()
	r.result = res
	_ui.add_child(r)
	await get_tree().create_timer(0.35).timeout
	await _save("09_results")
	r.queue_free()


func _aim(player: Player, target: Vector3) -> void:
	var eye := player.global_position + Vector3(0, Player.EYE_HEIGHT, 0)
	var d := target - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player._head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
