extends Node

## Four-player soak test: 1 host + 3 clients run a real campaign battle for a
## configurable duration. Exercises lobby registration, late join, battle ready,
## authority revive, periodic handoff snapshots, continuous ping/pong RPCs and a
## mid-session client reconnect (when the soak is long enough).
##
## Run via tests/run_quad.ps1, or offline for a fast structural check.

const LOBBY_SCENE := preload("res://game/scenes/network/network_lobby.tscn")
const CAMPAIGN_PATH := "res://game/scenes/menus/campaign_map.tscn"
const BATTLE_PATH := "res://game/scenes/environment/test_plain.tscn"
const DEFAULT_PORT := 24940
const DEFAULT_SOAK_SECONDS := 45.0
const RECONNECT_MIN_SOAK_SECONDS := 18.0

var checks: Array[String] = []
var tree: SceneTree
var port: int = DEFAULT_PORT
var soak_seconds: float = DEFAULT_SOAK_SECONDS
var role: String = ""
var client_index: int = 0

var _soak_active: bool = false
var _ping_elapsed: float = 0.0
var _ping_sequence: int = 0
var _pings_received: int = 0
var _pongs_received: int = 0
var _pong_peers: Dictionary = {}
var _finish_requested: bool = false
var _finish_ack_peers: Dictionary = {}
var _finish_ack_count: int = 0
var _session_reconnected_seen: bool = false
var _handoff_snapshots: int = 0
var _client_reconnected: bool = false
var _client_reconnect_single_local: bool = false
var _mem_tracking: bool = false
var _mem_timer: float = 0.0
var _mem_samples: Array[int] = []

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    name = "QuadSoak"
    if OS.get_environment("LUANSHI_NET_PORT") != "":
        port = int(OS.get_environment("LUANSHI_NET_PORT"))
    if OS.get_environment("LUANSHI_SOAK_SECONDS") != "":
        soak_seconds = maxf(float(OS.get_environment("LUANSHI_SOAK_SECONDS")), 5.0)
    role = OS.get_environment("LUANSHI_NET_ROLE")
    client_index = int(OS.get_environment("LUANSHI_NET_CLIENT_INDEX"))
    if role == "":
        _run_offline_checks()
    elif role == "host":
        await _run_host()
    else:
        await _run_client(client_index)
    _finish()

func _process(delta: float) -> void:
    if _mem_tracking:
        _mem_timer += delta
        if _mem_timer >= 10.0:
            _mem_timer = 0.0
            _sample_memory()
    if not _soak_active or role != "host":
        return
    if not NetworkManager.is_network_active() or not multiplayer.is_server():
        return
    _ping_elapsed += delta
    if _ping_elapsed < 0.5:
        return
    _ping_elapsed = 0.0
    _ping_sequence += 1
    _soak_ping.rpc(_ping_sequence)

func _run_offline_checks() -> void:
    _check("four_player_cap", NetworkManager.MAX_PLAYERS == 4)
    _check("default_soak_duration", DEFAULT_SOAK_SECONDS >= 30.0)
    NetworkManager.connected_players.clear()
    for peer_id in [1, 2, 3, 4]:
        NetworkManager.connected_players.append(int(peer_id))
    _check("offline_four_registered", NetworkManager.connected_players.size() == 4)
    _check("offline_seats_unique", _seat_set() == [0, 1, 2, 3])
    NetworkManager.connected_players.clear()

func _run_host() -> void:
    NetworkManager.auto_reconnect_enabled = false
    NetworkManager.session_reconnected.connect(_on_session_reconnected)
    NetworkManager.handoff_snapshot_received.connect(_on_handoff_snapshot)
    var error := NetworkManager.host_game(port)
    _check("host_started", error == OK)
    if error != OK:
        return
    _open_lobby()
    var lobby_ready := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 45.0)
    _check("host_lobby_four_registered", NetworkManager.connected_players.size() == 4)
    _check("host_lobby_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("host_lobby_seats_unique", _seat_set() == [0, 1, 2, 3])
    _check("host_lobby_spawns_unique", _unique_positions(
        get_tree().get_nodes_in_group("players"), 1.0
    ))
    if not lobby_ready:
        return
    # Let every client finish wiring its own lobby scene before the host starts
    # the campaign. The fourth peer can register on the host a frame or two
    # before that client's local lobby finishes spawning the four seats.
    await tree.create_timer(1.5).timeout

    NetworkManager.start_game(CAMPAIGN_PATH)
    var map_ready := await _wait_until(func() -> bool:
        return _current_scene_path() == CAMPAIGN_PATH
    , 25.0)
    _check("host_campaign_map", map_ready)
    if not map_ready:
        return
    # Give every client a beat to render the map and wire its level_selected
    # listener before the host clicks through. Real players never click in the
    # same frame the map loads; without this pause a client can miss the map
    # entirely and never receive the subsequent level selection.
    await tree.create_timer(1.5).timeout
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
    _check("host_authority", BattleAuthority.is_authority)
    if not battle_ready:
        return
    _sanitize_battle()
    var all_ready := await _wait_until(func() -> bool:
        return NetworkManager.battle_ready_peers.size() >= 4
    , 15.0)
    _check("host_battle_ready_all", all_ready)
    var hud_bound := await _wait_until(func() -> bool:
        return _hud_owner() == multiplayer.get_unique_id()
    , 8.0)
    _check("host_hud_local_data", hud_bound)

    var battle_started_msec := Time.get_ticks_msec()
    _begin_memory_tracking()
    _soak_active = true
    await _verify_authority_revive()
    var end_msec := battle_started_msec + int(soak_seconds * 1000.0)
    while Time.get_ticks_msec() < end_msec:
        await tree.create_timer(0.1).timeout
    _soak_active = false
    await tree.create_timer(0.6).timeout
    _end_memory_tracking("host")

    _check("host_pings_sent", _ping_sequence >= 3)
    _check("host_pongs_received", _pongs_received > 0)
    _check("host_pongs_all_clients", _pong_peers.size() >= 3)
    var host_group_nodes := get_tree().get_nodes_in_group("players")
    var host_live_ids := PackedStringArray()
    for player_node in host_group_nodes:
        if is_instance_valid(player_node):
            host_live_ids.append("%d:%s" % [
                int(player_node.get("network_owner_id")),
                "local" if player_node.get("is_local_player") == true else "remote",
            ])
    print("HOST_END_STATE connected=%s players=%d nodes=%s" % [
        str(NetworkManager.connected_players), host_group_nodes.size(), ",".join(host_live_ids),
    ])
    _check("host_four_at_end",
        NetworkManager.connected_players.size() == 4
        and get_tree().get_nodes_in_group("players").size() == 4)
    if soak_seconds >= RECONNECT_MIN_SOAK_SECONDS:
        _check("host_reconnect_signal", _session_reconnected_seen)
        _check("host_four_after_reconnect",
            NetworkManager.connected_players.size() == 4
            and get_tree().get_nodes_in_group("players").size() == 4)
    _soak_finish.rpc()
    var waited_ack := 0.0
    while waited_ack < 8.0 and _finish_ack_count < 3:
        await tree.create_timer(0.1).timeout
        waited_ack += 0.1
    _check("host_clients_acked_finish", _finish_ack_count >= 3)
    # 等客户端完成各自收尾并退出，再让主机退出。
    await tree.create_timer(1.5).timeout

func _verify_authority_revive() -> void:
    var host_owner := multiplayer.get_unique_id()
    var target_owner := 0
    for peer_id in NetworkManager.connected_players:
        if int(peer_id) != host_owner:
            target_owner = int(peer_id)
            break
    var target := BattleAuthority.find_player_by_owner(target_owner)
    var host_player := BattleAuthority.find_local_player()
    _check("revive_target_present", target != null and host_player != null)
    if target == null or host_player == null:
        return
    host_player.global_position = target.global_position
    BattleAuthority.request_player_damage(target_owner, 999999, target.global_position)
    var downed := await _wait_until(func() -> bool:
        return is_instance_valid(target) and bool(target.get("is_downed"))
    , 4.0)
    _check("authority_downed", downed)
    if not downed:
        return
    BattleAuthority.request_revive(host_owner, target_owner, true)
    var revived := false
    var waited := 0.0
    while waited < 8.0:
        if not is_instance_valid(target):
            break
        if is_instance_valid(host_player):
            host_player.global_position = target.global_position
        if not bool(target.get("is_downed")) and int(target.get("current_health")) > 0:
            revived = true
            break
        await tree.create_timer(0.1).timeout
        waited += 0.1
    _check("authority_revived", revived)

func _run_client(index: int) -> void:
    NetworkManager.auto_reconnect_enabled = false
    NetworkManager.handoff_snapshot_received.connect(_on_handoff_snapshot)
    var error := NetworkManager.join_game("127.0.0.1", port)
    _check("client_join_started", error == OK)
    if error != OK:
        return
    _open_lobby()
    var lobby_ready := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 50.0)
    _check("client_lobby_four_registered", NetworkManager.connected_players.size() == 4)
    _check("client_lobby_four_players", get_tree().get_nodes_in_group("players").size() == 4)
    _check("client_lobby_seats_unique", _seat_set() == [0, 1, 2, 3])
    if index >= 3:
        _check("late_join_snapshot_four", lobby_ready)
    if not lobby_ready:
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
    if not battle_ready:
        return
    _sanitize_battle()
    var local_owner := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.get("is_local_player") == true:
            local_owner = int(player_node.get("network_owner_id"))
    _check("client_has_one_local_player", local_owner == multiplayer.get_unique_id())
    var hud_bound := await _wait_until(func() -> bool:
        return _hud_owner() == multiplayer.get_unique_id()
    , 8.0)
    _check("client_hud_local_data", hud_bound)

    var battle_started_msec := Time.get_ticks_msec()
    _begin_memory_tracking()
    if index >= 3 and soak_seconds >= RECONNECT_MIN_SOAK_SECONDS:
        var reconnect_delay := minf(8.0, soak_seconds * 0.35)
        await tree.create_timer(reconnect_delay).timeout
        await _perform_client_reconnect()
    var end_msec := battle_started_msec + int(soak_seconds * 1000.0) + 1000
    # 客户端只等主机的结束信号（带兜底超时），避免某个客户端先退出导致
    # 主机广播少一人的名单，被其他客户端在收尾瞬间读到。
    while Time.get_ticks_msec() < end_msec + 20000 and not _finish_requested:
        await tree.create_timer(0.1).timeout
    await tree.create_timer(0.4).timeout
    await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 6.0)
    # 收尾阶段断开自动重连：主机即将退出，客户端不需要（也不应该）重连。
    NetworkManager.auto_reconnect_enabled = false

    _end_memory_tracking("client%d" % index)
    _check("client_pings_received", _pings_received >= 2)
    _check("client_handoff_snapshots", _handoff_snapshots >= 1)
    _check("client_still_connected", NetworkManager.is_connection_ready())
    var group_nodes := get_tree().get_nodes_in_group("players")
    var live_ids := PackedStringArray()
    for player_node in group_nodes:
        if is_instance_valid(player_node):
            live_ids.append("%d:%s" % [
                int(player_node.get("network_owner_id")),
                "local" if player_node.get("is_local_player") == true else "remote",
            ])
    print("CLIENT_END_STATE index=%d connected=%s players=%d nodes=%s" % [
        index, str(NetworkManager.connected_players), group_nodes.size(), ",".join(live_ids),
    ])
    _check("client_four_at_end",
        NetworkManager.connected_players.size() == 4
        and get_tree().get_nodes_in_group("players").size() == 4)
    if index >= 3 and soak_seconds >= RECONNECT_MIN_SOAK_SECONDS:
        _check("client_reconnected_new_peer", _client_reconnected)
        _check("client_reconnect_single_local", _client_reconnect_single_local)
    _soak_finish_ack.rpc_id(NetworkManager.host_peer_id(), multiplayer.get_unique_id())

func _perform_client_reconnect() -> void:
    var before := _find_local_player()
    if before == null:
        _check("client_reconnect_started", false)
        return
    var old_peer := int(before.get("network_owner_id"))
    NetworkManager._close_peer_only()
    NetworkManager._start_auto_reconnect()
    var reconnected := await _wait_until(func() -> bool:
        if NetworkManager.is_reconnecting:
            return false
        var current := _find_local_player()
        return current != null \
            and int(current.get("network_owner_id")) != old_peer \
            and NetworkManager.connected_players.size() == 4 \
            and get_tree().get_nodes_in_group("players").size() == 4
    , 30.0)
    _client_reconnected = reconnected
    var locals := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if is_instance_valid(player_node) and player_node.get("is_local_player") == true:
            locals += 1
    _client_reconnect_single_local = locals == 1

func _sanitize_battle() -> void:
    var current := tree.current_scene
    if current == null:
        return
    var spawner := current.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
        spawner.set_process(false)
    for property_name in ["wave_director", "objective_manager"]:
        var node = current.get(property_name) if property_name in current else null
        if node != null and is_instance_valid(node):
            node.set_process(false)
            node.set_physics_process(false)
    for group_name in ["enemies", "coins", "item_pickups", "world_props"]:
        for node in tree.get_nodes_in_group(group_name):
            if is_instance_valid(node):
                node.queue_free()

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
        if child is Button and not (child as Button).disabled:
            return child
    return null

func _find_local_player() -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if is_instance_valid(player_node) and player_node.get("is_local_player") == true:
            return player_node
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

func _on_session_reconnected(old_peer_id: int, new_peer_id: int) -> void:
    if old_peer_id != new_peer_id:
        _session_reconnected_seen = true

func _on_handoff_snapshot(snapshot: Dictionary) -> void:
    if not snapshot.is_empty():
        _handoff_snapshots += 1

@rpc("authority", "call_remote", "reliable")
func _soak_ping(sequence: int) -> void:
    if role != "client":
        return
    _pings_received += 1
    _soak_pong.rpc_id(NetworkManager.host_peer_id(), multiplayer.get_unique_id(), sequence)

@rpc("any_peer", "call_remote", "reliable")
func _soak_pong(peer_id: int, _sequence: int) -> void:
    if not multiplayer.is_server():
        return
    if multiplayer.get_remote_sender_id() != peer_id:
        return
    _pongs_received += 1
    _pong_peers[peer_id] = true

@rpc("authority", "call_remote", "reliable")
func _soak_finish() -> void:
    _finish_requested = true

@rpc("any_peer", "call_remote", "reliable")
func _soak_finish_ack(peer_id: int) -> void:
    if not multiplayer.is_server():
        return
    if multiplayer.get_remote_sender_id() != peer_id:
        return
    if _finish_ack_peers.has(peer_id):
        return
    _finish_ack_peers[peer_id] = true
    _finish_ack_count += 1

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await tree.create_timer(0.1).timeout
        waited += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if passed else "FAIL"])
    print("%s %s" % ["PASS" if passed else "FAIL", label])

func _begin_memory_tracking() -> void:
    _mem_samples.clear()
    _mem_tracking = true
    _mem_timer = 0.0
    _sample_memory()

func _sample_memory() -> void:
    _mem_samples.append(int(OS.get_static_memory_usage()))

func _end_memory_tracking(label: String) -> void:
    _mem_tracking = false
    _sample_memory()
    var first_kb := int(_mem_samples[0] / 1024)
    var last_kb := int(_mem_samples[_mem_samples.size() - 1] / 1024)
    var peak_sample_kb := 0
    for sample in _mem_samples:
        peak_sample_kb = maxi(peak_sample_kb, int(sample / 1024))
    var engine_peak_kb := int(OS.get_static_memory_peak_usage() / 1024)
    var split := _mem_samples.size() / 2
    var first_half_kb := 0
    var second_half_kb := 0
    if split > 0:
        for i in range(split):
            first_half_kb += int(_mem_samples[i] / 1024)
        first_half_kb /= split
        for i in range(split, _mem_samples.size()):
            second_half_kb += int(_mem_samples[i] / 1024)
        second_half_kb /= maxi(1, _mem_samples.size() - split)
    var series := PackedStringArray()
    for sample in _mem_samples:
        series.append(str(int(sample / 1024)))
    print("MEM role=%s samples=%d first_kb=%d last_kb=%d peak_sample_kb=%d engine_peak_kb=%d first_half_kb=%d second_half_kb=%d series_kb=%s" % [
        label, _mem_samples.size(), first_kb, last_kb, peak_sample_kb, engine_peak_kb,
        first_half_kb, second_half_kb, ",".join(series),
    ])
    var allowed_delta_kb := maxi(32768, int(first_kb * 0.5))
    var growth_ok := last_kb - first_kb <= allowed_delta_kb \
        and second_half_kb - first_half_kb <= maxi(24576, int(first_kb * 0.25))
    _check("%s_memory_stable" % label, growth_ok)

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    tree.quit(0 if failed == 0 else 1)
