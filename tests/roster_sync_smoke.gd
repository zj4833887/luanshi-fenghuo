extends Node

var _checks: Array[String] = []
var _failed: int = 0
var _registered: Array[int] = []
var _removed: Array[int] = []

func _ready() -> void:
    await get_tree().process_frame
    NetworkManager.player_registered.connect(_on_registered)
    NetworkManager.player_removed.connect(_on_removed)
    NetworkManager._reset_to_offline_peer()
    NetworkManager.connected_players.clear()

    _check("reset_revision_zero", int(NetworkManager.get("_player_list_revision")) == 0)
    NetworkManager._sync_player_list([1, 2001, 2002, 2003], 7)
    _check("newest_roster_applied", NetworkManager.connected_players == [1, 2001, 2002, 2003])
    _check("newest_registration_events", _registered.size() == 4)

    _registered.clear()
    _removed.clear()
    NetworkManager._sync_player_list([1, 2001, 2002], 6)
    _check("stale_roster_ignored", NetworkManager.connected_players == [1, 2001, 2002, 2003])
    _check("stale_roster_no_events", _registered.is_empty() and _removed.is_empty())

    NetworkManager._sync_player_list([1, 2001, 2002], 8)
    _check("reconnect_leave_applied", NetworkManager.connected_players == [1, 2001, 2002])
    _check("reconnect_leave_event", _removed == [2003])

    _registered.clear()
    _removed.clear()
    NetworkManager._sync_player_list([1, 2001, 2002, 3001], 9)
    _check("reconnect_join_applied", NetworkManager.connected_players == [1, 2001, 2002, 3001])
    _check("reconnect_join_event", _registered == [3001])

    NetworkManager._reset_to_offline_peer()
    NetworkManager.connected_players.clear()
    _check("offline_reset_revision", int(NetworkManager.get("_player_list_revision")) == 0)
    NetworkManager._sync_player_list([1, 4001], 2)
    _check("new_session_accepts_lower_revision",
        NetworkManager.connected_players == [1, 4001])

    NetworkManager.connected_players.clear()
    _finish()

func _on_registered(peer_id: int) -> void:
    _registered.append(peer_id)

func _on_removed(peer_id: int) -> void:
    _removed.append(peer_id)

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    get_tree().quit(0 if _failed == 0 else 1)
