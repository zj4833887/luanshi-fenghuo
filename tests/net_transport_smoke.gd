extends Node

## 覆盖两件事：
## 1) 传输层状态机（成功/失败/关房）与地址解析；
## 2) 局域网发现：一个节点当房主广播，另一个当客户端扫描，必须能互相看见。

var _pass := 0
var _fail := 0
var _lines: Array[String] = []


func _check(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_pass += 1
	else:
		_fail += 1
		_lines.append("FAIL %s %s" % [name, detail])


func _ready() -> void:
	await _test_transport_state()
	await _test_join_address_parsing()
	await _test_lan_discovery_roundtrip()
	_report()


func _test_transport_state() -> void:
	var TransportScript: GDScript = load("res://game/scripts/network/network_transport.gd")
	var transport: Node = TransportScript.new()
	add_child(transport)
	await get_tree().process_frame

	_check("transport_initial_idle", transport.stage == 0, "stage=%d" % transport.stage)
	_check("transport_no_address_before_open", transport.can_join_address() == "")
	_check("transport_not_ready_before_open", not transport.is_public_ready())

	transport.simulate_public_for_test("203.0.113.7", 24565)
	_check("transport_ready_after_simulate", transport.is_public_ready())
	_check(
		"transport_address_format",
		transport.can_join_address() == "203.0.113.7:24565",
		transport.can_join_address()
	)
	_check("transport_ipv6_absent_by_default", transport.can_join_address_v6() == "")

	transport.close_room()
	_check("transport_reset_after_close", transport.stage == 0)
	_check("transport_address_cleared", transport.can_join_address() == "")
	_check("transport_port_cleared", transport.mapped_port == 0)

	transport.simulate_failure_for_test("no upnp")
	_check("transport_failed_stage", transport.stage == 5, "stage=%d" % transport.stage)
	_check("transport_failed_has_detail", transport.detail == "no upnp")
	_check("transport_failed_no_address", transport.can_join_address() == "")

	transport.queue_free()
	await get_tree().process_frame


func _test_join_address_parsing() -> void:
	var NetworkManagerScript: GDScript = load("res://game/scripts/network/network_manager.gd")
	var parsed: Dictionary = NetworkManagerScript.parse_join_address("203.0.113.7:25000")
	_check("parse_with_port", parsed.get("address") == "203.0.113.7" and int(parsed.get("port", 0)) == 25000, str(parsed))
	var plain: Dictionary = NetworkManagerScript.parse_join_address("203.0.113.8")
	_check("parse_without_port", plain.get("address") == "203.0.113.8" and int(plain.get("port", 0)) == 24565, str(plain))
	var empty: Dictionary = NetworkManagerScript.parse_join_address("  ")
	_check("parse_empty_fallback", empty.get("address") == "127.0.0.1", str(empty))
	var bad_port: Dictionary = NetworkManagerScript.parse_join_address("10.0.0.5:abc")
	_check("parse_bad_port_falls_back", bad_port.get("address") == "10.0.0.5:abc", str(bad_port))
	var v6: Dictionary = NetworkManagerScript.parse_join_address("[2409:8d00:1074:676::1]:24565")
	_check(
		"parse_bracket_ipv6",
		v6.get("address") == "2409:8d00:1074:676::1" and int(v6.get("port", 0)) == 24565,
		str(v6)
	)
	var v6_plain: Dictionary = NetworkManagerScript.parse_join_address("[2409:8d00:1074:676::1]")
	_check(
		"parse_bracket_ipv6_default_port",
		v6_plain.get("address") == "2409:8d00:1074:676::1"
			and int(v6_plain.get("port", 0)) == 24565,
		str(v6_plain)
	)
	var bare_v6: Dictionary = NetworkManagerScript.parse_join_address("2409:8d00:1074:676::1")
	_check(
		"parse_bare_ipv6_keeps_address",
		bare_v6.get("address") == "2409:8d00:1074:676::1"
			and int(bare_v6.get("port", 0)) == 24565,
		str(bare_v6)
	)
	var decimal_ip: Dictionary = NetworkManagerScript.parse_join_address("1796481857")
	_check(
		"parse_decimal_ipv4",
		decimal_ip.get("address") == "107.20.35.65"
			and int(decimal_ip.get("port", 0)) == 24565,
		str(decimal_ip)
	)
	_check(
		"join_error_hint_cant_connect",
		NetworkManagerScript.describe_join_error(20).contains("连不上"),
		NetworkManagerScript.describe_join_error(20)
	)

	_check("transport_child_present", NetworkManager.transport != null)
	_check("discovery_child_present", NetworkManager.discovery != null)
	await get_tree().process_frame


func _test_lan_discovery_roundtrip() -> void:
	var DiscoveryScript: GDScript = load("res://game/scripts/network/lan_discovery.gd")
	var host: Node = DiscoveryScript.new()
	var client: Node = DiscoveryScript.new()
	add_child(host)
	add_child(client)
	await get_tree().process_frame

	var hosted: bool = host.start_hosting("测试房间", 24565)
	_check("discovery_host_bound", hosted)

	var found: Array = []
	client.room_found.connect(func(address: String, port: int, room_name: String) -> void:
		found.append([address, port, room_name])
	)
	client.start_scan()
	_check("discovery_client_scanning", client._scanning)

	var deadline := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline and found.is_empty():
		await get_tree().create_timer(0.1).timeout

	_check("discovery_room_seen", found.size() > 0, str(found))
	if found.size() > 0:
		_check("discovery_room_name", str(found[0][2]) == "测试房间", str(found[0]))
		_check("discovery_room_port", int(found[0][1]) == 24565, str(found[0]))
		_check("discovery_room_address", str(found[0][0]) != "", str(found[0]))

	host.stop()
	client.stop()
	host.queue_free()
	client.queue_free()
	await get_tree().process_frame


func _report() -> void:
	for line in _lines:
		print(line)
	print("RESULT net_transport a:%d b:%d" % [_pass, _fail])
	print("RESULT total=%d failed=%d" % [_pass + _fail, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
