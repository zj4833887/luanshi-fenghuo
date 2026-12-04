extends Node

const PLAYER := preload("res://game/scenes/characters/player.tscn")
const OWNER_ID := 31
const ESCORT_SCENE := preload("res://game/scenes/objectives/escort_cart.tscn")
const GRANARY_SCENE := preload("res://game/scenes/objectives/granary.tscn")
const MANAGER_SCENE := preload("res://game/scenes/objectives/objective_manager.tscn")

var checks: Array[String] = []
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    BattleAuthority.setup_host()
    player = PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(OWNER_ID, false)
    await get_tree().process_frame
    await get_tree().physics_frame

    await _test_escort_complete()
    await _test_escort_failure()
    await _test_granary_complete()
    await _test_granary_timeout()
    await _test_remote_state_application()
    await _test_manager_escort_chain()
    await _test_manager_granary_chain()

    _finish()

func _test_escort_complete() -> void:
    var cart: Node = ESCORT_SCENE.instantiate()
    get_tree().root.add_child(cart)
    cart.setup(Vector2(400, 620), Vector2(520, 620))
    cart.move_speed = 120.0
    cart.max_health = 500
    cart.health = 500
    player.global_position = Vector2(400, 620)
    var completed := [false]
    cart.escort_completed.connect(func(): completed[0] = true)

    await _wait_physics(1.5)
    _check("escort_moves_with_player", cart.path_progress > 0.0)
    _check("escort_reaches_goal", bool(completed[0]))
    _check("escort_marks_completed", bool(cart.completed) and not bool(cart.failed))
    cart.queue_free()
    await get_tree().process_frame

func _test_escort_failure() -> void:
    var cart: Node = ESCORT_SCENE.instantiate()
    get_tree().root.add_child(cart)
    cart.setup(Vector2(400, 620), Vector2(900, 620))
    cart.max_health = 60
    cart.health = 60
    player.global_position = Vector2(1400, 620)
    var failed := [false]
    cart.escort_failed.connect(func(): failed[0] = true)

    cart.take_damage(25)
    await get_tree().physics_frame
    _check("escort_damage_applied", int(cart.health) == 35)
    cart.take_damage(100)
    await get_tree().physics_frame
    _check("escort_destroyed_fails", bool(failed[0]) and bool(cart.failed))
    _check("escort_zero_health", int(cart.health) == 0)
    cart.queue_free()
    await get_tree().process_frame

func _test_granary_complete() -> void:
    var granary: Node = GRANARY_SCENE.instantiate()
    get_tree().root.add_child(granary)
    granary.global_position = Vector2(1200, 620)
    granary.setup(30.0, 200.0)
    var completed := [false]
    granary.granary_completed.connect(func(): completed[0] = true)

    granary.take_damage(50)
    await get_tree().physics_frame
    _check("granary_damage_adds_burn", granary.burn_progress >= 50.0)
    granary.take_damage(500)
    await get_tree().physics_frame
    _check("granary_burn_completes", bool(completed[0]) and bool(granary.completed))
    _check("granary_durability_zero", int(granary.get_durability()) == 0)
    granary.queue_free()
    await get_tree().process_frame

func _test_granary_timeout() -> void:
    var granary: Node = GRANARY_SCENE.instantiate()
    get_tree().root.add_child(granary)
    granary.global_position = Vector2(1400, 620)
    granary.setup(0.35, 1000.0)
    var failed := [false]
    granary.granary_failed.connect(func(): failed[0] = true)

    await _wait_physics(0.7)
    _check("granary_timeout_fails", bool(failed[0]) and bool(granary.failed))
    _check("granary_timeout_zero", granary.time_left <= 0.0)
    granary.queue_free()
    await get_tree().process_frame

func _test_remote_state_application() -> void:
    var cart: Node = ESCORT_SCENE.instantiate()
    get_tree().root.add_child(cart)
    cart.setup(Vector2(400, 620), Vector2(1200, 620))
    cart.apply_remote_state({
        "progress": 0.5,
        "health": 240,
        "player_near": true,
        "completed": false,
        "failed": false,
    })
    _check("remote_escort_progress", is_equal_approx(float(cart.path_progress), 0.5))
    _check("remote_escort_health", int(cart.health) == 240)
    _check("remote_escort_position", is_equal_approx(cart.global_position.x, 800.0))

    var granary: Node = GRANARY_SCENE.instantiate()
    get_tree().root.add_child(granary)
    granary.setup(60.0, 400.0)
    granary.apply_remote_state({
        "progress": 260.0,
        "max": 400.0,
        "time_left": 42.0,
        "completed": false,
        "failed": false,
    })
    _check("remote_granary_progress", is_equal_approx(float(granary.burn_progress), 260.0))
    _check("remote_granary_time", is_equal_approx(float(granary.time_left), 42.0))
    _check("remote_granary_durability", int(granary.get_durability()) == 140)

    cart.queue_free()
    granary.queue_free()
    await get_tree().process_frame

func _test_manager_escort_chain() -> void:
    var manager: Node = MANAGER_SCENE.instantiate()
    get_tree().root.add_child(manager)
    manager.objective_type = manager.ObjectiveType.ESCORT
    manager.escort_start = Vector2(400, 620)
    manager.escort_end = Vector2(520, 620)
    manager.escort_move_speed = 120.0
    var completed := [false]
    manager.objective_completed.connect(func(): completed[0] = true)
    player.global_position = Vector2(400, 620)

    await _wait_physics(1.5)
    _check("manager_escort_completed", bool(completed[0]))
    _check("manager_escort_text", "护送完成" in manager.get_progress_text())
    _check("manager_escort_ratio", is_equal_approx(float(manager.get_progress_ratio()), 1.0))
    manager.queue_free()
    await get_tree().process_frame

func _test_manager_granary_chain() -> void:
    var manager: Node = MANAGER_SCENE.instantiate()
    get_tree().root.add_child(manager)
    manager.objective_type = manager.ObjectiveType.BURN_GRANARY
    manager.burn_position = Vector2(900, 620)
    manager.burn_duration = 30.0
    manager.burn_durability = 150.0
    var completed := [false]
    manager.objective_completed.connect(func(): completed[0] = true)
    await _wait_physics(0.15)

    var granary: Node = null
    for child in manager.get_children():
        if child.has_method("get_durability"):
            granary = child
            break
    _check("manager_granary_spawned", granary != null)
    if granary != null:
        granary.take_damage(500)
        await get_tree().physics_frame
        _check("manager_granary_completed", bool(completed[0]))
        _check("manager_granary_text", "焚粮完成" in manager.get_progress_text())
    manager.queue_free()
    await get_tree().process_frame

func _wait_physics(seconds: float) -> void:
    var end_time := Time.get_ticks_msec() + int(seconds * 1000.0)
    while Time.get_ticks_msec() < end_time:
        await get_tree().physics_frame

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(0 if not "FAIL" in summary else 1)
