extends Node

## Boss health must follow squad size. Authored values are the solo tuning, so
## a full 4-person room used to delete a boss in about a quarter of the time and
## the finale stopped reading as a finale. Solo has to stay byte-identical.

const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const BossScript := preload("res://game/scripts/enemies/boss_generic.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    var base: Node = await _fresh_boss("zhangjiao")
    var base_health := int(base.maximum_health)
    var base_interval := float(base.call("get_skill_interval"))
    _check("base_health_positive", base_health > 0)
    base.queue_free()
    await get_tree().process_frame

    # Solo is the authored tuning: apply_squad_size(1) must not touch anything.
    var solo: Node = await _fresh_boss("zhangjiao")
    solo.call("apply_squad_size", 1)
    _check("solo_health_unchanged", int(solo.maximum_health) == base_health)
    _check("solo_current_unchanged", int(solo.current_health) == base_health)
    _check("solo_interval_unchanged",
        is_equal_approx(float(solo.call("get_skill_interval")), base_interval))
    solo.queue_free()
    await get_tree().process_frame

    # Each squad size gets its own boss: the scaling is one-shot per configure,
    # which is exactly what keeps a late-join refresh from compounding it.
    var duo: Node = await _fresh_boss("zhangjiao")
    duo.call("apply_squad_size", 2)
    var duo_health := int(duo.maximum_health)
    _check("duo_health_up", duo_health > base_health)
    _check("duo_current_matches_max", int(duo.current_health) == duo_health)
    duo.call("apply_squad_size", 4)
    _check("second_call_is_noop", int(duo.maximum_health) == duo_health)
    duo.queue_free()
    await get_tree().process_frame

    var quad: Node = await _fresh_boss("zhangjiao")
    quad.call("apply_squad_size", 4)
    var quad_health := int(quad.maximum_health)
    _check("quad_health_above_duo", quad_health > duo_health)
    _check("quad_within_cap",
        quad_health <= int(ceil(float(base_health) * BossScript.MAX_BOSS_SQUAD_MULTIPLIER)))
    var quad_interval := float(quad.call("get_skill_interval"))
    _check("quad_interval_faster", quad_interval < base_interval)
    _check("quad_interval_floor",
        quad_interval >= base_interval * BossScript.MIN_ABILITY_RAMP_FLOOR - 0.001)
    quad.queue_free()
    await get_tree().process_frame

    # A bigger squad must never mean a weaker boss.
    var monotonic := true
    var previous := base_health
    for players in range(2, 9):
        var probe: Node = await _fresh_boss("zhangjiao")
        probe.call("apply_squad_size", players)
        if int(probe.maximum_health) < previous:
            monotonic = false
        previous = int(probe.maximum_health)
        probe.queue_free()
        await get_tree().process_frame
    _check("health_monotonic_in_squad", monotonic)

    # Difficulty and squad stack: both applied must beat either alone.
    var stacked: Node = await _fresh_boss("zhangjiao")
    stacked.call("apply_run_difficulty", 5)
    var diff_only := int(stacked.maximum_health)
    _check("difficulty_scaled", diff_only > base_health)
    stacked.call("apply_squad_size", 4)
    _check("squad_after_difficulty", int(stacked.maximum_health) > diff_only)
    stacked.queue_free()
    await get_tree().process_frame

    # A second boss in the same wave (颜良文丑) scales the same way.
    var lvbu: Node = await _fresh_boss("lvbu")
    var lvbu_base := int(lvbu.maximum_health)
    lvbu.call("apply_squad_size", 4)
    _check("second_boss_scales", int(lvbu.maximum_health) > lvbu_base)
    lvbu.queue_free()
    await get_tree().process_frame

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL %s" % label)
    else:
        print("PASS %s" % label)

## A boss with authored stats, ready to have scaling applied exactly once.
func _fresh_boss(boss_id: String):
    var boss = BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure(boss_id)
    await get_tree().process_frame
    return boss



