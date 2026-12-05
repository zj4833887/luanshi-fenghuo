extends Node

## 跨网络联机的地址层回归：
## 1) 本机有公网 IPv6 时，分享地址必须是 [v6]:端口；
## 2) 没有公网 IPv6 时不能编造地址；
## 3) 分享出去的地址必须能被加入框原样解析回来。

const TransportScript := preload("res://game/scripts/network/network_transport.gd")
const NetworkManagerScript := preload("res://game/scripts/network/network_manager.gd")

var _total := 0
var _failed := 0


func _check(label: String, ok: bool, detail: String = "") -> void:
	_total += 1
	if not ok:
		_failed += 1
		print("FAIL %s %s" % [label, detail])


func _ready() -> void:
	var transport: Node = TransportScript.new()
	add_child(transport)
	await get_tree().process_frame
	transport.upnp_enabled = false
	transport.open_room(24565)
	await get_tree().process_frame

	var shared_v6: String = transport.can_join_address_v6()
	if shared_v6 == "":
		_check("no_fake_ipv6", transport.public_ipv6 == "")
		print("SKIP no global IPv6 on this machine")
	else:
		_check("ipv6_bracket_format", shared_v6.begins_with("[") and shared_v6.ends_with("]:24565"), shared_v6)
		_check("ipv6_global_prefix", _is_global(transport.public_ipv6), transport.public_ipv6)
		var parsed: Dictionary = NetworkManagerScript.parse_join_address(shared_v6)
		_check("ipv6_roundtrip_address", parsed.get("address") == transport.public_ipv6, str(parsed))
		_check("ipv6_roundtrip_port", int(parsed.get("port", 0)) == 24565, str(parsed))

	var v4_line: String = transport.can_join_address()
	_check("no_fake_public_v4_without_upnp", v4_line == "", v4_line)

	transport.close_room()
	_check("ipv6_cleared_on_close", transport.can_join_address_v6() == "")

	print("RESULT total=%d failed=%d" % [_total, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _is_global(ip: String) -> bool:
	var first := ip.substr(0, 1).to_lower()
	return (first == "2" or first == "3") and not ip.begins_with("2001:db8")
