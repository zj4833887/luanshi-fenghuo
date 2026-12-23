extends Node

## Verifies 2D light occluders: the palisade, the ground slab and the gate arch
## must all have geometry, the key light must actually cast shadows, and the
## polygon helpers must stay convex/simple because Godot silently produces
## garbage shadows from self-intersecting occluder polygons.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const LightOccluders := preload("res://game/scripts/environment/light_occluders.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- polygon helpers ---
    var rect: OccluderPolygon2D = LightOccluders.rect(Vector2(100, 60))
    _check("rect_has_four_points", rect.polygon.size() == 4)
    _check("rect_is_closed", rect.closed)
    _check("rect_is_convex", _is_convex(rect.polygon))

    var plank: OccluderPolygon2D = LightOccluders.plank(12.0, 300.0, 13.0)
    _check("plank_has_five_points", plank.polygon.size() == 5)
    _check("plank_is_convex", _is_convex(plank.polygon))

    var ground: OccluderPolygon2D = LightOccluders.ground(1400.0, 600.0)
    _check("ground_has_four_points", ground.polygon.size() == 4)
    _check("ground_is_convex", _is_convex(ground.polygon))

    # --- attach reuses instead of stacking ---
    var host := Node2D.new()
    add_child(host)
    LightOccluders.attach(host, rect, "Occ")
    LightOccluders.attach(host, rect, "Occ")
    _check("attach_reuses_node", LightOccluders.count_under(host) == 1)
    var attached := host.get_node_or_null("Occ") as LightOccluder2D
    _check("attach_sets_occluder", attached != null and attached.occluder != null)
    _check("attach_sets_light_mask", attached != null and attached.occluder_light_mask == 1)
    host.queue_free()

    # --- live battle scene builds them ---
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 2026)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 5:
        await get_tree().physics_frame

    var left_wall := scene.get_node_or_null("RoomWall_left")
    var right_wall := scene.get_node_or_null("RoomWall_right")
    _check("left_wall_has_occluder",
        left_wall != null and left_wall.get_node_or_null("LightOccluder") != null)
    _check("right_wall_has_occluder",
        right_wall != null and right_wall.get_node_or_null("LightOccluder") != null)

    var ground_node := scene.get_node_or_null("Ground")
    _check("ground_has_occluder",
        ground_node != null and ground_node.get_node_or_null("GroundOccluder") != null)

    var total_occluders := LightOccluders.count_under(scene)
    _check("scene_has_multiple_occluders", total_occluders >= 3)

    # --- the key light must cast shadows ---
    var pipeline: Node = scene.get("lighting_pipeline")
    _check("pipeline_present", pipeline != null and is_instance_valid(pipeline))
    if pipeline != null:
        var key := pipeline.get_node_or_null("KeyLight") as PointLight2D
        _check("key_light_exists", key != null)
        _check("key_light_casts_shadows", key != null and key.shadow_enabled)
        var rim := pipeline.get_node_or_null("RimLight") as PointLight2D
        # The rim light deliberately does not cast: a second shadow pass doubled
        # cost for no visible gain in the bench.
        _check("rim_light_skips_shadows", rim == null or not rim.shadow_enabled)

    # --- props on the walk line block light too ---
    var props_with_occluders := 0
    for node in get_tree().get_nodes_in_group("world_props"):
        if is_instance_valid(node) and node.get_node_or_null("PropOccluder") != null:
            props_with_occluders += 1
    _check("props_have_occluders", props_with_occluders > 0)

    # --- quality tiers ---
    if pipeline != null:
        pipeline.call("set_quality_tier", "low")
        var low_state: Dictionary = pipeline.call("get_light_state")
        _check("low_tier_no_shadows", not bool(low_state.get("shadows", true)))
        _check("low_tier_reports_low", str(low_state.get("quality")) == "low")
        var low_key := pipeline.get_node_or_null("KeyLight") as PointLight2D
        _check("low_tier_key_shadows_off", low_key == null or not low_key.shadow_enabled)
        var low_rim := pipeline.get_node_or_null("RimLight") as PointLight2D
        _check("low_tier_rim_hidden", low_rim == null or not low_rim.visible)

        pipeline.call("set_quality_tier", "high")
        var high_state: Dictionary = pipeline.call("get_light_state")
        _check("high_tier_shadows_on", bool(high_state.get("shadows", false)))
        var high_key := pipeline.get_node_or_null("KeyLight") as PointLight2D
        _check("high_tier_key_shadows_on", high_key != null and high_key.shadow_enabled)

    # --- occluders survive a room swap ---
    var rooms: Node = scene.get("room_manager")
    var director: Node = scene.get("wave_director")
    if rooms != null and director != null:
        director.wave_cleared.emit(0, int(rooms.get("total_rooms")))
        await get_tree().create_timer(0.5).timeout
        var targets: Array = rooms.call("door_targets")
        if not targets.is_empty():
            rooms.call("enter_node", int(targets[0]))
            for _i in 90:
                await get_tree().physics_frame
                if not bool(rooms.get("is_transitioning")):
                    break
            _check("occluders_after_room_swap", LightOccluders.count_under(scene) >= 3)
            var bounds: Vector2 = rooms.call("current_bounds")
            var wall_now := scene.get_node_or_null("RoomWall_left")
            _check("wall_moved_with_room", wall_now != null
                and wall_now.global_position.x < bounds.x + 1.0)
        else:
            _check("occluders_after_room_swap", false)
            _check("wall_moved_with_room", false)

    _finish()

## Convexity + simplicity check: every cross product of consecutive edges must
## keep the same sign, which rules out the self-intersections that make Godot
## produce broken shadow volumes.
func _is_convex(points: PackedVector2Array) -> bool:
    var count := points.size()
    if count < 3:
        return false
    var sign_seen := 0
    for i in count:
        var a := points[i]
        var b := points[(i + 1) % count]
        var c := points[(i + 2) % count]
        var cross := (b - a).cross(c - b)
        if absf(cross) < 0.0001:
            continue
        var current := 1 if cross > 0.0 else -1
        if sign_seen == 0:
            sign_seen = current
        elif current != sign_seen:
            return false
    return sign_seen != 0

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
