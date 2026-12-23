extends Node

## Proves the player really walks on a 2.5D depth plane: up/down moves the
## lane, releasing holds the chosen lane, the body stays on the floor, and a
## melee swing only connects with targets standing on the same depth band.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const APPROACH_X := 40.0

class DepthDummy:
    extends Node2D
    var depth_offset: float = 0.0

var _checks: Array[String] = []
var _failed: int = 0
var _scene: Node
var _player: Node
var _base_sprite_y: float = 0.0

func _ready() -> void:
    await get_tree().process_frame
    _scene = BATTLE.instantiate()
    _scene.set("chapter_id", "chapter1")
    _scene.set("level_id", "c1_camp")
    _scene.set("level_type", "battle")
    _scene.set("objective_type", "survive")
    _scene.set("is_boss_level", false)
    _scene.set("difficulty", 1)
    _scene.set("selected_character", "guanyu")
    get_tree().root.add_child(_scene)
    get_tree().current_scene = _scene
    await get_tree().create_timer(0.9).timeout

    _player = _scene.get("player")
    if _player == null:
        _check("player_spawned", false, "scene.player is null")
        _finish()
        return

    _check("player_local", bool(_player.is_local_player), "is_local_player should be true")
    _check("depth_band_wide", float(_player.depth_limit) >= 110.0, "depth_limit too small")
    var sprite: Sprite2D = _player.get_node("Sprite2D") as Sprite2D
    _base_sprite_y = sprite.position.y

    var floor_y: float = _player.global_position.y
    _player.depth_offset = 0.0
    _player.set("_depth_target", 0.0)

    Input.action_press("move_up")
    await _physics_frames(30)
    Input.action_release("move_up")
    await _physics_frames(4)
    _check("up_moves_back", float(_player.depth_offset) < -20.0, "depth=%.1f" % float(_player.depth_offset))

    var held: float = float(_player.depth_offset)
    await _physics_frames(14)
    _check("release_holds_lane", absf(float(_player.depth_offset) - held) < 2.0, "drifted to %.1f" % float(_player.depth_offset))

    Input.action_press("move_down")
    await _physics_frames(46)
    Input.action_release("move_down")
    await _physics_frames(4)
    _check("down_moves_front", float(_player.depth_offset) > 20.0, "depth=%.1f" % float(_player.depth_offset))
    _check(
        "depth_clamped",
        absf(float(_player.depth_offset)) <= float(_player.depth_limit) + 0.5,
        "depth=%.1f limit=%.1f" % [float(_player.depth_offset), float(_player.depth_limit)]
    )
    _check(
        "body_stays_on_floor",
        absf(float(_player.global_position.y) - floor_y) < 3.0,
        "y moved %.1f" % (float(_player.global_position.y) - floor_y)
    )

    await _check_depth_hit_rules()
    _finish()

func _check_depth_hit_rules() -> void:
    _player.facing = 1
    _player.depth_offset = 160.0
    var dummy := DepthDummy.new()
    _scene.add_child(dummy)
    dummy.global_position = _player.global_position + Vector2(APPROACH_X, 0.0)

    dummy.depth_offset = 0.0
    _check("cross_lane_misses", not bool(_player.call("_in_attack_arc", dummy)), "depth gap 160 should miss")
    dummy.depth_offset = 160.0
    _check("same_lane_hits", bool(_player.call("_in_attack_arc", dummy)), "same lane should hit")
    dummy.depth_offset = 225.0
    _check("near_lane_hits", bool(_player.call("_in_attack_arc", dummy)), "gap 65 should hit")
    dummy.depth_offset = 300.0
    _check("far_lane_misses", not bool(_player.call("_in_attack_arc", dummy)), "gap 140 should miss")

    dummy.depth_offset = 160.0
    dummy.global_position = _player.global_position + Vector2(-APPROACH_X, 0.0)
    _check("behind_misses", not bool(_player.call("_in_attack_arc", dummy)), "target behind facing should miss")

    _player.call("_apply_depth_visual")
    var sprite: Sprite2D = _player.get_node("Sprite2D") as Sprite2D
    var expected_shift: float = 160.0 * float(_player.DEPTH_Y_SCALE)
    _check(
        "sprite_shifts_with_depth",
        absf((sprite.position.y - _base_sprite_y) - expected_shift) < 2.0,
        "shift=%.1f expected=%.1f" % [sprite.position.y - _base_sprite_y, expected_shift]
    )

    _player.depth_offset = 0.0
    _player.call("_apply_depth_visual")
    _check("visual_returns_to_lane", absf(sprite.position.y - _base_sprite_y) < 1.0, "sprite y=%.1f" % sprite.position.y)

func _physics_frames(count: int) -> void:
    for _i in count:
        await get_tree().physics_frame

func _check(name: String, ok: bool, detail: String = "") -> void:
    if ok:
        _checks.append("%s:PASS" % name)
    else:
        _failed += 1
        _checks.append("%s:FAIL(%s)" % [name, detail])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
