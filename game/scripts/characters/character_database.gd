extends RefCounted

const CHARACTERS := {
    "guanyu": {
        "name": "关羽",
        "role": "近战重型",
        "health": 1200,
        "damage": 40,
        "speed": 320.0,
        "skill_damage": 90,
        "skill_cooldown": 8.0,
        "skill_range_x": 96.0,
        "skill_range_y": 40.0,
        "ultimate_damage": 120,
        "ultimate_radius": 160.0,
        "rage": true
    },
    "zhaoyun": {
        "name": "赵云",
        "role": "近战敏捷",
        "health": 950,
        "damage": 28,
        "speed": 380.0,
        "skill_damage": 70,
        "skill_cooldown": 5.0,
        "skill_range_x": 220.0,
        "skill_range_y": 40.0,
        "ultimate_damage": 100,
        "ultimate_radius": 140.0,
        "rage": false
    },
    "zhangfei": {
        "name": "张飞",
        "role": "坦克",
        "health": 1500,
        "damage": 30,
        "speed": 290.0,
        "skill_damage": 55,
        "skill_cooldown": 12.0,
        "skill_range_x": 140.0,
        "skill_range_y": 140.0,
        "ultimate_damage": 90,
        "ultimate_radius": 180.0,
        "rage": true
    },
    "huangzhong": {
        "name": "黄忠",
        "role": "远程弓手",
        "health": 900,
        "damage": 34,
        "speed": 310.0,
        "skill_damage": 85,
        "skill_cooldown": 6.0,
        "skill_range_x": 380.0,
        "skill_range_y": 36.0,
        "ultimate_damage": 110,
        "ultimate_radius": 220.0,
        "rage": false
    },
    "zhugeliang": {
        "name": "诸葛亮",
        "role": "法师/军师",
        "health": 850,
        "damage": 36,
        "speed": 300.0,
        "skill_damage": 80,
        "skill_cooldown": 7.0,
        "skill_range_x": 110.0,
        "skill_range_y": 110.0,
        "ultimate_damage": 130,
        "ultimate_radius": 200.0,
        "rage": false
    },
    "huaxiong": {
        "name": "华雄",
        "role": "重装破阵",
        "health": 1350,
        "damage": 46,
        "speed": 285.0,
        "skill_damage": 110,
        "skill_cooldown": 9.0,
        "skill_range_x": 130.0,
        "skill_range_y": 80.0,
        "ultimate_damage": 150,
        "ultimate_radius": 200.0,
        "rage": false
    }
}

static func get_character(character_id: String) -> Dictionary:
    return CHARACTERS.get(character_id, CHARACTERS["guanyu"])
