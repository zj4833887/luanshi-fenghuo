extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("zhugeliang")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    var radius := float(skill.get("range", 180.0))
    match str(skill.get("key", "")):
        "fire":
            var center := SkillEffects.cast_origin(player) + Vector2(SkillEffects.facing(player) * radius * 0.5, 0.0)
            SkillEffects.apply_damage_area(player, center, radius * 0.6, amount)
            SkillEffects.apply_dot_area(player, center, radius * 0.6, maxi(amount / 5, 1), 4.0)
        "formation":
            SkillEffects.apply_damage_area(player, SkillEffects.cast_origin(player), radius, amount)
            for enemy in SkillEffects.enemies_in_radius(player, radius):
                SkillEffects.apply_slow(enemy, 0.4, 3.0)
        "east_wind":
            SkillEffects.apply_damage_cone(player, radius, amount)
            for enemy in SkillEffects.enemies_in_cone(player, radius):
                SkillEffects.apply_knockback(enemy, SkillEffects.cast_origin(player), 260.0)
            SkillEffects.apply_heal(player, SkillEffects.heal_amount(player, 0.06))
        "meditate":
            SkillEffects.apply_heal(player, SkillEffects.heal_amount(player, 0.1))
        _:
            return false
    return true
