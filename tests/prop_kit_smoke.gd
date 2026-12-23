extends Node

## Contract test for the procedural dressing kit:
## deterministic silhouettes, preserved occlusion metadata, layered contact
## shadows, and cloth/flame motion that never grows the node tree.

const PropKit := preload("res://game/scripts/environment/prop_kit.gd")

var _failed: int = 0
var _checks: int = 0

func _ready() -> void:
    await get_tree().process_frame
    _check_contracts()
    await _check_motion()
    _finish()

func _check_contracts() -> void:
    for kind in ["tent", "stall", "fence", "banner", "brazier", "crate", "dead_tree"]:
        var prop := PropKit.build(kind, Vector2.ZERO, 4242)
        _check("%s_builds" % kind, prop != null)
        if prop == null:
            continue
        _check("%s_kind_meta" % kind, str(prop.get_meta("prop_kind", "")) == kind)
        _check("%s_seed_meta" % kind, int(prop.get_meta("seed", -1)) == 4242)
        var occluder := prop.get_node_or_null("Occluder")
        _check("%s_occluder" % kind, occluder is LightOccluder2D)
        _check("%s_occluder_meta" % kind, bool(prop.get_meta("occluder", false)))
        _check("%s_layered_shadow" % kind, (
            prop.get_node_or_null("Shadow") != null
            and prop.get_node_or_null("ShadowMid") != null
            and prop.get_node_or_null("ShadowCore") != null
        ))
        var expects_animator: bool = kind in ["tent", "banner", "brazier"]
        _check("%s_animator_contract" % kind,
            (prop.get_node_or_null("DetailAnimator") != null) == expects_animator)
        prop.free()

    var tent_a := PropKit.build("tent", Vector2.ZERO, 77)
    var tent_b := PropKit.build("tent", Vector2.ZERO, 77)
    var body_a := tent_a.get_node_or_null("TentBody") as Polygon2D
    var body_b := tent_b.get_node_or_null("TentBody") as Polygon2D
    var body_a_text := str(body_a.polygon) if body_a != null else ""
    _check("same_seed_same_silhouette",
        body_a != null and body_b != null and body_a_text == str(body_b.polygon))
    _check("tent_has_fold_lines", (
        tent_a.get_node_or_null("TentFold0") != null
        and tent_a.get_node_or_null("TentFold2") != null
    ))
    _check("tent_has_top_light", _has_prefix(tent_a, "TentBody_Light"))
    _check("tent_has_contact_shade", _has_prefix(tent_a, "TentBody_Contact"))
    tent_a.free()
    tent_b.free()

    var tent_c := PropKit.build("tent", Vector2.ZERO, 78)
    var body_c := tent_c.get_node_or_null("TentBody") as Polygon2D
    _check("different_seed_changes_edge",
        not body_a_text.is_empty() and body_c != null and body_a_text != str(body_c.polygon))
    tent_c.free()

    _check("tent_z", PropKit.z_index_for("tent") == 20)
    _check("banner_z", PropKit.z_index_for("banner") == 42)
    _check("crate_z", PropKit.z_index_for("crate") == 5)

func _check_motion() -> void:
    var banner := PropKit.build("banner", Vector2.ZERO, 9001)
    add_child(banner)
    var cloth := banner.get_node_or_null("BannerCloth") as Polygon2D
    var before := str(cloth.polygon) if cloth != null else ""
    var before_count := banner.get_child_count()
    await get_tree().create_timer(0.28).timeout
    var after := str(cloth.polygon) if cloth != null else ""
    _check("banner_cloth_animates", not before.is_empty() and before != after)
    _check("banner_no_node_growth", banner.get_child_count() == before_count)

    var brazier := PropKit.build("brazier", Vector2.ZERO, 9002)
    add_child(brazier)
    var flame := brazier.get_node_or_null("FlameOuter") as Polygon2D
    var flame_before := flame.scale if flame != null else Vector2.ZERO
    var fire_count := brazier.get_child_count()
    await get_tree().create_timer(0.22).timeout
    var flame_after := flame.scale if flame != null else Vector2.ZERO
    _check("brazier_flame_animates", flame != null and not flame_before.is_equal_approx(flame_after))
    _check("brazier_no_node_growth", brazier.get_child_count() == fire_count)
    banner.queue_free()
    brazier.queue_free()

func _has_prefix(node: Node, prefix: String) -> bool:
    for child in node.get_children():
        if str(child.name).begins_with(prefix):
            return true
    return false

func _check(label: String, ok: bool) -> void:
    _checks += 1
    if not ok:
        _failed += 1
        print("RESULT %s:FAIL" % label)
    else:
        print("RESULT %s:PASS" % label)

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks, _failed])
    get_tree().quit(0 if _failed == 0 else 1)
