extends Node

## Drives the per-level wave table: spawns each wave, waits for it to be
## cleared, then advances. Boss waves hand off to the level controller so the
## existing boss flow (HUD bar, defeat handling, progression) stays untouched.

signal wave_started(index: int, total: int)
signal wave_cleared(index: int, total: int)
signal all_waves_cleared

const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const LevelRewards := preload("res://game/scripts/campaign/level_rewards.gd")
const EnemyAffix := preload("res://game/scripts/enemies/enemy_affix.gd")

const AFFIX_NAMES := {
    "shielded": "护盾",
    "frenzied": "狂暴",
    "summoner": "召唤",
    "fire_arrows": "火矢",
}

const HUD_UPDATE_INTERVAL := 0.2
const HUD_HINT_DURATION := 0.25
const BOSS_CLEAR_DELAY := 2.0
## Authored wave counts are tuned for one player. Co-op is the headline
## feature, so each extra hero adds a share of the wave instead of just
## splitting the same four enemies. 0.45/player keeps a 4-person room at about
## 2.3x solo pressure, matching how the budget director scales the linear flow.
const EXTRA_PLAYER_SHARE := 0.45
## Cap the multiplier so a thin late-game wave never becomes a crowd.
const MAX_SQUAD_MULTIPLIER := 2.6

var level_id: String = ""
var difficulty_tier: int = 1
var cycle_count: int = 0
var objective_manager: Node
var spawner: Node2D
var controller: Node

var _waves: Array = []
var _wave_index: int = -1
var _phase: String = "idle"
var _delay_timer: float = 0.0
var _spawn_timer: float = 0.0
var _spawn_interval: float = 0.8
var _spawn_queue: Array = []
var _elite_affix: String = ""
var _elite_pending: bool = false
## Set by RoomManager when the current room is an elite room, so the wave marks two
## elites instead of one.
var _elite_room: bool = false
var _elite_quota: int = 1
var _wave_nodes: Array = []
var _reward_granted: bool = false
var _next_enemy_id: int = 1
var _boss_wave: bool = false
var _boss_connected: bool = false
var _hud_timer: float = 0.0
var _boss_clear_timer: float = 0.0
## When true the director stops advancing on its own: the room manager decides
## which wave plays next (branching exploration). Wave "index" is then just the
## authored wave slot, not a linear counter.
var _manual_mode: bool = false

func setup(
    level_id_value: String,
    objective_manager_value: Node,
    spawner_value: Node2D,
    controller_value: Node,
    difficulty_value: int = 1,
    cycle_value: int = 0
) -> bool:
    level_id = level_id_value
    objective_manager = objective_manager_value
    spawner = spawner_value
    controller = controller_value
    difficulty_tier = clampi(difficulty_value, 1, 10)
    cycle_count = maxi(cycle_value, 0)
    _waves = LevelWaves.get_waves(level_id)
    if _waves.is_empty():
        _phase = "idle"
        return false
    if spawner != null and is_instance_valid(spawner):
        spawner.set_physics_process(false)
    _phase = "delay"
    _wave_index = -1
    _delay_timer = 0.0
    _hud_timer = 0.0
    _boss_clear_timer = 0.0
    set_physics_process(true)
    return true

func is_active() -> bool:
    return _phase != "idle" and _phase != "done"

## Switches the director to room-driven mode: it will not advance to the next
## authored wave by itself, and start_wave() must be called per room instead.
func set_manual_mode(enabled: bool = true) -> void:
    _manual_mode = enabled

func is_manual_mode() -> bool:
    return _manual_mode

## Replaces the authored wave list with a paced plan from LevelPacing. Must be
## called before the first wave starts (the controller calls it right after
## setup()). Each entry keeps a `source_wave_index` so elite markers still
## resolve against the authored table.
func apply_wave_plan(waves: Array) -> void:
    if waves.is_empty():
        return
    _waves = waves.duplicate(true)
    _wave_index = -1
    _phase = "delay"
    _delay_timer = 0.0

func get_wave_plan_size() -> int:
    return _waves.size()

## RoomManager calls this before starting a wave so elite rooms are visibly and
## mechanically harder than battle rooms, not just differently coloured on the map.
func set_elite_room(value: bool) -> void:
    _elite_room = value

func is_elite_room() -> bool:
    return _elite_room

## Room mode: the finale room was cleared, so the level is over. Grants the
## reward and runs the same finish path as a linear level.
func finish_level() -> void:
    if _phase == "done":
        return
    _grant_reward()
    _finish()

## Plays one specific authored wave. Used by the room manager when the player
## enters a room. `wave_index` is the room's wave slot (its layer).
func start_wave(wave_index: int) -> void:
    if _waves.is_empty():
        return
    var index := clampi(wave_index, 0, _waves.size() - 1)
    _wave_index = index - 1
    _phase = "delay"
    _elite_affix = ""
    _elite_pending = false
    _wave_nodes.clear()
    _spawn_queue.clear()
    _boss_wave = bool(_waves[index].get("boss", false))
    _boss_connected = false
    _reward_granted = _reward_granted and index < _waves.size() - 1
    _delay_timer = 0.0
    set_physics_process(true)
    _begin_current_wave()

func current_wave() -> int:
    return _wave_index + 1

func total_waves() -> int:
    return _waves.size()

## How many times bigger the current wave is than authored, purely from squad
## size. Exposed for tests and the HUD so the number is auditable.
func count_ratio() -> float:
    return _squad_ratio(_player_total())

func _player_total() -> int:
    return get_tree().get_nodes_in_group("players").size()

static func _squad_ratio(player_total: int) -> float:
    if player_total <= 1:
        return 1.0
    return minf(1.0 + EXTRA_PLAYER_SHARE * float(player_total - 1), MAX_SQUAD_MULTIPLIER)

## Round the authored count up to the squad size. Small authored groups (1-2)
## grow at half weight so a single-objective wave never becomes a crowd.
static func _scale_count(count: int, player_total: int) -> int:
    if count <= 0 or player_total <= 1:
        return count
    var ratio := _squad_ratio(player_total)
    if count <= 2:
        ratio = 1.0 + (ratio - 1.0) * 0.5
    return maxi(count, int(round(float(count) * ratio)))

func _squad_count(count: int) -> int:
    return _scale_count(count, _player_total())

func get_phase() -> String:
    return _phase

func get_progress_text() -> String:
    match _phase:
        "delay":
            var seconds := maxi(int(ceil(_delay_timer)), 0)
            if _wave_index < 0:
                return "准备迎敌 · %ds" % seconds
            return "下一波来袭 · %ds" % seconds
        "spawning", "waiting":
            return "第 %d/%d 波 · 剩余 %d" % [_wave_index + 1, _waves.size(), _remaining_enemies()]
        "boss_clear":
            return "清场中 · Boss 即将登场"
        "boss":
            return "Boss 战 · 剩余 %d" % _remaining_enemies()
    return ""

func _physics_process(delta: float) -> void:
    if _phase == "idle" or _phase == "done" or _phase == "waiting_room":
        return
    if not BattleAuthority.is_authority:
        return
    _tick_hud(delta)
    match _phase:
        "delay":
            _delay_timer -= delta
            if _delay_timer <= 0.0:
                _begin_current_wave()
        "spawning":
            _tick_spawning(delta)
        "waiting":
            if _wave_nodes_cleared():
                _on_wave_cleared()
        "boss_clear":
            _boss_clear_timer -= delta
            if _boss_clear_timer <= 0.0:
                _phase = "boss"
                _spawn_boss()
        "boss":
            if _boss_is_gone():
                _finish()

func _begin_current_wave() -> void:
    _wave_index += 1
    if _wave_index >= _waves.size():
        _finish()
        return
    var wave: Dictionary = _waves[_wave_index]
    _boss_wave = bool(wave.get("boss", false))
    _elite_affix = ""
    if not _boss_wave:
        # Per-wave elite marks (tier 3+) take priority; fall back to the
        # legacy final-wave roll so older tables keep their behaviour.
        var authored_index := int(wave.get("source_wave_index", _wave_index))
        var marked := LevelWaves.elite_affix_for_wave(
            level_id, authored_index, difficulty_tier, cycle_count
        )
        if marked != "":
            _elite_affix = marked
        elif authored_index == LevelWaves.wave_count(level_id) - 1:
            _elite_affix = LevelWaves.elite_affix_for(level_id, difficulty_tier, cycle_count)
    _elite_pending = _elite_affix != ""
    # Elite rooms mark two elites per wave instead of one, which is what makes the
    # elite door on the map a real difficulty step rather than a palette swap.
    _elite_quota = 2 if (_elite_room and _elite_pending) else 1
    _wave_nodes.clear()
    _spawn_queue.clear()
    for spawn in wave.get("spawns", []):
        var enemy_type := str(spawn[0])
        var count := int(spawn[1])
        count = _squad_count(count)
        for _i in count:
            _spawn_queue.append(enemy_type)
    _spawn_interval = float(wave.get("interval", 0.8))
    # More bodies on the same cadence turns a wave into a queue. Tighten the
    # interval with the squad size, but never below a readable 0.34s.
    _spawn_interval = clampf(_spawn_interval / sqrt(maxf(count_ratio(), 1.0)), 0.34, 1.2)
    _spawn_timer = 0.0
    wave_started.emit(_wave_index, _waves.size())
    _announce("第 %d / %d 波" % [_wave_index + 1, _waves.size()])
    if _boss_wave:
        _phase = "boss_clear"
        _boss_clear_timer = BOSS_CLEAR_DELAY
        _announce("清场 · Boss 即将登场")
        return
    if _spawn_queue.is_empty():
        _phase = "waiting"
        return
    _phase = "spawning"

func _tick_spawning(delta: float) -> void:
    _spawn_timer -= delta
    if _spawn_timer <= 0.0:
        if not _spawn_queue.is_empty():
            var enemy_type := str(_spawn_queue.pop_front())
            _spawn_enemy(enemy_type)
            _spawn_timer = maxf(_spawn_interval, 0.05)
        else:
            _spawn_timer = 0.0
    if _spawn_queue.is_empty() and _spawn_timer <= 0.0:
        _phase = "waiting"

func _spawn_enemy(enemy_type: String) -> void:
    var scene_path := LevelWaves.scene_path_for(enemy_type)
    var scene := load(scene_path) as PackedScene
    if scene == null:
        return
    var enemy := scene.instantiate()
    enemy.name = "WaveEnemy_%d" % _next_enemy_id
    _next_enemy_id += 1
    add_child(enemy)
    enemy.global_position = _pick_spawn_position()
    if enemy.has_method("apply_difficulty_tier"):
        enemy.apply_difficulty_tier(difficulty_tier)
    if cycle_count > 0 and enemy.has_method("apply_cycle_scale"):
        enemy.apply_cycle_scale(cycle_count)
    if _elite_pending and _elite_quota > 0:
        _elite_quota -= 1
        if _elite_quota <= 0:
            _elite_pending = false
        _apply_affix(enemy, _elite_affix)
    _wave_nodes.append(enemy)
    if enemy.has_signal("died"):
        enemy.died.connect(_on_wave_enemy_died)
    if NetworkManager.is_network_active() and multiplayer.is_server() and spawner != null:
        NetworkManager.broadcast_to_ready(spawner, "_spawn_enemy_remote", [
            LevelWaves.scene_index_for(enemy_type),
            enemy.name,
            enemy.global_position,
            enemy.maximum_health,
            enemy.current_health,
            enemy.attack_damage,
            enemy.coin_count,
            difficulty_tier,
            str(enemy.get_meta("affix_id", "")),
            str(enemy.get_meta("affix_name", "")),
            int(enemy.get("shield_maximum")),
        ])

func _apply_affix(enemy: Node, affix_id: String) -> void:
    EnemyAffix.apply(enemy, {"id": affix_id, "name": str(AFFIX_NAMES.get(affix_id, affix_id))})

func _on_wave_enemy_died() -> void:
    pass

func _wave_nodes_cleared() -> bool:
    for node in _wave_nodes:
        if node != null and is_instance_valid(node) and not node.is_queued_for_deletion():
            return false
    return true

func _on_wave_cleared() -> void:
    wave_cleared.emit(_wave_index, _waves.size())
    if _manual_mode:
        # Room mode: stop here. The room manager opens doors and calls
        # start_wave() again when the player commits to a branch.
        # The finale room clears the level inside the signal above, so do not
        # stomp the "done" phase back to "waiting_room" in that case.
        if _phase != "done":
            _phase = "waiting_room"
        _wave_nodes.clear()
        _spawn_queue.clear()
        return
    if _wave_index >= _waves.size() - 1:
        _grant_reward()
        _finish()
        return
    var next_wave: Dictionary = _waves[_wave_index + 1]
    _phase = "delay"
    _delay_timer = float(next_wave.get("delay", 3.0))
    _announce("下一波来袭")

func _spawn_boss() -> void:
    if controller == null or not is_instance_valid(controller):
        return
    if controller.has_method("_spawn_boss"):
        controller.call("_spawn_boss")
    var boss: Node = controller.get("_boss_node")
    if boss != null and is_instance_valid(boss) and not _boss_connected:
        if boss.has_signal("boss_defeated"):
            boss.connect("boss_defeated", _on_boss_defeated)
            _boss_connected = true

func _on_boss_defeated() -> void:
    _grant_reward()

func _boss_is_gone() -> bool:
    if controller == null or not is_instance_valid(controller):
        return true
    var boss: Node = controller.get("_boss_node")
    if boss == null or not is_instance_valid(boss):
        return true
    return boss.is_queued_for_deletion()

func _finish() -> void:
    _phase = "done"
    set_physics_process(false)
    all_waves_cleared.emit()
    if objective_manager != null and is_instance_valid(objective_manager):
        var is_survive := false
        if objective_manager.get("objective_type") != null:
            is_survive = int(objective_manager.get("objective_type")) == 0
        if is_survive and objective_manager.has_method("complete"):
            objective_manager.complete()

func _grant_reward() -> void:
    if _reward_granted:
        return
    _reward_granted = true
    if not BattleAuthority.is_authority:
        return
    var players := get_tree().get_nodes_in_group("players")
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(level_id) + difficulty_tier * 7919 + cycle_count * 104729
    LevelRewards.grant(players, level_id, rng)

func _announce(text: String) -> void:
    if objective_manager != null and is_instance_valid(objective_manager):
        if objective_manager.has_method("notify_mechanic_progress"):
            objective_manager.call("notify_mechanic_progress", text, 2.2)

func _tick_hud(delta: float) -> void:
    if objective_manager == null or not is_instance_valid(objective_manager):
        return
    if not objective_manager.has_method("notify_mechanic_progress"):
        return
    _hud_timer += delta
    if _hud_timer < HUD_UPDATE_INTERVAL:
        return
    _hud_timer = 0.0
    var text := get_progress_text()
    if text == "":
        return
    objective_manager.call("notify_mechanic_progress", text, HUD_HINT_DURATION)

func _remaining_enemies() -> int:
    if _phase == "boss" or _phase == "boss_clear":
        return 0 if _boss_is_gone() else 1
    var count := _spawn_queue.size()
    for node in _wave_nodes:
        if node != null and is_instance_valid(node) and not node.is_queued_for_deletion():
            count += 1
    return count

func _pick_spawn_position() -> Vector2:
    var players := get_tree().get_nodes_in_group("players")
    var anchor := Vector2(1200, 520)
    if not players.is_empty():
        anchor = players[randi() % players.size()].global_position
    var direction := -1.0 if randf() < 0.5 else 1.0
    var distance := randf_range(520.0, 760.0)
    var y_offset := randf_range(-120.0, 40.0)
    var pos := anchor + Vector2(direction * distance, y_offset)
    if controller != null and is_instance_valid(controller):
        var rooms: Node = controller.get("room_manager")
        if rooms != null and rooms.has_method("clamp_position"):
            pos = rooms.clamp_position(pos)
    return pos
