extends RefCounted

static func apply(enemy: Node, affix: Dictionary, modify_stats: bool = true) -> void:
    if enemy == null or affix.is_empty():
        return
    var affix_id: String = affix.get("id", "")
    enemy.set_meta("affix_id", affix_id)
    enemy.set_meta("affix_name", affix.get("name", ""))
    if not modify_stats:
        _refresh_visual(enemy)
        return
    match affix_id:
        "shielded":
            enemy.maximum_health = int(enemy.maximum_health * 1.6)
            enemy.current_health = enemy.maximum_health
            if enemy.has_method("grant_elite_shield"):
                enemy.grant_elite_shield(0.45)
        "frenzied":
            enemy.attack_damage = int(enemy.attack_damage * 1.5)
            enemy.move_speed = enemy.move_speed * 1.35
            if enemy.has_method("begin_frenzy"):
                enemy.begin_frenzy(0.4)
        "fire_arrows":
            enemy.attack_damage = int(enemy.attack_damage * 1.2)
        "summoner":
            enemy.maximum_health = int(enemy.maximum_health * 1.3)
            enemy.current_health = enemy.maximum_health
    _refresh_visual(enemy)

static func apply_visual(enemy: Node, affix: Dictionary) -> void:
    if enemy == null or affix.is_empty():
        return
    enemy.set_meta("affix_id", affix.get("id", ""))
    enemy.set_meta("affix_name", affix.get("name", ""))
    _refresh_visual(enemy)

static func _refresh_visual(enemy: Node) -> void:
    if enemy.is_inside_tree() and enemy.has_method("refresh_affix_visual"):
        enemy.refresh_affix_visual()
