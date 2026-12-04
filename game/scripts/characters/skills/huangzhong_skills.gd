extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("huangzhong")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    match str(skill.get("key", "")):
        "pierce":
            SkillEffects.apply_damage_line(player, float(skill.get("range", 420.0)), 38.0, amount)
        "rain":
            var center := SkillEffects.cast_origin(player) + Vector2(SkillEffects.facing(player) * 140.0, 0.0)
            SkillEffects.apply_damage_area(player, center, float(skill.get("range", 280.0)) * 0.5, amount)
            SkillEffects.apply_dot_area(player, center, float(skill.get("range", 280.0)) * 0.5, maxi(amount / 4, 1), 3.0)
        "trap":
            var target := SkillEffects.nearest_enemy(player, float(skill.get("range", 180.0)))
            if target != null:
                SkillEffects.apply_damage_single(player, target, amount)
                SkillEffects.apply_slow(target, 0.5, 3.0)
            else:
                SkillEffects.apply_damage_cone(player, float(skill.get("range", 180.0)), amount)
        "aim":
            var target := SkillEffects.nearest_enemy(player, float(skill.get("range", 480.0)))
            if target != null:
                var distance: float = target.global_position.distance_to(SkillEffects.cast_origin(player))
                var bonus := int(distance * 0.5)
                SkillEffects.apply_damage_single(player, target, amount + bonus)
        _:
            return false
    return true
