extends Node

## Windowed capture for the 4.2 theme pass: every menu screen with its focus
## ring visible so layout drift or clipped text is easy to spot.

const MAIN_MENU := preload("res://game/scenes/menus/main_menu.tscn")
const DIFFICULTY_SELECT := preload("res://game/scenes/menus/difficulty_select.tscn")
const CHARACTER_SELECT := preload("res://game/scenes/menus/character_select.tscn")
const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")
const SETTINGS_PANEL := preload("res://game/scenes/ui/settings_panel.tscn")
const PAUSE_MENU := preload("res://game/scenes/ui/pause_menu.tscn")
const RESULT_V2 := preload("res://game/scenes/ui/result_screen_v2.tscn")
const CODEX_SCREEN := preload("res://game/scenes/menus/codex_screen.tscn")


func _ready() -> void:
    await get_tree().process_frame
    GameSettings.set_language("zh")
    Progression.unlocked_chapters.assign(["chapter1", "chapter2", "chapter3"])
    Progression.unlocked_difficulty = 3

    await _capture("theme_01_main_menu", MAIN_MENU)
    await _capture("theme_02_difficulty", DIFFICULTY_SELECT)
    await _capture("theme_03_character_select", CHARACTER_SELECT)
    await _capture("theme_04_chapter_select", CHAPTER_SELECT)
    await _capture("theme_05_campaign_map", CAMPAIGN_MAP)
    await _capture("theme_06_settings", SETTINGS_PANEL)
    await _capture("theme_07_pause", PAUSE_MENU)
    await _capture("theme_08_result_v2", RESULT_V2)
    await _capture("theme_09_codex", CODEX_SCREEN)

    print("CAPTURE_THEME_DONE")
    get_tree().quit(0)


func _capture(label: String, packed: PackedScene) -> void:
    var screen := packed.instantiate()
    match label:
        "theme_05_campaign_map":
            screen.set("chapter_id", "chapter1")
        "theme_06_settings":
            screen.visible = true
        "theme_08_result_v2":
            screen.set("auto_demo", false)
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    match label:
        "theme_06_settings":
            screen.call("open")
        "theme_07_pause":
            screen.visible = true
            var resume := screen.get_node_or_null(
                "CenterContainer/PauseBox/ResumeButton"
            ) as Button
            if resume != null:
                resume.grab_focus()
        "theme_08_result_v2":
            var rewards: Array = screen.get_script().get_script_constant_map().get(
                "DEMO_REWARDS", []
            )
            screen.call("show_result", true, 12, 340, rewards, 860, 307.0)
            await get_tree().create_timer(0.75).timeout
    for _i in 4:
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    var path := "res://tests/artifacts/%s.png" % label
    DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path("res://tests/artifacts")
    )
    image.save_png(ProjectSettings.globalize_path(path))
    print("SHOT %s" % label)
    screen.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
