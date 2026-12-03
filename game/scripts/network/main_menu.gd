extends Control

const NETWORK_LOBBY_SCENE := preload("res://game/scenes/network/network_lobby.tscn")

@onready var host_button: Button = $CenterContainer/MenuBox/HostButton
@onready var single_player_button: Button = $CenterContainer/MenuBox/SinglePlayerButton
@onready var address_input: LineEdit = $CenterContainer/MenuBox/AddressInput
@onready var join_button: Button = $CenterContainer/MenuBox/JoinButton
@onready var status_label: Label = $CenterContainer/MenuBox/StatusLabel

var last_address: String = "127.0.0.1"

func _ready() -> void:
    host_button.pressed.connect(_on_host_pressed)
    single_player_button.pressed.connect(_on_single_player_pressed)
    join_button.pressed.connect(_on_join_pressed)
    NetworkManager.connection_failed.connect(_on_connection_failed)
    NetworkManager.connected.connect(_on_connected)
    NetworkManager.disconnected_from_host.connect(_on_disconnected_from_host)

func _on_host_pressed() -> void:
    var result := NetworkManager.host_game()
    if result != OK:
        status_label.text = "创建房间失败: %d" % result
    else:
        status_label.text = "房间已创建，等待玩家加入..."

func _on_single_player_pressed() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/difficulty_select.tscn")

func _on_join_pressed() -> void:
    var address := address_input.text.strip_edges()
    if address.is_empty():
        address = "127.0.0.1"
    last_address = address
    var result := NetworkManager.join_game(address)
    if result != OK:
        status_label.text = "加入失败: %d" % result
    else:
        status_label.text = "正在连接 %s ..." % address

func _on_connection_failed() -> void:
    status_label.text = "连接失败或已断开"

func _on_disconnected_from_host() -> void:
    if get_tree().current_scene == null:
        return
    get_tree().change_scene_to_file(scene_file_path)
    status_label.text = "与主机断开，可重新加入 %s" % last_address

func _on_connected() -> void:
    get_tree().change_scene_to_packed(NETWORK_LOBBY_SCENE)
