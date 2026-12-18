extends Node

## Diagnostic capture: hosts an ENet lobby, waits for two headless clients to
## join, and saves the real lobby screen for the Steam store screenshot set.

const LOBBY := preload("res://game/scenes/network/network_lobby.tscn")
const PORT := 24956

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = [
        "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
        "hidden_nazhong", "hidden_beimang",
    ]
    GameState.selected_chapter = "chapter1"
    GameState.selected_difficulty = 1
    var error := NetworkManager.host_game(PORT)
    if error != OK:
        print("CAPTURE_LOBBY_HOST_ERROR=%d" % error)
        get_tree().quit(1)
        return
    var lobby := LOBBY.instantiate()
    get_tree().root.add_child(lobby)
    get_tree().current_scene = lobby
    var waited := 0.0
    while waited < 30.0 and NetworkManager.connected_players.size() < 4:
        await get_tree().create_timer(0.1).timeout
        waited += 0.1
    await get_tree().create_timer(1.5).timeout
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        print("CAPTURE_LOBBY_NO_IMAGE")
        get_tree().quit(1)
        return
    DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path("res://tests/artifacts")
    )
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/lobby.png"))
    print("SHOT lobby players=%d" % NetworkManager.connected_players.size())
    get_tree().quit(0)
