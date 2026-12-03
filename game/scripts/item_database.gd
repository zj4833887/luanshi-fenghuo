extends RefCounted

const ITEMS := [
    {"id": "G01", "name": "磨砺箭镞", "element": "金", "effect_type": "crit_damage", "value": 8},
    {"id": "G02", "name": "铁蒺藜护腕", "element": "金", "effect_type": "kill_attack_buff", "value": 5},
    {"id": "G03", "name": "锋锐符", "element": "金", "effect_type": "damage", "value": 6},
    {"id": "G04", "name": "白虎战意", "element": "金", "effect_type": "damage_percent", "value": 8},
    {"id": "G05", "name": "缚魂金铃", "element": "金", "effect_type": "damage_percent", "value": 10},
    {"id": "W01", "name": "桃枝", "element": "木", "effect_type": "heal_on_kill", "value": 3},
    {"id": "W02", "name": "药囊", "element": "木", "effect_type": "regen", "value": 3},
    {"id": "W03", "name": "灵草香", "element": "木", "effect_type": "heal", "value": 150},
    {"id": "W04", "name": "青牛符", "element": "木", "effect_type": "damage", "value": 8},
    {"id": "W05", "name": "神农鼎", "element": "木", "effect_type": "max_health", "value": 80},
    {"id": "H01", "name": "寒铁珠", "element": "水", "effect_type": "speed", "value": 20},
    {"id": "H02", "name": "玄武鳞", "element": "水", "effect_type": "max_health", "value": 60},
    {"id": "H03", "name": "凝霜箭", "element": "水", "effect_type": "damage", "value": 8},
    {"id": "H04", "name": "沧浪纹", "element": "水", "effect_type": "speed", "value": 25},
    {"id": "H05", "name": "寒渊珠", "element": "水", "effect_type": "damage_percent", "value": 6},
    {"id": "F01", "name": "燎原符", "element": "火", "effect_type": "damage", "value": 10},
    {"id": "F02", "name": "朱雀羽", "element": "火", "effect_type": "damage", "value": 12},
    {"id": "F03", "name": "火油罐", "element": "火", "effect_type": "skill_damage", "value": 15},
    {"id": "F04", "name": "凤雏扇", "element": "火", "effect_type": "skill_damage", "value": 20},
    {"id": "F05", "name": "焚天幡", "element": "火", "effect_type": "damage_percent", "value": 12},
    {"id": "E01", "name": "陶盾碎片", "element": "土", "effect_type": "max_health", "value": 60},
    {"id": "E02", "name": "磐石纹", "element": "土", "effect_type": "max_health", "value": 100},
    {"id": "E03", "name": "土符", "element": "土", "effect_type": "damage", "value": 6},
    {"id": "E04", "name": "龟甲", "element": "土", "effect_type": "max_health", "value": 120},
    {"id": "E05", "name": "城垣心法", "element": "土", "effect_type": "max_health", "value": 150},
    {"id": "R01", "name": "青龙偃月刀碎片", "element": "无", "effect_type": "damage_percent", "value": 15},
    {"id": "R02", "name": "龙胆亮银枪穗", "element": "无", "effect_type": "speed", "value": 40},
    {"id": "R03", "name": "丈八蛇矛碎片", "element": "无", "effect_type": "max_health", "value": 200},
    {"id": "R04", "name": "养由基弓弦", "element": "无", "effect_type": "skill_damage", "value": 30},
    {"id": "R05", "name": "羽扇纶巾", "element": "无", "effect_type": "skill_damage", "value": 25},
    {"id": "C01", "name": "嗜血蛊", "element": "诅咒", "effect_type": "curse_attack_for_health", "value": 30},
    {"id": "C02", "name": "枯脉针", "element": "诅咒", "effect_type": "curse_skill_for_health", "value": 40},
    {"id": "C03", "name": "蚀骨玉", "element": "诅咒", "effect_type": "curse_damage_for_speed", "value": 15},
    {"id": "C04", "name": "缚魂锁", "element": "诅咒", "effect_type": "curse_attack_for_cooldown", "value": 25},
    {"id": "C05", "name": "血祭香", "element": "诅咒", "effect_type": "curse_health_cost_damage", "value": 50},
    {"id": "T01", "name": "火计锦囊", "element": "无", "effect_type": "talisman_fire", "value": 70, "talisman": true, "cooldown": 18.0},
    {"id": "T02", "name": "疾行锦囊", "element": "无", "effect_type": "talisman_dash", "value": 260, "talisman": true, "cooldown": 14.0},
    {"id": "T03", "name": "回春锦囊", "element": "无", "effect_type": "talisman_heal", "value": 180, "talisman": true, "cooldown": 22.0},
]

static func get_random_item() -> Dictionary:
    return ITEMS[randi() % ITEMS.size()]

static func get_item(item_id: String) -> Dictionary:
    for item in ITEMS:
        if str(item.get("id", "")) == item_id:
            return item
    return {}

static func get_talismans() -> Array:
    var talismans := []
    for item in ITEMS:
        if item.get("talisman", false):
            talismans.append(item)
    return talismans

static func get_talisman(item_id: String) -> Dictionary:
    for item in ITEMS:
        if item.get("id", "") == item_id and item.get("talisman", false):
            return item
    return {}

static func get_cursed_items() -> Array:
    var cursed_items := []
    for item in ITEMS:
        if item["element"] == "诅咒":
            cursed_items.append(item)
    return cursed_items

static func get_random_normal_item() -> Dictionary:
    var roll := randi() % 100
    if roll < 12:
        var cursed := get_cursed_items()
        return cursed[randi() % cursed.size()]
    if roll < 22:
        var talismans := get_talismans()
        return talismans[randi() % talismans.size()]
    var normal_items := []
    for item in ITEMS:
        if item["element"] != "诅咒" and not item.get("talisman", false):
            normal_items.append(item)
    return normal_items[randi() % normal_items.size()]

static func apply_item_effects(player: Node, item: Dictionary) -> void:
    var effect_type: String = item.get("effect_type", "damage")
    var value = item.get("value", 0)
    if value is float:
        value = int(value)
    match effect_type:
        "damage":
            player.attack_damage += value
        "damage_percent":
            player.attack_damage = int(player.attack_damage * (1.0 + value / 100.0))
        "skill_damage":
            player.skill_damage += value
            player.ultimate_damage += value
        "max_health":
            player.maximum_health += value
            player.current_health += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "heal":
            player.heal(value)
        "speed":
            player.move_speed += value
        "crit_damage":
            player.attack_damage += int(value / 2.0)
        "kill_attack_buff":
            player.attack_damage += int(value / 2.0)
        "heal_on_kill":
            player.attack_damage += 1
        "regen":
            player.maximum_health += value
            player.current_health = player.maximum_health
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_attack_for_health":
            player.maximum_health = maxi(player.maximum_health - 150, 200)
            player.current_health = mini(player.current_health, player.maximum_health)
            player.attack_damage += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_skill_for_health":
            player.maximum_health = maxi(player.maximum_health - 120, 200)
            player.current_health = mini(player.current_health, player.maximum_health)
            player.skill_damage += value
            player.ultimate_damage += value
            player.health_changed.emit(player.current_health, player.maximum_health)
        "curse_damage_for_speed":
            player.move_speed = maxf(player.move_speed - 60.0, 160.0)
            player.attack_damage += value
        "curse_attack_for_cooldown":
            player.attack_cooldown += 0.08
            player.attack_damage += value
        "curse_health_cost_damage":
            player.attack_damage += value
            if player.has_method("take_damage"):
                player.take_damage(100)
