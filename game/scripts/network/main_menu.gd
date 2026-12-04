extends Control

const NETWORK_LOBBY_SCENE := preload("res://game/scenes/network/network_lobby.tscn")

@onready var host_button: Button = $LeftColumn/MenuBox/HostButton
@onready var single_player_button: Button = $LeftColumn/MenuBox/SinglePlayerButton
@onready var address_input: LineEdit = $LeftColumn/MenuBox/AddressInput
@onready var join_button: Button = $LeftColumn/MenuBox/JoinButton
@onready var codex_button: Button = $LeftColumn/MenuBox/CodexButton
@onready var status_label: Label = $LeftColumn/MenuBox/StatusLabel

var last_address: String = "127.0.0.1"

func _ready() -> void:
	UIFactory.style_screen(self, "res://assets/backgrounds/chapter2.png")
	UIFactory.prepare_button(single_player_button)
	UIFactory.prepare_button(host_button)
	UIFactory.prepare_button(join_button)
	UIFactory.prepare_button(codex_button)
	host_button.pressed.connect(_on_host_pressed)
	single_player_button.pressed.connect(_on_single_player_pressed)
	join_button.pressed.connect(_on_join_pressed)
	codex_button.pressed.connect(_on_codex_pressed)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.connected.connect(_on_connected)
	NetworkManager.disconnected_from_host.connect(_on_disconnected_from_host)
	NetworkManager.reconnecting.connect(_on_reconnecting)
	NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
	NetworkManager.reconnect_failed.connect(_on_reconnect_failed)
	AudioDirector.play_music("battle")
	single_player_button.grab_focus()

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
	if NetworkManager.is_reconnecting:
		return
	status_label.text = "连接失败或已断开"

func _on_disconnected_from_host() -> void:
	if get_tree().current_scene == null:
		return
	get_tree().change_scene_to_file(scene_file_path)
	status_label.text = "与主机断开，正在尝试自动重连 %s …" % last_address

func _on_reconnecting(attempt: int, max_attempts: int) -> void:
	if get_tree().current_scene != self:
		get_tree().change_scene_to_file(scene_file_path)
	status_label.text = "正在重连 %s（%d/%d）…" % [last_address, attempt, max_attempts]

func _on_reconnect_failed() -> void:
	status_label.text = "自动重连失败，可手动重新加入 %s" % last_address

func _on_reconnect_succeeded() -> void:
	status_label.text = "已重新连接 %s" % last_address

func _on_connected() -> void:
	get_tree().change_scene_to_packed(NETWORK_LOBBY_SCENE)

func _on_codex_pressed() -> void:
	get_tree().change_scene_to_file("res://game/scenes/menus/codex_screen.tscn")
