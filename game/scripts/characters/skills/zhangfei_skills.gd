extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("zhangfei")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var radius := float(skill.get("range", 150.0))
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    match str(skill.get("key", "")):
        "roar":
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), radius, amount)
            for enemy in SkillEffects.enemies_in_radius(player, radius):
                SkillEffects.apply_slow(enemy, 0.35, 2.0)
        "stomp":
            SkillEffects.apply_dash(player, 80.0)
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), radius, amount)
            for enemy in SkillEffects.enemies_in_radius(player, radius):
                SkillEffects.apply_stun(enemy, 0.8)
        "shield":
            SkillEffects.apply_shield(player, SkillEffects.shield_amount(player, 0.25))
        "taunt":
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), radius, amount)
            SkillEffects.apply_taunt(player, radius, 2.5)
        _:
            return false
    return true
