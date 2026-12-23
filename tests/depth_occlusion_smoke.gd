extends Node

## Depth dressing has to do two things at once: put props at real depths so the
## player can walk behind them, and never let a prop swallow the hero. This test
## drives a hero behind a near prop and asserts the prop fades, then walks the
## hero in front of it and asserts the prop returns to full opacity.

const DepthDressingScript := preload("res://game/scripts/environment/depth_dressing.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    var dressing: Node2D = DepthDressingScript.new()
    dressing.name = "DepthDressing"
    add_child(dressing)
    dressing.call("rebuild", 0.0, 1400.0, 670.0, 4242)
    await get_tree().process_frame

    var props := dressing.get_children()
    _check("props_built", props.size() >= 4)
    var probe: Node2D = null
    for child in props:
        if child.has_meta("bounds") and (child as Node2D).z_index > 0:
            probe = child as Node2D
            break
    _check("has_bounds_meta", probe != null)
    if probe == null:
        _finish()
        return
    var bounds: Rect2 = probe.get_meta("bounds")
    _check("bounds_nonzero", bounds.size.x > 20.0 and bounds.size.y > 20.0)
    _check("base_alpha_meta", probe.has_meta("base_alpha"))

    var hero := _hero()
    # Stand the hero one z-step behind the prop with their chest inside its
    # bbox. Feet sit at the bbox centre + probe height, because the occlusion
    # check samples the chest, not the boots.
    var inside := probe.to_global(bounds.get_center())
    hero.global_position = inside + Vector2(0.0, 46.0)
    hero.z_index = probe.z_index - 1
    for _i in range(24):
        await get_tree().process_frame
    var faded := probe.modulate.a
    _check("occluder_fades", faded < 0.6)

    # Move the hero in front of the prop: it must come back.
    hero.z_index = probe.z_index + 1
    for _i in range(30):
        await get_tree().process_frame
    _check("occluder_restores", probe.modulate.a > 0.9)

    hero.queue_free()
    _finish()

func _hero() -> Node2D:
    var hero := Node2D.new()
    hero.name = "ProbeHero"
    hero.z_index = 0
    hero.add_to_group("players")
    add_child(hero)
    return hero

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)
