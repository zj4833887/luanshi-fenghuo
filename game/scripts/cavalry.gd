extends "res://game/scripts/enemy.gd"

## Cavalry. Walks in slowly, then commits to a telegraphed charge that covers a
## long distance fast and hits hard, followed by a recovery window where it is
## helpless. That rhythm is what makes it different from every other unit: the
## player has to read the wind-up and sidestep, not just out-damage it.

enum State { APPROACH, WINDUP, CHARGE, RECOVER }

@export var charge_speed: float = 460.0
@export var charge_duration: float = 0.85
@export var windup_duration: float = 0.65
@export var recover_duration: float = 1.1
@export var charge_trigger_range: float = 340.0
@export var charge_damage_multiplier: float = 1.9

var _state: int = State.APPROACH
var _state_timer: float = 0.0
var _charge_direction: float = 1.0
var _hit_this_charge: bool = false

func _ready() -> void:
    attack_range = 74.0
    move_speed = 96.0
    maximum_health = 120
    attack_damage = 20
    attack_interval = 2.2
    coin_count = 2
    current_health = maximum_health
    if art_id == "":
        art_id = "infantry_blue"
    # 骑兵靠蓝灰调区分，不额外占用美术资源
    art_tint = Color(0.72, 0.78, 0.95, 1.0)
    super._ready()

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

    if target == null or not is_instance_valid(target):
        target = _find_nearest_player()
        if target == null:
            _state = State.APPROACH
            _apply_gravity(delta)
            move_and_slide()
            return

    _state_timer -= delta
    var direction_x := target.global_position.x - global_position.x
    var distance := absf(direction_x)

    match _state:
        State.APPROACH:
            _tick_approach(direction_x, distance, delta)
        State.WINDUP:
            _tick_windup(delta)
        State.CHARGE:
            _tick_charge(delta)
        State.RECOVER:
            _tick_recover(delta)

    _tick_depth(delta)
    _apply_gravity(delta)
    move_and_slide()
    _sync_network_position()

func _tick_approach(direction_x: float, distance: float, delta: float) -> void:
    attack_timer = maxf(attack_timer - delta, 0.0)
    if distance <= charge_trigger_range and attack_timer <= 0.0:
        _enter_windup(direction_x)
        return
    if distance <= attack_range:
        velocity.x = 0.0
        if attack_timer <= 0.0:
            attack_timer = attack_interval
            _attack()
    else:
        velocity.x = signf(direction_x) * move_speed

func _enter_windup(direction_x: float) -> void:
    _state = State.WINDUP
    _state_timer = windup_duration
    _charge_direction = signf(direction_x)
    if _charge_direction == 0.0:
        _charge_direction = 1.0
    velocity.x = 0.0
    _hit_this_charge = false
    if sprite != null:
        var tell := create_tween()
        tell.tween_property(sprite, "modulate", Color(1.6, 1.3, 1.2), windup_duration * 0.5)
        tell.tween_property(sprite, "modulate", _base_modulate, windup_duration * 0.5)
    AudioDirector.play_varied("telegraph", -4.0)

func _tick_windup(delta: float) -> void:
    velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
    if _state_timer <= 0.0:
        _state = State.CHARGE
        _state_timer = charge_duration
        velocity.x = _charge_direction * charge_speed
        AudioDirector.play_varied("stagger", -3.0)
        InputSetup.vibrate(0.2, 0.35, 0.08)

func _tick_charge(delta: float) -> void:
    velocity.x = _charge_direction * charge_speed
    if not _hit_this_charge and target != null and is_instance_valid(target):
        var gap := absf(target.global_position.x - global_position.x)
        var depth_gap := absf(float(target.get("depth_offset")) - depth_offset)
        if gap <= attack_range and depth_gap <= depth_attack_tolerance:
            _hit_this_charge = true
            _attack(charge_damage_multiplier)
    if _state_timer <= 0.0:
        _enter_recover()

func _enter_recover() -> void:
    _state = State.RECOVER
    _state_timer = recover_duration
    velocity.x = move_toward(velocity.x, 0.0, charge_speed)
    attack_timer = attack_interval

func _tick_recover(delta: float) -> void:
    velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
    if _state_timer <= 0.0:
        _state = State.APPROACH

func _tick_depth(delta: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    var target_depth := clampf(float(target.get("depth_offset")), -depth_limit, depth_limit)
    depth_offset = move_toward(depth_offset, target_depth, depth_speed * delta)
    if sprite != null:
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * 0.5)
    z_index = int(depth_offset)

func _apply_gravity(delta: float) -> void:
    if not is_on_floor():
        velocity.y += gravity * delta

## 冲锋撞击伤害更高，且击退更远，制造"被撞飞"的观感。
func _attack(damage_multiplier: float = 1.0) -> void:
    if target == null or not is_instance_valid(target):
        return
    if not target.has_method("receive_authority_player_damage"):
        return
    var damage := int(round(float(attack_damage) * damage_multiplier))
    target.receive_authority_player_damage(damage, global_position)
    AudioDirector.play_varied("hit_clang", -4.0)
