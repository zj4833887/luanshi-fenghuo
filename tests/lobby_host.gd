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
    var error := NetworkManager.host_game(PORT)
    print("LOBBY_HOST_START error=%d" % error)
    if error != OK:
        _finish()
        return
    Progression.chapter_layer_progress.erase("chapter1")
    GameState.selected_chapter = "chapter1"
    GameState.selected_difficulty = 1
    lobby = LOBBY.instantiate()
    tree.root.add_child(lobby)
    tree.current_scene = lobby

    var joined := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() >= 2
    , 20.0)
    _check("lobby_client_joined", joined)
    if joined:
        NetworkManager.start_game("res://game/scenes/menus/campaign_map.tscn")
    var map_ready := await _wait_until(func() -> bool:
        var current := tree.current_scene
        return current != null \
            and current.scene_file_path == "res://game/scenes/menus/campaign_map.tscn"
    , 15.0)
    _check("lobby_map_started", map_ready)
    if map_ready:
        var map: Node = tree.current_scene
        var level_button: Button = null
        for child in map.get_node("OptionsBox").get_children():
            if child is Button:
                level_button = child
                break
        _check("host_level_buttons", level_button != null)
        if level_button != null:
            level_button.pressed.emit()
    var battle_ready := await _wait_until(func() -> bool:
        var current := tree.current_scene
        return current != null and current.scene_file_path == "res://game/scenes/environment/test_plain.tscn" \
            and get_tree().get_nodes_in_group("players").size() >= 2
    , 25.0)
    _check("lobby_battle_started", battle_ready)
    _check("battle_ready_gate", NetworkManager.are_all_clients_ready())
    _check("battle_ready_not_timeout", not NetworkManager.battle_ready_timed_out)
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
    print("LOBBY_HOST_CHECK %s %s" % [label, "PASS" if passed else "FAIL"])
    checks.append(label if passed else label + ":FAIL")

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("LOBBY_HOST_RESULT %s" % ("PASS" if failed == 0 else "FAIL"))
    tree.quit(0 if failed == 0 else 1)
