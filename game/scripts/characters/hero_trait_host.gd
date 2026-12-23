extends Node

## Hosts a hero's passive/variant traits as a child of the player, so the trait
## system needs no edit to `player.gd` (a file another agent is actively editing).
##
## The controller attaches this after spawning the local player; anything that
## needs a trait asks the player for this node:
##
##     var traits := player.get_node_or_null("HeroTraits")
##     if traits != null and traits.has_method("bonus_crit_chance"):
##         crit += traits.call("bonus_crit_chance")
##
## Keeping it a separate node also means traits survive `apply_character_data()`
## resets and can be swapped when the run unlocks a variant.

const HeroTraits := preload("res://game/scripts/characters/hero_traits.gd")
const CharacterDatabaseRef := preload("res://game/scripts/characters/character_database.gd")

var traits: RefCounted = null
var character_id: String = ""

func setup(hero_id: String) -> void:
    character_id = hero_id
    traits = HeroTraits.for_character(hero_id)

func has_traits() -> bool:
    return traits != null

## Forwards every hook so callers do not have to null-check `traits`.
func bonus_crit_chance() -> float:
    return float(traits.call("bonus_crit_chance")) if traits != null else 0.0

func bonus_dodge(health_fraction: float) -> float:
    return float(traits.call("bonus_dodge", health_fraction)) if traits != null else 0.0

func rage_gain_multiplier() -> float:
    return float(traits.call("rage_gain_multiplier")) if traits != null else 1.0

func ranged_damage_multiplier(distance: float) -> float:
    return float(traits.call("ranged_damage_multiplier", distance)) if traits != null else 1.0

func execute_multiplier(target_health_fraction: float) -> float:
    return float(traits.call("execute_multiplier", target_health_fraction)) if traits != null else 1.0

func armor_break_fraction() -> float:
    return float(traits.call("armor_break_fraction")) if traits != null else 0.0

func cooldown_multiplier() -> float:
    return float(traits.get("cooldown_multiplier")) if traits != null else 1.0

func should_fear_on_kill() -> bool:
    return bool(traits.call("should_fear_on_kill")) if traits != null else false

func should_leave_decoy() -> bool:
    return bool(traits.call("should_leave_decoy")) if traits != null else false

func revive_reach_multiplier() -> float:
    return float(traits.call("revive_reach_multiplier")) if traits != null else 1.0

func on_kill() -> void:
    if traits != null:
        traits.call("on_kill")

func on_damaged() -> void:
    if traits != null:
        traits.call("on_damaged")

## Unlocks the hero's variant. Treasure rooms call this.
func unlock_variant() -> bool:
    if traits == null:
        return false
    if bool(traits.get("variant_unlocked")):
        return false
    traits.call("unlock_variant")
    return true

func variant_unlocked() -> bool:
    return bool(traits.get("variant_unlocked")) if traits != null else false

func variant_name() -> String:
    if traits == null or not variant_unlocked():
        return ""
    var data: Dictionary = CharacterDatabaseRef.get_character(character_id)
    return str(data.get("variant", {}).get("name", ""))

## Snapshot for the HUD and tests.
func describe() -> Dictionary:
    if traits == null:
        return {}
    return traits.call("describe")
