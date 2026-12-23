extends Node

## Proves every playable hero actually reaches the battlefield: the selected
## character id flows into player.gd, the stat block from CharacterDatabase is
## applied verbatim, and the sprite loads the per-hero 6-action frame library
## instead of falling back to a placeholder.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const HERO_ORDER := ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong"]

var _checks: Array[String] = []
var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    for hero_id in HERO_ORDER:
        await _check_hero(hero_id)
    _finish()

func _check_hero(hero_id: String) -> void:
    print("ROSTER checking ", hero_id)
    var data: Dictionary = CharacterDatabase.get_character(hero_id)
    _check("%s_in_database" % hero_id, not data.is_empty(), "missing from CharacterDatabase")

    var scene: Node = BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", hero_id)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(0.9).timeout
    print("ROSTER spawned ", hero_id)

    var player: Node = scene.get("player")
    if player == null:
        _check("%s_player_spawned" % hero_id, false, "scene.player is null")
        scene.queue_free()
        await get_tree().process_frame
        return

    _check("%s_id_applied" % hero_id, str(player.get("character_id")) == hero_id, "got %s" % str(player.get("character_id")))
    _check(
        "%s_health" % hero_id,
        int(player.get("maximum_health")) == int(data.get("health", -1)),
        "got %d want %d" % [int(player.get("maximum_health")), int(data.get("health", -1))]
    )
    _check(
        "%s_damage" % hero_id,
        int(player.get("attack_damage")) == int(data.get("damage", -1)),
        "got %d want %d" % [int(player.get("attack_damage")), int(data.get("damage", -1))]
    )
    _check(
        "%s_speed" % hero_id,
        absf(float(player.get("move_speed")) - float(data.get("speed", 0.0))) < 0.5,
        "got %.1f want %.1f" % [float(player.get("move_speed")), float(data.get("speed", 0.0))]
    )
    _check(
        "%s_skill_cooldown" % hero_id,
        absf(float(player.get("skill_cooldown")) - float(data.get("skill_cooldown", 0.0))) < 0.01,
        "got %.2f want %.2f" % [float(player.get("skill_cooldown")), float(data.get("skill_cooldown", 0.0))]
    )

    var sprite: Node = player.get_node_or_null("Sprite2D")
    if sprite == null:
        _check("%s_sprite" % hero_id, false, "missing Sprite2D")
    else:
        _check("%s_has_art" % hero_id, bool(sprite.call("has_art")), "actor_animation loaded no art")
        _check("%s_actor_id" % hero_id, str(sprite.get("actor_id")) == hero_id, "got %s" % str(sprite.get("actor_id")))
        _check("%s_sprite_visible" % hero_id, bool(sprite.visible), "sprite hidden")
        var art_height: float = float(sprite.get("display_height"))
        _check("%s_display_height" % hero_id, art_height > 100.0, "display_height=%.1f" % art_height)

    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    print("ROSTER done ", hero_id)

func _check(name: String, ok: bool, detail: String = "") -> void:
    if ok:
        _checks.append("%s:PASS" % name)
    else:
        _failed += 1
        _checks.append("%s:FAIL(%s)" % [name, detail])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    get_tree().quit(0 if _failed == 0 else 1)
