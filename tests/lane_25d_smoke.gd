extends SceneTree

## Headless smoke test for the standalone 2.5D lane prototype.
## Verifies depth movement, an in-depth hit and an out-of-depth miss.

const PROTOTYPE_SCENE := "res://game/scenes/prototype/lane_25d.tscn"

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed := load(PROTOTYPE_SCENE) as PackedScene
    if packed == null:
        _fail("prototype scene missing")
        return

    var lane := packed.instantiate()
    root.add_child(lane)
    await process_frame

    var dummies: Array = lane.dummies
    if dummies.size() < 2:
        _fail("expected at least two dummies")
        return

    var first: Dictionary = dummies[0]
    var second: Dictionary = dummies[1]
    var first_pos: Vector2 = first["position"]
    var second_pos: Vector2 = second["position"]

    lane.player_position = Vector2(first_pos.x - 60.0, first_pos.y)
    lane.player_facing = 1
    lane._player_attack()
    var first_hp := int(first["health"])

    lane.player_attack_cooldown = 0.0
    lane.player_position = Vector2(second_pos.x - 60.0, second_pos.y + 200.0)
    lane._player_attack()
    var second_hp := int(second["health"])

    var depth_before: float = lane.player_position.y
    lane.player_position.y = 870.5
    lane._clamp_player_position()
    var depth_after: float = lane.player_position.y

    var ok := first_hp < 100 and second_hp == 100 and absf(depth_after - 870.5) < 0.01
    if not ok:
        _fail("depth=%s first_hp=%d second_hp=%d" % [str(depth_after), first_hp, second_hp])
        return

    print("LANE_25D_SMOKE_OK depth=%.1f first_hp=%d second_hp=%d moved_from=%.1f" % [
        depth_after, first_hp, second_hp, depth_before
    ])
    quit(0)

func _fail(reason: String) -> void:
    push_error("LANE_25D_SMOKE_FAIL " + reason)
    quit(1)
