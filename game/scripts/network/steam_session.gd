extends Node

## Steam 房间封装：Lobby 创建/加入、公开房间列表、邀请、成员查询。
## 只有玩家主动点 Steam 按钮时才初始化，没装 Steam 客户端时不影响单机/局域网。

signal availability_changed(available: bool, detail: String)
signal lobby_created_ok(lobby_id: int)
signal lobby_joined_ok(lobby_id: int)
signal lobby_failed(reason: String)
signal lobby_list_ready(rooms: Array)
signal members_changed
signal join_requested(lobby_id: int)

const APP_ID := 480
const MAX_MEMBERS := 4
const KEY_NAME := "room_name"
const KEY_CHAPTER := "chapter"
const KEY_DIFFICULTY := "difficulty"
const KEY_VERSION := "build_version"
const KEY_STATE := "state"
const KEY_HOST := "host_name"

var available: bool = false
var initialized: bool = false
var detail: String = ""
var lobby_id: int = 0
var pending_join_id: int = 0
var player_name: String = "房主"

var _pending_name: String = "乱世烽火"
var _pending_chapter: String = "chapter1"
var _pending_difficulty: int = 0


func _ready() -> void:
    set_process(false)


func _process(_delta: float) -> void:
    if available:
        Steam.run_callbacks()


## 惰性初始化。返回 false 时把原因写进 detail，调用方直接展示即可。
func ensure_ready() -> bool:
    if initialized:
        return available
    initialized = true
    if not ClassDB.class_exists("Steam"):
        available = false
        detail = "未安装 GodotSteam 插件"
        availability_changed.emit(false, detail)
        return false
    var result: Variant = Steam.steamInitEx(APP_ID, false)
    var status := 1
    if result is Dictionary:
        status = int(result.get("status", 1))
        detail = str(result.get("verbal", ""))
    var running := bool(Steam.isSteamRunning())
    available = status == 0 and running
    if available:
        _connect_steam_signals()
        set_process(true)
        player_name = str(Steam.getPersonaName())
        if player_name == "":
            player_name = "房主"
        if detail == "":
            detail = "Steam 已连接"
    else:
        if not running:
            detail = "未检测到 Steam 客户端，请先启动 Steam"
        elif detail == "":
            detail = "Steam 初始化失败（状态码 %d）" % status
    availability_changed.emit(available, detail)
    return available


func _connect_steam_signals() -> void:
    if not Steam.lobby_created.is_connected(_on_lobby_created):
        Steam.lobby_created.connect(_on_lobby_created)
    if not Steam.lobby_joined.is_connected(_on_lobby_joined):
        Steam.lobby_joined.connect(_on_lobby_joined)
    if not Steam.lobby_match_list.is_connected(_on_lobby_match_list):
        Steam.lobby_match_list.connect(_on_lobby_match_list)
    if not Steam.join_requested.is_connected(_on_join_requested):
        Steam.join_requested.connect(_on_join_requested)
    if not Steam.lobby_chat_update.is_connected(_on_lobby_chat_update):
        Steam.lobby_chat_update.connect(_on_lobby_chat_update)


func create_lobby(room_name: String, chapter: String, difficulty: int, is_public: bool) -> void:
    if not ensure_ready():
        lobby_failed.emit(detail)
        return
    _pending_name = room_name
    _pending_chapter = chapter
    _pending_difficulty = difficulty
    var lobby_type := Steam.LOBBY_TYPE_PUBLIC if is_public else Steam.LOBBY_TYPE_FRIENDS_ONLY
    Steam.createLobby(lobby_type, MAX_MEMBERS)


func _on_lobby_created(connect: int, new_lobby_id: int) -> void:
    if connect != 1:
        lobby_failed.emit("创建 Steam 房间失败（结果码 %d）" % connect)
        return
    lobby_id = new_lobby_id
    _apply_lobby_data()
    lobby_created_ok.emit(lobby_id)


func _apply_lobby_data() -> void:
    Steam.setLobbyData(lobby_id, KEY_NAME, _pending_name)
    Steam.setLobbyData(lobby_id, KEY_CHAPTER, _pending_chapter)
    Steam.setLobbyData(lobby_id, KEY_DIFFICULTY, str(_pending_difficulty))
    Steam.setLobbyData(lobby_id, KEY_VERSION, build_version())
    Steam.setLobbyData(lobby_id, KEY_HOST, player_name)
    Steam.setLobbyData(lobby_id, KEY_STATE, "lobby")


func join_lobby(target_id: int) -> void:
    if not ensure_ready():
        lobby_failed.emit(detail)
        return
    pending_join_id = target_id
    Steam.joinLobby(target_id)


func _on_lobby_joined(lobby: int, _permissions: int, _locked: bool, response: int) -> void:
    if response != 1:
        lobby_failed.emit("加入 Steam 房间失败（结果码 %d）" % response)
        return
    # Steam also emits lobby_joined for the host right after createLobby().
    # That is not a client join request; only announce a join when we actually
    # asked to join this lobby (or are reconnecting to it).
    if pending_join_id == 0 or lobby != pending_join_id:
        lobby_id = lobby
        return
    lobby_id = lobby
    pending_join_id = 0
    lobby_joined_ok.emit(lobby)


func request_room_list() -> void:
    if not ensure_ready():
        lobby_failed.emit(detail)
        return
    Steam.addRequestLobbyListFilterSlotsAvailable(1)
    Steam.addRequestLobbyListResultCountFilter(30)
    Steam.requestLobbyList()


func _on_lobby_match_list(lobbies: Array) -> void:
    var rooms: Array = []
    var version := build_version()
    for raw_id in lobbies:
        var id := int(raw_id)
        if str(Steam.getLobbyData(id, KEY_STATE)) != "lobby":
            continue
        if str(Steam.getLobbyData(id, KEY_VERSION)) != version:
            continue
        rooms.append({
            "id": id,
            "name": str(Steam.getLobbyData(id, KEY_NAME)),
            "chapter": str(Steam.getLobbyData(id, KEY_CHAPTER)),
            "difficulty": str(Steam.getLobbyData(id, KEY_DIFFICULTY)),
            "host": str(Steam.getLobbyData(id, KEY_HOST)),
            "players": int(Steam.getNumLobbyMembers(id)),
            "max": int(Steam.getLobbyMemberLimit(id)),
        })
    lobby_list_ready.emit(rooms)


func _on_join_requested(target_lobby: int, _steam_id: int) -> void:
    join_requested.emit(target_lobby)


func _on_lobby_chat_update(_lobby: int, _changed_id: int, _making_change_id: int, _chat_state: int) -> void:
    members_changed.emit()


func invite_overlay() -> bool:
    if not ensure_ready() or lobby_id == 0:
        return false
    Steam.activateGameOverlayInviteDialog(lobby_id)
    return true


func leave_lobby() -> void:
    if lobby_id != 0 and ClassDB.class_exists("Steam"):
        Steam.leaveLobby(lobby_id)
    lobby_id = 0


func get_members() -> Array:
    var members: Array = []
    if lobby_id == 0:
        return members
    var count := int(Steam.getNumLobbyMembers(lobby_id))
    for index in count:
        var steam_id := int(Steam.getLobbyMemberByIndex(lobby_id, index))
        var member_name := str(Steam.getFriendPersonaName(steam_id))
        if member_name == "":
            member_name = "玩家 %d" % (index + 1)
        members.append({"steam_id": steam_id, "name": member_name})
    return members


func set_state(value: String) -> void:
    if lobby_id != 0:
        Steam.setLobbyData(lobby_id, KEY_STATE, value)


func set_room_summary(chapter: String, difficulty: int) -> void:
    if lobby_id == 0:
        return
    Steam.setLobbyData(lobby_id, KEY_CHAPTER, chapter)
    Steam.setLobbyData(lobby_id, KEY_DIFFICULTY, str(difficulty))


static func build_version() -> String:
    return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
