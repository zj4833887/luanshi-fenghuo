extends Node

## Guards that co-op waves scale with squad size. Authored wave counts are
## tuned for one hero; without this a 4-person room split the same four
## enemies and co-op was easier than solo, which is backwards for a game whose
## headline feature is 4-player co-op.

const Director := preload("res://game/scripts/campaign/level_wave_director.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # Solo must be untouched: authored counts are the solo tuning.
    for count in [1, 2, 4, 6, 9]:
        _check("solo_keeps_%d" % count, Director._scale_count(count, 1) == count)
    _check("solo_ratio", is_equal_approx(Director._squad_ratio(1), 1.0))

    # Two heroes add pressure, but a 1-enemy wave must not double.
    _check("duo_scales_4", Director._scale_count(4, 2) == 6)
    _check("duo_small_wave_grows_gently", Director._scale_count(1, 2) <= 2)
    _check("duo_never_shrinks", Director._scale_count(4, 2) > 4)

    # Full squad: roughly 2.3x, capped, and never fewer than authored.
    var quad := Director._scale_count(4, 4)
    _check("quad_scales_4", quad == 9)
    _check("quad_ratio_capped", Director._squad_ratio(4) <= Director.MAX_SQUAD_MULTIPLIER)
    _check("quad_ratio_above_solo", Director._squad_ratio(4) > 2.0)

    # Oversized rooms must not melt the frame.
    _check("eight_player_capped", Director._scale_count(4, 8) <= int(ceil(4.0 * Director.MAX_SQUAD_MULTIPLIER)))
    _check("zero_count_stays_zero", Director._scale_count(0, 4) == 0)
    _check("negative_count_stays", Director._scale_count(-3, 4) == -3)

    # Monotonic: more heroes never means fewer enemies.
    var previous := 0
    var monotonic := true
    for players in range(1, 9):
        var scaled := Director._scale_count(6, players)
        if scaled < previous:
            monotonic = false
        previous = scaled
    _check("monotonic_in_squad_size", monotonic)

    # Spawn cadence has to stay readable at full squad.
    var director: Node = Director.new()
    add_child(director)
    _check("count_ratio_method", director.has_method("count_ratio"))
    var ratio: float = director.call("count_ratio")
    _check("count_ratio_finite", ratio >= 1.0)
    director.queue_free()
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
