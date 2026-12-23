extends "res://game/scripts/enemy.gd"

## Heavy line infantry. Slow, thick, and takes reduced damage from the front,
## so the player has to reposition or burn it down with skills.
@export var front_damage_reduction: float = 0.45

func _ready() -> void:
    attack_range = 68.0
    move_speed = 74.0
    maximum_health = 190
    attack_damage = 18
    attack_interval = 2.1
    coin_count = 2
    current_health = maximum_health
    if art_id == "":
        art_id = "shield_yellow"
    super._ready()

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    var incoming := amount
    var from_front := signf(source_position.x - global_position.x) == float(facing)
    if from_front:
        incoming = maxi(int(round(float(amount) * (1.0 - front_damage_reduction))), 1)
        if sprite != null:
            AudioDirector.play_varied("shield_block", -8.0)
    super.receive_authority_damage(incoming, source_position)
