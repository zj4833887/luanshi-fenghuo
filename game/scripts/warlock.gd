extends "res://game/scripts/enemy.gd"

## Ranged caster. Keeps its distance and lobs slow, heavy orbs so the player
## has to close in instead of standing in a shooting gallery.
const ORB_SCENE := preload("res://game/scenes/enemies/arrow.tscn")

@export var preferred_range: float = 300.0
@export var retreat_range: float = 200.0
@export var approach_range: float = 380.0

func _ready() -> void:
    attack_range = 420.0
    move_speed = 78.0
    maximum_health = 85
    attack_damage = 16
    attack_interval = 2.6
    coin_count = 2
    current_health = maximum_health
    if art_id == "":
        art_id = "warlock"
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
        velocity.x = away * move_speed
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
    var orb := ORB_SCENE.instantiate()
    var direction := (target.global_position - global_position).normalized()
    orb.direction = direction
    orb.speed = 300.0
    orb.damage = attack_damage
    orb.lifetime = 2.6
    orb.scale = Vector2(1.8, 1.8)
    get_parent().add_child(orb)
    orb.global_position = global_position + Vector2(direction.x * 20.0, -26.0)
    AudioDirector.play_varied("magic_cast", -7.0)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_orb_remote", [
            orb.global_position, direction, attack_damage
        ])

@rpc("authority", "call_remote", "reliable")
func _spawn_orb_remote(spawn_position: Vector2, direction_value: Vector2, damage_value: int) -> void:
    var orb := ORB_SCENE.instantiate()
    orb.direction = direction_value
    orb.speed = 300.0
    orb.damage = damage_value
    orb.lifetime = 2.6
    orb.scale = Vector2(1.8, 1.8)
    orb.is_visual_only = true
    get_parent().add_child(orb)
    orb.global_position = spawn_position
