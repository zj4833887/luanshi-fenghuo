extends Node

## Guards that elite affixes do what their names promise: a summoner actually
## spawns minions through the replicated spawner path, and fire-arrow archers
## actually set the player alight instead of only gaining damage.

const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")
const ARCHER_SCENE := preload("res://game/scenes/enemies/archer.tscn")
const EnemyAffix := preload("res://game/scripts/enemies/enemy_affix.gd")
const EnemySpawner := preload("res://game/scripts/enemy_spawner.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    await _check_summoner()
    await _check_fire_arrows()
    await _check_shielded()
    await _check_frenzied()
    await _check_elite_art()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_summoner() -> void:
    var host := Node2D.new()
    add_child(host)
    var spawner: Node = EnemySpawner.new()
    spawner.name = "EnemySpawner"
    spawner.set("enemy_scene", ENEMY_SCENE)
    spawner.set("use_budget_director", false)
    spawner.set("spawn_timer", 9999.0)
    host.add_child(spawner)

    var enemy: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(enemy)
    EnemyAffix.apply(enemy, {"id": "summoner", "name": "召唤"})
    _check("summoner_meta", str(enemy.get_meta("affix_id", "")) == "summoner")
    _check("summoner_health_scaled", int(enemy.maximum_health) > 80)

    var before := spawner.get_child_count()
    spawner.call("spawn_affix_minion", Vector2(100, 500), 40, 6)
    await get_tree().process_frame
    _check("summoner_spawns_minion", spawner.get_child_count() == before + 1)
    var minion: Node = spawner.get_child(spawner.get_child_count() - 1)
    _check("summoner_minion_is_enemy", minion.is_in_group("enemies"))
    _check("summoner_minion_health", int(minion.get("maximum_health")) == 40)

    host.queue_free()
    await get_tree().process_frame

## v10 P0: affixed elites swap to the dedicated elite_general set and stack the
## matching 256x420 affix overlay directly on the animated sprite.
func _check_elite_art() -> void:
    for file in ["affix_shield.png", "affix_berserk.png", "affix_summon.png", "affix_fire_arrow.png"]:
        _check("elite_overlay_asset_" + file, ResourceLoader.exists("res://assets/actors/elite_general/" + file))
    var host := Node2D.new()
    add_child(host)

    var plain: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(plain)
    var plain_sprite: Node = plain.get_node("Sprite2D")
    _check("plain_keeps_own_art", str(plain_sprite.get("actor_id")) != "elite_general")
    _check("plain_has_no_overlay", plain_sprite.get_node_or_null("AffixOverlay") == null)

    var elite: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(elite)
    EnemyAffix.apply(elite, {"id": "shielded", "name": "护盾"})
    var sprite: Node = elite.get_node("Sprite2D")
    _check("elite_uses_elite_general_art", str(sprite.get("actor_id")) == "elite_general")
    _check("elite_art_loaded", bool(sprite.call("has_art")))
    var overlay: Sprite2D = sprite.get_node_or_null("AffixOverlay")
    _check("elite_has_overlay", overlay != null)
    if overlay != null:
        _check("elite_overlay_visible", overlay.visible)
        _check("elite_overlay_texture", overlay.texture != null \
               and overlay.texture.resource_path.ends_with("affix_shield.png"))
        _check("elite_overlay_centered", overlay.position == Vector2.ZERO)
        _check("elite_overlay_child_of_sprite", overlay.get_parent() == sprite)
    var sprite_scale: Vector2 = sprite.scale
    _check("elite_sprite_scaled_square", sprite_scale.x > 0.0 and is_equal_approx(sprite_scale.x, sprite_scale.y))

    var late: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(late)
    EnemyAffix.apply(late, {"id": "fire_arrows", "name": "火矢"})
    var late_sprite: Node = late.get_node("Sprite2D")
    _check("late_affix_swaps_art", str(late_sprite.get("actor_id")) == "elite_general")
    var late_overlay: Sprite2D = late_sprite.get_node_or_null("AffixOverlay")
    _check("late_affix_overlay_fire", late_overlay != null and late_overlay.texture != null \
           and late_overlay.texture.resource_path.ends_with("affix_fire_arrow.png"))
    host.queue_free()
    await get_tree().process_frame

func _check_fire_arrows() -> void:
    var host := Node2D.new()
    add_child(host)
    var dummy := Node2D.new()
    dummy.global_position = Vector2(300, 500)
    host.add_child(dummy)

    var plain: Node2D = ARCHER_SCENE.instantiate()
    host.add_child(plain)
    plain.set("target", dummy)
    plain.call("_attack")
    var plain_arrow: Node = host.get_child(host.get_child_count() - 1)
    _check("plain_arrow_no_burn", int(plain_arrow.get("burn_damage")) == 0)

    var fire: Node2D = ARCHER_SCENE.instantiate()
    host.add_child(fire)
    EnemyAffix.apply(fire, {"id": "fire_arrows", "name": "火矢"})
    fire.set("target", dummy)
    fire.call("_attack")
    var fire_arrow: Node = host.get_child(host.get_child_count() - 1)
    _check("fire_arrow_burn_damage", int(fire_arrow.get("burn_damage")) > 0)
    _check("fire_arrow_burn_duration", float(fire_arrow.get("burn_duration")) > 0.0)

    host.queue_free()
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL " + label)

## A shielded elite must eat damage on a real shield pool before its health
## moves, and breaking the shield must hand the next hit straight to health.
func _check_shielded() -> void:
    var host := Node2D.new()
    add_child(host)
    var enemy: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(enemy)
    EnemyAffix.apply(enemy, {"id": "shielded", "name": "护盾"})
    var shield_max := int(enemy.get("shield_maximum"))
    _check("shielded_has_shield", shield_max > 0)
    _check("shielded_shield_full", int(enemy.get("shield_points")) == shield_max)
    var health_before := int(enemy.get("current_health"))
    var absorbed := maxi(shield_max - 1, 1)
    enemy.call("receive_authority_damage", absorbed, enemy.global_position + Vector2(-60, 0))
    _check("shielded_absorbs_damage", int(enemy.get("current_health")) == health_before)
    _check("shielded_pool_drops", int(enemy.get("shield_points")) == shield_max - absorbed)
    enemy.call("receive_authority_damage", 40, enemy.global_position + Vector2(-60, 0))
    _check("shielded_breaks_to_zero", int(enemy.get("shield_points")) == 0)
    _check("shielded_then_hurts_health", int(enemy.get("current_health")) < health_before)
    host.queue_free()
    await get_tree().process_frame

## A frenzied elite must actually change behaviour at the threshold: faster
## movement and a shorter swing interval, not just a red tint.
func _check_frenzied() -> void:
    var host := Node2D.new()
    add_child(host)
    var enemy: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(enemy)
    EnemyAffix.apply(enemy, {"id": "frenzied", "name": "狂暴"})
    var speed_before := float(enemy.get("move_speed"))
    var interval_before := float(enemy.get("attack_interval"))
    _check("frenzied_not_active_at_full", not bool(enemy.call("is_frenzied")))

    var max_health := int(enemy.get("maximum_health"))
    enemy.call("receive_authority_damage", int(float(max_health) * 0.7), enemy.global_position + Vector2(-60, 0))
    enemy.call("_tick_affix_state", 0.016)
    _check("frenzied_triggers_below_40", bool(enemy.call("is_frenzied")))
    _check("frenzied_moves_faster", float(enemy.get("move_speed")) > speed_before)
    _check("frenzied_swings_faster", float(enemy.get("attack_interval")) < interval_before)

    enemy.call("_tick_affix_state", 0.016)
    var speed_after := float(enemy.get("move_speed"))
    enemy.call("_tick_affix_state", 0.016)
    _check("frenzied_does_not_compound", is_equal_approx(float(enemy.get("move_speed")), speed_after))
    host.queue_free()
    await get_tree().process_frame
