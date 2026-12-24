extends RefCounted

const Localization := preload("res://game/scripts/meta/localization.gd")

## Hex augments ("海克斯强化"): a run-long layer on top of the item build.
## Three rarities: silver (raw stats), gold (new mechanics), prismatic (rule
## changes). Every hex is data only; HexRuntime interprets the `effect` key,
## so adding a hex never needs a new branch in the player script.

const RARITY_SILVER := "silver"
const RARITY_GOLD := "gold"
const RARITY_PRISMATIC := "prismatic"
const RARITIES := [RARITY_SILVER, RARITY_GOLD, RARITY_PRISMATIC]

## 60 / 30 / 10 percent. Kept as integers so the distribution test can read
## the exact weights without floating point drift.
const RARITY_WEIGHT := {RARITY_SILVER: 60, RARITY_GOLD: 30, RARITY_PRISMATIC: 10}
const RARITY_WEIGHT_TOTAL := 100

const RARITY_NAMES := {
    "silver": ["白银", "Silver"],
    "gold": ["黄金", "Gold"],
    "prismatic": ["棱彩", "Prismatic"],
}
const RARITY_COLORS := {
    "silver": Color(0.74, 0.79, 0.84),
    "gold": Color(0.86, 0.66, 0.22),
    "prismatic": Color(0.72, 0.50, 0.98),
}
const RARITY_ORDER := {"silver": 0, "gold": 1, "prismatic": 2}

const HEXES := [
    # ---------------------------------------------------------------- silver
    {
        "id": "H01", "name": "疾风连击", "name_en": "Gale Combo",
        "rarity": "silver", "effect": "attack_speed", "value": 0.15,
        "desc": "普攻速度 +15%。", "desc_en": "Basic attack speed +15%.",
        "icon": "icon_sword_1",
    },
    {
        "id": "H02", "name": "轻身步法", "name_en": "Light Steps",
        "rarity": "silver", "effect": "move_speed", "value": 0.10,
        "desc": "移动速度 +10%。", "desc_en": "Movement speed +10%.",
        "icon": "icon_arrow_up",
    },
    {
        "id": "H03", "name": "会心一击", "name_en": "Deadly Focus",
        "rarity": "silver", "effect": "crit_chance", "value": 0.10,
        "desc": "暴击率 +10%，暴击造成 150% 伤害。", "desc_en": "Critical chance +10%. Crits deal 150% damage.",
        "icon": "icon_sword_2",
    },
    {
        "id": "H04", "name": "饮血", "name_en": "Bloodthirst",
        "rarity": "silver", "effect": "lifesteal", "value": 0.03,
        "desc": "普攻命中回复造成伤害的 3% 生命。", "desc_en": "Heal for 3% of basic attack damage dealt.",
        "icon": "icon_leaf_stem",
    },
    {
        "id": "H05", "name": "铁骨", "name_en": "Iron Bones",
        "rarity": "silver", "effect": "armor", "value": 20.0,
        "desc": "护甲 +20：每次受到的伤害减少 20 点（最低 1 点）。", "desc_en": "Armor +20: each hit taken is reduced by 20 (minimum 1).",
        "icon": "icon_shield_round",
    },
    {
        "id": "H06", "name": "力大无穷", "name_en": "Herculean",
        "rarity": "silver", "effect": "attack_pct", "value": 0.12,
        "desc": "攻击力 +12%。", "desc_en": "Attack damage +12%.",
        "icon": "icon_sword_3",
    },
    {
        "id": "H07", "name": "铜皮铁骨", "name_en": "Bronze Hide",
        "rarity": "silver", "effect": "max_health_pct", "value": 0.15,
        "desc": "最大生命 +15%。", "desc_en": "Maximum health +15%.",
        "icon": "icon_shield_cross",
    },
    {
        "id": "H08", "name": "怒气充盈", "name_en": "Brimming Rage",
        "rarity": "silver", "effect": "rage_gain", "value": 0.25,
        "desc": "怒气获取 +25%。", "desc_en": "Rage gain +25%.",
        "icon": "icon_drum",
    },
    {
        "id": "H09", "name": "技能精研", "name_en": "Skill Mastery",
        "rarity": "silver", "effect": "skill_pct", "value": 0.15,
        "desc": "技能伤害 +15%。", "desc_en": "Skill damage +15%.",
        "icon": "icon_scroll",
    },
    {
        "id": "H10", "name": "冷却缩减", "name_en": "Swift Recovery",
        "rarity": "silver", "effect": "cooldown_reduction", "value": 0.10,
        "desc": "技能冷却 -10%。", "desc_en": "Skill cooldowns -10%.",
        "icon": "icon_moon",
    },
    {
        "id": "H11", "name": "卸力", "name_en": "Deflect",
        "rarity": "silver", "effect": "damage_reduction", "value": 0.08,
        "desc": "受到的伤害 -8%。", "desc_en": "Damage taken -8%.",
        "icon": "icon_helmet_face",
    },
    {
        "id": "H12", "name": "财源广进", "name_en": "War Chest",
        "rarity": "silver", "effect": "gold_gain", "value": 0.20,
        "desc": "金币获取 +20%。", "desc_en": "Gold gain +20%.",
        "icon": "icon_coin_circle",
    },
    # ------------------------------------------------------------------ gold
    {
        "id": "H13", "name": "击杀爆炸", "name_en": "Kill Detonation",
        "rarity": "gold", "effect": "kill_explosion", "value": 0.60,
        "desc": "击杀敌人时爆炸，对周围 160 范围内敌人造成 60% 攻击力伤害。",
        "desc_en": "Slain enemies explode, dealing 60% attack damage to foes within 160.",
        "icon": "icon_rocket_stand",
    },
    {
        "id": "H14", "name": "闪避反击", "name_en": "Riposte",
        "rarity": "gold", "effect": "dash_empower", "value": 0.80,
        "desc": "闪避后的下一次普攻伤害 +80%。",
        "desc_en": "Your next basic attack after a dash deals +80% damage.",
        "icon": "icon_ring_crest",
    },
    {
        "id": "H15", "name": "背水一战", "name_en": "Last Stand",
        "rarity": "gold", "effect": "low_hp_rage", "value": 0.35,
        "desc": "生命低于 35% 时，攻击力 +35%、攻速 +20%。",
        "desc_en": "Below 35% health: +35% damage and +20% attack speed.",
        "icon": "icon_bell",
    },
    {
        "id": "H16", "name": "技能双发", "name_en": "Echoed Skill",
        "rarity": "gold", "effect": "double_cast", "value": 0.85,
        "desc": "释放技能后 0.35 秒自动复唱一次，造成 85% 伤害。",
        "desc_en": "Skills echo 0.35s later for 85% damage.",
        "icon": "icon_scroll",
    },
    {
        "id": "H17", "name": "召唤援军", "name_en": "Call Reinforcements",
        "rarity": "gold", "effect": "summon_allies", "value": 2.0,
        "desc": "每击杀 10 名敌人召唤 2 名义军助战 15 秒（20 秒冷却）。",
        "desc_en": "Every 10 kills summons 2 allied soldiers for 15s (20s cooldown).",
        "icon": "icon_flag_red",
    },
    {
        "id": "H18", "name": "斩将追击", "name_en": "Executioner",
        "rarity": "gold", "effect": "execute", "value": 0.40,
        "desc": "对生命低于 30% 的敌人伤害 +40%。",
        "desc_en": "Deal +40% damage to enemies below 30% health.",
        "icon": "icon_sword_2",
    },
    {
        "id": "H19", "name": "连击刀气", "name_en": "Combo Wave",
        "rarity": "gold", "effect": "combo_wave", "value": 0.80,
        "desc": "每第三次普攻释放刀气，对前方 220 范围造成 80% 攻击力伤害。",
        "desc_en": "Every third basic attack releases a wave dealing 80% damage in a 220 line.",
        "icon": "icon_waves",
    },
    {
        "id": "H20", "name": "破军", "name_en": "Army Breaker",
        "rarity": "gold", "effect": "crit_splash", "value": 0.50,
        "desc": "暴击时对周围 140 范围内敌人造成 50% 攻击力伤害。",
        "desc_en": "Crits splash for 50% attack damage within 140.",
        "icon": "icon_bow_arrow",
    },
    {
        "id": "H21", "name": "不动如山", "name_en": "Immovable",
        "rarity": "gold", "effect": "stand_shield", "value": 0.08,
        "desc": "静止 1.5 秒后获得最大生命 8% 的护盾（8 秒冷却）。",
        "desc_en": "Standing still for 1.5s grants an 8% max-health shield (8s cooldown).",
        "icon": "icon_mountain_snow",
    },
    {
        "id": "H22", "name": "余烬", "name_en": "Embers",
        "rarity": "gold", "effect": "kill_cdr", "value": 1.5,
        "desc": "击杀敌人使技能冷却缩短 1.5 秒。",
        "desc_en": "Kills reduce skill cooldowns by 1.5s.",
        "icon": "icon_drum",
    },
    # ------------------------------------------------------------- prismatic
    {
        "id": "H23", "name": "破军乱舞", "name_en": "Army-Breaker Fury",
        "rarity": "prismatic", "effect": "infinite_ult", "value": 0.5,
        "desc": "大招不再消耗怒气，冷却减半。",
        "desc_en": "Ultimate costs no rage and its cooldown is halved.",
        "icon": "icon_flag_red_2",
    },
    {
        "id": "H24", "name": "涅槃", "name_en": "Nirvana",
        "rarity": "prismatic", "effect": "cheat_death", "value": 0.5,
        "desc": "每局首次阵亡时原地复活，并回复 50% 生命。",
        "desc_en": "Once per run, revive on death with 50% health.",
        "icon": "icon_leaf_stem",
    },
    {
        "id": "H25", "name": "五行共鸣", "name_en": "Five Element Resonance",
        "rarity": "prismatic", "effect": "item_double", "value": 2.0,
        "desc": "所有道具效果翻倍。",
        "desc_en": "All item effects are doubled.",
        "icon": "icon_scroll",
    },
    {
        "id": "H26", "name": "混乱之策", "name_en": "Stratagem of Chaos",
        "rarity": "prismatic", "effect": "enemy_confusion", "value": 4.0,
        "desc": "被你命中的敌人陷入混乱 4 秒，转而攻击最近的同伴。",
        "desc_en": "Enemies you hit are confused for 4s and attack their nearest ally.",
        "icon": "icon_funnel",
    },
    {
        "id": "H27", "name": "以战养战", "name_en": "War Sustains War",
        "rarity": "prismatic", "effect": "kill_snowball", "value": 0.04,
        "desc": "击杀回复 4% 最大生命，并永久 +2 攻击力（本局最多 +60）。",
        "desc_en": "Kills heal 4% max health and grant +2 permanent attack (max +60 per run).",
        "icon": "icon_coin_circle",
    },
    {
        "id": "H28", "name": "天罚", "name_en": "Heaven's Wrath",
        "rarity": "prismatic", "effect": "fifth_thunder", "value": 2.0,
        "desc": "每第 5 次普攻引落天雷，对随机敌人及其周围造成 200% 攻击力伤害。",
        "desc_en": "Every 5th basic attack calls lightning on a random foe for 200% damage in an area.",
        "icon": "icon_bell",
    },
    {
        "id": "H29", "name": "疾风步", "name_en": "Wind Step",
        "rarity": "prismatic", "effect": "dash_mastery", "value": 0.6,
        "desc": "冲刺冷却 -60%，冲刺时对周围敌人造成 100% 攻击力伤害。",
        "desc_en": "Dash cooldown -60%; dashing damages nearby enemies for 100% attack damage.",
        "icon": "icon_arrow_up",
    },
    {
        "id": "H30", "name": "军神", "name_en": "God of War",
        "rarity": "prismatic", "effect": "glass_cannon", "value": 0.25,
        "desc": "所有伤害 +25%，但受到的伤害 +10%。",
        "desc_en": "All damage dealt +25%, but damage taken +10%.",
        "icon": "icon_sword_3",
    },
]

static func all_hexes() -> Array:
    return HEXES.duplicate(true)

static func get_hex(hex_id: String) -> Dictionary:
    for hex_entry in HEXES:
        if str(hex_entry.get("id", "")) == hex_id:
            return hex_entry
    return {}

static func has_hex(hex_id: String) -> bool:
    return not get_hex(hex_id).is_empty()

static func hexes_by_rarity(rarity: String) -> Array:
    var result: Array = []
    for hex_entry in HEXES:
        if str(hex_entry.get("rarity", "")) == rarity:
            result.append(hex_entry)
    return result

static func display_name(hex_entry: Dictionary, language: String = "") -> String:
    var code := Localization.normalize_language(language) if language != "" else Localization.current_language()
    if code == "en":
        return str(hex_entry.get("name_en", hex_entry.get("name", "")))
    return str(hex_entry.get("name", ""))

static func display_desc(hex_entry: Dictionary, language: String = "") -> String:
    var code := Localization.normalize_language(language) if language != "" else Localization.current_language()
    if code == "en":
        return str(hex_entry.get("desc_en", hex_entry.get("desc", "")))
    return str(hex_entry.get("desc", ""))

static func rarity_name(rarity: String, language: String = "") -> String:
    var pair: Array = RARITY_NAMES.get(rarity, [rarity, rarity])
    var code := Localization.normalize_language(language) if language != "" else Localization.current_language()
    return str(pair[1] if code == "en" else pair[0])

static func rarity_color(rarity: String) -> Color:
    return RARITY_COLORS.get(rarity, Color(0.74, 0.79, 0.84))

## A chapter run offers one pick at the start of every layer plus one after the
## chapter boss: 4 picks for the 3-layer chapters, 3 for the 2-layer hidden
## chapters, 5 for the 4-layer chapter 5.
static func picks_per_run(layer_count: int) -> int:
    return maxi(layer_count, 1) + 1

## Weighted rarity roll: 60% silver, 30% gold, 10% prismatic.
static func roll_rarity(rng: RandomNumberGenerator) -> String:
    var roll := rng.randi_range(1, RARITY_WEIGHT_TOTAL)
    if roll <= int(RARITY_WEIGHT[RARITY_SILVER]):
        return RARITY_SILVER
    if roll <= int(RARITY_WEIGHT[RARITY_SILVER]) + int(RARITY_WEIGHT[RARITY_GOLD]):
        return RARITY_GOLD
    return RARITY_PRISMATIC

## Offers `count` distinct hexes. Deterministic in `seed_value` so the host and
## every client can show the same three cards for the same player, and so a
## reconnect sees the offer it left behind.
static func roll_offers(
    seed_value: int, count: int = 3, exclude_ids: Array = []
) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var offers: Array = []
    var taken: Array = []
    for raw_id in exclude_ids:
        taken.append(str(raw_id))
    var guard := 0
    while offers.size() < count and guard < 64:
        guard += 1
        var rarity := roll_rarity(rng)
        var picked: Dictionary = _pick_unused(rarity, taken, rng)
        if picked.is_empty():
            picked = _pick_any_unused(taken, rng)
        if picked.is_empty():
            break
        taken.append(str(picked.get("id", "")))
        offers.append(picked)
    return offers

static func _pick_unused(rarity: String, taken: Array, rng: RandomNumberGenerator) -> Dictionary:
    var pool: Array = []
    for hex_entry in HEXES:
        if str(hex_entry.get("rarity", "")) != rarity:
            continue
        if taken.has(str(hex_entry.get("id", ""))):
            continue
        pool.append(hex_entry)
    if pool.is_empty():
        return {}
    return pool[rng.randi_range(0, pool.size() - 1)]

static func _pick_any_unused(taken: Array, rng: RandomNumberGenerator) -> Dictionary:
    var pool: Array = []
    for hex_entry in HEXES:
        if not taken.has(str(hex_entry.get("id", ""))):
            pool.append(hex_entry)
    if pool.is_empty():
        return {}
    return pool[rng.randi_range(0, pool.size() - 1)]

## Statistical helper for tests: rolls `samples` single rarity draws.
static func sample_rarities(seed_value: int, samples: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var counts := {"silver": 0, "gold": 0, "prismatic": 0}
    for _i in samples:
        var rarity := roll_rarity(rng)
        counts[rarity] = int(counts[rarity]) + 1
    return counts
