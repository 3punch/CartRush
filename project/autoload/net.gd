extends Node
## Multiplayer transport (ENet, host-authoritative). Game logic lives in main.gd.
## Host = peer 1, first client = peer 2. All RPCs are relayed through this autoload
## (same node path on both peers) as signals.

signal peer_connected
signal peer_disconnected
signal connection_failed
signal connected_to_host
signal requests_received(reqs: Array)
signal take_requested(sender: int, id: String)
signal take_result(id: String, who: int)
signal take_rejected(id: String)
signal cart_update(who: int, value: float, used: float, count: int)
signal begin_received(products: Array, source: String, countdown: float, round_time: float)
signal finish_received(result: Dictionary)
signal pose_received(pos: Vector3, yaw: float, pitch: float)

const DEFAULT_PORT := 7777

var is_host := false
var online := false


func _ready() -> void:
	multiplayer.peer_connected.connect(func(_id: int) -> void: peer_connected.emit())
	multiplayer.peer_disconnected.connect(func(_id: int) -> void:
		if online:
			peer_disconnected.emit()
	)
	multiplayer.connected_to_server.connect(func() -> void: connected_to_host.emit())
	multiplayer.connection_failed.connect(func() -> void:
		online = false
		connection_failed.emit()
	)
	multiplayer.server_disconnected.connect(func() -> void:
		if online:
			peer_disconnected.emit()
	)


func host_game(port: int = DEFAULT_PORT) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 1) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	is_host = true
	online = true
	return true


func join_game(ip: String, port: int = DEFAULT_PORT) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	is_host = false
	online = true
	return true


func leave() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer != null and not (peer is OfflineMultiplayerPeer):
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	is_host = false


func local_ip() -> String:
	var fallback := ""
	for a in IP.get_local_addresses():
		var s := str(a)
		if s.count(".") != 3 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168."):
			return s
		if fallback == "" and (s.begins_with("10.") or s.begins_with("172.")):
			fallback = s
		elif fallback == "":
			fallback = s
	return fallback if fallback != "" else "127.0.0.1"


func my_id() -> int:
	return multiplayer.get_unique_id()


# ---------------------------------------------------------------- game -> transport

func submit_requests(reqs: Array) -> void:
	if is_host:
		requests_received.emit(reqs)
	else:
		_c2s_submit_requests.rpc_id(1, reqs)


func request_take(id: String) -> void:
	if is_host:
		take_requested.emit(1, id)
	else:
		_c2s_request_take.rpc_id(1, id)


func send_begin(products: Array, source: String, countdown: float, round_time: float) -> void:
	if is_host:
		_s2c_begin.rpc(products, source, countdown, round_time)


func send_take_result(id: String, who: int) -> void:
	if not is_host:
		return
	take_result.emit(id, who)
	_s2c_take_result.rpc(id, who)


func send_take_reject(id: String, target: int) -> void:
	if not is_host:
		return
	if target == 1:
		take_rejected.emit(id)
	else:
		_s2c_take_reject.rpc_id(target, id)


func send_cart_update(who: int, value: float, used: float, count: int) -> void:
	if not is_host:
		return
	cart_update.emit(who, value, used, count)
	_s2c_cart.rpc(who, value, used, count)


func send_finish(result: Dictionary) -> void:
	if is_host:
		_s2c_finish.rpc(result)


func send_pose(pos: Vector3, yaw: float, pitch: float) -> void:
	if not online:
		return
	if is_host:
		_s2c_pose.rpc(pos, yaw, pitch)
	else:
		_c2s_pose.rpc_id(1, pos, yaw, pitch)


# ---------------------------------------------------------------- RPCs

@rpc("any_peer", "call_remote", "reliable")
func _c2s_submit_requests(reqs: Array) -> void:
	requests_received.emit(reqs)


@rpc("any_peer", "call_remote", "reliable")
func _c2s_request_take(id: String) -> void:
	take_requested.emit(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _c2s_pose(pos: Vector3, yaw: float, pitch: float) -> void:
	pose_received.emit(pos, yaw, pitch)


@rpc("authority", "call_remote", "reliable")
func _s2c_begin(products: Array, source: String, countdown: float, round_time: float) -> void:
	begin_received.emit(products, source, countdown, round_time)


@rpc("authority", "call_remote", "reliable")
func _s2c_take_result(id: String, who: int) -> void:
	take_result.emit(id, who)


@rpc("authority", "call_remote", "reliable")
func _s2c_take_reject(id: String) -> void:
	take_rejected.emit(id)


@rpc("authority", "call_remote", "reliable")
func _s2c_cart(who: int, value: float, used: float, count: int) -> void:
	cart_update.emit(who, value, used, count)


@rpc("authority", "call_remote", "unreliable_ordered")
func _s2c_pose(pos: Vector3, yaw: float, pitch: float) -> void:
	pose_received.emit(pos, yaw, pitch)


@rpc("authority", "call_remote", "reliable")
func _s2c_finish(result: Dictionary) -> void:
	finish_received.emit(result)
