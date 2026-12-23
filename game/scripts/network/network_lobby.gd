extends Node2D

const NETWORK_PLAYER_SCENE := preload("res://game/scenes/network/network_player.tscn")
const BATTLE_SCENE_PATH := "res://game/scenes/menus/campaign_map.tscn"
const CAMPAIGN_MAP_SCENE := preload("res://game/scenes/menus/campaign_map.tscn")
const MAIN_MENU_PATH := "res://game/scenes/menus/main_menu.tscn"
const SEAT_PORTRAITS := ["guanyu", "zhaoyun", "zhangfei", "huangzhong"]
const SEAT_COUNT := 4
const GOLD := Color(0.84, 0.66, 0.28, 1.0)
const MUTED := Color(0.58, 0.60, 0.61, 1.0)
const PAPER := Color(0.93, 0.90, 0.82, 1.0)
const BLOOD := Color(0.74, 0.28, 0.18, 1.0)

@export var spawn_points: Array[Node2D] = []

@onready var lobby_box: VBoxContainer = $UILayer/LobbyRoot/RightPanel/LobbyBox
@onready var players_label: Label = $UILayer/LobbyRoot/RightPanel/LobbyBox/Header/PlayersLabel
@onready var seats_grid: GridContainer = $UILayer/LobbyRoot/RightPanel/LobbyBox/SeatsGrid
@onready var start_button: Button = $UILayer/LobbyRoot/RightPanel/LobbyBox/StartButton
@onready var leave_button: Button = $UILayer/LobbyRoot/RightPanel/LobbyBox/LeaveButton
@onready var status_label: Label = $UILayer/LobbyRoot/RightPanel/LobbyBox/StatusLabel
@onready var seed_input: LineEdit = $UILayer/LobbyRoot/RightPanel/LobbyBox/SeedRow/SeedInput

var invite_button: Button = null
var _seat_cards: Array[PanelContainer] = []
var _seat_names: Array[Label] = []
var _seat_roles: Array[Label] = []
var _seat_portraits: Array[TextureRect] = []
var _seat_badges: Array[Label] = []
var _leaving: bool = false


func _ready() -> void:
    for child in get_children():
        if child is Node2D:
            spawn_points.append(child)
    _style_screen()
    _build_seat_cards()
    if NetworkManager.connected_players.is_empty() and NetworkManager.is_network_active():
        NetworkManager._register_player(multiplayer.get_unique_id())
    NetworkManager.player_registered.connect(_on_player_registered)
    NetworkManager.player_removed.connect(_on_player_removed)
    for peer_id in NetworkManager.connected_players:
        _spawn_player(peer_id)
    UIFactory.prepare_button(start_button, Vector2(0, 64))
    UIFactory.prepare_button(leave_button, Vector2(0, 52))
    start_button.pressed.connect(_on_start_pressed)
    leave_button.pressed.connect(_on_leave_pressed)
    NetworkManager.game_started.connect(_on_game_started)
    NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    _refresh_players()
    if NetworkManager.is_network_active():
        var role := "房主" if NetworkManager.is_host else "客户端"
        if NetworkManager.transport_mode == "steam" and NetworkManager.steam_lobby_id != 0:
            status_label.text = "Steam 公开房间 · 你是%s · 房间号 %d" % [role, NetworkManager.steam_lobby_id]
            if NetworkManager.is_host:
                _ensure_invite_button()
        else:
            status_label.text = "局域网 / 直连 · 你是%s · Peer ID: %d" % [role, multiplayer.get_unique_id()]
    if GameState.run_seed == 0:
        GameState.begin_run()
    seed_input.text = str(GameState.run_seed)
    seed_input.editable = NetworkManager.is_host
    _link_focus_chain()
    UIFactory.focus_first(lobby_box)


func _style_screen() -> void:
    var backdrop := get_node_or_null("BackdropLayer/Backdrop") as Control
    if backdrop != null:
        UIFactory.style_screen(backdrop, "res://assets/backgrounds/chapter2.png", 0.80)
    var root := get_node_or_null("UILayer/LobbyRoot") as Control
    if root == null:
        return
    UIFactory.apply_theme(root)
    var panel := get_node_or_null("UILayer/LobbyRoot/RightPanel") as PanelContainer
    if panel != null:
        var style := UIFactory.make_panel_style(
            Color(0.024, 0.032, 0.042, 0.94), Color(0.58, 0.45, 0.20, 0.92), 1
        )
        style.content_margin_left = 34.0
        style.content_margin_right = 34.0
        style.content_margin_top = 30.0
        style.content_margin_bottom = 30.0
        panel.add_theme_stylebox_override("panel", style)
        UIFactory.add_panel_gloss(panel)
    var tips := get_node_or_null("UILayer/LobbyRoot/LeftColumn/TipsPanel") as PanelContainer
    if tips != null:
        var tips_style := UIFactory.make_panel_style(
            Color(0.024, 0.032, 0.042, 0.72), Color(0.40, 0.33, 0.18, 0.75), 1
        )
        tips_style.content_margin_left = 26.0
        tips_style.content_margin_right = 26.0
        tips_style.content_margin_top = 20.0
        tips_style.content_margin_bottom = 20.0
        tips.add_theme_stylebox_override("panel", tips_style)
        UIFactory.add_panel_gloss(tips)


func _build_seat_cards() -> void:
    for existing in seats_grid.get_children():
        existing.queue_free()
    _seat_cards.clear()
    _seat_names.clear()
    _seat_roles.clear()
    _seat_portraits.clear()
    _seat_badges.clear()
    for index in SEAT_COUNT:
        var card := PanelContainer.new()
        card.name = "SeatCard%d" % (index + 1)
        card.custom_minimum_size = Vector2(0, 154)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.add_theme_stylebox_override("panel", UIFactory.make_card_style(MUTED, false))
        seats_grid.add_child(card)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 14)
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        card.add_child(row)
        var portrait := TextureRect.new()
        portrait.name = "Portrait"
        portrait.custom_minimum_size = Vector2(92, 92)
        portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var portrait_path := "res://assets/portraits/%s.png" % str(SEAT_PORTRAITS[index % SEAT_PORTRAITS.size()])
        if ResourceLoader.exists(portrait_path):
            portrait.texture = load(portrait_path) as Texture2D
        row.add_child(portrait)
        var text_column := VBoxContainer.new()
        text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        text_column.alignment = BoxContainer.ALIGNMENT_CENTER
        text_column.add_theme_constant_override("separation", 4)
        text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(text_column)
        var seat_caption := Label.new()
        seat_caption.name = "SeatCaption"
        seat_caption.text = "座位 %d" % (index + 1)
        seat_caption.add_theme_font_size_override("font_size", 14)
        seat_caption.add_theme_color_override("font_color", GOLD)
        text_column.add_child(seat_caption)
        var name_label := Label.new()
        name_label.name = "NameLabel"
        name_label.text = "空位"
        name_label.add_theme_font_size_override("font_size", 26)
        name_label.add_theme_color_override("font_color", PAPER)
        text_column.add_child(name_label)
        var role_label := Label.new()
        role_label.name = "RoleLabel"
        role_label.text = "等待同袍加入"
        role_label.add_theme_font_size_override("font_size", 15)
        role_label.add_theme_color_override("font_color", MUTED)
        text_column.add_child(role_label)
        var badge := Label.new()
        badge.name = "Badge"
        badge.text = ""
        badge.add_theme_font_size_override("font_size", 14)
        badge.add_theme_color_override("font_color", GOLD)
        text_column.add_child(badge)
        _seat_cards.append(card)
        _seat_names.append(name_label)
        _seat_roles.append(role_label)
        _seat_portraits.append(portrait)
        _seat_badges.append(badge)


func _on_player_registered(peer_id: int) -> void:
    _spawn_player(peer_id)
    _refresh_players()


func _on_player_removed(peer_id: int) -> void:
    var players := get_tree().get_nodes_in_group("players")
    for player in players:
        if int(player.get("network_owner_id")) == peer_id:
            player.queue_free()
    _refresh_players()


func _spawn_player(peer_id: int) -> void:
    for existing in get_tree().get_nodes_in_group("players"):
        if int(existing.get("network_owner_id")) == peer_id:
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
    var visual := player.get_node_or_null("Visual") as CanvasItem
    if visual != null:
        visual.visible = false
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
    var players_by_seat: Dictionary = {}
    for peer_id in NetworkManager.connected_players:
        var seat := NetworkManager.get_player_seat(peer_id)
        if seat >= 0 and seat < SEAT_COUNT:
            players_by_seat[seat] = int(peer_id)
    var local_peer := multiplayer.get_unique_id()
    var host_peer := NetworkManager.host_peer_id()
    for seat in SEAT_COUNT:
        if seat >= _seat_cards.size():
            break
        var peer_id := int(players_by_seat.get(seat, 0))
        var occupied := peer_id > 0
        var is_local := occupied and peer_id == local_peer
        var is_host := occupied and peer_id == host_peer
        var card := _seat_cards[seat]
        card.modulate = Color(1, 1, 1, 1) if occupied else Color(0.82, 0.84, 0.86, 0.78)
        var accent := GOLD if is_host else BLOOD
        if not occupied:
            accent = MUTED
        card.add_theme_stylebox_override("panel", UIFactory.make_card_style(accent, is_local))
        _seat_portraits[seat].modulate = Color(1, 1, 1, 1) if occupied else Color(0.25, 0.27, 0.30, 0.42)
        if not occupied:
            _seat_names[seat].text = "空位"
            _seat_roles[seat].text = "等待同袍加入"
            _seat_badges[seat].text = ""
        else:
            _seat_names[seat].text = "玩家 %d" % (seat + 1)
            var role_text := "房主" if is_host else "同袍"
            if is_local:
                role_text += " · 你"
            else:
                role_text += " · 已连接"
            _seat_roles[seat].text = role_text
            _seat_badges[seat].text = "★ 队长" if is_host else "已就位"
            _seat_badges[seat].add_theme_color_override("font_color", GOLD if is_host else Color(0.64, 0.78, 0.70, 1.0))
    players_label.text = "在线玩家 (%d/%d)" % [
        NetworkManager.connected_players.size(), NetworkManager.MAX_PLAYERS
    ]


func _link_focus_chain() -> void:
    var chain: Array = []
    if NetworkManager.is_host:
        chain.append(seed_input)
    chain.append(start_button)
    if invite_button != null and is_instance_valid(invite_button):
        chain.append(invite_button)
    chain.append(leave_button)
    UIFactory.link_focus_vertical(chain)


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


func _on_leave_pressed() -> void:
    if _leaving:
        return
    _leaving = true
    leave_button.disabled = true
    NetworkManager.leave_game()
    await get_tree().create_timer(0.4).timeout
    if is_inside_tree():
        get_tree().change_scene_to_file(MAIN_MENU_PATH)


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
    invite_button = Button.new()
    invite_button.name = "InviteButton"
    invite_button.text = "邀请 Steam 好友"
    UIFactory.prepare_button(invite_button, Vector2(0, 56))
    invite_button.pressed.connect(func() -> void:
        if not NetworkManager.steam_invite_overlay():
            status_label.text = "邀请浮层不可用，请确认 Steam 覆盖层已开启"
    )
    lobby_box.add_child(invite_button)
    lobby_box.move_child(invite_button, start_button.get_index() + 1)
    _link_focus_chain()
