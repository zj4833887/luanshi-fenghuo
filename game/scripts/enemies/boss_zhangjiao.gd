extends "res://game/scripts/enemy.gd"

signal boss_defeated

func _ready() -> void:
    move_speed = 100.0
    maximum_health = 800
    attack_damage = 22
    attack_interval = 2.0
    attack_range = 90.0
    coin_count = 12
    current_health = maximum_health
    if art_id == "":
        art_id = "spearman_yellow"
    super._ready()

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    var was_alive := current_health > 0
    super.receive_authority_damage(amount, source_position)
    if was_alive and current_health <= 0:
        boss_defeated.emit()
