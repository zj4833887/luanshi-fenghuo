extends RefCounted

## Per-level wave choreography for all 25 campaign stages.
## Pure data + static lookups so both the runtime director and the smoke test
## read exactly the same table.

const ENEMY_ORDER: Array[String] = ["infantry", "spearman", "archer"]
const ENEMY_SCENES := {
    "infantry": "res://game/scenes/enemies/enemy.tscn",
    "spearman": "res://game/scenes/enemies/spearman.tscn",
    "archer": "res://game/scenes/enemies/archer.tscn",
}

const ELITE_AFFIXES: Array[String] = ["shielded", "frenzied", "summoner", "fire_arrows"]
const ELITE_CHANCE_PERCENT := 30

## Wave entry shape:
##   {"delay": float, "interval": float, "spawns": [[enemy_type, count], ...],
##    "boss": bool}
## "delay" is the pause before the wave starts, "interval" the gap between
## individual spawns inside the wave. Elite affixes are rolled deterministically
## by the director for the final non-boss wave of every stage.
const WAVE_TABLE := {
    # --- Chapter 1 · 黄巾之乱 ---
    "c1_camp": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["infantry", 3], ["spearman", 2]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 3], ["archer", 2]]},
    ]},
    "c1_village": {"waves": [
        {"delay": 0.0, "interval": 0.9, "spawns": [["infantry", 2], ["archer", 2]]},
        {"delay": 3.5, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 2]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 3], ["archer", 2]]},
    ]},
    "c1_camp_b": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3], ["spearman", 1]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["infantry", 1], ["spearman", 2], ["archer", 2]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 2], ["spearman", 2], ["archer", 1]]},
    ]},
    "c1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3], ["archer", 1]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},
    "c1_altar": {"waves": [
        {"delay": 0.0, "interval": 1.0, "spawns": [["infantry", 2], ["archer", 1]]},
        {"delay": 4.0, "interval": 0.9, "spawns": [["infantry", 2], ["spearman", 2]]},
        {"delay": 4.0, "interval": 0.8, "spawns": [["spearman", 2], ["archer", 2]]},
    ]},

    # --- Chapter 2 · 讨伐董卓 ---
    "c2_hulao": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 2]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["spearman", 3], ["archer", 3]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 2], ["spearman", 3], ["archer", 2]]},
    ]},
    "c2_luoyang": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4], ["archer", 2]]},
        {"delay": 3.5, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 3], ["archer", 2]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 2], ["archer", 2]]},
    ]},
    "c2_boss": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 3], ["archer", 2]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},
    "c2_altar": {"waves": [
        {"delay": 0.0, "interval": 1.0, "spawns": [["infantry", 2], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.9, "spawns": [["spearman", 3], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.8, "spawns": [["infantry", 2], ["spearman", 2], ["archer", 2]]},
    ]},

    # --- Chapter 3 · 官渡之战 ---
    "c3_wuchao": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 3], ["spearman", 4]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["spearman", 3], ["archer", 4]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 3], ["archer", 4]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 2]]},
    ]},
    "c3_banner": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 3.5, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 4]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["spearman", 4], ["archer", 4]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 2]]},
    ]},
    "c3_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["infantry", 3], ["spearman", 4]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["spearman", 3], ["archer", 4]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Chapter 4 · 赤壁之战 ---
    "c4_water": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 5]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 3], ["archer", 3]]},
    ]},
    "c4_fire_ship": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 6]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["spearman", 5], ["archer", 5]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 3], ["archer", 3]]},
    ]},
    "c4_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 5]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 3], ["archer", 2]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Chapter 5 · 入蜀北伐 ---
    "c5_jiange": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 5]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["infantry", 5], ["archer", 5]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 3]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["spearman", 5], ["archer", 6]]},
    ]},
    "c5_wuzhangyuan": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 5], ["archer", 6]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 6]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 3]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 5], ["spearman", 4], ["archer", 3]]},
    ]},
    "c5_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 5]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["infantry", 5], ["archer", 5]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 3]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["spearman", 5], ["archer", 6]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Hidden · 南蛮之地 ---
    "n1_poison": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 6], ["spearman", 8]]},
        {"delay": 3.0, "interval": 0.7, "spawns": [["archer", 7], ["spearman", 7]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 6], ["archer", 8]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 4], ["archer", 4]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["spearman", 7], ["archer", 8]]},
    ]},
    "n1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 7], ["archer", 8]]},
        {"delay": 4.0, "interval": 0.7, "spawns": [["spearman", 7], ["archer", 8]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 8]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 4], ["archer", 4]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Hidden · 北邙山 ---
    "b1_mix": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 8]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["archer", 8], ["spearman", 7]]},
        {"delay": 3.0, "interval": 0.6, "spawns": [["infantry", 7], ["archer", 8]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 8]]},
        {"delay": 3.5, "interval": 0.6, "spawns": [["spearman", 8], ["archer", 8]]},
    ]},
    "b1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 8]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["archer", 8], ["spearman", 8]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 8], ["archer", 8]]},
        {"delay": 4.0, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 4], ["archer", 4]]},
        {"delay": 4.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Non-combat stages ---
    "c1_event": {"non_combat": true, "waves": []},
    "c1_rest": {"non_combat": true, "waves": []},
    "c5_jieting": {"non_combat": true, "waves": []},
}

static func has_level(level_id: String) -> bool:
    return WAVE_TABLE.has(level_id)

static func get_entry(level_id: String) -> Dictionary:
    return WAVE_TABLE.get(level_id, {})

static func is_non_combat(level_id: String) -> bool:
    return bool(get_entry(level_id).get("non_combat", false))

static func get_waves(level_id: String) -> Array:
    var entry := get_entry(level_id)
    if entry.is_empty():
        return []
    return entry.get("waves", [])

static func wave_count(level_id: String) -> int:
    return get_waves(level_id).size()

static func has_boss_wave(level_id: String) -> bool:
    for wave in get_waves(level_id):
        if bool(wave.get("boss", false)):
            return true
    return false

static func total_enemies(level_id: String) -> int:
    var total := 0
    for wave in get_waves(level_id):
        for spawn in wave.get("spawns", []):
            total += int(spawn[1])
    return total

## Deterministic 30% elite roll for the final non-boss wave. Boss stages skip
## the roll because their last wave is the boss itself.
static func elite_affix_for(level_id: String, difficulty: int, cycle: int) -> String:
    if is_non_combat(level_id) or has_boss_wave(level_id) or wave_count(level_id) < 1:
        return ""
    var value := absi(hash("%s|%d|%d" % [level_id, difficulty, cycle]))
    if value % 100 >= ELITE_CHANCE_PERCENT:
        return ""
    var index := int(value / 100) % ELITE_AFFIXES.size()
    return ELITE_AFFIXES[index]

static func scene_path_for(enemy_type: String) -> String:
    return str(ENEMY_SCENES.get(enemy_type, ENEMY_SCENES["infantry"]))

static func scene_index_for(enemy_type: String) -> int:
    return maxi(ENEMY_ORDER.find(enemy_type), 0)
