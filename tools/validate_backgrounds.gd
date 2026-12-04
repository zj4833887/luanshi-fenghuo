extends SceneTree

## Headless background audit.
##
##   Godot_v4.2.2-stable_win64_console.exe --headless --path . \
##       --script tools/validate_backgrounds.gd
##
## Exit code 0 = every stage/layer exists at the right size with alpha.
## Placeholder art still passes (it is valid art), but is counted separately so
## you can see at a glance how many layers are still vector placeholders.

const Audit := preload("res://game/scripts/environment/background_audit.gd")

func _initialize() -> void:
    var rows := Audit.audit_all()
    var missing := 0
    var bad_size := 0
    var no_alpha := 0
    var placeholder := 0
    for row in rows:
        var label := "%s_%s" % [row["stage"], row["layer"]]
        if not bool(row["exists"]):
            missing += 1
            print("MISSING %s" % label)
            continue
        if not bool(row["size_ok"]):
            bad_size += 1
            print("BAD_SIZE %s %s" % [label, str(row["size"])])
        if not bool(row["alpha_ok"]):
            no_alpha += 1
            print("NO_ALPHA %s" % label)
        if bool(row["placeholder"]):
            placeholder += 1
    print("RESULT files=%d missing=%d bad_size=%d no_alpha=%d placeholder=%d"
        % [rows.size(), missing, bad_size, no_alpha, placeholder])
    quit(0 if missing == 0 and bad_size == 0 and no_alpha == 0 else 1)
