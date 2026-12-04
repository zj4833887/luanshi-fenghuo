extends RefCounted

## Runtime for the per-hero passive and variant traits.
##
## `character_database.gd` has always shipped a `passive` and a `variant` block for
## every hero -- 12 distinct effect keys in total -- but nothing ever read them.
## `get_passive_info()` and `get_variant_info()` had exactly one caller between them
## and it was a test. So the data was dead and every hero played identically no
## matter which one you picked.
##
## This turns those keys into real behaviour. Each hero's passive is always active;
## the variant unlocks as a run upgrade and stacks on top.
##
## Every hook is optional and cheap: the player calls these at the few points where
## the effect can matter, and each one early-outs when the hero has no such trait.

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")

## Passive effect keys -> what they do.
##   crit_stack       every kill adds crit chance, resets on taking damage
##   low_hp_dodge     extra dodge chance while below 35% health
##   rage_on_hit      taking damage builds rage faster
##   distance_damage  bow damage scales with distance to the target
##   cooldown_reduction  flat cooldown multiplier
##   armor_break      hits shred the target's armour
const PASSIVE_KEYS := [
    "crit_stack", "low_hp_dodge", "rage_on_hit",
    "distance_damage", "cooldown_reduction", "armor_break",
]
## Variant effect keys -> what they do.
##   execute_low_hp   bonus damage against targets below 30% health
##   low_hp_rescue    revive allies faster / from further away
##   fear_zone        kills scare nearby enemies away briefly
##   execute_range    ranged hits on wounded targets deal bonus damage
##   empty_city       dashing leaves a decoy that draws aggro
##   execute          melee finisher executes below a health threshold
const VARIANT_KEYS := [
    "execute_low_hp", "low_hp_rescue", "fear_zone",
    "execute_range", "empty_city", "execute",
]

const LOW_HEALTH_FRACTION := 0.35
const EXECUTE_FRACTION := 0.30
const CRIT_STACK_MAX := 10
const CRIT_STACK_PER_KILL := 0.03
const FEAR_RADIUS := 260.0
const FEAR_DURATION := 2.0

var passive_key: String = ""
var variant_key: String = ""
var passive_value: float = 0.0
var variant_value: float = 0.0

## Crit stacks accumulated by crit_stack, cleared when the hero is hit.
var crit_stacks: int = 0
## Flat cooldown multiplier contributed by cooldown_reduction.
var cooldown_multiplier: float = 1.0
## Set true once a variant has been unlocked this run.
var variant_unlocked: bool = false

## Builds the runtime for a hero id, reading the authored data.
static func for_character(character_id: String) -> RefCounted:
    var runtime: RefCounted = new()
    var character: Dictionary = CharacterDatabase.get_character(character_id)
    var passive: Dictionary = character.get("passive", {})
    var variant: Dictionary = character.get("variant", {})
    runtime.passive_key = str(passive.get("effect_key", ""))
    runtime.passive_value = float(passive.get("value", 0.0))
    runtime.variant_key = str(variant.get("effect_key", ""))
    runtime.variant_value = float(variant.get("value", 0.0))
    if runtime.passive_key == "cooldown_reduction":
        runtime.cooldown_multiplier = clampf(1.0 - runtime.passive_value, 0.4, 1.0)
    return runtime

func has_passive(key: String) -> bool:
    return passive_key == key

func has_variant(key: String) -> bool:
    return variant_unlocked and variant_key == key

## Called when the hero kills something.
func on_kill() -> void:
    if has_passive("crit_stack"):
        crit_stacks = mini(crit_stacks + 1, CRIT_STACK_MAX)

## Called when the hero takes damage. Resets stacking buffs, as authored.
func on_damaged() -> void:
    if has_passive("crit_stack"):
        crit_stacks = 0

## Extra crit chance from stacks, as a fraction.
func bonus_crit_chance() -> float:
    if not has_passive("crit_stack"):
        return 0.0
    return float(crit_stacks) * CRIT_STACK_PER_KILL * (1.0 if passive_value <= 0.0 else 1.0)

## Extra dodge chance, only while wounded.
func bonus_dodge(health_fraction: float) -> float:
    if not has_passive("low_hp_dodge"):
        return 0.0
    if health_fraction > LOW_HEALTH_FRACTION:
        return 0.0
    return passive_value

## Rage gain multiplier when hit.
func rage_gain_multiplier() -> float:
    if not has_passive("rage_on_hit"):
        return 1.0
    return 1.0 + passive_value

## Damage multiplier from distance for ranged heroes.
func ranged_damage_multiplier(distance: float) -> float:
    if not has_passive("distance_damage"):
        return 1.0
    return 1.0 + passive_value * distance

## Damage multiplier against a wounded target.
func execute_multiplier(target_health_fraction: float) -> float:
    var multiplier := 1.0
    if has_variant("execute_low_hp") and target_health_fraction <= EXECUTE_FRACTION:
        multiplier += variant_value
    if has_variant("execute_range") and target_health_fraction <= EXECUTE_FRACTION:
        multiplier += variant_value
    if has_variant("execute") and target_health_fraction <= variant_value:
        # Melee finisher: instant kill below the authored threshold.
        multiplier += 100.0
    return multiplier

## Armour shred applied to a target on hit, as a fraction of its armour.
func armor_break_fraction() -> float:
    if not has_passive("armor_break"):
        return 0.0
    return passive_value

## Whether a kill should scare nearby enemies.
func should_fear_on_kill() -> bool:
    return has_variant("fear_zone")

func fear_radius() -> float:
    return FEAR_RADIUS

func fear_duration() -> float:
    return FEAR_DURATION if variant_value <= 0.0 else variant_value

## Whether dashing should leave a decoy.
func should_leave_decoy() -> bool:
    return has_variant("empty_city")

## Revive reach multiplier (variant low_hp_rescue).
func revive_reach_multiplier() -> float:
    if not has_variant("low_hp_rescue"):
        return 1.0
    return 1.0 + variant_value

## Unlocks the variant. Called when the run grants it.
func unlock_variant() -> void:
    variant_unlocked = true

## Snapshot for HUD/debug, and what tests assert against.
func describe() -> Dictionary:
    return {
        "passive": passive_key,
        "passive_value": passive_value,
        "variant": variant_key,
        "variant_value": variant_value,
        "variant_unlocked": variant_unlocked,
        "crit_stacks": crit_stacks,
        "cooldown_multiplier": cooldown_multiplier,
    }
