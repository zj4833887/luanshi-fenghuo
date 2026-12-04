extends Node

## 场景级验证：正式战斗场景里必须真的有一块覆盖整个纵深带的地面，
## 而且换房后要重新贴合新的 Ground 尺寸与位置。
##
## 之前的回归只测了玩家 depth_offset 数值，所以「画面还是一条线」这种
## 纯视觉问题不会被发现。这里直接检查场景里地面层的存在、宽度、对齐。

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 4242)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 4:
        await get_tree().physics_frame

    var ground: Node = scene.get_node_or_null("Ground")
    _check("ground_exists", ground != null)
    if ground == null:
        _finish()
        return

    var floor_node: Node2D = ground.get_node_or_null("DepthFloor") as Node2D
    _check("depth_floor_exists", floor_node != null)
    if floor_node == null:
        _finish()
        return

    _check("depth_floor_under_ground", floor_node.get_parent() == ground)
    _check("depth_floor_behind_actors", floor_node.z_index <= -1000)

    var shape_node := ground.get_node_or_null("CollisionShape2D") as CollisionShape2D
    _check("ground_shape_present", shape_node != null and shape_node.shape is RectangleShape2D)
    if shape_node == null or not (shape_node.shape is RectangleShape2D):
        _finish()
        return
    var shape := shape_node.shape as RectangleShape2D

    # 碰撞体被房间管理器放大到整块纵深，地面视觉必须同宽，否则又变回一条线。
    var floor_width := float(floor_node.get("width"))
    _check(
        "depth_floor_matches_ground_width",
        absf(floor_width - shape.size.x) < 1.0,
        "floor=%.1f ground=%.1f" % [floor_width, shape.size.x]
    )
    _check("depth_band_is_deep", shape.size.y >= 600.0, "h=%.1f" % shape.size.y)
    _check("legacy_strip_hidden", _legacy_visual_hidden(ground))

    # 深度带必须真的画出来：底色四边形 + 5 条车辙 + 前后缘。
    # 底色改为 4 排顶点做纵向羽化，两端 alpha 归零，不再是硬切矩形。
    var base := floor_node.get_node_or_null("FloorBase") as Polygon2D
    _check("floor_base_drawn", base != null and base.polygon.size() >= 8)
    var feathered := false
    if base != null and base.vertex_colors.size() == base.polygon.size():
        feathered = base.vertex_colors[0].a <= 0.01 \
            and base.vertex_colors[base.vertex_colors.size() - 1].a <= 0.01
    _check("floor_base_feathered", feathered)
    _check("floor_has_ruts", floor_node.get_node_or_null("FloorRut_4") != null)
    _check("floor_has_back_edge", floor_node.get_node_or_null("FloorBackEdge") != null)
    _check("floor_has_front_edge", floor_node.get_node_or_null("FloorFrontEdge") != null)

    # 地面层要对齐碰撞体的顶边（步行线），不能悬空或埋进地里。
    var expected_y := -shape.size.y * 0.5
    _check(
        "depth_floor_sits_on_walk_line",
        absf(floor_node.position.y - expected_y) < 2.0,
        "y=%.1f expected=%.1f" % [floor_node.position.y, expected_y]
    )
    if base != null and base.polygon.size() == 4:
        var top_y := minf(base.polygon[0].y, base.polygon[1].y)
        var band := absf(base.polygon[2].y - top_y)
        _check("depth_band_height_on_screen", band >= 180.0, "band=%.1f" % band)

    # 换房后 Ground 会被移动和改宽，地面层必须跟着重新贴合。
    var rooms: Node = scene.get("room_manager")
    _check("room_manager_created", rooms != null)
    if rooms != null:
        var links: Array = rooms.call("current_node").get("links", [])
        if not links.is_empty():
            rooms.call("enter_node", int(links[0]))
            for _i in 90:
                await get_tree().physics_frame
                if not bool(rooms.get("is_transitioning")):
                    break
            var shape_after := (shape_node.shape as RectangleShape2D)
            _check(
                "floor_follows_room_width",
                absf(float(floor_node.get("width")) - shape_after.size.x) < 1.0,
                "floor=%.1f ground=%.1f" % [float(floor_node.get("width")), shape_after.size.x]
            )
            _check(
                "floor_follows_room_origin",
                absf(floor_node.position.y - (-shape_after.size.y * 0.5)) < 2.0,
                "y=%.1f" % floor_node.position.y
            )
            _check("floor_still_visible_after_swap", floor_node.is_visible_in_tree())

    scene.queue_free()
    await get_tree().process_frame
    _finish()

func _legacy_visual_hidden(ground: Node) -> bool:
    var legacy := ground.get_node_or_null("Visual") as CanvasItem
    if legacy == null:
        return true
    return not legacy.visible

func _check(label: String, ok: bool, detail: String = "") -> void:
    checks.append(label)
    if ok:
        print("RESULT %s:PASS" % label)
    else:
        failed += 1
        print("RESULT %s:FAIL %s" % [label, detail])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    get_tree().quit(1 if failed > 0 else 0)
