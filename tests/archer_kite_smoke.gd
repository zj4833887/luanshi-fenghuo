extends Node

## Guards the archer kite band: it backs off when rushed, holds its preferred
## firing distance, and only closes when the player is far away.

const ARCHER_SCENE := preload("res://game/scenes/enemies/archer.tscn")

var _total := 0
var _failed := 0
var _root: Node2D
var _archer: Node2D
var _target: Node2D

class DummyTarget:
    extends Node2D

    var depth_offset: float = 0.0

func _ready() -> void:
    await get_tree().process_frame
    _root = Node2D.new()
    add_child(_root)
    _target = DummyTarget.new()
    _target.add_to_group("players")
    _root.add_child(_target)
    _archer = ARCHER_SCENE.instantiate()
    _root.add_child(_archer)
    _archer.target = _target

    _place(120.0)
    await _step(30)
    var retreat_distance := _distance()
    _check("archer_retreats_when_rushed", retreat_distance > 150.0)

    _place(240.0)
    await _step(30)
    var hold_distance := _distance()
    _check("archer_holds_preferred_range", hold_distance >= 235.0 and hold_distance <= 245.0)
    _archer.set("attack_timer", 0.0)
    await _step(1)
    _check("archer_shoots_from_band", float(_archer.get("attack_timer")) > 1.0)

    _place(600.0)
    await _step(60)
    var approach_distance := _distance()
    _check("archer_closes_when_far", approach_distance < 560.0 and approach_distance > 300.0)
    _archer.set("attack_timer", 999.0)
    await _step(240)
    var settled_distance := _distance()
    _check("archer_stops_at_band", settled_distance >= 285.0 and settled_distance <= 310.0)

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _place(distance: float) -> void:
    _archer.global_position = Vector2(0.0, 300.0)
    _target.global_position = Vector2(distance, 300.0)
    _archer.set("velocity", Vector2.ZERO)
    _archer.set("depth_offset", 0.0)
    _archer.set("attack_timer", 999.0)

func _step(frames: int) -> void:
    for _i in frames:
        await get_tree().physics_frame

func _distance() -> float:
    return absf(_target.global_position.x - _archer.global_position.x)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL " + label)
