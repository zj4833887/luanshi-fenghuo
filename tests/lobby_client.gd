extends Node

const LOBBY := preload("res://game/scenes/network/network_lobby.tscn")
const PORT := 24933

var tree: SceneTree
var lobby: Node
var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    var error := NetworkManager.join_game("127.0.0.1", PORT)
    print("LOBBY_CLIENT_JOIN error=%d" % error)
    if error != OK:
        _finish()
        return
    lobby = LOBBY.instantiate()
    tree.root.add_child(lobby)
    tree.current_scene = lobby

    var joined := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() >= 2
    , 20.0)
    _check("lobby_joined", joined)
    var last_scene := ""
    var last_peer := ""
    var elapsed := 0.0
    while elapsed < 25.0:
        var current := tree.current_scene
        var current_path := "" if current == null else current.scene_file_path
        var peer := str(multiplayer.multiplayer_peer)
        if current_path != last_scene or peer != last_peer:
            print("LOBBY_CLIENT_TRACE scene=%s peer=%s" % [current_path, peer])
            last_scene = current_path
            last_peer = peer
        var in_battle := current != null \
            and current.scene_file_path == "res://game/scenes/environment/test_plain.tscn" \
            and NetworkManager.are_all_clients_ready() \
            and get_tree().get_nodes_in_group("players").size() >= 2
        if in_battle:
            break
        await tree.create_timer(0.1).timeout
        elapsed += 0.1
    var current := tree.current_scene
    var battle_ready := current != null \
        and current.scene_file_path == "res://game/scenes/environment/test_plain.tscn" \
        and NetworkManager.are_all_clients_ready() \
        and get_tree().get_nodes_in_group("players").size() >= 2
    _check("lobby_battle_started", battle_ready)
    _check("battle_ready_not_timeout", not NetworkManager.battle_ready_timed_out)
    if current != null and current.scene_file_path == "res://game/scenes/environment/test_plain.tscn":
        _check("client_level_followed", str(current.level_id) == "c1_camp")
        _check("client_chapter_followed", str(current.chapter_id) == "chapter1")
    _finish()

func _wait_until(predicate: Callable, timeout: float) -> bool:
    var elapsed := 0.0
    while elapsed < timeout:
        if predicate.call():
            return true
        await tree.create_timer(0.1).timeout
        elapsed += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    print("LOBBY_CLIENT_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("LOBBY_CLIENT_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
