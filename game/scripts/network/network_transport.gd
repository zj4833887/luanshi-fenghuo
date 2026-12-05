extends Node
## 跨公网联机的传输层：房主建房时自动向路由器申请 UPnP 端口映射，
## 并把可以直接告诉朋友的公网地址暴露出来。玩家不需要装任何第三方软件。
##
## 失败时（运营商级 NAT / 路由器关闭 UPnP）只影响这一条捷径，
## 局域网直连与手动填地址的通道保持原样。

signal public_address_ready(address: String)
signal port_mapping_changed(mapped: bool, detail: String)
## 公网 IPv6 直连地址。它不经过路由器端口映射，也不受本机代理影响，
## 是"不同网络"场景下最省事的一条路：只要双方都有公网 IPv6 就能直连。
signal ipv6_address_ready(address: String)

## 探测路由器的超时。太短在慢路由器上会误判成"没有 UPnP"。
const DISCOVER_TIMEOUT_MSEC := 2500
const DISCOVER_TTL := 1
## 公网 IP 兜底探测的服务，按顺序试；全部失败就用 UPnP 返回的地址。
const IP_ECHO_URLS := [
	"https://api.ipify.org",
	"https://ifconfig.me/ip",
	"https://myexternalip.com/raw",
]
const IP_ECHO_TIMEOUT_SEC := 4.0
const MAPPING_DESCRIPTION := "LuanshiFenghuo"
const MAPPING_PROTOCOL := "UDP"

enum Stage { IDLE, DISCOVERING, MAPPING, PROBED, READY, FAILED }

var stage: Stage = Stage.IDLE
var mapped_port: int = 0
var public_ip: String = ""
var public_ipv6: String = ""
var game_port: int = 0
var detail: String = ""
## 关掉后行为退回"纯局域网直连"，用于测试与低配网络环境。
var upnp_enabled: bool = true

var _upnp: UPNP = null
var _http: HTTPRequest = null
var _echo_index: int = 0
var _echo_deadline_msec: int = 0
var _mapping_active: bool = false
var _request_pending: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = IP_ECHO_TIMEOUT_SEC
	_http.use_threads = true
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


## 房主建房成功后调用。异步推进，不阻塞主线程。
func open_room(port: int) -> void:
	close_room()
	game_port = port
	_probe_ipv6(port)
	if not upnp_enabled:
		stage = Stage.IDLE
		detail = "已跳过自动开洞"
		port_mapping_changed.emit(false, detail)
		return
	_mapping_active = true
	stage = Stage.DISCOVERING
	detail = "正在寻找路由器..."
	port_mapping_changed.emit(false, detail)
	_start_discover.call_deferred(port)


## 从本机网卡里挑一个可全球路由的 IPv6（2000::/3）。
## 跳过 Tailscale / Meta(Clash TUN) / 回环 / 链路本地，
## 这些地址要么对方连不到，要么是代理伪造的。
func _probe_ipv6(port: int) -> void:
	public_ipv6 = ""
	for entry in IP.get_local_interfaces():
		if not (entry is Dictionary):
			continue
		var friendly := str(entry.get("friendly", ""))
		if friendly.begins_with("Loopback") or friendly == "Tailscale" or friendly == "Meta":
			continue
		for raw in entry.get("addresses", []):
			var ip := str(raw).split("%")[0]
			if not ip.is_valid_ip_address() or not ip.contains(":"):
				continue
			if not _is_global_ipv6(ip):
				continue
			public_ipv6 = ip
			break
		if public_ipv6 != "":
			break
	if public_ipv6 != "":
		ipv6_address_ready.emit(can_join_address_v6())


## 2000::/3 才是可全球路由的单播地址；fd/fc 是内网，fe80 是链路本地。
func _is_global_ipv6(ip: String) -> bool:
	var first := ip.substr(0, 1).to_lower()
	if first != "2" and first != "3":
		return false
	if ip.begins_with("2001:db8"):
		return false
	return true


func _start_discover(port: int) -> void:
	if not _mapping_active:
		return
	_upnp = UPNP.new()
	var err: int = _upnp.discover(DISCOVER_TIMEOUT_MSEC, DISCOVER_TTL, "InternetGatewayDevice")
	if not _mapping_active:
		_upnp = null
		return
	if err != UPNP.UPNP_RESULT_SUCCESS or _upnp.get_device_count() == 0:
		_upnp = null
		_fail("路由器没有响应 UPnP：可让朋友在同一 WiFi 下直连，或改用虚拟局域网")
		return
	stage = Stage.MAPPING
	detail = "正在申请端口映射..."
	port_mapping_changed.emit(false, detail)
	_add_port_mapping(port)


func _add_port_mapping(port: int) -> void:
	if _upnp == null or not _mapping_active:
		return
	var result: int = _upnp.add_port_mapping(
		port, port, MAPPING_DESCRIPTION, MAPPING_PROTOCOL, 0
	)
	if result != UPNP.UPNP_RESULT_SUCCESS:
		_upnp = null
		_fail("路由器拒绝了端口映射（UPnP 可能被关掉）")
		return
	mapped_port = port
	var external: String = _upnp.query_external_address()
	if external.is_valid_ip_address() and not _is_private_ip(external):
		public_ip = external
		_finish()
	else:
		_probe_public_ip()


## UPnP 拿不到 WAN 地址时（部分路由器返回内网地址），改用外部服务探测。
func _probe_public_ip() -> void:
	if not _mapping_active:
		return
	stage = Stage.PROBED
	_echo_index = 0
	_request_next_echo()


func _request_next_echo() -> void:
	if not _mapping_active:
		return
	if _echo_index >= IP_ECHO_URLS.size():
		_fail("公网地址探测失败，请手动填写你的公网 IP")
		return
	detail = "正在获取公网地址..."
	port_mapping_changed.emit(true, detail)
	_echo_deadline_msec = Time.get_ticks_msec() + int(IP_ECHO_TIMEOUT_SEC * 1000.0)
	_request_pending = true
	var err: int = _http.request(IP_ECHO_URLS[_echo_index])
	if err != OK:
		_request_pending = false
		_echo_index += 1
		_request_next_echo()


func _on_request_completed(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_request_pending = false
	if not _mapping_active:
		return
	var candidate := ""
	if status == 200:
		candidate = body.get_string_from_utf8().strip_edges()
	if candidate.is_valid_ip_address() and not _is_private_ip(candidate):
		public_ip = candidate
		_finish()
		return
	_echo_index += 1
	_request_next_echo()


func _process(_delta: float) -> void:
	if stage != Stage.PROBED or not _mapping_active:
		return
	if not _request_pending:
		return
	if Time.get_ticks_msec() > _echo_deadline_msec:
		_request_pending = false
		_http.cancel_request()
		_echo_index += 1
		_request_next_echo()


func _finish() -> void:
	stage = Stage.READY
	detail = "公网地址 %s" % can_join_address()
	port_mapping_changed.emit(true, detail)
	public_address_ready.emit(can_join_address())


func _fail(message: String) -> void:
	stage = Stage.FAILED
	detail = message
	mapped_port = 0
	public_ip = ""
	port_mapping_changed.emit(false, detail)


## 朋友在"加入房间"里要填的那串地址；开洞失败时为空。
func can_join_address() -> String:
	if public_ip == "" or mapped_port <= 0:
		return ""
	return "%s:%d" % [public_ip, mapped_port]


## IPv6 必须写成 [地址]:端口，否则 ENet 无法区分地址和端口。
func can_join_address_v6() -> String:
	if public_ipv6 == "" or game_port <= 0:
		return ""
	return "[%s]:%d" % [public_ipv6, game_port]


func is_public_ready() -> bool:
	return stage == Stage.READY and can_join_address() != ""


## 房主关房时收回映射，避免端口长期挂在路由器上。
func close_room() -> void:
	_mapping_active = false
	_request_pending = false
	public_ipv6 = ""
	game_port = 0
	if _http != null and _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	if _upnp != null and mapped_port > 0:
		_upnp.delete_port_mapping(mapped_port, MAPPING_PROTOCOL)
	_upnp = null
	mapped_port = 0
	public_ip = ""
	stage = Stage.IDLE
	detail = ""


## 本机可对外连接的内网地址，用于同一 WiFi 下的手动连接与自动发现。
func local_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for entry in IP.get_local_interfaces():
		if not (entry is Dictionary):
			continue
		var friendly := str(entry.get("friendly", ""))
		if friendly.begins_with("Loopback") or friendly == "Tailscale":
			continue
		for raw in entry.get("addresses", []):
			var ip := str(raw)
			if ip.is_valid_ip_address() and not ip.contains(":"):
				if ip.begins_with("127.") or ip.begins_with("169.254."):
					continue
				if not found.has(ip):
					found.append(ip)
	return found


func _is_private_ip(ip: String) -> bool:
	return ip.begins_with("10.") \
		or ip.begins_with("192.168.") \
		or ip.begins_with("172.16.") or ip.begins_with("172.17.") \
		or ip.begins_with("172.18.") or ip.begins_with("172.19.") \
		or ip.begins_with("172.2") or ip.begins_with("172.30.") \
		or ip.begins_with("172.31.") \
		or ip.begins_with("127.") or ip.begins_with("100.")


## 供测试注入：不触碰真实网络，直接把状态置成成功。
func simulate_public_for_test(address: String, port: int) -> void:
	close_room()
	_mapping_active = true
	public_ip = address
	mapped_port = port
	_finish()


## 供测试注入：模拟路由器不支持 UPnP。
func simulate_failure_for_test(message: String) -> void:
	close_room()
	_fail(message)
