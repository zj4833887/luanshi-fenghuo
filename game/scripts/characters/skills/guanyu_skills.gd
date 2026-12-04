extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("guanyu")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    match str(skill.get("key", "")):
        "sweep":
            SkillEffects.apply_damage_cone(player, float(skill.get("range", 150.0)), amount)
        "charge":
            SkillEffects.apply_dash_damage(player, float(skill.get("range", 240.0)), 56.0, amount)
        "taunt":
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), float(skill.get("range", 180.0)), amount)
            SkillEffects.apply_taunt(player, float(skill.get("range", 180.0)))
            SkillEffects.apply_shield(player, SkillEffects.shield_amount(player, 0.1))
        "recover":
            SkillEffects.apply_heal(player, SkillEffects.heal_amount(player, 0.18))
        _:
            return false
    return true
