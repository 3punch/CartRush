class_name RemoteAvatar
extends Node3D
## Visual stand-in for the other human player in LAN mode (no physics; interpolated pose).

var _head: Node3D
var _target_pos := Vector3.ZERO
var _target_yaw := 0.0
var _target_pitch := 0.0
var _has_target := false


func _ready() -> void:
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
	_head = Node3D.new()
	_head.position = Vector3(0, 1.48, 0)
	add_child(_head)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.24
	hm.height = 0.48
	head.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#f2d8c4")
	hmat.roughness = 0.6
	head.material_override = hmat
	_head.add_child(head)
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.3, 0.08, 0.06)
	visor.mesh = vm
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color("#10141c")
	visor.material_override = vmat
	visor.position = Vector3(0, 0.02, -0.2)
	_head.add_child(visor)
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


func set_target(pos: Vector3, yaw: float, pitch: float) -> void:
	_target_pos = pos
	_target_yaw = yaw
	_target_pitch = pitch
	if not _has_target:
		_has_target = true
		global_position = pos
		rotation.y = yaw
		_head.rotation.x = pitch


func _process(delta: float) -> void:
	if not _has_target:
		return
	var k := clampf(14.0 * delta, 0.0, 1.0)
	global_position = global_position.lerp(_target_pos, k)
	rotation.y = lerp_angle(rotation.y, _target_yaw, k)
	_head.rotation.x = lerpf(_head.rotation.x, _target_pitch, k)
