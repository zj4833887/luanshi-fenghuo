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

const RUT_COUNT := 6
const BASE_COLOR := Color(0.24, 0.16, 0.11, 0.34)
const RUT_COLOR := Color(0.09, 0.06, 0.04, 0.09)
const BACK_EDGE_COLOR := Color(0.08, 0.11, 0.15, 0.22)
const FRONT_EDGE_COLOR := Color(0.86, 0.62, 0.36, 0.20)
const FLOOR_TINT := Color(0.40, 0.27, 0.18)
const GRADIENT_ALPHA := 0.46
const GRADIENT_SIZE := Vector2i(8, 256)
const HAZE_COLOR := Color(0.78, 0.72, 0.62)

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
    var edge_height := clampf(band_height * 0.11, 18.0, 60.0)

    var base := _ensure_polygon("FloorBase")
    # 纵向分四排顶点并逐排给色，远端与近端 alpha 归零，中间保留厚度。
    var row_ratios := PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
    var row_alphas := PackedFloat32Array([0.0, 0.85, 1.0, 0.0])
    var points := PackedVector2Array()
    var colors := PackedColorArray()
    for row in row_ratios.size():
        var row_y := lerpf(top_y, bottom_y, row_ratios[row])
        var row_alpha := BASE_COLOR.a * row_alphas[row]
        points.append(Vector2(left, row_y))
        points.append(Vector2(right, row_y))
        var row_color := Color(BASE_COLOR.r, BASE_COLOR.g, BASE_COLOR.b, row_alpha)
        colors.append(row_color)
        colors.append(row_color)
    base.polygon = points
    base.vertex_colors = colors
    base.color = Color.WHITE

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

    # 节点名保持 BackEdge / FrontEdge 不变，测试与旧场景引用都还能找到；
    # 但实现已从硬边色块换成羽化渐变，两端透明收尾。
    _update_edge_fade("FloorBackEdge", left, right, top_y, edge_height, true)
    _update_edge_fade("FloorFrontEdge", left, right, bottom_y - edge_height, edge_height, false)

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
    # 上下两端都羽化到全透明，避免出现「舞台台面」式的硬切边。
    # 远端压暗并混入雾色，近端略暖略亮，纵深才有前后关系。
    gradient.offsets = PackedFloat32Array([0.0, 0.16, 0.42, 0.74, 0.92, 1.0])
    gradient.colors = PackedColorArray([
        Color(FLOOR_TINT.r * 0.55, FLOOR_TINT.g * 0.55, FLOOR_TINT.b * 0.58, 0.0),
        Color(FLOOR_TINT.r * 0.62, FLOOR_TINT.g * 0.64, FLOOR_TINT.b * 0.70, GRADIENT_ALPHA * 0.72),
        Color(FLOOR_TINT.r * 0.86, FLOOR_TINT.g * 0.86, FLOOR_TINT.b * 0.88, GRADIENT_ALPHA),
        Color(FLOOR_TINT.r, FLOOR_TINT.g, FLOOR_TINT.b, GRADIENT_ALPHA),
        Color(FLOOR_TINT.r * 1.05, FLOOR_TINT.g * 0.98, FLOOR_TINT.b * 0.90, GRADIENT_ALPHA * 0.55),
        Color(FLOOR_TINT.r * 0.90, FLOOR_TINT.g * 0.80, FLOOR_TINT.b * 0.70, 0.0),
    ])

    var band_height := maxf(bottom_y - top_y, 1.0)
    gradient_sprite.scale = Vector2(
        (right - left) / float(GRADIENT_SIZE.x),
        band_height / float(GRADIENT_SIZE.y)
    )

## 远端/近端各铺一条渐变带：远端压成冷雾，近端提一点暖光，两端都透明收尾。
func _update_edge_fade(
    node_name: String,
    left: float,
    right: float,
    top_y: float,
    height: float,
    is_back: bool
) -> void:
    var sprite := _ensure_sprite(node_name)
    sprite.centered = false
    sprite.position = Vector2(left, top_y)
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

    var texture := sprite.texture as GradientTexture2D
    if texture == null:
        texture = GradientTexture2D.new()
        sprite.texture = texture
    texture.width = 8
    texture.height = 64
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.0, 0.0)
    texture.fill_to = Vector2(0.0, 1.0)

    var gradient := texture.gradient
    if gradient == null:
        gradient = Gradient.new()
        texture.gradient = gradient

    if is_back:
        gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
        gradient.colors = PackedColorArray([
            Color(BACK_EDGE_COLOR.r, BACK_EDGE_COLOR.g, BACK_EDGE_COLOR.b, BACK_EDGE_COLOR.a),
            Color(HAZE_COLOR.r, HAZE_COLOR.g, HAZE_COLOR.b, 0.10),
            Color(HAZE_COLOR.r, HAZE_COLOR.g, HAZE_COLOR.b, 0.0),
        ])
    else:
        gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
        gradient.colors = PackedColorArray([
            Color(FRONT_EDGE_COLOR.r, FRONT_EDGE_COLOR.g, FRONT_EDGE_COLOR.b, 0.0),
            Color(FRONT_EDGE_COLOR.r, FRONT_EDGE_COLOR.g, FRONT_EDGE_COLOR.b, FRONT_EDGE_COLOR.a),
            Color(FRONT_EDGE_COLOR.r, FRONT_EDGE_COLOR.g, FRONT_EDGE_COLOR.b, 0.0),
        ])

    sprite.scale = Vector2((right - left) / 8.0, maxf(height, 1.0) / 64.0)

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
