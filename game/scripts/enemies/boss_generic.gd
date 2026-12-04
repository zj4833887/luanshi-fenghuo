extends "res://game/scripts/enemy.gd"

signal boss_defeated

const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const ARROW_SCENE := preload("res://game/scenes/enemies/arrow.tscn")
const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const ITEM_PICKUP_SCENE := preload("res://game/scenes/objects/item_pickup.tscn")

var boss_id: String = "zhangjiao"
var boss_name: String = ""
var _config: Dictionary = {}
var _ability_timer: float = 4.0
var _charge_timer: float = 0.0
var _charge_direction: float = 1.0
var _is_charging: bool = false

# Boss art ids. The P1-1 delivery provides 18 individual frames per character
# under res://assets/actors/bosses/<id>/; actor_animation falls back to the
# legacy 6x3 strips when those frames are absent.
const BOSS_ART := {
    "lvbu": "lvbu",
    "zhangjiao": "zhangjiao",
    "yanliang": "yanliang",
    "wenchou": "wenchou",
    "zhouyu": "zhouyu",
    "simayi": "simayi",
    "menghuo": "menghuo",
    "zhurong": "zhurong",
    "zuoci": "zuoci",
    "yanliang_wenchou": "yanliang",
}

# Placeholder strips for aliases whose real frames are missing, plus a tint so
# each one reads differently on screen.
const BOSS_ART_FALLBACK := {
    "yanliang_wenchou": {"art": "spearman_blue", "tint": Color(0.72, 0.84, 1.0)},
    "menghuo": {"art": "infantry_yellow", "tint": Color(1.0, 0.82, 0.62)},
    "zhouyu": {"art": "archer_yellow", "tint": Color(1.0, 0.78, 0.6)},
    "simayi": {"art": "zhugeliang", "tint": Color(0.78, 0.74, 1.0)},
    "zuoci": {"art": "zhugeliang", "tint": Color(0.86, 0.96, 1.0)},
}

func configure(id_value: String) -> void:
    boss_id = id_value
    _config = BossDatabase.get_boss(boss_id)
    if _config.is_empty():
        _config = BossDatabase.get_boss("zhangjiao")
    boss_name = str(_config.get("name", "Boss"))
    maximum_health = int(_config.get("health", 800))
    current_health = maximum_health
    attack_damage = int(_config.get("damage", 22))
    move_speed = float(_config.get("speed", 100.0))
    attack_interval = float(_config.get("interval", 2.0))
    attack_range = float(_config.get("range", 90.0))
    coin_count = int(_config.get("coins", 12))
    name = "Boss_%s" % boss_id
    _apply_look()

func _apply_boss_art() -> void:
    var art_sprite := get_node_or_null("Sprite2D")
    if art_sprite == null or not art_sprite.has_method("set_actor_id"):
        return
    var art_name := str(BOSS_ART.get(boss_id, ""))
    var tint := Color(1.0, 1.0, 1.0)
    if art_name == "":
        return
    art_sprite.display_height = 178.0
    art_sprite.set_actor_id(art_name)
    if art_sprite.has_method("has_art") and art_sprite.has_art():
        art_sprite.modulate = tint
        var body_visual := get_node_or_null("Visual") as Polygon2D
        if body_visual != null:
            body_visual.visible = false
        return
    if not BOSS_ART_FALLBACK.has(boss_id):
        return
    var fallback: Dictionary = BOSS_ART_FALLBACK[boss_id]
    art_sprite.set_actor_id(str(fallback["art"]))
    if art_sprite.has_method("has_art") and art_sprite.has_art():
        art_sprite.modulate = fallback["tint"]
        var fallback_visual := get_node_or_null("Visual") as Polygon2D
        if fallback_visual != null:
            fallback_visual.visible = false

func _apply_look() -> void:
    var visual_node := get_node_or_null("Visual") as Polygon2D
    if visual_node != null:
        visual_node.color = _config.get("color", Color(0.55, 0.2, 0.2))
    var body_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body_shape != null and body_shape.shape is RectangleShape2D:
        var rect := body_shape.shape as RectangleShape2D
        var size_value: Vector2 = _config.get("body_size", Vector2(64, 110))
        rect.size = size_value
        if visual_node != null:
            visual_node.polygon = PackedVector2Array([
                Vector2(-size_value.x * 0.5, -size_value.y * 0.5),
                Vector2(size_value.x * 0.5, -size_value.y * 0.5),
                Vector2(size_value.x * 0.5, size_value.y * 0.5),
                Vector2(-size_value.x * 0.5, size_value.y * 0.5)
            ])
    var label := get_node_or_null("NameLabel") as Label
    if label != null:
        label.text = "%s · %s" % [boss_name, str(_config.get("title", ""))]
    _apply_boss_art()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    if _is_charging:
        velocity.x = _charge_direction * move_speed * 3.2
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        _sync_network_position()
        _charge_timer -= delta
        if _charge_timer <= 0.0:
            _is_charging = false
        return
    super._physics_process(delta)
    _tick_ability(delta)

func _tick_ability(delta: float) -> void:
    _ability_timer -= delta
    if _ability_timer > 0.0:
        return
    _ability_timer = float(_config.get("ability_interval", 6.0))
    match str(_config.get("ability", "summon")):
        "summon":
            if boss_id == "zhangjiao":
                _ability_zhangjiao_thunder()
            elif boss_id == "menghuo":
                _ability_menghuo_beasts()
            else:
                _ability_summon()
        "volley":
            if boss_id == "zhouyu":
                _ability_zhouyu_fire_volley()
            elif boss_id == "zuoci":
                _ability_zuoci_illusions()
            else:
                _ability_volley()
        "charge":
            if boss_id == "lvbu":
                _ability_lvbu_halberd()
            else:
                _ability_charge()
        "blink":
            if boss_id == "simayi":
                _ability_simayi_formation()
            else:
                _ability_blink()

func _ability_summon() -> void:
    if target == null or not is_instance_valid(target):
        return
    var count := int(_config.get("ability_power", 2))
    for index in count:
        var minion := ENEMY_SCENE.instantiate()
        minion.maximum_health = int(60 + difficulty_bonus_health())
        minion.attack_damage = maxi(attack_damage / 3, 6)
        get_parent().add_child(minion)
        minion.global_position = global_position + Vector2(
            randf_range(-140.0, 140.0), -20.0
        )

func difficulty_bonus_health() -> int:
    return int(maximum_health * 0.08)

func _ability_volley() -> void:
    if target == null or not is_instance_valid(target):
        return
    var count := int(_config.get("ability_power", 3))
    var base_direction := (target.global_position - global_position).normalized()
    for index in count:
        var spread := (float(index) - float(count - 1) * 0.5) * 0.16
        var arrow := ARROW_SCENE.instantiate()
        arrow.direction = base_direction.rotated(spread)
        arrow.damage = maxi(attack_damage / 2, 6)
        get_parent().add_child(arrow)
        arrow.global_position = global_position + Vector2(0, -18)

func _ability_charge() -> void:
    if target == null or not is_instance_valid(target):
        return
    _charge_direction = signf(target.global_position.x - global_position.x)
    if _charge_direction == 0.0:
        _charge_direction = 1.0
    _is_charging = true
    _charge_timer = 0.45

func _ability_blink() -> void:
    if target == null or not is_instance_valid(target):
        return
    var offset := -signf(target.global_position.x - global_position.x)
    if offset == 0.0:
        offset = 1.0
    global_position = target.global_position + Vector2(offset * 180.0, -40.0)
    _ability_volley()

func _ability_zhangjiao_thunder() -> void:
    if target == null or not is_instance_valid(target):
        return
    _ability_summon()
    for strike_index in 2:
        var strike := ARROW_SCENE.instantiate()
        var offset := Vector2(
            randf_range(-220.0, 220.0),
            randf_range(-60.0, 40.0)
        )
        strike.direction = Vector2.DOWN
        strike.speed = 760.0
        strike.damage = maxi(attack_damage / 2, 6)
        strike.lifetime = 1.4
        get_parent().add_child(strike)
        strike.global_position = target.global_position + offset + Vector2(0, -620)

func _ability_lvbu_halberd() -> void:
    _ability_charge()
    _charge_timer = 0.7
    for shockwave in get_tree().get_nodes_in_group("players"):
        if shockwave.global_position.distance_to(global_position) <= 220.0:
            BattleAuthority.request_player_damage(
                int(shockwave.network_owner_id),
                maxi(attack_damage / 2, 8),
                global_position
            )

func _ability_zhouyu_fire_volley() -> void:
    if target == null or not is_instance_valid(target):
        return
    var count := int(_config.get("ability_power", 3)) + 2
    var base_direction := (target.global_position - global_position).normalized()
    for index in count:
        var spread := (float(index) - float(count - 1) * 0.5) * 0.13
        var arrow := ARROW_SCENE.instantiate()
        arrow.direction = base_direction.rotated(spread)
        arrow.damage = maxi(attack_damage / 2, 6)
        arrow.burn_damage = maxi(attack_damage / 4, 4)
        arrow.burn_duration = 2.5
        get_parent().add_child(arrow)
        arrow.global_position = global_position + Vector2(0, -18)

func _ability_simayi_formation() -> void:
    _ability_blink()
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.global_position.distance_to(global_position) <= 260.0:
            BattleAuthority.request_enemy_slow(player_node, 0.45, 2.0)

func _ability_menghuo_beasts() -> void:
    _ability_summon()
    for minion in get_tree().get_nodes_in_group("enemies"):
        if minion == self or minion.global_position.distance_to(global_position) > 320.0:
            continue
        if "move_speed" in minion:
            minion.move_speed *= 1.25

func _ability_zuoci_illusions() -> void:
    _ability_volley()
    var echo_count := 2
    for echo_index in echo_count:
        var offset := -160.0 if echo_index == 0 else 160.0
        var echo_position := global_position + Vector2(offset, 0)
        var arrow := ARROW_SCENE.instantiate()
        var direction_to_target := (target.global_position - echo_position).normalized()
        arrow.direction = direction_to_target
        arrow.damage = maxi(attack_damage / 3, 5)
        get_parent().add_child(arrow)
        arrow.global_position = echo_position

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    var was_alive := current_health > 0
    super.receive_authority_damage(amount, source_position)
    if was_alive and current_health <= 0:
        _spawn_relic_reward()
        boss_defeated.emit()

## Bosses are the only source of relics. Draw one the run does not already own,
## so the drop is always a real upgrade instead of a duplicate pickup.
func _spawn_relic_reward() -> void:
    if not BattleAuthority.is_authority:
        return
    var relic := ItemDatabase.get_unclaimed_relic(_owned_item_ids())
    if relic.is_empty():
        return
    var pickup := ITEM_PICKUP_SCENE.instantiate()
    get_parent().add_child(pickup)
    pickup.global_position = global_position + Vector2(0.0, -20.0)
    pickup.set("item", relic)

## Collects every item id currently held by any player so the relic roll can skip
## duplicates.
func _owned_item_ids() -> Array:
    var owned: Array = []
    for player in get_tree().get_nodes_in_group("players"):
        var runtime: Node = player.get("item_runtime")
        if runtime == null:
            continue
        if runtime.has_method("get_owned_item_ids"):
            owned.append_array(runtime.get_owned_item_ids())
    return owned
