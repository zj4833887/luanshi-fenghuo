extends Node2D

const DirectorBudget := preload("res://game/scripts/combat/director_budget.gd")
const EnemyAffix := preload("res://game/scripts/enemies/enemy_affix.gd")

@export var base_spawn_interval: float = 4.0
@export var minimum_spawn_interval: float = 1.5
@export var spawn_acceleration: float = 0.95
@export var maximum_enemies: int = 12
@export var enemy_scene: PackedScene
@export var enemy_scenes: Array[PackedScene] = []
@export var difficulty_tier_scene_sets: Array[PackedScene] = []
@export var global_difficulty: int = 1
@export var use_budget_director: bool = true

var spawn_timer: float = 0.0
var scene_index: int = 0
var difficulty_tier: int = 1
var elapsed_time: float = 0.0
var current_spawn_interval: float
var current_maximum_enemies: int
var _global_difficulty_applied: bool = false
var _next_enemy_id: int = 1
var _director := DirectorBudget.new()
var _spawn_cooldown: float = 0.0
var _bonus_difficulty: int = 0
var _cycle_count: int = 0
var _cycle_applied: bool = false

func _ready() -> void:
    current_spawn_interval = base_spawn_interval
    current_maximum_enemies = maximum_enemies
    if use_budget_director:
        _director.setup(_count_players(), global_difficulty, _cycle_count)

func set_cycle(cycle: int) -> void:
    _cycle_count = maxi(cycle, 0)
    if use_budget_director and _cycle_applied:
        _director.setup(_count_players(), global_difficulty, _cycle_count)
    elif use_budget_director:
        _cycle_applied = true
        _director.setup(_count_players(), global_difficulty, _cycle_count)

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if not NetworkManager.are_all_clients_ready():
        return

    elapsed_time += delta
    if use_budget_director:
        _director.set_player_count(_count_players())
        _director.tick(delta)
    _update_difficulty()

    spawn_timer -= delta
    if spawn_timer > 0.0:
        return

    var enemies := get_tree().get_nodes_in_group("enemies")
    if enemies.size() >= current_maximum_enemies:
        return

    if use_budget_director:
        _spawn_from_budget()
        spawn_timer = _director.get_spawn_interval()
        return

    var scene: PackedScene
    var scene_id: int = 0
    if enemy_scenes.size() > 0:
        scene_id = scene_index % enemy_scenes.size()
        scene = enemy_scenes[scene_id]
        scene_index += 1
    else:
        scene = enemy_scene
    if scene == null:
        return

    spawn_timer = current_spawn_interval
    var marker_index := randi_range(0, $SpawnPoints.get_child_count() - 1)
    var spawn_point := $SpawnPoints.get_child(marker_index) as Node2D
    var enemy := _instantiate_enemy(scene)
    enemy.name = "Enemy_%d" % _next_enemy_id
    _next_enemy_id += 1
    add_child(enemy)
    enemy.global_position = spawn_point.global_position
    if _cycle_count > 0 and enemy.has_method("apply_cycle_scale"):
        enemy.apply_cycle_scale(_cycle_count)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_enemy_remote", [
            scene_id,
            enemy.name,
            enemy.global_position,
            enemy.maximum_health,
            enemy.current_health,
            enemy.attack_damage,
            enemy.coin_count,
            difficulty_tier
        ])

func _count_players() -> int:
    return maxi(get_tree().get_nodes_in_group("players").size(), 1)

func _spawn_from_budget() -> void:
    var card := _director.pick_card()
    if card.is_empty():
        return
    var affix := _director.pick_affix(_director.difficulty_tier >= 2)
    var cost := float(card["cost"])
    if not affix.is_empty():
        cost *= float(affix["cost_multiplier"])
    if not _director.spend(cost):
        return

    var scene_id := int(card["scene_index"])
    var scene := _get_enemy_scene(scene_id)
    if scene == null:
        return
    var enemy := _instantiate_enemy(scene)
    enemy.name = "Enemy_%d" % _next_enemy_id
    _next_enemy_id += 1
    var spawn_position := _pick_spawn_position()
    add_child(enemy)
    enemy.global_position = spawn_position
    if not affix.is_empty():
        EnemyAffix.apply(enemy, affix)
    if _cycle_count > 0 and enemy.has_method("apply_cycle_scale"):
        enemy.apply_cycle_scale(_cycle_count)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_enemy_remote", [
            scene_id,
            enemy.name,
            enemy.global_position,
            enemy.maximum_health,
            enemy.current_health,
            enemy.attack_damage,
            enemy.coin_count,
            difficulty_tier,
            str(enemy.get_meta("affix_id", "")),
            str(enemy.get_meta("affix_name", "")),
            int(enemy.get("shield_maximum"))
        ])

func _pick_spawn_position() -> Vector2:
    var players := get_tree().get_nodes_in_group("players")
    var anchor := Vector2(1200, 520)
    if not players.is_empty():
        anchor = players[randi() % players.size()].global_position
    var direction := -1.0 if randf() < 0.5 else 1.0
    var distance := randf_range(520.0, 780.0)
    var y_offset := randf_range(-140.0, 40.0)
    return anchor + Vector2(direction * distance, y_offset)

## Summoner-affix minions are created by the enemy itself, but the spawner owns
## the replicated naming/broadcast path so clients see the same minion.
func spawn_affix_minion(origin: Vector2, max_health: int, damage: int) -> void:
    if not BattleAuthority.is_authority:
        return
    var scene := _get_enemy_scene(0)
    if scene == null:
        return
    var minion := scene.instantiate()
    minion.name = "Enemy_%d" % _next_enemy_id
    _next_enemy_id += 1
    minion.maximum_health = max_health
    minion.current_health = max_health
    minion.attack_damage = damage
    minion.coin_count = 0
    add_child(minion)
    minion.global_position = origin + Vector2(randf_range(-70.0, 70.0), 0.0)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_enemy_remote", [
            0,
            minion.name,
            minion.global_position,
            max_health,
            max_health,
            damage,
            0,
            difficulty_tier,
            "",
            "",
            0
        ])

@rpc("authority", "call_remote", "reliable")
func _spawn_enemy_remote(
    scene_id: int,
    enemy_name: String,
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    coins: int,
    tier: int,
    affix_id: String = "",
    affix_name: String = "",
    shield_max: int = 0
) -> void:
    if has_node(enemy_name):
        return
    var scene := _get_enemy_scene(scene_id)
    if scene == null:
        return
    var enemy := scene.instantiate()
    enemy.name = enemy_name
    enemy.maximum_health = max_health
    enemy.current_health = current_health_value
    enemy.attack_damage = damage
    enemy.coin_count = coins
    if affix_id != "":
        enemy.set_meta("affix_id", affix_id)
        enemy.set_meta("affix_name", affix_name)
    if shield_max > 0:
        enemy.set("shield_maximum", shield_max)
        enemy.set("shield_points", shield_max)
    add_child(enemy)
    enemy.global_position = spawn_position
    if affix_id != "":
        EnemyAffix.apply_visual(enemy, {"id": affix_id, "name": affix_name})

func sync_existing_enemies_to(peer_id: int) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    for child in get_children():
        if not child.is_in_group("enemies"):
            continue
        var scene_id := _find_scene_id(child)
        if scene_id < 0:
            continue
        _spawn_enemy_remote.rpc_id(
            peer_id,
            scene_id,
            child.name,
            child.global_position,
            child.maximum_health,
            child.current_health,
            child.attack_damage,
            child.coin_count,
            difficulty_tier,
            str(child.get_meta("affix_id", "")),
            str(child.get_meta("affix_name", "")),
            int(child.get("shield_maximum"))
        )

func _get_enemy_scene(scene_id: int) -> PackedScene:
    if not enemy_scenes.is_empty() and scene_id >= 0 and scene_id < enemy_scenes.size():
        return enemy_scenes[scene_id]
    return enemy_scene

func _find_scene_id(enemy: Node) -> int:
    var path := enemy.scene_file_path
    for index in enemy_scenes.size():
        if enemy_scenes[index] != null and enemy_scenes[index].resource_path == path:
            return index
    if enemy_scene != null and enemy_scene.resource_path == path:
        return 0
    return -1

func broadcast_enemy_position(enemy_name: String, position_value: Vector2) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remote_enemy_position", [enemy_name, position_value])

@rpc("authority", "call_remote", "unreliable")
func _remote_enemy_position(enemy_name: String, position_value: Vector2) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null:
        enemy.global_position = position_value

func broadcast_enemy_health(
    enemy_name: String, current: int, maximum: int, shield: int = -1, shield_max: int = -1
) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(
        self, "_remote_enemy_health", [enemy_name, current, maximum, shield, shield_max]
    )

@rpc("authority", "call_remote", "reliable")
func _remote_enemy_health(
    enemy_name: String, current: int, maximum: int, shield: int = -1, shield_max: int = -1
) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null and enemy.has_method("apply_remote_health"):
        enemy.apply_remote_health(current, maximum, shield, shield_max)

func broadcast_enemy_death(enemy_name: String) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remote_enemy_death", [enemy_name])

@rpc("authority", "call_remote", "reliable")
func _remote_enemy_death(enemy_name: String) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null and enemy.has_method("apply_remote_death"):
        enemy.apply_remote_death()

func _update_difficulty() -> void:
    if use_budget_director:
        difficulty_tier = _director.difficulty_tier + _bonus_difficulty
    else:
        if not _global_difficulty_applied:
            _global_difficulty_applied = true
            elapsed_time += 30.0 * float(global_difficulty - 1)
        difficulty_tier = 1 + int(elapsed_time / 30.0) + _bonus_difficulty
    current_spawn_interval = maxf(
        minimum_spawn_interval,
        base_spawn_interval * pow(spawn_acceleration, difficulty_tier - 1)
    )
    current_maximum_enemies = maximum_enemies + difficulty_tier - 1

func _instantiate_enemy(scene: PackedScene) -> Node2D:
    var enemy := scene.instantiate()
    if enemy.has_method("apply_difficulty_tier"):
        enemy.apply_difficulty_tier(difficulty_tier)
    return enemy

func increase_difficulty(amount: int) -> void:
    _bonus_difficulty += maxi(amount, 0)
