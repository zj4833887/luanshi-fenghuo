class_name DepthDressing
extends Node2D

## 2.5D 纵深道具层。
##
## DepthFloor 负责把地面画成一块有纵深的平面，但只有地面时玩家上下走位仍然
## 缺少参照物。这里把 PropKit 的营帐、木栅、旗帜按不同纵深摆进房间，并让每个
## 道具的 z_index 跟随自己的纵深值（和 player.gd 的 `z_index = int(depth_offset)`
## 完全一致），于是玩家走到道具后方会被遮住、走到前方会盖住道具，纵深才真正
## 读得出来。
##
## 同一房间用同一 seed 生成，换房时整体重建，因此不会残留上一间房的摆设。

const DEPTH_Y_SCALE := 0.82
## 必须和 player.gd 的 depth_limit 一致：道具要摆在玩家真的能走到的纵深上，
## 否则近景摆设永远挡不到人，纵深就读不出来。
const MAX_DEPTH := 300.0
## 远景空气透视：越靠后的摆设越接近砂雾色、对比越低；近景反而更沉一点。
## 抬得太高会把深棕帐篷冲成灰白纸片，这里只做「褪色」不做「漂白」，
## 并且用暖砂色而不是中性灰，才不会和画家风背景分家。
const HAZE := Color(0.56, 0.48, 0.36)
const FAR_TINT_MAX := 0.30
## 前景道具在画面上是纯黑剪影时最像「贴纸」。真实手绘前景会有暖色受光面
## 和一点体积感，所以近端不是压暗，而是抬亮到暖木色再补高光。
const NEAR_LIGHT := Color(0.46, 0.34, 0.22)
const NEAR_TINT_MAX := 0.24

## 每一行是一层摆设：纵深比例、道具种类、横向占位比例。
## 负值在远端（玩家背后），正值在近端（玩家身前）。
const LAYERS := [
    {"depth": -0.86, "kinds": ["tent", "fence", "dead_tree"], "slots": [0.16, 0.52, 0.84]},
    {"depth": -0.42, "kinds": ["fence", "banner", "crate"], "slots": [0.28, 0.66]},
    {"depth": 0.48, "kinds": ["brazier", "crate"], "slots": [0.36, 0.74]},
    {"depth": 0.92, "kinds": ["dead_tree", "banner"], "slots": [0.12, 0.90]},
]

var room_left: float = 0.0
var room_width: float = 1400.0
var floor_y: float = 670.0
var room_seed: int = 0

## When the hero walks behind a tent the whole silhouette disappears, which
## reads as a bug rather than as depth. Props that are in front of the hero and
## actually cover them fade to this alpha so the player can always track their
## own body. 0.32 keeps the prop's silhouette and rim light readable.
const OCCLUDER_ALPHA := 0.32
const OCCLUDER_FADE_SPEED := 9.0
## The chest, not the feet: a prop whose bbox only clips the hero's boots is not
## blocking the read, and fading for it would flicker constantly on the walk line.
const OCCLUDER_PROBE_HEIGHT := 46.0

var _player_nodes: Array[Node2D] = []
var _player_scan_timer: float = 0.0

func _ready() -> void:
    z_index = 0

## 按房间尺寸重建全部摆设。可重复调用，旧节点会先被清掉。
func rebuild(left: float, width: float, floor_line: float, seed_value: int) -> void:
    room_left = left
    room_width = maxf(width, 1.0)
    floor_y = floor_line
    room_seed = seed_value

    for child in get_children():
        remove_child(child)
        child.queue_free()

    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value

    for layer in LAYERS:
        var depth := float(layer["depth"]) * MAX_DEPTH
        var kinds: Array = layer["kinds"]
        var slots: Array = layer["slots"]
        # 每个纵深层的缩放也随深度变化：远端更小、近端更大，进一步强化透视。
        var perspective := 1.0 + (depth / MAX_DEPTH) * 0.26
        for index in slots.size():
            var kind := str(kinds[index % kinds.size()])
            var slot := float(slots[index])
            var x := room_left + room_width * slot + rng.randf_range(-14.0, 14.0)
            var position := Vector2(x, floor_y + depth * DEPTH_Y_SCALE)
            var prop := PropKit.build(kind, position, room_seed + int(depth) * 31 + index)
            # PropKit 给的是固定层级；这里改用纵深值排序，才能和玩家正确互相遮挡。
            prop.z_index = int(depth)
            _apply_atmosphere(prop, depth)
            prop.scale = Vector2.ONE * perspective
            prop.name = "%s_%d" % [str(prop.name), index]
            prop.add_to_group("depth_dressing")
            prop.set_meta("depth", depth)
            add_child(prop)
            # Measure after parenting: PropKit shapes are laid out in the prop's
            # own local space, which is only meaningful once the transform is set.
            prop.set_meta("bounds", _measure_bounds(prop))
            # Remember the atmospheric alpha so the occlusion fade returns to it
            # rather than to a flat 1.0 (far props sit at 0.94 by design).
            prop.set_meta("base_alpha", prop.modulate.a)

## Local-space bbox of a procedural prop, built from its polygon/line children.
## PropKit shapes all hang upward from a foot anchor at y=0, so this is the
## rectangle that actually has to be tested against the hero.
func _measure_bounds(prop: Node2D) -> Rect2:
    var bounds := Rect2()
    var first := true
    for child in prop.get_children():
        var points := PackedVector2Array()
        if child is Polygon2D:
            var polygon := child as Polygon2D
            for point in polygon.polygon:
                points.append(polygon.position + point)
        elif child is Line2D:
            var line := child as Line2D
            for point in line.points:
                points.append(line.position + point)
        for point in points:
            if first:
                bounds = Rect2(point, Vector2.ZERO)
                first = false
            else:
                bounds = bounds.expand(point)
    if first:
        return Rect2(Vector2(-120.0, -220.0), Vector2(240.0, 240.0))
    return bounds

func _process(delta: float) -> void:
    if get_child_count() == 0:
        return
    _player_scan_timer -= delta
    if _player_scan_timer <= 0.0:
        _player_scan_timer = 0.25
        _player_nodes.clear()
        for candidate in get_tree().get_nodes_in_group("players"):
            if candidate is Node2D and is_instance_valid(candidate) \
                    and not candidate.is_queued_for_deletion():
                _player_nodes.append(candidate as Node2D)
    if _player_nodes.is_empty():
        return
    var step := clampf(OCCLUDER_FADE_SPEED * delta, 0.0, 1.0)
    for child in get_children():
        var prop := child as Node2D
        # Room transitions free props while this loop is running; reading
        # z_index on a freed node raises "previously freed" every frame.
        if prop == null or not is_instance_valid(prop) or prop.is_queued_for_deletion():
            continue
        if not prop.has_meta("bounds"):
            continue
        var occluded := false
        var prop_z := prop.z_index
        var rect: Rect2 = prop.get_meta("bounds")
        for hero in _player_nodes:
            if not is_instance_valid(hero) or hero.is_queued_for_deletion():
                continue
            # Only props drawn *in front* of this hero can hide them.
            if prop_z <= hero.z_index:
                continue
            var probe := hero.global_position + Vector2(0.0, -OCCLUDER_PROBE_HEIGHT)
            if rect.has_point(prop.to_local(probe)):
                occluded = true
                break
        var target := OCCLUDER_ALPHA if occluded else 1.0
        var base: float = float(prop.get_meta("base_alpha", 1.0))
        var current := prop.modulate.a
        prop.modulate.a = lerpf(current, base * target, step)

## 不做空气透视时，纯墨色的营帐/木栅会像贴在砂色背景上的剪贴画。
## 远端向雾色靠拢并降低不透明度，近端保持高对比并略压暗，纵深才有空气感。
func _apply_atmosphere(prop: Node2D, depth: float) -> void:
    var t := clampf(depth / MAX_DEPTH, -1.0, 1.0)
    if t < 0.0:
        var far := -t
        prop.modulate = Color(1.0, 1.0, 1.0, lerpf(1.0, 0.94, far))
        # modulate 只能压暗，压不出空气透视；远端必须直接把子节点的颜色往雾色抬。
        _lift_colors(prop, HAZE, far * FAR_TINT_MAX)
    else:
        prop.modulate = Color(1.0, 1.0, 1.0, 1.0)
        # 近端：抬到暖木色，让轮廓里有受光面，而不是一团黑。
        _lift_colors(prop, NEAR_LIGHT, t * NEAR_TINT_MAX)
        _add_rim_light(prop)

## 近景道具补一条朝向画面光源（左上）的亮边。纯程序化形状没有法线，
## 加一条 1px 的暖色描边就能把它从剪影读成有体积的物件。
func _add_rim_light(prop: Node2D) -> void:
    if prop.has_node("RimLight"):
        return
    var rim := Line2D.new()
    rim.name = "RimLight"
    rim.width = 2.0
    rim.antialiased = true
    rim.default_color = Color(0.98, 0.82, 0.55, 0.34)
    rim.z_index = 0
    var points := PackedVector2Array()
    for child in prop.get_children():
        if not (child is Polygon2D):
            continue
        var polygon := child as Polygon2D
        if polygon.polygon.size() < 3:
            continue
        # 沿轮廓取整圈，但只保留朝向光源（左上）的那一段，避免像描边贴纸。
        var segment := PackedVector2Array()
        var count := polygon.polygon.size()
        for index in count:
            var point := polygon.position + polygon.polygon[index]
            if point.x + point.y > 0.0:
                continue
            segment.append(point)
        if segment.size() < 2:
            continue
        points.append_array(segment)
        if points.size() >= 8:
            break
    if points.size() >= 2:
        rim.points = points
        prop.add_child(rim)

## 把整棵子树的颜色按比例插值到目标色。远端抬向雾色、近端压向墨色，
## 这样纯程序化的黑白剪影才会真的融进砂色背景。
func _lift_colors(node: Node, target: Color, amount: float) -> void:
    if amount <= 0.001:
        return
    for child in node.get_children():
        if child is Polygon2D:
            var polygon := child as Polygon2D
            polygon.color = polygon.color.lerp(
                Color(target.r, target.g, target.b, polygon.color.a),
                amount
            )
        elif child is Line2D:
            var line := child as Line2D
            line.default_color = line.default_color.lerp(
                Color(target.r, target.g, target.b, line.default_color.a),
                amount
            )
        _lift_colors(child, target, amount)

## 供测试与调试读取当前摆件数量。
func prop_count() -> int:
    return get_child_count()
