extends Node

const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")

var _checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1"]
    Progression.chapter_layer_progress.clear()

    var chapter_screen := CHAPTER_SELECT.instantiate()
    get_tree().root.add_child(chapter_screen)
    get_tree().current_scene = chapter_screen
    await get_tree().process_frame
    await get_tree().process_frame

    var chapter_buttons := _find_buttons(chapter_screen)
    _check("chapter_buttons", chapter_buttons.size() > 0)
    if chapter_buttons.is_empty():
        _finish()
        return
    chapter_buttons[0].pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().create_timer(0.2).timeout

    var map := get_tree().current_scene
    _check("campaign_map_loaded", map != null and map.name == "CampaignMap")
    var map_buttons := _find_buttons(map) if map != null else []
    _check("level_buttons", map_buttons.size() > 0)
    if map_buttons.is_empty():
        _finish()
        return

    map_buttons[0].pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().create_timer(0.6).timeout

    var battle := get_tree().current_scene
    _check("battle_loaded", battle != null and battle.name == "TestPlain")
    if battle == null:
        _finish()
        return
    _check("battle_player", battle.get("player") != null)
    _check("battle_objective", battle.get("objective_manager") != null)
    var spawner := battle.get_node_or_null("EnemySpawner")
    # 波次导演接管后会把旧刷怪器的 physics_process 关掉，因此这里只断言
    # “有东西负责出怪”：要么旧刷怪器在跑，要么波次导演已挂上。
    var wave_director := battle.get_node_or_null("WaveDirector")
    var spawner_live := spawner != null and spawner.is_physics_processing()
    var director_live := wave_director != null and wave_director.get("_waves") != null \
        and (wave_director.get("_waves") as Array).size() > 0
    _check("battle_spawner", spawner != null and (spawner_live or director_live))
    var player: Node = battle.get("player")
    if player != null:
        _check("battle_camera", player.get_node_or_null("Camera2D") != null)
    _check("battle_hud", battle.get_node_or_null("HUD") != null)
    _finish()

func _find_buttons(root: Node) -> Array[Button]:
    var result: Array[Button] = []
    if root == null:
        return result
    for child in root.get_children():
        if child is Button and not child.disabled:
            result.append(child)
        result.append_array(_find_buttons(child))
    return result

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var text := " ".join(_checks)
    print("RESULT " + text)
    get_tree().quit(1 if "FAIL" in text else 0)
