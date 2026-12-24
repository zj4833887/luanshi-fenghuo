extends Node

## Regression for the roll-read -> counter-attack -> enemy-recovery loop.
## Rolling through a committed enemy swing opens a short counter window, the
## counter strike lands harder than a normal swing, and the enemy that just
## swung is briefly open instead of instantly chaining a second attack.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")

const WATCHDOG_SECONDS := 40.0

var scene: Node
var player: Node
var checks: Array[String] = []
var failed: int = 0
var _finished: bool = false

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    scene = BATTLE.instantiate()
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene

    # The scene's own spawner would flood the arena with live attackers, which
    # makes measured damage non-deterministic.
    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.queue_free()

    await get_tree().physics_frame
    await get_tree().physics_frame

    player = scene.get("player")
    _check("player_spawned", player != null)
    if player == null:
        _finish()
        return

    get_tree().create_timer(WATCHDOG_SECONDS, true, false, true).timeout.connect(_on_watchdog)

    var baseline := _spawn_dummy(Vector2(float(player.facing) * 48.0, 0.0))
    await get_tree().physics_frame
    var baseline_hp: int = int(baseline.get("current_health"))
    await _press("attack")
    var normal_damage: int = baseline_hp - int(baseline.get("current_health"))
    _check("baseline_damage_landed", normal_damage > 0)
    await _wait_until(func() -> bool: return bool(player.get("can_attack")), 3.0)

    var threat := _spawn_dummy(Vector2(float(player.facing) * 48.0, 0.0))
    threat.set("attack_timer", 0.0)
    threat.set("attack_interval", 0.6)
    var windup_started: bool = await _wait_until(
        func() -> bool: return float(threat.get("_attack_windup_left")) > 0.0, 3.0
    )
    _check("enemy_committed_to_windup", windup_started)

    await _press("dash")
    # The read is judged as the roll starts; the reward window only opens when
    # the roll lands, so both assertions wait until the dash has fully ended.
    await _wait_until(func() -> bool: return not bool(player.get("is_dashing")), 2.0)
    _check("roll_opens_counter_window", bool(player.get("_counter_ready")))
    _check("counter_window_timed", float(player.get("_counter_window_left")) > 0.0)

    player.global_position = threat.global_position - Vector2(float(player.facing) * 48.0, 0.0)
    await get_tree().physics_frame
    var counter_hp: int = int(threat.get("current_health"))
    await _press("attack")
    var counter_damage: int = counter_hp - int(threat.get("current_health"))
    _check("counter_damage_landed", counter_damage > 0)
    _check("counter_hits_harder", counter_damage > normal_damage)
    _check("counter_consumed", not bool(player.get("_counter_ready")))

    var saw_recovery: bool = await _wait_until(
        func() -> bool: return float(threat.get("_recovery_left")) > 0.0, 3.0
    )
    _check("enemy_enters_recovery", saw_recovery)
    _check(
        "recovery_delays_next_swing",
        float(threat.get("attack_timer")) >= float(threat.get("recovery_time")) * 0.5
    )
    _finish()

func _spawn_dummy(offset: Vector2) -> Node:
    var enemy := ENEMY.instantiate()
    enemy.set("maximum_health", 1000000)
    scene.add_child(enemy)
    enemy.global_position = player.global_position + offset
    enemy.set("depth_offset", player.get("depth_offset"))
    enemy.set("_depth_target", player.get("depth_offset"))
    enemy.set("move_speed", 0.0)
    enemy.set("attack_timer", 999.0)
    return enemy

func _press(action: String) -> void:
    Input.action_press(action)
    await get_tree().physics_frame
    Input.action_release(action)
    await get_tree().physics_frame
    await get_tree().physics_frame

## Measured in wall-clock time on purpose: a landed hit drops Engine.time_scale
## during hit-stop, and a delta-accumulated timeout would stretch 25x longer and
## look like the test hung.
func _wait_until(condition: Callable, timeout: float) -> bool:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        if condition.call():
            return true
        await get_tree().process_frame
    return condition.call()

func _on_watchdog() -> void:
    if _finished:
        return
    _check("watchdog_not_tripped", false)
    _finish()

func _check(label: String, ok: bool) -> void:
    if not ok:
        failed += 1
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    if _finished:
        return
    _finished = true
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    print("RESULT " + " ".join(checks))
    get_tree().quit(1 if failed > 0 else 0)
