extends Node
## Brand autoload: loads res://brands/*.json and exposes the active brand everywhere.
## Swapping the brand file re-skins the store, cart, HUD and results screen.

signal brand_changed

const BRANDS_DIR := "res://brands/"

var brand_id: String = "twik"
var data: Dictionary = {}
var _logo_cache: ImageTexture = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--brand="):
			brand_id = arg.get_slice("=", 1)
	set_brand(brand_id)


func list_brands() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(BRANDS_DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


func set_brand(id: String) -> void:
	var path := BRANDS_DIR + id + ".json"
	if not FileAccess.file_exists(path):
		push_warning("Brand not found: " + path)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		data = parsed
		brand_id = id
		_logo_cache = null
		brand_changed.emit()


func next_brand() -> String:
	var all := list_brands()
	if all.is_empty():
		return brand_id
	var i := all.find(brand_id)
	set_brand(all[(i + 1) % all.size()])
	return brand_id


func text(key: String, fallback: String = "") -> String:
	return str(data.get(key, fallback))


func color(key: String, fallback: Color = Color.WHITE) -> Color:
	return Color.from_string(str(data.get(key, "")), fallback)


## Procedural brand logo (two ticks / bolt) as an SVG-rasterized texture.
func logo_texture(px: int = 256) -> ImageTexture:
	if _logo_cache != null:
		return _logo_cache
	var bg := color("color_bg", Color("#0e1320")).to_html(false)
	var c1 := color("color_primary", Color("#e8ff3a")).to_html(false)
	var c2 := color("color_secondary", Color("#ff5a1f")).to_html(false)
	var svg := ""
	if text("logo", "two_ticks") == "bolt":
		svg = "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 128 128'><rect width='128' height='128' rx='26' fill='#%s'/><path d='M74 12 L32 70 H56 L50 116 L98 54 H72 Z' fill='#%s'/><circle cx='96' cy='22' r='9' fill='#%s'/></svg>" % [px, px, bg, c1, c2]
	else:
		svg = "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 128 128'><rect width='128' height='128' rx='26' fill='#%s'/><path d='M18 68 L44 94 L74 56' fill='none' stroke='#%s' stroke-width='12' stroke-linecap='round' stroke-linejoin='round'/><path d='M52 68 L78 94 L108 56' fill='none' stroke='#%s' stroke-width='12' stroke-linecap='round' stroke-linejoin='round'/></svg>" % [px, px, bg, c1, c2]
	var img := Image.new()
	var err := img.load_svg_from_string(svg, 1.0)
	if err != OK:
		push_warning("logo svg failed: %s" % err)
		img = Image.create(px, px, false, Image.FORMAT_RGBA8)
		img.fill(color("color_primary", Color.YELLOW))
	_logo_cache = ImageTexture.create_from_image(img)
	return _logo_cache
