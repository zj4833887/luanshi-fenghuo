extends Node

const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const BOSS_IDS := [
    "lvbu", "zhangjiao", "yanliang", "wenchou", "zhouyu",
    "simayi", "zuoci", "menghuo", "zhurong",
]

var _failed: int = 0
var _total: int = 0


func _ready() -> void:
    await get_tree().process_frame
    for boss_id in BOSS_IDS:
        var boss := BOSS_SCENE.instantiate()
        add_child(boss)
        boss.configure(boss_id)
        boss.set_physics_process(false)
        await get_tree().process_frame
        _check(boss_id + ":idle", boss.get_visual_state_name() == "idle")
        _check(boss_id + ":idle_frame", boss.get_visual_frame_index() >= 0 and boss.get_visual_frame_index() <= 5)

        boss._prepare_skill(0.4)
        _check(boss_id + ":skill", boss.get_visual_state_name() == "skill")
        _check(boss_id + ":skill_frame", boss.get_visual_frame_index() >= 12)
        boss.advance_visual_state(0.6)
        _check(boss_id + ":skill_returns_idle", boss.get_visual_state_name() == "idle")

        boss.attack_windup = 0.2
        boss._begin_attack_windup()
        _check(boss_id + ":attack", boss.get_visual_state_name() == "attack")
        boss.advance_visual_state(0.5)
        _check(boss_id + ":attack_returns_idle", boss.get_visual_state_name() == "idle")

        boss.health_changed.emit(10, boss.maximum_health)
        _check(boss_id + ":hit", boss.get_visual_state_name() == "hit")
        boss.advance_visual_state(0.3)
        _check(boss_id + ":hit_returns_idle", boss.get_visual_state_name() == "idle")

        boss.health_changed.emit(0, boss.maximum_health)
        _check(boss_id + ":death", boss.get_visual_state_name() == "death")
        _check(boss_id + ":death_frame", boss.get_visual_frame_index() == 17)
        boss.advance_visual_state(2.0)
        _check(boss_id + ":death_holds", boss.get_visual_state_name() == "death")

        var sprite := boss.get_node_or_null("Sprite2D") as Sprite2D
        _check(boss_id + ":texture", sprite != null and sprite.texture != null)
        if sprite != null and sprite.texture != null:
            _check(boss_id + ":texture_size", sprite.texture.get_size() == Vector2(768, 768))
        boss.queue_free()
        await get_tree().process_frame
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
