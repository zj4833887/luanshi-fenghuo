extends Node

const TELEGRAPH := preload("res://game/scripts/vfx/boss_telegraph.gd")

var checks: Array[String] = []
var fired_count: int = 0

func _ready() -> void:
    _check_auto(Color(1.0, 0.2, 0.12, 0.55), "heavy")
    _check_auto(Color(1.0, 0.58, 0.12, 0.55), "charge")
    _check_auto(Color(0.55, 0.78, 1.0, 0.5), "spell")
    _check_auto(Color(0.24, 0.94, 0.90, 0.5), "safe")
    _check_explicit_danger()
    _check_line_api()
    _check_pulse_order()
    _check_ring_closes()
    await _check_signal_once()
    _finish()

func _new_telegraph(tint: Color) -> Node2D:
    var node := Node2D.new()
    node.set_script(TELEGRAPH)
    node.set("color", tint)
    node.set("radius", 120.0)
    node.set("duration", 1.0)
    add_child(node)
    return node

func _check_auto(tint: Color, expected: String) -> void:
    var node := _new_telegraph(tint)
    _check("auto_%s" % expected, str(node.call("get_danger")) == expected)
    node.queue_free()

func _check_explicit_danger() -> void:
    var node := _new_telegraph(Color(0.2, 0.9, 0.9, 0.5))
    node.call("set_danger", "heavy")
    _check("explicit_danger_wins", str(node.call("get_danger")) == "heavy")
    node.call("set_danger", "not_a_danger")
    _check("invalid_danger_falls_back", str(node.call("get_danger")) == "safe")
    node.queue_free()

func _check_line_api() -> void:
    var node := _new_telegraph(Color(1.0, 0.56, 0.1, 0.6))
    node.set("shape_type", 1)
    node.set("length", 360.0)
    node.set("thickness", 64.0)
    _check("line_shape_kept", int(node.get("shape_type")) == 1)
    _check("line_danger_charge", str(node.call("get_danger")) == "charge")
    node.queue_free()

func _check_pulse_order() -> void:
    var heavy := _new_telegraph(Color(1.0, 0.1, 0.1, 0.5))
    var spell := _new_telegraph(Color(0.55, 0.3, 1.0, 0.5))
    var safe := _new_telegraph(Color(0.2, 0.9, 0.9, 0.5))
    _check("charge_faster_than_heavy", 5.0 > float(heavy.call("get_pulse_hz")))
    _check(
        "heavy_faster_than_spell",
        float(heavy.call("get_pulse_hz")) > float(spell.call("get_pulse_hz"))
    )
    _check(
        "spell_faster_than_safe",
        float(spell.call("get_pulse_hz")) > float(safe.call("get_pulse_hz"))
    )
    heavy.queue_free()
    spell.queue_free()
    safe.queue_free()

func _check_ring_closes() -> void:
    var node := _new_telegraph(Color(1.0, 0.1, 0.1, 0.5))
    node.set("duration", 4.0)
    var start: float = node.call("get_outer_ring_radius")
    node.set("_elapsed", 3.4)
    var late: float = node.call("get_outer_ring_radius")
    _check("ring_starts_outside_hit_area", start > 120.0)
    _check("ring_closes_to_hit_area", late < start and late < 128.0)
    _check("countdown_decreases", float(node.call("get_remaining_ratio")) < 0.2)
    node.queue_free()

func _check_signal_once() -> void:
    var node := _new_telegraph(Color(1.0, 0.1, 0.1, 0.5))
    # Headless rendering can drop to a handful of frames per second, so use a
    # short wind-up and a generous wall-clock wait instead of assuming 60 fps.
    node.set("duration", 0.05)
    node.connect("telegraph_finished", func() -> void: fired_count += 1)
    await get_tree().create_timer(0.8, true, false, true).timeout
    _check("signal_fired_once", fired_count == 1)

func _check(name: String, passed: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if passed else "FAIL"])

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with("FAIL"):
            failed += 1
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    for entry in checks:
        print(entry)
    get_tree().quit(0 if failed == 0 else 1)
