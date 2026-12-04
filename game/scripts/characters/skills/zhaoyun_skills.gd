extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("zhaoyun")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    match str(skill.get("key", "")):
        "thrust":
            SkillEffects.apply_damage_line(player, float(skill.get("range", 220.0)), 44.0, amount)
        "dash":
            SkillEffects.apply_dash_damage(player, float(skill.get("range", 260.0)), 48.0, amount)
        "counter":
            SkillEffects.apply_shield(player, SkillEffects.shield_amount(player, 0.14))
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), float(skill.get("range", 100.0)), amount)
        "seven_in":
            for pass_index in 3:
                var start: Vector2 = SkillEffects.cast_origin(player)
                SkillEffects.apply_dash_damage(player, 90.0, 46.0, amount)
                SkillEffects.apply_damage_area(player, start, 90.0, amount)
        _:
            return false
    return true
