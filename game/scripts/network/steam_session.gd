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

const DEFAULT_APP_ID := 480
const APP_ID_ENV := "LUANSHI_STEAM_APP_ID"
const APP_ID_FILE := "steam_appid.txt"
const INIT_RETRY_INTERVAL_MSEC := 5000
const MAX_CLOUD_FILE_BYTES := 4 * 1024 * 1024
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
var active_app_id: int = DEFAULT_APP_ID
var lobby_id: int = 0
var pending_join_id: int = 0
var player_name: String = "房主"

var _pending_name: String = "乱世烽火"
var _pending_chapter: String = "chapter1"
var _pending_difficulty: int = 0
var _last_init_attempt_msec: int = -INIT_RETRY_INTERVAL_MSEC


func _ready() -> void:
    set_process(false)


func _process(_delta: float) -> void:
    if available:
        Steam.run_callbacks()


## 惰性初始化。返回 false 时把原因写进 detail，调用方直接展示即可。
func ensure_ready() -> bool:
    if initialized and available:
        return true
    if not ClassDB.class_exists("Steam"):
        return _set_availability(false, "未安装 GodotSteam 插件")
    if not Steam.isSteamRunning():
        return _set_availability(false, "未检测到 Steam 客户端，请先启动 Steam")
    var now := Time.get_ticks_msec()
    if initialized and now - _last_init_attempt_msec < INIT_RETRY_INTERVAL_MSEC:
        return false
    _last_init_attempt_msec = now
    active_app_id = resolve_app_id()
    var result: Variant = Steam.steamInitEx(active_app_id, false)
    var status := 1
    var init_detail := ""
    if result is Dictionary:
        status = int(result.get("status", 1))
        init_detail = str(result.get("verbal", ""))
    var running: bool = Steam.isSteamRunning()
    if status == 0 and running:
        _connect_steam_signals()
        set_process(true)
        player_name = str(Steam.getPersonaName())
        if player_name == "":
            player_name = "房主"
        if init_detail == "":
            init_detail = "Steam 已连接"
        return _set_availability(true, init_detail)
    if not running:
        init_detail = "未检测到 Steam 客户端，请先启动 Steam"
    elif init_detail == "":
        init_detail = "Steam 初始化失败（状态码 %d）" % status
    return _set_availability(false, init_detail)


func _set_availability(next_available: bool, next_detail: String) -> bool:
    var changed := not initialized or available != next_available or detail != next_detail
    initialized = true
    available = next_available
    detail = next_detail
    if changed:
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


func unlock_achievement(achievement_id: String) -> bool:
    var clean := achievement_id.strip_edges()
    if clean == "" or not ensure_ready():
        return false
    var unlocked: bool = Steam.setAchievement(clean)
    if unlocked:
        Steam.storeStats()
    return unlocked


func is_achievement_unlocked(achievement_id: String) -> bool:
    var clean := achievement_id.strip_edges()
    if clean == "" or not ensure_ready():
        return false
    var result: Variant = Steam.getAchievement(clean)
    if result is Dictionary:
        return result.get("achieved", false) == true
    return false


func clear_achievement(achievement_id: String) -> bool:
    var clean := achievement_id.strip_edges()
    if clean == "" or not ensure_ready():
        return false
    var cleared: bool = Steam.clearAchievement(clean)
    if cleared:
        Steam.storeStats()
    return cleared


static func is_valid_cloud_file_name(file_name: String) -> bool:
    var clean := file_name.strip_edges()
    if clean == "":
        return false
    if clean.begins_with("/") or clean.begins_with("\\") or clean.contains(":"):
        return false
    if clean.contains(".."):
        return false
    return true


func cloud_file_exists(file_name: String) -> bool:
    var clean := file_name.strip_edges()
    if not is_valid_cloud_file_name(clean) or not ensure_ready():
        return false
    return Steam.fileExists(clean)


func save_cloud_file(file_name: String, bytes: PackedByteArray) -> bool:
    var clean := file_name.strip_edges()
    if not is_valid_cloud_file_name(clean) or bytes.is_empty():
        return false
    if bytes.size() > MAX_CLOUD_FILE_BYTES or not ensure_ready():
        return false
    return Steam.fileWrite(clean, bytes, bytes.size())


func load_cloud_file(file_name: String) -> PackedByteArray:
    var clean := file_name.strip_edges()
    if not is_valid_cloud_file_name(clean) or not ensure_ready():
        return PackedByteArray()
    if not Steam.fileExists(clean):
        return PackedByteArray()
    var size := int(Steam.getFileSize(clean))
    if size <= 0 or size > MAX_CLOUD_FILE_BYTES:
        return PackedByteArray()
    var result: Variant = Steam.fileRead(clean, size)
    if not (result is Dictionary):
        return PackedByteArray()
    if int(result.get("ret", 0)) <= 0:
        return PackedByteArray()
    return _coerce_bytes(result.get("buf", PackedByteArray()))


func set_rich_presence(key: String, value: String) -> bool:
    var clean := key.strip_edges()
    if clean == "" or not ensure_ready():
        return false
    return Steam.setRichPresence(clean, value)


func clear_rich_presence() -> void:
    if not ensure_ready():
        return
    Steam.clearRichPresence()


static func _coerce_bytes(raw: Variant) -> PackedByteArray:
    if raw is PackedByteArray:
        return raw
    if raw is Array:
        var out := PackedByteArray()
        out.resize(raw.size())
        for index in raw.size():
            out[index] = int(raw[index]) & 0xFF
        return out
    return PackedByteArray()


static func parse_app_id(raw: String) -> int:
    var clean := raw.strip_edges()
    if not clean.is_valid_int():
        return 0
    var value := int(clean)
    return value if value > 0 else 0


static func resolve_app_id_from(
    env_value: String, primary_content: String, secondary_content: String,
    fallback: int = DEFAULT_APP_ID
) -> int:
    for raw in [env_value, primary_content, secondary_content]:
        var parsed := parse_app_id(str(raw))
        if parsed > 0:
            return parsed
    return fallback


## App ID 优先级：环境变量 > 主位置 steam_appid.txt > 次位置 steam_appid.txt > 480。
## 编辑器/工程内运行时主位置是 res://，导出包运行时主位置是可执行文件同目录，
## 这样正式包无需重打包也能用外置 steam_appid.txt 覆盖测试 App ID。
static func resolve_app_id() -> int:
    var env_value := OS.get_environment(APP_ID_ENV)
    var res_content := _read_text_if_exists("res://%s" % APP_ID_FILE)
    var exe_content := _read_text_if_exists(
        OS.get_executable_path().get_base_dir().path_join(APP_ID_FILE)
    )
    if OS.has_feature("editor"):
        return resolve_app_id_from(env_value, res_content, exe_content, DEFAULT_APP_ID)
    return resolve_app_id_from(env_value, exe_content, res_content, DEFAULT_APP_ID)


static func _read_text_if_exists(path: String) -> String:
    if path == "" or not FileAccess.file_exists(path):
        return ""
    return FileAccess.get_file_as_string(path)


static func build_version() -> String:
    return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
