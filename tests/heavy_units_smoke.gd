extends Node

## Guards the two heavy line units: the shieldman must actually reduce damage
## coming from the front (and only the front), and the warlock must actually
## keep its distance and fire orbs through the replicated path.

const SHIELDMAN_SCENE := preload("res://game/scenes/enemies/shieldman.tscn")
const WARLOCK_SCENE := preload("res://game/scenes/enemies/warlock.tscn")
const CAVALRY_SCENE := preload("res://game/scenes/enemies/cavalry.tscn")
const CATAPULT_SCENE := preload("res://game/scenes/enemies/catapult.tscn")
const RATTAN_SCENE := preload("res://game/scenes/enemies/rattan.tscn")
const BEAST_SCENE := preload("res://game/scenes/enemies/beast.tscn")
const ARCHER_SCENE := preload("res://game/scenes/enemies/archer.tscn")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    await _check_shieldman()
    await _check_warlock()
    await _check_cavalry()
    await _check_catapult()
    await _check_rattan()
    await _check_beast()
    await _check_spawn_pool()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_shieldman() -> void:
    var shield: Node2D = _spawn(SHIELDMAN_SCENE, Vector2(600, 600))
    _check("shieldman_health", int(shield.get("maximum_health")) == 190)
    _check("shieldman_slow", float(shield.get("move_speed")) < 90.0)
    _check("shieldman_art_id", str(shield.get("art_id")) == "shield_yellow")

    # 面朝右（facing=1），从右侧打来算"正面"
    shield.set("facing", 1)
    var full: int = int(shield.get("maximum_health"))
    shield.call("receive_authority_damage", 100, shield.global_position + Vector2(200, 0))
    var front_taken: int = full - int(shield.get("current_health"))
    _check("shieldman_front_reduced", front_taken < 100)
    _check("shieldman_front_about_half", front_taken >= 50 and front_taken <= 60)

    # 从背后打，全额
    shield.set("current_health", full)
    shield.call("receive_authority_damage", 100, shield.global_position + Vector2(-200, 0))
    var back_taken: int = full - int(shield.get("current_health"))
    _check("shieldman_back_full", back_taken == 100)

    # 正面减伤后仍至少掉 1 血，避免无敌
    shield.set("current_health", full)
    shield.call("receive_authority_damage", 1, shield.global_position + Vector2(200, 0))
    _check("shieldman_min_one_damage", int(shield.get("current_health")) < full)
    shield.queue_free()

func _check_warlock() -> void:
    var lock: Node2D = _spawn(WARLOCK_SCENE, Vector2(600, 600))
    _check("warlock_health", int(lock.get("maximum_health")) == 85)
    _check("warlock_long_range", float(lock.get("attack_range")) >= 400.0)
    _check("warlock_art_id", str(lock.get("art_id")) == "sorcerer_yellow")
    _check("warlock_retreat_range", float(lock.get("retreat_range")) < float(lock.get("approach_range")))

    # 放一个玩家在远处，术士应该向玩家靠近而不是后退
    var player: Node2D = _spawn_player(Vector2(1200, 600))
    lock.set("target", player)
    var start_x: float = lock.global_position.x
    for _i in range(30):
        await get_tree().physics_frame
    _check("warlock_approaches_far_target", lock.global_position.x > start_x + 5.0)

    # 贴脸时应该后退
    player.global_position = lock.global_position + Vector2(60, 0)
    lock.set("attack_timer", 99.0)
    var close_x: float = lock.global_position.x
    for _i in range(30):
        await get_tree().physics_frame
    _check("warlock_retreats_when_close", lock.global_position.x < close_x - 5.0)

    lock.queue_free()
    player.queue_free()

func _check_cavalry() -> void:
    var rider: Node2D = _spawn(CAVALRY_SCENE, Vector2(400, 600))
    _check("cavalry_health", int(rider.get("maximum_health")) == 120)
    _check("cavalry_art_id", str(rider.get("art_id")) == "cavalry_yellow")
    _check("cavalry_charge_speed_fast", float(rider.get("charge_speed")) > 400.0)
    _check("cavalry_has_recover_window", float(rider.get("recover_duration")) > 0.5)

    # 远处目标：应进入蓄力→冲锋，横向位移明显大于步行速度
    var player: Node2D = _spawn_player(Vector2(700, 600))
    rider.set("target", player)
    rider.set("attack_timer", 0.0)
    var start_x: float = rider.global_position.x
    var saw_windup := false
    var saw_charge := false
    for _i in range(90):
        await get_tree().physics_frame
        if not is_instance_valid(rider):
            break
        var state: int = int(rider.get("_state"))
        if state == 1:
            saw_windup = true
        elif state == 2:
            saw_charge = true
    _check("cavalry_telegraphs_windup", saw_windup)
    _check("cavalry_commits_to_charge", saw_charge)
    if is_instance_valid(rider):
        _check("cavalry_covers_ground", rider.global_position.x > start_x + 60.0)
        rider.queue_free()
    else:
        _check("cavalry_covers_ground", false)
    player.queue_free()

func _check_catapult() -> void:
    var engine: Node2D = _spawn(CATAPULT_SCENE, Vector2(300, 600))
    _check("catapult_health", int(engine.get("maximum_health")) == 150)
    _check("catapult_long_range", float(engine.get("attack_range")) >= 500.0)
    _check("catapult_slow", float(engine.get("move_speed")) < 60.0)
    _check("catapult_splash", float(engine.get("splash_radius")) >= 80.0)

    # 目标在中间距离，投石车应保持距离而不是贴上去
    var player: Node2D = _spawn_player(Vector2(500, 600))
    engine.set("target", player)
    engine.set("attack_timer", 0.0)
    var before_x: float = engine.global_position.x
    for _i in range(40):
        await get_tree().physics_frame
    _check("catapult_holds_distance", absf(engine.global_position.x - before_x) < 60.0)

    # 投石应真的产生抛射物
    var boulders_before := _count_group("boulders")
    engine.set("attack_timer", 0.0)
    for _i in range(90):
        await get_tree().physics_frame
        if _count_group("boulders") > boulders_before:
            break
    _check("catapult_launches_boulder", _count_group("boulders") > boulders_before)

    engine.queue_free()
    player.queue_free()

func _check_rattan() -> void:
    var tank: Node2D = _spawn(RATTAN_SCENE, Vector2(600, 600))
    _check("rattan_health", int(tank.get("maximum_health")) == 260)
    _check("rattan_slow", float(tank.get("move_speed")) < 90.0)
    _check("rattan_tougher_than_shieldman", int(tank.get("maximum_health")) > 190)

    # 元素伤害（源点与自身重合）应被减免
    var full: int = int(tank.get("maximum_health"))
    tank.call("receive_authority_damage", 100, tank.global_position)
    var elemental_taken: int = full - int(tank.get("current_health"))
    _check("rattan_reduces_elemental", elemental_taken < 100)
    _check("rattan_elemental_about_half", elemental_taken >= 40 and elemental_taken <= 50)

    # 普通近战（有方向）全额
    tank.set("current_health", full)
    tank.call("receive_authority_damage", 100, tank.global_position + Vector2(200, 0))
    var weapon_taken: int = full - int(tank.get("current_health"))
    _check("rattan_weapon_damage_full", weapon_taken == 100)

    tank.queue_free()

func _check_beast() -> void:
    var beast: Node2D = _spawn(BEAST_SCENE, Vector2(300, 600))
    _check("beast_fragile", int(beast.get("maximum_health")) == 55)
    _check("beast_fast", float(beast.get("move_speed")) > 150.0)
    _check("beast_pounce_fast", float(beast.get("pounce_speed")) > 400.0)

    var player: Node2D = _spawn_player(Vector2(480, 600))
    beast.set("target", player)
    var start_x: float = beast.global_position.x
    var saw_pounce := false
    for _i in range(60):
        await get_tree().physics_frame
        if bool(beast.get("_pouncing")):
            saw_pounce = true
    _check("beast_pounces", saw_pounce)
    _check("beast_closes_ground", beast.global_position.x > start_x + 40.0)

    beast.queue_free()
    player.queue_free()

func _count_group(group_name: String) -> int:
    var count := 0
    for node in get_tree().get_nodes_in_group(group_name):
        if is_instance_valid(node):
            count += 1
    return count

func _check_spawn_pool() -> void:
    var plain: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    _check("test_plain_loads", plain != null)
    var root: Node = plain.instantiate()
    add_child(root)
    await get_tree().process_frame
    var spawner: Node = root.get_node_or_null("EnemySpawner")
    _check("spawner_present", spawner != null)
    if spawner != null:
        var scenes: Array = spawner.get("enemy_scenes")
        _check("spawn_pool_has_nine", scenes.size() == 9)
        var names: Array[String] = []
        for s in scenes:
            names.append(str(s.resource_path).get_file().get_basename())
        _check("spawn_pool_has_shieldman", names.has("shieldman"))
        _check("spawn_pool_has_warlock", names.has("warlock"))
        _check("spawn_pool_has_cavalry", names.has("cavalry"))
        _check("spawn_pool_has_catapult", names.has("catapult"))
        _check("spawn_pool_has_rattan", names.has("rattan"))
        _check("spawn_pool_has_beast", names.has("beast"))
        _check("spawn_pool_keeps_archer", names.has("archer"))
    root.queue_free()

func _spawn(scene: PackedScene, position_value: Vector2) -> Node2D:
    var node: Node2D = scene.instantiate()
    add_child(node)
    node.global_position = position_value
    return node

func _spawn_player(position_value: Vector2) -> Node2D:
    var scene: PackedScene = preload("res://game/scenes/characters/player.tscn")
    var node: Node2D = scene.instantiate()
    add_child(node)
    node.global_position = position_value
    node.set("gravity", 0.0)
    return node

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
