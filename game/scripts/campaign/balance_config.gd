extends RefCounted

## Central tuning table for run difficulty, co-op scaling, elites, drops and
## shop pricing. Boss and wave code should read these helpers instead of
## scattering magic numbers across systems.

const MAX_DIFFICULTY_TIER := 5

const DIFFICULTY_CURVE := {
    "health_per_tier": 0.12,
    "damage_per_tier": 0.06,
    "coin_per_tier": 0.08,
    "skill_interval_per_tier": 0.04,
}

## Four players bring four damage rotations, so health scales sub-linearly and
## ability cadence tightens instead of only inflating one giant health bar.
const SQUAD_SCALING := {
    "max_players": 4,
    "health_per_extra_player": 0.75,
    "max_health_multiplier": 3.6,
    "ability_ramp_per_extra_player": 0.08,
    "min_ability_multiplier": 0.68,
}

const BOSS_PHASE := {
    "threshold": 0.5,
    "damage_multiplier": 1.15,
    "skill_interval_multiplier": 0.9,
    "min_skill_interval": 1.2,
}

## Mirrors enemy_affix.gd so balance tests can catch drift between the table
## and the runtime affix implementation.
const ELITE_AFFIXES := {
    "shielded": {"health_multiplier": 1.6, "shield_ratio": 0.45},
    "frenzied": {
        "damage_multiplier": 1.5,
        "speed_multiplier": 1.35,
        "frenzy_threshold": 0.4,
    },
    "fire_arrows": {"damage_multiplier": 1.2},
    "summoner": {"health_multiplier": 1.3},
}

const ELITE_SPAWN := {
    "base_affix_chance": 0.18,
    "affix_chance_per_cycle": 0.05,
    "max_affix_chance": 0.55,
}

## Room reward curves. Battle rooms are uncertain, elites and treasure rooms
## pay fixed counts so choosing a harder door is legible.
const DROPS := {
    "battle_item_chance": 0.55,
    "elite_item_count": 2,
    "treasure_item_count": 3,
    "boss_extra_items": 2,
    "battle_gold": 8,
    "elite_gold": 18,
    "treasure_gold": 26,
    "battle_gold_per_depth": 3,
    "elite_gold_per_depth": 6,
    "treasure_gold_per_depth": 9,
}

## Shop catalog stays aligned with shop_panel.CATALOG; prices rise by tier so
## the first purchase is reachable after one or two rooms and the rare tier is
## a meaningful saving goal.
const SHOP_CATALOG := [
    {"id": "G05", "price": 140, "tier": 1},
    {"id": "H05", "price": 170, "tier": 2},
    {"id": "R06", "price": 200, "tier": 3},
]

static func difficulty_health_multiplier(tier: int) -> float:
    var steps := float(clampi(tier, 1, MAX_DIFFICULTY_TIER) - 1)
    return 1.0 + float(DIFFICULTY_CURVE["health_per_tier"]) * steps

static func difficulty_damage_multiplier(tier: int) -> float:
    var steps := float(clampi(tier, 1, MAX_DIFFICULTY_TIER) - 1)
    return 1.0 + float(DIFFICULTY_CURVE["damage_per_tier"]) * steps

static func difficulty_coin_multiplier(tier: int) -> float:
    var steps := float(clampi(tier, 1, MAX_DIFFICULTY_TIER) - 1)
    return 1.0 + float(DIFFICULTY_CURVE["coin_per_tier"]) * steps

static func difficulty_skill_interval_multiplier(tier: int) -> float:
    var steps := float(clampi(tier, 1, MAX_DIFFICULTY_TIER) - 1)
    return 1.0 - float(DIFFICULTY_CURVE["skill_interval_per_tier"]) * steps

static func squad_health_multiplier(player_total: int) -> float:
    var extra := float(maxi(player_total, 1) - 1)
    return minf(
        1.0 + float(SQUAD_SCALING["health_per_extra_player"]) * extra,
        float(SQUAD_SCALING["max_health_multiplier"])
    )

static func squad_skill_interval_multiplier(player_total: int) -> float:
    var extra := float(maxi(player_total, 1) - 1)
    return maxf(
        1.0 - float(SQUAD_SCALING["ability_ramp_per_extra_player"]) * extra,
        float(SQUAD_SCALING["min_ability_multiplier"])
    )

static func elite_affix_chance(cycle_count: int) -> float:
    return clampf(
        float(ELITE_SPAWN["base_affix_chance"])
            + float(ELITE_SPAWN["affix_chance_per_cycle"]) * float(maxi(cycle_count, 0)),
        float(ELITE_SPAWN["base_affix_chance"]),
        float(ELITE_SPAWN["max_affix_chance"])
    )

static func shop_price(item_id: String) -> int:
    for entry in SHOP_CATALOG:
        if str(entry.get("id", "")) == item_id:
            return int(entry.get("price", 0))
    return -1

static func shop_price_for_tier(tier: int) -> int:
    for entry in SHOP_CATALOG:
        if int(entry.get("tier", 0)) == tier:
            return int(entry.get("price", 0))
    return -1
