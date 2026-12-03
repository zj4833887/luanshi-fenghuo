extends Node2D

@export var base_spawn_interval: float = 4.0
@export var minimum_spawn_interval: float = 1.5
@export var spawn_acceleration: float = 0.95
@export var maximum_enemies: int = 12
@export var enemy_scene: PackedScene
@export var enemy_scenes: Array[PackedScene] = []
@export var difficulty_tier_scene_sets: Array[PackedScene] = []
@export var global_difficulty: int = 1

var spawn_timer: float = 0.0
var scene_index: int = 0
var difficulty_tier: int = 1
var elapsed_time: float = 0.0
var current_spawn_interval: float
var current_maximum_enemies: int
var _global_difficulty_applied: bool = false
var _next_enemy_id: int = 1

func _ready() -> void:
    current_spawn_interval = base_spawn_interval
    current_maximum_enemies = maximum_enemies

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if not NetworkManager.are_all_clients_ready():
        return

    elapsed_time += delta
    _update_difficulty()

    spawn_timer -= delta
    if spawn_timer > 0.0:
        return

    var enemies := get_tree().get_nodes_in_group("enemies")
    if enemies.size() >= maximum_enemies:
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
    enemy.global_position = spawn_point.global_position
    add_child(enemy)
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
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

@rpc("authority", "call_remote", "reliable")
func _spawn_enemy_remote(
    scene_id: int,
    enemy_name: String,
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    coins: int,
    tier: int
) -> void:
    if has_node(enemy_name):
        return
    var scene := _get_enemy_scene(scene_id)
    if scene == null:
        return
    var enemy := scene.instantiate()
    enemy.name = enemy_name
    enemy.global_position = spawn_position
    enemy.maximum_health = max_health
    enemy.current_health = current_health_value
    enemy.attack_damage = damage
    enemy.coin_count = coins
    add_child(enemy)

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
            difficulty_tier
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

func broadcast_enemy_health(enemy_name: String, current: int, maximum: int) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remote_enemy_health", [enemy_name, current, maximum])

@rpc("authority", "call_remote", "reliable")
func _remote_enemy_health(enemy_name: String, current: int, maximum: int) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null and enemy.has_method("apply_remote_health"):
        enemy.apply_remote_health(current, maximum)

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
    if not _global_difficulty_applied:
        _global_difficulty_applied = true
        elapsed_time += 30.0 * float(global_difficulty - 1)
    difficulty_tier = 1 + int(elapsed_time / 30.0)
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
