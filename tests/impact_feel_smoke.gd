extends Node

## Guards the graded impact path: light and heavy hits must spawn visibly
## different numbers of sparks, positional audio must resolve, and every
## spawned effect must still free itself.

const VfxDirector := preload("res://game/scripts/vfx/vfx_director.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    _check("spatial_pool_ready", AudioDirector.get_spatial_player_count() >= 12)
    AudioDirector.play_at("hit_flesh", Vector2(420.0, 240.0), 0.0, 1.0)
    _check("spatial_audio_resolves", AudioDirector.has_sound("hit_flesh"))

    var flash_host := Node2D.new()
    get_tree().root.add_child(flash_host)
    var flash := VfxDirector.spawn_hit_flash(flash_host, Vector2.ZERO, 1.8)
    _check("flash_spawns", flash != null)
    if flash != null:
        _check("flash_intensity_applied", is_equal_approx(float(flash.get("intensity")), 1.8))

    var light_host := Node2D.new()
    var heavy_host := Node2D.new()
    get_tree().root.add_child(light_host)
    get_tree().root.add_child(heavy_host)
    VfxDirector.impact(light_host, Vector2(100.0, 100.0), "hit", 0.5, "flesh")
    VfxDirector.impact(heavy_host, Vector2(200.0, 100.0), "hit", 1.7, "armor")
    await get_tree().process_frame
    var light_count := light_host.get_child_count()
    var heavy_count := heavy_host.get_child_count()
    _check("light_hit_spawns", light_count >= 2)
    _check("heavy_hit_has_more_sparks", heavy_count > light_count)

    VfxDirector.impact(light_host, Vector2(100.0, 100.0), "crit", 1.5, "flesh")
    VfxDirector.impact(heavy_host, Vector2(200.0, 100.0), "kill", 1.0, "flesh")
    var drained := await _wait_until_empty(light_host, 1.4)
    drained = drained and await _wait_until_empty(heavy_host, 1.4)
    drained = drained and await _wait_until_empty(flash_host, 1.4)
    _check("effects_free_themselves", drained)

    light_host.queue_free()
    heavy_host.queue_free()
    flash_host.queue_free()
    _finish()

func _wait_until_empty(host: Node2D, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if host.get_child_count() == 0:
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return host.get_child_count() == 0

func _check(label: String, ok: bool) -> void:
    if not ok:
        _failed += 1
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    print("RESULT " + " ".join(_checks))
    get_tree().quit(1 if _failed > 0 else 0)
