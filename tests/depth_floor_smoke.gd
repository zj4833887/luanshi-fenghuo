extends Node

## 验证程序化 2.5D 地面：节点结构、深度映射、层级、幂等重建和车辙透明度。

const DepthFloorScript := preload("res://game/scripts/environment/depth_floor.gd")

var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame

    var floor_node: Node2D = DepthFloorScript.new() as Node2D
    _check("node_created", floor_node != null)
    if floor_node == null:
        _finish()
        return

    add_child(floor_node)
    await get_tree().process_frame

    _check("node_is_node2d", floor_node is Node2D)
    # Actors sit at z = int(depth_offset) which goes as low as -230, so the
    # floor must be far below that band instead of a small negative offset.
    _check("z_index", floor_node.z_index <= -1000, "z_index=%d" % floor_node.z_index)

    _check("floor_base_exists", floor_node.get_node_or_null("FloorBase") != null)
    _check("floor_back_edge_exists", floor_node.get_node_or_null("FloorBackEdge") != null)
    _check("floor_front_edge_exists", floor_node.get_node_or_null("FloorFrontEdge") != null)
    _check("floor_gradient_exists", floor_node.get_node_or_null("FloorGradient") != null)

    var front_y: float = float(floor_node.call("depth_to_local_y", 150.0))
    var back_y: float = float(floor_node.call("depth_to_local_y", -150.0))
    _check("depth_to_local_y_front", absf(front_y - 123.0) < 0.01, "y=%.4f" % front_y)
    _check("depth_to_local_y_back", absf(back_y + 123.0) < 0.01, "y=%.4f" % back_y)

    var child_count_before: int = floor_node.get_child_count()
    floor_node.call("rebuild")
    floor_node.call("rebuild")
    var child_count_after: int = floor_node.get_child_count()
    _check(
        "rebuild_idempotent",
        child_count_before == child_count_after,
        "before=%d after=%d" % [child_count_before, child_count_after]
    )

    var base := floor_node.get_node_or_null("FloorBase") as Polygon2D
    _check(
        "floor_base_polygon",
        base != null and base.polygon.size() >= 4,
        "polygon_size=%d" % (base.polygon.size() if base != null else -1)
    )

    var valid_rut_alphas := 0
    for index in 5:
        var rut_name := "FloorRut_%d" % index
        var rut := floor_node.get_node_or_null(rut_name)
        _check("%s_exists" % rut_name, rut != null)
        if rut == null:
            continue

        var alpha := _visual_alpha(rut)
        var in_range := alpha >= 0.05 and alpha <= 0.25
        if in_range:
            valid_rut_alphas += 1
        _check("%s_alpha" % rut_name, in_range, "alpha=%.3f" % alpha)

    _check(
        "floor_rut_alpha_count",
        valid_rut_alphas >= 5,
        "valid=%d" % valid_rut_alphas
    )

    _finish()

func _visual_alpha(node: Node) -> float:
    var color_alpha := 1.0
    if node is Line2D:
        color_alpha = (node as Line2D).default_color.a
    elif node is Polygon2D:
        color_alpha = (node as Polygon2D).color.a

    var modulate_alpha := 1.0
    var canvas_item := node as CanvasItem
    if canvas_item != null:
        modulate_alpha = canvas_item.modulate.a
    return color_alpha * modulate_alpha

func _check(label: String, ok: bool, detail: String = "") -> void:
    if ok:
        print("RESULT %s:PASS" % label)
        return

    _failed += 1
    if detail.is_empty():
        print("RESULT %s:FAIL" % label)
    else:
        print("RESULT %s:FAIL(%s)" % [label, detail])

func _finish() -> void:
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
