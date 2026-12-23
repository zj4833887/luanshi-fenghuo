extends Node

## Guards the crowd-pressure rules: only two enemies may commit to a swing,
## the rest peel into a flank, the wind-up locks facing, and difficulty raises
## pressure without touching health or damage.

const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")

var _total := 0
var _failed := 0
var _host: Node2D
var _player: Node2D

class DummyPlayer:
    extends Node2D

    var depth_offset: float = 0.0
    var current_health: int = 1000

    func take_damage(amount: int, _source_position: Vector2 = Vector2.ZERO) -> void:
        current_health = maxi(current_health - amount, 0)

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    _host = Node2D.new()
    add_child(_host)
    _player = DummyPlayer.new()
    _player.add_to_group("players")
    _host.add_child(_player)
    _player.global_position = Vector2(0.0, 500.0)

    _check_attack_slot_cap()
    await _check_third_attacker_flanks()
    await _check_flank_depth_lane()
    await _check_windup_locks_facing()
    _check_difficulty_pressure()

    GameState.selected_difficulty = 2
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_attack_slot_cap() -> void:
    var first := _make_enemy(Vector2(50.0, 500.0))
    var second := _make_enemy(Vector2(-50.0, 500.0))
    var third := _make_enemy(Vector2(40.0, 500.0))
    first.target = _player
    second.target = _player
    third.target = _player
    first.set("_attack_windup_left", 99.0)
    second.set("_attack_windup_left", 99.0)
    _check("third_attacker_denied", not bool(third.call("_has_attack_slot")))
    second.set("_attack_windup_left", 0.0)
    _check("slot_reopens_after_swing", bool(third.call("_has_attack_slot")))
    first.free()
    second.free()
    third.free()
    await _step(1)

func _check_third_attacker_flanks() -> void:
    var first := _make_enemy(Vector2(50.0, 500.0))
    var second := _make_enemy(Vector2(-50.0, 500.0))
    var third := _make_enemy(Vector2(40.0, 500.0))
    first.target = _player
    second.target = _player
    third.target = _player
    first.set("_attack_windup_left", 99.0)
    second.set("_attack_windup_left", 99.0)
    first.set("depth_offset", -200.0)
    second.set("depth_offset", -200.0)
    third.set("depth_offset", 0.0)
    third.set("attack_timer", 0.0)
    await _step(2)
    _check("blocked_attacker_holds_flank", bool(third.call("is_holding_flank")))
    _check("flank_hold_timer_runs", float(third.get("_hold_flank_timer")) > 0.5)
    first.free()
    second.free()
    third.free()
    await _step(1)

func _check_flank_depth_lane() -> void:
    var first := _make_enemy(Vector2(50.0, 500.0))
    var second := _make_enemy(Vector2(-50.0, 500.0))
    var flanker := _make_enemy(Vector2(40.0, 500.0))
    first.target = _player
    second.target = _player
    flanker.target = _player
    first.set("_attack_windup_left", 99.0)
    second.set("_attack_windup_left", 99.0)
    first.set("depth_offset", -200.0)
    second.set("depth_offset", -200.0)
    flanker.set("depth_offset", 0.0)
    flanker.set("attack_timer", 0.0)
    flanker.set("_flank_depth_bias", 1.0)
    await _step(40)
    _check("flanker_takes_side_lane", float(flanker.get("depth_offset")) > 40.0)
    first.free()
    second.free()
    flanker.free()
    await _step(1)

func _check_windup_locks_facing() -> void:
    var attacker := _make_enemy(Vector2(100.0, 500.0))
    attacker.target = _player
    await _step(1)
    _check("faces_target_before_windup", int(attacker.get("facing")) == -1)
    _player.global_position = Vector2(400.0, 500.0)
    attacker.call("_begin_attack_windup")
    attacker.call("_tick_attack_windup", 0.016)
    _check("facing_locked_during_windup", int(attacker.get("facing")) == -1)
    _check("windup_exposes_timer", float(attacker.get("_attack_windup_left")) > 0.0)
    attacker.free()
    _player.global_position = Vector2(0.0, 500.0)
    await _step(1)

func _check_difficulty_pressure() -> void:
    var probe := _make_enemy(Vector2(120.0, 500.0))
    GameState.selected_difficulty = 1
    var calm_windup := float(probe.call("_effective_windup"))
    var calm_interval := float(probe.call("_aggression_interval_scale"))
    GameState.selected_difficulty = 5
    var hard_windup := float(probe.call("_effective_windup"))
    var hard_interval := float(probe.call("_aggression_interval_scale"))
    _check("hard_shortens_windup", hard_windup < calm_windup)
    _check("hard_retries_sooner", hard_interval < calm_interval)
    _check("windup_still_readable", hard_windup >= 0.18)
    probe.free()
    await _step(1)

func _make_enemy(position_value: Vector2) -> Node2D:
    var enemy: Node2D = ENEMY_SCENE.instantiate()
    enemy.set("gravity", 0.0)
    enemy.set("move_speed", 0.0)
    _host.add_child(enemy)
    enemy.global_position = position_value
    enemy.set("depth_offset", 0.0)
    return enemy

func _step(frames: int) -> void:
    for _i in frames:
        await get_tree().physics_frame

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
