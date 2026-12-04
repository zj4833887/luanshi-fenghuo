extends Node

## Verifies the lighting/glow pipeline actually installs the nodes it claims to,
## with the settings that make the art read as lit rather than flat:
## WorldEnvironment with ACES + glow, a CanvasModulate ambient, and a key light
## that follows the local player and survives a room swap.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const LightingPipeline := preload("res://game/scripts/environment/lighting_pipeline.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- unit: the pipeline builds what it promises ---
    var host := Node2D.new()
    add_child(host)
    var pipeline: Node = LightingPipeline.new()
    host.add_child(pipeline)
    await get_tree().process_frame

    _check("env_node_created", host.get_node_or_null("WorldEnvironment") != null)
    _check("pipeline_reports_environment", bool(pipeline.call("has_environment")))
    _check("glow_enabled", bool(pipeline.call("glow_active")))

    var world_env := host.get_node_or_null("WorldEnvironment") as WorldEnvironment
    var env := world_env.environment if world_env != null else null
    _check("env_has_environment_resource", env != null)
    if env != null:
        _check("tonemap_is_aces", env.tonemap_mode == Environment.TONE_MAPPER_ACES)
        _check("glow_intensity_positive", env.glow_intensity > 0.0)
        _check("glow_blend_is_softlight",
            env.glow_blend_mode == Environment.GLOW_BLEND_MODE_SOFTLIGHT)
        # Threshold must stay high or the sepia ground blooms into a haze.
        # Measured: 0.92 blew the sky to white on the chapter1 plate.
        _check("glow_threshold_above_plate_luma", env.glow_hdr_threshold >= 1.0)
        _check("exposure_not_blown", env.tonemap_exposure <= 1.0)
        _check("adjustment_enabled", env.adjustment_enabled)

    _check("ambient_modulate_created", host.get_node_or_null("BattleCanvasModulate") != null)
    var modulate := host.get_node_or_null("BattleCanvasModulate") as CanvasModulate
    _check("ambient_is_warm",
        modulate != null and modulate.color.r >= modulate.color.b)

    # --- key light follows the player ---
    var target := Node2D.new()
    host.add_child(target)
    target.global_position = Vector2(400, 300)
    pipeline.call("attach_key_light", target)
    await get_tree().process_frame
    var key := pipeline.get_node_or_null("KeyLight") as PointLight2D
    _check("key_light_created", key != null)
    if key != null:
        _check("key_light_has_texture", key.texture != null)
        _check("key_light_additive", key.blend_mode == Light2D.BLEND_MODE_ADD)
        var before := key.global_position
        target.global_position = Vector2(900, 420)
        await get_tree().process_frame
        await get_tree().process_frame
        _check("key_light_follows_player", key.global_position.distance_to(before) > 100.0)

    # --- shared texture is reused, not rebuilt per light ---
    var a: Texture2D = LightingPipeline.radial_texture()
    var b: Texture2D = LightingPipeline.radial_texture()
    _check("radial_texture_shared", a == b)

    # --- runtime knobs ---
    pipeline.call("set_glow", 0.9)
    _check("set_glow_applies", env != null and is_equal_approx(env.glow_intensity, 0.9))
    pipeline.call("set_ambient", Color(0.5, 0.6, 0.7, 1.0))
    _check("set_ambient_applies",
        modulate != null and is_equal_approx(modulate.color.b, 0.7))

    # --- rim light separates the hero silhouette from the painted backdrop ---
    var rim := pipeline.get_node_or_null("RimLight") as PointLight2D
    _check("rim_light_created", rim != null)
    if rim != null:
        _check("rim_light_additive", rim.blend_mode == Light2D.BLEND_MODE_ADD)
        _check("rim_light_cooler_than_key", rim.color.b > rim.color.r)

    # --- per-chapter grade actually changes the rig ---
    pipeline.call("apply_chapter_preset", "chapter3")
    var night_state: Dictionary = pipeline.call("get_light_state")
    var night_ambient: Color = night_state.get("ambient", Color.WHITE)
    _check("chapter3_preset_is_cold", night_ambient.b > night_ambient.r)
    pipeline.call("apply_chapter_preset", "chapter2")
    var fire_state: Dictionary = pipeline.call("get_light_state")
    var fire_ambient: Color = fire_state.get("ambient", Color.WHITE)
    _check("chapter2_preset_is_warm", fire_ambient.r > fire_ambient.b)
    _check("chapter_presets_differ", not night_ambient.is_equal_approx(fire_ambient))

    # --- teardown removes only what it created ---
    pipeline.call("teardown")
    await get_tree().process_frame
    _check("teardown_removes_key_light", pipeline.get_node_or_null("KeyLight") == null)
    _check("teardown_removes_rim_light", pipeline.get_node_or_null("RimLight") == null)
    _check("teardown_removes_env", host.get_node_or_null("WorldEnvironment") == null)
    host.queue_free()

    # --- live battle scene wires it up ---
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
    for _i in 4:
        await get_tree().physics_frame

    var live: Node = scene.get("lighting_pipeline")
    _check("battle_has_pipeline", live != null and is_instance_valid(live))
    _check("battle_env_installed", scene.get_node_or_null("WorldEnvironment") != null)
    _check("battle_ambient_installed", scene.get_node_or_null("BattleCanvasModulate") != null)
    if live != null:
        var live_key := live.get_node_or_null("KeyLight") as PointLight2D
        _check("battle_key_light_on_player", live_key != null)

    # Room swap must re-anchor the light, not leave it behind in the old room.
    var rooms: Node = scene.get("room_manager")
    var player: Node = scene.get("player")
    if rooms != null and player != null and live != null:
        var targets: Array = rooms.call("door_targets")
        if targets.is_empty():
            # Open the gates the same way a cleared room would.
            var director: Node = scene.get("wave_director")
            director.wave_cleared.emit(0, int(rooms.get("total_rooms")))
            await get_tree().create_timer(0.5).timeout
            targets = rooms.call("door_targets")
        if not targets.is_empty():
            rooms.call("enter_node", int(targets[0]))
            for _i in 90:
                await get_tree().physics_frame
                if not bool(rooms.get("is_transitioning")):
                    break
            var key_after := live.get_node_or_null("KeyLight") as PointLight2D
            var bounds: Vector2 = rooms.call("current_bounds")
            _check("key_light_followed_into_new_room", key_after != null
                and key_after.global_position.x >= bounds.x
                and key_after.global_position.x <= bounds.y)
        else:
            _check("key_light_followed_into_new_room", false)

    _finish()

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
