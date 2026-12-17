extends Node

## Steam 平台层：成就、云存档、Rich Presence 与游戏状态联动。
## 底层 Steam 调用全部委托给 NetworkManager.steam（SteamSession）；
## Steam 未安装、客户端未启动或 headless 测试环境下全部安全 no-op。

const ACH_FIRST_CLEAR := "first_clear"
const ACH_BOSS_SLAYER := "boss_slayer"
const ACH_CAMPAIGN_CLEAR := "campaign_clear"
const ACH_ALL_CHAPTERS := "all_chapters"
const ACH_COOP_4P := "coop_4p"
const ACH_ALL_HEROES := "all_heroes"
const ACH_RELIC_HUNTER := "relic_hunter"
const ACH_COLLECTOR := "collector"
const ACH_SLAYER_100 := "slayer_100"
const ACH_CYCLE_3 := "cycle_3"
const ACH_VETERAN := "veteran"
const ACH_CHALLENGE_MASTER := "challenge_master"

const ACHIEVEMENT_IDS := [
    ACH_FIRST_CLEAR,
    ACH_BOSS_SLAYER,
    ACH_CAMPAIGN_CLEAR,
    ACH_ALL_CHAPTERS,
    ACH_COOP_4P,
    ACH_ALL_HEROES,
    ACH_RELIC_HUNTER,
    ACH_COLLECTOR,
    ACH_SLAYER_100,
    ACH_CYCLE_3,
    ACH_VETERAN,
    ACH_CHALLENGE_MASTER,
]

const ACHIEVEMENT_META := {
    ACH_FIRST_CLEAR: {"name": "初战告捷", "desc": "首次通关任意章节"},
    ACH_BOSS_SLAYER: {"name": "斩将夺旗", "desc": "通关 3 个不同章节"},
    ACH_CAMPAIGN_CLEAR: {"name": "烽火平定", "desc": "通关全部 5 个主线章节"},
    ACH_ALL_CHAPTERS: {"name": "乱世终章", "desc": "通关全部 7 个章节（含隐藏）"},
    ACH_COOP_4P: {"name": "四人同心", "desc": "4 名玩家在同一房间集结"},
    ACH_ALL_HEROES: {"name": "群英荟萃", "desc": "解锁全部 6 名武将"},
    ACH_RELIC_HUNTER: {"name": "寻宝初成", "desc": "图鉴发现 10 件道具"},
    ACH_COLLECTOR: {"name": "宝库通鉴", "desc": "图鉴发现 25 件道具"},
    ACH_SLAYER_100: {"name": "百人斩", "desc": "单局击杀达到 100"},
    ACH_CYCLE_3: {"name": "轮回不息", "desc": "进入第 3 次轮回"},
    ACH_VETERAN: {"name": "百战之躯", "desc": "累计完成 10 局"},
    ACH_CHALLENGE_MASTER: {"name": "挑战者", "desc": "解锁 5 个挑战标记"},
}

const MAIN_CHAPTERS := ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5"]
const ALL_CHAPTERS := [
    "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
    "hidden_nazhong", "hidden_beimang",
]

## 只同步局外持久存档；run_save.cfg 是单局临时进度，不跨机器同步。
const CLOUD_SAVE_FILES := {
    "settings.cfg": "user://settings.cfg",
    "progression_save.cfg": "user://progression_save.cfg",
    "meta_progression.cfg": "user://meta_progression.cfg",
}

const PRESENCE_STATES := ["menu", "lobby", "in_game", "boss"]
const PRESENCE_TEXT := {
    "menu": "主菜单",
    "lobby": "大厅集结中",
    "in_game": "战斗进行中",
    "boss": "Boss 战",
}
const POLL_INTERVAL := 2.0

var presence_state: String = ""
var presence_detail: String = ""

var _poll_accum: float = 0.0
var _first_poll: bool = true
var _last_progress_signature: String = ""
var _unlocked_cache: Dictionary = {}


func _ready() -> void:
    set_process(not _is_headless())
    _connect_signals()
    _last_progress_signature = _progress_signature()
    call_deferred("_bootstrap")


func _bootstrap() -> void:
    if _is_headless():
        return
    if _ensure_session() == null:
        return
    restore_all_saves_from_cloud(false)
    refresh_achievements()
    if presence_state == "":
        set_presence_state("menu")


func _process(delta: float) -> void:
    _poll_accum += delta
    if _poll_accum < POLL_INTERVAL:
        return
    _poll_accum = 0.0
    _poll_presence()
    var signature := _progress_signature()
    if _first_poll:
        _first_poll = false
        _last_progress_signature = signature
        refresh_achievements()
        return
    if signature != _last_progress_signature:
        _last_progress_signature = signature
        refresh_achievements()
        sync_all_saves_to_cloud()


func _exit_tree() -> void:
    var session := _session_if_ready()
    if session == null:
        return
    _sync_known_saves_with_session(session)


func _connect_signals() -> void:
    if CombatEventBus != null and not CombatEventBus.combat_event.is_connected(_on_combat_event):
        CombatEventBus.combat_event.connect(_on_combat_event)
    if NetworkManager == null:
        return
    if not NetworkManager.player_registered.is_connected(_on_player_registered):
        NetworkManager.player_registered.connect(_on_player_registered)
    if not NetworkManager.steam_lobby_ready.is_connected(_on_steam_lobby_ready):
        NetworkManager.steam_lobby_ready.connect(_on_steam_lobby_ready)
    if not NetworkManager.connected.is_connected(_on_network_connected):
        NetworkManager.connected.connect(_on_network_connected)
    if not NetworkManager.game_started.is_connected(_on_game_started):
        NetworkManager.game_started.connect(_on_game_started)
    if not NetworkManager.level_selected.is_connected(_on_level_selected):
        NetworkManager.level_selected.connect(_on_level_selected)
    if not NetworkManager.chapter_selected.is_connected(_on_chapter_selected):
        NetworkManager.chapter_selected.connect(_on_chapter_selected)
    if not NetworkManager.return_to_map_requested.is_connected(_on_return_to_map):
        NetworkManager.return_to_map_requested.connect(_on_return_to_map)
    if not NetworkManager.disconnected_from_host.is_connected(_on_network_disconnected):
        NetworkManager.disconnected_from_host.connect(_on_network_disconnected)
    if not NetworkManager.host_left.is_connected(_on_network_disconnected):
        NetworkManager.host_left.connect(_on_network_disconnected)
    if not NetworkManager.connection_failed.is_connected(_on_network_disconnected):
        NetworkManager.connection_failed.connect(_on_network_disconnected)
    if NetworkManager.steam != null \
            and not NetworkManager.steam.availability_changed.is_connected(_on_steam_availability_changed):
        NetworkManager.steam.availability_changed.connect(_on_steam_availability_changed)


func _is_headless() -> bool:
    return DisplayServer.get_name() == "headless"


func _session_if_ready() -> Node:
    if _is_headless() or NetworkManager == null or NetworkManager.steam == null:
        return null
    var session: Node = NetworkManager.steam
    if not session.get("initialized") or not session.get("available"):
        return null
    return session


func _ensure_session() -> Node:
    var ready_session := _session_if_ready()
    if ready_session != null:
        return ready_session
    if _is_headless() or NetworkManager == null or NetworkManager.steam == null:
        return null
    if not NetworkManager.steam.ensure_ready():
        return null
    return NetworkManager.steam


func _on_combat_event(event: Dictionary) -> void:
    if str(event.get("type", "")) != "kill":
        return
    var target: Variant = event.get("target", null)
    if target is Node and is_instance_valid(target) and target.has_signal("boss_defeated"):
        refresh_achievements()


func _on_player_registered(_peer_id: int) -> void:
    _check_coop_achievement()
    if presence_state == "" or presence_state == "menu":
        set_presence_state("lobby")


func _on_steam_lobby_ready(_lobby_id: int) -> void:
    set_presence_state("lobby")


func _on_network_connected() -> void:
    _check_coop_achievement()
    set_presence_state("lobby")


func _on_game_started(_scene_path: String) -> void:
    var detail := str(GameState.selected_chapter) if GameState != null else ""
    set_presence_state("in_game", detail)
    refresh_achievements()


func _on_level_selected(config: Dictionary) -> void:
    var detail := str(config.get("chapter_id", ""))
    if config.get("is_boss_level", false):
        set_presence_state("boss", detail)
    else:
        set_presence_state("in_game", detail)
    refresh_achievements()


func _on_chapter_selected(chapter_id: String) -> void:
    if presence_state != "":
        set_presence_state(presence_state, chapter_id)


func _on_return_to_map() -> void:
    if NetworkManager != null and NetworkManager.is_network_active():
        set_presence_state("lobby", str(GameState.selected_chapter))
    else:
        set_presence_state("menu")
    refresh_achievements()


func _on_network_disconnected() -> void:
    set_presence_state("menu")


func _on_steam_availability_changed(available: bool, _detail: String) -> void:
    if available:
        _apply_presence()


func _apply_presence() -> void:
    if presence_state == "":
        return
    set_presence_state(presence_state, presence_detail)


func _poll_presence() -> void:
    var current := get_tree().current_scene
    if current == null:
        return
    var level_id_value: Variant = current.get("level_id")
    var in_battle: bool = level_id_value != null and str(level_id_value) != ""
    if in_battle:
        var chapter_value: Variant = current.get("chapter_id")
        var detail := str(chapter_value) if chapter_value != null else presence_detail
        var bosses := current.find_children("Boss_*", "", true, false)
        var boss_flag: Variant = current.get("is_boss_level")
        var boss_fight: bool = boss_flag == true or not bosses.is_empty()
        var next_state: String = "boss" if boss_fight else "in_game"
        if presence_state != next_state or presence_detail != detail:
            set_presence_state(next_state, detail)
        return
    if presence_state == "in_game" or presence_state == "boss":
        if NetworkManager != null and NetworkManager.is_network_active():
            set_presence_state("lobby", str(GameState.selected_chapter))
        else:
            set_presence_state("menu")


func _check_coop_achievement() -> void:
    var count := 0
    if NetworkManager != null:
        var players: Variant = NetworkManager.get("connected_players")
        if players is Array:
            count = players.size()
        if NetworkManager.steam != null:
            var members: Variant = NetworkManager.steam.call("get_members")
            if members is Array:
                count = maxi(count, members.size())
    if count >= 4:
        _unlock_if_new(ACH_COOP_4P)


func _progress_signature() -> String:
    var parts: Array[String] = []
    if Progression != null:
        parts.append(str(Progression.cleared_chapters.size()))
        parts.append(str(Progression.discovered_items.size()))
        parts.append(str(Progression.highest_cycle))
        parts.append(str(Progression.best_kills))
        parts.append(str(Progression.challenge_flags.size()))
        parts.append(str(Progression.unlocked_characters.size()))
    if MetaProgression != null:
        parts.append(str(MetaProgression.total_runs))
        parts.append(str(MetaProgression.lifetime_soul))
    return "|".join(parts)


static func is_known_achievement(achievement_id: String) -> bool:
    return ACHIEVEMENT_IDS.has(achievement_id)


func unlock_achievement(achievement_id: String) -> bool:
    var clean := achievement_id.strip_edges()
    if clean == "":
        return false
    var session := _ensure_session()
    if session == null:
        return false
    var unlocked: bool = session.unlock_achievement(clean)
    if unlocked:
        _unlocked_cache[clean] = true
    return unlocked


func is_achievement_unlocked(achievement_id: String) -> bool:
    var clean := achievement_id.strip_edges()
    if clean == "":
        return false
    var session := _ensure_session()
    if session == null:
        return false
    return session.is_achievement_unlocked(clean)


func _unlock_if_new(achievement_id: String) -> bool:
    if _unlocked_cache.get(achievement_id, false):
        return false
    var session := _ensure_session()
    if session == null:
        return false
    if session.is_achievement_unlocked(achievement_id):
        _unlocked_cache[achievement_id] = true
        return false
    if session.unlock_achievement(achievement_id):
        _unlocked_cache[achievement_id] = true
        return true
    return false


func refresh_achievements() -> int:
    var newly_unlocked := 0
    if Progression != null:
        var cleared := Progression.cleared_chapters.size()
        if cleared >= 1 and _unlock_if_new(ACH_FIRST_CLEAR):
            newly_unlocked += 1
        if cleared >= 3 and _unlock_if_new(ACH_BOSS_SLAYER):
            newly_unlocked += 1
        if _all_cleared(MAIN_CHAPTERS) and _unlock_if_new(ACH_CAMPAIGN_CLEAR):
            newly_unlocked += 1
        if _all_cleared(ALL_CHAPTERS) and _unlock_if_new(ACH_ALL_CHAPTERS):
            newly_unlocked += 1
        if Progression.unlocked_characters.size() >= 6 and _unlock_if_new(ACH_ALL_HEROES):
            newly_unlocked += 1
        if Progression.discovered_items.size() >= 10 and _unlock_if_new(ACH_RELIC_HUNTER):
            newly_unlocked += 1
        if Progression.discovered_items.size() >= 25 and _unlock_if_new(ACH_COLLECTOR):
            newly_unlocked += 1
        if (Progression.best_kills >= 100 or Progression.has_challenge("slayer_100")) \
                and _unlock_if_new(ACH_SLAYER_100):
            newly_unlocked += 1
        if Progression.highest_cycle >= 3 and _unlock_if_new(ACH_CYCLE_3):
            newly_unlocked += 1
        if Progression.challenge_flags.size() >= 5 and _unlock_if_new(ACH_CHALLENGE_MASTER):
            newly_unlocked += 1
    if MetaProgression != null and MetaProgression.total_runs >= 10 \
            and _unlock_if_new(ACH_VETERAN):
        newly_unlocked += 1
    return newly_unlocked


func _all_cleared(chapter_ids: Array) -> bool:
    if Progression == null:
        return false
    for chapter_id in chapter_ids:
        if not Progression.cleared_chapters.has(str(chapter_id)):
            return false
    return true


func save_cloud_file(file_name: String, bytes: PackedByteArray) -> bool:
    var session := _ensure_session()
    if session == null:
        return false
    return session.save_cloud_file(file_name, bytes)


func load_cloud_file(file_name: String) -> PackedByteArray:
    var session := _ensure_session()
    if session == null:
        return PackedByteArray()
    var data: Variant = session.load_cloud_file(file_name)
    if data is PackedByteArray:
        return data
    return PackedByteArray()


func cloud_file_exists(file_name: String) -> bool:
    var session := _ensure_session()
    if session == null:
        return false
    return session.cloud_file_exists(file_name)


func sync_save_file(local_path: String, cloud_name: String = "") -> bool:
    if local_path == "" or not FileAccess.file_exists(local_path):
        return false
    var bytes := FileAccess.get_file_as_bytes(local_path)
    if bytes.is_empty():
        return false
    var target_name := cloud_name if cloud_name != "" else local_path.get_file()
    return save_cloud_file(target_name, bytes)


func restore_save_file(
    local_path: String, cloud_name: String = "", overwrite: bool = false
) -> bool:
    if local_path == "":
        return false
    if not overwrite and FileAccess.file_exists(local_path):
        return false
    var source_name := cloud_name if cloud_name != "" else local_path.get_file()
    if not cloud_file_exists(source_name):
        return false
    var bytes := load_cloud_file(source_name)
    if bytes.is_empty():
        return false
    var file := FileAccess.open(local_path, FileAccess.WRITE)
    if file == null:
        return false
    file.store_buffer(bytes)
    file.close()
    _reload_runtime_state(local_path)
    return true


func sync_all_saves_to_cloud() -> int:
    var synced := 0
    for cloud_name in CLOUD_SAVE_FILES.keys():
        if sync_save_file(str(CLOUD_SAVE_FILES[cloud_name]), str(cloud_name)):
            synced += 1
    return synced


func restore_all_saves_from_cloud(overwrite: bool = false) -> int:
    var restored := 0
    for cloud_name in CLOUD_SAVE_FILES.keys():
        if restore_save_file(str(CLOUD_SAVE_FILES[cloud_name]), str(cloud_name), overwrite):
            restored += 1
    return restored


func _reload_runtime_state(local_path: String) -> void:
    if local_path == "user://settings.cfg" and GameSettings != null:
        if GameSettings.has_method("load_settings"):
            GameSettings.load_settings()
        if GameSettings.has_method("apply_all"):
            GameSettings.call_deferred("apply_all")
    elif local_path == "user://progression_save.cfg" and Progression != null:
        if Progression.has_method("load_progress"):
            Progression.load_progress()
    elif local_path == "user://meta_progression.cfg" and MetaProgression != null:
        if MetaProgression.has_method("load_meta"):
            MetaProgression.load_meta()


func _sync_known_saves_with_session(session: Node) -> void:
    for cloud_name in CLOUD_SAVE_FILES.keys():
        var local_path := str(CLOUD_SAVE_FILES[cloud_name])
        if not FileAccess.file_exists(local_path):
            continue
        var bytes := FileAccess.get_file_as_bytes(local_path)
        if bytes.is_empty():
            continue
        session.save_cloud_file(str(cloud_name), bytes)


func set_rich_presence(key: String, value: String) -> bool:
    var clean_key := key.strip_edges()
    if clean_key == "":
        return false
    var session := _ensure_session()
    if session == null:
        return false
    return session.set_rich_presence(clean_key, value)


func clear_rich_presence() -> void:
    presence_state = ""
    presence_detail = ""
    var session := _session_if_ready()
    if session == null:
        return
    session.clear_rich_presence()


func set_presence_state(state: String, detail: String = "") -> bool:
    var clean := state.strip_edges().to_lower()
    if not PRESENCE_STATES.has(clean):
        return false
    presence_state = clean
    presence_detail = detail
    var session := _ensure_session()
    if session == null:
        return false
    var status_text := str(PRESENCE_TEXT.get(clean, clean))
    var ok: bool = session.set_rich_presence("status", status_text)
    session.set_rich_presence("detail", detail)
    return ok
