extends RefCounted

const BOSSES := {
    "zhangjiao": {
        "name": "张角",
        "title": "天公将军",
        "health": 800,
        "damage": 22,
        "speed": 100.0,
        "interval": 2.0,
        "range": 90.0,
        "coins": 12,
        "body_size": Vector2(64, 110),
        "color": Color(0.55, 0.2, 0.2),
        "ability": "summon",
        "ability_interval": 7.0,
        "ability_power": 2
    },
    "lvbu": {
        "name": "吕布",
        "title": "飞将",
        "health": 1400,
        "damage": 34,
        "speed": 190.0,
        "interval": 1.6,
        "range": 110.0,
        "coins": 18,
        "body_size": Vector2(60, 118),
        "color": Color(0.42, 0.16, 0.24),
        "ability": "charge",
        "ability_interval": 5.5,
        "ability_power": 260
    },
    "yanliang_wenchou": {
        "name": "颜良文丑",
        "title": "河北双雄",
        "health": 1200,
        "damage": 26,
        "speed": 150.0,
        "interval": 1.1,
        "range": 96.0,
        "coins": 16,
        "body_size": Vector2(68, 112),
        "color": Color(0.24, 0.34, 0.42),
        "ability": "summon",
        "ability_interval": 6.0,
        "ability_power": 3
    },
    "zhouyu": {
        "name": "周瑜",
        "title": "美周郎",
        "health": 1100,
        "damage": 24,
        "speed": 130.0,
        "interval": 1.8,
        "range": 340.0,
        "coins": 17,
        "body_size": Vector2(56, 108),
        "color": Color(0.62, 0.26, 0.14),
        "ability": "volley",
        "ability_interval": 4.5,
        "ability_power": 3
    },
    "simayi": {
        "name": "司马懿",
        "title": "冢虎",
        "health": 1500,
        "damage": 30,
        "speed": 140.0,
        "interval": 1.9,
        "range": 300.0,
        "coins": 20,
        "body_size": Vector2(56, 110),
        "color": Color(0.24, 0.22, 0.38),
        "ability": "blink",
        "ability_interval": 5.0,
        "ability_power": 260
    },
    "menghuo": {
        "name": "孟获",
        "title": "南蛮王",
        "health": 1300,
        "damage": 28,
        "speed": 160.0,
        "interval": 1.5,
        "range": 100.0,
        "coins": 18,
        "body_size": Vector2(66, 116),
        "color": Color(0.26, 0.4, 0.24),
        "ability": "summon",
        "ability_interval": 5.5,
        "ability_power": 3
    },
    "zuoci": {
        "name": "左慈",
        "title": "乌角先生",
        "health": 1600,
        "damage": 32,
        "speed": 120.0,
        "interval": 2.0,
        "range": 320.0,
        "coins": 24,
        "body_size": Vector2(58, 110),
        "color": Color(0.4, 0.3, 0.5),
        "ability": "volley",
        "ability_interval": 4.0,
        "ability_power": 5
    },
    # Split halves of the duo encounters. Each pair spawns together so the
    # fight matches the "河北双雄" / "南蛮夫妇" brief instead of one stand-in.
    "yanliang": {
        "name": "颜良",
        "title": "河北上将",
        "health": 760,
        "damage": 24,
        "speed": 150.0,
        "interval": 1.15,
        "range": 96.0,
        "coins": 9,
        "body_size": Vector2(68, 112),
        "color": Color(0.24, 0.34, 0.42),
        "ability": "charge",
        "ability_interval": 6.0,
        "ability_power": 220
    },
    "wenchou": {
        "name": "文丑",
        "title": "河北骁将",
        "health": 760,
        "damage": 24,
        "speed": 150.0,
        "interval": 1.15,
        "range": 96.0,
        "coins": 9,
        "body_size": Vector2(68, 112),
        "color": Color(0.3, 0.28, 0.4),
        "ability": "volley",
        "ability_interval": 5.0,
        "ability_power": 3
    },
    "zhurong": {
        "name": "祝融",
        "title": "南蛮王妃",
        "health": 700,
        "damage": 24,
        "speed": 165.0,
        "interval": 1.3,
        "range": 110.0,
        "coins": 9,
        "body_size": Vector2(60, 108),
        "color": Color(0.46, 0.24, 0.2),
        "ability": "volley",
        "ability_interval": 4.5,
        "ability_power": 3
    }
}

const CHAPTER_BOSS := {
    "chapter1": "zhangjiao",
    "chapter2": "lvbu",
    "chapter3": "yanliang_wenchou",
    "chapter4": "zhouyu",
    "chapter5": "simayi",
    "hidden_nazhong": "menghuo",
    "hidden_beimang": "zuoci"
}

## Chapters whose encounter is a pair of named bosses instead of one.
const CHAPTER_BOSS_PAIR := {
    "chapter3": ["yanliang", "wenchou"],
    "hidden_nazhong": ["menghuo", "zhurong"]
}

static func get_boss(boss_id: String) -> Dictionary:
    return BOSSES.get(boss_id, {})

static func get_boss_for_chapter(chapter_id: String) -> String:
    return str(CHAPTER_BOSS.get(chapter_id, "zhangjiao"))

static func get_bosses_for_chapter(chapter_id: String) -> Array[String]:
    if CHAPTER_BOSS_PAIR.has(chapter_id):
        var pair: Array = CHAPTER_BOSS_PAIR[chapter_id]
        var result: Array[String] = []
        for boss_id in pair:
            result.append(str(boss_id))
        return result
    return [get_boss_for_chapter(chapter_id)]
