extends Node

## Diagnostic: prints where each painted plate and ground band actually lands on
## screen, so horizontal seams can be traced to a specific node instead of
## guessed at.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

func _ready() -> void:
    await get_tree().process_frame
    var scene: Node = BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.6).timeout

    var player: Node = scene.get("player")
    var camera := player.get_node("Camera2D") as Camera2D
    var vp := get_viewport().get_visible_rect().size
    var zoom := camera.zoom.x
    var center := camera.get_screen_center_position()
    print("DIAG viewport=%s zoom=%.3f cam_center=%s player_y=%.1f" % [vp, zoom, center, player.global_position.y])

    var root := scene.get_node_or_null("BattleBackdrop/ParallaxRoot")
    if root == null:
        for child in scene.get_children():
            print("DIAG child ", child.name, " ", child.get_class())
        print("DIAG no ParallaxRoot")
        get_tree().quit(1)
        return
    for child in root.get_children():
        if child is TextureRect:
            var tr := child as TextureRect
            var tex_size := Vector2.ZERO
            if tr.texture != null:
                tex_size = tr.texture.get_size()
            print("DIAG layer %s pos=%s size=%s tex=%s visible=%s" % [
                tr.name, tr.position, tr.size, tex_size, tr.visible])
        elif child is ColorRect:
            var cr := child as ColorRect
            print("DIAG color %s pos=%s size=%s" % [cr.name, cr.position, cr.size])

    # Isolate each painted plate so any hard row can be attributed to the exact
    # layer that draws it.
    var plates := ["Layer_Sky", "Layer_Far", "Layer_Mid", "Layer_Near", "Layer_Fore"]
    for keep in plates:
        for child in root.get_children():
            if child is CanvasItem:
                var is_plate := str(child.name).begins_with("Layer_")
                (child as CanvasItem).visible = (str(child.name) == keep) if is_plate else false
        await get_tree().process_frame
        await get_tree().process_frame
        await _shot("iso_%s" % keep)
    get_tree().quit(0)

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var dir := ProjectSettings.globalize_path("res://tests/artifacts")
    DirAccess.make_dir_recursive_absolute(dir)
    image.save_png(dir.path_join("%s.png" % label))
    print("SHOT %s" % label)
