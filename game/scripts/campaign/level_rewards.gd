extends RefCounted

## Clear rewards for every campaign stage: a gold bonus plus one item drawn
## from a per-stage pool. Item ids must exist in ItemDatabase.

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")

const REWARDS := {
    "c1_camp": {"gold": 40, "items": ["G01", "W01", "E01"]},
    "c1_village": {"gold": 45, "items": ["G02", "W02", "H01"]},
    "c1_camp_b": {"gold": 60, "items": ["G03", "F01", "E02"]},
    "c1_boss": {"gold": 120, "items": ["R01", "G04", "W04"]},
    "c1_altar": {"gold": 30, "items": ["C01", "T01"]},

    "c2_hulao": {"gold": 70, "items": ["G03", "H02", "F02"]},
    "c2_luoyang": {"gold": 75, "items": ["F03", "E03", "W03"]},
    "c2_boss": {"gold": 150, "items": ["R02", "G05", "H04"]},
    "c2_altar": {"gold": 40, "items": ["C02", "T02"]},

    "c3_wuchao": {"gold": 85, "items": ["F04", "G04", "H03"]},
    "c3_banner": {"gold": 90, "items": ["E04", "W04", "G03"]},
    "c3_boss": {"gold": 170, "items": ["R03", "F05", "E05"]},

    "c4_water": {"gold": 100, "items": ["H04", "F04", "G05"]},
    "c4_fire_ship": {"gold": 110, "items": ["F05", "W05", "H05"]},
    "c4_boss": {"gold": 190, "items": ["R05", "H05", "F05"]},

    "c5_jiange": {"gold": 120, "items": ["E05", "G05", "W05"]},
    "c5_wuzhangyuan": {"gold": 130, "items": ["H05", "F05", "E05"]},
    "c5_boss": {"gold": 220, "items": ["R04", "T03", "G05"]},

    "n1_poison": {"gold": 140, "items": ["C03", "W05", "E05"]},
    "n1_boss": {"gold": 240, "items": ["R01", "R02", "R03"]},

    "b1_mix": {"gold": 160, "items": ["C04", "G05", "H05"]},
    "b1_boss": {"gold": 260, "items": ["C05", "R04", "R05"]},

    "c1_road": {"gold": 30, "items": ["G06", "W06", "E06"]},
    "c1_river": {"gold": 35, "items": ["H06", "F06", "G07"]},
    "c1_supply": {"gold": 40, "items": ["W07", "E07", "H07"]},

    "c2_gate": {"gold": 60, "items": ["F07", "G08", "W08"]},
    "c2_ferry": {"gold": 65, "items": ["H08", "E08", "G05"]},
    "c2_night": {"gold": 70, "items": ["F08", "R03", "W05"]},

    "c3_patrol": {"gold": 80, "items": ["G07", "W07", "H07"]},
    "c3_night": {"gold": 85, "items": ["F07", "E07", "G08"]},
    "c3_ambush": {"gold": 95, "items": ["H08", "W08", "F08"]},

    "c4_fog": {"gold": 100, "items": ["G08", "W08", "E08"]},
    "c4_chain": {"gold": 105, "items": ["H08", "F08", "G06"]},
    "c4_last_stand": {"gold": 115, "items": ["R01", "E08", "W07"]},

    "c5_cliff": {"gold": 125, "items": ["G08", "H08", "F08"]},
    "c5_supply": {"gold": 130, "items": ["E08", "W08", "G07"]},
    "c5_camp": {"gold": 135, "items": ["R02", "F08", "H08"]},
    "c5_final": {"gold": 140, "items": ["R03", "G08", "E08"]},

    "n1_swamp": {"gold": 150, "items": ["C03", "G08", "W08"]},
    "n1_hunt": {"gold": 160, "items": ["R04", "H08", "F08"]},

    "b1_ghost": {"gold": 170, "items": ["C04", "E08", "G08"]},
    "b1_ritual": {"gold": 180, "items": ["R05", "W08", "H08"]},

    "c1_event": {"gold": 20, "items": ["T01"]},
    "c1_rest": {"gold": 10, "items": ["T01"]},
    "c5_jieting": {"gold": 25, "items": ["T02"]},
}

static func has_level(level_id: String) -> bool:
    return REWARDS.has(level_id)

static func get_reward(level_id: String) -> Dictionary:
    return REWARDS.get(level_id, {"gold": 0, "items": []})

static func gold_for(level_id: String) -> int:
    return int(get_reward(level_id).get("gold", 0))

static func item_pool(level_id: String) -> Array:
    return get_reward(level_id).get("items", [])

static func is_boss_level(level_id: String) -> bool:
    return LevelWaves.has_boss_wave(level_id)

## Every clear grants one item; boss stages add two extra drops.
static func reward_item_count(level_id: String) -> int:
    return 3 if is_boss_level(level_id) else 1

static func pick_items(level_id: String, rng: RandomNumberGenerator, count: int) -> Array:
    var pool := item_pool(level_id)
    var picked: Array = []
    if pool.is_empty() or count <= 0:
        return picked
    var start := rng.randi_range(0, pool.size() - 1) if rng != null else 0
    for offset in count:
        picked.append(str(pool[(start + offset) % pool.size()]))
    return picked

static func pick_item(level_id: String, rng: RandomNumberGenerator) -> String:
    var picked := pick_items(level_id, rng, 1)
    if picked.is_empty():
        return ""
    return str(picked[0])

## Applies the stage reward to every live player. Returns a short summary used
## by the result screen. Safe to call offline or on the authority only.
static func grant(players: Array, level_id: String, rng: RandomNumberGenerator) -> Dictionary:
    var reward := get_reward(level_id)
    var gold := int(reward.get("gold", 0))
    var item_ids := pick_items(level_id, rng, reward_item_count(level_id))
    var granted := 0
    for player_node in players:
        if player_node == null or not is_instance_valid(player_node):
            continue
        if gold > 0 and player_node.has_method("add_gold"):
            player_node.add_gold(gold)
        if player_node.has_method("apply_item"):
            for item_id in item_ids:
                var item := ItemDatabase.get_item(str(item_id))
                if not item.is_empty():
                    player_node.apply_item(item)
        granted += 1
    return {
        "gold": gold,
        "item_id": str(item_ids[0]) if not item_ids.is_empty() else "",
        "item_ids": item_ids,
        "players": granted,
    }
