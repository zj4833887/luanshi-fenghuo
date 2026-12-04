extends Node

## Guards the 9x6 backdrop contract that test_scene_controller.gd relies on.
## Placeholder vector layers are allowed to pass, but are counted and printed
## so we can watch the "still placeholder" number drop as real art lands.

const Audit := preload("res://game/scripts/environment/background_audit.gd")

var _failed := 0
var _total := 0

func _ready() -> void:
    await get_tree().process_frame
    var rows := Audit.audit_all()
    _check("row_count_is_54", rows.size() == Audit.STAGES.size() * Audit.LAYERS.size())

    var placeholder := 0
    for stage in Audit.STAGES:
        var stage_rows := Audit.audit_stage(stage)
        _check(stage + "_has_all_layers", stage_rows.size() == Audit.LAYERS.size())
        var stage_ok := true
        for row in stage_rows:
            var label := "%s_%s" % [stage, row["layer"]]
            if not bool(row["exists"]):
                stage_ok = false
                print("FAIL %s missing" % label)
                continue
            if not bool(row["size_ok"]):
                stage_ok = false
                print("FAIL %s size=%s" % [label, str(row["size"])])
            if not bool(row["alpha_ok"]):
                stage_ok = false
                print("FAIL %s has no transparent pixels" % label)
            if bool(row["placeholder"]):
                placeholder += 1
        _check(stage + "_complete", stage_ok)
        _check(stage + "_loadable_in_controller", Audit.has_stage(stage))

    print("INFO placeholder_layers=%d/%d" % [placeholder, rows.size()])
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
