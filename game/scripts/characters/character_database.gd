extends RefCounted

const CHARACTERS := {
    "guanyu": {
        "name": "关羽",
        "role": "近战重型",
        "element": "火",
        "skill_name": "青龙斩",
        "skill_desc": "向前挥出大范围刀势，命中积攒怒气。",
        "health": 1200,
        "damage": 40,
        "speed": 320.0,
        "skill_damage": 90,
        "skill_cooldown": 8.0,
        "skill_range_x": 96.0,
        "skill_range_y": 40.0,
        "ultimate_damage": 120,
        "ultimate_radius": 160.0,
        "rage": true,
        "passive": {
            "name": "武圣",
            "desc": "命中与受击积攒武圣层数，每层提升暴击率，满层后刀势附带额外伤害。",
            "effect_key": "crit_stack",
            "value": 0.03
        },
        "actives": [
            {"slot": 1, "key": "sweep", "name": "青龙横扫", "desc": "向身前挥出半月刀气，横扫扇形范围内的敌人。", "cooldown": 8.0, "damage_ratio": 2.2, "range": 150.0, "effect": "cone_damage"},
            {"slot": 2, "key": "charge", "name": "拖刀突进", "desc": "拖刀前冲，撞击路径上的敌人并造成伤害。", "cooldown": 9.0, "damage_ratio": 1.6, "range": 240.0, "effect": "dash_damage"},
            {"slot": 3, "key": "taunt", "name": "威震华夏", "desc": "怒喝吸引周围敌人，并短暂获得护盾。", "cooldown": 12.0, "damage_ratio": 0.8, "range": 180.0, "effect": "taunt_shield"},
            {"slot": 4, "key": "recover", "name": "刮骨疗毒", "desc": "忍痛疗伤，回复自身生命并清除减速。", "cooldown": 14.0, "damage_ratio": 0.0, "range": 0.0, "effect": "heal"}
        ],
        "variant": {
            "name": "拖刀",
            "desc": "拖刀突进改为蓄势斩击，对低生命敌人造成额外伤害。",
            "effect_key": "execute_low_hp",
            "value": 0.25
        }
    },
    "zhaoyun": {
        "name": "赵云",
        "role": "近战敏捷",
        "element": "水",
        "skill_name": "龙胆突",
        "skill_desc": "快速突进，短时间内无视敌人碰撞。",
        "health": 950,
        "damage": 28,
        "speed": 380.0,
        "skill_damage": 70,
        "skill_cooldown": 5.0,
        "skill_range_x": 220.0,
        "skill_range_y": 40.0,
        "ultimate_damage": 100,
        "ultimate_radius": 140.0,
        "rage": false,
        "passive": {
            "name": "龙胆",
            "desc": "生命低于四成时进入龙胆状态，提升闪避与移动速度。",
            "effect_key": "low_hp_dodge",
            "value": 0.25
        },
        "actives": [
            {"slot": 1, "key": "thrust", "name": "百鸟朝凤", "desc": "连续三枪刺向前方，穿透直线上的敌人。", "cooldown": 5.0, "damage_ratio": 2.4, "range": 220.0, "effect": "pierce_line"},
            {"slot": 2, "key": "dash", "name": "龙胆突", "desc": "持枪突进，对路径敌人造成伤害。", "cooldown": 6.0, "damage_ratio": 1.8, "range": 260.0, "effect": "dash_damage"},
            {"slot": 3, "key": "counter", "name": "格挡反击", "desc": "架枪格挡并获得护盾，反击近身敌人。", "cooldown": 10.0, "damage_ratio": 1.2, "range": 100.0, "effect": "counter_shield"},
            {"slot": 4, "key": "seven_in", "name": "七进七出", "desc": "连续穿梭战场，对沿途敌人造成多段伤害。", "cooldown": 15.0, "damage_ratio": 3.0, "range": 320.0, "effect": "multi_dash"}
        ],
        "variant": {
            "name": "单骑救主",
            "desc": "突进距离提高，低生命时救援自身并获得短暂护盾。",
            "effect_key": "low_hp_rescue",
            "value": 0.3
        }
    },
    "zhangfei": {
        "name": "张飞",
        "role": "坦克",
        "element": "土",
        "skill_name": "燕人咆哮",
        "skill_desc": "震退周围敌人，并短暂降低所受伤害。",
        "health": 1500,
        "damage": 30,
        "speed": 290.0,
        "skill_damage": 55,
        "skill_cooldown": 12.0,
        "skill_range_x": 140.0,
        "skill_range_y": 140.0,
        "ultimate_damage": 90,
        "ultimate_radius": 180.0,
        "rage": true,
        "passive": {
            "name": "燕人",
            "desc": "受到伤害时按比例积攒怒气，生命越低怒气增长越快。",
            "effect_key": "rage_on_hit",
            "value": 0.15
        },
        "actives": [
            {"slot": 1, "key": "roar", "name": "燕人咆哮", "desc": "怒吼震伤并减速周围敌人。", "cooldown": 12.0, "damage_ratio": 1.4, "range": 150.0, "effect": "aoe_damage_slow"},
            {"slot": 2, "key": "stomp", "name": "裂地践踏", "desc": "跃起踏地，冲击波伤害并眩晕周围敌人。", "cooldown": 11.0, "damage_ratio": 1.8, "range": 180.0, "effect": "dash_aoe_stun"},
            {"slot": 3, "key": "shield", "name": "据水断桥", "desc": "横矛立阵，获得大量护盾。", "cooldown": 14.0, "damage_ratio": 0.0, "range": 0.0, "effect": "shield"},
            {"slot": 4, "key": "taunt", "name": "当阳怒吼", "desc": "强行吸引周围敌人攻击自己，并造成少量伤害。", "cooldown": 16.0, "damage_ratio": 0.8, "range": 200.0, "effect": "taunt"}
        ],
        "variant": {
            "name": "当阳桥",
            "desc": "咆哮不再造成伤害，改为恐惧敌人并延长减速。",
            "effect_key": "fear_zone",
            "value": 2.0
        }
    },
    "huangzhong": {
        "name": "黄忠",
        "role": "远程弓手",
        "element": "金",
        "skill_name": "烈火箭",
        "skill_desc": "射出贯穿箭矢，暴击时造成额外伤害。",
        "health": 900,
        "damage": 34,
        "speed": 310.0,
        "skill_damage": 85,
        "skill_cooldown": 6.0,
        "skill_range_x": 380.0,
        "skill_range_y": 36.0,
        "ultimate_damage": 110,
        "ultimate_radius": 220.0,
        "rage": false,
        "passive": {
            "name": "老当益壮",
            "desc": "与目标距离越远，箭矢伤害越高，远距离命中额外积攒弓意。",
            "effect_key": "distance_damage",
            "value": 0.004
        },
        "actives": [
            {"slot": 1, "key": "pierce", "name": "穿云箭", "desc": "射出贯穿直线敌人的强力箭矢。", "cooldown": 6.0, "damage_ratio": 2.2, "range": 420.0, "effect": "pierce_line"},
            {"slot": 2, "key": "rain", "name": "箭雨", "desc": "在前方降下箭雨，持续灼烧区域内敌人。", "cooldown": 12.0, "damage_ratio": 0.8, "range": 280.0, "effect": "rain_dot"},
            {"slot": 3, "key": "trap", "name": "铁蒺藜", "desc": "布置陷阱，伤害并减速踩中的敌人。", "cooldown": 10.0, "damage_ratio": 0.6, "range": 180.0, "effect": "trap_slow"},
            {"slot": 4, "key": "aim", "name": "瞄准", "desc": "短暂屏息瞄准，射出必中且随距离增伤的狙击箭。", "cooldown": 14.0, "damage_ratio": 2.8, "range": 480.0, "effect": "snipe"}
        ],
        "variant": {
            "name": "百步穿杨",
            "desc": "远距离命中低生命目标时必定暴击并造成处决伤害。",
            "effect_key": "execute_range",
            "value": 0.5
        }
    },
    "zhugeliang": {
        "name": "诸葛亮",
        "role": "法师/军师",
        "element": "木",
        "skill_name": "八阵图",
        "skill_desc": "布下法阵，持续灼烧范围内的敌人。",
        "health": 850,
        "damage": 36,
        "speed": 300.0,
        "skill_damage": 80,
        "skill_cooldown": 7.0,
        "skill_range_x": 110.0,
        "skill_range_y": 110.0,
        "ultimate_damage": 130,
        "ultimate_radius": 200.0,
        "rage": false,
        "passive": {
            "name": "观星",
            "desc": "洞察星象，所有主动技能冷却时间缩短，施法后短暂加速。",
            "effect_key": "cooldown_reduction",
            "value": 0.2
        },
        "actives": [
            {"slot": 1, "key": "fire", "name": "火计", "desc": "点燃前方区域，造成范围伤害并留下持续灼烧。", "cooldown": 7.0, "damage_ratio": 1.8, "range": 180.0, "effect": "fire_dot"},
            {"slot": 2, "key": "formation", "name": "八阵图", "desc": "展开八卦阵，伤害并减速阵内敌人。", "cooldown": 12.0, "damage_ratio": 1.0, "range": 220.0, "effect": "formation_slow"},
            {"slot": 3, "key": "east_wind", "name": "借东风", "desc": "召来东风击退敌人，并为自己恢复少量生命。", "cooldown": 10.0, "damage_ratio": 1.2, "range": 260.0, "effect": "wind_push_heal"},
            {"slot": 4, "key": "meditate", "name": "调息", "desc": "凝神调息，回复法力并缩短其他技能冷却。", "cooldown": 18.0, "damage_ratio": 0.0, "range": 0.0, "effect": "resource_recover"}
        ],
        "variant": {
            "name": "空城",
            "desc": "原地抚琴，短暂免疫伤害并使周围敌人失去攻击目标。",
            "effect_key": "empty_city",
            "value": 3.0
        }
    },
    "huaxiong": {
        "name": "华雄",
        "role": "重装破阵",
        "element": "土",
        "skill_name": "裂阵斩",
        "skill_desc": "重刀破防，对精英与首领造成额外伤害。",
        "health": 1350,
        "damage": 46,
        "speed": 285.0,
        "skill_damage": 110,
        "skill_cooldown": 9.0,
        "skill_range_x": 130.0,
        "skill_range_y": 80.0,
        "ultimate_damage": 150,
        "ultimate_radius": 200.0,
        "rage": false,
        "passive": {
            "name": "西凉铁骑",
            "desc": "重刀命中会撕裂护甲，目标受到的后续伤害提高。",
            "effect_key": "armor_break",
            "value": 0.2
        },
        "actives": [
            {"slot": 1, "key": "split", "name": "裂阵斩", "desc": "重刀劈开敌阵，对前方扇形敌人造成破甲伤害。", "cooldown": 9.0, "damage_ratio": 2.4, "range": 140.0, "effect": "cone_armor_break"},
            {"slot": 2, "key": "charge", "name": "西凉冲锋", "desc": "策马冲锋，撞飞路径上的敌人。", "cooldown": 10.0, "damage_ratio": 2.0, "range": 240.0, "effect": "dash_damage"},
            {"slot": 3, "key": "bleed", "name": "血战", "desc": "割裂近身敌人，使其持续流血。", "cooldown": 8.0, "damage_ratio": 1.2, "range": 120.0, "effect": "bleed_dot"},
            {"slot": 4, "key": "execute", "name": "斩将", "desc": "对生命较低的目标发动处决斩，造成高额伤害。", "cooldown": 15.0, "damage_ratio": 3.0, "range": 100.0, "effect": "execute"}
        ],
        "variant": {
            "name": "斩将",
            "desc": "处决阈值提高，成功斩杀后刷新冲锋冷却。",
            "effect_key": "execute",
            "value": 0.3
        }
    }
}

static func get_character(character_id: String) -> Dictionary:
    # Callers (player.gd, HUD, skills) read `id` off the returned block. The
    # table is keyed by id instead of storing it, so inject it here rather than
    # repeating the field on all six entries.
    var resolved_id := character_id
    var block: Dictionary = CHARACTERS.get(character_id, {})
    if block.is_empty():
        resolved_id = "guanyu"
        block = CHARACTERS["guanyu"]
    var result := block.duplicate(true)
    result["id"] = resolved_id
    return result
