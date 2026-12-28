class_name ProductFactory
extends RefCounted
## Builds procedural 3D product models from product dicts (no external assets).
## Categories: box, sneaker, can, bottle, bag, bar, tube, jar, fruit.

static var _mat_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}


static func _fit_model(inst: Node3D, target_h: float) -> void:
	var aabb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var n: Node = m
		while n != null and n != inst:
			if n is Node3D:
				t = (n as Node3D).transform * t
			n = n.get_parent()
		var a: AABB = t * m.get_aabb()
		if first:
			aabb = a
			first = false
		else:
			aabb = aabb.merge(a)
	if first:
		return
	var h := maxf(aabb.size.y, 0.001)
	var s := target_h / h
	inst.scale = Vector3.ONE * s
	var c := aabb.get_center()
	inst.position = Vector3(-c.x * s, -aabb.position.y * s, -c.z * s)


static func _build_model(path: String, scale_mul: float, p: Dictionary) -> Node3D:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var ps = _scene_cache[path]
	if ps == null or not (ps is PackedScene):
		return null
	var holder := Node3D.new()
	holder.name = "Product"
	var inst: Node3D = (ps as PackedScene).instantiate()
	holder.add_child(inst)
	_fit_model(inst, float(p.get("model_h", 0.22)))
	holder.scale = Vector3.ONE * scale_mul
	return holder


static func _mat(color: Color, metallic: float = 0.0, rough: float = 0.65, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), metallic, rough, emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


static func _add_mesh(root: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	root.add_child(mi)
	return mi


static func _box(root: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add_mesh(root, m, pos, mat, rot_deg)


static func _cyl(root: Node3D, r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material, segs: int = 20) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return _add_mesh(root, m, pos, mat)


static func _sphere(root: Node3D, r: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	var mi := _add_mesh(root, m, pos, mat)
	mi.scale = scale_v
	return mi


static func _label(root: Node3D, text: String, pos: Vector3, size_px: float, color: Color, rot_deg: Vector3 = Vector3.ZERO, width: float = 240.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = int(size_px)
	l.pixel_size = 0.0011
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.position = pos
	l.rotation_degrees = rot_deg
	l.width = width
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.shaded = false
	l.double_sided = true
	root.add_child(l)
	return l


static func hit_size(cat: String) -> Vector3:
	match cat:
		"sneaker": return Vector3(0.36, 0.22, 0.18)
		"can": return Vector3(0.12, 0.2, 0.12)
		"bottle": return Vector3(0.14, 0.38, 0.14)
		"bag": return Vector3(0.26, 0.33, 0.12)
		"bar": return Vector3(0.2, 0.09, 0.11)
		"tube": return Vector3(0.1, 0.24, 0.1)
		"jar": return Vector3(0.18, 0.21, 0.18)
		"fruit": return Vector3(0.32, 0.32, 0.32)
		_: return Vector3(0.32, 0.27, 0.22)


static func build(p: Dictionary, scale_mul: float = 1.0, with_label: bool = true) -> Node3D:
	var model_path := str(p.get("model", ""))
	if model_path != "":
		var built := _build_model(model_path, scale_mul, p)
		if built != null:
			return built
	var root := Node3D.new()
	root.name = "Product"
	var col := Color.from_string(str(p.get("color", "#ff5a1f")), Color("#ff5a1f"))
	var cat := str(p.get("category", "box"))
	var mat := _mat(col, 0.0, 0.55)
	var dark := _mat(col.darkened(0.35), 0.0, 0.6)
	var light := _mat(Color(0.93, 0.93, 0.9), 0.0, 0.5)
	var metal := _mat(Color(0.78, 0.8, 0.84), 0.7, 0.3)
	var brown := _mat(Color(0.36, 0.24, 0.12), 0.0, 0.8)
	var brand_txt := str(p.get("brand", "")).to_upper()
	var txt_col := Color(0.06, 0.07, 0.1) if col.get_luminance() > 0.55 else Color(0.98, 0.98, 0.95)
	match cat:
		"sneaker":
			_box(root, Vector3(0.34, 0.05, 0.14), Vector3(0, 0.025, 0), light)
			_box(root, Vector3(0.27, 0.11, 0.13), Vector3(-0.02, 0.105, 0), mat)
			_box(root, Vector3(0.09, 0.15, 0.125), Vector3(-0.12, 0.125, 0), dark)
			_sphere(root, 0.065, Vector3(0.115, 0.085, 0), mat, Vector3(1.0, 0.85, 1.05))
			for i in 3:
				_box(root, Vector3(0.02, 0.012, 0.10), Vector3(-0.03 + i * 0.045, 0.166, 0), light)
			if with_label:
				_label(root, brand_txt, Vector3(0.0, 0.105, 0.067), 34.0, txt_col, Vector3.ZERO, 200.0)
		"can":
			_cyl(root, 0.045, 0.045, 0.17, Vector3(0, 0.085, 0), mat)
			_cyl(root, 0.046, 0.046, 0.012, Vector3(0, 0.172, 0), metal)
			_cyl(root, 0.046, 0.046, 0.01, Vector3(0, 0.004, 0), metal)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.09, 0.0455), 26.0, txt_col, Vector3.ZERO, 140.0)
		"bottle":
			_cyl(root, 0.055, 0.055, 0.22, Vector3(0, 0.11, 0), mat)
			_cyl(root, 0.026, 0.055, 0.06, Vector3(0, 0.25, 0), mat)
			_cyl(root, 0.026, 0.026, 0.05, Vector3(0, 0.305, 0), mat)
			_cyl(root, 0.03, 0.03, 0.035, Vector3(0, 0.3475, 0), dark)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.125, 0.0555), 28.0, txt_col, Vector3.ZERO, 150.0)
		"bag":
			_box(root, Vector3(0.22, 0.30, 0.08), Vector3(0, 0.15, 0), mat)
			_box(root, Vector3(0.235, 0.02, 0.085), Vector3(0, 0.305, 0), dark)
			_box(root, Vector3(0.235, 0.02, 0.085), Vector3(0, -0.005, 0), dark)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.17, 0.041), 34.0, txt_col, Vector3.ZERO, 180.0)
		"bar":
			_box(root, Vector3(0.18, 0.045, 0.085), Vector3(0, 0.0225, 0), mat)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.024, 0.0435), 22.0, txt_col, Vector3.ZERO, 130.0)
		"tube":
			_cyl(root, 0.035, 0.035, 0.19, Vector3(0, 0.095, 0), mat)
			_cyl(root, 0.038, 0.038, 0.032, Vector3(0, 0.206, 0), light)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.10, 0.0355), 22.0, txt_col, Vector3.ZERO, 120.0)
		"jar":
			_cyl(root, 0.075, 0.075, 0.16, Vector3(0, 0.08, 0), mat)
			_cyl(root, 0.08, 0.08, 0.035, Vector3(0, 0.1775, 0), dark)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.085, 0.0755), 28.0, txt_col, Vector3.ZERO, 150.0)
		"fruit":
			_sphere(root, 0.14, Vector3(0, 0.132, 0), mat, Vector3(1.08, 0.95, 1.08))
			_cyl(root, 0.008, 0.01, 0.035, Vector3(0, 0.28, 0), brown)
		_:
			_box(root, Vector3(0.30, 0.24, 0.18), Vector3(0, 0.12, 0), mat)
			_box(root, Vector3(0.305, 0.03, 0.185), Vector3(0, 0.225, 0), dark)
			if with_label:
				_label(root, brand_txt, Vector3(0, 0.115, 0.091), 34.0, txt_col, Vector3.ZERO, 300.0)
	root.scale = Vector3.ONE * scale_mul
	return root
