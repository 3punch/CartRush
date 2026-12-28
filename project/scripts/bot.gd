class_name Bot
extends CharacterBody3D
## AI rival shopper: greedily grabs the best value-density items that still fit in its cart.

signal cart_changed(cart: Cart)
signal bot_grabbed(data: Dictionary)

const SPEED := 5.2
const GRAVITY := 14.0
const REACH := 1.45

var cart: Cart
var store: Store
var frozen := true
var target_id := ""

var _reacting := false
var _reaction := 0.0
var _pause := 0.0
var _stuck_t := 0.0
var _sidestep := 0.0
var _side_dir := Vector3.ZERO
var _last_pos := Vector3.ZERO


func _ready() -> void:
	cart = Cart.new(Game.cart_capacity)
	collision_layer = 1
	collision_mask = 2
	floor_snap_length = 0.3
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)
	_build_visual()


func _build_visual() -> void:
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 1.25
	body.mesh = capsule
	var bm := StandardMaterial3D.new()
	bm.albedo_color = secondary
	bm.roughness = 0.55
	body.material_override = bm
	body.position = Vector3(0, 0.72, 0)
	add_child(body)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.24
	hm.height = 0.48
	head.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#f2d8c4")
	hmat.roughness = 0.6
	head.material_override = hmat
	head.position = Vector3(0, 1.48, 0)
	add_child(head)
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.3, 0.08, 0.06)
	visor.mesh = vm
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color("#10141c")
	visor.material_override = vmat
	visor.position = Vector3(0, 1.5, -0.2)
	add_child(visor)
	var lbl := Label3D.new()
	lbl.text = "RIVAL"
	lbl.font_size = 72
	lbl.pixel_size = 0.003
	lbl.modulate = secondary.lightened(0.15)
	lbl.outline_size = 16
	lbl.outline_modulate = Color(0.03, 0.04, 0.07, 0.95)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.position = Vector3(0, 2.05, 0)
	add_child(lbl)


func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	if _pause > 0.0:
		_pause -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		return
	if target_id == "" or not _target_valid():
		_choose_target()
	if target_id == "":
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		return
	var rec: Dictionary = store.items[target_id]
	var node: Node3D = rec["node"]
	var target_pos: Vector3 = node.global_position
	var to := target_pos - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < REACH:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		if not _reacting:
			_reacting = true
			_reaction = 0.4 + randf() * 0.45
		_reaction -= delta
		if _reaction <= 0.0:
			_reacting = false
			_grab()
		return
	var dir := to / maxf(dist, 0.001)
	if _sidestep > 0.0:
		_sidestep -= delta
		dir = (dir * 0.35 + _side_dir * 0.9).normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	_apply_gravity(delta)
	move_and_slide()
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)
	# stuck detection: if we barely moved, sidestep for a moment
	_stuck_t += delta
	if _stuck_t > 0.5:
		var moved := (global_position - _last_pos).length()
		if moved < 0.35 and _sidestep <= 0.0:
			_sidestep = 0.45
			var perp := Vector3(-dir.z, 0.0, dir.x)
			_side_dir = perp if randf() < 0.5 else -perp
		_last_pos = global_position
		_stuck_t = 0.0


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()


func _target_valid() -> bool:
	if store == null or not store.items.has(target_id):
		return false
	return not store.items[target_id]["taken"]


func _choose_target() -> void:
	target_id = ""
	_reacting = false
	if store == null:
		return
	var best_id := ""
	var best_density := -1.0
	for id in store.items.keys():
		var rec: Dictionary = store.items[id]
		if rec["taken"]:
			continue
		var d: Dictionary = rec["data"]
		if not cart.fits(d):
			continue
		var dens: float = float(d["price"]) / maxf(float(d["volume_l"]), 0.01)
		if dens > best_density:
			best_density = dens
			best_id = id
	target_id = best_id


func _grab() -> void:
	var data: Dictionary = store.get_item_data(target_id)
	if data.is_empty() or not cart.fits(data):
		target_id = ""
		return
	store.take_item(target_id)
	cart.add(data)
	bot_grabbed.emit(data)
	cart_changed.emit(cart)
	target_id = ""
	_pause = 0.2
