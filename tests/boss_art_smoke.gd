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
        await get_tree().process_frame
        var sprite := boss.get_node_or_null("Sprite2D") as Sprite2D
        var art := boss.get_node_or_null("Visual") as Polygon2D
        _check(boss_id + ":sprite", sprite != null and sprite.texture != null)
        _check(boss_id + ":visual_hidden", art != null and not art.visible)
        if sprite != null and sprite.texture != null:
            _check(boss_id + ":texture_size", sprite.texture.get_size() == Vector2(768, 768))
            _check(boss_id + ":hframes", sprite.hframes == 1)
        boss.queue_free()
        await get_tree().process_frame
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
