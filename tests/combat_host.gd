extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PORT := 24931
const RUN_MODE := "host"

var tree: SceneTree
var scene: Node
var checks: Array[String] = []
var _skill_cast_seen: bool = false

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    CombatEventBus.combat_event.connect(_on_combat_event)
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    var error := NetworkManager.host_game(PORT)
    print("HOST_START error=%d" % error)
    if error != OK:
        _finish()
        return

    scene = BATTLE.instantiate()
    scene.set("objective_type", "capture_flag")
    scene.set("is_boss_level", false)
    tree.root.add_child(scene)
    tree.current_scene = scene

    var ready_ok := await _wait_until(func() -> bool:
        return _find_remote_player() != null \
            and get_tree().get_nodes_in_group("enemies").size() > 0 \
            and NetworkManager.are_all_clients_ready()
    , 25.0)
    _check("client_joined", ready_ok)
    if not ready_ok:
        _finish()
        return

    var skill_cast_ok := await _wait_until(func() -> bool:
        return _skill_cast_seen
    , 8.0)
    _check("skill_cast_authority", skill_cast_ok)

    var enemy: Node = null
    for candidate in get_tree().get_nodes_in_group("enemies"):
        if candidate.name == "Enemy_1":
            enemy = candidate
            break
    if enemy == null:
        enemy = get_tree().get_nodes_in_group("enemies")[0]
    var enemy_before: int = enemy.current_health
    var damage_amount: int = 20
    enemy.take_damage(damage_amount, enemy.global_position)
    await tree.create_timer(0.6).timeout
    _check("enemy_damage", enemy.current_health == enemy_before - damage_amount)

    scene.spawn_coin_reward(Vector2(1800, 600))
    await tree.create_timer(0.5).timeout
    var coin := _find_coin()
    _check("coin_spawned", coin != null)
    if coin != null:
        var gold_before: int = _find_player(1).gold
        BattleAuthority.request_coin_collect(int(coin.coin_id), 1, 1)
        await tree.create_timer(0.6).timeout
        _check("coin_collected", _find_player(1).gold == gold_before + 1 and _find_coin() == null)

    var chest := scene.get_node_or_null("Chest")
    var chest_spawned: bool = false
    if chest != null:
        chest._open()
        chest_spawned = get_tree().get_nodes_in_group("item_pickups").size() == 2
    _check("chest_pickups", chest_spawned)

    var pickup_ok := await _wait_until(func() -> bool:
        var remote := _find_remote_player()
        return remote != null and remote.items.size() >= 2
    , 10.0)
    _check("remote_pickup", pickup_ok)

    var objective := scene.get_node_or_null("ObjectiveManager")
    if objective != null:
        objective.capture_duration = 2.0
        _find_player(1).global_position = Vector2(1200, 620)
    var capture_ok := await _wait_until(func() -> bool:
        return objective != null and objective._completed
    , 12.0)
    _check("capture_complete", capture_ok)
    _check("result_visible", scene.result_screen.visible)
    _finish()

func _on_combat_event(event: Dictionary) -> void:
    if event.get("type", "") != "skill_cast":
        return
    var source: Node = event.get("source")
    if source != null and "network_owner_id" in source and int(source.network_owner_id) != 1:
        _skill_cast_seen = true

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

func _find_coin() -> Node:
    for coin in get_tree().get_nodes_in_group("coins"):
        return coin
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
    print("HOST_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("HOST_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
