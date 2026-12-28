class_name Store
extends Node3D
## Builds the supermarket (PBR room, brand banners, shelves, New Arrivals island,
## checkout counters, hanging promo banners) and manages every pickable product item.

const ITEM_LAYER := 4  # physics layer 3
const TEX_FLOOR := "res://assets/textures/floor/"
const TEX_WALL := "res://assets/textures/wall/"
const TEX_WOOD := "res://assets/textures/wood/"
const TEX_CEIL := "res://assets/textures/ceiling/"
const HDRI := "res://assets/hdri/store.hdr"

var items: Dictionary = {}  # id -> {"node": Node3D, "data": Dictionary, "taken": bool}
var _shelf_slots: Array = []
var _rng := RandomNumberGenerator.new()
var _mat_cache: Dictionary = {}
var _tex_cache: Dictionary = {}


func build(products: Array) -> void:
	_rng.seed = 777
	_build_environment()
	_build_room()
	_build_banners()
	_build_shelves()
	_build_island()
	_build_decor()
	_spawn_filler()
	_spawn_requested(products)


# ---------------------------------------------------------------- materials

func _tex(dir: String, file: String) -> Texture2D:
	var path := dir + file
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]


## PBR material from a Poly Haven texture set (diffuse + normal + arm) with world triplanar mapping.
func _pbr(dir: String, tint: Color, uv_scale: float, rough_mul: float = 1.0, normal_scale: float = 1.0, use_diffuse: bool = true) -> StandardMaterial3D:
	var key := "pbr|%s|%s|%.3f|%.2f|%.2f|%s" % [dir, tint.to_html(), uv_scale, rough_mul, normal_scale, str(use_diffuse)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	if use_diffuse:
		m.albedo_texture = _tex(dir, "diffuse.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _tex(dir, "normal.jpg")
	m.normal_scale = normal_scale
	var arm := _tex(dir, "arm.jpg")
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = arm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.roughness = rough_mul
	m.metallic = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


func _m(color: Color, rough: float = 0.8, metallic: float = 0.0, emission: float = 0.0, tex: Texture2D = null) -> StandardMaterial3D:
	var key := "m|%s|%.2f|%.2f|%.2f|%s" % [color.to_html(), rough, metallic, emission, str(tex != null)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if tex != null:
		m.albedo_texture = tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


func _metal(color: Color, rough: float = 0.32) -> StandardMaterial3D:
	var key := "metal|%s|%.2f" % [color.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.85
	m.roughness = rough
	_mat_cache[key] = m
	return m


func _glossy(color: Color, rough: float = 0.22, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "glossy|%s|%.2f|%.2f" % [color.to_html(), rough, metallic]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	m.clearcoat_roughness = 0.15
	_mat_cache[key] = m
	return m


# ---------------------------------------------------------------- mesh helpers

func _vbox(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	(parent if parent != null else self).add_child(mi)
	return mi


func _vcyl(r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material, parent: Node3D = null, segs: int = 28) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


func _sbox(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


func _scyl(radius: float, height: float, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 36
	mi.mesh = cm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body


func _logo_quad(pos: Vector3, rot_y: float, size: float, tex: Texture2D) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	mi.material_override = _m(Color.WHITE, 0.55, 0.0, 0.12, tex)
	mi.position = pos
	mi.rotation_degrees = Vector3(0, rot_y, 0)
	add_child(mi)


func _side_text(text: String, pos: Vector3, rot_y: float, font: int, color: Color, px: float = 0.0034, outline: int = 18) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font
	l.pixel_size = px
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0.03, 0.04, 0.07, 0.96)
	l.position = pos
	l.rotation_degrees = Vector3(0, rot_y, 0)
	l.shaded = false
	l.double_sided = true
	l.width = 1600
	add_child(l)
	return l


func _bb_text(text: String, pos: Vector3, font: int, color: Color, px: float = 0.004) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 16
	l.outline_modulate = Color(0.03, 0.04, 0.07, 0.95)
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	l.width = 900
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l


# ---------------------------------------------------------------- environment

func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load(HDRI)
	sky_mat.energy_multiplier = 0.7
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.3
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0025
	env.volumetric_fog_albedo = Color(0.92, 0.94, 1.0)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 36.0
	env.volumetric_fog_ambient_inject = 0.1
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# ---------------------------------------------------------------- room

func _build_room() -> void:
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))

	# floor: glossy ceramic tiles (PBR, world triplanar; tile pattern is 1.9 m)
	_sbox(Vector3(26.6, 0.2, 18.6), Vector3(0, -0.1, 0), _pbr(TEX_FLOOR, Color(1, 1, 1), 0.52, 0.6, 1.0))
	# center runner mat
	_vbox(Vector3(2.5, 0.012, 10.6), Vector3(0, 0.006, 1.3), _m(secondary.darkened(0.4), 0.45))

	# walls: clean painted plaster
	var wall_mat := _pbr(TEX_WALL, Color(0.93, 0.94, 0.96), 0.5, 1.0, 0.4, false)
	_sbox(Vector3(26.6, 4.2, 0.3), Vector3(0, 2.1, -9.15), wall_mat)
	_sbox(Vector3(26.6, 4.2, 0.3), Vector3(0, 2.1, 9.15), wall_mat)
	_sbox(Vector3(0.3, 4.2, 18.6), Vector3(13.15, 2.1, 0), wall_mat)
	_sbox(Vector3(0.3, 4.2, 18.6), Vector3(-13.15, 2.1, 0), wall_mat)

	# baseboards
	var base_mat := _metal(Color("#4b5563"), 0.45)
	_vbox(Vector3(25.9, 0.14, 0.06), Vector3(0, 0.07, -8.97), base_mat)
	_vbox(Vector3(25.9, 0.14, 0.06), Vector3(0, 0.07, 8.97), base_mat)
	_vbox(Vector3(0.06, 0.14, 17.9), Vector3(12.97, 0.07, 0), base_mat)
	_vbox(Vector3(0.06, 0.14, 17.9), Vector3(-12.97, 0.07, 0), base_mat)

	# glowing brand bands near the ceiling
	var band := _m(primary, 0.5, 0.0, 0.55)
	_vbox(Vector3(25.9, 0.2, 0.05), Vector3(0, 3.92, -8.98), band)
	_vbox(Vector3(25.9, 0.2, 0.05), Vector3(0, 3.92, 8.98), band)
	_vbox(Vector3(0.05, 0.2, 17.9), Vector3(12.98, 3.92, 0), band)
	_vbox(Vector3(0.05, 0.2, 17.9), Vector3(-12.98, 3.92, 0), band)

	# ceiling: dark painted panels + structural beams
	var ceil_mat := _m(Color("#1a1e26"), 0.92)
	_vbox(Vector3(26.4, 0.2, 18.4), Vector3(0, 4.32, 0), ceil_mat)
	var beam_mat := _metal(Color("#1c2029"), 0.5)
	for bz in [-7.0, -1.5, 4.0]:
		_vbox(Vector3(26.4, 0.28, 0.4), Vector3(0, 4.06, bz), beam_mat)

	# ceiling light fixtures on the sides (frame + emissive tube + omni light)
	var frame_mat := _metal(Color("#2a2f3a"), 0.45)
	var tube_mat := _m(Color("#fff3d6"), 0.4, 0.0, 3.0)
	for lx in [-8.0, 8.0]:
		for lz in [-4.5, 1.5]:
			_vbox(Vector3(3.1, 0.1, 0.52), Vector3(lx, 4.2, lz), frame_mat)
			_vbox(Vector3(2.7, 0.05, 0.3), Vector3(lx, 4.13, lz), tube_mat)
			var ol := OmniLight3D.new()
			ol.position = Vector3(lx, 3.55, lz)
			ol.omni_range = 13.5
			ol.light_energy = 1.05
			ol.light_color = Color("#fff0d8")
			ol.shadow_enabled = false
			add_child(ol)
	# exposed ducts along the ceiling
	var duct_mat := _metal(Color("#3d4554"), 0.42)
	_vbox(Vector3(21.0, 0.32, 0.55), Vector3(0, 3.9, -6.1), duct_mat)
	_vbox(Vector3(21.0, 0.32, 0.55), Vector3(0, 3.9, 4.6), duct_mat)
	for dx in [-7.0, 0.0, 7.0]:
		_vbox(Vector3(0.08, 0.36, 0.62), Vector3(dx, 3.9, -6.1), frame_mat)
		_vbox(Vector3(0.08, 0.36, 0.62), Vector3(dx, 3.9, 4.6), frame_mat)
	# two skylights with sun shafts (shadowed spots)
	_skylight(-4.4)
	_skylight(2.2)


func _build_banners() -> void:
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	var logo := Brand.logo_texture(256)
	var store_name := Brand.text("store_name", "MART")
	var tagline := Brand.text("tagline", "")
	var ad_line := Brand.text("ad_line", "")
	_side_text(store_name, Vector3(0, 3.32, -8.95), 0.0, 200, primary, 0.0044, 28)
	_side_text(tagline, Vector3(0, 2.56, -8.95), 0.0, 96, secondary, 0.0032, 20)
	_logo_quad(Vector3(-9.2, 2.85, -8.93), 0.0, 1.5, logo)
	_logo_quad(Vector3(9.2, 2.85, -8.93), 0.0, 1.5, logo)
	_side_text(ad_line, Vector3(-12.93, 2.7, 0), 90.0, 110, primary)
	_side_text(ad_line, Vector3(12.93, 2.7, 0), -90.0, 110, primary)
	_side_text(tagline, Vector3(-12.93, 2.1, 0), 90.0, 70, Color("#ffffff"))
	_side_text(tagline, Vector3(12.93, 2.1, 0), -90.0, 70, Color("#ffffff"))
	_logo_quad(Vector3(-12.9, 3.25, -5.6), 90.0, 1.1, logo)
	_logo_quad(Vector3(12.9, 3.25, -5.6), -90.0, 1.1, logo)
	_bb_text("SNACKS & DRINKS", Vector3(-5.2, 2.95, -1.4), 92, secondary, 0.0034)
	_bb_text("HOME & DAILY", Vector3(5.2, 2.95, -1.4), 92, secondary, 0.0034)

	# hanging promo banners (double-sided, brand colored)
	_hanging_banner(tagline.to_upper(), Vector3(-4.0, 3.1, 2.0), 3.6, 0.8, primary, Color("#0e1320"))
	_hanging_banner("AI-POWERED SHELVES", Vector3(4.0, 3.1, 2.0), 3.6, 0.8, secondary, Color("#ffffff"))


func _hanging_banner(text: String, pos: Vector3, w: float, h: float, bg: Color, fg: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_vbox(Vector3(w, h, 0.05), Vector3.ZERO, _m(bg, 0.6, 0.0, 0.35), root)
	# thin dark trim top/bottom
	_vbox(Vector3(w + 0.06, 0.05, 0.07), Vector3(0, h * 0.5, 0), _metal(Color("#20242e"), 0.5), root)
	_vbox(Vector3(w + 0.06, 0.05, 0.07), Vector3(0, -h * 0.5, 0), _metal(Color("#20242e"), 0.5), root)
	# hanging rods
	for sx in [-w * 0.36, w * 0.36]:
		_vbox(Vector3(0.025, 0.62, 0.025), Vector3(sx, h * 0.5 + 0.31, 0), _metal(Color("#20242e"), 0.5), root)
	# text on both faces
	for side in [0.0, 180.0]:
		var l := Label3D.new()
		l.text = text
		l.font_size = 84
		l.pixel_size = 0.0034
		l.modulate = fg
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.width = 1000
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position = Vector3(0, 0.0, 0.032 if side == 0.0 else -0.032)
		l.rotation_degrees = Vector3(0, side, 0)
		root.add_child(l)


# ---------------------------------------------------------------- shelves

func _build_shelves() -> void:
	var units: Array = []
	for z in [-5.6, -2.2, 1.2, 4.6]:
		units.append({"pos": Vector3(-12.25, 0, z), "rot": 90.0})
		units.append({"pos": Vector3(12.25, 0, z), "rot": -90.0})
	for x in [-4.2, 0.0, 4.2]:
		units.append({"pos": Vector3(x, 0, -8.25), "rot": 0.0})
	for z in [-4.6, -1.4, 1.8]:
		units.append({"pos": Vector3(-5.0, 0, z), "rot": 90.0})
		units.append({"pos": Vector3(-5.46, 0, z), "rot": -90.0})
		units.append({"pos": Vector3(5.0, 0, z), "rot": -90.0})
		units.append({"pos": Vector3(5.46, 0, z), "rot": 90.0})
	for u in units:
		_shelf_unit(u["pos"], u["rot"])


func _shelf_unit(pos: Vector3, rot_deg: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0, rot_deg, 0)
	add_child(root)
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var frame := _metal(Color("#9aa3b1"), 0.36)
	var board_m := _pbr(TEX_WOOD, Color(1.0, 0.95, 0.88), 0.8, 0.9, 0.7)
	var back_m := _m(Color("#e4e8ee"), 0.78)
	var strip := _m(Color("#ffe9a8"), 0.55, 0.0, 0.0)
	_vbox(Vector3(3.0, 1.9, 0.05), Vector3(0, 0.95, -0.225), back_m, root)
	_vbox(Vector3(0.05, 1.9, 0.5), Vector3(-1.475, 0.95, 0), frame, root)
	_vbox(Vector3(0.05, 1.9, 0.5), Vector3(1.475, 0.95, 0), frame, root)
	_vbox(Vector3(2.9, 0.38, 0.46), Vector3(0, 0.19, 0), _metal(Color("#5b6472"), 0.42), root)
	for by in [0.42, 1.04, 1.66]:
		_vbox(Vector3(2.9, 0.04, 0.48), Vector3(0, by, 0), board_m, root)
		# price-tag strip along the front edge of each shelf board
		_vbox(Vector3(2.9, 0.045, 0.012), Vector3(0, by + 0.005, 0.246), strip, root)
	_vbox(Vector3(3.0, 0.14, 0.52), Vector3(0, 1.97, 0), _m(primary, 0.45, 0.0, 0.45), root)
	# collision: back half only, so items sitting in front stay raycastable
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 2.0, 0.26)
	cs.shape = bs
	cs.position = Vector3(0, 1.0, -0.13)
	body.add_child(cs)
	root.add_child(body)
	# item slots: 2 per level, jittered
	var basis := Basis(Vector3.UP, deg_to_rad(rot_deg))
	var xs := [-1.2, -0.6, 0.0, 0.6, 1.2]
	for by in [0.44, 1.06, 1.68]:
		var idxs := [0, 1, 2, 3, 4]
		var picked: Array = []
		while picked.size() < 3:
			var pick := _rng.randi_range(0, idxs.size() - 1)
			picked.append(idxs[pick])
			idxs.remove_at(pick)
		for k in picked:
			var local := Vector3(xs[k], by, 0.04)
			_shelf_slots.append({"pos": pos + basis * local, "yaw": deg_to_rad(rot_deg) + _rng.randf_range(-0.22, 0.22)})


# ---------------------------------------------------------------- New Arrivals island

func _build_island() -> void:
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var center := Vector3(0, 0, -1.5)
	_scyl(1.95, 0.30, Vector3(center.x, 0.15, center.z), _glossy(Color("#f4f5f8"), 0.2))
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.86
	tm.outer_radius = 1.98
	tm.rings = 48
	tm.ring_segments = 12
	rim.mesh = tm
	rim.material_override = _m(primary, 0.4, 0.0, 1.8)
	rim.position = Vector3(center.x, 0.31, center.z)
	add_child(rim)
	_side_text("NEW ARRIVALS — AI GENERATED", Vector3(center.x, 0.56, center.z + 1.97), 0.0, 54, primary, 0.0016)
	# spotlight over the island (shadowed)
	var spot := SpotLight3D.new()
	spot.position = Vector3(center.x, 4.12, center.z)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	spot.spot_range = 9.5
	spot.spot_angle = 40.0
	spot.spot_attenuation = 0.8
	spot.light_energy = 3.2
	spot.light_color = primary.lerp(Color.WHITE, 0.55)
	spot.shadow_enabled = true
	add_child(spot)
	# overhead truss ring with glowing bulbs above the island
	var truss := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 2.02
	tm2.outer_radius = 2.14
	tm2.rings = 48
	tm2.ring_segments = 8
	truss.mesh = tm2
	truss.material_override = _metal(Color("#2a2f3a"), 0.45)
	truss.position = Vector3(center.x, 3.72, center.z)
	add_child(truss)
	for k in 4:
		var ang := deg_to_rad(45.0 + k * 90.0)
		_vcyl(0.015, 0.015, 0.52, Vector3(center.x + cos(ang) * 2.08, 3.98, center.z + sin(ang) * 2.08), _metal(Color("#2a2f3a"), 0.5), null, 8)
	var bulb_mat := _m(primary, 0.4, 0.0, 3.4)
	for k in 6:
		var ang2 := deg_to_rad(k * 60.0 + 15.0)
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		b.mesh = sm
		b.material_override = bulb_mat
		b.position = Vector3(center.x + cos(ang2) * 2.08, 3.63, center.z + sin(ang2) * 2.08)
		add_child(b)


# ---------------------------------------------------------------- extra decor

func _build_decor() -> void:
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	# big glossy brand logo on the floor near the entrance
	var logo_floor := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.7, 1.7)
	logo_floor.mesh = qm
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = Brand.logo_texture(256)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.roughness = 0.28
	lm.metallic = 0.1
	logo_floor.material_override = lm
	logo_floor.position = Vector3(-2.7, 0.022, 3.7)
	logo_floor.rotation_degrees = Vector3(-90, 0, 0)
	add_child(logo_floor)
	var logo_floor2 := logo_floor.duplicate() as MeshInstance3D
	logo_floor2.position = Vector3(2.7, 0.022, 3.7)
	add_child(logo_floor2)
	# brand logo plates on the aisle-end caps of the inner gondolas
	_logo_quad(Vector3(-5.23, 1.4, 3.32), 0.0, 0.85, Brand.logo_texture(256))
	_logo_quad(Vector3(5.23, 1.4, 3.32), 0.0, 0.85, Brand.logo_texture(256))
	# glowing floor rings around the New Arrivals island
	_floor_ring(2.55, 0.035, primary, 0.55)
	_floor_ring(3.05, 0.03, secondary, 0.45)
	# chevrons on the runner pointing at the island
	for cz in [5.9, 5.2, 4.5]:
		_vbox(Vector3(0.6, 0.012, 0.1), Vector3(-0.24, 0.017, cz + 0.1), _m(primary, 0.5, 0.0, 0.8), null, Vector3(0, 42, 0))
		_vbox(Vector3(0.6, 0.012, 0.1), Vector3(0.24, 0.017, cz + 0.1), _m(primary, 0.5, 0.0, 0.8), null, Vector3(0, -42, 0))
	# brand-wrapped columns
	for cpos in [Vector3(-8.4, 0, 6.3), Vector3(8.4, 0, 6.3), Vector3(-8.4, 0, -3.6), Vector3(8.4, 0, -3.6)]:
		_brand_column(cpos, primary)
	# checkout counters near the entrance
	_checkout(-9.3, 7.85, primary)
	_checkout(9.3, 7.85, primary)
	# entrance arch behind the spawn (visible when turning around)
	var arch_mat := _metal(Color("#232833"), 0.4)
	_vbox(Vector3(0.45, 3.4, 0.45), Vector3(-3.4, 1.7, 8.6), arch_mat)
	_vbox(Vector3(0.45, 3.4, 0.45), Vector3(3.4, 1.7, 8.6), arch_mat)
	_vbox(Vector3(7.3, 0.55, 0.5), Vector3(0, 3.4, 8.6), _m(secondary, 0.5, 0.0, 0.6))
	_side_text("WELCOME — GRAB A CART", Vector3(0, 3.4, 8.3), 180.0, 90, Color("#ffffff"), 0.003)
	# fresh produce & bakery crate stands at the front ends of the inner gondolas
	_crate_stand(-5.2, 3.95, "FRESH PRODUCE", ["bananas", "food_apple_01", "food_pomegranate_01", "food_lime_01", "lemon", "food_kiwi_01"], primary)
	_crate_stand(5.2, 3.95, "FRESH BAKERY", ["croissant", "hamburger_buns", "carrot_cake", "strawberry_chocolate_cake"], secondary)
	# plants, signs and extra props
	_plant("potted_plant_01", Vector3(-6.15, 0, 7.95), 1.4, true)
	_plant("potted_plant_02", Vector3(6.15, 0, 7.95), 1.05, true)
	_plant("potted_plant_01", Vector3(-11.75, 0, -7.95), 1.35, false)
	_plant("potted_plant_02", Vector3(11.75, 0, -7.95), 1.0, false)
	_prop_at("standing_chalkboard_01", Vector3(6.55, 0, 4.75), 0.95, -25.0, false)
	_prop_at("WetFloorSign_01", Vector3(6.9, 0, 1.5), 0.62, 25.0, false)
	_prop_at("CoffeeCart_01", Vector3(11.75, 0, 7.3), 1.05, -90.0, true, Vector3(0.8, 1.05, 1.05))
	_prop_at("cardboard_box_01", Vector3(-11.6, 0, 7.55), 0.5, 15.0, true)
	_prop_at("cardboard_box_01", Vector3(-11.42, 0.5, 7.5), 0.36, -12.0, false)
	_prop_at("wicker_basket_01", Vector3(-6.3, 0, 4.25), 0.3, 10.0, false)


func _skylight(z: float) -> void:
	var frame_mat := _metal(Color("#2a2f3a"), 0.45)
	_vbox(Vector3(4.3, 0.14, 2.4), Vector3(0, 4.24, z), frame_mat)
	_vbox(Vector3(3.9, 0.06, 2.0), Vector3(0, 4.17, z), _m(Color("#dfeaf8"), 0.3, 0.0, 1.4))
	_vbox(Vector3(0.07, 0.07, 2.0), Vector3(0, 4.14, z), frame_mat)
	_vbox(Vector3(3.9, 0.07, 0.07), Vector3(0, 4.14, z), frame_mat)
	var sp := SpotLight3D.new()
	sp.position = Vector3(0, 4.12, z)
	sp.rotation_degrees = Vector3(-90, 0, 0)
	sp.spot_range = 10.5
	sp.spot_angle = 36.0
	sp.spot_attenuation = 0.7
	sp.light_energy = 5.5
	sp.light_color = Color("#f6f1e4")
	sp.shadow_enabled = true
	add_child(sp)


func _floor_ring(radius: float, tube: float, color: Color, emission: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - tube
	tm.outer_radius = radius + tube
	tm.rings = 64
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = _m(color, 0.5, 0.0, emission)
	mi.position = Vector3(0, 0.014, -1.5)
	mi.scale = Vector3(1, 0.25, 1)
	add_child(mi)


func _brand_column(pos: Vector3, primary: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var dark := _metal(Color("#232833"), 0.4)
	_vcyl(0.31, 0.33, 0.3, Vector3(0, 0.15, 0), dark, root, 24)
	_vcyl(0.24, 0.24, 3.7, Vector3(0, 2.15, 0), _glossy(primary, 0.28), root, 24)
	_vcyl(0.31, 0.31, 0.14, Vector3(0, 4.05, 0), dark, root, 24)
	var logo := Brand.logo_texture(128)
	for k in 4:
		var ang := k * PI * 0.5
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.4, 0.4)
		mi.mesh = qm
		mi.material_override = _m(Color.WHITE, 0.55, 0.0, 0.12, logo)
		mi.position = Vector3(sin(ang) * 0.245, 1.55, cos(ang) * 0.245)
		mi.rotation.y = ang
		root.add_child(mi)
	_col_cyl(0.3, 4.2, Vector3(0, 2.1, 0), root)


func _col_cyl(radius: float, height: float, pos: Vector3, parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)


func _col_box(size: Vector3, pos: Vector3, parent: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _prop(id: String, h: float) -> Node3D:
	return ProductFactory._build_model("res://assets/models/%s/%s.gltf" % [id, id], 1.0, {"model_h": h})


func _prop_at(id: String, pos: Vector3, h: float, rot_y_deg: float = 0.0, collide: bool = false, col_size: Vector3 = Vector3(0.5, 0.5, 0.5)) -> Node3D:
	var n := _prop(id, h)
	if n == null:
		return null
	n.position = pos
	n.rotation_degrees = Vector3(0, rot_y_deg, 0)
	add_child(n)
	if collide:
		_col_box(col_size, Vector3(0, col_size.y * 0.5, 0), n)
	return n


func _plant(id: String, pos: Vector3, h: float, collide: bool) -> void:
	_prop_at(id, pos, h, randf_range(0.0, 360.0), collide, Vector3(0.55, 0.75, 0.55))


func _hanging_lamp(pos: Vector3, top_y: float = 4.2) -> void:
	var lamp := _prop("hanging_industrial_lamp", 0.44)
	if lamp != null:
		lamp.position = pos
		add_child(lamp)
	var rod_top := top_y
	var rod_bottom := pos.y + 0.40
	_vcyl(0.012, 0.012, maxf(0.05, rod_top - rod_bottom), Vector3(pos.x, (rod_top + rod_bottom) * 0.5, pos.z), _metal(Color("#20242e"), 0.5), null, 8)
	var ol := OmniLight3D.new()
	ol.position = Vector3(pos.x, pos.y + 0.05, pos.z)
	ol.omni_range = 5.5
	ol.light_energy = 0.85
	ol.light_color = Color("#ffd9a0")
	ol.shadow_enabled = false
	add_child(ol)


func _crate_stand(x: float, z: float, title: String, models: Array, accent: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	add_child(root)
	# pallet base
	_vbox(Vector3(1.05, 0.1, 0.74), Vector3(0, 0.05, 0), _pbr(TEX_WOOD, Color(0.95, 0.85, 0.7), 0.9), root)
	_vbox(Vector3(1.08, 0.04, 0.77), Vector3(0, 0.02, 0), _metal(Color("#2a2f3a"), 0.5), root)
	# two plastic crates
	var crate_ids := ["plastic_crate_01", "plastic_crate_02"]
	for i in 2:
		var c := _prop(crate_ids[i % 2], 0.3)
		if c != null:
			c.position = Vector3(-0.26 + i * 0.52, 0.1, 0.0)
			c.rotation.y = 0.25 * (1.0 if i == 0 else -1.0)
			root.add_child(c)
	# real fruit / bakery models on top
	for i in models.size():
		var it := _prop(str(models[i]), 0.17)
		if it != null:
			var fx := -0.34 + (i % 3) * 0.34
			var fz := -0.15 + int(i / 3.0) * 0.3
			it.position = Vector3(fx + randf_range(-0.03, 0.03), 0.4, fz + randf_range(-0.03, 0.03))
			it.rotation.y = randf_range(0.0, TAU)
			root.add_child(it)
	_col_box(Vector3(1.05, 0.75, 0.74), Vector3(0, 0.375, 0), root)
	# floating sign
	var sign_lbl := Label3D.new()
	sign_lbl.text = title
	sign_lbl.font_size = 64
	sign_lbl.pixel_size = 0.003
	sign_lbl.modulate = accent.lightened(0.12)
	sign_lbl.outline_size = 16
	sign_lbl.outline_modulate = Color(0.03, 0.04, 0.07, 0.95)
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.shaded = false
	sign_lbl.position = Vector3(0, 1.55, 0)
	root.add_child(sign_lbl)


func _checkout(x: float, z: float, primary: Color) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0, z)
	add_child(root)
	# body + top + collision
	_sbox_at(Vector3(2.6, 0.95, 1.1), Vector3(0, 0.475, 0), _pbr(TEX_WOOD, Color(0.85, 0.78, 0.68), 0.8, 0.9), root)
	_vbox(Vector3(2.8, 0.06, 1.26), Vector3(0, 0.98, 0), _metal(Color("#3a4150"), 0.35), root)
	_vbox(Vector3(1.7, 0.03, 0.55), Vector3(-0.3, 1.02, 0), _m(Color("#15181f"), 0.5), root)
	# brand stripe on the front
	_vbox(Vector3(2.6, 0.12, 0.02), Vector3(0, 0.8, 0.56), _m(primary, 0.5, 0.0, 1.0), root)
	# register model + glowing screen + tiny plant
	var reg := _prop("CashRegister_01", 0.42)
	if reg != null:
		reg.position = Vector3(0.85, 1.01, 0.08)
		reg.rotation_degrees = Vector3(0, 200, 0)
		root.add_child(reg)
	_vbox(Vector3(0.26, 0.18, 0.03), Vector3(0.85, 1.44, -0.12), _m(primary, 0.4, 0.0, 1.6), root, Vector3(-18, 0, 0))
	var pl := _prop("potted_plant_04", 0.3)
	if pl != null:
		pl.position = Vector3(-1.0, 1.01, -0.3)
		root.add_child(pl)
	# small basket stack on the side
	_vbox(Vector3(0.42, 0.26, 0.3), Vector3(-1.55, 0.13, 0.2), _m(Color("#d64545"), 0.5), root)
	_vbox(Vector3(0.42, 0.26, 0.3), Vector3(-1.55, 0.38, 0.2), _m(Color("#d64545"), 0.5), root)
	# pendant lamp over the counter
	_hanging_lamp(Vector3(x, 2.72, z - 0.05), 4.2)


func _sbox_at(size: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body


# ---------------------------------------------------------------- items

func _add_item_body(node: Node3D, p: Dictionary) -> void:
	var sz: Vector3 = ProductFactory.hit_size(str(p.get("category", "box")))
	var body := StaticBody3D.new()
	body.collision_layer = ITEM_LAYER
	body.collision_mask = 0
	body.set_meta("item_id", str(p["id"]))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = Vector3(0, sz.y * 0.5, 0)
	body.add_child(cs)
	node.add_child(body)


func _spawn_filler() -> void:
	var n := Catalog.FILLER.size()
	var order: Array = []
	for i in range(n):
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var counter := 0
	for slot in _shelf_slots:
		var idx: int = order[counter % n]
		counter += 1
		var p: Dictionary = Catalog.FILLER[idx].duplicate(true)
		p["id"] = "f%d" % counter
		p["for"] = "store"
		p["request"] = "store"
		var node := ProductFactory.build(p, 1.0)
		node.position = slot["pos"]
		node.rotation.y = slot["yaw"]
		add_child(node)
		_add_item_body(node, p)
		items[p["id"]] = {"node": node, "data": p, "taken": false}


func _spawn_requested(products: Array) -> void:
	var primary := Brand.color("color_primary", Color("#e8ff3a"))
	var secondary := Brand.color("color_secondary", Color("#ff5a1f"))
	var center := Vector2(0, -1.5)
	var angles := [90.0, 210.0, 330.0, 30.0, 150.0, 270.0]
	for i in products.size():
		var p: Dictionary = products[i].duplicate(true)
		p["id"] = "p%d" % i
		var a: float = deg_to_rad(angles[i % 6])
		var px: float = center.x + cos(a) * 1.15
		var pz: float = center.y + sin(a) * 1.15
		var who: String = str(p.get("for", "player"))
		var ring_col: Color = primary if who == "player" else secondary
		_vcyl(0.26, 0.26, 0.72, Vector3(px, 0.66, pz), _glossy(Color("#ffffff"), 0.18), null, 32)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.21
		tm.outer_radius = 0.27
		tm.rings = 28
		tm.ring_segments = 10
		ring.mesh = tm
		ring.material_override = _m(ring_col, 0.35, 0.0, 1.6)
		ring.position = Vector3(px, 1.02, pz)
		add_child(ring)
		var node := ProductFactory.build(p, 1.35)
		node.position = Vector3(px, 1.02, pz)
		node.rotation.y = atan2(px - center.x, pz - center.y)
		add_child(node)
		_add_item_body(node, p)
		var lbl := Label3D.new()
		lbl.text = "%s\n$%.2f · %.2f L" % [str(p.get("name", "?")), float(p.get("price", 0)), float(p.get("volume_l", 0))]
		lbl.font_size = 46
		lbl.pixel_size = 0.0016
		lbl.modulate = ring_col.lightened(0.1)
		lbl.outline_size = 12
		lbl.outline_modulate = Color(0.03, 0.04, 0.07, 0.95)
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.shaded = false
		lbl.double_sided = false
		lbl.width = 340
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var out_dir := Vector2(px - center.x, pz - center.y).normalized()
		lbl.position = Vector3(px + out_dir.x * 0.275, 0.72, pz + out_dir.y * 0.275)
		lbl.rotation.y = atan2(out_dir.x, out_dir.y)
		add_child(lbl)
		items[p["id"]] = {"node": node, "data": p, "taken": false}


func get_item_data(id: String) -> Dictionary:
	if id == "" or not items.has(id):
		return {}
	var rec: Dictionary = items[id]
	if rec["taken"]:
		return {}
	return rec["data"]


func take_item(id: String) -> Dictionary:
	if not items.has(id):
		return {}
	var rec: Dictionary = items[id]
	if rec["taken"]:
		return {}
	rec["taken"] = true
	var node: Node3D = rec["node"]
	if is_instance_valid(node):
		# remove the pick collider first: scaling a physics body to zero spams invert errors
		for c in node.get_children():
			if c is StaticBody3D:
				c.queue_free()
		var tw := create_tween()
		tw.tween_property(node, "scale", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(node.queue_free)
	return rec["data"]
