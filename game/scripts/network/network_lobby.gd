extends Node2D

const NETWORK_PLAYER_SCENE := preload("res://game/scenes/network/network_player.tscn")
const BATTLE_SCENE_PATH := "res://game/scenes/menus/campaign_map.tscn"
const CAMPAIGN_MAP_SCENE := preload("res://game/scenes/menus/campaign_map.tscn")

@export var spawn_points: Array[Node2D] = []

@onready var players_label: Label = $UILayer/LobbyBox/PlayersLabel
@onready var start_button: Button = $UILayer/LobbyBox/StartButton
@onready var status_label: Label = $UILayer/LobbyBox/StatusLabel
@onready var seed_input: LineEdit = $UILayer/LobbyBox/SeedInput
var invite_button: Button = null

func _ready() -> void:
    for child in get_children():
        if child is Node2D:
            spawn_points.append(child)
    if NetworkManager.connected_players.is_empty() and NetworkManager.is_network_active():
        NetworkManager._register_player(multiplayer.get_unique_id())
    NetworkManager.player_registered.connect(_on_player_registered)
    NetworkManager.player_removed.connect(_on_player_removed)
    for peer_id in NetworkManager.connected_players:
        _spawn_player(peer_id)
    start_button.pressed.connect(_on_start_pressed)
    NetworkManager.game_started.connect(_on_game_started)
    NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    _refresh_players()
    if NetworkManager.is_network_active():
        var role := "房主" if NetworkManager.is_host else "客户端"
        if NetworkManager.transport_mode == "steam" and NetworkManager.steam_lobby_id != 0:
            status_label.text = "你是%s | Steam 房间 %d" % [role, NetworkManager.steam_lobby_id]
            if NetworkManager.is_host:
                _ensure_invite_button()
        else:
            status_label.text = "你是%s | Peer ID: %d" % [role, multiplayer.get_unique_id()]
    if GameState.run_seed == 0:
        GameState.begin_run()
    seed_input.text = str(GameState.run_seed)
    seed_input.editable = NetworkManager.is_host

func _on_player_registered(peer_id: int) -> void:
    _spawn_player(peer_id)

func _on_player_removed(peer_id: int) -> void:
    var players := get_tree().get_nodes_in_group("players")
    for player in players:
        if player.network_owner_id == peer_id:
            player.queue_free()

func _spawn_player(peer_id: int) -> void:
    for existing in get_tree().get_nodes_in_group("players"):
        if existing.get("network_owner_id") == peer_id:
            return
    if spawn_points.is_empty():
        return
    var spawn_index := _spawn_index_for(peer_id)
    var spawn_point := spawn_points[spawn_index]
    var player := NETWORK_PLAYER_SCENE.instantiate()
    add_child(player)
    player.global_position = spawn_point.global_position
    player.set_meta("lobby_spawn_index", spawn_index)
    player.setup(peer_id, peer_id == multiplayer.get_unique_id())
    _refresh_players()

func _spawn_index_for(peer_id: int) -> int:
    var used: Dictionary = {}
    for existing in get_tree().get_nodes_in_group("players"):
        var owner_id := int(existing.get("network_owner_id"))
        if owner_id == peer_id:
            continue
        if existing.has_meta("lobby_spawn_index"):
            used[int(existing.get_meta("lobby_spawn_index"))] = true
    var preferred := NetworkManager.get_player_seat(peer_id)
    if preferred < 0:
        preferred = 0
    preferred %= spawn_points.size()
    for offset in spawn_points.size():
        var candidate := (preferred + offset) % spawn_points.size()
        if not used.has(candidate):
            return candidate
    return preferred

func _refresh_players() -> void:
    var names := []
    for peer_id in NetworkManager.connected_players:
        var seat := NetworkManager.get_player_seat(peer_id)
        names.append("玩家%d(座位%d)" % [peer_id, seat + 1])
    players_label.text = "在线玩家 (%d/%d): %s" % [
        NetworkManager.connected_players.size(), NetworkManager.MAX_PLAYERS, ", ".join(names)
    ]

func _on_start_pressed() -> void:
    if not NetworkManager.is_host:
        status_label.text = "只有房主可以开始游戏"
        return
    NetworkManager.steam_set_state("in_game")
    var seed_text := seed_input.text.strip_edges()
    var seed_value := int(seed_text) if seed_text.is_valid_int() else 0
    GameState.begin_run(seed_value)
    NetworkManager.sync_run_seed(GameState.run_seed, GameState.cycle_count)
    NetworkManager.start_game(BATTLE_SCENE_PATH)

func _on_game_started(scene_path: String) -> void:
    if scene_path == BATTLE_SCENE_PATH:
        var map := CAMPAIGN_MAP_SCENE.instantiate()
        if map.has_method("set_chapter"):
            map.set_chapter(GameState.selected_chapter)
        else:
            map.set("chapter_id", GameState.selected_chapter)
        get_tree().root.add_child(map)
        get_tree().current_scene.queue_free()
        get_tree().current_scene = map
        return
    get_tree().change_scene_to_file(scene_path)

func _on_reconnect_succeeded() -> void:
    if NetworkManager.is_host:
        return
    _refresh_players()
    for peer_id in NetworkManager.connected_players:
        _spawn_player(peer_id)
    status_label.text = "已重新连接房主"

func _ensure_invite_button() -> void:
    if invite_button != null and is_instance_valid(invite_button):
        invite_button.visible = true
        return
    var box := $UILayer/LobbyBox as VBoxContainer
    invite_button = Button.new()
    invite_button.name = "InviteButton"
    invite_button.text = "邀请 Steam 好友"
    UIFactory.prepare_button(invite_button)
    invite_button.pressed.connect(func() -> void:
        if not NetworkManager.steam_invite_overlay():
            status_label.text = "邀请浮层不可用，请确认 Steam 覆盖层已开启"
    )
    box.add_child(invite_button)
    box.move_child(invite_button, start_button.get_index() + 1)
