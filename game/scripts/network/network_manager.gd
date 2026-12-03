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

const DEFAULT_PORT := 24565
const MAX_PLAYERS := 4

var is_host: bool = false
var connected_players: Array[int] = []
var battle_ready_peers: Array[int] = []

func is_network_active() -> bool:
    return multiplayer.multiplayer_peer != null

func host_game(port: int = DEFAULT_PORT) -> Error:
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(port, MAX_PLAYERS)
    if error != OK:
        return error
    multiplayer.multiplayer_peer = peer
    is_host = true
    battle_ready_peers.clear()
    BattleAuthority.setup_host()
    _register_player(1)
    if not multiplayer.peer_connected.is_connected(_on_peer_connected):
        multiplayer.peer_connected.connect(_on_peer_connected)
    if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
        multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    connected.emit()
    return OK

func join_game(address: String = "127.0.0.1", port: int = DEFAULT_PORT) -> Error:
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
    return OK

func leave_game() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    is_host = false
    connected_players.clear()
    battle_ready_peers.clear()
    BattleAuthority.setup_auto()

func notify_battle_ready() -> void:
    if not is_network_active():
        return
    if multiplayer.is_server():
        _register_battle_ready(multiplayer.get_unique_id())
    elif multiplayer.get_unique_id() != 1 and _is_peer_connected():
        _server_battle_ready.rpc_id(1)

func _is_peer_connected() -> bool:
    if multiplayer.multiplayer_peer == null:
        return false
    return multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

@rpc("any_peer", "call_remote", "reliable")
func _server_battle_ready() -> void:
    if not multiplayer.is_server():
        return
    _register_battle_ready(multiplayer.get_remote_sender_id())

func _register_battle_ready(peer_id: int) -> void:
    if battle_ready_peers.has(peer_id):
        return
    battle_ready_peers.append(peer_id)
    battle_ready.emit(peer_id)

func are_all_clients_ready() -> bool:
    if not is_network_active() or not multiplayer.is_server():
        return true
    for peer_id in connected_players:
        if peer_id != 1 and not battle_ready_peers.has(peer_id):
            return false
    return true

func is_peer_battle_ready(peer_id: int) -> bool:
    if not is_network_active() or not multiplayer.is_server():
        return true
    return peer_id == 1 or battle_ready_peers.has(peer_id)

func broadcast_to_ready(node: Node, method: String, args: Array = [], include_local: bool = false) -> void:
    if not is_network_active() or not multiplayer.is_server():
        return
    if include_local:
        node.callv(method, args)
    for peer_id in connected_players:
        if peer_id == 1 or not battle_ready_peers.has(peer_id):
            continue
        node.callv("rpc_id", [peer_id, method] + args)

func _reset_battle_ready() -> void:
    battle_ready_peers.clear()
    if is_network_active() and multiplayer.is_server():
        battle_ready_peers.append(1)

func _register_player(peer_id: int) -> void:
    if not connected_players.has(peer_id):
        connected_players.append(peer_id)
    player_registered.emit(peer_id)

func _on_peer_connected(peer_id: int) -> void:
    battle_ready_peers.erase(peer_id)
    _register_player(peer_id)
    _broadcast_player_list()

func _on_peer_disconnected(peer_id: int) -> void:
    battle_ready_peers.erase(peer_id)
    connected_players.erase(peer_id)
    player_removed.emit(peer_id)
    _broadcast_player_list()

func _on_connected_to_server() -> void:
    _register_player(1)
    _register_player(multiplayer.get_unique_id())
    connected.emit()
    _request_player_list.rpc_id(1)

func _on_connection_failed() -> void:
    connection_failed.emit()
    leave_game()

func _on_server_disconnected() -> void:
    connected_players.clear()
    disconnected_from_host.emit()
    connection_failed.emit()
    leave_game()

func start_game(scene_path: String) -> void:
    _start_game.rpc(scene_path)

func request_return_to_map() -> void:
    if multiplayer.multiplayer_peer == null:
        return
    if multiplayer.is_server():
        _return_to_map.rpc()
    else:
        _server_return_to_map.rpc_id(1)

func request_restart() -> void:
    if multiplayer.multiplayer_peer == null:
        return
    if multiplayer.is_server():
        _restart_battle.rpc()
    else:
        _server_restart_battle.rpc_id(1)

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
    _return_to_map.rpc()

@rpc("authority", "call_local", "reliable")
func _return_to_map() -> void:
    return_to_map_requested.emit()

func _broadcast_player_list() -> void:
    if not multiplayer.is_server() or not is_network_active():
        return
    _sync_player_list.rpc(connected_players)

@rpc("authority", "call_remote", "reliable")
func _sync_player_list(players: Array) -> void:
    var previous := connected_players.duplicate()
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
    _sync_player_list.rpc_id(multiplayer.get_remote_sender_id(), connected_players)

@rpc("authority", "call_local", "reliable")
func _start_game(scene_path: String) -> void:
    _reset_battle_ready()
    game_started.emit(scene_path)
