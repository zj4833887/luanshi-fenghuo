extends Node

## Headless helper used only while capturing the lobby screenshot.

const LOBBY := preload("res://game/scenes/network/network_lobby.tscn")
const PORT := 24956

func _ready() -> void:
    await get_tree().process_frame
    var error := NetworkManager.join_game("127.0.0.1", PORT)
    print("LOBBY_CAPTURE_CLIENT error=%d" % error)
    if error != OK:
        get_tree().quit(1)
        return
    var lobby := LOBBY.instantiate()
    get_tree().root.add_child(lobby)
    get_tree().current_scene = lobby
    await get_tree().create_timer(22.0).timeout
    get_tree().quit(0)
