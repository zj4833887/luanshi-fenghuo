extends RefCounted

const BOSSES := {
    "zhangjiao": {
        "name": "张角",
        "title": "天公将军",
        "relic": "R06",
        "health": 700,
        "damage": 18,
        "speed": 95.0,
        "interval": 2.2,
        "range": 90.0,
        "coins": 12,
        "body_size": Vector2(64, 110),
        "color": Color(0.55, 0.2, 0.2),
        "ability": "summon",
        "ability_interval": 4.2,
        "ability_power": 2,
        "skill_interval": 4.2,
        "phase_threshold": 0.5,
        "skills": ["summon_yellow_turban", "thunder_strike", "spike_wave", "meteor_barrage", "pillar_ring", "chain_bolt", "blood_mark"],
        "phase_skills": ["summon_yellow_turban", "thunder_storm", "spike_wave", "pillar_ring", "ring_barrage", "chain_bolt", "blood_mark"]
    },
    "lvbu": {
        "name": "吕布",
        "title": "飞将",
        "relic": "R07",
        "health": 1300,
        "damage": 32,
        "speed": 185.0,
        "interval": 1.7,
        "range": 110.0,
        "coins": 18,
        "body_size": Vector2(60, 118),
        "color": Color(0.42, 0.16, 0.24),
        "ability": "charge",
        "ability_interval": 4.6,
        "ability_power": 260,
        "skill_interval": 4.6,
        "phase_threshold": 0.5,
        "skills": ["charge", "shockwave", "grab_lunge", "spike_wave", "sweep_beam", "quake_split", "pounce_slam"],
        "phase_skills": ["chain_charge", "shockwave", "sweep_beam", "spike_wave", "ring_barrage", "quake_split", "pounce_slam"]
    },
    "yanliang_wenchou": {
        "name": "颜良文丑",
        "title": "河北双雄",
        "relic": "R01",
        "health": 1250,
        "damage": 26,
        "speed": 150.0,
        "interval": 1.4,
        "range": 100.0,
        "coins": 16,
        "body_size": Vector2(68, 112),
        "color": Color(0.24, 0.34, 0.42),
        "ability": "charge",
        "ability_interval": 4.8,
        "ability_power": 3,
        "skill_interval": 4.8,
        "phase_threshold": 0.5,
        "skills": ["pincer_charge", "pincer_volley", "crossfire", "spike_wave", "ring_barrage", "summon_guardians", "quake_split"],
        "phase_skills": ["pincer_charge", "arrow_storm", "crossfire", "spike_wave", "ring_barrage", "summon_guardians", "quake_split"]
    },
    "zhouyu": {
        "name": "周瑜",
        "title": "美周郎",
        "relic": "R05",
        "health": 1050,
        "damage": 24,
        "speed": 130.0,
        "interval": 1.8,
        "range": 340.0,
        "coins": 17,
        "body_size": Vector2(56, 108),
        "color": Color(0.62, 0.26, 0.14),
        "ability": "volley",
        "ability_interval": 4.5,
        "ability_power": 3,
        "skill_interval": 4.5,
        "phase_threshold": 0.5,
        "skills": ["fire_volley", "ignite_ground", "pillar_ring", "ring_barrage", "meteor_barrage", "tidal_sweep", "chain_bolt"],
        "phase_skills": ["fire_volley", "fire_sea", "meteor_barrage", "ring_barrage", "pillar_ring", "tidal_sweep", "chain_bolt"]
    },
    "simayi": {
        "name": "司马懿",
        "title": "冢虎",
        "relic": "R08",
        "health": 1500,
        "damage": 32,
        "speed": 140.0,
        "interval": 1.9,
        "range": 300.0,
        "coins": 20,
        "body_size": Vector2(56, 110),
        "color": Color(0.24, 0.22, 0.38),
        "ability": "blink",
        "ability_interval": 4.2,
        "ability_power": 260,
        "skill_interval": 4.2,
        "phase_threshold": 0.5,
        "skills": ["blink_strike", "formation_slow", "sweep_beam", "ring_barrage", "spike_wave", "blood_mark", "chain_bolt"],
        "phase_skills": ["multi_blink", "formation_slow", "sweep_beam", "ring_barrage", "spike_wave", "blood_mark", "chain_bolt"]
    },
    "menghuo": {
        "name": "孟获",
        "title": "南蛮王",
        "relic": "R03",
        "health": 1300,
        "damage": 28,
        "speed": 160.0,
        "interval": 1.5,
        "range": 100.0,
        "coins": 18,
        "body_size": Vector2(66, 116),
        "color": Color(0.26, 0.4, 0.24),
        "ability": "summon",
        "ability_interval": 4.6,
        "ability_power": 3,
        "skill_interval": 4.6,
        "phase_threshold": 0.5,
        "skills": ["summon_beasts", "shockwave", "grab_lunge", "spike_wave", "pillar_ring", "pounce_slam", "summon_guardians"],
        "phase_skills": ["beast_fury", "shockwave", "pillar_ring", "spike_wave", "ring_barrage", "pounce_slam", "summon_guardians"]
    },
    "zuoci": {
        "name": "左慈",
        "title": "乌角先生",
        "relic": "R04",
        "health": 1600,
        "damage": 34,
        "speed": 120.0,
        "interval": 2.0,
        "range": 320.0,
        "coins": 24,
        "body_size": Vector2(58, 110),
        "color": Color(0.4, 0.3, 0.5),
        "ability": "volley",
        "ability_interval": 4.0,
        "ability_power": 5,
        "skill_interval": 4.0,
        "phase_threshold": 0.5,
        "skills": ["illusion_volley", "mirror_blink", "crossfire", "ring_barrage", "spike_wave", "blood_mark", "chain_bolt"],
        "phase_skills": ["double_illusions", "mirror_blink", "crossfire", "ring_barrage", "spike_wave", "blood_mark", "chain_bolt"]
    },
    # Split halves of the duo encounters. Each pair spawns together so the
    # fight matches the "河北双雄" / "南蛮夫妇" brief instead of one stand-in.
    "yanliang": {
        "name": "颜良",
        "title": "河北上将",
        "relic": "R01",
        "health": 720,
        "damage": 22,
        "speed": 150.0,
        "interval": 1.3,
        "range": 96.0,
        "coins": 9,
        "body_size": Vector2(68, 112),
        "color": Color(0.24, 0.34, 0.42),
        "ability": "charge",
        "ability_interval": 4.8,
        "ability_power": 220,
        "skill_interval": 4.8,
        "phase_threshold": 0.5,
        "skills": ["charge", "shockwave", "grab_lunge", "spike_wave", "sweep_beam", "quake_split", "summon_guardians"],
        "phase_skills": ["chain_charge", "shockwave", "sweep_beam", "spike_wave", "ring_barrage", "quake_split", "summon_guardians"]
    },
    "wenchou": {
        "name": "文丑",
        "title": "河北骁将",
        "relic": "R02",
        "health": 700,
        "damage": 22,
        "speed": 150.0,
        "interval": 1.3,
        "range": 96.0,
        "coins": 9,
        "body_size": Vector2(68, 112),
        "color": Color(0.3, 0.28, 0.4),
        "ability": "volley",
        "ability_interval": 4.8,
        "ability_power": 3,
        "skill_interval": 4.8,
        "phase_threshold": 0.5,
        "skills": ["fire_volley", "summon_archers", "crossfire", "ring_barrage", "spike_wave", "summon_guardians", "tidal_sweep"],
        "phase_skills": ["arrow_storm", "summon_archers", "crossfire", "ring_barrage", "spike_wave", "summon_guardians", "tidal_sweep"]
    },
    "zhurong": {
        "name": "祝融",
        "title": "南蛮王妃",
        "relic": "R04",
        "health": 680,
        "damage": 22,
        "speed": 165.0,
        "interval": 1.3,
        "range": 110.0,
        "coins": 9,
        "body_size": Vector2(60, 108),
        "color": Color(0.46, 0.24, 0.2),
        "ability": "volley",
        "ability_interval": 4.4,
        "ability_power": 3,
        "skill_interval": 4.4,
        "phase_threshold": 0.5,
        "skills": ["fire_volley", "ignite_ground", "meteor_barrage", "ring_barrage", "spike_wave", "pounce_slam", "chain_bolt"],
        "phase_skills": ["fire_sea", "fire_volley", "meteor_barrage", "ring_barrage", "spike_wave", "pounce_slam", "chain_bolt"]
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

static func get_boss_ids() -> Array[String]:
    var ids: Array[String] = []
    for boss_id in BOSSES.keys():
        ids.append(str(boss_id))
    return ids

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
