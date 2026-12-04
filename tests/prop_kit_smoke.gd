extends Node

## 验证程序化场景道具模块：六种类型都能构建、有足够子节点、位置准确、
## 层级符合地面/中景/前景约定，并且可以重复生成。

const PropKitScript := preload("res://game/scripts/environment/prop_kit.gd")

const KINDS := [
    "tent",
    "fence",
    "banner",
    "brazier",
    "crate",
    "dead_tree",
]

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    var base := Vector2(240.0, 560.0)
    for index in KINDS.size():
        var kind: String = KINDS[index]
        var expected := base + Vector2(float(index) * 190.0, float(index % 2) * 24.0)
        var prop: Node2D = PropKitScript.build(kind, expected, 1000 + index)

        _check("%s_non_null" % kind, prop != null)
        if prop == null:
            continue

        add_child(prop)
        _check("%s_is_node2d" % kind, prop is Node2D)
        _check("%s_child_count" % kind, prop.get_child_count() >= 2)
        _check("%s_position" % kind, prop.position.is_equal_approx(expected))
        _check("%s_z_index" % kind, _z_is_reasonable(kind, prop.z_index))
        _check("%s_kind_meta" % kind, str(prop.get_meta("prop_kind", "")) == kind)

        var occluder := prop.get_node_or_null("Occluder") as LightOccluder2D
        _check("%s_occluder_child" % kind, occluder != null)
        _check("%s_occluder_meta" % kind, bool(prop.get_meta("occluder", false)))
        _check("%s_occluder_shape" % kind,
            occluder != null and occluder.occluder != null
            and occluder.occluder.polygon.size() >= 3)

        var repeat_position := expected + Vector2(420.0, 0.0)
        var again: Node2D = PropKitScript.build(kind, repeat_position, 1000 + index)
        add_child(again)
        _check("%s_repeat_position" % kind, again.position.is_equal_approx(repeat_position))
        _check("%s_repeat_independent" % kind,
            again != prop and again.get_child_count() >= 2)

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _z_is_reasonable(kind: String, z_index: int) -> bool:
    match kind:
        "crate", "brazier":
            return z_index >= 0 and z_index <= 10
        "tent", "fence":
            return z_index >= 10 and z_index <= 30
        "banner", "dead_tree":
            return z_index >= 30
        _:
            return z_index >= 0

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
