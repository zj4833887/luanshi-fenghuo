class_name DepthFloor
extends Node2D

## 程序化 2.5D 地面。
##
## 用一块有纵深的四边形、五条横向车辙和前后缘高光/暗边，让玩家一眼看出
## 战斗区域不是单轴横线。所有绘制节点都在本地空间构建，根节点只负责位置
## 与层级，因此可以直接放进任意关卡作为 Ground 的视觉补充。

@export var width: float = 1800.0
@export var depth_top: float = -150.0
@export var depth_bottom: float = 150.0
@export var y_scale: float = 0.82

const RUT_COUNT := 5
const BASE_COLOR := Color(0.24, 0.16, 0.11, 0.55)
const RUT_COLOR := Color(0.10, 0.07, 0.045, 0.10)
const BACK_EDGE_COLOR := Color(0.10, 0.14, 0.18, 0.35)
const FRONT_EDGE_COLOR := Color(0.88, 0.64, 0.38, 0.30)
const FLOOR_TINT := Color(0.38, 0.26, 0.17)
const GRADIENT_ALPHA := 0.45
const GRADIENT_SIZE := Vector2i(8, 128)

func _ready() -> void:
    z_index = -2
    rebuild()

## 设置地面在深度轴上的前后边界，并立即重绘。
func set_band(top: float, bottom: float) -> void:
    depth_top = top
    depth_bottom = bottom
    rebuild()

## 深度值到本地 y 坐标的映射，和 player.gd 的 DEPTH_Y_SCALE 保持一致。
func depth_to_local_y(depth: float) -> float:
    return depth * y_scale

## 重建/刷新所有绘制节点。重复调用只更新已有节点，不会重复创建。
func rebuild() -> void:
    z_index = -2

    var left := -maxf(width, 1.0) * 0.5
    var right := maxf(width, 1.0) * 0.5
    var top_y := depth_to_local_y(depth_top)
    var bottom_y := depth_to_local_y(depth_bottom)
    if top_y > bottom_y:
        var swap_y := top_y
        top_y = bottom_y
        bottom_y = swap_y

    var band_height := maxf(bottom_y - top_y, 1.0)
    var edge_height := clampf(band_height * 0.035, 3.0, 8.0)

    var base := _ensure_polygon("FloorBase")
    base.polygon = PackedVector2Array([
        Vector2(left, top_y),
        Vector2(right, top_y),
        Vector2(right, bottom_y),
        Vector2(left, bottom_y),
    ])
    base.color = BASE_COLOR

    _update_gradient(left, right, top_y, bottom_y)

    for index in RUT_COUNT:
        var rut := _ensure_line("FloorRut_%d" % index)
        var ratio := float(index + 1) / float(RUT_COUNT + 1)
        var rut_y := lerpf(top_y, bottom_y, ratio)
        rut.points = PackedVector2Array([
            Vector2(left + 18.0, rut_y),
            Vector2(right - 18.0, rut_y),
        ])
        rut.width = 2.0 + float(index) * 0.25
        rut.default_color = Color(
            RUT_COLOR.r,
            RUT_COLOR.g,
            RUT_COLOR.b,
            RUT_COLOR.a + float(index) * 0.015
        )
        rut.modulate = Color.WHITE

    var back_edge := _ensure_polygon("FloorBackEdge")
    back_edge.polygon = PackedVector2Array([
        Vector2(left, top_y),
        Vector2(right, top_y),
        Vector2(right, top_y + edge_height),
        Vector2(left, top_y + edge_height),
    ])
    back_edge.color = BACK_EDGE_COLOR

    var front_edge := _ensure_polygon("FloorFrontEdge")
    front_edge.polygon = PackedVector2Array([
        Vector2(left, bottom_y - edge_height),
        Vector2(right, bottom_y - edge_height),
        Vector2(right, bottom_y),
        Vector2(left, bottom_y),
    ])
    front_edge.color = FRONT_EDGE_COLOR

func _update_gradient(left: float, right: float, top_y: float, bottom_y: float) -> void:
    var gradient_sprite := _ensure_sprite("FloorGradient")
    gradient_sprite.centered = false
    gradient_sprite.position = Vector2(left, top_y)
    gradient_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

    var texture := gradient_sprite.texture as GradientTexture2D
    if texture == null:
        texture = GradientTexture2D.new()
        gradient_sprite.texture = texture

    texture.width = GRADIENT_SIZE.x
    texture.height = GRADIENT_SIZE.y
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.0, 0.0)
    texture.fill_to = Vector2(0.0, 1.0)

    var gradient := texture.gradient
    if gradient == null:
        gradient = Gradient.new()
        texture.gradient = gradient
    gradient.offsets = PackedFloat32Array([0.0, 1.0])
    gradient.colors = PackedColorArray([
        Color(FLOOR_TINT.r * 0.75, FLOOR_TINT.g * 0.75, FLOOR_TINT.b * 0.75, GRADIENT_ALPHA),
        Color(FLOOR_TINT.r, FLOOR_TINT.g, FLOOR_TINT.b, GRADIENT_ALPHA),
    ])

    var band_height := maxf(bottom_y - top_y, 1.0)
    gradient_sprite.scale = Vector2(
        (right - left) / float(GRADIENT_SIZE.x),
        band_height / float(GRADIENT_SIZE.y)
    )

func _ensure_polygon(node_name: String) -> Polygon2D:
    var node := get_node_or_null(node_name) as Polygon2D
    if node == null:
        node = Polygon2D.new()
        node.name = node_name
        add_child(node)
    return node

func _ensure_line(node_name: String) -> Line2D:
    var node := get_node_or_null(node_name) as Line2D
    if node == null:
        node = Line2D.new()
        node.name = node_name
        add_child(node)
    return node

func _ensure_sprite(node_name: String) -> Sprite2D:
    var node := get_node_or_null(node_name) as Sprite2D
    if node == null:
        node = Sprite2D.new()
        node.name = node_name
        add_child(node)
    return node
