extends Node2D

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const RESULT_SCREEN_SCENE := preload("res://game/scenes/ui/result_screen.tscn")
const BOSS_SCENE := preload("res://game/scenes/enemies/boss_zhangjiao.tscn")
const OBJECTIVE_MANAGER_SCENE := preload("res://game/scenes/objectives/objective_manager.tscn")
const CURSE_ALTAR_SCENE := preload("res://game/scenes/objectives/curse_altar.tscn")
const CHEST_SCENE := preload("res://game/scenes/objects/chest.tscn")
const GENERAL_SCENE := preload("res://game/scenes/enemies/general_enemy.tscn")
const CAPTURE_FLAG_SCENE := preload("res://game/scenes/objectives/capture_flag.tscn")
const POINT_GENERAL_PLATFORM_SCENE := preload("res://game/scenes/objectives/point_general_platform.tscn")
const PropDirector := preload("res://game/scripts/combat/prop_director.gd")
const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")

const CAPTURE_FLAG_POSITION := Vector2(1200, 620)
const PLAYER_SPAWN_POSITIONS := [
    Vector2(480, 520), Vector2(620, 520), Vector2(760, 520), Vector2(900, 520)
]

@export var selected_character: String = "guanyu"
@export var level_id: String = ""
@export var chapter_id: String = "chapter1"
@export var difficulty: int = 1
@export var is_boss_level: bool = false
@export var objective_type: String = "survive"
@export var is_curse_altar: bool = false
@export var run_seed: int = 0
@export var cycle_count: int = 0
@export var map_layer: int = 0
@export var return_map_path: String = ""

var objective_manager: Node
var _general_alive: bool = false
var _run_rng := RandomNumberGenerator.new()

var result_screen: CanvasLayer
var _finished: bool = false

var player: CharacterBody2D
var _player_nodes: Dictionary = {}
var _boss_node: Node
var _general_node: Node
var _client_synced: bool = false
var _curse_altar: Node
var _point_general_platform: Node
var _curse_options: Array = []
var _curse_pending: bool = false
var _next_coin_id: int = 1
var _next_prop_id: int = 1
var _disconnected_player_states: Dictionary = {}
var _awaiting_resync_after_reconnect: bool = false

func _ready() -> void:
    _initialize_seed()
    NetworkManager.player_registered.connect(_on_player_registered)
    NetworkManager.player_removed.connect(_on_player_removed)
    NetworkManager.disconnected_from_host.connect(_on_host_disconnected)
    NetworkManager.reconnecting.connect(_on_reconnecting)
    NetworkManager.reconnect_failed.connect(_on_reconnect_failed)
    NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    NetworkManager.session_reconnected.connect(_on_session_reconnected)
    NetworkManager.battle_ready_requested.connect(_on_battle_ready_requested)
    NetworkManager.return_to_map_requested.connect(_on_return_map)
    NetworkManager.restart_requested.connect(_on_restart)
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.global_difficulty = difficulty
        if spawner.has_method("set_cycle"):
            spawner.set_cycle(cycle_count)
    _setup_players()

    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            if not NetworkManager.battle_ready.is_connected(_on_battle_ready):
                NetworkManager.battle_ready.connect(_on_battle_ready)
            NetworkManager.notify_battle_ready()
        else:
            NetworkManager.notify_battle_ready()

    if is_boss_level and _can_spawn_authoritative():
        _setup_point_general_platform()

    _setup_objective()
    if _can_spawn_authoritative() and not is_curse_altar:
        _generate_props()
    if objective_type == "kill_general" and _can_spawn_authoritative():
        _spawn_general()
    if objective_type == "capture_flag":
        _spawn_capture_flag()
    if is_curse_altar:
        _setup_curse_altar()

    result_screen = RESULT_SCREEN_SCENE.instantiate()
    add_child(result_screen)
    result_screen.restart_requested.connect(_request_restart)
    result_screen.map_requested.connect(_request_return_map)

func _initialize_seed() -> void:
    if run_seed == 0:
        run_seed = GameState.run_seed
    if run_seed == 0:
        run_seed = int(Time.get_unix_time_from_system())
        GameState.run_seed = run_seed
    if cycle_count <= 0:
        cycle_count = GameState.cycle_count
    _run_rng.seed = run_seed + cycle_count * 104729 + hash(level_id)
    seed(run_seed + cycle_count * 7919)

func get_run_seed() -> int:
    return run_seed

func get_cycle_count() -> int:
    return cycle_count

func _on_battle_ready(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    _sync_full_state_to_peer(peer_id)

func _exit_tree() -> void:
    NetworkManager.notify_battle_leave()

func _process(_delta: float) -> void:
    if _finished or not is_boss_level:
        return
    if _boss_node == null or not is_instance_valid(_boss_node):
        return
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        _point_general_platform.queue_free()
        _point_general_platform = null
        _get_hud().show_point_general(null)

func _setup_players() -> void:
    var scene_player := get_node_or_null("Player")
    if scene_player != null:
        scene_player.queue_free()

    if multiplayer.multiplayer_peer == null:
        _spawn_player_node(1, true)
        return

    if NetworkManager.is_host:
        for peer_id in NetworkManager.connected_players:
            _spawn_player_node(peer_id, peer_id == multiplayer.get_unique_id())
        return

    _request_battle_sync()

func _can_spawn_authoritative() -> bool:
    return multiplayer.multiplayer_peer == null or multiplayer.is_server()

func _request_battle_sync() -> void:
    await get_tree().create_timer(0.5).timeout
    var attempts: int = 0
    while not _client_synced and attempts < 26 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == 1:
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        if not NetworkManager.is_connection_ready():
            await get_tree().create_timer(0.25).timeout
            continue
        NetworkManager.notify_battle_ready()
        _client_battle_ready.rpc_id(1)
        await get_tree().create_timer(0.75).timeout
        attempts += 1

func _on_battle_ready_requested() -> void:
    if not NetworkManager.is_network_active() or multiplayer.is_server():
        return
    NetworkManager.notify_battle_ready()
    _client_battle_ready.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _client_battle_ready() -> void:
    if not multiplayer.is_server():
        return
    _sync_full_state_to_peer(multiplayer.get_remote_sender_id())

func _broadcast_battle_state() -> void:
    if not _can_spawn_authoritative():
        return
    for peer_id in NetworkManager.connected_players:
        if peer_id != multiplayer.get_unique_id():
            _sync_full_state_to_peer(peer_id)

func _sync_full_state_to_peer(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    if not NetworkManager.connected_players.has(peer_id):
        return
    if not NetworkManager.is_peer_battle_ready(peer_id):
        return
    for existing_peer in NetworkManager.connected_players:
        _spawn_player_remote.rpc_id(peer_id, existing_peer)
    if _boss_node != null and is_instance_valid(_boss_node):
        _spawn_boss_remote.rpc_id(
            peer_id,
            _boss_node.global_position,
            _boss_node.maximum_health,
            _boss_node.current_health,
            _boss_node.attack_damage,
            cycle_count
        )
    if _general_node != null and is_instance_valid(_general_node):
        _spawn_general_remote.rpc_id(
            peer_id,
            _general_node.global_position,
            _general_node.maximum_health,
            _general_node.current_health,
            _general_node.attack_damage
        )
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        _spawn_point_general_remote.rpc_id(
            peer_id,
            _point_general_platform.global_position,
            _point_general_platform.progress,
            _point_general_platform.is_completed
        )
    for prop in get_tree().get_nodes_in_group("world_props"):
        if prop.name.begins_with("Prop_"):
            var prop_blessing := ""
            if prop.has_method("setup_blessing"):
                prop_blessing = str(prop.blessing_id)
            _spawn_prop_remote.rpc_id(
                peer_id,
                str(prop.get_meta("prop_type", "chest")),
                int(str(prop.name).trim_prefix("Prop_")),
                prop.global_position,
                prop_blessing
            )
            _sync_prop_state_remote.rpc_id(
                peer_id,
                int(str(prop.name).trim_prefix("Prop_")),
                _is_prop_used(prop),
                _get_prop_label(prop)
            )
    for pickup in get_tree().get_nodes_in_group("item_pickups"):
        _spawn_pickup_remote.rpc_id(
            peer_id,
            int(pickup.pickup_id),
            pickup.global_position,
            pickup.item
        )
    for coin in get_tree().get_nodes_in_group("coins"):
        _spawn_coin_remote.rpc_id(peer_id, int(coin.coin_id), coin.global_position, int(coin.value))
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_nodes.has(int(player_node.network_owner_id)):
            continue
        _sync_player_state_remote.rpc_id(
            peer_id,
            int(player_node.network_owner_id),
            player_node.global_position,
            int(player_node.current_health),
            int(player_node.maximum_health),
            int(player_node.gold),
            player_node.items.duplicate(),
            player_node.talisman.duplicate()
        )
    if objective_manager != null and objective_manager.has_method("sync_full_state_to_peer"):
        objective_manager.sync_full_state_to_peer(peer_id)
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null and spawner.has_method("sync_existing_enemies_to"):
        spawner.sync_existing_enemies_to(peer_id)

func _is_prop_used(prop: Node) -> bool:
    if "_used" in prop:
        return bool(prop.get("_used"))
    if "_opened" in prop:
        return bool(prop.get("_opened"))
    return false

func _get_prop_label(prop: Node) -> String:
    var label := prop.get_node_or_null("Label")
    if label is Label:
        return label.text
    return ""

func _on_player_registered(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    var session_id := NetworkManager.get_session_for_peer(peer_id)
    if session_id != "" and NetworkManager.has_pending_session(session_id):
        _restore_reconnected_player(peer_id, session_id)
        return
    _spawn_player_node(peer_id, false)
    for target_peer in NetworkManager.connected_players:
        if target_peer == multiplayer.get_unique_id() or target_peer == peer_id:
            continue
        _spawn_player_remote.rpc_id(target_peer, peer_id)
    if _awaiting_resync_after_reconnect:
        _awaiting_resync_after_reconnect = false
        _client_synced = false
        _request_battle_sync()

func _restore_reconnected_player(peer_id: int, session_id: String) -> void:
    var old_peer_id := NetworkManager.consume_pending_session(session_id)
    var restored: Dictionary = _disconnected_player_states.get(old_peer_id, {})
    _spawn_player_node(peer_id, false)
    for target_peer in NetworkManager.connected_players:
        if target_peer == multiplayer.get_unique_id() or target_peer == peer_id:
            continue
        _spawn_player_remote.rpc_id(target_peer, peer_id)
    if restored.is_empty():
        return
    var target: Node = _player_nodes.get(peer_id, null)
    if target == null or not is_instance_valid(target):
        return
    target.global_position = restored["position"]
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(restored["items"], restored["talisman"])
    target.maximum_health = int(restored["maximum_health"])
    target.current_health = int(restored["health"])
    target.gold = int(restored["gold"])
    if target.has_signal("health_changed"):
        target.health_changed.emit(target.current_health, target.maximum_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(target.gold)
    _disconnected_player_states.erase(old_peer_id)

func _on_player_removed(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        if is_instance_valid(removed) and NetworkManager.is_network_active():
            _disconnected_player_states[peer_id] = {
                "position": removed.global_position,
                "health": int(removed.current_health),
                "maximum_health": int(removed.maximum_health),
                "gold": int(removed.gold),
                "items": removed.items.duplicate(),
                "talisman": removed.talisman.duplicate()
            }
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remove_player_remote", [peer_id])

func _on_session_reconnected(old_peer_id: int, new_peer_id: int) -> void:
    if not _can_spawn_authoritative() or old_peer_id == new_peer_id:
        return
    if _player_nodes.has(new_peer_id):
        _restore_reconnected_player_state(new_peer_id, old_peer_id)
        return
    var waited := 0.0
    while waited < 2.0 and not _player_nodes.has(new_peer_id):
        await get_tree().create_timer(0.05).timeout
        waited += 0.05
    if not is_inside_tree():
        return
    if not _player_nodes.has(new_peer_id):
        _spawn_player_node(new_peer_id, false)
        for target_peer in NetworkManager.connected_players:
            if target_peer == multiplayer.get_unique_id() or target_peer == new_peer_id:
                continue
            _spawn_player_remote.rpc_id(target_peer, new_peer_id)
    _restore_reconnected_player_state(new_peer_id, old_peer_id)

func _restore_reconnected_player_state(new_peer_id: int, old_peer_id: int) -> void:
    var restored: Dictionary = _disconnected_player_states.get(old_peer_id, {})
    var target: Node = _player_nodes.get(new_peer_id, null)
    if restored.is_empty() or target == null or not is_instance_valid(target):
        return
    target.global_position = restored["position"]
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(restored["items"], restored["talisman"])
    target.maximum_health = int(restored["maximum_health"])
    target.current_health = int(restored["health"])
    target.gold = int(restored["gold"])
    if target.has_signal("health_changed"):
        target.health_changed.emit(target.current_health, target.maximum_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(target.gold)
    _disconnected_player_states.erase(old_peer_id)
    for peer_id in NetworkManager.connected_players:
        if peer_id == multiplayer.get_unique_id() or peer_id == new_peer_id:
            continue
        _remove_player_remote.rpc_id(peer_id, old_peer_id)
        _sync_player_state_remote.rpc_id(
            peer_id,
            new_peer_id,
            target.global_position,
            target.current_health,
            target.maximum_health,
            target.gold,
            target.items.duplicate(),
            target.talisman.duplicate()
        )

@rpc("authority", "call_remote", "reliable")
func _remove_player_remote(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()

func _on_host_disconnected() -> void:
    if _finished or NetworkManager.is_reconnecting:
        return
    _finished = true
    result_screen.show_connection_status("连接中断", "正在自动重连房主…")

func _on_reconnecting(attempt: int, max_attempts: int) -> void:
    if result_screen == null or not is_instance_valid(result_screen):
        return
    result_screen.show_connection_status(
        "重连中 %d/%d" % [attempt, max_attempts],
        "正在恢复战斗进度，请稍候…"
    )

func _on_reconnect_failed() -> void:
    if result_screen == null or not is_instance_valid(result_screen):
        return
    result_screen.show_connection_status("重连失败", "房主可能已离开，请返回主菜单重新加入。")

func _on_reconnect_succeeded() -> void:
    if not NetworkManager.is_network_active() or multiplayer.is_server():
        return
    _awaiting_resync_after_reconnect = true
    _finished = false
    _client_synced = false
    if result_screen != null:
        result_screen.visible = false
    _reset_client_battle_snapshot()
    _setup_objective()
    if objective_type == "kill_general" and _can_spawn_authoritative():
        _spawn_general()
    if objective_type == "capture_flag":
        _spawn_capture_flag()
    _request_battle_sync()

func _reset_client_battle_snapshot() -> void:
    var remove_queue: Array[Node] = []
    for group_name in ["players", "enemies", "coins", "item_pickups", "world_props"]:
        for node in get_tree().get_nodes_in_group(group_name):
            if node == self or not is_ancestor_of(node):
                continue
            remove_queue.append(node)
    for node in remove_queue:
        if is_instance_valid(node):
            if node.get_parent() != null:
                node.get_parent().remove_child(node)
            node.queue_free()
    _player_nodes.clear()
    player = null
    _awaiting_resync_after_reconnect = true
    _boss_node = null
    _general_node = null
    _point_general_platform = null
    if objective_manager != null and is_instance_valid(objective_manager):
        if objective_manager.get_parent() != null:
            objective_manager.get_parent().remove_child(objective_manager)
        objective_manager.queue_free()
    objective_manager = null
    if _get_hud().has_method("show_point_general"):
        _get_hud().show_point_general(null)

func spawn_coin_reward(coin_position: Vector2) -> void:
    if not _can_spawn_authoritative():
        return
    var coin_id := _next_coin_id
    _next_coin_id += 1
    _spawn_coin_node(coin_id, coin_position, 1)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_spawn_coin_remote", [coin_id, coin_position, 1])

@rpc("authority", "call_remote", "reliable")
func _spawn_coin_remote(coin_id: int, coin_position: Vector2, value: int) -> void:
    _spawn_coin_node(coin_id, coin_position, value)

func _spawn_coin_node(coin_id: int, coin_position: Vector2, value: int) -> void:
    if _find_coin(coin_id) != null:
        return
    var coin := preload("res://game/scenes/objects/coin.tscn").instantiate()
    coin.set("coin_id", coin_id)
    coin.value = value
    add_child(coin)
    coin.global_position = coin_position

func _find_coin(coin_id: int) -> Node:
    for coin in get_tree().get_nodes_in_group("coins"):
        if int(coin.coin_id) == coin_id:
            return coin
    return null

func broadcast_player_position(owner_id: int, position_value: Vector2) -> void:
    if not NetworkManager.is_network_active() or not NetworkManager.is_connection_ready():
        return
    if multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_remote_player_position", [owner_id, position_value])
    else:
        _remote_player_position.rpc_id(1, owner_id, position_value)

@rpc("any_peer", "call_remote", "unreliable")
func _remote_player_position(owner_id: int, position_value: Vector2) -> void:
    var sender := multiplayer.get_remote_sender_id()
    if sender != owner_id and sender != 1:
        return
    var player_node: Node = _player_nodes.get(owner_id, null)
    if player_node != null and is_instance_valid(player_node):
        player_node.global_position = position_value
    if multiplayer.is_server() and sender != 1:
        NetworkManager.broadcast_to_ready(self, "_remote_player_position", [owner_id, position_value])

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

@rpc("authority", "call_remote", "reliable")
func _spawn_player_remote(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        return
    _spawn_player_node(peer_id, peer_id == multiplayer.get_unique_id())
    if peer_id == multiplayer.get_unique_id():
        _client_synced = true

func _spawn_player_node(peer_id: int, local: bool) -> void:
    if _player_nodes.has(peer_id):
        return
    var index: int = _player_nodes.size() % PLAYER_SPAWN_POSITIONS.size()
    var new_player := PLAYER_SCENE.instantiate()
    new_player.name = "Player_%d" % peer_id
    new_player.global_position = PLAYER_SPAWN_POSITIONS[index]
    add_child(new_player)
    var character := CharacterDatabase.get_character(selected_character)
    if new_player.has_method("apply_character_data"):
        new_player.apply_character_data(character)
    if new_player.has_method("setup_network_owner"):
        new_player.setup_network_owner(peer_id, local)
    new_player.died.connect(_on_player_died)
    _player_nodes[peer_id] = new_player
    if local:
        player = new_player

func _setup_objective() -> void:
    if is_boss_level or is_curse_altar:
        return
    objective_manager = OBJECTIVE_MANAGER_SCENE.instantiate()
    add_child(objective_manager)
    match objective_type:
        "capture_flag":
            objective_manager.objective_type = objective_manager.ObjectiveType.CAPTURE_FLAG
            objective_manager.capture_position = CAPTURE_FLAG_POSITION
        "kill_general":
            objective_manager.objective_type = objective_manager.ObjectiveType.KILL_GENERAL
        "defend":
            objective_manager.objective_type = objective_manager.ObjectiveType.DEFEND
        "escape":
            objective_manager.objective_type = objective_manager.ObjectiveType.ESCAPE
        _:
            objective_manager.objective_type = objective_manager.ObjectiveType.SURVIVE
    objective_manager.objective_completed.connect(_on_objective_completed)
    objective_manager.objective_failed.connect(_on_player_died)
    _get_hud().setup_objective(objective_manager)

func _generate_props() -> void:
    var total_budget := 18.0 + float(difficulty) * 3.0
    var layout := PropDirector.generate_layout(total_budget, _run_rng.randi())
    for entry in layout:
        var prop_type: String = str(entry.get("type", ""))
        var blessing_id := ""
        var prop := PropDirector.instantiate_prop(prop_type)
        if prop == null:
            continue
        var prop_id := _next_prop_id
        _next_prop_id += 1
        prop.name = "Prop_%d" % prop_id
        prop.add_to_group("world_props")
        prop.set_meta("prop_type", prop_type)
        prop.global_position = Vector2(
            float(entry["position_x"]) * 3200.0,
            float(entry["position_y"]) * 720.0
        )
        add_child(prop)
        if prop_type == "shrine" and prop.has_method("setup_blessing"):
            var blessing_roll := _run_rng.randi() % 3
            blessing_id = "power" if blessing_roll == 0 else ("guard" if blessing_roll == 1 else "haste")
            prop.blessing_id = blessing_id
            prop.setup_blessing(blessing_id)
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_spawn_prop_remote", [
                prop_type,
                prop_id,
                prop.global_position,
                blessing_id
            ])

@rpc("authority", "call_remote", "reliable")
func _spawn_prop_remote(prop_type: String, prop_id: int, prop_position: Vector2, blessing_id: String) -> void:
    if has_node("Prop_%d" % prop_id):
        return
    var prop := PropDirector.instantiate_prop(prop_type)
    if prop == null:
        return
    prop.name = "Prop_%d" % prop_id
    prop.add_to_group("world_props")
    prop.set_meta("prop_type", prop_type)
    prop.global_position = prop_position
    add_child(prop)
    if prop_type == "shrine" and prop.has_method("setup_blessing"):
        prop.blessing_id = blessing_id
        prop.setup_blessing(blessing_id)

@rpc("authority", "call_remote", "reliable")
func _sync_prop_state_remote(prop_id: int, used: bool, label_text: String) -> void:
    var prop := get_node_or_null("Prop_%d" % prop_id)
    if prop == null:
        return
    if "_used" in prop:
        prop.set("_used", used)
    if "_opened" in prop:
        prop.set("_opened", used)
    if used:
        var visual := prop.get_node_or_null("Visual")
        if visual is CanvasItem:
            visual.visible = false if prop.get_meta("prop_type", "") == "chest" else true
            if visual is Polygon2D and prop.get_meta("prop_type", "") != "chest":
                visual.color = Color(0.24, 0.24, 0.24)
    var label := prop.get_node_or_null("Label")
    if label is Label and label_text != "":
        label.text = label_text

@rpc("authority", "call_remote", "reliable")
func _spawn_pickup_remote(pickup_id: int, pickup_position: Vector2, item: Dictionary) -> void:
    if BattleAuthority.find_pickup_by_id(pickup_id) != null:
        return
    var pickup := preload("res://game/scenes/objects/item_pickup.tscn").instantiate()
    pickup.pickup_id = pickup_id
    pickup.item = item
    add_child(pickup)
    pickup.global_position = pickup_position

@rpc("authority", "call_remote", "reliable")
func _sync_player_state_remote(
    peer_id: int,
    state_position: Vector2,
    health: int,
    max_health: int,
    gold_value: int,
    item_ids: Array,
    talisman_item: Dictionary
) -> void:
    var target: Node = _player_nodes.get(peer_id, null)
    if target == null or not is_instance_valid(target):
        return
    target.global_position = state_position
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(item_ids, talisman_item)
    target.maximum_health = max_health
    target.current_health = health
    target.gold = gold_value
    if target.has_method("receive_authority_player_health"):
        target.receive_authority_player_health(health, max_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(gold_value)

func _setup_curse_altar() -> void:
    _curse_altar = CURSE_ALTAR_SCENE.instantiate()
    add_child(_curse_altar)
    _curse_altar.curse_chosen.connect(_on_curse_chosen)
    if _can_spawn_authoritative():
        _curse_options = _curse_altar.generate_options()
        _curse_altar.setup_options(_curse_options)
    else:
        _curse_altar.set_waiting()
        _request_altar_options()

func _request_altar_options() -> void:
    await get_tree().create_timer(0.5).timeout
    var attempts: int = 0
    while _curse_options.is_empty() and attempts < 10 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == 1:
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        _client_altar_ready.rpc_id(1)
        await get_tree().create_timer(0.75).timeout
        attempts += 1

@rpc("any_peer", "call_remote", "reliable")
func _client_altar_ready() -> void:
    if not multiplayer.is_server() or _curse_options.is_empty():
        return
    _sync_altar_options.rpc_id(multiplayer.get_remote_sender_id(), _curse_options)

@rpc("authority", "call_remote", "reliable")
func _sync_altar_options(options: Array) -> void:
    _curse_options = options.duplicate()
    if _curse_altar != null and is_instance_valid(_curse_altar):
        _curse_altar.setup_options(_curse_options)

func _on_curse_chosen(item: Dictionary) -> void:
    if _finished or _curse_pending:
        return
    if _can_spawn_authoritative():
        _apply_curse_choice(item)
        return
    _curse_pending = true
    _server_curse_choice.rpc_id(1, item)

@rpc("any_peer", "call_remote", "reliable")
func _server_curse_choice(item: Dictionary) -> void:
    if not multiplayer.is_server() or _finished:
        return
    _apply_curse_choice(item)

func _apply_curse_choice(item: Dictionary) -> void:
    if _finished:
        return
    _finished = true
    var players := get_tree().get_nodes_in_group("players")
    for player_node in players:
        if player_node.has_method("apply_item"):
            player_node.apply_item(item)
    var reward_chest := CHEST_SCENE.instantiate()
    reward_chest.name = "CurseRewardChest"
    reward_chest.item_count = 2
    add_child(reward_chest)
    var reward_position := Vector2(720, 620)
    if player != null and is_instance_valid(player):
        reward_position = player.global_position + Vector2(120.0, 0.0)
    reward_chest.global_position = reward_position
    if Progression != null and (multiplayer.multiplayer_peer == null or multiplayer.is_server()):
        Progression.advance_chapter_layer(chapter_id, map_layer)
        Progression.unlock_challenge("curse_accepted")
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, map_layer + 1)
    var detail: String = _get_hud().get_result_summary() + " | 诅咒：%s | 奖励宝箱已生成" % item["name"]
    result_screen.show_result(true, detail)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_curse_result", [item["name"], reward_position])
    _return_to_campaign_map_after_altar()

func _return_to_campaign_map_after_altar() -> void:
    await get_tree().create_timer(8.0).timeout
    if not is_inside_tree():
        return
    var map_path := return_map_path
    if map_path == "":
        return
    if NetworkManager.is_network_active():
        if multiplayer.is_server():
            NetworkManager.request_return_to_map()
    else:
        get_tree().change_scene_to_file(map_path)

@rpc("authority", "call_remote", "reliable")
func _client_curse_result(item_name: String, reward_position: Vector2) -> void:
    if _finished:
        return
    _finished = true
    if _curse_altar != null and is_instance_valid(_curse_altar):
        _curse_altar.disable_choices()
    var reward_chest := CHEST_SCENE.instantiate()
    reward_chest.name = "CurseRewardChest"
    reward_chest.item_count = 2
    add_child(reward_chest)
    reward_chest.global_position = reward_position
    result_screen.show_result(true, _get_hud().get_result_summary() + " | 诅咒：%s | 奖励宝箱已生成" % item_name)

func _spawn_boss() -> void:
    if _boss_node != null and is_instance_valid(_boss_node):
        return
    var boss := BOSS_SCENE.instantiate()
    boss.global_position = Vector2(1440, 520)
    add_child(boss)
    if boss.has_method("apply_cycle_scale"):
        boss.apply_cycle_scale(cycle_count)
    boss.boss_defeated.connect(_on_boss_defeated)
    _boss_node = boss
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_boss_remote", [
            boss.global_position,
            boss.maximum_health,
            boss.current_health,
            boss.attack_damage,
            cycle_count
        ])

func _setup_point_general_platform() -> void:
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        return
    _point_general_platform = POINT_GENERAL_PLATFORM_SCENE.instantiate()
    _point_general_platform.global_position = Vector2(1100, 620)
    add_child(_point_general_platform)
    _point_general_platform.charge_completed.connect(_on_point_general_completed)
    _get_hud().show_point_general(_point_general_platform)

func _on_point_general_completed() -> void:
    if _finished:
        return
    if _can_spawn_authoritative():
        _spawn_boss()

@rpc("authority", "call_remote", "reliable")
func _spawn_point_general_remote(
    spawn_position: Vector2, progress_value: float, completed: bool
) -> void:
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        return
    _point_general_platform = POINT_GENERAL_PLATFORM_SCENE.instantiate()
    _point_general_platform.global_position = spawn_position
    _point_general_platform.progress = progress_value
    _point_general_platform.is_completed = completed
    _point_general_platform.is_active = progress_value > 0.0 and not completed
    add_child(_point_general_platform)
    _point_general_platform.charge_completed.connect(_on_point_general_completed)
    _get_hud().show_point_general(_point_general_platform)

@rpc("authority", "call_remote", "reliable")
func _spawn_boss_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    cycle: int = 0
) -> void:
    if _boss_node != null and is_instance_valid(_boss_node):
        return
    var boss := BOSS_SCENE.instantiate()
    boss.global_position = spawn_position
    add_child(boss)
    boss.maximum_health = max_health
    boss.current_health = current_health_value
    boss.attack_damage = damage
    boss.boss_defeated.connect(_on_boss_defeated)
    _boss_node = boss

func _spawn_general() -> void:
    _general_alive = true
    var general := GENERAL_SCENE.instantiate()
    general.global_position = Vector2(1200, 520)
    add_child(general)
    if general.has_method("apply_cycle_scale"):
        general.apply_cycle_scale(cycle_count)
    general.died.connect(_on_general_defeated)
    _general_node = general

@rpc("authority", "call_remote", "reliable")
func _spawn_general_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    cycle: int = 0
) -> void:
    if _general_node != null and is_instance_valid(_general_node):
        return
    _general_alive = true
    var general := GENERAL_SCENE.instantiate()
    general.global_position = spawn_position
    add_child(general)
    general.maximum_health = max_health
    general.current_health = current_health_value
    general.attack_damage = damage
    _general_node = general

func _spawn_capture_flag() -> void:
    var flag := CAPTURE_FLAG_SCENE.instantiate()
    flag.global_position = CAPTURE_FLAG_POSITION
    add_child(flag)

func _on_general_defeated() -> void:
    _general_alive = false
    if _finished or objective_type != "kill_general":
        return
    if objective_manager != null:
        objective_manager.complete()
    else:
        _on_objective_completed()

func _on_boss_defeated() -> void:
    if _finished:
        return
    _finished = true
    if Progression != null and (multiplayer.multiplayer_peer == null or multiplayer.is_server()):
        Progression.unlock_next_difficulty()
        var next_chapter := Progression.get_next_chapter_id(chapter_id)
        if next_chapter != "":
            Progression.unlock_chapter(next_chapter)
        Progression.unlock_hidden_chapters_if_eligible()
        Progression.total_kills += _get_hud().kill_count
        Progression.total_gold += _get_hud().player_gold
        Progression.record_boss_clear(chapter_id, cycle_count, _get_hud().kill_count)
        if map_layer >= 0:
            Progression.chapter_layer_progress.erase(chapter_id)
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, 0)
    var summary: String = _get_hud().get_result_summary()
    result_screen.show_result(true, summary)
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_show_result", [true, summary])

@rpc("authority", "call_remote", "reliable")
func _client_show_result(victory: bool, detail: String) -> void:
    if _finished:
        return
    _finished = true
    result_screen.show_result(victory, detail)

func _on_player_died() -> void:
    if _finished:
        return
    _finished = true
    result_screen.show_result(false, _get_hud().get_result_summary())
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_show_result", [false, _get_hud().get_result_summary()])

func _on_objective_completed() -> void:
    if _finished:
        return
    _finished = true
    if Progression != null and (multiplayer.multiplayer_peer == null or multiplayer.is_server()):
        Progression.advance_chapter_layer(chapter_id, map_layer)
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, map_layer + 1)
    result_screen.show_result(true, _get_hud().get_result_summary() + " | 目标完成")
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(
            self, "_client_show_result", [true, _get_hud().get_result_summary() + " | 目标完成"]
        )

func _get_hud() -> Node:
    return $HUD

func _on_restart() -> void:
    var current := get_tree().current_scene
    if current == self:
        get_tree().reload_current_scene()
        return
    get_tree().change_scene_to_file(scene_file_path)

func _request_restart() -> void:
    if NetworkManager.is_network_active():
        NetworkManager.request_restart()
        return
    _on_restart()

func _request_return_map() -> void:
    if NetworkManager.is_network_active():
        NetworkManager.request_return_to_map()
        return
    _on_return_map()

func _on_return_map() -> void:
    var map_path := return_map_path
    if map_path == "":
        map_path = "res://game/scenes/menus/campaign_map.tscn"
    var packed := load(map_path) as PackedScene
    if packed == null:
        return
    var map := packed.instantiate()
    if map.has_method("set_chapter"):
        map.set_chapter(chapter_id)
    elif "chapter_id" in map:
        map.set("chapter_id", chapter_id)
    get_tree().root.add_child(map)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = map
