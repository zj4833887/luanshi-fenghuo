extends RefCounted

const BASE_BUDGET_PER_SECOND := 1.15
const TIME_BUDGET_PER_MINUTE := 0.55
const PLAYER_BUDGET_MULTIPLIER := 0.55
const MAX_BUDGET := 60.0

const ENEMY_CARDS := [
    {"id": "infantry", "cost": 2.0, "weight": 40.0, "min_tier": 1, "scene_index": 0},
    {"id": "spearman", "cost": 3.0, "weight": 28.0, "min_tier": 1, "scene_index": 1},
    {"id": "archer", "cost": 4.0, "weight": 22.0, "min_tier": 2, "scene_index": 2},
    {"id": "shieldman", "cost": 4.5, "weight": 16.0, "min_tier": 2, "scene_index": 3},
    {"id": "warlock", "cost": 5.0, "weight": 12.0, "min_tier": 3, "scene_index": 4},
    {"id": "cavalry", "cost": 5.5, "weight": 11.0, "min_tier": 3, "scene_index": 5},
    {"id": "catapult", "cost": 6.5, "weight": 8.0, "min_tier": 4, "scene_index": 6},
    {"id": "rattan", "cost": 7.0, "weight": 8.0, "min_tier": 4, "scene_index": 7},
    {"id": "beast", "cost": 3.5, "weight": 14.0, "min_tier": 3, "scene_index": 8},
]

const ELITE_AFFIXES := [
    {"id": "shielded", "name": "护盾", "cost_multiplier": 1.6, "weight": 30.0, "min_tier": 2},
    {"id": "frenzied", "name": "狂暴", "cost_multiplier": 1.8, "weight": 30.0, "min_tier": 3},
    {"id": "summoner", "name": "召唤", "cost_multiplier": 2.0, "weight": 20.0, "min_tier": 3},
    {"id": "fire_arrows", "name": "火矢", "cost_multiplier": 1.5, "weight": 20.0, "min_tier": 2},
]

var budget: float = 0.0
var elapsed_time: float = 0.0
var difficulty_tier: int = 1
var base_difficulty: int = 1
var player_count: int = 1
var spawns_total: int = 0
var cycle_count: int = 0
var cycle_rate_multiplier: float = 1.0
var cycle_elite_chance: float = 0.18

func setup(player_total: int, difficulty: int, cycle: int = 0) -> void:
    player_count = maxi(player_total, 1)
    base_difficulty = maxi(difficulty, 1)
    cycle_count = maxi(cycle, 0)
    cycle_rate_multiplier = 1.0 + 0.35 * float(cycle_count)
    cycle_elite_chance = clampf(0.18 + 0.05 * float(cycle_count), 0.18, 0.55)
    difficulty_tier = base_difficulty
    budget = 4.0 + float(player_count - 1) * 2.0
    elapsed_time = 0.0
    spawns_total = 0

func set_player_count(total: int) -> void:
    player_count = maxi(total, 1)

func tick(delta: float) -> void:
    elapsed_time += delta
    difficulty_tier = base_difficulty + int(elapsed_time / 30.0)
    var rate := BASE_BUDGET_PER_SECOND + TIME_BUDGET_PER_MINUTE * (elapsed_time / 60.0)
    rate *= 1.0 + PLAYER_BUDGET_MULTIPLIER * float(player_count - 1)
    rate *= cycle_rate_multiplier
    budget = minf(budget + rate * delta, MAX_BUDGET)

func pick_card() -> Dictionary:
    var candidates: Array = []
    var total_weight: float = 0.0
    for card in ENEMY_CARDS:
        if difficulty_tier < int(card["min_tier"]) or budget < float(card["cost"]):
            continue
        candidates.append(card)
        total_weight += float(card["weight"])
    if candidates.is_empty():
        return {}
    var roll := randf() * total_weight
    for card in candidates:
        roll -= float(card["weight"])
        if roll <= 0.0:
            return card
    return candidates[candidates.size() - 1]

func pick_affix(allow_elite: bool) -> Dictionary:
    if not allow_elite:
        return {}
    var candidates: Array = []
    var total_weight: float = 0.0
    for affix in ELITE_AFFIXES:
        if difficulty_tier < int(affix["min_tier"]):
            continue
        candidates.append(affix)
        total_weight += float(affix["weight"])
    if candidates.is_empty() or randf() > cycle_elite_chance:
        return {}
    var roll := randf() * total_weight
    for affix in candidates:
        roll -= float(affix["weight"])
        if roll <= 0.0:
            return affix
    return candidates[candidates.size() - 1]

func spend(cost: float) -> bool:
    if budget < cost:
        return false
    budget -= cost
    spawns_total += 1
    return true

func get_spawn_interval() -> float:
    return clampf(3.2 - 0.25 * float(difficulty_tier - 1), 0.8, 3.2)
