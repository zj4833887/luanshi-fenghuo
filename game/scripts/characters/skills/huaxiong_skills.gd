extends RefCounted

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")

static func cast(player: Node, slot: int) -> bool:
    if player == null or slot < 1 or slot > 4:
        return false
    var character := CharacterDatabase.get_character("huaxiong")
    var actives: Array = character.get("actives", [])
    if slot > actives.size():
        return false
    var skill: Dictionary = actives[slot - 1]
    var radius := float(skill.get("range", 140.0))
    var amount := SkillEffects.damage_for(player, float(skill.get("damage_ratio", 1.0)))
    match str(skill.get("key", "")):
        "split":
            for enemy in SkillEffects.enemies_in_cone(player, radius):
                SkillEffects.apply_damage_single(player, enemy, amount)
                SkillEffects.apply_armor_break(enemy, 0.2, 4.0)
        "charge":
            SkillEffects.apply_dash_damage(player, radius, 56.0, amount)
        "bleed":
            for enemy in SkillEffects.enemies_in_radius(player, radius):
                SkillEffects.apply_damage_single(player, enemy, amount)
                SkillEffects.apply_dot(player, enemy, maxi(amount / 4, 1), 3.0)
        "execute":
            var target := SkillEffects.nearest_enemy(player, radius)
            if target != null:
                var health := int(target.get("current_health"))
                var max_health := maxi(int(target.get("maximum_health")), 1)
                var bonus := amount * 2 if health <= max_health / 3 else amount
                SkillEffects.apply_damage_single(player, target, bonus)
        _:
            return false
    return true
