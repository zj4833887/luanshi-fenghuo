extends "res://game/scripts/enemy.gd"

## War beast. Fragile but very fast, and it closes with a pounce that covers a
## long gap in one motion. Unlike the cavalry it has no wind-up and no recovery,
## so the only answer is to kill it before it reaches the line.

@export var pounce_speed: float = 520.0
@export var pounce_range: float = 240.0
@export var pounce_cooldown: float = 3.0
@export var pounce_damage_multiplier: float = 1.6

var _pounce_timer: float = 0.0
var _pouncing: bool = false
var _pounce_time_left: float = 0.0
var _pounce_direction: float = 1.0
var _hit_this_pounce: bool = false

func _ready() -> void:
    attack_range = 58.0
    move_speed = 168.0
    maximum_health = 55
    attack_damage = 14
    attack_interval = 1.1
    coin_count = 1
    current_health = maximum_health
    if art_id == "":
        art_id = "infantry_yellow"
    art_tint = Color(0.86, 0.55, 0.32, 1.0)
    super._ready()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if _stun_timer > 0.0:
        _stun_timer -= delta
        _pouncing = false
        velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        return

    if target == null or not is_instance_valid(target):
        target = _find_nearest_player()
        return

    var direction_x := target.global_position.x - global_position.x
    var distance := absf(direction_x)
    _pounce_timer = maxf(_pounce_timer - delta, 0.0)

    if _pouncing:
        _tick_pounce(delta)
    else:
        velocity.x = signf(direction_x) * move_speed
        # 扑击不要求落地：战兽可以从半空扑出，落地后继续追。
        if distance <= pounce_range and _pounce_timer <= 0.0:
            _start_pounce(direction_x)

    var target_depth := clampf(float(target.get("depth_offset")), -depth_limit, depth_limit)
    depth_offset = move_toward(depth_offset, target_depth, depth_speed * delta)
    if not is_on_floor():
        velocity.y += gravity * delta

    attack_timer -= delta
    var in_depth_range := absf(target_depth - depth_offset) <= depth_attack_tolerance
    if not _pouncing and distance <= attack_range and in_depth_range and attack_timer <= 0.0:
        attack_timer = attack_interval
        _attack()

    if absf(direction_x) > 1.0:
        if sprite.has_method("set_facing"):
            sprite.set_facing(1 if direction_x > 0 else -1)
        else:
            sprite.flip_h = direction_x < 0
    if sprite.has_method("play_walk"):
        if not _pouncing and absf(direction_x) > attack_range:
            sprite.play_walk()
        else:
            sprite.play_idle()
    if sprite != null:
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * 0.5)
    z_index = int(depth_offset)
    move_and_slide()
    _sync_network_position()

func _start_pounce(direction_x: float) -> void:
    _pouncing = true
    _pounce_time_left = 0.42
    _pounce_direction = signf(direction_x)
    if _pounce_direction == 0.0:
        _pounce_direction = 1.0
    _hit_this_pounce = false
    velocity.x = _pounce_direction * pounce_speed
    velocity.y = -120.0
    AudioDirector.play_varied("stagger", -5.0)

func _tick_pounce(delta: float) -> void:
    velocity.x = _pounce_direction * pounce_speed
    _pounce_time_left -= delta
    if not _hit_this_pounce and target != null and is_instance_valid(target):
        var gap := absf(target.global_position.x - global_position.x)
        var depth_gap := absf(float(target.get("depth_offset")) - depth_offset)
        if gap <= attack_range + 12.0 and depth_gap <= depth_attack_tolerance:
            _hit_this_pounce = true
            _deal_pounce_damage()
    if _pounce_time_left <= 0.0:
        _pouncing = false
        _pounce_timer = pounce_cooldown
        attack_timer = attack_interval

func _deal_pounce_damage() -> void:
    if target == null or not is_instance_valid(target):
        return
    if not target.has_method("receive_authority_player_damage"):
        return
    var damage := int(round(float(attack_damage) * pounce_damage_multiplier))
    target.receive_authority_player_damage(damage, global_position)
    AudioDirector.play_varied("hit_flesh", -4.0)
