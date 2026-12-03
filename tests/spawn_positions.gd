extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const GROUND_Y := 670.0

var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    await _run_level(false)
    await _run_level(true)
    print("RESULT " + " ".join(checks))
    get_tree().quit(1 if "FAIL" in " ".join(checks) else 0)

func _run_level(boss: bool) -> void:
    var scene := BATTLE.instantiate()
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", boss)
    scene.set("chapter_id", "chapter1")
    scene.set("return_map_path", "res://game/scenes/menus/main_menu.tscn")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().create_timer(0.5).timeout

    var label := "boss" if boss else "normal"
    for prop in get_tree().get_nodes_in_group("world_props"):
        _check("%s_prop_%s_on_screen" % [label, prop.name], prop.global_position.y < 900.0 and prop.global_position.y > -200.0)
    var player: Node = scene.get("player")
    _check("%s_player_on_ground" % label, absf(player.global_position.y - GROUND_Y) < 90.0)

    if boss:
        var platform: Node = scene.get("_point_general_platform")
        _check("boss_platform_spawned", platform != null)
        if platform != null:
            _check("boss_platform_position", absf(platform.global_position.y - 620.0) < 40.0)
    scene.queue_free()
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])
