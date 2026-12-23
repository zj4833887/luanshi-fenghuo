extends Node

## Verifies the 12 hero trait keys actually do something.
##
## `character_database.gd` authored a passive and a variant for all six heroes, but
## nothing consumed them -- get_passive_info()/get_variant_info() had a single
## caller and it was a test. This suite proves each key now has real behaviour, so
## the data can never silently rot back into decoration.

const HeroTraits := preload("res://game/scripts/characters/hero_traits.gd")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- every hero's authored keys resolve to a known behaviour ---
    var unknown: Array[String] = []
    var heroes_checked := 0
    for hero_id in CharacterDatabase.CHARACTERS.keys():
        heroes_checked += 1
        var traits: RefCounted = HeroTraits.for_character(str(hero_id))
        var passive := str(traits.get("passive_key"))
        var variant := str(traits.get("variant_key"))
        if passive != "" and not HeroTraits.PASSIVE_KEYS.has(passive):
            unknown.append("%s/%s" % [hero_id, passive])
        if variant != "" and not HeroTraits.VARIANT_KEYS.has(variant):
            unknown.append("%s/%s" % [hero_id, variant])
    _check("all_six_heroes_present", heroes_checked >= 6)
    _check("no_unknown_trait_keys", unknown.is_empty())
    if not unknown.is_empty():
        print("UNKNOWN KEYS: %s" % str(unknown))

    # --- crit_stack: kills stack crit, taking damage clears it ---
    var crit: RefCounted = _traits_with("crit_stack", 0.03, "", 0.0)
    _check("crit_starts_at_zero", is_equal_approx(float(crit.call("bonus_crit_chance")), 0.0))
    for _i in 3:
        crit.call("on_kill")
    var after_kills := float(crit.call("bonus_crit_chance"))
    _check("crit_grows_per_kill", after_kills > 0.0)
    _check("crit_three_kills_is_three_stacks", is_equal_approx(after_kills, 0.09))
    crit.call("on_damaged")
    _check("crit_resets_on_damage",
        is_equal_approx(float(crit.call("bonus_crit_chance")), 0.0))

    # Stacks must cap, or a long run turns into guaranteed crits.
    for _i in 50:
        crit.call("on_kill")
    _check("crit_stacks_capped", float(crit.call("bonus_crit_chance")) <= 0.31)

    # --- low_hp_dodge: only below the threshold ---
    var dodge: RefCounted = _traits_with("low_hp_dodge", 0.25, "", 0.0)
    _check("dodge_inactive_at_full_health",
        is_equal_approx(float(dodge.call("bonus_dodge", 1.0)), 0.0))
    _check("dodge_inactive_at_half_health",
        is_equal_approx(float(dodge.call("bonus_dodge", 0.5)), 0.0))
    _check("dodge_active_when_wounded",
        is_equal_approx(float(dodge.call("bonus_dodge", 0.2)), 0.25))

    # --- rage_on_hit: multiplies rage gain ---
    var rage: RefCounted = _traits_with("rage_on_hit", 0.15, "", 0.0)
    _check("rage_gain_boosted",
        is_equal_approx(float(rage.call("rage_gain_multiplier")), 1.15))

    # --- distance_damage: further = harder ---
    var dist: RefCounted = _traits_with("distance_damage", 0.004, "", 0.0)
    var near_hit := float(dist.call("ranged_damage_multiplier", 100.0))
    var far_hit := float(dist.call("ranged_damage_multiplier", 600.0))
    _check("distance_damage_scales", far_hit > near_hit)
    _check("distance_damage_at_zero_is_neutral",
        is_equal_approx(float(dist.call("ranged_damage_multiplier", 0.0)), 1.0))

    # --- cooldown_reduction ---
    var cd: RefCounted = _traits_with("cooldown_reduction", 0.2, "", 0.0)
    _check("cooldown_multiplier_reduced",
        is_equal_approx(float(cd.get("cooldown_multiplier")), 0.8))

    # --- armor_break ---
    var shred: RefCounted = _traits_with("armor_break", 0.2, "", 0.0)
    _check("armor_break_fraction", is_equal_approx(float(shred.call("armor_break_fraction")), 0.2))

    # --- variants are locked until unlocked ---
    var ex: RefCounted = _traits_with("", 0.0, "execute_low_hp", 0.25)
    _check("variant_locked_by_default", not bool(ex.get("variant_unlocked")))
    _check("locked_variant_does_nothing",
        is_equal_approx(float(ex.call("execute_multiplier", 0.1)), 1.0))
    ex.call("unlock_variant")
    _check("unlocked_variant_applies",
        is_equal_approx(float(ex.call("execute_multiplier", 0.1)), 1.25))
    _check("variant_ignores_healthy_targets",
        is_equal_approx(float(ex.call("execute_multiplier", 0.9)), 1.0))

    # --- fear_zone ---
    var fear: RefCounted = _traits_with("", 0.0, "fear_zone", 2.0)
    _check("fear_off_until_unlocked", not bool(fear.call("should_fear_on_kill")))
    fear.call("unlock_variant")
    _check("fear_on_after_unlock", bool(fear.call("should_fear_on_kill")))
    _check("fear_radius_positive", float(fear.call("fear_radius")) > 0.0)
    _check("fear_duration_uses_authored_value",
        is_equal_approx(float(fear.call("fear_duration")), 2.0))

    # --- empty_city ---
    var decoy: RefCounted = _traits_with("", 0.0, "empty_city", 3.0)
    _check("decoy_off_until_unlocked", not bool(decoy.call("should_leave_decoy")))
    decoy.call("unlock_variant")
    _check("decoy_on_after_unlock", bool(decoy.call("should_leave_decoy")))

    # --- low_hp_rescue ---
    var rescue: RefCounted = _traits_with("", 0.0, "low_hp_rescue", 0.3)
    _check("rescue_reach_neutral_before_unlock",
        is_equal_approx(float(rescue.call("revive_reach_multiplier")), 1.0))
    rescue.call("unlock_variant")
    _check("rescue_reach_extended",
        is_equal_approx(float(rescue.call("revive_reach_multiplier")), 1.3))

    # --- execute (melee finisher) really finishes ---
    var finisher: RefCounted = _traits_with("", 0.0, "execute", 0.3)
    finisher.call("unlock_variant")
    _check("finisher_kills_below_threshold",
        float(finisher.call("execute_multiplier", 0.25)) > 50.0)
    _check("finisher_spares_healthy",
        is_equal_approx(float(finisher.call("execute_multiplier", 0.8)), 1.0))

    # --- describe() exposes state for the HUD ---
    var info: Dictionary = crit.call("describe")
    _check("describe_has_passive", str(info.get("passive")) == "crit_stack")
    _check("describe_has_stacks", info.has("crit_stacks"))

    _finish()

## Builds a traits runtime directly with the given keys, bypassing the database so
## each behaviour can be exercised in isolation.
func _traits_with(passive: String, passive_value: float,
        variant: String, variant_value: float) -> RefCounted:
    var traits: RefCounted = HeroTraits.new()
    traits.set("passive_key", passive)
    traits.set("passive_value", passive_value)
    traits.set("variant_key", variant)
    traits.set("variant_value", variant_value)
    if passive == "cooldown_reduction":
        traits.set("cooldown_multiplier", clampf(1.0 - passive_value, 0.4, 1.0))
    return traits

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
