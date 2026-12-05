extends Node

## Diagnostic: finds which node paints the horizontal seam that cuts across the
## frame. Hides one full-width CanvasItem at a time and measures whether the
## hard row disappears, so the culprit is identified by measurement instead of
## by guessing at shaders.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var _scene: Node

func _ready() -> void:
    await get_tree().process_frame
    _scene = BATTLE.instantiate()
    _scene.set("chapter_id", "chapter1")
    _scene.set("level_id", "c1_camp")
    _scene.set("level_type", "battle")
    _scene.set("objective_type", "survive")
    _scene.set("is_boss_level", false)
    _scene.set("difficulty", 1)
    _scene.set("selected_character", "guanyu")
    get_tree().root.add_child(_scene)
    get_tree().current_scene = _scene
    await get_tree().create_timer(1.4).timeout
    # Freeze the fight so the camera stops breathing and the rows stay put.
    get_tree().paused = true
    await get_tree().process_frame

    var baseline := await _measure()
    print("DIAG baseline seams=", baseline)

    var candidates: Array = []
    _collect(_scene, candidates)
    print("DIAG candidates=", candidates.size())

    for node in candidates:
        var item := node as CanvasItem
        if item == null or not item.visible:
            continue
        item.visible = false
        var rows := await _measure()
        item.visible = true
        var name := str(_scene.get_path_to(item))
        if rows.size() < baseline.size():
            print("DIAG FIXED_BY %s  %s -> %s" % [name, baseline, rows])
        elif rows != baseline:
            print("DIAG changed %s  %s -> %s" % [name, baseline, rows])

    # Drill into the backdrop: the remaining seam survived hiding every other
    # full-width node, so it is painted by one of the parallax children.
    var root := _scene.get_node_or_null("BattleBackdrop/ParallaxRoot")
    if root != null:
        for child in root.get_children():
            var item := child as CanvasItem
            if item == null or not item.visible:
                continue
            item.visible = false
            var rows := await _measure()
            item.visible = true
            print("DIAG backdrop %s -> %s" % [child.name, rows])
    get_tree().paused = false
    get_tree().quit(0)

func _collect(node: Node, out: Array) -> void:
    for child in node.get_children():
        var item := child as CanvasItem
        if item != null:
            var rect := _rect_of(item)
            # Only full-width bands can paint a line across the whole frame.
            if rect.size.x >= 1200.0 and rect.size.y >= 40.0:
                out.append(item)
        _collect(child, out)

func _rect_of(item: CanvasItem) -> Rect2:
    if item is Control:
        var control := item as Control
        return Rect2(control.global_position, control.size)
    return Rect2(item.global_position - Vector2(800, 600), Vector2(1600, 900))

func _measure() -> Array:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var w := image.get_width()
    var h := image.get_height()
    var rows: Array = []
    for y in range(160, mini(h - 120, 780)):
        var total := 0.0
        var count := 0
        var hits := 0
        for x in range(int(w * 0.18), int(w * 0.86), 4):
            var a := image.get_pixel(x, y).get_luminance()
            var b := image.get_pixel(x, y + 1).get_luminance()
            var d := absf(a - b) * 255.0
            total += d
            count += 1
            if d > 6.0:
                hits += 1
        if count > 0 and float(hits) / float(count) > 0.5:
            rows.append(y)
    return rows
