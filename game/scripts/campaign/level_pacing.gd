extends RefCounted

## Level pacing: the authored wave tables are short tutorial-sized bursts, but
## a chapter run (3-4 stages including the boss) should last about 20 minutes.
## This module expands a stage into a deterministic wave plan whose estimated
## clear time matches the stage's share of that budget:
##
##   * every room plays one plan entry (room mode) or one wave (linear mode)
##   * each entry reuses an authored wave, repeated `density` times so a room
##     holds roughly ENEMIES_PER_ROOM enemies instead of 3-6
##   * the number of rooms is derived from the target time, not hand-authored
##   * boss stages keep the authored boss wave untouched at the end
##
## The estimate is a model (spawn interval + a fixed seconds-per-kill budget +
## room overhead), not a simulation. Tests pin the model and the plan shape;
## real clear times still need human playtests.

const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

## One chapter run (all layers + boss) targets 20 minutes.
const RUN_TARGET_SECONDS := 1200.0
const MIN_STAGE_SECONDS := 240.0
const MAX_STAGE_SECONDS := 460.0
## Model constants.
const SECONDS_PER_ENEMY := 2.1
const ROOM_OVERHEAD_SECONDS := 3.0
const BOSS_ESTIMATE_SECONDS := 90.0
## A room used to hold ~16 bodies, which a levelled hero cleared before the
## crowd ever read as a fight. 20 puts more bodies into each room while
## staying inside the stage-budget band the pacing tests pin, so early stages
## stop feeling like a single empty wave.
const ENEMIES_PER_ROOM := 20
const MAX_ROOMS_PER_STAGE := 16
## Tiny authored levels keep the old floor of three rooms; the per-stage
## budget decides whether a stage stretches to 8-11 rooms.
const MIN_ROOMS_PER_STAGE := 3
const TOLERANCE := 1.08
## Squad scaling copied from LevelWaveDirector (extra players bring extra
## enemies, which tightens the spawn cadence).
const EXTRA_PLAYER_SHARE := 0.45
const MAX_SQUAD_MULTIPLIER := 2.6

static func stage_target_seconds(layer_index: int, layer_count: int) -> float:
    var layers := maxi(layer_count, 1)
    var base := RUN_TARGET_SECONDS / float(layers)
    return clampf(base, MIN_STAGE_SECONDS, MAX_STAGE_SECONDS)

static func chapter_layer_count(chapter_id: String) -> int:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    return maxi((chapter.get("layers", []) as Array).size(), 1)

## Builds the expanded wave list for one stage. Deterministic in its inputs so
## the host and every client build the same room graph without syncing it.
static func build_plan(
    level_id: String,
    layer_index: int = 0,
    layer_count: int = 3,
    player_total: int = 1
) -> Dictionary:
    var authored: Array = LevelWaves.get_waves(level_id)
    var target := stage_target_seconds(layer_index, layer_count)
    var level := LevelDatabase.get_level(level_id)
    var level_type := str(level.get("type", "battle"))
    if authored.is_empty() or LevelWaves.is_non_combat(level_id) \
            or level_type == "event" or level_type == "rest" or level_type == "curse_altar":
        return {
            "waves": [],
            "target_seconds": 0.0,
            "estimated_seconds": 0.0,
            "total_enemies": 0,
            "room_count": 0,
            "boss": false,
        }
    var has_boss := bool(authored[authored.size() - 1].get("boss", false))
    var source_waves: Array = []
    for index in authored.size():
        if bool(authored[index].get("boss", false)):
            continue
        source_waves.append(authored[index])
    if source_waves.is_empty():
        source_waves.append(authored[0])
    var pre_target := target - BOSS_ESTIMATE_SECONDS if has_boss else target
    pre_target = maxf(pre_target, 60.0)

    var waves: Array = []
    var estimated := 0.0
    var source_index := 0
    var guard := 0
    while guard < MAX_ROOMS_PER_STAGE * 2:
        guard += 1
        if waves.size() >= MAX_ROOMS_PER_STAGE:
            break
        var base_wave: Dictionary = source_waves[source_index % source_waves.size()]
        var density := density_for_wave(base_wave)
        var expanded := _expand_wave(base_wave, density, source_index % source_waves.size(), waves.size())
        var wave_estimate := estimate_wave(expanded, player_total)
        if waves.size() >= MIN_ROOMS_PER_STAGE and estimated + wave_estimate > pre_target * TOLERANCE:
            break
        waves.append(expanded)
        estimated += wave_estimate
        source_index += 1
        if estimated >= pre_target:
            break
    if has_boss:
        var boss_wave: Dictionary = authored[authored.size() - 1].duplicate(true)
        boss_wave["source_wave_index"] = authored.size() - 1
        waves.append(boss_wave)
        estimated += BOSS_ESTIMATE_SECONDS
    var total_enemies := 0
    for wave in waves:
        if bool(wave.get("boss", false)):
            continue
        for spawn in wave.get("spawns", []):
            total_enemies += int(spawn[1])
    return {
        "waves": waves,
        "target_seconds": target,
        "estimated_seconds": estimated,
        "total_enemies": total_enemies,
        "room_count": waves.size(),
        "boss": has_boss,
    }

static func wave_enemy_count(wave: Dictionary) -> int:
    var count := 0
    for spawn in wave.get("spawns", []):
        count += int(spawn[1])
    return count

static func density_for_wave(wave: Dictionary) -> int:
    var base := wave_enemy_count(wave)
    if base <= 0:
        return 1
    return clampi(int(ceil(float(ENEMIES_PER_ROOM) / float(base))), 1, 6)

static func _expand_wave(
    wave: Dictionary, density: int, source_index: int, plan_index: int
) -> Dictionary:
    var expanded: Dictionary = wave.duplicate(true)
    expanded["source_wave_index"] = source_index
    expanded["plan_index"] = plan_index
    expanded["density"] = density
    var spawns: Array = []
    for spawn in wave.get("spawns", []):
        if spawn.size() < 2:
            continue
        spawns.append([str(spawn[0]), int(spawn[1]) * density])
    expanded["spawns"] = spawns
    return expanded

static func _squad_ratio(player_total: int) -> float:
    if player_total <= 1:
        return 1.0
    return minf(1.0 + EXTRA_PLAYER_SHARE * float(player_total - 1), MAX_SQUAD_MULTIPLIER)

static func estimate_wave(wave: Dictionary, player_total: int = 1) -> float:
    if bool(wave.get("boss", false)):
        return BOSS_ESTIMATE_SECONDS
    var count := wave_enemy_count(wave)
    if count <= 0:
        return ROOM_OVERHEAD_SECONDS
    var ratio := _squad_ratio(player_total)
    var squad_count := int(round(float(count) * ratio)) if player_total > 1 else count
    var interval := clampf(float(wave.get("interval", 0.8)) / sqrt(maxf(ratio, 1.0)), 0.34, 1.2)
    var spawn_time := float(squad_count) * interval
    var kill_time := float(count) * SECONDS_PER_ENEMY
    return spawn_time + kill_time + ROOM_OVERHEAD_SECONDS

## Total estimated time of a chapter run built from the same model. Used by
## the campaign map preview and the pacing test.
static func estimate_chapter_seconds(chapter_id: String, player_total: int = 1) -> float:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var layers: Array = chapter.get("layers", [])
    var layer_count := maxi(layers.size(), 1)
    var total := 0.0
    for layer_index in layers.size():
        var pick := ""
        var has_boss_layer := false
        for level in layers[layer_index]:
            var level_type := str(level.get("type", "battle"))
            if level_type == "battle" or level_type == "boss":
                pick = str(level.get("id", ""))
                has_boss_layer = level_type == "boss"
                break
        if pick == "":
            continue
        var plan := build_plan(pick, layer_index, layer_count, player_total)
        total += float(plan.get("estimated_seconds", 0.0))
        if has_boss_layer:
            pass
    return total
