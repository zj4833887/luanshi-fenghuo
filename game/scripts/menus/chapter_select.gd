extends Control

const CAMPAIGN_MAP_SCENE := preload("res://game/scenes/menus/campaign_map.tscn")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    var any_unlocked := false
    for chapter_id in LevelDatabase.get_chapter_ids():
        if not Progression.is_chapter_unlocked(chapter_id):
            continue
        any_unlocked = true
        var chapter := LevelDatabase.get_chapter(chapter_id)
        var button := Button.new()
        button.text = chapter["name"]
        button.pressed.connect(_on_chapter_selected.bind(chapter_id))
        options_box.add_child(button)
    if not any_unlocked:
        status_label.text = "暂无已解锁章节"

func _on_chapter_selected(chapter_id: String) -> void:
    GameState.selected_chapter = chapter_id
    if NetworkManager.is_network_active():
        if not NetworkManager.is_host:
            status_label.text = "只有房主可以选择章节"
            return
        NetworkManager.broadcast_chapter_selection(chapter_id)
    var map := CAMPAIGN_MAP_SCENE.instantiate()
    if map.has_method("set_chapter"):
        map.set_chapter(chapter_id)
    else:
        map.set("chapter_id", chapter_id)
    get_tree().root.add_child(map)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = map
