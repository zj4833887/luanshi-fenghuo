extends Node

const LOBBY_SCENE := preload("res://game/scenes/network/network_lobby.tscn")
const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")
const CAMPAIGN_PATH := "res://game/scenes/menus/campaign_map.tscn"
const BATTLE_PATH := "res://game/scenes/environment/test_plain.tscn"
const DEFAULT_PORT := 24935
const HOLD_AFTER_BATTLE_SECONDS := 10.0

var checks: Array[String] = []
var tree: SceneTree
var port: int = DEFAULT_PORT
var room_full_received: bool = false
var _local_players: Array[Node] = []
var _peer_reject_count: int = 0

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    port = int(OS.get_environment("LUANSHI_NET_PORT")) if OS.get_environment("LUANSHI_NET_PORT") != "" else DEFAULT_PORT
    var role := OS.get_environment("LUANSHI_NET_ROLE")
    var client_index := int(OS.get_environment("LUANSHI_NET_CLIENT_INDEX"))
    if role == "":
        role = _role_from_args()
    if role == "":
        await _run_local_four_players()
    elif role == "host":
        await _run_host()
    elif client_index >= 4:
        await _run_overflow_client()
    else:
        await _run_client(client_index)
        if role == "client":
            await tree.create_timer(HOLD_AFTER_BATTLE_SECONDS).timeout
    _finish()

func _role_from_args() -> String:
    for argument in OS.get_cmdline_user_args():
        if argument.begins_with("--role="):
            return argument.trim_prefix("--role=")
    return ""

func _run_local_four_players() -> void:
    BattleAuthority.setup_host()
    NetworkManager.connected_players.clear()
    for peer_id in [1, 2, 3, 4]:
        NetworkManager.connected_players.append(int(peer_id))
    _check("offline_four_registered", NetworkManager.connected_players.size() == 4)
    _check("offline_seats_unique", _seat_set() == [0, 1, 2, 3])

    NetworkManager.connected_players.clear()
    for peer_id in [1, 3, 4, 5]:
        NetworkManager.connected_players.append(int(peer_id))
    _check("offline_reconnect_seats_unique", _seat_set() == [0, 1, 2, 3])

    NetworkManager.connected_players.clear()
    for peer_id in [1, 2, 3, 4]:
        NetworkManager.connected_players.append(int(peer_id))
    var positions := [Vector2(500, 600), Vector2(540, 600), Vector2(580, 600), Vector2(620, 600)]
    for index in 4:
        var owner_id := index + 1
        _local_players.append(_spawn_local_player(owner_id, positions[index], owner_id == 3))
    await tree.process_frame
    await tree.physics_frame
    _check("offline_four_player_nodes", _player_ids().size() == 4)
    _check("offline_owner_ids_unique", _player_ids() == [1, 2, 3, 4])
    _check("offline_spawn_positions_unique", _unique_positions(_local_players, 1.0))

    var downed: Node = _local_players[1]
    var reviver: Node = _local_players[2]
    BattleAuthority.request_player_damage(2, 999999, downed.global_position)
    _check("four_p_downed", bool(downed.get("is_downed")))
    BattleAuthority.request_revive(3, 2, true)
    _check("four_p_reviver_id", int(downed.get("reviver_owner_id")) == 3)
    var progressed := await _wait_until(func() -> bool:
        return float(downed.get("revive_progress")) > 0.1
    , 2.0)
    _check("four_p_revive_progress", progressed)
    var revived := await _wait_until(func() -> bool:
        return not bool(downed.get("is_downed"))
    , 5.0)
    _check("four_p_revived", revived)
    _check("four_p_revive_health", int(downed.get("current_health")) == int(
        float(downed.get("maximum_health")) * float(downed.get("revive_health_ratio"))
    ))
    _check("four_p_reviver_alive", int(reviver.get("current_health")) > 0)
    for player_node in _local_players:
        if is_instance_valid(player_node):
            player_node.queue_free()
    _local_players.clear()
    NetworkManager.connected_players.clear()

func _run_host() -> void:
    NetworkManager.auto_reconnect_enabled = false
    NetworkManager.peer_rejected.connect(_on_peer_rejected)
    var error := NetworkManager.host_game(port)
    _check("host_started", error == OK)
    if error != OK:
        return
    _open_lobby()
    var four_ready := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 40.0)
    _check("host_four_registered", NetworkManager.connected_players.size() == 4)
    _check("host_four_seats_unique", _seat_set() == [0, 1, 2, 3])
    _check("host_lobby_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("host_lobby_owner_ids_unique", _player_ids().size() == 4)
    _check("host_lobby_spawn_positions_unique", _unique_positions(
        get_tree().get_nodes_in_group("players"), 1.0
    ))
    if not four_ready:
        return

    NetworkManager.start_game(CAMPAIGN_PATH)
    var map_ready := await _wait_until(func() -> bool:
        return _current_scene_path() == CAMPAIGN_PATH
    , 20.0)
    _check("host_campaign_map", map_ready)
    if not map_ready:
        return
    var level_button := _first_level_button()
    _check("host_level_button", level_button != null)
    if level_button == null:
        return
    level_button.pressed.emit()

    var battle_ready := await _wait_until(func() -> bool:
        return _current_scene_path() == BATTLE_PATH \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 45.0)
    _check("host_battle_started", _current_scene_path() == BATTLE_PATH)
    _check("host_battle_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("host_battle_owner_ids_unique", _player_ids().size() == 4)
    _check("host_battle_spawn_positions_unique", _unique_positions(
        get_tree().get_nodes_in_group("players"), 1.0
    ))
    var controller: Node = tree.current_scene
    var local_player: Node = controller.get("player") if controller != null else null
    _check("host_has_local_player", local_player != null and bool(local_player.get("is_local_player")))
    _check("host_authority", BattleAuthority.is_authority)
    var host_hud_bound := await _wait_until(func() -> bool:
        return _hud_owner() == multiplayer.get_unique_id()
    , 5.0)
    _check("host_hud_local_data", host_hud_bound)
    var overflow_rejected := await _wait_until(func() -> bool:
        return _peer_reject_count > 0
    , 25.0)
    _check("host_fifth_rejected", overflow_rejected)
    if not battle_ready:
        return

func _run_client(client_index: int) -> void:
    NetworkManager.auto_reconnect_enabled = false
    var error := NetworkManager.join_game("127.0.0.1", port)
    _check("client_join_started", error == OK)
    if error != OK:
        return
    _open_lobby()
    var four_ready := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 45.0)
    _check("client_four_registered", NetworkManager.connected_players.size() == 4)
    _check("client_four_seats_unique", _seat_set() == [0, 1, 2, 3])
    _check("client_lobby_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("client_lobby_owner_ids_unique", _player_ids().size() == 4)
    _check("client_lobby_spawn_positions_unique", _unique_positions(
        get_tree().get_nodes_in_group("players"), 1.0
    ))
    if client_index >= 3:
        _check("late_join_snapshot_four", four_ready and NetworkManager.connected_players.size() == 4)
    if not four_ready:
        return

    var map_ready := await _wait_until(func() -> bool:
        return _current_scene_path() == CAMPAIGN_PATH
    , 30.0)
    _check("client_campaign_map", map_ready)
    if not map_ready:
        return
    var battle_ready := await _wait_until(func() -> bool:
        return _current_scene_path() == BATTLE_PATH \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 45.0)
    _check("client_battle_started", _current_scene_path() == BATTLE_PATH)
    _check("client_battle_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("client_battle_owner_ids_unique", _player_ids().size() == 4)
    _check("client_battle_spawn_positions_unique", _unique_positions(
        get_tree().get_nodes_in_group("players"), 1.0
    ))
    var local_owner := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if bool(player_node.get("is_local_player")):
            local_owner = int(player_node.get("network_owner_id"))
    _check("client_has_one_local_player", local_owner == multiplayer.get_unique_id())
    var client_hud_bound := await _wait_until(func() -> bool:
        return _hud_owner() == multiplayer.get_unique_id()
    , 5.0)
    _check("client_hud_local_data", client_hud_bound)
    if not battle_ready:
        return

func _run_overflow_client() -> void:
    NetworkManager.auto_reconnect_enabled = false
    NetworkManager.room_full.connect(_on_room_full)
    var error := NetworkManager.join_game("127.0.0.1", port)
    _check("fifth_join_attempted", error == OK)
    if error != OK:
        return
    var rejected := await _wait_until(func() -> bool:
        return room_full_received
    , 15.0)
    _check("fifth_rejected_room_full", rejected)
    await _wait_until(func() -> bool:
        return not NetworkManager.is_network_active()
    , 6.0)
    _check("fifth_not_registered", NetworkManager.connected_players.size() < 4)

func _on_room_full() -> void:
    room_full_received = true

func _on_peer_rejected(_peer_id: int, _reason: String) -> void:
    _peer_reject_count += 1

func _open_lobby() -> void:
    var lobby := LOBBY_SCENE.instantiate()
    tree.root.add_child(lobby)
    tree.current_scene = lobby

func _current_scene_path() -> String:
    var current := tree.current_scene
    return "" if current == null else current.scene_file_path

func _hud_owner() -> int:
    var current := tree.current_scene
    if current == null:
        return 0
    var hud := current.get_node_or_null("HUD")
    if hud == null:
        return 0
    var hud_player: Node = hud.get("player")
    if hud_player == null or not is_instance_valid(hud_player):
        return 0
    return int(hud_player.get("network_owner_id"))

func _first_level_button() -> Button:
    var current := tree.current_scene
    if current == null:
        return null
    var options := current.get_node_or_null("OptionsBox")
    if options == null:
        return null
    for child in options.get_children():
        if child is Button and not child.disabled:
            return child
    return null

func _seat_set() -> Array:
    var seats: Array[int] = []
    for peer_id in NetworkManager.connected_players:
        seats.append(NetworkManager.get_player_seat(int(peer_id)))
    seats.sort()
    return seats

func _player_ids() -> Array:
    var ids: Array[int] = []
    for player_node in get_tree().get_nodes_in_group("players"):
        ids.append(int(player_node.get("network_owner_id")))
    ids.sort()
    return ids

func _unique_positions(nodes: Array, tolerance: float) -> bool:
    for outer in range(nodes.size()):
        for inner in range(outer + 1, nodes.size()):
            if nodes[outer].global_position.distance_to(nodes[inner].global_position) <= tolerance:
                return false
    return true

func _spawn_local_player(owner_id: int, position_value: Vector2, local: bool) -> Node:
    var node := PLAYER_SCENE.instantiate()
    tree.root.add_child(node)
    node.global_position = position_value
    node.set("gravity", 0.0)
    node.setup_network_owner(owner_id, local)
    return node

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await tree.process_frame
        waited += get_process_delta_time()
    return false

func _check(label: String, passed: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if passed else "FAIL"])
    print("%s %s" % ["PASS" if passed else "FAIL", label])

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    tree.quit(0 if failed == 0 else 1)
