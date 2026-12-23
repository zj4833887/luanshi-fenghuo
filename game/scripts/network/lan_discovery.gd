extends Node
## 同一 WiFi / 同一局域网下的房间自动发现。
##
## 房主在固定端口上监听 UDP 广播，定时回一个带房间名的应答；
## 客户端往广播地址发探测包，把收到的房间收集成列表。
## 全程不依赖外网、不依赖任何第三方软件。

signal room_found(address: String, port: int, room_name: String)
signal room_lost(address: String, port: int)
signal scan_finished(rooms: Array)

const DISCOVERY_PORT := 24566
const PROBE_MAGIC := "LSFH_PROBE_V1"
const REPLY_MAGIC := "LSFH_ROOM_V1"
const DEFAULT_GAME_PORT := 24565
## 房主应答间隔；客户端一轮扫描的时长。
const BEACON_INTERVAL_SEC := 1.0
const SCAN_DURATION_SEC := 1.8
## 超过这个时间没再收到应答，就把房间从列表里摘掉。
const ROOM_TTL_SEC := 4.0

var rooms: Array[Dictionary] = []

var _socket: PacketPeerUDP = null
var _beacon_timer: float = 0.0
var _hosting: bool = false
var _room_name: String = ""
var _game_port: int = DEFAULT_GAME_PORT
var _scanning: bool = false
var _scan_elapsed: float = 0.0


func _ready() -> void:
	set_process(false)


## 房主侧：开始广播本房间的存在。
func start_hosting(room_name: String, game_port: int = DEFAULT_GAME_PORT) -> bool:
	stop()
	_room_name = room_name
	_game_port = game_port
	_socket = PacketPeerUDP.new()
	var err: int = _socket.bind(DISCOVERY_PORT, "*")
	if err != OK:
		_socket = null
		return false
	_socket.set_broadcast_enabled(true)
	_hosting = true
	_beacon_timer = 0.0
	set_process(true)
	return true


## 客户端侧：开始一轮扫描，结束后发 scan_finished。
func start_scan() -> void:
	stop()
	rooms.clear()
	_socket = PacketPeerUDP.new()
	var err: int = _socket.bind(0, "*")
	if err != OK:
		_socket = null
		scan_finished.emit(rooms)
		return
	_socket.set_broadcast_enabled(true)
	_scanning = true
	_scan_elapsed = 0.0
	_beacon_timer = 0.0
	set_process(true)
	_send_probe()


func stop() -> void:
	if _socket != null:
		_socket.close()
	_socket = null
	_hosting = false
	_scanning = false
	rooms.clear()
	set_process(false)


func is_hosting() -> bool:
	return _hosting


func _process(delta: float) -> void:
	if _socket == null:
		return
	if _hosting:
		_beacon_timer += delta
		if _beacon_timer >= BEACON_INTERVAL_SEC:
			_beacon_timer = 0.0
			_send_beacon()
		_drain()
		return
	if not _scanning:
		return
	_scan_elapsed += delta
	_beacon_timer += delta
	if _beacon_timer >= 0.5:
		_beacon_timer = 0.0
		_send_probe()
	_drain()
	_expire_rooms()
	if _scan_elapsed >= SCAN_DURATION_SEC:
		_scanning = false
		_socket.close()
		_socket = null
		set_process(false)
		scan_finished.emit(rooms.duplicate(true))


func _drain() -> void:
	if _socket == null:
		return
	while _socket.get_available_packet_count() > 0:
		var body := _socket.get_packet().get_string_from_utf8()
		var from_ip := _socket.get_packet_ip()
		var from_port := _socket.get_packet_port()
		if body.begins_with(PROBE_MAGIC):
			if _hosting:
				_reply_to(from_ip, from_port)
		elif body.begins_with(REPLY_MAGIC):
			_absorb_reply(body, from_ip)


func _send_probe() -> void:
	if _socket == null:
		return
	_socket.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_socket.put_packet(PROBE_MAGIC.to_utf8_buffer())


func _send_beacon() -> void:
	if _socket == null:
		return
	_socket.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	_socket.put_packet(_encode_reply().to_utf8_buffer())


func _reply_to(ip: String, port: int) -> void:
	if _socket == null or ip.is_empty():
		return
	_socket.set_dest_address(ip, port)
	_socket.put_packet(_encode_reply().to_utf8_buffer())


func _encode_reply() -> String:
	return "%s|%d|%s" % [REPLY_MAGIC, _game_port, _room_name]


func _absorb_reply(body: String, from_ip: String) -> void:
	var parts := body.split("|", true, 3)
	if parts.size() < 3:
		return
	var port := int(parts[1])
	var room_name := parts[2]
	if port <= 0:
		port = DEFAULT_GAME_PORT
	for i in rooms.size():
		if str(rooms[i].get("address", "")) == from_ip \
				and int(rooms[i].get("port", 0)) == port:
			rooms[i]["name"] = room_name
			rooms[i]["last_seen"] = Time.get_ticks_msec()
			return
	var entry := {
		"address": from_ip,
		"port": port,
		"name": room_name,
		"last_seen": Time.get_ticks_msec(),
	}
	rooms.append(entry)
	room_found.emit(from_ip, port, room_name)


func _expire_rooms() -> void:
	var now := Time.get_ticks_msec()
	var kept: Array[Dictionary] = []
	for entry in rooms:
		if now - int(entry.get("last_seen", 0)) > int(ROOM_TTL_SEC * 1000.0):
			room_lost.emit(str(entry.get("address", "")), int(entry.get("port", 0)))
			continue
		kept.append(entry)
	rooms = kept
