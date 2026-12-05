extends RefCounted

## Per-level wave choreography for all 25 campaign stages.
## Pure data + static lookups so both the runtime director and the smoke test
## read exactly the same table.

## Order matters: this index is broadcast to clients, which resolve it against
## the EnemySpawner.enemy_scenes array. Appending is safe, reordering is not.
const ENEMY_ORDER: Array[String] = [
    "infantry", "spearman", "archer", "shieldman", "warlock",
    "cavalry", "catapult", "rattan", "beast",
]
const ENEMY_SCENES := {
    "infantry": "res://game/scenes/enemies/enemy.tscn",
    "spearman": "res://game/scenes/enemies/spearman.tscn",
    "archer": "res://game/scenes/enemies/archer.tscn",
    "shieldman": "res://game/scenes/enemies/shieldman.tscn",
    "warlock": "res://game/scenes/enemies/warlock.tscn",
    "cavalry": "res://game/scenes/enemies/cavalry.tscn",
    "catapult": "res://game/scenes/enemies/catapult.tscn",
    "rattan": "res://game/scenes/enemies/rattan.tscn",
    "beast": "res://game/scenes/enemies/beast.tscn",
}

## First chapter a heavy unit may appear in. Chapter 1 and 2 stay readable with
## the three light types; shieldmen anchor the line from chapter 3, warlocks
## force the player to close distance from chapter 4, and the nastier specialists
## wait for the later chapters and the hidden ones.
const SHIELDMAN_FROM_CHAPTER := 3
const WARLOCK_FROM_CHAPTER := 4
const CAVALRY_FROM_CHAPTER := 4
const CATAPULT_FROM_CHAPTER := 5
const RATTAN_FROM_CHAPTER := 6
const BEAST_FROM_CHAPTER := 6

const ELITE_AFFIXES: Array[String] = ["shielded", "frenzied", "summoner", "fire_arrows"]
const ELITE_CHANCE_PERCENT := 30

## Wave entry shape:
##   {"delay": float, "interval": float, "spawns": [[enemy_type, count], ...],
##    "boss": bool, "elite": bool}
## "delay" is the pause before the wave starts, "interval" the gap between
## individual spawns inside the wave. "elite" marks a wave that should carry one
## affix elite from difficulty tier 3 on; see elite_affix_for_wave(). The current
## LevelWaveDirector still only rolls the final non-boss wave, so it does not
## read this marker yet.
const WAVE_TABLE := {
    # --- Chapter 1 · 黄巾之乱 ---
    "c1_camp": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 4], ["spearman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["archer", 2]], "elite": true},
    ]},
    "c1_village": {"waves": [
        {"delay": 0.0, "interval": 0.9, "spawns": [["infantry", 2], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 3], ["archer", 3]], "elite": true},
    ]},
    "c1_camp_b": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3], ["spearman", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 2], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 2], ["spearman", 2], ["archer", 2]], "elite": true},
    ]},
    "c1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 3], ["archer", 3]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},
    "c1_altar": {"waves": [
        {"delay": 0.0, "interval": 1.0, "spawns": [["infantry", 2], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.9, "spawns": [["infantry", 2], ["spearman", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.8, "spawns": [["spearman", 2], ["archer", 3]], "elite": true},
    ]},

    # --- Chapter 2 · 讨伐董卓 ---
    "c2_hulao": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 2]], "elite": true},
    ]},
    "c2_luoyang": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 3], ["archer", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 2]], "elite": true},
    ]},
    "c2_boss": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["spearman", 4], ["archer", 2]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},
    "c2_altar": {"waves": [
        {"delay": 0.0, "interval": 1.0, "spawns": [["infantry", 2], ["archer", 3]]},
        {"delay": 2.0, "interval": 0.9, "spawns": [["spearman", 3], ["archer", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.8, "spawns": [["infantry", 3], ["spearman", 2], ["archer", 2]], "elite": true},
    ]},

    # --- Chapter 3 · 官渡之战 ---
    "c3_wuchao": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 3], ["spearman", 4]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 4], ["shieldman", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 5], ["archer", 4], ["shieldman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 4], ["shieldman", 2]], "elite": true},
    ]},
    "c3_banner": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 6], ["archer", 4], ["shieldman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 6], ["archer", 4], ["shieldman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 3], ["spearman", 3], ["archer", 4], ["shieldman", 3]], "elite": true},
    ]},
    "c3_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 3], ["spearman", 6], ["shieldman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 3], ["archer", 6], ["shieldman", 2]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Chapter 4 · 赤壁之战 ---
    "c4_water": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 6], ["archer", 5], ["shieldman", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["archer", 5], ["warlock", 2], ["cavalry", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 3], ["archer", 5], ["shieldman", 2], ["warlock", 2], ["cavalry", 2]], "elite": true},
    ]},
    "c4_fire_ship": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 6], ["archer", 6], ["warlock", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 5], ["archer", 7], ["shieldman", 3], ["cavalry", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["spearman", 3], ["archer", 3], ["shieldman", 2], ["warlock", 3], ["cavalry", 3]], "elite": true},
    ]},
    "c4_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 6], ["archer", 5], ["warlock", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 3], ["archer", 4], ["shieldman", 3], ["cavalry", 2]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Chapter 5 · 入蜀北伐 ---
    "c5_jiange": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 7], ["archer", 5], ["shieldman", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 4], ["warlock", 3], ["catapult", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 6], ["archer", 6], ["shieldman", 3], ["warlock", 2], ["catapult", 2]], "elite": true},
    ]},
    "c5_wuzhangyuan": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 5], ["archer", 6]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 7], ["archer", 6], ["warlock", 3], ["catapult", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 4], ["shieldman", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 5], ["spearman", 4], ["archer", 4], ["shieldman", 3], ["warlock", 3], ["catapult", 2]], "elite": true},
    ]},
    "c5_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["spearman", 5], ["archer", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 7], ["archer", 5], ["shieldman", 3], ["cavalry", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 4], ["spearman", 4], ["archer", 4], ["warlock", 3], ["catapult", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 6], ["archer", 6], ["shieldman", 3], ["warlock", 2], ["cavalry", 2]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Hidden · 南蛮之地 ---
    "n1_poison": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 6], ["spearman", 8], ["beast", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["archer", 7], ["spearman", 9], ["shieldman", 3], ["rattan", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 8], ["archer", 8], ["warlock", 4], ["beast", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 4], ["archer", 6], ["shieldman", 4], ["rattan", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 9], ["archer", 8], ["shieldman", 3], ["warlock", 4], ["beast", 4], ["rattan", 2]], "elite": true},
    ]},
    "n1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 7], ["archer", 8], ["beast", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 9], ["archer", 8], ["warlock", 4], ["rattan", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 9], ["spearman", 8], ["shieldman", 4], ["beast", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 4], ["archer", 6], ["shieldman", 3], ["warlock", 3], ["rattan", 3], ["catapult", 2]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Hidden · 北邙山 ---
    "b1_mix": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 7], ["spearman", 8], ["cavalry", 2]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["archer", 10], ["spearman", 7], ["shieldman", 4], ["rattan", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 9], ["archer", 8], ["warlock", 5], ["beast", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 10], ["shieldman", 5], ["catapult", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 8], ["archer", 10], ["shieldman", 4], ["warlock", 5], ["cavalry", 3], ["rattan", 3], ["beast", 3]], "elite": true},
    ]},
    "b1_boss": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 8], ["cavalry", 3]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["archer", 10], ["spearman", 8], ["warlock", 5], ["rattan", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 10], ["archer", 8], ["shieldman", 5], ["catapult", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 8], ["spearman", 4], ["archer", 6], ["shieldman", 4], ["warlock", 4], ["beast", 4], ["rattan", 3]], "elite": true},
        {"delay": 3.0, "interval": 0.0, "spawns": [], "boss": true},
    ]},

    # --- Expansion stages · 章节内新增支线 ---
    "c1_road": {"waves": [
        {"delay": 0.0, "interval": 0.9, "spawns": [["infantry", 2], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.8, "spawns": [["infantry", 2], ["spearman", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.8, "spawns": [["archer", 2], ["infantry", 1]], "elite": true},
    ]},
    "c1_river": {"waves": [
        {"delay": 0.0, "interval": 0.9, "spawns": [["infantry", 3]]},
        {"delay": 2.0, "interval": 0.8, "spawns": [["archer", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.8, "spawns": [["spearman", 3]], "elite": true},
    ]},
    "c1_supply": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["archer", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 1]], "elite": true},
    ]},

    "c2_gate": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 2], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 2]], "elite": true},
    ]},
    "c2_ferry": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 2], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 2]], "elite": true},
    ]},
    "c2_night": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 3]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 2], ["archer", 2]], "elite": true},
    ]},

    "c3_patrol": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 3], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 3], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 2], ["archer", 1]], "elite": true},
    ]},
    "c3_night": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["archer", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 4]], "elite": true},
    ]},
    "c3_ambush": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 3], ["archer", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 2], ["archer", 1]], "elite": true},
    ]},

    "c4_fog": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 4], ["archer", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["warlock", 2], ["cavalry", 2]], "elite": true},
    ]},
    "c4_chain": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 4], ["warlock", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["cavalry", 2], ["archer", 2]], "elite": true},
    ]},
    "c4_last_stand": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 5]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 4], ["warlock", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 2], ["cavalry", 2]], "elite": true},
    ]},

    "c5_cliff": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 5], ["archer", 1]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 4], ["archer", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 2], ["catapult", 2]], "elite": true},
    ]},
    "c5_supply": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 4], ["warlock", 1]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["cavalry", 2], ["catapult", 2]], "elite": true},
    ]},
    "c5_camp": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["spearman", 4], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 3], ["warlock", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["infantry", 3], ["catapult", 2]], "elite": true},
    ]},
    "c5_final": {"waves": [
        {"delay": 0.0, "interval": 0.8, "spawns": [["infantry", 4], ["archer", 2]]},
        {"delay": 2.0, "interval": 0.7, "spawns": [["spearman", 3], ["cavalry", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.7, "spawns": [["shieldman", 3], ["warlock", 2]], "elite": true},
    ]},

    "n1_swamp": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 8], ["beast", 2]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 8], ["archer", 6], ["rattan", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["shieldman", 4], ["warlock", 4], ["beast", 3]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["rattan", 2]], "elite": true},
    ]},
    "n1_hunt": {"waves": [
        {"delay": 0.0, "interval": 0.7, "spawns": [["infantry", 8], ["beast", 2]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["spearman", 8], ["archer", 6], ["rattan", 2]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["shieldman", 4], ["cavalry", 4], ["beast", 4]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["rattan", 2]], "elite": true},
    ]},

    "b1_ghost": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 10], ["cavalry", 5]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["archer", 10], ["spearman", 6]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["shieldman", 6], ["warlock", 5], ["beast", 5]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["spearman", 5], ["archer", 5]], "elite": true},
    ]},
    "b1_ritual": {"waves": [
        {"delay": 0.0, "interval": 0.6, "spawns": [["infantry", 9], ["cavalry", 4], ["rattan", 3]]},
        {"delay": 2.0, "interval": 0.6, "spawns": [["archer", 10], ["spearman", 6]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["shieldman", 6], ["warlock", 5], ["beast", 5]], "elite": true},
        {"delay": 2.0, "interval": 0.6, "spawns": [["infantry", 6], ["spearman", 5], ["archer", 5]], "elite": true},
    ]},

    # --- Non-combat stages ---
    "c1_event": {"non_combat": true, "waves": []},
    "c1_rest": {"non_combat": true, "waves": []},
    "c5_jieting": {"non_combat": true, "waves": []},
}

static func has_level(level_id: String) -> bool:
    return WAVE_TABLE.has(level_id)

## Chapter position of a stage, counting the two hidden chapters as 6 and 7 so
## unlock gating has one comparable number.
static func chapter_for_level(level_id: String) -> int:
    if level_id.begins_with("c1_"):
        return 1
    if level_id.begins_with("c2_"):
        return 2
    if level_id.begins_with("c3_"):
        return 3
    if level_id.begins_with("c4_"):
        return 4
    if level_id.begins_with("c5_"):
        return 5
    if level_id.begins_with("n1_"):
        return 6
    if level_id.begins_with("b1_"):
        return 7
    return 1

## Heavy units are locked out of the early chapters so the first two chapters
## stay readable with the three light types only.
static func enemy_unlock_chapter(enemy_type: String) -> int:
    match enemy_type:
        "shieldman":
            return SHIELDMAN_FROM_CHAPTER
        "warlock":
            return WARLOCK_FROM_CHAPTER
        "cavalry":
            return CAVALRY_FROM_CHAPTER
        "catapult":
            return CATAPULT_FROM_CHAPTER
        "rattan":
            return RATTAN_FROM_CHAPTER
        "beast":
            return BEAST_FROM_CHAPTER
        _:
            return 1

static func enemy_allowed_in_level(level_id: String, enemy_type: String) -> bool:
    return chapter_for_level(level_id) >= enemy_unlock_chapter(enemy_type)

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

## Deterministic elite for one marked wave. Tiers below 3 never roll an elite,
## wave 1 stays clean, and boss waves never carry one. This is the integration
## point for the director to read the per-wave "elite" marker.
static func elite_affix_for_wave(
    level_id: String, wave_index: int, difficulty: int, cycle: int
) -> String:
    if difficulty < 3 or is_non_combat(level_id):
        return ""
    var waves := get_waves(level_id)
    if wave_index < 1 or wave_index >= waves.size():
        return ""
    var wave: Dictionary = waves[wave_index]
    if bool(wave.get("boss", false)) or not bool(wave.get("elite", false)):
        return ""
    var value := absi(hash("%s|%d|%d|%d" % [level_id, difficulty, cycle, wave_index]))
    return ELITE_AFFIXES[value % ELITE_AFFIXES.size()]

## Legacy final-wave roll. At tier 3+ the marked final non-boss wave is always
## elite; lower tiers keep the original 30% roll. Boss stages still skip the
## roll because their last wave is the boss itself.
static func elite_affix_for(level_id: String, difficulty: int, cycle: int) -> String:
    if is_non_combat(level_id) or has_boss_wave(level_id) or wave_count(level_id) < 1:
        return ""
    var final_wave := wave_count(level_id) - 1
    if difficulty >= 3:
        return elite_affix_for_wave(level_id, final_wave, difficulty, cycle)
    var value := absi(hash("%s|%d|%d" % [level_id, difficulty, cycle]))
    if value % 100 >= ELITE_CHANCE_PERCENT:
        return ""
    var index := int(value / 100) % ELITE_AFFIXES.size()
    return ELITE_AFFIXES[index]

static func scene_path_for(enemy_type: String) -> String:
    return str(ENEMY_SCENES.get(enemy_type, ENEMY_SCENES["infantry"]))

static func scene_index_for(enemy_type: String) -> int:
    return maxi(ENEMY_ORDER.find(enemy_type), 0)
