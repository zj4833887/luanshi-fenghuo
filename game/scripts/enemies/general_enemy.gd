extends "res://game/scripts/enemy.gd"

func _ready() -> void:
    move_speed = 150.0
    maximum_health = 400
    attack_damage = 18
    attack_interval = 1.6
    attack_range = 60.0
    coin_count = 10
    current_health = maximum_health
    if art_id == "":
        art_id = "infantry_blue"
    super._ready()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if current_health <= 0:
        return

    if target == null:
        target = _find_nearest_player()
        return

    var fleeing: bool = current_health < maximum_health / 2
    if fleeing and is_instance_valid(target):
        var escape_direction := signf(global_position.x - target.global_position.x)
        velocity.x = escape_direction * move_speed * 1.8
        if not is_on_floor():
            velocity.y += gravity * delta
        sprite.flip_h = escape_direction < 0
        move_and_slide()
        _sync_network_position()
        return

    super._physics_process(delta)
