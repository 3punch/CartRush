extends Node
## Global match state + input map setup.

signal state_changed

var mode := "bot"            # "bot" | "host" | "join"
var cart_capacity := 48.0    # liters
var round_time := 90.0       # seconds
var player_requests: Array = []
var rival_requests: Array = []
var products: Array = []     # 6 generated product dicts (3 player + 3 rival)
var ai_source := "offline"


func _ready() -> void:
	_setup_input()


func reset_match() -> void:
	player_requests = []
	rival_requests = []
	products = []
	ai_source = "offline"


func _setup_input() -> void:
	_action("move_forward", [KEY_W, KEY_UP])
	_action("move_back", [KEY_S, KEY_DOWN])
	_action("move_left", [KEY_A, KEY_LEFT])
	_action("move_right", [KEY_D, KEY_RIGHT])
	_action("jump", [KEY_SPACE])
	_action("sprint", [KEY_SHIFT])
	_action("interact", [KEY_E], [MOUSE_BUTTON_LEFT])
	_action("drop", [KEY_Q])
	_action("ui_back", [KEY_ESCAPE])


func _action(action_name: String, keys: Array, mouse_buttons: Array = []) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action_name, ev)
	for b in mouse_buttons:
		var mb := InputEventMouseButton.new()
		mb.button_index = b
		InputMap.action_add_event(action_name, mb)
