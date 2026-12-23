extends Node

const PLAYER := preload("res://game/scenes/characters/player.tscn")

var _checks: Array[String] = []
var _failed: int = 0
var _roll_started_count: int = 0
var _player: Node

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    _player = PLAYER.instantiate()
    get_tree().root.add_child(_player)
    _player.global_position = Vector2(500.0, 600.0)
    _player.set("gravity", 0.0)
    _player.setup_network_owner(1, true)
    _player.roll_started.connect(_on_roll_started)
    await _physics_frames(3)

    var base_scale: Vector2 = _player.get("_base_sprite_scale")
    var start_x: float = float(_player.global_position.x)
    Input.action_press("dash")
    await _physics_frames(1)
    Input.action_release("dash")
    await _physics_frames(1)

    _check("roll_starts", bool(_player.get("is_dashing")), "is_dashing should be true")
    _check(
        "roll_invulnerable",
        float(_player.get("invulnerable_time_left")) > 0.0,
        "invulnerable_time_left should be positive"
    )
    var health_before: int = int(_player.get("current_health"))
    BattleAuthority.request_player_damage(1, 25, _player.global_position)
    await _physics_frames(1)
    _check(
        "roll_blocks_damage",
        int(_player.get("current_health")) == health_before,
        "health %d -> %d" % [health_before, int(_player.get("current_health"))]
    )
    await _physics_frames(12)
    _check(
        "roll_moves_forward",
        bool(_player.get("is_dashing"))
            and float(_player.global_position.x) - start_x >= 150.0,
        "is_dashing=%s x moved %.1f" % [
            str(_player.get("is_dashing")),
            float(_player.global_position.x) - start_x
        ]
    )

    var ended := await _wait_until(func() -> bool: return not bool(_player.get("is_dashing")), 2.0)
    _check("roll_finishes", ended, "roll did not end")
    _check("roll_not_dashing_after", not bool(_player.get("is_dashing")), "is_dashing should be false")
    _check("roll_cooldown_active", not bool(_player.get("can_dash")), "can_dash should be false")

    var sprite: Sprite2D = _player.get_node("Sprite2D") as Sprite2D
    _check(
        "sprite_scale_restored",
        sprite.scale.distance_to(base_scale) < 0.01,
        "scale=%s base=%s" % [sprite.scale, base_scale]
    )

    Input.action_press("dash")
    await _physics_frames(2)
    Input.action_release("dash")
    _check("cooldown_blocks_roll", not bool(_player.get("is_dashing")), "rolled during cooldown")
    _check("cooldown_flag_false", not bool(_player.get("can_dash")), "can_dash should stay false")

    var ready_again := await _wait_until(func() -> bool: return bool(_player.get("can_dash")), 2.0)
    _check("cooldown_recovers", ready_again, "can_dash did not recover")

    _player.set("depth_offset", 0.0)
    _player.set("_depth_target", 0.0)
    await _physics_frames(1)
    Input.action_press("move_up")
    Input.action_press("dash")
    await _physics_frames(1)
    Input.action_release("dash")
    await _physics_frames(6)
    Input.action_release("move_up")
    _check(
        "diagonal_roll_depth",
        absf(float(_player.get("_depth_target"))) > 1.0 or absf(float(_player.get("depth_offset"))) > 1.0,
        "depth_target=%.1f depth=%.1f" % [
            float(_player.get("_depth_target")), float(_player.get("depth_offset"))
        ]
    )

    _check("roll_started_signal", _roll_started_count >= 1, "count=%d" % _roll_started_count)
    _finish()

func _on_roll_started(_direction: int) -> void:
    _roll_started_count += 1

func _physics_frames(count: int) -> void:
    for _i in count:
        await get_tree().physics_frame

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return false

func _check(label: String, ok: bool, detail: String = "") -> void:
    if ok:
        _checks.append("%s:PASS" % label)
        print("RESULT %s:PASS" % label)
    else:
        _failed += 1
        _checks.append("%s:FAIL(%s)" % [label, detail])
        print("RESULT %s:FAIL(%s)" % [label, detail])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
