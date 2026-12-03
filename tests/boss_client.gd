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
    var error := NetworkManager.join_game("127.0.0.1", PORT)
    print("BOSS_CLIENT_JOIN error=%d" % error)
    if error != OK:
        _finish()
        return

    scene = BATTLE.instantiate()
    scene.set("is_boss_level", true)
    scene.set("objective_type", "boss")
    tree.root.add_child(scene)
    tree.current_scene = scene

    var platform_ok := await _wait_until(func() -> bool:
        return _find_player(1) != null and scene.get("_point_general_platform") != null
    , 25.0)
    _check("point_general_synced", platform_ok)
    var platform: Node = scene.get("_point_general_platform")
    if platform != null:
        var local_player := _find_local_player()
        if local_player != null:
            local_player.global_position = platform.global_position

    var boss_ok := await _wait_until(func() -> bool:
        return scene.get("_boss_node") != null
    , 30.0)
    _check("boss_synced", boss_ok)
    var boss_health_synced := false
    if boss_ok:
        var boss: Node = scene.get("_boss_node")
        var boss_before: int = boss.current_health
        boss_health_synced = await _wait_until(func() -> bool:
            var current_boss: Node = scene.get("_boss_node")
            return current_boss != null and current_boss.current_health < boss_before
        , 8.0)
    _check("boss_health_synced", boss_health_synced)
    _finish()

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

func _wait_until(predicate: Callable, timeout: float) -> bool:
    var elapsed := 0.0
    while elapsed < timeout:
        if predicate.call():
            return true
        await tree.create_timer(0.1).timeout
        elapsed += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    print("BOSS_CLIENT_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("BOSS_CLIENT_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
