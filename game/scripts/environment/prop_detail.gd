extends Node

## Lightweight per-prop motion for the procedural dressing kit.
##
## The kit deliberately builds everything out of Polygon2D/Line2D so the depth
## layer can measure and tint it without a custom draw pass. This helper keeps
## that contract: it never creates nodes after _ready(), it only rewrites the
## points/transforms of shapes the builder already made.

var kind: String = ""
var seed_value: int = 0

var _time: float = 0.0
var _phase: float = 0.0
var _poly_bases: Dictionary = {}
var _line_bases: Dictionary = {}
var _fire_nodes: Array[Polygon2D] = []
var _fire_positions: Dictionary = {}
var _fire_scales: Dictionary = {}
var _fire_colors: Dictionary = {}

func _ready() -> void:
    var prop := get_parent()
    if prop == null:
        set_process(false)
        return
    if kind.is_empty():
        kind = str(prop.get_meta("prop_kind", ""))
    _phase = float(absi(seed_value) % 97) * 0.19
    match kind:
        "banner":
            _capture_cloth(prop, true)
        "tent":
            _capture_cloth(prop, false)
        "brazier":
            _capture_fire(prop)
        _:
            set_process(false)

func _capture_cloth(prop: Node, full_banner: bool) -> void:
    for child in prop.get_children():
        if child is Polygon2D:
            var polygon := child as Polygon2D
            if _is_cloth_name(polygon.name, full_banner):
                _poly_bases[polygon] = polygon.polygon.duplicate()
        elif child is Line2D:
            var line := child as Line2D
            if _is_cloth_name(line.name, full_banner):
                _line_bases[line] = line.points.duplicate()
    if _poly_bases.is_empty() and _line_bases.is_empty():
        set_process(false)

func _is_cloth_name(node_name: String, full_banner: bool) -> bool:
    if node_name == "Pennant":
        return true
    if not full_banner:
        return false
    return node_name.begins_with("Banner")

func _capture_fire(prop: Node) -> void:
    for child in prop.get_children():
        if not (child is Polygon2D):
            continue
        var polygon := child as Polygon2D
        if polygon.name not in ["Glow", "FlameOuter", "FlameCore"]:
            continue
        _fire_nodes.append(polygon)
        _fire_positions[polygon] = polygon.position
        _fire_scales[polygon] = polygon.scale
        _fire_colors[polygon] = polygon.color
    if _fire_nodes.is_empty():
        set_process(false)

func _process(delta: float) -> void:
    _time += delta
    if kind == "brazier":
        _animate_fire()
    else:
        _animate_cloth()

func _animate_cloth() -> void:
    for polygon in _poly_bases.keys():
        var base: PackedVector2Array = _poly_bases[polygon]
        var shaped := PackedVector2Array()
        for point in base:
            var weight := clampf(-point.y / 170.0, 0.0, 1.0)
            var sway := sin(_time * 2.1 + point.y * 0.035 + _phase) * (0.9 + weight * 2.6)
            var flutter := sin(_time * 4.7 + point.x * 0.06 + _phase) * weight * 0.8
            shaped.append(point + Vector2(sway + flutter, flutter * 0.35))
        (polygon as Polygon2D).polygon = shaped
    for line in _line_bases.keys():
        var base: PackedVector2Array = _line_bases[line]
        var shaped := PackedVector2Array()
        for point in base:
            var weight := clampf(-point.y / 170.0, 0.0, 1.0)
            var sway := sin(_time * 2.1 + point.y * 0.035 + _phase) * (0.9 + weight * 2.6)
            shaped.append(point + Vector2(sway, 0.0))
        (line as Line2D).points = shaped

func _animate_fire() -> void:
    var slow := sin(_time * 7.1 + _phase)
    var fast := sin(_time * 13.7 + _phase * 1.7)
    var flicker := slow * 0.65 + fast * 0.35
    for polygon in _fire_nodes:
        var base_scale: Vector2 = _fire_scales[polygon]
        var base_position: Vector2 = _fire_positions[polygon]
        polygon.scale = Vector2(
            base_scale.x * (1.0 + flicker * 0.025),
            base_scale.y * (1.0 + flicker * 0.075)
        )
        polygon.position = base_position + Vector2(flicker * 0.9, -absf(flicker) * 0.7)
        var base_color: Color = _fire_colors[polygon]
        polygon.color = Color(
            base_color.r,
            base_color.g,
            base_color.b,
            clampf(base_color.a + flicker * 0.055, 0.05, 1.0)
        )
