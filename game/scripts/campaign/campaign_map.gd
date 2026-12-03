extends Control

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

const TEST_SCENE := preload("res://game/scenes/environment/test_plain.tscn")

@export var chapter_id: String = "chapter1"

var current_layer: int = 0
var _seed_rng := RandomNumberGenerator.new()
var _selection_pending: bool = false

@onready var title_label: Label = $TitleLabel
@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    if not NetworkManager.level_selected.is_connected(_on_network_level_selected):
        NetworkManager.level_selected.connect(_on_network_level_selected)
    if not NetworkManager.chapter_selected.is_connected(_on_network_chapter_selected):
        NetworkManager.chapter_selected.connect(_on_network_chapter_selected)
    if not NetworkManager.chapter_progress_synced.is_connected(_on_chapter_progress_synced):
        NetworkManager.chapter_progress_synced.connect(_on_chapter_progress_synced)
    if not NetworkManager.run_seed_synced.is_connected(_on_run_seed_synced):
        NetworkManager.run_seed_synced.connect(_on_run_seed_synced)
    if not NetworkManager.reconnect_succeeded.is_connected(_on_reconnect_succeeded):
        NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    if GameState.run_seed == 0:
        GameState.begin_run()
    if current_layer == 0:
        current_layer = Progression.get_chapter_layer(chapter_id)
    if current_layer >= LevelDatabase.get_chapter(chapter_id).get("layers", []).size():
        current_layer = 0
    _selection_pending = false
    _seed_rng.seed = GameState.run_seed + hash(chapter_id) + current_layer * 7919
    _show_layer()

func set_chapter(value: String) -> void:
    chapter_id = value
    GameState.selected_chapter = value
    if is_inside_tree():
        current_layer = Progression.get_chapter_layer(chapter_id)
        _show_layer()

func _show_layer() -> void:
    for child in options_box.get_children():
        child.queue_free()

    if not Progression.is_chapter_unlocked(chapter_id):
        status_label.text = "章节未解锁"
        options_box.add_child(_create_chapter_switcher())
        return

    var chapter := LevelDatabase.get_chapter(chapter_id)
    if chapter.is_empty():
        status_label.text = "未找到章节"
        return

    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        status_label.text = "等待房主选择关卡…"
        options_box.add_child(_create_waiting_label())
        return

    var layers: Array = chapter["layers"]
    if current_layer >= layers.size():
        status_label.text = "章节完成"
        return

    var cycle_text := ""
    if GameState.cycle_count > 0:
        cycle_text = " · 轮回 %d" % GameState.cycle_count
    if current_layer == 0 and Progression.cleared_chapters.has(chapter_id):
        status_label.text = "本章已通关 ｜ 可重打或进入轮回"
    else:
        status_label.text = "种子 %d ｜ 选择下一战" % GameState.run_seed
    title_label.text = "%s - 第 %d 层%s" % [chapter["name"], current_layer + 1, cycle_text]

    for level in layers[current_layer]:
        if level["type"] == "curse_altar":
            continue
        var button := Button.new()
        button.text = "%s（%s）" % [level["name"], _get_type_display(level["type"])]
        button.pressed.connect(_on_level_selected.bind(level))
        options_box.add_child(button)
    if current_layer == layers.size() - 1:
        var curse_button := Button.new()
        curse_button.text = "血祭祭坛（Boss 前可选诅咒）"
        curse_button.pressed.connect(_on_curse_altar_selected)
        options_box.add_child(curse_button)
    if Progression.has_challenge("all_main_chapters"):
        var cycle_button := Button.new()
        cycle_button.text = "进入轮回 +%d（通关全部主线后解锁）" % (GameState.cycle_count + 1)
        cycle_button.pressed.connect(_on_cycle_pressed)
        options_box.add_child(cycle_button)
    if NetworkManager.is_network_active():
        var chapter_button := Button.new()
        chapter_button.text = "切换章节（房主）"
        chapter_button.pressed.connect(_on_open_chapter_selector)
        options_box.add_child(chapter_button)

func _create_waiting_label() -> Label:
    var label := Label.new()
    label.text = "房主正在选择下一战"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label

func _create_chapter_switcher() -> Button:
    var button := Button.new()
    button.text = "切换到已解锁章节"
    button.pressed.connect(_on_open_chapter_selector)
    return button

func _on_open_chapter_selector() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        return
    get_tree().change_scene_to_file("res://game/scenes/menus/chapter_select.tscn")

func _get_type_display(type: String) -> String:
    match type:
        "battle": return "战斗"
        "event": return "事件"
        "rest": return "休整"
        "curse_altar": return "祭坛"
        "boss": return "Boss"
    return "关卡"

func _on_level_selected(level: Dictionary) -> void:
    if _selection_pending:
        return
    _selection_pending = true
    var config := {
        "level_id": str(level["id"]),
        "chapter_id": chapter_id,
        "objective_type": str(level.get("objective", "survive")),
        "difficulty": GameState.selected_difficulty,
        "is_boss_level": level["type"] == "boss",
        "is_curse_altar": level["type"] == "curse_altar",
        "selected_character": GameState.selected_character,
        "run_seed": GameState.run_seed,
        "cycle_count": GameState.cycle_count,
        "map_layer": current_layer
    }
    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            NetworkManager.broadcast_level_selection(config)
            _start_level.call_deferred(config)
        return
    _start_level(config)

func _on_network_level_selected(config: Dictionary) -> void:
    _start_level(config)

func _on_network_chapter_selected(next_chapter: String) -> void:
    if NetworkManager.is_host or next_chapter == chapter_id:
        return
    set_chapter(next_chapter)
    current_layer = Progression.get_chapter_layer(chapter_id)
    _show_layer()

func _on_chapter_progress_synced(synced_chapter: String, layer: int) -> void:
    if NetworkManager.is_host or synced_chapter != chapter_id:
        return
    current_layer = layer
    _show_layer()

func _on_run_seed_synced(_seed_value: int, _cycle: int) -> void:
    if NetworkManager.is_host:
        return
    Progression.chapter_layer_progress.clear()
    current_layer = 0
    _show_layer()

func _on_reconnect_succeeded() -> void:
    if NetworkManager.is_host:
        return
    _selection_pending = false
    current_layer = Progression.get_chapter_layer(chapter_id)
    _show_layer()

func _start_level(config: Dictionary) -> void:
    var instance := TEST_SCENE.instantiate()
    instance.set("level_id", config["level_id"])
    instance.set("chapter_id", config["chapter_id"])
    instance.set("objective_type", config["objective_type"])
    instance.set("difficulty", config["difficulty"])
    instance.set("is_boss_level", config["is_boss_level"])
    instance.set("is_curse_altar", config["is_curse_altar"])
    instance.set("selected_character", config["selected_character"])
    instance.set("run_seed", config["run_seed"])
    instance.set("cycle_count", config["cycle_count"])
    instance.set("map_layer", config["map_layer"])
    instance.set("return_map_path", scene_file_path)
    GameState.run_seed = instance.get("run_seed")
    GameState.cycle_count = instance.get("cycle_count")
    var previous := get_tree().current_scene
    get_tree().root.add_child(instance)
    get_tree().current_scene = instance
    if previous != null and is_instance_valid(previous):
        previous.queue_free()

func _on_curse_altar_selected() -> void:
    if _selection_pending:
        return
    _selection_pending = true
    var config := {
        "level_id": "%s_altar_cycle%d" % [chapter_id, GameState.cycle_count],
        "chapter_id": chapter_id,
        "objective_type": "altar",
        "difficulty": GameState.selected_difficulty,
        "is_boss_level": false,
        "is_curse_altar": true,
        "selected_character": GameState.selected_character,
        "run_seed": GameState.run_seed,
        "cycle_count": GameState.cycle_count,
        "map_layer": current_layer
    }
    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            NetworkManager.broadcast_level_selection(config)
            _start_level.call_deferred(config)
        return
    _start_level(config)

func _on_cycle_pressed() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        return
    GameState.next_cycle()
    NetworkManager.sync_run_seed(GameState.run_seed, GameState.cycle_count)
    Progression.reset_chapter_layers()
    Progression.unlock_challenge("cycle_%d" % GameState.cycle_count)
    Progression.save_progress()
    current_layer = 0
    _show_layer()
