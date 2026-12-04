extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const PORT := 24934

var tree: SceneTree
var scene: Node
var checks: Array[String] = []
var _session_reconnected_seen: bool = false
var _phase: int = 0
var _phase_started_msec: int = 0
var _old_peer: int = 0
var _old_position: Vector2 = Vector2.ZERO

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    NetworkManager.session_reconnected.connect(_on_session_reconnected)
    var error := NetworkManager.host_game(PORT)
    if error != OK:
        _finish()
        return

    scene = BATTLE.instantiate()
    scene.set("objective_type", "capture_flag")
    scene.set("is_boss_level", false)
    tree.root.add_child(scene)
    tree.current_scene = scene
    _sanitize_test_scene()

    var ready_ok := await _wait_until(func() -> bool:
        return _find_remote_player() != null and NetworkManager.are_all_clients_ready()
    , 25.0)
    _check("client_joined", ready_ok)
    if not ready_ok:
        _finish()
        return
    _sanitize_test_scene()

    var remote := _find_remote_player()
    _old_peer = int(remote.network_owner_id)
    remote.receive_authority_item(ItemDatabase.get_item("G03"))
    remote.receive_authority_item(ItemDatabase.get_item("T01"))
    remote.receive_authority_gold(42)
    remote.current_health = 777
    remote.health_changed.emit(remote.current_health, remote.maximum_health)
    remote.global_position = Vector2(1000, 620)
    _old_position = remote.global_position
    _phase = 1
    _phase_started_msec = Time.get_ticks_msec()
    set_process(true)

func _process(_delta: float) -> void:
    if _phase != 1:
        return
    var current := _find_remote_player()
    if current != null and int(current.network_owner_id) == _old_peer:
        _old_position = current.global_position
        return
    if _phase_started_msec > 0 and Time.get_ticks_msec() - _phase_started_msec < 800:
        return
    if current == null:
        return
    var reconnected: bool = int(current.network_owner_id) != _old_peer \
        and int(current.gold) == 42 \
        and int(current.current_health) == 777 \
        and current.items.has("G03") \
        and str(current.talisman.get("id", "")) == "T01"
    if not reconnected:
        if Time.get_ticks_msec() - _phase_started_msec >= 35000:
            _finish_reconnect_checks(false)
        return
    _finish_reconnect_checks(true)

func _finish_reconnect_checks(restored_ok: bool) -> void:
    _phase = 2
    set_process(false)
    _check("session_reconnected_signal", _session_reconnected_seen)
    _check("player_state_restored", restored_ok)
    _check("single_remote_player", _count_remote_players() == 1)
    var restored := _find_remote_player()
    if restored != null:
        var position_ok := await _wait_position_restored(restored, 5.0)
        _check("position_restored", position_ok)
    else:
        _check("position_restored", false)
    _finish()

func _wait_position_restored(player_node: Node, timeout: float) -> bool:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        if not is_instance_valid(player_node):
            player_node = _find_remote_player()
        if player_node != null and player_node.global_position.distance_to(_old_position) <= 8.0:
            return true
        await tree.create_timer(0.1).timeout
    return false

func _on_session_reconnected(old_peer_id: int, new_peer_id: int) -> void:
    _session_reconnected_seen = old_peer_id != new_peer_id

func _find_remote_player() -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        if not player_node.is_local_player:
            return player_node
    return null

func _count_remote_players() -> int:
    var count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        if not player_node.is_local_player:
            count += 1
    return count

func _sanitize_test_scene() -> void:
    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
    for group_name in ["enemies", "coins", "item_pickups", "world_props"]:
        for node in get_tree().get_nodes_in_group(group_name):
            if is_instance_valid(node):
                node.queue_free()

func _wait_until(predicate: Callable, timeout: float) -> bool:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        if predicate.call():
            return true
        await tree.process_frame
    return false

func _check(label: String, passed: bool) -> void:
    print("RECONNECT_HOST_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("RECONNECT_HOST_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    # Keep the host alive long enough for the client to print and exit first.
    await tree.create_timer(12.0).timeout
    tree.quit(0 if failed == 0 else 1)
