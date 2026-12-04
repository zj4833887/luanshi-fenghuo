extends "res://game/scripts/enemy.gd"

const ARROW_SCENE := preload("res://game/scenes/enemies/arrow.tscn")

## Archer kite band. It shoots from attack_range (320) but tries to hold this
## distance instead of walking into melee like the base enemy does.
@export var preferred_range: float = 240.0
@export var retreat_range: float = 180.0
@export var approach_range: float = 300.0

func _ready() -> void:
    attack_range = 320.0
    move_speed = 90.0
    maximum_health = 60
    attack_damage = 12
    attack_interval = 2.2
    current_health = maximum_health
    if art_id == "":
        art_id = "archer_yellow"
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
        return

    var direction_x := target.global_position.x - global_position.x
    var distance := absf(direction_x)
    var moving := false
    if distance < retreat_range:
        var away := -signf(direction_x)
        if away == 0.0:
            away = -1.0
        velocity.x = away * move_speed * 1.15
        moving = true
    elif distance > approach_range:
        velocity.x = signf(direction_x) * move_speed
        moving = true
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 6.0 * delta)

    var target_depth := clampf(float(target.get("depth_offset")), -depth_limit, depth_limit)
    depth_offset = move_toward(depth_offset, target_depth, depth_speed * delta)
    if not is_on_floor():
        velocity.y += gravity * delta

    attack_timer -= delta
    var in_depth_range := absf(target_depth - depth_offset) <= depth_attack_tolerance
    if distance <= attack_range and in_depth_range and attack_timer <= 0.0:
        attack_timer = attack_interval
        _attack()

    if absf(direction_x) > 1.0:
        if sprite.has_method("set_facing"):
            sprite.set_facing(1 if direction_x > 0 else -1)
        else:
            sprite.flip_h = direction_x < 0
    if sprite.has_method("play_walk"):
        if moving:
            sprite.play_walk()
        else:
            sprite.play_idle()
    if sprite != null:
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * 0.5)
    z_index = int(depth_offset)
    move_and_slide()
    _sync_network_position()

func _attack() -> void:
    if not is_instance_valid(target):
        return
    var arrow := ARROW_SCENE.instantiate()
    var direction := (target.global_position - global_position).normalized()
    arrow.direction = direction
    var burning := str(get_meta("affix_id", "")) == "fire_arrows"
    if burning:
        arrow.burn_damage = maxi(attack_damage / 4, 2)
        arrow.burn_duration = 3.0
    get_parent().add_child(arrow)
    arrow.global_position = global_position + Vector2(direction.x * 24.0, -8.0)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_arrow_remote", [
            arrow.global_position, direction, arrow.burn_damage, arrow.burn_duration
        ])

@rpc("authority", "call_remote", "reliable")
func _spawn_arrow_remote(
    spawn_position: Vector2,
    direction_value: Vector2,
    burn_damage_value: int = 0,
    burn_duration_value: float = 0.0
) -> void:
    var arrow := ARROW_SCENE.instantiate()
    arrow.direction = direction_value
    arrow.is_visual_only = true
    arrow.burn_damage = burn_damage_value
    arrow.burn_duration = burn_duration_value
    get_parent().add_child(arrow)
    arrow.global_position = spawn_position
