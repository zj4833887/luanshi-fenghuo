extends Node

## Steam 传输层冒烟：无 Steam 客户端时必须明确失败并保留 ENet 回退。
## 有 Steam 客户端时额外验证 Lobby 创建与成员读取。

const MAIN_MENU := preload("res://game/scenes/menus/main_menu.tscn")

var checks: Array[String] = []


func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    _check("steam_class_registered", ClassDB.class_exists("Steam"))
    _check("steam_peer_class_registered", ClassDB.class_exists("SteamMultiplayerPeer"))
    _check("steam_app_id_480", _read_app_id() == "480")
    _check("network_manager_has_steam", NetworkManager.steam != null)
    _check("default_transport_enet", NetworkManager.transport_mode == "enet")

    var menu := MAIN_MENU.instantiate()
    get_tree().root.add_child(menu)
    get_tree().current_scene = menu
    await get_tree().process_frame
    _check("menu_steam_host_button", menu.get_node_or_null("LeftColumn/MenuBox/SteamHostButton") != null)
    _check("menu_steam_rooms_button", menu.get_node_or_null("LeftColumn/MenuBox/SteamRoomsButton") != null)

    var menu_script := menu.get_script() as GDScript
    _check("menu_has_steam_host_handler", menu_script != null and menu.has_method("_on_steam_host_pressed"))
    _check("menu_has_steam_rooms_handler", menu_script != null and menu.has_method("_on_steam_rooms_pressed"))

    var manager_source := FileAccess.get_file_as_string("res://game/scripts/network/network_manager.gd")
    _check("manager_host_steam_room", manager_source.contains("func host_steam_room"))
    _check("manager_join_steam_lobby", manager_source.contains("func join_steam_lobby"))
    _check("manager_request_steam_rooms", manager_source.contains("func request_steam_rooms"))
    _check("manager_steam_reconnect", manager_source.contains("_attempt_steam_reconnect"))
    _check("manager_steam_peer_used", manager_source.contains("SteamMultiplayerPeer.new()"))
    _check("manager_enet_kept", manager_source.contains("ENetMultiplayerPeer.new()"))

    var lobby_source := FileAccess.get_file_as_string("res://game/scripts/network/network_lobby.gd")
    _check("lobby_invite_button", lobby_source.contains("邀请 Steam 好友"))
    _check("lobby_marks_in_game", lobby_source.contains("steam_set_state(\"in_game\")"))

    var session_source := FileAccess.get_file_as_string("res://game/scripts/network/steam_session.gd")
    _check("session_public_lobby_filter", session_source.contains("addRequestLobbyListFilterSlotsAvailable"))
    _check("session_invite_overlay", session_source.contains("activateGameOverlayInviteDialog"))
    _check("session_version_filter", session_source.contains("KEY_VERSION"))
    _check("session_join_requested", session_source.contains("join_requested"))

    # 没有运行中的 Steam 客户端时，建房必须失败且不污染当前 peer。
    if not NetworkManager.is_steam_available():
        var failed := [false]
        var on_failed := func(_reason: String) -> void: failed[0] = true
        NetworkManager.steam_failed.connect(on_failed)
        var error := NetworkManager.host_steam_room("测试房", "chapter1", 0, true)
        await get_tree().process_frame
        NetworkManager.steam_failed.disconnect(on_failed)
        _check("host_without_steam_fails_cleanly", error != OK and failed[0])
        _check("enet_still_active_after_failure", NetworkManager.transport_mode == "enet")
    else:
        await _check_live_lobby()

    _finish()

## With a Steam client running, actually create a friends-only lobby, confirm the
## host is listed as a member, then leave cleanly. This is the branch that
## catches wrong GodotSteam call signatures which source-grep checks cannot.
func _check_live_lobby() -> void:
    var created_id := [0]
    var failure := [""]
    var on_created := func(lobby_id: int) -> void: created_id[0] = lobby_id
    var on_failed := func(reason: String) -> void: failure[0] = reason
    NetworkManager.steam_lobby_ready.connect(on_created)
    NetworkManager.steam_failed.connect(on_failed)
    var error := NetworkManager.host_steam_room("联机冒烟房", "chapter1", 0, false)
    _check("live_host_request_accepted", error == OK)
    var waited := 0.0
    while created_id[0] == 0 and failure[0] == "" and waited < 15.0:
        await get_tree().create_timer(0.25).timeout
        waited += 0.25
    if created_id[0] != 0:
        # Let Steam's follow-up lobby_joined callback arrive; the host must not
        # mistake it for a client join and overwrite its peer.
        await get_tree().create_timer(0.5).timeout
    NetworkManager.steam_lobby_ready.disconnect(on_created)
    NetworkManager.steam_failed.disconnect(on_failed)
    if failure[0] != "":
        print("INFO steam live failure: %s" % failure[0])
    _check("live_lobby_created", created_id[0] != 0)
    if created_id[0] == 0:
        return
    _check("live_host_no_spurious_join_failure", failure[0] == "")
    _check("live_host_flag", NetworkManager.is_host)
    var members: Array = NetworkManager.steam.call("get_members")
    _check("live_lobby_has_host_member", members.size() >= 1)
    _check("live_transport_mode_steam", NetworkManager.transport_mode == "steam")
    NetworkManager.leave_game()
    await get_tree().process_frame
    _check("live_lobby_cleared_after_leave", NetworkManager.steam_lobby_id == 0)


func _read_app_id() -> String:
    var path := ProjectSettings.globalize_path("res://steam_appid.txt")
    if not FileAccess.file_exists(path):
        return ""
    return FileAccess.get_file_as_string(path).strip_edges()


func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])


func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(1 if "FAIL" in summary else 0)
