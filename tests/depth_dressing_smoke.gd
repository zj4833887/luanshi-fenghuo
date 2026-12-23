extends Node

## 验证纵深摆设层：分层生成、z_index 跟随纵深、空气透视、换房重建。

const DepthDressingScript := preload("res://game/scripts/environment/depth_dressing.gd")

var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame

    var dressing: Node2D = DepthDressingScript.new() as Node2D
    _check("node_created", dressing != null)
    if dressing == null:
        _finish()
        return

    add_child(dressing)
    await get_tree().process_frame

    dressing.call("rebuild", 200.0, 1400.0, 670.0, 12345)
    await get_tree().process_frame

    var count: int = int(dressing.call("prop_count"))
    _check("props_spawned", count >= 6, "count=%d" % count)

    var behind := 0
    var front := 0
    var haze_ok := true
    var scale_ok := true
    for child in dressing.get_children():
        if not (child is Node2D):
            continue
        var prop := child as Node2D
        var depth := float(prop.get_meta("depth", 0.0))
        if prop.z_index != int(depth):
            _check("z_matches_depth_%s" % prop.name, false, "z=%d depth=%.1f" % [prop.z_index, depth])
        if depth < -20.0:
            behind += 1
            if prop.scale.x >= 1.0:
                scale_ok = false
        elif depth > 20.0:
            front += 1
            if prop.scale.x <= 1.0:
                scale_ok = false

    _check("props_behind_player", behind > 0, "behind=%d" % behind)
    _check("props_in_front_of_player", front > 0, "front=%d" % front)
    _check("perspective_scale_by_depth", scale_ok)

    # 远端道具必须真的被抬向雾色，否则会像贴在背景上的黑剪贴画。
    for child in dressing.get_children():
        if not (child is Node2D):
            continue
        var prop := child as Node2D
        if float(prop.get_meta("depth", 0.0)) > -100.0:
            continue
        var body := prop.get_node_or_null("TentBody") as Polygon2D
        if body == null:
            continue
        if body.color.r < 0.30:
            haze_ok = false
    _check("far_props_lifted_toward_haze", haze_ok)

    var before := count
    dressing.call("rebuild", 200.0, 1400.0, 670.0, 999)
    await get_tree().process_frame
    await get_tree().process_frame
    var after: int = int(dressing.call("prop_count"))
    _check("rebuild_replaces_old_props", after == before, "before=%d after=%d" % [before, after])

    _finish()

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
