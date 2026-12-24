extends Control

const NETWORK_LOBBY_SCENE := preload("res://game/scenes/network/network_lobby.tscn")
const SETTINGS_SCENE := preload("res://game/scenes/ui/settings_panel.tscn")
const SOUL_SCENE := preload("res://game/scenes/ui/soul_tree_panel.tscn")
const Localization := preload("res://game/scripts/meta/localization.gd")

@onready var kicker_label: Label = $LeftColumn/Kicker
@onready var title_label: Label = $LeftColumn/Title
@onready var subtitle_label: Label = $LeftColumn/Subtitle
@onready var host_button: Button = $LeftColumn/MenuBox/HostButton
@onready var steam_host_button: Button = $LeftColumn/MenuBox/SteamHostButton
@onready var steam_rooms_button: Button = $LeftColumn/MenuBox/SteamRoomsButton
@onready var continue_button: Button = $LeftColumn/MenuBox/ContinueButton
@onready var single_player_button: Button = $LeftColumn/MenuBox/SinglePlayerButton
@onready var multiplayer_button: Button = $LeftColumn/MenuBox/MultiplayerButton
@onready var share_panel: PanelContainer = $LeftColumn/MenuBox/SharePanel
@onready var share_address: LineEdit = $LeftColumn/MenuBox/SharePanel/ShareBox/ShareAddress
@onready var share_address_v6: LineEdit = $LeftColumn/MenuBox/SharePanel/ShareBox/ShareAddressV6
@onready var share_hint: Label = $LeftColumn/MenuBox/SharePanel/ShareBox/ShareHint
@onready var share_title: Label = $LeftColumn/MenuBox/SharePanel/ShareBox/ShareTitle
@onready var scan_button: Button = $LeftColumn/MenuBox/ScanButton
@onready var address_input: LineEdit = $LeftColumn/MenuBox/AddressInput
@onready var join_button: Button = $LeftColumn/MenuBox/JoinButton
@onready var codex_button: Button = $LeftColumn/MenuBox/CodexButton
@onready var soul_button: Button = $LeftColumn/MenuBox/SoulButton
@onready var settings_button: Button = $LeftColumn/MenuBox/SettingsButton
@onready var quit_button: Button = $LeftColumn/MenuBox/QuitButton
@onready var status_label: Label = $LeftColumn/MenuBox/StatusLabel
@onready var info_title_label: Label = $InfoPanel/InfoBox/InfoTitle
@onready var info_text_label: Label = $InfoPanel/InfoBox/InfoText
@onready var version_label: Label = $VersionLabel

var last_address: String = "127.0.0.1"
var _network_controls: Array[Control] = []
var _network_visible: bool = false
var _settings_panel: Control = null
var _soul_panel: Control = null
var _steam_panel: PanelContainer = null
var _steam_list: VBoxContainer = null
var _steam_status: Label = null

func _ready() -> void:
	UIFactory.style_screen(self, "res://assets/backgrounds/chapter2.png")
	_apply_language()
	UIFactory.prepare_button(single_player_button)
	UIFactory.prepare_button(continue_button)
	UIFactory.prepare_button(host_button)
	UIFactory.prepare_button(steam_host_button)
	UIFactory.prepare_button(steam_rooms_button)
	UIFactory.prepare_button(scan_button)
	UIFactory.prepare_button(join_button)
	UIFactory.prepare_button(codex_button)
	UIFactory.prepare_button(soul_button)
	UIFactory.prepare_button(settings_button)
	UIFactory.prepare_button(quit_button)
	UIFactory.prepare_button(multiplayer_button)
	_network_controls = [
		host_button, steam_host_button, steam_rooms_button,
		scan_button, address_input, join_button, share_panel,
	]
	for control in _network_controls:
		control.visible = false
	_refresh_continue_button()
	_rebuild_focus_chain()
	multiplayer_button.pressed.connect(_toggle_network_panel)
	continue_button.pressed.connect(_on_continue_pressed)
	host_button.pressed.connect(_on_host_pressed)
	steam_host_button.pressed.connect(_on_steam_host_pressed)
	steam_rooms_button.pressed.connect(_on_steam_rooms_pressed)
	scan_button.pressed.connect(_on_scan_pressed)
	single_player_button.pressed.connect(_on_single_player_pressed)
	join_button.pressed.connect(_on_join_pressed)
	codex_button.pressed.connect(_on_codex_pressed)
	soul_button.pressed.connect(_on_soul_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	version_label.text = "VERSION %s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.connected.connect(_on_connected)
	NetworkManager.disconnected_from_host.connect(_on_disconnected_from_host)
	NetworkManager.reconnecting.connect(_on_reconnecting)
	NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
	NetworkManager.reconnect_failed.connect(_on_reconnect_failed)
	NetworkManager.room_full.connect(_on_room_full)
	NetworkManager.public_address_ready.connect(_on_public_address_ready)
	NetworkManager.port_mapping_changed.connect(_on_port_mapping_changed)
	NetworkManager.ipv6_address_ready.connect(_on_ipv6_address_ready)
	NetworkManager.lan_room_found.connect(_on_lan_room_found)
	NetworkManager.lan_scan_finished.connect(_on_lan_scan_finished)
	NetworkManager.steam_lobby_ready.connect(_on_steam_lobby_ready)
	NetworkManager.steam_rooms_ready.connect(_on_steam_rooms_ready)
	NetworkManager.steam_failed.connect(_on_steam_failed)
	if GameSettings != null and not GameSettings.language_changed.is_connected(_on_language_changed):
		GameSettings.language_changed.connect(_on_language_changed)
	share_panel.visible = false
	share_address.gui_input.connect(_on_share_address_input)
	share_address_v6.gui_input.connect(_on_share_address_v6_input)
	AudioDirector.play_music("menu")
	if continue_button.visible:
		continue_button.grab_focus()
		return
	single_player_button.grab_focus()

func _apply_language() -> void:
	kicker_label.text = Localization.t("menu.kicker")
	title_label.text = Localization.t("menu.title")
	subtitle_label.text = Localization.t("menu.subtitle")
	single_player_button.text = Localization.t("menu.single")
	host_button.text = Localization.t("menu.host")
	steam_host_button.text = Localization.t("menu.steam_host")
	steam_rooms_button.text = Localization.t("menu.steam_rooms")
	share_title.text = Localization.t("menu.share_title")
	scan_button.text = Localization.t("menu.scan")
	address_input.placeholder_text = Localization.t("menu.address_placeholder")
	join_button.text = Localization.t("menu.join")
	codex_button.text = Localization.t("menu.codex")
	soul_button.text = Localization.t("menu.soul")
	settings_button.text = Localization.t("menu.settings")
	quit_button.text = Localization.t("menu.quit")
	_refresh_multiplayer_label()
	info_title_label.text = Localization.t("menu.info_title")
	info_text_label.text = Localization.t("menu.info_text")
	if status_label.text == "" or status_label.text == "未连接" or status_label.text == "Not connected":
		status_label.text = Localization.t("menu.status")
	if share_address.text == "":
		share_address.placeholder_text = Localization.t("menu.share_wait")
	if share_address_v6.text == "":
		share_address_v6.placeholder_text = Localization.t("menu.share_v6_wait")
	_refresh_continue_button()

func _on_language_changed(_language: String) -> void:
	_apply_language()

func _unhandled_input(event: InputEvent) -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel) and _settings_panel.visible:
		return
	if _soul_panel != null and is_instance_valid(_soul_panel) and _soul_panel.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_quit_pressed()

func _refresh_continue_button() -> void:
	var has_run := RunState != null and RunState.has_save()
	continue_button.visible = has_run
	if not has_run:
		continue_button.text = Localization.t("menu.continue")
		return
	var data := RunState.peek_save()
	var chapter := str(data.get("chapter_id", "chapter1"))
	var layer := int(data.get("levels_cleared", 0))
	var chapter_name := chapter
	var level_db := load("res://game/scripts/campaign/level_database.gd")
	var info: Dictionary = level_db.get_chapter(chapter)
	if not info.is_empty():
		chapter_name = str(info.get("name", chapter))
	var translated_chapter := Localization.t("chapter.%s" % chapter)
	if translated_chapter != "chapter.%s" % chapter:
		chapter_name = translated_chapter
	continue_button.text = Localization.format("menu.continue_with_run", {
		"chapter": chapter_name,
		"count": layer,
	})

## 主菜单默认只露最常用的几行，联机相关按钮收进「联机合作」二级列表，避免刚进游戏一屏十几个选项。
func _refresh_multiplayer_label() -> void:
	multiplayer_button.text = Localization.t(
		"menu.mp_close" if _network_visible else "menu.mp"
	)

func _toggle_network_panel() -> void:
	_network_visible = not _network_visible
	for control in _network_controls:
		control.visible = _network_visible
	_refresh_multiplayer_label()
	_rebuild_focus_chain()
	var focus_owner := get_viewport().gui_get_focus_owner() as Control
	if focus_owner == null or not focus_owner.is_visible_in_tree():
		var start := continue_button if continue_button.visible else single_player_button
		start.grab_focus()

## 焦点链只连当前可见的按钮，收起联机面板后手柄/键盘走链不会经过隐藏控件。
func _rebuild_focus_chain() -> void:
	var focus_chain: Array = []
	if continue_button.visible:
		focus_chain.append(continue_button)
	focus_chain.append_array([single_player_button, multiplayer_button])
	if _network_visible:
		focus_chain.append_array([
			host_button, steam_host_button, steam_rooms_button,
			scan_button, address_input, join_button,
		])
	focus_chain.append_array([codex_button, soul_button, settings_button, quit_button])
	UIFactory.link_focus_vertical(focus_chain)

func _on_continue_pressed() -> void:
	if RunState == null or not RunState.load_run():
		status_label.text = "没有可继续的进度"
		_refresh_continue_button()
		return
	UIFactory.play_confirm()
	var packed := load("res://game/scenes/menus/campaign_map.tscn") as PackedScene
	if packed == null:
		status_label.text = "战役地图缺失"
		return
	var map: Node = packed.instantiate()
	if map.has_method("set_chapter"):
		map.set_chapter(GameState.selected_chapter)
	get_tree().root.add_child(map)
	var previous := get_tree().current_scene
	get_tree().current_scene = map
	if previous == self:
		previous.queue_free()

func _on_host_pressed() -> void:
	var result := NetworkManager.host_game()
	if result != OK:
		status_label.text = "创建房间失败: %d" % result
	else:
		status_label.text = "房间已创建，正在生成可分享地址…"
		share_panel.visible = true
		share_address.text = ""
		share_address.placeholder_text = "正在为你的房间开洞…"
		share_address_v6.text = ""
		share_address_v6.placeholder_text = "本机没有公网 IPv6（这一行可忽略）"
		share_hint.text = "同一 WiFi 的朋友点「自动找房间」；不同网络需要 IPv6 或路由器转发"

func _on_steam_host_pressed() -> void:
	if not NetworkManager.is_steam_available():
		status_label.text = NetworkManager.steam_status()
		return
	status_label.text = "正在创建 Steam 公开房间…"
	var chapter := str(GameState.selected_chapter)
	var difficulty := int(GameState.selected_difficulty)
	var result := NetworkManager.host_steam_room(
		"乱世烽火 · %s" % str(NetworkManager.steam.get("player_name")), chapter, difficulty, true
	)
	if result != OK:
		status_label.text = NetworkManager.steam_status()

func _on_steam_rooms_pressed() -> void:
	if not NetworkManager.is_steam_available():
		status_label.text = NetworkManager.steam_status()
		return
	status_label.text = "正在获取 Steam 公开房间…"
	NetworkManager.request_steam_rooms()

func _ensure_steam_panel() -> void:
	if _steam_panel != null and is_instance_valid(_steam_panel):
		return
	_steam_panel = PanelContainer.new()
	_steam_panel.name = "SteamRoomPanel"
	_steam_panel.set_anchors_preset(Control.PRESET_CENTER)
	_steam_panel.position = Vector2(560.0, 260.0)
	_steam_panel.size = Vector2(800.0, 520.0)
	add_child(_steam_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_steam_panel.add_child(box)
	var title := Label.new()
	title.text = "Steam 公开房间"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.94, 0.78, 0.38))
	box.add_child(title)
	_steam_status = Label.new()
	_steam_status.text = "正在获取…"
	box.add_child(_steam_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760.0, 340.0)
	box.add_child(scroll)
	_steam_list = VBoxContainer.new()
	_steam_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_steam_list)
	var close := Button.new()
	close.text = "关闭"
	UIFactory.prepare_button(close, Vector2(180.0, 52.0))
	close.pressed.connect(func() -> void:
		_steam_panel.visible = false
	)
	box.add_child(close)

func _on_steam_lobby_ready(_lobby_id: int) -> void:
	status_label.text = "Steam 房间已创建，正在进入大厅…"
	NetworkManager.steam_set_state("lobby")

func _on_steam_rooms_ready(rooms: Array) -> void:
	_ensure_steam_panel()
	_steam_panel.visible = true
	for child in _steam_list.get_children():
		child.queue_free()
	if rooms.is_empty():
		_steam_status.text = "当前没有公开房间，可自己建房后邀请好友"
		return
	_steam_status.text = "找到 %d 个公开房间" % rooms.size()
	for room in rooms:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = "%s ｜ 房主 %s ｜ %s/%s 人 ｜ 章节 %s" % [
			str(room.get("name", "房间")),
			str(room.get("host", "?")),
			str(room.get("players", 0)),
			str(room.get("max", 4)),
			str(room.get("chapter", "chapter1")),
		]
		row.add_child(label)
		var join := Button.new()
		join.text = "加入"
		UIFactory.prepare_button(join, Vector2(120.0, 44.0))
		var lobby_id := int(room.get("id", 0))
		join.pressed.connect(func() -> void:
			_steam_panel.visible = false
			status_label.text = "正在加入 Steam 房间…"
			NetworkManager.join_steam_lobby(lobby_id)
		)
		row.add_child(join)
		_steam_list.add_child(row)

func _on_steam_failed(reason: String) -> void:
	status_label.text = "Steam 联机不可用：%s（可改用下方局域网直连）" % reason
	if _steam_status != null and is_instance_valid(_steam_status):
		_steam_status.text = reason

func _on_port_mapping_changed(mapped: bool, detail: String) -> void:
	if not NetworkManager.is_host:
		return
	if not mapped and NetworkManager.transport != null \
			and NetworkManager.transport.stage == 0:
		return
	if mapped:
		share_hint.text = detail
	elif share_address_v6.text != "":
		share_hint.text = "路由器没开 UPnP；不同网络请用上面的 IPv6 地址"
	else:
		share_hint.text = "%s（不同网络需在路由器把 UDP %d 转发到本机）" % [
			detail, NetworkManager.DEFAULT_PORT
		]

func _on_public_address_ready(address: String) -> void:
	if not NetworkManager.is_host or address.is_empty():
		return
	share_address.text = address
	share_address.placeholder_text = ""
	if share_address_v6.text != "":
		share_hint.text = "不同网络优先发 IPv6 那行；同一 WiFi 也可用「自动找房间」"
	else:
		share_hint.text = "外网朋友填这串；同一 WiFi 也可用「自动找房间」"
	status_label.text = "房间已就绪，把地址发给朋友就能开局"

func _on_share_address_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and share_address.text != "":
		DisplayServer.clipboard_set(share_address.text)
		share_hint.text = "已复制到剪贴板：%s" % share_address.text


func _on_share_address_v6_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and share_address_v6.text != "":
		DisplayServer.clipboard_set(share_address_v6.text)
		share_hint.text = "已复制 IPv6 地址：%s" % share_address_v6.text


func _on_ipv6_address_ready(address: String) -> void:
	if not NetworkManager.is_host or address.is_empty():
		return
	share_address_v6.text = address
	share_address_v6.placeholder_text = ""
	share_hint.text = "不同网络优先用 IPv6 那行（点一下复制）；对方也要有 IPv6"

func _on_scan_pressed() -> void:
	status_label.text = "正在同一 WiFi 内搜索房间…"
	scan_button.disabled = true
	NetworkManager.scan_lan_rooms()

func _on_lan_room_found(address: String, _port: int, room_name: String) -> void:
	address_input.text = address
	status_label.text = "找到房间「%s」：%s，点「加入房间」即可" % [room_name, address]

func _on_lan_scan_finished(rooms: Array) -> void:
	scan_button.disabled = false
	if rooms.is_empty():
		status_label.text = "同一 WiFi 内没找到房间，请让房主把地址发你，粘贴后加入"
		return
	if rooms.size() == 1:
		address_input.text = str(rooms[0].get("address", ""))
		status_label.text = "找到 1 个房间，点「加入房间」进入"
		return
	status_label.text = "找到 %d 个房间，地址框里是第一个，可手动改" % rooms.size()
	address_input.text = str(rooms[0].get("address", ""))

func _on_single_player_pressed() -> void:
	get_tree().change_scene_to_file("res://game/scenes/menus/difficulty_select.tscn")

func _on_join_pressed() -> void:
	var address := address_input.text.strip_edges()
	if address.is_empty():
		status_label.text = "先粘贴房主发的地址，再点加入"
		address_input.grab_focus()
		return
	if not _looks_like_address(address):
		status_label.text = "这不像地址：要填 1.2.3.4 或 [2409:...]:24565"
		address_input.grab_focus()
		return
	last_address = address
	var result := NetworkManager.join_game_address(address)
	if result != OK:
		status_label.text = NetworkManager.describe_join_error(result)
	else:
		status_label.text = "正在连接 %s …（对方要已经建好房）" % address


func _looks_like_address(raw: String) -> bool:
	var value := raw.strip_edges()
	if value.is_valid_ip_address():
		return true
	if value.is_valid_int():
		return true
	if value.begins_with("[") and value.contains("]"):
		return true
	# 允许域名形式；至少得有一个点。
	return value.contains(".")

func _on_connection_failed() -> void:
	if NetworkManager.is_reconnecting:
		return
	status_label.text = "连接失败或已断开"

func _on_room_full() -> void:
	status_label.text = "房间已满（最多 4 人），请让房主确认在线人数"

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

func _on_soul_pressed() -> void:
	if _soul_panel == null or not is_instance_valid(_soul_panel):
		_soul_panel = SOUL_SCENE.instantiate()
		add_child(_soul_panel)
		_soul_panel.closed.connect(_on_soul_closed)
	_soul_panel.open()

func _on_soul_closed() -> void:
	soul_button.grab_focus()

func _on_settings_pressed() -> void:
	if _settings_panel == null or not is_instance_valid(_settings_panel):
		_settings_panel = SETTINGS_SCENE.instantiate()
		add_child(_settings_panel)
		_settings_panel.closed.connect(_on_settings_closed)
	_settings_panel.open()

func _on_settings_closed() -> void:
	_apply_language()
	settings_button.grab_focus()

func _on_quit_pressed() -> void:
	get_tree().quit()
