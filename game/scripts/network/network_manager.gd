extends Node

signal player_registered(peer_id: int)
signal player_removed(peer_id: int)
signal connection_failed
signal connected
signal game_started(scene_path: String)
signal disconnected_from_host
signal return_to_map_requested
signal restart_requested
signal battle_ready(peer_id: int)
signal run_seed_synced(seed_value: int, cycle_count: int)
signal level_selected(config: Dictionary)
signal chapter_selected(chapter_id: String)
signal chapter_progress_synced(chapter_id: String, layer: int)
signal reconnecting(attempt: int, max_attempts: int)
signal reconnect_succeeded
signal reconnect_failed
signal host_left
signal battle_ready_requested
signal battle_ready_timeout(peer_ids: Array)
signal session_reconnected(old_peer_id: int, new_peer_id: int)
signal room_full
signal peer_rejected(peer_id: int, reason: String)
signal public_address_ready(address: String)
signal port_mapping_changed(mapped: bool, detail: String)
signal ipv6_address_ready(address: String)
signal lan_room_found(address: String, port: int, room_name: String)
signal lan_scan_finished(rooms: Array)
signal steam_lobby_ready(lobby_id: int)
signal steam_rooms_ready(rooms: Array)
signal steam_failed(reason: String)
signal handoff_snapshot_received(snapshot: Dictionary)

const DEFAULT_PORT := 24565
const MAX_PLAYERS := 4
const RECONNECT_MAX_ATTEMPTS := 5
const RECONNECT_DELAY_SECONDS := 2.0
const BATTLE_READY_GRACE_SECONDS := 10.0
const TRANSPORT_SCRIPT := preload("res://game/scripts/network/network_transport.gd")
const DISCOVERY_SCRIPT := preload("res://game/scripts/network/lan_discovery.gd")
const STEAM_SESSION_SCRIPT := preload("res://game/scripts/network/steam_session.gd")
const SESSION_HANDOFF_SCRIPT := preload("res://game/scripts/network/session_handoff.gd")

var is_host: bool = false
var connected_players: Array[int] = []
var battle_ready_peers: Array[int] = []
var last_server_address: String = ""
var last_server_port: int = DEFAULT_PORT
var auto_reconnect_enabled: bool = true
var is_reconnecting: bool = false
var local_session_id: String = ""
var peer_sessions: Dictionary = {}
var battle_ready_timed_out: bool = false
var _reconnect_attempt: int = 0
var _reconnect_token: int = 0
var _reconnect_attempt_active: bool = false
var _was_peer_closed_locally: bool = false
var _host_left_intentionally: bool = false
var _battle_ready_started_msec: int = 0
var _battle_ready_timeout_warned: bool = false
var _last_peer_for_session: Dictionary = {}
var _overflow_peers: Dictionary = {}
var local_room_rejected: bool = false
## 玩家名单的单调修订号：主机每次广播自增，客户端只接受更新的名单，
## 避免迟到的可靠包把名单回退到旧状态（4 人长稳中曾出现）。
var _player_list_revision: int = 0
var _player_list_sync_elapsed: float = 0.0

var transport: Node = null
var discovery: Node = null
var steam: Node = null
var transport_mode: String = "enet"
var steam_lobby_id: int = 0
## Latest authoritative run snapshot broadcast by the host. Clients merge this
## with their own hero loot when the host leaves, so the run can continue solo.
var last_handoff_snapshot: Dictionary = {}
var _handoff_broadcast_elapsed: float = 0.0


func _ready() -> void:
    transport = TRANSPORT_SCRIPT.new()
    transport.name = "NetworkTransport"
    add_child(transport)
    transport.public_address_ready.connect(_on_public_address_ready)
    transport.port_mapping_changed.connect(_on_port_mapping_changed)
    transport.ipv6_address_ready.connect(_on_ipv6_address_ready)
    discovery = DISCOVERY_SCRIPT.new()
    discovery.name = "LanDiscovery"
    add_child(discovery)
    discovery.room_found.connect(_on_lan_room_found)
    discovery.scan_finished.connect(_on_lan_scan_finished)
    steam = STEAM_SESSION_SCRIPT.new()
    steam.name = "SteamSession"
    add_child(steam)
    steam.lobby_created_ok.connect(_on_steam_lobby_created)
    steam.lobby_joined_ok.connect(_on_steam_lobby_joined)
    steam.lobby_failed.connect(_on_steam_lobby_failed)
    steam.lobby_list_ready.connect(_on_steam_room_list)
    steam.join_requested.connect(_on_steam_join_requested)


func _on_public_address_ready(address: String) -> void:
    public_address_ready.emit(address)


func _on_port_mapping_changed(mapped: bool, detail: String) -> void:
    port_mapping_changed.emit(mapped, detail)


func _on_ipv6_address_ready(address: String) -> void:
    ipv6_address_ready.emit(address)


func _on_lan_room_found(address: String, port: int, room_name: String) -> void:
    lan_room_found.emit(address, port, room_name)


func _on_lan_scan_finished(rooms: Array) -> void:
    lan_scan_finished.emit(rooms)

func _process(delta: float) -> void:
    if not is_network_active():
        return
    if multiplayer.is_server():
        _player_list_sync_elapsed += delta
        if _player_list_sync_elapsed >= 2.0:
            _player_list_sync_elapsed = 0.0
            _broadcast_player_list()
    if not multiplayer.is_server():
        return
    if multiplayer.get_peers().is_empty() or not _should_broadcast_handoff():
        return
    _handoff_broadcast_elapsed += delta
    if _handoff_broadcast_elapsed < 1.0:
        return
    _handoff_broadcast_elapsed = 0.0
    broadcast_handoff_snapshot(SESSION_HANDOFF_SCRIPT.build_host_snapshot())

func _should_broadcast_handoff() -> bool:
    var tree := get_tree()
    if tree == null:
        return false
    var scene := tree.current_scene
    if scene == null or not is_instance_valid(scene):
        return false
    var scene_path := scene.scene_file_path
    if scene_path.ends_with("main_menu.tscn") or scene_path.ends_with("network_lobby.tscn"):
        return false
    if RunState != null and RunState.active:
        return true
    return scene_path.ends_with("campaign_map.tscn") \
        or scene_path.ends_with("test_plain.tscn") \
        or ("level_id" in scene)

func broadcast_handoff_snapshot(snapshot: Dictionary) -> void:
    if snapshot.is_empty() or not is_network_active() or not multiplayer.is_server():
        return
    _client_handoff_snapshot.rpc(snapshot)

@rpc("authority", "call_remote", "reliable")
func _client_handoff_snapshot(snapshot: Dictionary) -> void:
    if not (snapshot is Dictionary) or snapshot.is_empty():
        return
    last_handoff_snapshot = snapshot.duplicate(true)
    handoff_snapshot_received.emit(last_handoff_snapshot)

func is_steam_available() -> bool:
    return steam != null and steam.ensure_ready()

func steam_status() -> String:
    if steam == null:
        return "Steam 未初始化"
    return str(steam.detail)

## 房主：创建 Steam 公开/好友房间。成功后走 connected 信号进入大厅。
func host_steam_room(
    room_name: String = "乱世烽火",
    chapter: String = "chapter1",
    difficulty: int = 0,
    is_public: bool = true
) -> Error:
    if steam == null:
        return ERR_UNAVAILABLE
    if not steam.ensure_ready():
        steam_failed.emit(steam_status())
        return ERR_UNAVAILABLE
    transport_mode = "steam"
    steam_lobby_id = 0
    last_handoff_snapshot.clear()
    _handoff_broadcast_elapsed = 0.0
    _host_left_intentionally = false
    local_room_rejected = false
    _overflow_peers.clear()
    steam.create_lobby(room_name, chapter, difficulty, is_public)
    return OK

## 客户端：按 Lobby ID 加入 Steam 房间。
func join_steam_lobby(lobby_id: int) -> Error:
    if steam == null:
        return ERR_UNAVAILABLE
    if lobby_id == 0:
        steam_failed.emit("房间 ID 无效")
        return ERR_INVALID_PARAMETER
    if not steam.ensure_ready():
        steam_failed.emit(steam_status())
        return ERR_UNAVAILABLE
    transport_mode = "steam"
    last_handoff_snapshot.clear()
    _handoff_broadcast_elapsed = 0.0
    _host_left_intentionally = false
    local_room_rejected = false
    _overflow_peers.clear()
    steam.join_lobby(lobby_id)
    return OK

func request_steam_rooms() -> void:
    if steam != null:
        steam.request_room_list()

func steam_invite_overlay() -> bool:
    return steam != null and steam.invite_overlay()

func steam_set_state(value: String) -> void:
    if steam != null:
        steam.set_state(value)

func _on_steam_lobby_created(lobby_id: int) -> void:
    if transport_mode != "steam":
        return
    var peer := SteamMultiplayerPeer.new()
    var error := int(peer.host_with_lobby(lobby_id))
    if error != OK:
        steam_failed.emit("Steam 建房失败（错误码 %d）" % error)
        transport_mode = "enet"
        return
    multiplayer.multiplayer_peer = peer
    is_host = true
    steam_lobby_id = lobby_id
    battle_ready_peers.clear()
    BattleAuthority.setup_host()
    _register_player(multiplayer.get_unique_id())
    _connect_multiplayer_signals()
    _trace("steam host lobby=%d" % lobby_id)
    steam_lobby_ready.emit(lobby_id)
    connected.emit()

func _on_steam_lobby_joined(lobby_id: int) -> void:
    if transport_mode != "steam" and not is_reconnecting:
        return
    var peer := SteamMultiplayerPeer.new()
    var error := int(peer.connect_to_lobby(lobby_id))
    if error != OK:
        steam_failed.emit("连接 Steam 房间失败（错误码 %d）" % error)
        return
    multiplayer.multiplayer_peer = peer
    is_host = false
    steam_lobby_id = lobby_id
    battle_ready_peers.clear()
    BattleAuthority.setup_client()
    _connect_multiplayer_signals()
    _trace("steam join lobby=%d" % lobby_id)
    if is_reconnecting:
        is_reconnecting = false
        _reconnect_attempt_active = false
        _reconnect_attempt = 0
        reconnect_succeeded.emit()
        return
    connected.emit()

func _on_steam_lobby_failed(reason: String) -> void:
    _trace("steam failed: %s" % reason)
    if is_reconnecting and _reconnect_token != 0:
        _attempt_steam_reconnect(_reconnect_token)
        return
    steam_failed.emit(reason)

func _on_steam_room_list(rooms: Array) -> void:
    steam_rooms_ready.emit(rooms)

func _on_steam_join_requested(lobby_id: int) -> void:
    # 好友在 Steam 覆盖层里接受邀请时触发；客户端自动加入同一房间。
    join_steam_lobby(lobby_id)

func _connect_multiplayer_signals() -> void:
    if not multiplayer.peer_connected.is_connected(_on_peer_connected):
        multiplayer.peer_connected.connect(_on_peer_connected)
    if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
        multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
        multiplayer.connected_to_server.connect(_on_connected_to_server)
    if not multiplayer.connection_failed.is_connected(_on_connection_failed):
        multiplayer.connection_failed.connect(_on_connection_failed)
    if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
        multiplayer.server_disconnected.connect(_on_server_disconnected)

func _trace(message: String) -> void:
    if OS.get_environment("KAPIAO_NET_TRACE") == "1":
        print("NET_TRACE %s" % message)

func is_network_active() -> bool:
    var peer := multiplayer.multiplayer_peer
    if peer == null:
        return false
    return not (peer is OfflineMultiplayerPeer)

## 房主 peer id。ENet 固定是 1，SteamMultiplayerPeer 是房主的 SteamID。
func host_peer_id() -> int:
    if transport_mode == "steam":
        if multiplayer.is_server():
            return multiplayer.get_unique_id()
        if ClassDB.class_exists("SteamMultiplayerPeer") \
                and multiplayer.multiplayer_peer is SteamMultiplayerPeer:
            var peer := multiplayer.multiplayer_peer as SteamMultiplayerPeer
            var owner_steam_id := steam_lobby_owner()
            if owner_steam_id != 0:
                return peer.get_peer_id_for_steam_id(owner_steam_id)
        return 1
    return 1

func steam_lobby_owner() -> int:
    if steam_lobby_id == 0 or steam == null:
        return 0
    return int(Steam.getLobbyOwner(steam_lobby_id))

func host_game(port: int = DEFAULT_PORT) -> Error:
    _reset_player_list_sync_state()
    _host_left_intentionally = false
    local_room_rejected = false
    _overflow_peers.clear()
    last_handoff_snapshot.clear()
    _handoff_broadcast_elapsed = 0.0
    transport_mode = "enet"
    steam_lobby_id = 0
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(port, MAX_PLAYERS)
    if error != OK:
        return error
    multiplayer.multiplayer_peer = peer
    is_host = true
    battle_ready_peers.clear()
    BattleAuthority.setup_host()
    _register_player(multiplayer.get_unique_id())
    if not multiplayer.peer_connected.is_connected(_on_peer_connected):
        multiplayer.peer_connected.connect(_on_peer_connected)
    if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
        multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    _trace("host port=%d" % port)
    connected.emit()
    if transport != null:
        transport.open_room(port)
    if discovery != null:
        discovery.start_hosting("乱世烽火 · 房主房间", port)
    return OK

func join_game(address: String = "127.0.0.1", port: int = DEFAULT_PORT) -> Error:
    _reset_player_list_sync_state()
    _host_left_intentionally = false
    local_room_rejected = false
    _overflow_peers.clear()
    last_handoff_snapshot.clear()
    _handoff_broadcast_elapsed = 0.0
    transport_mode = "enet"
    steam_lobby_id = 0
    last_server_address = address
    last_server_port = port
    _cancel_reconnect()
    if local_session_id == "":
        local_session_id = "%d-%d" % [Time.get_ticks_usec(), randi()]
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_client(address, port)
    if error != OK:
        return error
    multiplayer.multiplayer_peer = peer
    is_host = false
    battle_ready_peers.clear()
    BattleAuthority.setup_client()
    if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
        multiplayer.connected_to_server.connect(_on_connected_to_server)
    if not multiplayer.connection_failed.is_connected(_on_connection_failed):
        multiplayer.connection_failed.connect(_on_connection_failed)
    if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
        multiplayer.server_disconnected.connect(_on_server_disconnected)
    _trace("join address=%s port=%d" % [address, port])
    return OK


## 允许玩家直接粘贴 "100.117.80.123:24565" 或纯 IP，端口缺省用默认端口。
func join_game_address(raw: String) -> Error:
    var parsed := parse_join_address(raw)
    return join_game(str(parsed.get("address", "127.0.0.1")), int(parsed.get("port", DEFAULT_PORT)))


## 把 "ip:port" / "ip" / 空串统一解析成 {address, port}。
static func parse_join_address(raw: String) -> Dictionary:
    var address := raw.strip_edges()
    var port := DEFAULT_PORT
    # 有些路由器/工具会把 IPv4 显示成十进制整数（107.20.35.65 等价于
    # 1796481857）。玩家直接粘贴这种数时也认，省得来回换算。
    if address.is_valid_int() and not address.contains(":") and address.length() <= 10:
        var packed := int(address)
        if packed > 0 and packed <= 4294967295:
            address = "%d.%d.%d.%d" % [
                (packed >> 24) & 255, (packed >> 16) & 255,
                (packed >> 8) & 255, packed & 255,
            ]
    # [2409:xxxx::1]:24565 这种 IPv6 写法必须先把方括号剥掉，
    # 否则按冒号切分会把地址切碎。
    if address.begins_with("["):
        var close := address.find("]")
        if close > 0:
            var host := address.substr(1, close - 1)
            var rest := address.substr(close + 1)
            if rest.begins_with(":") and rest.substr(1).is_valid_int():
                port = int(rest.substr(1))
            return {"address": host, "port": port}
    if address.contains(":"):
        # 裸 IPv6（未加方括号）至少有两个冒号，不能当成 host:port 切。
        var colons := address.count(":")
        var pieces := address.rsplit(":", true, 1)
        if colons == 1 and pieces.size() == 2 and pieces[1].is_valid_int():
            port = int(pieces[1])
            address = pieces[0]
    if address.is_empty():
        address = "127.0.0.1"
    return {"address": address, "port": port}


## 把 ENet 的错误码翻成玩家看得懂的一句话。
static func describe_join_error(code: int) -> String:
    match code:
        19:
            return "地址解析失败：请确认复制的是完整 IP 或 [IPv6]:端口"
        20:
            return "连不上：对方没建房、地址/端口不对，或防火墙挡住了"
        21:
            return "连接被断开：网络不稳定或对方关闭了房间"
        22:
            return "本地端口被占用：关掉多余的游戏进程再试"
        _:
            return "加入失败（错误码 %d）" % code


## 客户端开始在同一局域网里找房间。
func scan_lan_rooms() -> void:
    if discovery == null:
        return
    discovery.start_scan()


func stop_lan_scan() -> void:
    if discovery != null and not discovery.is_hosting():
        discovery.stop()

func leave_game() -> void:
    _trace("leave_game")
    _cancel_reconnect()
    if steam != null and steam_lobby_id != 0:
        steam.leave_lobby()
    if transport != null:
        transport.close_room()
    if discovery != null:
        discovery.stop()
    if is_host and is_network_active() and multiplayer.is_server():
        if not multiplayer.get_peers().is_empty():
            broadcast_handoff_snapshot(SESSION_HANDOFF_SCRIPT.build_host_snapshot())
            SESSION_HANDOFF_SCRIPT.persist_on_host_left()
            _notify_host_leaving.rpc()
            await get_tree().create_timer(0.25).timeout
        else:
            SESSION_HANDOFF_SCRIPT.persist_on_host_left()
    _reset_to_offline_peer()
    is_host = false
    connected_players.clear()
    battle_ready_peers.clear()
    peer_sessions.clear()
    _overflow_peers.clear()
    BattleAuthority.setup_auto()

@rpc("authority", "call_remote", "reliable")
func _notify_host_leaving() -> void:
    _trace("host_left")
    _host_left_intentionally = true
    _cancel_reconnect()
    SESSION_HANDOFF_SCRIPT.persist_on_host_left()
    _reset_to_offline_peer()
    is_host = false
    connected_players.clear()
    battle_ready_peers.clear()
    peer_sessions.clear()
    _overflow_peers.clear()
    BattleAuthority.setup_auto()
    host_left.emit()

func _reset_to_offline_peer() -> void:
    _reset_player_list_sync_state()
    var peer := multiplayer.multiplayer_peer
    if peer != null and not (peer is OfflineMultiplayerPeer):
        peer.close()
    multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
    transport_mode = "enet"
    steam_lobby_id = 0

func _reset_player_list_sync_state() -> void:
    _player_list_revision = 0
    _player_list_sync_elapsed = 0.0

func notify_battle_ready() -> void:
    if not is_network_active():
        return
    if multiplayer.is_server():
        _register_battle_ready(multiplayer.get_unique_id())
    elif multiplayer.get_unique_id() != host_peer_id() and _is_peer_connected():
        _trace("notify_battle_ready peer=%d" % multiplayer.get_unique_id())
        _server_battle_ready.rpc_id(host_peer_id())

func notify_battle_leave() -> void:
    if not is_network_active():
        return
    if multiplayer.is_server():
        _reset_battle_ready()
    elif _is_peer_connected():
        _server_battle_leave.rpc_id(host_peer_id())

func _is_peer_connected() -> bool:
    if not is_network_active():
        return false
    return multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func is_connection_ready() -> bool:
    return _is_peer_connected()

@rpc("any_peer", "call_remote", "reliable")
func _server_battle_ready() -> void:
    if not multiplayer.is_server():
        return
    _register_battle_ready(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable")
func _server_battle_leave() -> void:
    if not multiplayer.is_server():
        return
    battle_ready_peers.erase(multiplayer.get_remote_sender_id())

func _register_battle_ready(peer_id: int) -> void:
    if battle_ready_peers.has(peer_id):
        return
    _trace("battle_ready peer=%d" % peer_id)
    battle_ready_peers.append(peer_id)
    battle_ready.emit(peer_id)

func are_all_clients_ready() -> bool:
    if not is_network_active() or not multiplayer.is_server():
        return true
    var missing: Array[int] = []
    for peer_id in connected_players:
        if peer_id != host_peer_id() and not battle_ready_peers.has(peer_id):
            missing.append(peer_id)
    if missing.is_empty():
        return true
    var elapsed_msec := Time.get_ticks_msec() - _battle_ready_started_msec
    if _battle_ready_started_msec > 0 and elapsed_msec >= int(BATTLE_READY_GRACE_SECONDS * 1000.0):
        for peer_id in missing:
            _register_battle_ready(peer_id)
        if not _battle_ready_timeout_warned:
            _battle_ready_timeout_warned = true
            battle_ready_timed_out = true
            push_warning("Battle ready timeout; continuing with peers: %s" % str(missing))
            battle_ready_timeout.emit(missing)
        return true
    return false

func is_peer_battle_ready(peer_id: int) -> bool:
    if not is_network_active() or not multiplayer.is_server():
        return true
    return peer_id == host_peer_id() or battle_ready_peers.has(peer_id)

func broadcast_to_ready(node: Node, method: String, args: Array = [], include_local: bool = false) -> void:
    if not is_network_active() or not multiplayer.is_server():
        return
    var live_peers := multiplayer.get_peers()
    if include_local:
        node.callv(method, args)
    for peer_id in connected_players:
        if peer_id == host_peer_id() or not battle_ready_peers.has(peer_id):
            continue
        if not live_peers.has(peer_id):
            continue
        node.callv("rpc_id", [peer_id, method] + args)

func _reset_battle_ready() -> void:
    battle_ready_peers.clear()
    if is_network_active() and multiplayer.is_server():
        battle_ready_peers.append(multiplayer.get_unique_id())
    _battle_ready_started_msec = Time.get_ticks_msec()
    _battle_ready_timeout_warned = false
    battle_ready_timed_out = false

func _register_player(peer_id: int) -> void:
    if connected_players.has(peer_id):
        return
    if connected_players.size() >= MAX_PLAYERS:
        _trace("register_rejected_full peer=%d" % peer_id)
        return
    connected_players.append(peer_id)
    player_registered.emit(peer_id)

func _on_peer_connected(peer_id: int) -> void:
    _trace("peer_connected peer=%d server=%s self=%d before=%s" % [
        peer_id, str(multiplayer.is_server()), multiplayer.get_unique_id(),
        str(connected_players),
    ])
    battle_ready_peers.erase(peer_id)
    if connected_players.size() >= MAX_PLAYERS:
        _wait_for_reconnect_or_reject(peer_id)
        return
    _register_player(peer_id)
    _broadcast_player_list()

func _on_peer_disconnected(peer_id: int) -> void:
    _trace("peer_disconnected peer=%d server=%s self=%d before=%s" % [
        peer_id, str(multiplayer.is_server()), multiplayer.get_unique_id(),
        str(connected_players),
    ])
    _overflow_peers.erase(peer_id)
    var was_registered := connected_players.has(peer_id)
    var session_id := str(peer_sessions.get(peer_id, ""))
    if session_id != "":
        _last_peer_for_session[session_id] = peer_id
    peer_sessions.erase(peer_id)
    battle_ready_peers.erase(peer_id)
    if not was_registered:
        return
    connected_players.erase(peer_id)
    player_removed.emit(peer_id)
    _trace("peer_disconnected applied peer=%d after=%s" % [peer_id, str(connected_players)])
    _broadcast_player_list()

func _wait_for_reconnect_or_reject(peer_id: int) -> void:
    _overflow_peers[peer_id] = true
    await get_tree().create_timer(1.25).timeout
    if not _overflow_peers.has(peer_id):
        return
    _overflow_peers.erase(peer_id)
    _reject_peer(peer_id)

func _reject_peer(peer_id: int, reason: String = "room_full") -> void:
    _trace("reject_peer peer=%d reason=%s" % [peer_id, reason])
    peer_rejected.emit(peer_id, reason)
    _reject_room_full.rpc_id(peer_id, reason)
    await get_tree().create_timer(0.3).timeout
    if not is_network_active() or not multiplayer.is_server():
        return
    if multiplayer.get_peers().has(peer_id):
        multiplayer.multiplayer_peer.disconnect_peer(peer_id)

@rpc("authority", "call_remote", "reliable")
func _reject_room_full(reason: String) -> void:
    _trace("room_rejected reason=%s" % reason)
    local_room_rejected = true
    auto_reconnect_enabled = false
    room_full.emit()

func _on_connected_to_server() -> void:
    _trace("connected_to_server reconnecting=%s" % str(is_reconnecting))
    if is_reconnecting:
        _finish_reconnect_success()
        return
    _register_player(host_peer_id())
    _register_player(multiplayer.get_unique_id())
    _send_session_registration()
    connected.emit()
    if _is_peer_connected():
        _request_player_list.rpc_id(host_peer_id())

func get_player_seat(peer_id: int) -> int:
    var ordered := connected_players.duplicate()
    ordered.sort()
    return ordered.find(peer_id)

func get_seat_count() -> int:
    return connected_players.size()

func _send_session_registration() -> void:
    _register_session.rpc_id(host_peer_id(), local_session_id)
    await get_tree().create_timer(1.0).timeout
    if not is_network_active() or multiplayer.is_server():
        return
    if _is_peer_connected():
        _register_session.rpc_id(host_peer_id(), local_session_id)

func _on_connection_failed() -> void:
    _trace("connection_failed reconnecting=%s" % str(is_reconnecting))
    if _is_peer_connected():
        _trace("connection_failed stale signal ignored")
        return
    if is_reconnecting:
        if not _reconnect_attempt_active:
            return
        _reconnect_attempt_active = false
        if multiplayer.multiplayer_peer != null:
            multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = null
        _attempt_reconnect(_reconnect_token)
        return
    connection_failed.emit()
    _close_peer_only()
    if auto_reconnect_enabled and not is_host \
            and (transport_mode == "steam" and steam_lobby_id != 0 or last_server_address != ""):
        _start_auto_reconnect()

func _on_server_disconnected() -> void:
    _trace("server_disconnected reconnecting=%s" % str(is_reconnecting))
    if _is_peer_connected():
        _trace("server_disconnected stale signal ignored")
        return
    if _host_left_intentionally:
        _host_left_intentionally = false
        _trace("server_disconnected after host_left ignored")
        return
    if _was_peer_closed_locally:
        _was_peer_closed_locally = false
        _trace("server_disconnected local close ignored")
        return
    if local_room_rejected:
        _trace("server_disconnected after room_rejected")
        connected_players.clear()
        battle_ready_peers.clear()
        _close_peer_only()
        return
    if is_reconnecting:
        return
    connected_players.clear()
    disconnected_from_host.emit()
    connection_failed.emit()
    _close_peer_only()
    if auto_reconnect_enabled and not is_host \
            and (transport_mode == "steam" and steam_lobby_id != 0 or last_server_address != ""):
        _start_auto_reconnect()

func _close_peer_only() -> void:
    _trace("close_peer_only")
    _was_peer_closed_locally = true
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    connected_players.clear()
    battle_ready_peers.clear()
    _overflow_peers.clear()

func _cancel_reconnect() -> void:
    _reconnect_token += 1
    is_reconnecting = false
    _reconnect_attempt = 0
    _reconnect_attempt_active = false

func _start_auto_reconnect() -> void:
    if is_reconnecting:
        return
    is_reconnecting = true
    _reconnect_attempt = 0
    _reconnect_attempt_active = false
    _reconnect_token += 1
    _trace("start_auto_reconnect token=%d" % _reconnect_token)
    _attempt_reconnect(_reconnect_token)

func _attempt_reconnect(token: int) -> void:
    if token != _reconnect_token or _reconnect_attempt_active:
        return
    while token == _reconnect_token and _reconnect_attempt < RECONNECT_MAX_ATTEMPTS:
        _reconnect_attempt += 1
        _trace("reconnect_attempt %d/%d" % [_reconnect_attempt, RECONNECT_MAX_ATTEMPTS])
        reconnecting.emit(_reconnect_attempt, RECONNECT_MAX_ATTEMPTS)
        await get_tree().create_timer(RECONNECT_DELAY_SECONDS).timeout
        if token != _reconnect_token:
            return
        if not is_inside_tree():
            return
        if transport_mode == "steam":
            if steam_lobby_id == 0 or steam == null:
                break
            _reconnect_attempt_active = true
            steam.join_lobby(steam_lobby_id)
            return
        var peer := ENetMultiplayerPeer.new()
        var error := peer.create_client(last_server_address, last_server_port)
        if error != OK:
            continue
        _reconnect_attempt_active = true
        multiplayer.multiplayer_peer = peer
        is_host = false
        BattleAuthority.setup_client()
        _wait_reconnect_result(token)
        return
    if token == _reconnect_token:
        is_reconnecting = false
        _reconnect_attempt_active = false
        _trace("reconnect_exhausted")
        SESSION_HANDOFF_SCRIPT.persist_on_host_left()
        reconnect_failed.emit()

## Steam 重连：joinLobby 回调失败后继续下一次尝试，成功后由 _on_steam_lobby_joined 收尾。
func _attempt_steam_reconnect(token: int) -> void:
    if token != _reconnect_token:
        return
    _reconnect_attempt_active = false
    if _reconnect_attempt >= RECONNECT_MAX_ATTEMPTS:
        is_reconnecting = false
        _trace("steam reconnect_exhausted")
        SESSION_HANDOFF_SCRIPT.persist_on_host_left()
        reconnect_failed.emit()
        return
    _attempt_reconnect(token)

func _wait_reconnect_result(token: int) -> void:
    var waited := 0.0
    while waited < 6.0 and token == _reconnect_token and _reconnect_attempt_active:
        if _is_peer_connected():
            return
        await get_tree().create_timer(0.1).timeout
        waited += 0.1
    if token == _reconnect_token and _reconnect_attempt_active:
        _reconnect_attempt_active = false
        if multiplayer.multiplayer_peer != null:
            multiplayer.multiplayer_peer.close()
        multiplayer.multiplayer_peer = null
        _attempt_reconnect(token)

func _finish_reconnect_success() -> void:
    if not is_reconnecting:
        return
    is_reconnecting = false
    _reconnect_attempt_active = false
    _reconnect_attempt = 0
    _trace("reconnect_succeeded peer=%d" % multiplayer.get_unique_id())
    _register_player(host_peer_id())
    _register_player(multiplayer.get_unique_id())
    _send_session_registration()
    connected.emit()
    _request_player_list.rpc_id(host_peer_id())
    reconnect_succeeded.emit()

func start_game(scene_path: String) -> void:
    if multiplayer.is_server():
        _sync_run_seed.rpc(GameState.run_seed, GameState.cycle_count)
    _start_game.rpc(scene_path)

func sync_run_seed(seed_value: int, cycle_count: int) -> void:
    if not is_network_active():
        GameState.run_seed = seed_value
        GameState.cycle_count = cycle_count
        return
    if multiplayer.is_server():
        _sync_run_seed.rpc(seed_value, cycle_count)

@rpc("authority", "call_local", "reliable")
func _sync_run_seed(seed_value: int, cycle_count: int) -> void:
    GameState.run_seed = seed_value
    GameState.cycle_count = cycle_count
    run_seed_synced.emit(seed_value, cycle_count)

func request_return_to_map() -> void:
    if not is_network_active():
        return_to_map_requested.emit()
        return
    if multiplayer.is_server():
        _return_to_map()
        _return_to_map.rpc()
    else:
        _server_return_to_map.rpc_id(host_peer_id())

func request_restart() -> void:
    if not is_network_active():
        return
    if multiplayer.is_server():
        _restart_battle.rpc()
    else:
        _server_restart_battle.rpc_id(host_peer_id())

func broadcast_level_selection(config: Dictionary) -> void:
    if not is_network_active() or not multiplayer.is_server():
        return
    GameState.run_seed = int(config.get("run_seed", GameState.run_seed))
    GameState.cycle_count = int(config.get("cycle_count", GameState.cycle_count))
    GameState.selected_chapter = str(config.get("chapter_id", GameState.selected_chapter))
    _sync_level_selection.rpc(config)

@rpc("authority", "call_remote", "reliable")
func _sync_level_selection(config: Dictionary) -> void:
    GameState.run_seed = int(config.get("run_seed", GameState.run_seed))
    GameState.cycle_count = int(config.get("cycle_count", GameState.cycle_count))
    GameState.selected_chapter = str(config.get("chapter_id", GameState.selected_chapter))
    level_selected.emit(config)

func broadcast_chapter_selection(chapter_id: String) -> void:
    if not is_network_active() or not multiplayer.is_server():
        return
    GameState.selected_chapter = chapter_id
    _sync_chapter_selection.rpc(chapter_id)
    chapter_selected.emit(chapter_id)

@rpc("authority", "call_remote", "reliable")
func _sync_chapter_selection(chapter_id: String) -> void:
    GameState.selected_chapter = chapter_id
    chapter_selected.emit(chapter_id)

func sync_chapter_progress(chapter_id: String, layer: int) -> void:
    if not is_network_active() or not multiplayer.is_server():
        return
    Progression.chapter_layer_progress[chapter_id] = layer
    _sync_chapter_progress.rpc(chapter_id, layer)
    chapter_progress_synced.emit(chapter_id, layer)

@rpc("authority", "call_remote", "reliable")
func _sync_chapter_progress(chapter_id: String, layer: int) -> void:
    Progression.chapter_layer_progress[chapter_id] = layer
    chapter_progress_synced.emit(chapter_id, layer)

@rpc("any_peer", "call_remote", "reliable")
func _server_restart_battle() -> void:
    if not multiplayer.is_server():
        return
    _restart_battle.rpc()

@rpc("authority", "call_local", "reliable")
func _restart_battle() -> void:
    _reset_battle_ready()
    restart_requested.emit()

@rpc("any_peer", "call_remote", "reliable")
func _server_return_to_map() -> void:
    if not multiplayer.is_server():
        return
    _return_to_map()
    _return_to_map.rpc()

@rpc("authority", "call_remote", "reliable")
func _return_to_map() -> void:
    return_to_map_requested.emit()

func _broadcast_player_list() -> void:
    if not multiplayer.is_server() or not is_network_active():
        return
    _player_list_revision += 1
    _trace("broadcast_player_list list=%s peers=%s" % [
        str(connected_players), str(multiplayer.get_peers()),
    ])
    _sync_player_list.rpc(connected_players, _player_list_revision)

@rpc("authority", "call_remote", "reliable")
func _sync_player_list(players: Array, revision: int = 0) -> void:
    if revision != 0 and revision < _player_list_revision:
        _trace("sync_player_list ignored stale revision=%d current=%d" % [
            revision, _player_list_revision,
        ])
        return
    if revision != 0:
        _player_list_revision = revision
    var previous := connected_players.duplicate()
    _trace("sync_player_list server=%s self=%d prev=%s new=%s" % [
        str(multiplayer.is_server()), multiplayer.get_unique_id(),
        str(previous), str(players),
    ])
    connected_players.clear()
    for peer_id in players:
        connected_players.append(int(peer_id))
    for peer_id in connected_players:
        if not previous.has(peer_id):
            player_registered.emit(peer_id)
    for peer_id in previous:
        if not connected_players.has(peer_id):
            player_removed.emit(peer_id)

@rpc("any_peer", "call_remote", "reliable")
func _request_player_list() -> void:
    if not multiplayer.is_server():
        return
    _sync_player_list.rpc_id(
        multiplayer.get_remote_sender_id(), connected_players, _player_list_revision
    )

@rpc("authority", "call_local", "reliable")
func _start_game(scene_path: String) -> void:
    _trace("start_game scene=%s" % scene_path)
    _reset_battle_ready()
    game_started.emit(scene_path)
    if multiplayer.is_server():
        _request_ready_after_scene_load()

func _request_ready_after_scene_load() -> void:
    await get_tree().create_timer(0.75).timeout
    if not is_network_active() or not multiplayer.is_server():
        return
    _request_battle_ready.rpc()
    await get_tree().create_timer(2.0).timeout
    if is_network_active() and multiplayer.is_server():
        _request_battle_ready.rpc()

@rpc("authority", "call_remote", "reliable")
func _request_battle_ready() -> void:
    _trace("battle_ready_requested")
    battle_ready_requested.emit()

@rpc("any_peer", "call_remote", "reliable")
func _register_session(session_id: String) -> void:
    if not multiplayer.is_server() or session_id == "":
        return
    var peer_id := multiplayer.get_remote_sender_id()
    var session_peer := _find_connected_peer_for_session(session_id)
    var previous_peer := int(_last_peer_for_session.get(session_id, 0))
    if previous_peer <= 0:
        previous_peer = session_peer
    if _overflow_peers.has(peer_id):
        if previous_peer <= 0 or previous_peer == peer_id:
            return
        _overflow_peers.erase(peer_id)
        if connected_players.has(previous_peer):
            connected_players.erase(previous_peer)
            peer_sessions.erase(previous_peer)
            player_removed.emit(previous_peer)
        peer_sessions[peer_id] = session_id
        _last_peer_for_session[session_id] = peer_id
        _register_player(peer_id)
        _broadcast_player_list()
        _trace("session_reconnected old=%d new=%d" % [previous_peer, peer_id])
        session_reconnected.emit(previous_peer, peer_id)
        return
    if previous_peer == peer_id:
        peer_sessions[peer_id] = session_id
        return
    peer_sessions[peer_id] = session_id
    _last_peer_for_session[session_id] = peer_id
    if previous_peer > 0 and previous_peer != peer_id:
        _trace("session_reconnected old=%d new=%d" % [previous_peer, peer_id])
        session_reconnected.emit(previous_peer, peer_id)

func get_session_for_peer(peer_id: int) -> String:
    return str(peer_sessions.get(peer_id, ""))

func _find_connected_peer_for_session(session_id: String) -> int:
    for peer_id in connected_players:
        if str(peer_sessions.get(peer_id, "")) == session_id:
            return int(peer_id)
    return 0

func has_pending_session(session_id: String) -> bool:
    return session_id != "" and int(_last_peer_for_session.get(session_id, 0)) > 0

func consume_pending_session(session_id: String) -> int:
    if session_id == "":
        return 0
    var previous_peer := int(_last_peer_for_session.get(session_id, 0))
    _last_peer_for_session.erase(session_id)
    return previous_peer
