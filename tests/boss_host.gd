extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PORT := 24932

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
    var error := NetworkManager.host_game(PORT)
    print("BOSS_HOST_START error=%d" % error)
    if error != OK:
        _finish()
        return

    scene = BATTLE.instantiate()
    scene.set("is_boss_level", true)
    scene.set("objective_type", "boss")
    tree.root.add_child(scene)
    tree.current_scene = scene

    var ready_ok := await _wait_until(func() -> bool:
        return _find_remote_player() != null and NetworkManager.are_all_clients_ready()
    , 25.0)
    _check("client_joined", ready_ok)
    if not ready_ok:
        _finish()
        return

    var platform_ok := await _wait_until(func() -> bool:
        return scene.get("_point_general_platform") != null
    , 8.0)
    _check("point_general_spawned", platform_ok)
    var platform: Node = scene.get("_point_general_platform")
    if platform != null:
        _find_player(1).global_position = platform.global_position

    var boss_ok := await _wait_until(func() -> bool:
        return scene.get("_boss_node") != null
    , 30.0)
    _check("boss_after_point_general", boss_ok)
    var boss_health_synced := false
    if boss_ok:
        await tree.create_timer(0.8).timeout
        var boss: Node = scene.get("_boss_node")
        var boss_before: int = boss.current_health
        BattleAuthority.request_enemy_damage(boss, 100, boss.global_position)
        boss_health_synced = await _wait_until(func() -> bool:
            return boss.current_health == boss_before - 100
        , 6.0)
    _check("boss_health_broadcast", boss_health_synced)
    await tree.create_timer(1.0).timeout
    _finish()

func _find_player(owner_id: int) -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if int(player_node.network_owner_id) == owner_id:
            return player_node
    return null

func _find_remote_player() -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not player_node.is_local_player:
            return player_node
    return null

func _wait_until(predicate: Callable, timeout: float) -> bool:
    var elapsed := 0.0
    while elapsed < timeout:
        if predicate.call():
            return true
        await tree.create_timer(0.1).timeout
        elapsed += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    print("BOSS_HOST_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("BOSS_HOST_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
