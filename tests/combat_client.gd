extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PORT := 24931
const RUN_MODE := "client"

var tree: SceneTree
var scene: Node
var checks: Array[String] = []
var _picked_ids: Dictionary = {}

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    var error := NetworkManager.join_game("127.0.0.1", PORT)
    print("CLIENT_JOIN error=%d" % error)
    if error != OK:
        _finish()
        return

    scene = BATTLE.instantiate()
    scene.set("objective_type", "capture_flag")
    scene.set("is_boss_level", false)
    tree.root.add_child(scene)
    tree.current_scene = scene

    var ready_ok := await _wait_until(func() -> bool:
        return _find_player(1) != null and get_tree().get_nodes_in_group("enemies").size() > 0
    , 25.0)
    _check("battle_ready", ready_ok)
    if not ready_ok:
        _finish()
        return

    var local_owner := _find_local_player()
    if local_owner != null:
        BattleAuthority.request_skill_cast(
            int(local_owner.network_owner_id),
            "zhugeliang",
            "skill",
            local_owner.global_position
        )

    var enemy_name := "Enemy_1"
    var enemy_before := -1
    var target := _find_enemy(enemy_name)
    if target != null:
        enemy_before = target.current_health
    var damaged := await _wait_until(func() -> bool:
        var current := _find_enemy(enemy_name)
        return current != null and enemy_before >= 0 and current.current_health < enemy_before
    , 8.0)
    _check("enemy_damage", damaged)

    var coin_seen := await _wait_until(func() -> bool:
        return not get_tree().get_nodes_in_group("coins").is_empty()
    , 8.0)
    _check("coin_seen", coin_seen)
    var coin_gone := await _wait_until(func() -> bool:
        return _find_player(1) != null and _find_player(1).gold >= 1 \
            and get_tree().get_nodes_in_group("coins").is_empty()
    , 8.0)
    _check("coin_removed", coin_gone)

    var pickups_seen := await _wait_until(func() -> bool:
        return get_tree().get_nodes_in_group("item_pickups").size() >= 2
    , 8.0)
    _check("pickups_seen", pickups_seen)
    var local_player := _find_local_player()
    if pickups_seen and local_player != null:
        for pickup in get_tree().get_nodes_in_group("item_pickups"):
            var pickup_id := int(pickup.pickup_id)
            if _picked_ids.has(pickup_id):
                continue
            _picked_ids[pickup_id] = true
            BattleAuthority.request_item_pickup(pickup_id, int(local_player.network_owner_id), pickup.item)

    var pickup_done := await _wait_until(func() -> bool:
        var lp := _find_local_player()
        return lp != null and lp.items.size() >= 2
    , 10.0)
    _check("pickup_synced", pickup_done)

    var capture_done := await _wait_until(func() -> bool:
        return scene.result_screen.visible
    , 15.0)
    _check("capture_result", capture_done)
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

func _find_enemy(enemy_name: String) -> Node:
    for enemy_node in get_tree().get_nodes_in_group("enemies"):
        if enemy_node.name == enemy_name:
            return enemy_node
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
    print("CLIENT_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("CLIENT_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
