class_name Player
extends CharacterBody3D
## First-person shopper: WASD + mouse, E/LMB grab, Q drop last, Shift sprint, Space jump.
## Holds a Cart (volume capacity) and a visible 3D cart that fills up with mini products.

signal cart_changed(cart: Cart)
signal focus_changed(data: Dictionary)
signal grab_result(ok: bool, data: Dictionary, reason: String)
signal item_dropped(data: Dictionary)
signal net_take_requested(id: String)

const EYE_HEIGHT := 1.58
const WALK_SPEED := 5.4
const SPRINT_SPEED := 7.6
const JUMP_VELOCITY := 4.6
const GRAVITY := 14.0
const REACH := 3.2
const MOUSE_SENS := 0.0023
const RAY_MASK := 2 | 4  # world + items
const MINI_SCALE := 0.40

var cart: Cart
var store: Store
var frozen := true
var focused_id := ""
var online := false

var _pose_t := 0.0

var _head: Node3D
var _camera: Camera3D
var _view_cam: Camera3D
var _cart_rig: Node3D
var _basket: Node3D
var _minis_root: Node3D
var _minis: Array = []
var _last_focus_id := ""
var _bob_phase := 0.0
var _bob_amp := 0.0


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
	_head = Node3D.new()
	_head.position = Vector3(0, EYE_HEIGHT, 0)
	add_child(_head)
	_camera = Camera3D.new()
	_camera.fov = 78.0
	_camera.near = 0.05
	_camera.current = true
	_head.add_child(_camera)
	_view_cam = _camera
	_cart_rig = Node3D.new()
	_cart_rig.position = Vector3(0.38, -0.54, -0.74)
	_cart_rig.rotation_degrees = Vector3(0, -8, 0)
	_head.add_child(_cart_rig)
	_build_cart_visual()
	_setup_xr_if_requested()


## Optional VR path (experimental, untested on hardware): run with `-- --xr` after enabling
## OpenXR in Project Settings > XR > OpenXR. Swaps the flat camera for an XROrigin3D rig;
## triggers call the same _try_grab() used on desktop, movement stays on WASD.
func _setup_xr_if_requested() -> void:
	if not OS.get_cmdline_user_args().has("--xr"):
		return
	var xr := XRServer.find_interface("OpenXR")
	if xr == null or not xr.is_initialized():
		print("XR: OpenXR interface not available (enable it in Project Settings > XR > OpenXR and connect a headset). Staying in desktop mode.")
		return
	get_viewport().use_xr = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var origin := XROrigin3D.new()
	add_child(origin)
	var xcam := XRCamera3D.new()
	xcam.position = Vector3(0, EYE_HEIGHT, 0)
	origin.add_child(xcam)
	xcam.current = true
	_camera.current = false
	_view_cam = xcam
	# world-space basket in front of the player (kept from the flat rig)
	_head.remove_child(_cart_rig)
	xcam.add_child(_cart_rig)
	_cart_rig.position = Vector3(0.0, -0.78, -0.9)
	_cart_rig.rotation_degrees = Vector3.ZERO
	_cart_rig.visible = true
	for side in ["left_hand", "right_hand"]:
		var ctrl := XRController3D.new()
		ctrl.name = "LeftHand" if side == "left_hand" else "RightHand"
		ctrl.tracker = side
		origin.add_child(ctrl)
		ctrl.button_pressed.connect(func(button: String) -> void:
			if button == "trigger_click" or button == "trigger":
				_try_grab()
		)
		ctrl.input_float_changed.connect(func(action: String, value: float) -> void:
			if action == "primary" and value > 0.5:
				_try_grab()
		)
	print("XR: OpenXR active (experimental — untested on hardware).")


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		rotation.y -= mm.relative.x * MOUSE_SENS
		_head.rotation.x = clampf(_head.rotation.x - mm.relative.y * MOUSE_SENS, -1.45, 1.45)
	elif event.is_action_pressed("interact"):
		if event is InputEventMouseButton and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			return
		_try_grab()
	elif event.is_action_pressed("drop"):
		_drop_last()


func _physics_process(delta: float) -> void:
	if frozen:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	_move(delta)
	_update_focus()
	if online and Net.online:
		_pose_t += delta
		if _pose_t >= 0.066:
			_pose_t = 0.0
			Net.send_pose(global_position, rotation.y, _head.rotation.x)


func _move(delta: float) -> void:
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(iv.x, 0.0, iv.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") and iv.length() > 0.1
	var speed := SPRINT_SPEED if sprinting else WALK_SPEED
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	move_and_slide()
	# head bob
	var moving := is_on_floor() and iv.length() > 0.1
	_bob_amp = lerpf(_bob_amp, 1.0 if moving else 0.0, 8.0 * delta)
	if moving:
		_bob_phase += delta * (11.5 if sprinting else 8.5)
	_head.position.y = EYE_HEIGHT + sin(_bob_phase) * 0.02 * _bob_amp


# ---------------------------------------------------------------- interaction

func _update_focus() -> void:
	var space := get_world_3d().direct_space_state
	var from := _view_cam.global_position
	var to := from - _view_cam.global_transform.basis.z * REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, RAY_MASK)
	q.exclude = [get_rid()]
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	var id := ""
	if not hit.is_empty():
		var collider = hit["collider"]
		if collider != null and collider.has_meta("item_id"):
			id = str(collider.get_meta("item_id"))
	if id != _last_focus_id:
		_last_focus_id = id
		focused_id = id
		var data := {}
		if id != "" and store != null:
			data = store.get_item_data(id)
		focus_changed.emit(data)


func _try_grab() -> void:
	if frozen or focused_id == "" or store == null:
		return
	var data: Dictionary = store.get_item_data(focused_id)
	if data.is_empty():
		return
	if not cart.fits(data):
		grab_result.emit(false, data, "full")
		return
	if online:
		net_take_requested.emit(focused_id)
		return
	var taken: Dictionary = store.take_item(focused_id)
	if taken.is_empty():
		return
	cart.add(taken)
	_add_cart_mini(taken)
	grab_result.emit(true, taken, "")
	cart_changed.emit(cart)


func _drop_last() -> void:
	if frozen or online:
		return
	var p: Dictionary = cart.drop_last()
	if p.is_empty():
		grab_result.emit(false, {}, "empty")
		return
	_remove_cart_mini()
	item_dropped.emit(p)
	cart_changed.emit(cart)


## Called when the host confirms our take request (LAN mode): remove from store & add to cart.
func apply_taken(id: String) -> void:
	if store == null:
		return
	var data: Dictionary = store.get_item_data(id)
	if data.is_empty():
		return
	store.take_item(id)
	cart.add(data)
	_add_cart_mini(data)
	grab_result.emit(true, data, "")
	cart_changed.emit(cart)


## Called when the host rejects our take request because the item was already taken.
func reject_take(id: String) -> void:
	var data := {}
	if store != null:
		data = store.get_item_data(id)
	grab_result.emit(false, data, "gone")


# ---------------------------------------------------------------- cart visual

func _std(c: Color, metallic: float = 0.0, rough: float = 0.6, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	return m


func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_cart_visual() -> void:
	_basket = Node3D.new()
	_cart_rig.add_child(_basket)
	var frame := _std(Color("#c3cad6"), 0.75, 0.35)
	var brand_m := _std(Brand.color("color_primary", Color("#e8ff3a")), 0.4, 0.25, 0.45)
	# bottom plate
	_part(_basket, Vector3(0.44, 0.015, 0.30), Vector3(0, 0, 0), frame)
	# corner posts
	for sx in [-0.215, 0.215]:
		for sz in [-0.145, 0.145]:
			_part(_basket, Vector3(0.014, 0.24, 0.014), Vector3(sx, 0.12, sz), frame)
	# top rim
	_part(_basket, Vector3(0.46, 0.014, 0.014), Vector3(0, 0.24, -0.148), frame)
	_part(_basket, Vector3(0.46, 0.014, 0.014), Vector3(0, 0.24, 0.148), frame)
	_part(_basket, Vector3(0.014, 0.014, 0.30), Vector3(-0.218, 0.24, 0), frame)
	_part(_basket, Vector3(0.014, 0.014, 0.30), Vector3(0.218, 0.24, 0), frame)
	# mid rim
	_part(_basket, Vector3(0.445, 0.010, 0.010), Vector3(0, 0.12, -0.147), frame)
	_part(_basket, Vector3(0.445, 0.010, 0.010), Vector3(0, 0.12, 0.147), frame)
	_part(_basket, Vector3(0.010, 0.010, 0.29), Vector3(-0.216, 0.12, 0), frame)
	_part(_basket, Vector3(0.010, 0.010, 0.29), Vector3(0.216, 0.12, 0), frame)
	# handle
	_part(_basket, Vector3(0.014, 0.07, 0.014), Vector3(-0.13, 0.275, 0.166), frame)
	_part(_basket, Vector3(0.014, 0.07, 0.014), Vector3(0.13, 0.275, 0.166), frame)
	_part(_basket, Vector3(0.32, 0.026, 0.026), Vector3(0, 0.318, 0.168), brand_m)
	# brand plate facing the player
	var plate := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.115, 0.115)
	plate.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = Brand.logo_texture(128)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.emission_enabled = true
	pm.emission = Color.WHITE
	pm.emission_energy_multiplier = 0.06
	plate.material_override = pm
	plate.position = Vector3(0, 0.13, 0.156)
	_basket.add_child(plate)
	_minis_root = Node3D.new()
	_minis_root.position = Vector3(0, 0.02, 0)
	_basket.add_child(_minis_root)


func _add_cart_mini(data: Dictionary) -> void:
	var idx := _minis.size()
	var mini := ProductFactory.build(data, MINI_SCALE, false)
	mini.position = _mini_slot(idx)
	mini.rotation.y = randf_range(-0.5, 0.5)
	mini.scale = Vector3.ZERO
	_minis_root.add_child(mini)
	_minis.append(mini)
	var tw := create_tween()
	tw.tween_property(mini, "scale", Vector3.ONE * MINI_SCALE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _mini_slot(idx: int) -> Vector3:
	var cols := [-0.125, 0.0, 0.125]
	var rows := [-0.085, 0.005, 0.095]
	var layer := idx / 9
	var rem := idx % 9
	var col := rem % 3
	var row := int(rem / 3.0) % 3
	return Vector3(cols[col], 0.03 + layer * 0.095, rows[row])


func _remove_cart_mini() -> void:
	if _minis.is_empty():
		return
	var last = _minis.pop_back()
	if is_instance_valid(last):
		last.queue_free()
