extends Node
## AI product generator autoload.
## Primary: local Ollama (/api/chat, structured JSON, think disabled).
## Optional: OpenAI-compatible API. Always falls back to a realistic offline generator.

signal generation_finished(products: Array, source: String)
signal warmup_finished(ok: bool)

const SETTINGS_PATH := "user://settings.cfg"
const PALETTE := ["#ff5a1f", "#e8ff3a", "#35d0ff", "#ff4d6d", "#9b59b6", "#2ecc71", "#f1c40f", "#e67e22", "#1abc9c", "#e74c3c"]

const SYSTEM_PROMPT := "You are the product designer for CART RUSH, a supermarket game where two players race to fill a shopping cart. Given product requests from two players, invent exactly 6 products: 3 for 'player' and 3 for 'rival', in the same order as the requests. Rules: price = realistic retail price in USD; volume_l = realistic space the product takes in a shopping cart in liters, packaging included (soda can 0.33, cereal box 1.6, sneaker box 4.5, watermelon 6, perfume 0.1, headphones box 1.2); category = closest package shape from the list; color = hex like #ff5a1f; brand = short invented brand name; name = catchy product name, max 4 words; slogan = funny, max 6 words. Vary the value density (price per liter) between products. Reply with JSON only."

const OFFLINE_BRANDS := ["FreshCo", "PrimePick", "Nova", "Zesty", "Aurora", "MegaMart", "BoldCo", "Snap", "Kiko", "Lumo"]

const OFFLINE_PRESETS := [
	{"kw": ["shoe", "sneaker", "boot", "runner"], "name": "Aero Runner 2", "category": "sneaker", "price": 119.99, "volume_l": 4.5, "slogan": "Run on two ticks."},
	{"kw": ["energy", "soda", "cola", "can"], "name": "Volt Kick 250ml", "category": "can", "price": 2.49, "volume_l": 0.25, "slogan": "Plug in."},
	{"kw": ["watermelon", "melon", "fruit", "banana", "apple", "mango", "orange"], "name": "Farm Melon", "category": "fruit", "price": 5.99, "volume_l": 6.0, "slogan": "Summer in a ball."},
	{"kw": ["chocolate", "bar", "candy"], "name": "Cocoa Delight", "category": "bar", "price": 3.49, "volume_l": 0.15, "slogan": "Sweet break."},
	{"kw": ["perfume", "fragrance", "cologne"], "name": "Noir Essence 50ml", "category": "bottle", "price": 59.0, "volume_l": 0.15, "slogan": "Smell expensive."},
	{"kw": ["headphone", "headset", "earbud", "speaker"], "name": "Bass Pods Pro", "category": "box", "price": 129.0, "volume_l": 1.2, "slogan": "Ignore the world."},
	{"kw": ["milk", "juice", "water", "drink"], "name": "Fresh Bottle 1L", "category": "bottle", "price": 1.9, "volume_l": 1.05, "slogan": "Stay hydrated."},
	{"kw": ["chips", "crisps", "snack", "popcorn"], "name": "Crunch Stack", "category": "bag", "price": 3.2, "volume_l": 0.35, "slogan": "Mostly air."},
	{"kw": ["coffee", "tea", "matcha"], "name": "Roast Alarm 200g", "category": "jar", "price": 9.5, "volume_l": 0.35, "slogan": "Wake up."},
	{"kw": ["toothpaste", "tooth", "cream", "lotion"], "name": "Mint Blast Paste", "category": "tube", "price": 3.8, "volume_l": 0.15, "slogan": "Smile wide."},
	{"kw": ["pizza", "cake", "cereal", "cookie", "box"], "name": "Midnight Box", "category": "box", "price": 7.99, "volume_l": 2.8, "slogan": "Dinner solved."},
]

var provider := "ollama"  # "ollama" | "openai" | "offline"
var ollama_url := "http://127.0.0.1:11434"
var ollama_model := "qwen3.5:4b"
var openai_base := "https://api.openai.com/v1"
var openai_key := ""
var openai_model := "gpt-4o-mini"

var _busy := false
var _requests: Dictionary = {}
var _retry_left := 0
var _warmed := false
var _warm_inflight := false


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		provider = str(cfg.get_value("ai", "provider", provider))
		ollama_url = str(cfg.get_value("ai", "ollama_url", ollama_url)).trim_suffix("/")
		ollama_model = str(cfg.get_value("ai", "ollama_model", ollama_model))
		openai_base = str(cfg.get_value("ai", "openai_base", openai_base)).trim_suffix("/")
		openai_key = str(cfg.get_value("ai", "openai_key", openai_key))
		openai_model = str(cfg.get_value("ai", "openai_model", openai_model))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ai", "provider", provider)
	cfg.set_value("ai", "ollama_url", ollama_url)
	cfg.set_value("ai", "ollama_model", ollama_model)
	cfg.set_value("ai", "openai_base", openai_base)
	cfg.set_value("ai", "openai_key", openai_key)
	cfg.set_value("ai", "openai_model", openai_model)
	cfg.save(SETTINGS_PATH)


func provider_label() -> String:
	if provider == "ollama":
		return "Ollama · %s" % ollama_model
	if provider == "openai":
		return "API · %s" % openai_model
	return "Offline generator"


## Preload the local model into VRAM so the generation after the product form is fast.
func warmup() -> void:
	if provider != "ollama" or _warmed or _warm_inflight or ollama_url == "":
		return
	_warm_inflight = true
	var body := {
		"model": ollama_model, "stream": false, "think": false, "keep_alive": "30m",
		"messages": [{"role": "user", "content": "hi"}], "options": {"num_predict": 1},
	}
	_post_json(ollama_url + "/api/chat", body, 120.0, ["Content-Type: application/json"],
		func(result: int, code: int, _text: String) -> void:
			_warm_inflight = false
			_warmed = (result == HTTPRequest.RESULT_SUCCESS and code == 200)
			warmup_finished.emit(_warmed)
	)


func test_connection(cb: Callable) -> void:
	if provider == "offline":
		cb.call(false, "Offline generator selected — no AI server needed")
		return
	if provider == "ollama":
		var req := HTTPRequest.new()
		req.timeout = 5.0
		add_child(req)
		req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray) -> void:
			req.queue_free()
			if result != HTTPRequest.RESULT_SUCCESS or code != 200:
				cb.call(false, "Ollama not reachable at %s — offline fallback will be used" % ollama_url)
				return
			var parsed = JSON.parse_string(data.get_string_from_utf8())
			var found := false
			if parsed is Dictionary:
				for m in parsed.get("models", []):
					var nm := str(m.get("name", ""))
					if nm == ollama_model or nm.begins_with(ollama_model):
						found = true
			if found:
				cb.call(true, "Connected — %s (local)" % ollama_model)
			else:
				cb.call(false, "Model '%s' not found. Run: ollama pull %s" % [ollama_model, ollama_model])
		)
		req.request(ollama_url + "/api/tags")
	else:
		cb.call(openai_key != "", "OpenAI-compatible API configured" if openai_key != "" else "No API key set")


func generate_products(player_requests: Array, rival_requests: Array) -> void:
	if _busy:
		return
	_busy = true
	_requests = {"player": player_requests.duplicate(), "rival": rival_requests.duplicate()}
	_retry_left = 1
	if provider == "offline" or (provider == "ollama" and ollama_url == "") or (provider == "openai" and openai_key == ""):
		_finish_offline.call_deferred()
		return
	_request_llm()


func _request_llm() -> void:
	var user_msg := "Player requests: %s. Rival requests: %s." % [_join(_requests.get("player", [])), _join(_requests.get("rival", []))]
	if provider == "ollama":
		var body := {
			"model": ollama_model, "stream": false, "think": false, "keep_alive": "10m",
			"messages": [{"role": "system", "content": SYSTEM_PROMPT}, {"role": "user", "content": user_msg}],
			"format": _schema(), "options": {"temperature": 0.85, "num_predict": 1300},
		}
		_post_json(ollama_url + "/api/chat", body, 90.0, ["Content-Type: application/json"], _on_llm_response.bind("ollama"))
	else:
		var body2 := {
			"model": openai_model,
			"messages": [{"role": "system", "content": SYSTEM_PROMPT}, {"role": "user", "content": user_msg}],
			"response_format": {"type": "json_object"}, "temperature": 0.85, "max_tokens": 1300,
		}
		_post_json(openai_base + "/chat/completions", body2, 90.0, ["Content-Type: application/json", "Authorization: Bearer " + openai_key], _on_llm_response.bind("openai"))


func _on_llm_response(result: int, code: int, text: String, kind: String) -> void:
	var content := ""
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			if kind == "ollama":
				content = str(parsed.get("message", {}).get("content", ""))
			else:
				var choices = parsed.get("choices", [])
				if choices is Array and choices.size() > 0:
					content = str(choices[0].get("message", {}).get("content", ""))
	var products := _parse_products(content)
	if products.size() == 6:
		_busy = false
		generation_finished.emit(products, kind)
		return
	if _retry_left > 0:
		_retry_left -= 1
		_request_llm()
	else:
		_finish_offline()


func _post_json(url: String, body: Dictionary, timeout: float, headers: Array, cb: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = timeout
	req.use_threads = true
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray) -> void:
		var text := data.get_string_from_utf8()
		req.queue_free()
		cb.call(result, code, text)
	)
	req.request(url, PackedStringArray(headers), HTTPClient.METHOD_POST, JSON.stringify(body))


func _schema() -> Dictionary:
	return {
		"type": "object",
		"properties": {
			"products": {
				"type": "array", "minItems": 6, "maxItems": 6,
				"items": {
					"type": "object",
					"properties": {
						"for": {"type": "string", "enum": ["player", "rival"]},
						"request": {"type": "string"},
						"name": {"type": "string"},
						"brand": {"type": "string"},
						"category": {"type": "string", "enum": Catalog.CATEGORIES},
						"color": {"type": "string"},
						"price": {"type": "number"},
						"volume_l": {"type": "number"},
						"slogan": {"type": "string"},
					},
					"required": ["for", "request", "name", "brand", "category", "color", "price", "volume_l", "slogan"],
				},
			}
		},
		"required": ["products"],
	}


func _join(arr: Array) -> String:
	var parts: PackedStringArray = []
	for x in arr:
		parts.append(str(x))
	return ", ".join(parts)


func _parse_products(content: String) -> Array:
	var txt := content.strip_edges()
	if txt == "":
		return []
	if txt.begins_with("```"):
		var nl := txt.find("\n")
		if nl >= 0:
			txt = txt.substr(nl + 1)
		if txt.ends_with("```"):
			txt = txt.substr(0, txt.length() - 3)
		txt = txt.strip_edges()
	var parsed = JSON.parse_string(txt)
	if parsed == null:
		var s := txt.find("{")
		var e := txt.rfind("}")
		if s >= 0 and e > s:
			parsed = JSON.parse_string(txt.substr(s, e - s + 1))
	if parsed == null:
		var sa := txt.find("[")
		var ea := txt.rfind("]")
		if sa >= 0 and ea > sa:
			parsed = JSON.parse_string(txt.substr(sa, ea - sa + 1))
	var list: Array = []
	if parsed is Dictionary and parsed.get("products") is Array:
		list = parsed["products"]
	elif parsed is Array:
		list = parsed
	if list.size() < 6:
		return []
	# Map raw items to (side, request index) using the 'for'/'request' fields, tolerating shuffles.
	var remaining: Array = list.duplicate()
	var out: Array = []
	for who in ["player", "rival"]:
		var reqs: Array = _requests.get(who, [])
		for j in range(3):
			var req := str(reqs[j]) if j < reqs.size() else "snack"
			var pick := -1
			for k in remaining.size():
				if not (remaining[k] is Dictionary):
					continue
				var r: Dictionary = remaining[k]
				if str(r.get("for", "")).to_lower() != who:
					continue
				if pick == -1:
					pick = k
				if str(r.get("request", "")).to_lower() == req.to_lower():
					pick = k
					break
			if pick == -1 and remaining.size() > 0:
				pick = 0
			var raw: Dictionary = {}
			if pick >= 0 and remaining[pick] is Dictionary:
				raw = remaining[pick]
			if pick >= 0:
				remaining.remove_at(pick)
			out.append(_normalize(raw, who, req, out.size()))
	return out


func _normalize(raw: Dictionary, who: String, request: String, idx: int) -> Dictionary:
	var pname := str(raw.get("name", "")).strip_edges()
	if pname == "":
		pname = request.capitalize() + " Special"
	pname = pname.substr(0, 28)
	var brand := str(raw.get("brand", "")).strip_edges()
	if brand == "":
		brand = "GenericCo"
	brand = brand.substr(0, 16)
	var cat := Catalog.category_for(request, str(raw.get("category", "")), pname)
	var col := str(raw.get("color", "")).strip_edges()
	if not _is_hex(col):
		col = PALETTE[idx % PALETTE.size()]
	var price := clampf(_to_float(raw.get("price", 5.0), 5.0), 0.5, 5000.0)
	price = snappedf(price, 0.01)
	var vol := clampf(_to_float(raw.get("volume_l", 0.5), 0.5), 0.05, 30.0)
	vol = snappedf(vol, 0.01)
	var slogan := str(raw.get("slogan", "")).strip_edges()
	if slogan == "":
		slogan = "It's fine."
	slogan = slogan.substr(0, 48)
	return {
		"id": "p%d" % idx, "for": who, "request": request, "name": pname, "brand": brand,
		"category": cat, "color": col, "price": price, "volume_l": vol, "slogan": slogan, "ai": true,
	}


func _is_hex(s: String) -> bool:
	if s.length() != 7 or not s.begins_with("#"):
		return false
	for i in range(1, 7):
		if not "0123456789abcdefABCDEF".contains(s[i]):
			return false
	return true


func _to_float(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String:
		var f := (v as String).to_float()
		return f
	return fallback


func _finish_offline() -> void:
	var out: Array = []
	for who in ["player", "rival"]:
		var reqs: Array = _requests.get(who, [])
		for j in range(3):
			var req := str(reqs[j]) if j < reqs.size() else "snack"
			out.append(_offline_product(who, req, out.size()))
	_busy = false
	generation_finished.emit(out, "offline")


func _offline_product(who: String, request: String, idx: int) -> Dictionary:
	var low := " " + request.to_lower() + " "
	var preset: Dictionary = {}
	for pr in OFFLINE_PRESETS:
		for kw in pr["kw"]:
			if low.contains(str(kw)):
				preset = pr
				break
		if not preset.is_empty():
			break
	var raw := {}
	if not preset.is_empty():
		raw = {
			"name": preset["name"], "brand": OFFLINE_BRANDS[(idx * 3 + 1) % OFFLINE_BRANDS.size()],
			"category": preset["category"], "color": PALETTE[idx % PALETTE.size()],
			"price": float(preset["price"]) * randf_range(0.85, 1.15),
			"volume_l": float(preset["volume_l"]) * randf_range(0.9, 1.1),
			"slogan": preset["slogan"],
		}
	else:
		var cat := Catalog.category_for(request, "box")
		var vol: float = float(Catalog.TYPICAL_VOLUME.get(cat, 1.0)) * randf_range(0.85, 1.25)
		raw = {
			"name": request.capitalize().substr(0, 22) + " Deluxe", "brand": OFFLINE_BRANDS[idx % OFFLINE_BRANDS.size()],
			"category": cat, "color": PALETTE[(idx + 3) % PALETTE.size()],
			"price": clampf(vol * randf_range(1.5, 60.0), 0.99, 299.0), "volume_l": vol,
			"slogan": "Stocked by the offline gen.",
		}
	return _normalize(raw, who, request, idx)
