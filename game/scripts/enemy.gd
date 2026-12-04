extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal died

@export var move_speed: float = 120.0
@export var maximum_health: int = 80
@export var attack_damage: int = 10
@export var attack_interval: float = 1.5
@export var attack_range: float = 60.0
@export var coin_count: int = 1
@export var depth_speed: float = 150.0
@export var depth_limit: float = 96.0
@export var depth_attack_tolerance: float = 52.0

var current_health: int
var attack_timer: float = 0.0
var target: Node2D
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var network_enemy_id: int = 0
var _last_hit_attacker: Node = null
var _stun_timer: float = 0.0
var _base_modulate: Color = Color(1, 1, 1, 1)
var depth_offset: float = 0.0
var _base_sprite_offset: Vector2 = Vector2.ZERO
var _summon_timer: float = 6.0
var facing: int = 1

const DEATH_EFFECT_SCENE := preload("res://game/scenes/vfx/death_effect.tscn")
const COIN_SCENE := preload("res://game/scenes/objects/coin.tscn")

## Elite affix colour layers. Applied as a tint on top of the actor art so an
## elite stays readable even when the placeholder Polygon2D is hidden.
const AFFIX_TINTS := {
    "shielded": Color(0.58, 0.76, 1.0),
    "frenzied": Color(1.0, 0.48, 0.42),
    "summoner": Color(0.84, 0.6, 1.0),
    "fire_arrows": Color(1.0, 0.7, 0.38),
}
const AFFIX_TINT_BLEND := 0.45

@onready var sprite: Sprite2D = $Sprite2D
@onready var visual: Polygon2D = get_node_or_null("Visual")

@export var art_id: String = ""
## Multiplies into the actor art so variants that share one source sheet (for
## example the shieldman, which reuses the blue infantry frames) still read as
## a different unit at a glance.
@export var art_tint: Color = Color(1, 1, 1, 1)

func _ready() -> void:
    current_health = maximum_health
    _apply_enemy_art()
    if sprite != null:
        _base_sprite_offset = sprite.position
    if sprite != null:
        _base_modulate = sprite.modulate
    if Progression != null:
        Progression.discover_enemy(str(get_meta("enemy_id", scene_file_path.get_file().get_basename())))
    refresh_affix_visual()

func _apply_enemy_art() -> void:
    if sprite == null or not sprite.has_method("set_actor_id"):
        return
    var art := art_id
    if art == "":
        art = str(get_meta("art_id", ""))
    if art == "":
        return
    sprite.display_height = 132.0
    sprite.set_actor_id(art)
    if sprite.has_method("has_art") and sprite.has_art():
        if visual != null:
            visual.visible = false
        sprite.modulate = art_tint

func _draw() -> void:
    _draw_affix_marker()
    if current_health <= 0 or current_health >= maximum_health:
        return
    var health_ratio := float(current_health) / float(maximum_health)
    draw_rect(Rect2(-20, -58, 40, 6), Color(0.0, 0.0, 0.0, 0.5))
    draw_rect(Rect2(-20, -58, 40.0 * health_ratio, 6), Color(0.753, 0.224, 0.224))

## Small diamond over the head so an elite is identifiable even before it takes
## a hit and the tint alone is not enough in a crowded wave.
func _draw_affix_marker() -> void:
    var affix_id := str(get_meta("affix_id", ""))
    if not AFFIX_TINTS.has(affix_id):
        return
    var marker_color: Color = AFFIX_TINTS[affix_id]
    var center := Vector2(0.0, -72.0)
    draw_colored_polygon(
        PackedVector2Array([
            center + Vector2(0.0, -8.0),
            center + Vector2(8.0, 0.0),
            center + Vector2(0.0, 8.0),
            center + Vector2(-8.0, 0.0),
        ]),
        Color(0.05, 0.04, 0.07, 0.78)
    )
    draw_colored_polygon(
        PackedVector2Array([
            center + Vector2(0.0, -5.5),
            center + Vector2(5.5, 0.0),
            center + Vector2(0.0, 5.5),
            center + Vector2(-5.5, 0.0),
        ]),
        marker_color
    )

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if _stun_timer > 0.0:
        _stun_timer -= delta
        velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        return
    _tick_summoner(delta)

    if target == null or not is_instance_valid(target):
        target = _find_nearest_player()
        return

    var direction_x := target.global_position.x - global_position.x
    velocity.x = signf(direction_x) * move_speed
    var target_depth := clampf(float(target.get("depth_offset")), -depth_limit, depth_limit)
    depth_offset = move_toward(depth_offset, target_depth, depth_speed * delta)
    if not is_on_floor():
        velocity.y += gravity * delta

    attack_timer -= delta
    var in_depth_range := absf(target_depth - depth_offset) <= depth_attack_tolerance
    if absf(direction_x) <= attack_range and in_depth_range and attack_timer <= 0.0:
        attack_timer = attack_interval
        _attack()

    if absf(direction_x) > attack_range * 0.5:
        facing = 1 if direction_x > 0 else -1
        if sprite.has_method("set_facing"):
            sprite.set_facing(facing)
        else:
            sprite.flip_h = direction_x < 0
    if sprite.has_method("play_walk"):
        if absf(direction_x) > attack_range:
            sprite.play_walk()
        else:
            sprite.play_idle()
    if sprite != null:
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * 0.5)
    z_index = int(depth_offset)
    move_and_slide()
    _sync_network_position()

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    var attacker := BattleAuthority.find_local_player()
    if attacker != null:
        _last_hit_attacker = attacker
    BattleAuthority.request_enemy_damage(self, amount, source_position)

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    if current_health <= 0:
        return
    current_health = maxi(current_health - amount, 0)
    health_changed.emit(current_health, maximum_health)
    queue_redraw()
    var knockback_direction := signf(global_position.x - source_position.x)
    velocity.x += knockback_direction * 180.0
    _stun_timer = 0.12
    if sprite != null:
        sprite.modulate = Color(1.8, 1.55, 1.35)
        var flash := create_tween()
        flash.tween_property(sprite, "modulate", _base_modulate, 0.12)
    _sync_health_to_clients()
    if current_health == 0:
        var death_effect := DEATH_EFFECT_SCENE.instantiate()
        get_parent().add_child(death_effect)
        death_effect.global_position = global_position
        AudioDirector.play_varied("enemy_die", -6.0)
        InputSetup.vibrate(0.3, 0.45, 0.1)
        if BattleAuthority.is_authority:
            if NetworkManager.is_network_active():
                _sync_death_to_clients()
            _spawn_death_rewards(global_position)
            var kill_event := {
                "target": self,
                "target_id": int(get_instance_id()),
                "position": global_position,
                "coin_count": coin_count
            }
            _emit_kill_event.call_deferred(kill_event)
            died.emit()
            queue_free()

func _emit_kill_event(event_payload: Dictionary) -> void:
    if CombatEventBus != null:
        CombatEventBus.emit_event("kill", _last_hit_attacker, event_payload)

func apply_remote_health(current: int, maximum: int) -> void:
    maximum_health = maximum
    current_health = current
    health_changed.emit(current_health, maximum_health)
    queue_redraw()

func apply_remote_death() -> void:
    current_health = 0
    queue_free()

func _sync_health_to_clients() -> void:
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_health"):
        sync_host.broadcast_enemy_health(name, current_health, maximum_health)

func _sync_death_to_clients() -> void:
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_death"):
        sync_host.broadcast_enemy_death(name)

@rpc("authority", "call_local", "reliable")
func _spawn_death_rewards(position_value: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    for coin_index in coin_count:
        var coin_position := position_value + Vector2(
            randf_range(-12.0, 12.0), randf_range(-18.0, -6.0)
        )
        var controller := get_parent()
        if controller != null and not controller.has_method("spawn_coin_reward"):
            controller = controller.get_parent()
        if controller != null and controller.has_method("spawn_coin_reward"):
            controller.spawn_coin_reward(coin_position)
        else:
            var coin := COIN_SCENE.instantiate()
            get_parent().add_child(coin)
            coin.global_position = coin_position

func apply_difficulty_tier(tier: int) -> void:
    var health_scale := 1.0 + 0.24 * float(tier - 1)
    var damage_scale := 1.0 + 0.16 * float(tier - 1)
    maximum_health = int(maximum_health * health_scale)
    current_health = maximum_health
    attack_damage = int(attack_damage * damage_scale)
    coin_count = 1 + int(tier / 3.0)
    # Higher tiers hit harder AND strike more often, so standing still in a
    # crowd stops being viable.
    attack_interval = maxf(attack_interval * (1.0 - 0.045 * float(tier - 1)), 0.55)
    move_speed *= 1.0 + 0.05 * float(tier - 1)

func apply_cycle_scale(cycle: int) -> void:
    if cycle <= 0:
        return
    var health_scale := 1.0 + 0.30 * float(cycle)
    var damage_scale := 1.0 + 0.18 * float(cycle)
    maximum_health = int(maximum_health * health_scale)
    current_health = maximum_health
    attack_damage = int(attack_damage * damage_scale)
    coin_count += cycle

func refresh_affix_visual() -> void:
    var affix_id := str(get_meta("affix_id", ""))
    if visual != null:
        match affix_id:
            "shielded":
                visual.color = Color(0.55, 0.62, 0.72)
            "frenzied":
                visual.color = Color(0.62, 0.18, 0.18)
            "summoner":
                visual.color = Color(0.38, 0.24, 0.52)
            "fire_arrows":
                visual.color = Color(0.66, 0.36, 0.14)
    _refresh_art_modulate()
    if is_inside_tree():
        queue_redraw()

## Recomputes the resting sprite colour from the per-unit tint plus the affix
## layer. _base_modulate is updated too so the hit-flash tween always returns
## to the elite colour instead of washing the affix off on the first hit.
func _refresh_art_modulate() -> void:
    if sprite == null:
        return
    var tint := art_tint
    var affix_id := str(get_meta("affix_id", ""))
    if AFFIX_TINTS.has(affix_id):
        var affix_color: Color = AFFIX_TINTS[affix_id]
        tint = tint.lerp(affix_color, AFFIX_TINT_BLEND)
    sprite.modulate = tint
    _base_modulate = tint

@rpc("authority", "call_remote", "reliable")
func sync_network_state(position_value: Vector2, max_health: int, damage: int, coins: int) -> void:
    global_position = position_value
    maximum_health = max_health
    current_health = max_health
    attack_damage = damage
    coin_count = coins

@rpc("authority", "call_local", "unreliable")
func sync_enemy_position(position_value: Vector2) -> void:
    global_position = position_value

func _sync_network_position() -> void:
    if not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_position"):
        sync_host.broadcast_enemy_position(name, global_position)

func _attack() -> void:
    if sprite.has_method("play_attack"):
        sprite.play_attack(attack_interval * 0.6)
    AudioDirector.play_varied("slash", -9.0)
    if is_instance_valid(target) and target.has_method("take_damage"):
        var target_depth := float(target.get("depth_offset"))
        if absf(target_depth - depth_offset) <= depth_attack_tolerance:
            target.take_damage(attack_damage, global_position)

func _tick_summoner(delta: float) -> void:
    if str(get_meta("affix_id", "")) != "summoner":
        return
    _summon_timer -= delta
    if _summon_timer > 0.0:
        return
    _summon_timer = 7.5
    if get_tree().get_nodes_in_group("enemies").size() >= 28:
        return
    var host := get_parent()
    if host != null and host.has_method("spawn_affix_minion"):
        host.spawn_affix_minion(
            global_position,
            maxi(int(maximum_health * 0.28), 40),
            maxi(int(attack_damage * 0.5), 6)
        )

func _find_nearest_player() -> Node2D:
    var nearest: Node2D = null
    var nearest_distance: float = INF
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.current_health <= 0:
            continue
        var distance: float = global_position.distance_squared_to(player_node.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = player_node
    return nearest
