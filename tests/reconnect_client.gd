extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PORT := 24934

var tree: SceneTree
var scene: Node
var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    var error := NetworkManager.join_game("127.0.0.1", PORT)
    print("RECONNECT_CLIENT_JOIN error=%d" % error)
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
        return _find_player(1) != null and _find_local_player() != null
    , 25.0)
    _check("battle_ready", ready_ok)
    if not ready_ok:
        _finish()
        return
    _sanitize_test_scene()

    var local := _find_local_player()
    var old_peer := int(local.network_owner_id)
    local.global_position = Vector2(1000, 620)
    var old_position: Vector2 = local.global_position
    await tree.create_timer(0.6).timeout
    local = _find_local_player()
    if local != null:
        old_position = local.global_position

    NetworkManager._close_peer_only()
    NetworkManager._start_auto_reconnect()
    var reconnected := await _wait_until(func() -> bool:
        if NetworkManager.is_reconnecting:
            return false
        var current := _find_local_player()
        return current != null \
            and int(current.network_owner_id) != old_peer \
            and int(current.gold) == 42 \
            and int(current.current_health) == 777 \
            and current.items.has("G03") \
            and str(current.talisman.get("id", "")) == "T01"
    , 35.0)
    _check("reconnected_new_peer", reconnected)
    _check("single_local_player", _count_local_players() == 1)
    var restored := _find_local_player()
    if restored != null:
        var position_ok := await _wait_position_restored(old_position, 5.0)
        _check("position_restored", position_ok)
    else:
        _check("position_restored", false)
    _finish()

func _wait_position_restored(expected: Vector2, timeout: float) -> bool:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        var current := _find_local_player()
        if current != null and current.global_position.distance_to(expected) <= 12.0:
            return true
        await tree.create_timer(0.1).timeout
    return false

func _find_player(owner_id: int) -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if int(player_node.network_owner_id) == owner_id:
            return player_node
    return null

func _find_local_player() -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.is_local_player:
            return player_node
    return null

func _count_local_players() -> int:
    var count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.is_local_player:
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
    var elapsed := 0.0
    while elapsed < timeout:
        if predicate.call():
            return true
        await tree.create_timer(0.1).timeout
        elapsed += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    print("RECONNECT_CLIENT_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("RECONNECT_CLIENT_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
