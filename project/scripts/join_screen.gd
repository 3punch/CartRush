class_name JoinScreen
extends Control
## LAN join screen: enter host IP/port and connect.

signal joined
signal back

var _ip_edit: LineEdit
var _port_edit: LineEdit
var _status: Label
var _connecting := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	Net.connected_to_host.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)


func _build() -> void:
	add_child(UiKit.bg_rect())
	var primary := UiKit.primary()
	var text_col := UiKit.text_col()
	var muted := UiKit.muted()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.stylebox(Color(UiKit.panel_col(), 0.92), 18, Color(primary, 0.45), 2, 28))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -360
	panel.offset_right = 360
	panel.offset_top = -190
	panel.offset_bottom = 190
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiKit.label("JOIN 1v1 (LAN)", 36, text_col, HORIZONTAL_ALIGNMENT_CENTER))
	var desc := UiKit.label("Enter the host's IP. Same Wi-Fi: use the IP shown on the host's screen. Testing on one PC: run the host in another window and use 127.0.0.1.", 15, muted, HORIZONTAL_ALIGNMENT_CENTER)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_ip_edit = UiKit.line_edit("127.0.0.1", Vector2(330, 50))
	_ip_edit.text = "127.0.0.1"
	row.add_child(_ip_edit)
	_port_edit = UiKit.line_edit("7777", Vector2(120, 50))
	_port_edit.text = "7777"
	row.add_child(_port_edit)
	var b_conn := UiKit.button("CONNECT", "primary", Vector2(300, 54))
	b_conn.pressed.connect(_on_connect)
	v.add_child(b_conn)
	_status = UiKit.label("", 16, muted, HORIZONTAL_ALIGNMENT_CENTER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	var b_back := UiKit.button("BACK", "ghost", Vector2(180, 44))
	b_back.add_theme_font_size_override("font_size", 18)
	b_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_back.pressed.connect(func() -> void:
		if _connecting:
			Net.leave()
			_connecting = false
		back.emit()
	)
	v.add_child(b_back)


func _on_connect() -> void:
	if _connecting:
		return
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var port := int(_port_edit.text.strip_edges())
	if port <= 0 or port > 65535:
		port = Net.DEFAULT_PORT
	_status.text = "Connecting to %s:%d…" % [ip, port]
	_status.add_theme_color_override("font_color", UiKit.muted())
	if not Net.join_game(ip, port):
		_status.text = "Could not start the client. Check the IP and port."
		_status.add_theme_color_override("font_color", Color("#ffb020"))
		return
	_connecting = true


func _on_connected() -> void:
	_connecting = false
	joined.emit()


func _on_failed() -> void:
	_connecting = false
	if not is_instance_valid(_status):
		return
	_status.text = "Connection failed — check the IP/port and make sure the host is waiting on the same network."
	_status.add_theme_color_override("font_color", Color("#ff8080"))
