class_name PropKit
extends RefCounted

## 程序化场景道具。
##
## 关卡接入前先用基础 2D 节点拼出可重复生成的营帐、木栅、旗帜、火盆、
## 木箱与枯树。所有形状都在本地坐标中以脚底 y=0 为基准向上展开，根节点
## 只负责位置与层级，因此同一模块可以安全地生成多次。
##
## 每个模块都带一个名为 "Occluder" 的 LightOccluder2D 子节点，后续接前景
## 遮挡时可以直接复用，不需要再根据类型判断尺寸。

const PROP_DETAIL_SCRIPT := preload("res://game/scripts/environment/prop_detail.gd")

const KIND_NAMES := {
    "tent": "Tent",
    "stall": "Stall",
    "fence": "Fence",
    "banner": "Banner",
    "brazier": "Brazier",
    "crate": "Crate",
    "dead_tree": "DeadTree",
}

const Z_CRATE := 5
const Z_BRAZIER := 6
const Z_FENCE := 14
const Z_TENT := 20
const Z_BANNER := 42
const Z_DEAD_TREE := 46

const INK := Color(0.075, 0.065, 0.055, 1.0)
const INK_SOFT := Color(0.145, 0.12, 0.095, 1.0)
const INK_LIGHT := Color(0.23, 0.19, 0.145, 1.0)
const GOLD := Color(0.78, 0.60, 0.28, 1.0)
const GOLD_DIM := Color(0.46, 0.36, 0.19, 1.0)
const GOLD_PALE := Color(0.92, 0.76, 0.42, 0.92)
const BANNER_RED := Color(0.30, 0.085, 0.065, 0.96)
const FLAME := Color(0.96, 0.57, 0.18, 0.95)
const FLAME_CORE := Color(1.0, 0.84, 0.42, 0.95)
const SHADOW := Color(0.015, 0.012, 0.01, 0.38)
const GLOW := Color(0.95, 0.48, 0.12, 0.18)
## Canvas 没有法线，单一纯色填充在任何光照下都是一张纸。所有大块面都改用
## 顶点渐变：顶部保持本色（受光）、底部压暗（入土），轮廓里就有了体积。
## 顶点色会被 Godot 钳到 1.0，所以基色取「受光面」的亮度，只往下压。
const SHADE_BOTTOM := Color(0.52, 0.48, 0.46, 1.0)
const WOOD_BOTTOM := Color(0.58, 0.50, 0.42, 1.0)
const TENT_LIT := Color(0.235, 0.200, 0.163, 1.0)
const TENT_SHADE := Color(0.118, 0.098, 0.082, 1.0)
const PLANK_LIT := Color(0.190, 0.163, 0.130, 1.0)
const PLANK_SHADE := Color(0.108, 0.092, 0.076, 1.0)

## 构建一个场景模块。position 是脚底锚点，seed_value 控制同一模块的细微
## 随机变化；相同 seed 会得到相同的轮廓。
static func build(kind: String, position: Vector2, seed_value: int = 0) -> Node2D:
    var normalized := kind.strip_edges().to_lower()
    var root := Node2D.new()
    root.name = str(KIND_NAMES.get(normalized, "Prop"))
    root.position = position
    root.z_index = z_index_for(normalized)
    root.set_meta("prop_kind", normalized)
    root.set_meta("seed", seed_value)
    # 手绘感来自边缘的不规则；用同一 seed 的确定性抖动，保证每次重建轮廓
    # 完全一致，也不会让同一块布的两个多边形裂开。
    root.set_meta("edge_seed", seed_value)
    root.set_meta("foreground", root.z_index >= 30)

    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value

    match normalized:
        "tent":
            _build_tent(root, rng)
        "stall":
            _build_stall(root, rng)
        "fence":
            _build_fence(root, rng)
        "banner":
            _build_banner(root, rng)
        "brazier":
            _build_brazier(root, rng)
        "crate":
            _build_crate(root, rng)
        "dead_tree":
            _build_dead_tree(root, rng)
        _:
            _build_unknown(root)

    if normalized in ["tent", "banner", "brazier"]:
        _attach_detail_animator(root, normalized, seed_value)
    root.set_meta("occluder", root.get_node_or_null("Occluder") != null)
    root.set_meta("occluder_node", "Occluder")
    return root

static func _attach_detail_animator(root: Node2D, kind: String, seed_value: int) -> void:
    var animator := Node.new()
    animator.name = "DetailAnimator"
    animator.set_script(PROP_DETAIL_SCRIPT)
    animator.set("kind", kind)
    animator.set("seed_value", seed_value)
    root.add_child(animator)

## 供关卡或测试查询层级，避免接入时重复硬编码。
static func z_index_for(kind: String) -> int:
    match kind.strip_edges().to_lower():
        "crate":
            return Z_CRATE
        "brazier":
            return Z_BRAZIER
        "fence":
            return Z_FENCE
        "tent":
            return Z_TENT
        "stall":
            return Z_TENT
        "banner":
            return Z_BANNER
        "dead_tree":
            return Z_DEAD_TREE
        _:
            return Z_FENCE

static func _build_tent(root: Node2D, rng: RandomNumberGenerator) -> void:
    var lean := rng.randf_range(-3.0, 3.0)
    _add_shadow(root, Vector2(100.0, 16.0), Vector2(0.0, -2.0))
    _add_shaded_polygon(root, "TentBody", PackedVector2Array([
        Vector2(-94.0, 0.0),
        Vector2(-76.0 + lean, -72.0),
        Vector2(0.0, -118.0),
        Vector2(76.0 + lean, -72.0),
        Vector2(94.0, 0.0),
    ]), TENT_LIT, Color.WHITE, SHADE_BOTTOM, 1)
    # Canvas has no normals, so a single flat fill stays a paper cut-out no
    # matter what the lights do. Break the tent into a lit windward half and a
    # shaded lee half; that value split is what makes the silhouette read as a
    # volume even after the far-haze lift flattens it.
    _add_shaded_polygon(root, "TentLee", PackedVector2Array([
        Vector2(0.0, -118.0),
        Vector2(76.0 + lean, -72.0),
        Vector2(94.0, 0.0),
        Vector2(0.0, 0.0),
    ]), TENT_SHADE, Color.WHITE, SHADE_BOTTOM, 2)
    _add_shaded_polygon(root, "TentLit", PackedVector2Array([
        Vector2(-94.0, 0.0),
        Vector2(-76.0 + lean, -72.0),
        Vector2(0.0, -118.0),
        Vector2(0.0, 0.0),
    ]), TENT_LIT, Color(1.10, 1.06, 1.00, 1.0), SHADE_BOTTOM, 2)
    # 布面不是一整块梯形：三条深浅不同的褶线把大面切开，远看才有布料的
    # 垂坠感，而不是一块涂了色的硬纸板。
    for index in 3:
        var fold_x := -54.0 + float(index) * 48.0
        var fold_color := Color(0.055, 0.046, 0.038, 0.20 + 0.04 * float(index % 2))
        _add_line(root, "TentFold%d" % index, PackedVector2Array([
            Vector2(fold_x * 0.18, -114.0),
            Vector2(fold_x * 0.62, -62.0),
            Vector2(fold_x, -8.0),
        ]), fold_color, 1.7, 3)
    # Guy ropes: two hairlines leaving the ridge. They give the eye a scale cue
    # and stop the canvas from floating on the dirt.
    for side in [-1.0, 1.0]:
        _add_line(root, "TentRope", PackedVector2Array([
            Vector2(0.0, -116.0),
            Vector2(side * 108.0, -4.0),
        ]), Color(0.10, 0.085, 0.07, 0.55), 1.2, 3)
    _add_polygon(root, "TentDoor", PackedVector2Array([
        Vector2(-24.0, 0.0),
        Vector2(-20.0, -54.0),
        Vector2(0.0, -68.0),
        Vector2(20.0, -54.0),
        Vector2(24.0, 0.0),
    ]), Color(0.045, 0.038, 0.032, 1.0), 3)
    # 只有迎光的那条棱有暖色高光；整圈描金会让帐篷变成贴纸。
    _add_line(root, "TentRim", PackedVector2Array([
        Vector2(-91.0, -3.0),
        Vector2(-73.0 + lean, -70.0),
        Vector2(0.0, -115.0),
    ]), Color(0.86, 0.70, 0.46, 0.30), 1.6, 3)
    _add_line(root, "TentHemShade", PackedVector2Array([
        Vector2(-92.0, -6.0),
        Vector2(92.0, -6.0),
    ]), Color(0.03, 0.026, 0.022, 0.55), 5.0, 3)
    _add_line(root, "RidgeLine", PackedVector2Array([
        Vector2(0.0, -118.0),
        Vector2(0.0, -130.0),
    ]), GOLD, 2.0, 3)
    _add_polygon(root, "Pennant", PackedVector2Array([
        Vector2(0.0, -130.0),
        Vector2(22.0, -124.0),
        Vector2(0.0, -116.0),
    ]), GOLD, 4)
    _attach_occluder(root, _rect_points(Vector2(170.0, 82.0), Vector2(0.0, -41.0)), "tent")

## 军需铺摊位：战斗层专用的暖色版本。
## `_build_tent` 的颜色是按「远景雾化」调的，直接放到玩家面前会塌成一块黑。
## 这里用同样的几何，但换成受光的赭黄布面 + 木架，远看就是一个亮着的商摊。
static func _build_stall(root: Node2D, _rng: RandomNumberGenerator) -> void:
    const CANVAS_LIT := Color(0.72, 0.56, 0.33, 1.0)
    const CANVAS_SHADE := Color(0.40, 0.30, 0.17, 1.0)
    const CANVAS_EDGE := Color(0.93, 0.79, 0.52, 0.55)
    const WOOD_POST := Color(0.24, 0.17, 0.10, 1.0)

    _add_shadow(root, Vector2(126.0, 18.0), Vector2(0.0, -2.0))
    # 后柱 + 横梁：先立骨架，布面才有支撑感。
    for side in [-1.0, 1.0]:
        _add_line(root, "Post", PackedVector2Array([
            Vector2(side * 88.0, 0.0),
            Vector2(side * 88.0, -104.0),
        ]), WOOD_POST, 7.0, 1)
        _add_line(root, "PostLit", PackedVector2Array([
            Vector2(side * 88.0 - 2.0, -4.0),
            Vector2(side * 88.0 - 2.0, -100.0),
        ]), Color(0.46, 0.34, 0.20, 0.8), 2.0, 2)
    _add_line(root, "Beam", PackedVector2Array([
        Vector2(-96.0, -104.0),
        Vector2(96.0, -104.0),
    ]), WOOD_POST, 6.0, 2)
    # 顶棚：前低后高的斜布，迎光面亮、背光面压深。
    _add_shaded_polygon(root, "Canopy", PackedVector2Array([
        Vector2(-104.0, -104.0),
        Vector2(-74.0, -148.0),
        Vector2(74.0, -148.0),
        Vector2(104.0, -104.0),
    ]), CANVAS_LIT, Color.WHITE, Color(0.62, 0.58, 0.55, 1.0), 3)
    _add_shaded_polygon(root, "CanopyShade", PackedVector2Array([
        Vector2(0.0, -148.0),
        Vector2(74.0, -148.0),
        Vector2(104.0, -104.0),
        Vector2(0.0, -104.0),
    ]), CANVAS_SHADE, Color.WHITE, Color(0.58, 0.54, 0.50, 1.0), 4)
    # 布面褶皱：两三条竖向暗线，避免顶棚变成一块纯色梯形。
    for offset in [-52.0, -6.0, 44.0]:
        _add_line(root, "CanopyFold", PackedVector2Array([
            Vector2(offset * 0.72, -146.0),
            Vector2(offset, -106.0),
        ]), Color(0.30, 0.21, 0.11, 0.42), 2.0, 5)
    # 前沿垂边 + 金线，商摊的「招牌感」全靠这一条。
    _add_polygon(root, "Valance", PackedVector2Array([
        Vector2(-104.0, -104.0),
        Vector2(104.0, -104.0),
        Vector2(104.0, -88.0),
        Vector2(88.0, -94.0),
        Vector2(64.0, -88.0),
        Vector2(40.0, -94.0),
        Vector2(16.0, -88.0),
        Vector2(-8.0, -94.0),
        Vector2(-32.0, -88.0),
        Vector2(-56.0, -94.0),
        Vector2(-80.0, -88.0),
        Vector2(-104.0, -94.0),
    ]), Color(0.34, 0.11, 0.09, 1.0), 5)
    _add_line(root, "ValanceTrim", PackedVector2Array([
        Vector2(-102.0, -102.0),
        Vector2(102.0, -102.0),
    ]), GOLD, 2.4, 6)
    # 柜台：玩家视觉上「站在这儿交易」的落点。
    _add_shaded_polygon(root, "Counter", PackedVector2Array([
        Vector2(-92.0, 0.0),
        Vector2(-92.0, -50.0),
        Vector2(92.0, -50.0),
        Vector2(92.0, 0.0),
    ]), Color(0.30, 0.21, 0.13, 1.0), Color.WHITE, Color(0.55, 0.50, 0.46, 1.0), 4)
    _add_polygon(root, "CounterTop", PackedVector2Array([
        Vector2(-100.0, -50.0),
        Vector2(100.0, -50.0),
        Vector2(100.0, -60.0),
        Vector2(-100.0, -60.0),
    ]), Color(0.44, 0.31, 0.18, 1.0), 5)
    _add_line(root, "CounterEdge", PackedVector2Array([
        Vector2(-100.0, -60.0),
        Vector2(100.0, -60.0),
    ]), Color(0.86, 0.68, 0.38, 0.6), 1.8, 6)
    # 柜台上的货：两只陶罐 + 一摞铜钱，给摊子一点「有东西可买」的信息。
    _add_polygon(root, "JarA", PackedVector2Array([
        Vector2(-58.0, -60.0),
        Vector2(-64.0, -76.0),
        Vector2(-56.0, -84.0),
        Vector2(-44.0, -84.0),
        Vector2(-36.0, -76.0),
        Vector2(-42.0, -60.0),
    ]), Color(0.36, 0.26, 0.19, 1.0), 6)
    _add_line(root, "JarALip", PackedVector2Array([
        Vector2(-60.0, -80.0),
        Vector2(-40.0, -80.0),
    ]), Color(0.55, 0.42, 0.28, 0.9), 1.6, 7)
    _add_polygon(root, "JarB", PackedVector2Array([
        Vector2(18.0, -60.0),
        Vector2(13.0, -72.0),
        Vector2(21.0, -79.0),
        Vector2(31.0, -79.0),
        Vector2(38.0, -72.0),
        Vector2(34.0, -60.0),
    ]), Color(0.31, 0.22, 0.16, 1.0), 6)
    for index in 3:
        _add_line(root, "Coins", PackedVector2Array([
            Vector2(-8.0, -62.0 - float(index) * 3.0),
            Vector2(6.0, -62.0 - float(index) * 3.0),
        ]), Color(0.80, 0.62, 0.28, 0.95), 2.6, 6 + index)
    # 檐下灯笼：暖光点，告诉玩家「这里能交互」。
    _add_line(root, "LanternCord", PackedVector2Array([
        Vector2(-74.0, -104.0),
        Vector2(-74.0, -84.0),
    ]), Color(0.10, 0.08, 0.06, 0.85), 1.4, 6)
    _add_polygon(root, "Lantern", PackedVector2Array([
        Vector2(-84.0, -84.0),
        Vector2(-64.0, -84.0),
        Vector2(-66.0, -62.0),
        Vector2(-82.0, -62.0),
    ]), Color(0.98, 0.60, 0.24, 0.95), 7)
    _add_polygon(root, "LanternCore", PackedVector2Array([
        Vector2(-79.0, -81.0),
        Vector2(-69.0, -81.0),
        Vector2(-70.0, -66.0),
        Vector2(-78.0, -66.0),
    ]), Color(1.0, 0.90, 0.62, 1.0), 8)
    _attach_occluder(root, _rect_points(Vector2(208.0, 150.0), Vector2(0.0, -75.0)), "stall")

static func _build_fence(root: Node2D, rng: RandomNumberGenerator) -> void:
    _add_shadow(root, Vector2(96.0, 10.0), Vector2(0.0, -1.0))
    for index in 6:
        var x := -70.0 + float(index) * 28.0
        var height := rng.randf_range(54.0, 76.0)
        var half_width := rng.randf_range(6.5, 8.5)
        var tip := rng.randf_range(8.0, 14.0)
        var lean := rng.randf_range(-1.5, 1.5)
        var color := PLANK_LIT if index % 2 == 0 else PLANK_SHADE
        _add_shaded_polygon(root, "Plank%d" % index, PackedVector2Array([
            Vector2(x - half_width, 0.0),
            Vector2(x - half_width + lean, -height),
            Vector2(x + lean, -height - tip),
            Vector2(x + half_width + lean, -height),
            Vector2(x + half_width, 0.0),
        ]), color, Color.WHITE, SHADE_BOTTOM, 1)
        _add_line(root, "Grain%d" % index, PackedVector2Array([
            Vector2(x - half_width * 0.24, -5.0),
            Vector2(x - half_width * 0.06 + lean * 0.5, -height * 0.52),
            Vector2(x - half_width * 0.18 + lean, -height * 0.88),
        ]), Color(0.055, 0.045, 0.036, 0.24), 1.1, 2)
    _add_line(root, "UpperRail", PackedVector2Array([
        Vector2(-78.0, -52.0),
        Vector2(78.0, -50.0),
    ]), Color(0.155, 0.130, 0.104, 1.0), 4.0, 2)
    _add_line(root, "LowerRail", PackedVector2Array([
        Vector2(-78.0, -24.0),
        Vector2(78.0, -22.0),
    ]), Color(0.130, 0.108, 0.086, 1.0), 3.0, 2)
    # 木料顶面的窄高光，只沿上缘一条，读作受光而不是描边。
    _add_line(root, "RailSheen", PackedVector2Array([
        Vector2(-77.0, -53.0),
        Vector2(77.0, -51.0),
    ]), Color(0.92, 0.76, 0.50, 0.20), 1.2, 3)
    _attach_occluder(root, _rect_points(Vector2(164.0, 68.0), Vector2(0.0, -34.0)), "fence")

static func _build_banner(root: Node2D, rng: RandomNumberGenerator) -> void:
    var wave := rng.randf_range(-4.0, 6.0)
    _add_shadow(root, Vector2(34.0, 8.0), Vector2(0.0, -1.0))
    _add_line(root, "Pole", PackedVector2Array([
        Vector2(0.0, 0.0),
        Vector2(0.0, -178.0),
    ]), INK, 6.0, 1)
    _add_line(root, "PoleHighlight", PackedVector2Array([
        Vector2(-1.0, -4.0),
        Vector2(-1.0, -174.0),
    ]), GOLD_DIM, 1.5, 2)
    _add_line(root, "Crossbar", PackedVector2Array([
        Vector2(-4.0, -160.0),
        Vector2(64.0 + wave, -154.0),
    ]), INK_LIGHT, 3.0, 2)
    var cloth := PackedVector2Array([
        Vector2(2.0, -166.0),
        Vector2(62.0 + wave, -158.0),
        Vector2(56.0 + wave, -116.0),
        Vector2(8.0, -122.0),
    ])
    _add_polygon(root, "BannerCloth", cloth, BANNER_RED, 1)
    # Cloth folds: a darker band down the windward third and a lighter
    # highlight near the pole, so the banner reads as fabric instead of a
    # flat red rectangle at gameplay distance.
    _add_polygon(root, "BannerFoldShade", PackedVector2Array([
        Vector2(22.0, -163.0),
        Vector2(34.0 + wave * 0.4, -161.0),
        Vector2(31.0 + wave * 0.4, -119.0),
        Vector2(20.0, -120.0),
    ]), Color(0.17, 0.045, 0.04, 0.85), 2)
    _add_polygon(root, "BannerFoldLight", PackedVector2Array([
        Vector2(4.0, -165.0),
        Vector2(15.0, -163.5),
        Vector2(14.0, -121.0),
        Vector2(5.0, -121.5),
    ]), Color(0.46, 0.14, 0.10, 0.75), 2)
    _add_line(root, "BannerCrease", PackedVector2Array([
        Vector2(45.0 + wave * 0.7, -159.0),
        Vector2(42.0 + wave * 0.7, -117.5),
    ]), Color(0.19, 0.05, 0.045, 0.7), 1.6, 2)
    # Tattered bottom hem: a shallow zigzag instead of a ruled edge.
    _add_line(root, "BannerHem", PackedVector2Array([
        Vector2(8.0, -122.0),
        Vector2(18.0, -125.0),
        Vector2(30.0 + wave * 0.3, -120.0),
        Vector2(42.0 + wave * 0.3, -124.0),
        Vector2(56.0 + wave, -116.0),
    ]), Color(0.12, 0.035, 0.03, 0.8), 2.2, 2)
    _add_line(root, "BannerTrim", PackedVector2Array([
        Vector2(4.0, -164.0),
        Vector2(60.0 + wave, -156.0),
        Vector2(54.0 + wave, -118.0),
    ]), GOLD, 2.0, 3)
    _add_polygon(root, "Finial", PackedVector2Array([
        Vector2(0.0, -178.0),
        Vector2(6.0, -170.0),
        Vector2(0.0, -162.0),
        Vector2(-6.0, -170.0),
    ]), GOLD_PALE, 4)
    _attach_occluder(root, _rect_points(Vector2(18.0, 178.0), Vector2(0.0, -89.0)), "banner")

static func _build_brazier(root: Node2D, rng: RandomNumberGenerator) -> void:
    var flicker := rng.randf_range(-2.0, 2.0)
    _add_shadow(root, Vector2(38.0, 8.0), Vector2(0.0, -1.0))
    _add_line(root, "LegLeft", PackedVector2Array([
        Vector2(-24.0, 0.0),
        Vector2(-14.0, -30.0),
    ]), INK_LIGHT, 4.0, 1)
    _add_line(root, "LegRight", PackedVector2Array([
        Vector2(24.0, 0.0),
        Vector2(14.0, -30.0),
    ]), INK_LIGHT, 4.0, 1)
    _add_polygon(root, "Bowl", PackedVector2Array([
        Vector2(-26.0, -30.0),
        Vector2(26.0, -30.0),
        Vector2(19.0, -50.0),
        Vector2(-19.0, -50.0),
    ]), INK_SOFT, 2)
    _add_polygon(root, "Rim", PackedVector2Array([
        Vector2(-30.0, -48.0),
        Vector2(30.0, -48.0),
        Vector2(24.0, -54.0),
        Vector2(-24.0, -54.0),
    ]), GOLD_DIM, 3)
    _add_polygon(root, "Glow", PackedVector2Array([
        Vector2(0.0, -36.0),
        Vector2(19.0, -52.0),
        Vector2(0.0, -92.0),
        Vector2(-19.0, -52.0),
    ]), GLOW, 2)
    _add_polygon(root, "FlameOuter", PackedVector2Array([
        Vector2(0.0, -46.0),
        Vector2(13.0, -56.0),
        Vector2(8.0 + flicker, -76.0),
        Vector2(0.0, -88.0),
        Vector2(-8.0 + flicker, -76.0),
        Vector2(-13.0, -56.0),
    ]), FLAME, 4)
    _add_polygon(root, "FlameCore", PackedVector2Array([
        Vector2(0.0, -50.0),
        Vector2(5.0, -58.0),
        Vector2(3.0 + flicker, -71.0),
        Vector2(0.0, -78.0),
        Vector2(-3.0 + flicker, -71.0),
        Vector2(-5.0, -58.0),
    ]), FLAME_CORE, 5)
    for index in 3:
        var coal_x := -13.0 + float(index) * 13.0
        _add_polygon(root, "Coal%d" % index, PackedVector2Array([
            Vector2(coal_x - 4.0, -48.0),
            Vector2(coal_x, -52.0 - float(index % 2)),
            Vector2(coal_x + 4.5, -48.5),
            Vector2(coal_x + 1.0, -45.5),
        ]), Color(0.20, 0.11, 0.07, 0.95), 3)
        _add_line(root, "CoalGlow%d" % index, PackedVector2Array([
            Vector2(coal_x - 2.0, -49.0),
            Vector2(coal_x + 2.0, -49.5),
        ]), Color(0.92, 0.36, 0.08, 0.52), 1.1, 4)
    _attach_occluder(root, _rect_points(Vector2(54.0, 54.0), Vector2(0.0, -27.0)), "brazier")

static func _build_crate(root: Node2D, rng: RandomNumberGenerator) -> void:
    var tilt := rng.randf_range(-1.0, 1.0)
    _add_shadow(root, Vector2(38.0, 8.0), Vector2(0.0, -1.0))
    _add_shaded_polygon(root, "CrateBody", PackedVector2Array([
        Vector2(-28.0, 0.0),
        Vector2(28.0, 0.0),
        Vector2(28.0 + tilt, -42.0),
        Vector2(-28.0 + tilt, -42.0),
    ]), PLANK_LIT, Color.WHITE, WOOD_BOTTOM, 1)
    _add_shaded_polygon(root, "CrateLid", PackedVector2Array([
        Vector2(-28.0 + tilt, -42.0),
        Vector2(28.0 + tilt, -42.0),
        Vector2(24.0 + tilt, -50.0),
        Vector2(-24.0 + tilt, -50.0),
    ]), Color(0.245, 0.208, 0.166, 1.0), Color.WHITE, WOOD_BOTTOM, 2)
    _add_line(root, "PlankSeamTop", PackedVector2Array([
        Vector2(-27.0, -14.0),
        Vector2(27.0, -14.0),
    ]), Color(0.10, 0.084, 0.068, 0.85), 1.5, 2)
    _add_line(root, "PlankSeamBottom", PackedVector2Array([
        Vector2(-27.0, -28.0),
        Vector2(27.0, -28.0),
    ]), Color(0.10, 0.084, 0.068, 0.85), 1.5, 2)
    _add_line(root, "GoldBand", PackedVector2Array([
        Vector2(0.0, -2.0),
        Vector2(0.0, -40.0),
    ]), Color(0.42, 0.31, 0.15, 0.9), 3.0, 3)
    _add_line(root, "CornerBraceLeft", PackedVector2Array([
        Vector2(-24.0, -4.0),
        Vector2(-17.0, -38.0),
    ]), Color(0.30, 0.23, 0.13, 0.9), 2.0, 3)
    _add_line(root, "CornerBraceRight", PackedVector2Array([
        Vector2(24.0, -4.0),
        Vector2(17.0, -38.0),
    ]), Color(0.30, 0.23, 0.13, 0.9), 2.0, 3)
    for index in 2:
        var grain_y := -10.0 - float(index) * 13.0
        _add_line(root, "CrateGrain%d" % index, PackedVector2Array([
            Vector2(-25.0, grain_y),
            Vector2(-8.0, grain_y - 1.4),
            Vector2(24.0, grain_y + 0.8),
        ]), Color(0.07, 0.055, 0.042, 0.22), 1.0, 3)
    _attach_occluder(root, _rect_points(Vector2(56.0, 46.0), Vector2(0.0, -23.0)), "crate")

static func _build_dead_tree(root: Node2D, rng: RandomNumberGenerator) -> void:
    var sway := rng.randf_range(-3.0, 3.0)
    _add_shadow(root, Vector2(52.0, 9.0), Vector2(0.0, -1.0))
    _add_polygon(root, "Trunk", PackedVector2Array([
        Vector2(-14.0, 0.0),
        Vector2(-9.0, -78.0),
        Vector2(-5.0 + sway, -138.0),
        Vector2(5.0 + sway, -138.0),
        Vector2(9.0, -78.0),
        Vector2(14.0, 0.0),
    ]), INK_SOFT, 1)
    _add_line(root, "BranchLeft", PackedVector2Array([
        Vector2(0.0, -82.0),
        Vector2(-32.0, -110.0),
        Vector2(-48.0, -130.0),
    ]), INK_LIGHT, 6.0, 2)
    _add_line(root, "BranchRight", PackedVector2Array([
        Vector2(2.0, -96.0),
        Vector2(30.0, -122.0),
        Vector2(44.0, -138.0),
    ]), INK_LIGHT, 5.0, 2)
    _add_line(root, "Twig", PackedVector2Array([
        Vector2(-30.0, -109.0),
        Vector2(-42.0, -120.0),
    ]), GOLD_DIM, 2.0, 3)
    _add_polygon(root, "Lichen", PackedVector2Array([
        Vector2(-7.0, -66.0),
        Vector2(-2.0, -74.0),
        Vector2(3.0, -68.0),
        Vector2(-1.0, -60.0),
    ]), GOLD_DIM, 3)
    _add_line(root, "BarkLeft", PackedVector2Array([
        Vector2(-6.0, -8.0),
        Vector2(-4.0, -54.0),
        Vector2(-2.0 + sway, -102.0),
    ]), Color(0.20, 0.17, 0.14, 0.55), 1.4, 2)
    _add_line(root, "BarkRight", PackedVector2Array([
        Vector2(6.0, -12.0),
        Vector2(4.0, -62.0),
        Vector2(3.0 + sway, -116.0),
    ]), Color(0.055, 0.045, 0.038, 0.55), 1.2, 2)
    _add_line(root, "BrokenStub", PackedVector2Array([
        Vector2(-5.0, -88.0),
        Vector2(-20.0, -96.0),
    ]), INK_LIGHT, 3.0, 2)
    _attach_occluder(root, _rect_points(Vector2(28.0, 140.0), Vector2(0.0, -70.0)), "dead_tree")

static func _build_unknown(root: Node2D) -> void:
    _add_shadow(root, Vector2(32.0, 7.0), Vector2(0.0, -1.0))
    _add_polygon(root, "Marker", PackedVector2Array([
        Vector2(0.0, 0.0),
        Vector2(12.0, -18.0),
        Vector2(0.0, -36.0),
        Vector2(-12.0, -18.0),
    ]), GOLD_DIM, 1)
    _add_line(root, "MarkerCross", PackedVector2Array([
        Vector2(-18.0, -18.0),
        Vector2(18.0, -18.0),
    ]), GOLD, 2.0, 2)
    _attach_occluder(root, _rect_points(Vector2(24.0, 36.0), Vector2(0.0, -18.0)), "unknown")

static func _add_polygon(
    parent: Node2D,
    node_name: String,
    points: PackedVector2Array,
    color: Color,
    z: int = 0,
    edge_wobble: bool = true
) -> Polygon2D:
    var polygon := Polygon2D.new()
    polygon.name = node_name
    polygon.polygon = _wobble_points(points, parent, 1.35) if edge_wobble else points
    polygon.color = color
    polygon.z_index = z
    polygon.antialiased = true
    parent.add_child(polygon)
    return polygon

## 带接地暗带的面。Godot 4 的 Polygon2D 顶点色会覆盖而不是乘算底色，直接把
## 面刷白，所以这里改成「本色面 + 底部一条半透明暗带」：代价是一个额外多边形，
## 但能稳定地把物件压回地面，不再像悬空的纸片。
static func _add_shaded_polygon(
    parent: Node2D,
    node_name: String,
    points: PackedVector2Array,
    color: Color,
    _top: Color,
    bottom: Color,
    z: int = 0
) -> Polygon2D:
    var shaped := _wobble_points(points, parent, 1.55)
    var polygon := _add_polygon(parent, node_name, shaped, color, z, false)
    var min_y := INF
    var max_y := -INF
    var min_x := INF
    var max_x := -INF
    for point in shaped:
        min_y = minf(min_y, point.y)
        max_y = maxf(max_y, point.y)
        min_x = minf(min_x, point.x)
        max_x = maxf(max_x, point.x)
    var span := maxf(max_y - min_y, 1.0)
    var band_top := max_y - maxf(span * 0.24, 3.0)
    var band := PackedVector2Array([
        Vector2(min_x - 2.0, band_top),
        Vector2(max_x + 2.0, band_top),
        Vector2(max_x + 2.0, max_y + 2.0),
        Vector2(min_x - 2.0, max_y + 2.0),
    ])
    var shade := Color(
        color.r * bottom.r,
        color.g * bottom.g,
        color.b * bottom.b,
        color.a * 0.62
    )
    # 用多边形裁剪而不是直接盖一个矩形，暗带才会顺着物件轮廓收边。
    var clipped := Geometry2D.intersect_polygons(shaped, band)
    for index in clipped.size():
        _add_polygon(parent, "%s_Contact%d" % [node_name, index], clipped[index], shade, z + 1, false)
    # 亮面只取上缘一小条。它不是描边，而是把“受光”这件事写进轮廓，
    # 这样在暖色环境光下不会整块面一起变亮。
    if span >= 18.0:
        var light_band := PackedVector2Array([
            Vector2(min_x - 2.0, min_y - 2.0),
            Vector2(max_x + 2.0, min_y - 2.0),
            Vector2(max_x + 2.0, min_y + span * 0.15),
            Vector2(min_x - 2.0, min_y + span * 0.15),
        ])
        var lifted := Color(
            minf(color.r * _top.r, 1.0),
            minf(color.g * _top.g, 1.0),
            minf(color.b * _top.b, 1.0),
            color.a * 0.14
        )
        var light_clipped := Geometry2D.intersect_polygons(shaped, light_band)
        for index in light_clipped.size():
            _add_polygon(parent, "%s_Light%d" % [node_name, index], light_clipped[index], lifted, z + 1, false)
    return polygon

## Deterministic edge displacement. Points are quantized before hashing so two
## polygons that share an edge receive the same offset instead of cracking
## apart. Ground-contact points keep y=0 so props stay planted.
static func _wobble_points(points: PackedVector2Array, parent: Node, amount: float) -> PackedVector2Array:
    var seed_value: int = int(parent.get_meta("edge_seed", 0)) if parent != null else 0
    if seed_value == 0:
        seed_value = 1
    var shaped := PackedVector2Array()
    for point in points:
        var key := Vector2i(
            int(round(point.x * 3.0)),
            int(round(point.y * 3.0))
        ) + Vector2i(seed_value * 17, seed_value * 31)
        var h := absi(hash(key))
        var dx := (float(h % 1000) / 500.0 - 1.0) * amount
        var dy := (float(int(h / 1000) % 1000) / 500.0 - 1.0) * amount * 0.45
        if absf(point.y) < 2.0:
            dy = 0.0
        shaped.append(point + Vector2(dx, dy))
    return shaped

static func _add_line(
    parent: Node2D,
    node_name: String,
    points: PackedVector2Array,
    color: Color,
    width: float,
    z: int = 0
) -> Line2D:
    var line := Line2D.new()
    line.name = node_name
    line.points = points
    line.default_color = color
    line.width = width
    line.antialiased = true
    line.z_index = z
    parent.add_child(line)
    return line

static func _add_shadow(root: Node2D, radius: Vector2, offset: Vector2) -> void:
    _add_ellipse(root, "Shadow", radius, offset, Color(SHADOW.r, SHADOW.g, SHADOW.b, 0.12), -4)
    _add_ellipse(root, "ShadowMid", radius * 0.70, offset + Vector2(0.0, -1.0),
        Color(SHADOW.r, SHADOW.g, SHADOW.b, 0.14), -3)
    _add_ellipse(root, "ShadowCore", radius * 0.40, offset + Vector2(0.0, -1.0),
        Color(SHADOW.r, SHADOW.g, SHADOW.b, 0.17), -2)

static func _add_ellipse(
    root: Node2D,
    node_name: String,
    radius: Vector2,
    offset: Vector2,
    color: Color,
    z: int
) -> void:
    var points := PackedVector2Array()
    for index in 16:
        var angle := TAU * float(index) / 16.0
        points.append(offset + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
    _add_polygon(root, node_name, points, color, z, false)

static func _attach_occluder(root: Node2D, points: PackedVector2Array, kind: String) -> void:
    var node := LightOccluder2D.new()
    node.name = "Occluder"
    var polygon := OccluderPolygon2D.new()
    polygon.polygon = points
    polygon.closed = true
    node.occluder = polygon
    node.occluder_light_mask = 1
    node.set_meta("prop_kind", kind)
    root.add_child(node)

static func _rect_points(size: Vector2, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
    var half := size * 0.5
    return PackedVector2Array([
        offset + Vector2(-half.x, -half.y),
        offset + Vector2(half.x, -half.y),
        offset + Vector2(half.x, half.y),
        offset + Vector2(-half.x, half.y),
    ])
