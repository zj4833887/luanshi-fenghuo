extends Node

## Guards the cross-element synergies in item_runtime.gd. Each case uses a
## fresh ItemRuntime and a minimal Node2D stand-in so the test never depends on
## the full player scene.

const ItemRuntime := preload("res://game/scripts/combat/item_runtime.gd")

const SYNERGY_IDS := [
    "steam", "melt", "bulwark", "frost_armor", "shatter",
    "wildfire", "thorn", "avalanche",
]
const SYNERGY_NAMES := {
    "steam": "蒸云",
    "melt": "熔甲",
    "bulwark": "壁垒",
    "frost_armor": "霜甲",
    "shatter": "碎冰",
    "wildfire": "燎原",
    "thorn": "荆棘",
    "avalanche": "崩山",
}

class FakePlayer extends Node2D:
    signal health_changed(current: int, maximum: int)

    var attack_damage: int = 100
    var maximum_health: int = 1000
    var current_health: int = 1000
    var move_speed: float = 300.0
    var attack_cooldown: float = 0.5
    var skill_damage: int = 50
    var ultimate_damage: int = 80
    var network_owner_id: int = 1

var _total: int = 0
var _failed: int = 0

func _ready() -> void:
    _test_steam()
    _test_melt()
    _test_bulwark()
    _test_frost_armor()
    _test_shatter()
    _test_wildfire()
    _test_thorn()
    _test_avalanche()
    _test_bonus_applied_once()
    _test_all_synergies_and_clear()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _test_steam() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "F01", 2)
    _add_copies(runtime, "H01", 2)
    _check("steam_active", runtime.has_synergy("steam"))
    _check("steam_name", _has_only_name(runtime, "蒸云"))
    _check("steam_attack_bonus", player.attack_damage == 111)
    _check_other_synergies_inactive(runtime, "steam")
    _free_case(case)

func _test_melt() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "G01", 2)
    _add_copies(runtime, "F01", 2)
    _check("melt_active", runtime.has_synergy("melt"))
    _check("melt_name", _has_only_name(runtime, "熔甲"))
    _check("melt_attack_bonus", player.attack_damage == 110)
    _check_other_synergies_inactive(runtime, "melt")
    _free_case(case)

func _test_bulwark() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "W01", 2)
    _add_copies(runtime, "E01", 2)
    _check("bulwark_active", runtime.has_synergy("bulwark"))
    _check("bulwark_name", _has_only_name(runtime, "壁垒"))
    _check("bulwark_health_bonus", player.maximum_health == 1100)
    _check("bulwark_current_health", player.current_health == 1100)
    _check_other_synergies_inactive(runtime, "bulwark")
    _free_case(case)

func _test_frost_armor() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "H01", 2)
    _add_copies(runtime, "E01", 2)
    _check("frost_armor_active", runtime.has_synergy("frost_armor"))
    _check("frost_armor_name", _has_only_name(runtime, "霜甲"))
    _check("frost_armor_speed_bonus", is_equal_approx(player.move_speed, 322.0))
    _check_other_synergies_inactive(runtime, "frost_armor")
    _free_case(case)

func _test_shatter() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "G01", 2)
    _add_copies(runtime, "H01", 2)
    _check("shatter_active", runtime.has_synergy("shatter"))
    _check("shatter_name", _has_only_name(runtime, "碎冰"))
    _check("shatter_cooldown_bonus", is_equal_approx(player.attack_cooldown, 0.47))
    _check_other_synergies_inactive(runtime, "shatter")
    _free_case(case)

func _test_wildfire() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "F01", 2)
    _add_copies(runtime, "W01", 2)
    _check("wildfire_active", runtime.has_synergy("wildfire"))
    _check("wildfire_name", _has_only_name(runtime, "燎原"))
    _check("wildfire_attack_bonus", player.attack_damage == 107)
    _check("wildfire_skill_bonus", player.skill_damage == 58)
    _check_other_synergies_inactive(runtime, "wildfire")
    _free_case(case)

func _test_thorn() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "G01", 2)
    _add_copies(runtime, "W01", 2)
    _check("thorn_active", runtime.has_synergy("thorn"))
    _check("thorn_name", _has_only_name(runtime, "荆棘"))
    _check("thorn_health_bonus", player.maximum_health == 1060)
    _check("thorn_current_health", player.current_health == 1060)
    _check_other_synergies_inactive(runtime, "thorn")
    _free_case(case)

func _test_avalanche() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "E01", 2)
    _add_copies(runtime, "G01", 2)
    _check("avalanche_active", runtime.has_synergy("avalanche"))
    _check("avalanche_name", _has_only_name(runtime, "崩山"))
    _check("avalanche_attack_bonus", player.attack_damage == 110)
    _check_other_synergies_inactive(runtime, "avalanche")
    _free_case(case)

func _test_bonus_applied_once() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    _add_copies(runtime, "F01", 2)
    _add_copies(runtime, "H01", 2)
    _check("once_steam_active", runtime.has_synergy("steam"))
    _check("once_attack_after_unlock", player.attack_damage == 111)

    # Push both elements to their stack cap. The synergy is already active, so
    # the 3-piece set bonuses may fire but the steam attack bonus must not.
    _add_copies(runtime, "F01", 3)
    _add_copies(runtime, "H01", 3)
    _check("once_fire_at_cap", runtime.stack_count("F01") == 5)
    _check("once_water_at_cap", runtime.stack_count("H01") == 5)
    _check("once_attack_stable", player.attack_damage == 111)
    _free_case(case)

func _test_all_synergies_and_clear() -> void:
    var case := _make_case()
    var runtime: ItemRuntime = case[0]
    _add_copies(runtime, "G01", 2)
    _add_copies(runtime, "F01", 2)
    _add_copies(runtime, "H01", 2)
    _add_copies(runtime, "W01", 2)
    _add_copies(runtime, "E01", 2)

    for synergy_id in SYNERGY_IDS:
        var id := str(synergy_id)
        _check("all_%s_active" % id, runtime.has_synergy(id))

    var names: Array[String] = runtime.get_active_synergy_names()
    _check("all_names_count", names.size() == SYNERGY_IDS.size())
    for expected in SYNERGY_NAMES.values():
        _check("all_name_%s" % expected, names.has(expected))

    runtime.clear()
    for synergy_id in SYNERGY_IDS:
        var id := str(synergy_id)
        _check("clear_%s_false" % id, not runtime.has_synergy(id))
    var cleared_names: Array[String] = runtime.get_active_synergy_names()
    _check("clear_names_empty", cleared_names.is_empty())
    _check("clear_counts_empty", runtime.get_element_counts().is_empty())
    _free_case(case)

func _make_case() -> Array:
    var player := FakePlayer.new()
    add_child(player)
    var runtime: ItemRuntime = ItemRuntime.new()
    add_child(runtime)
    runtime.setup(player)
    return [runtime, player]

func _free_case(case: Array) -> void:
    var runtime: ItemRuntime = case[0]
    var player: FakePlayer = case[1]
    runtime.free()
    player.free()

func _add_copies(runtime: ItemRuntime, item_id: String, count: int) -> void:
    for _index in range(count):
        runtime.add_item({"id": item_id})

func _has_only_name(runtime: ItemRuntime, expected: String) -> bool:
    var names: Array[String] = runtime.get_active_synergy_names()
    return names.size() == 1 and names[0] == expected

func _check_other_synergies_inactive(runtime: ItemRuntime, active_id: String) -> void:
    for synergy_id in SYNERGY_IDS:
        var other := str(synergy_id)
        if other == active_id:
            continue
        _check("%s_%s_inactive" % [active_id, other], not runtime.has_synergy(other))

func _check(label: String, ok: bool) -> void:
    _total += 1
    if ok:
        print("PASS " + label)
    else:
        _failed += 1
        print("FAIL " + label)
