extends Node2D

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const RESULT_SCREEN_SCENE := preload("res://game/scenes/ui/result_screen.tscn")
const BOSS_SCENE := preload("res://game/scenes/enemies/boss_zhangjiao.tscn")
const OBJECTIVE_MANAGER_SCENE := preload("res://game/scenes/objectives/objective_manager.tscn")
const CURSE_ALTAR_SCENE := preload("res://game/scenes/objectives/curse_altar.tscn")
const CHEST_SCENE := preload("res://game/scenes/objects/chest.tscn")
const GENERAL_SCENE := preload("res://game/scenes/enemies/general_enemy.tscn")
const CAPTURE_FLAG_SCENE := preload("res://game/scenes/objectives/capture_flag.tscn")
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

var objective_manager: Node
var _general_alive: bool = false

var result_screen: CanvasLayer
var _finished: bool = false

var player: CharacterBody2D
var _player_nodes: Dictionary = {}
var _boss_node: Node
var _general_node: Node
var _client_synced: bool = false
var _curse_altar: Node
var _curse_options: Array = []
var _curse_pending: bool = false
var _next_coin_id: int = 1

func _ready() -> void:
    NetworkManager.player_registered.connect(_on_player_registered)
    NetworkManager.player_removed.connect(_on_player_removed)
    NetworkManager.disconnected_from_host.connect(_on_host_disconnected)
    NetworkManager.return_to_map_requested.connect(_on_return_map)
    NetworkManager.restart_requested.connect(_on_restart)
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.global_difficulty = difficulty
    _setup_players()

    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            if not NetworkManager.battle_ready.is_connected(_on_battle_ready):
                NetworkManager.battle_ready.connect(_on_battle_ready)
            NetworkManager.notify_battle_ready()
        else:
            NetworkManager.notify_battle_ready()

    if is_boss_level and _can_spawn_authoritative():
        _spawn_boss()

    _setup_objective()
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

func _on_battle_ready(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    _sync_full_state_to_peer(peer_id)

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
    while not _client_synced and attempts < 10 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == 1:
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        NetworkManager.notify_battle_ready()
        _client_battle_ready.rpc_id(1)
        await get_tree().create_timer(0.75).timeout
        attempts += 1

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
            _boss_node.attack_damage
        )
    if _general_node != null and is_instance_valid(_general_node):
        _spawn_general_remote.rpc_id(
            peer_id,
            _general_node.global_position,
            _general_node.maximum_health,
            _general_node.current_health,
            _general_node.attack_damage
        )
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null and spawner.has_method("sync_existing_enemies_to"):
        spawner.sync_existing_enemies_to(peer_id)

func _on_player_registered(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    _spawn_player_node(peer_id, false)
    for target_peer in NetworkManager.connected_players:
        if target_peer == multiplayer.get_unique_id() or target_peer == peer_id:
            continue
        _spawn_player_remote.rpc_id(target_peer, peer_id)

func _on_player_removed(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remove_player_remote", [peer_id])

@rpc("authority", "call_remote", "reliable")
func _remove_player_remote(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()

func _on_host_disconnected() -> void:
    if _finished:
        return
    _finished = true
    result_screen.show_result(false, "与主机断开连接")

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
    if not NetworkManager.is_network_active():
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
    var detail: String = _get_hud().get_result_summary() + " | 诅咒：%s | 奖励宝箱已生成" % item["name"]
    result_screen.show_result(true, detail)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_curse_result", [item["name"], reward_position])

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
    var boss := BOSS_SCENE.instantiate()
    boss.global_position = Vector2(1440, 520)
    add_child(boss)
    boss.boss_defeated.connect(_on_boss_defeated)
    _boss_node = boss

@rpc("authority", "call_remote", "reliable")
func _spawn_boss_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int
) -> void:
    if _boss_node != null and is_instance_valid(_boss_node):
        return
    var boss := BOSS_SCENE.instantiate()
    boss.global_position = spawn_position
    add_child(boss)
    boss.maximum_health = max_health
    boss.current_health = current_health_value
    boss.attack_damage = damage
    _boss_node = boss

func _spawn_general() -> void:
    _general_alive = true
    var general := GENERAL_SCENE.instantiate()
    general.global_position = Vector2(1200, 520)
    add_child(general)
    general.died.connect(_on_general_defeated)
    _general_node = general

@rpc("authority", "call_remote", "reliable")
func _spawn_general_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int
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
        Progression.save_progress()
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
    get_tree().change_scene_to_file("res://game/scenes/menus/campaign_map.tscn")
