extends "res://game/scripts/enemy.gd"

func _ready() -> void:
    attack_range = 72.0
    move_speed = 95.0
    maximum_health = 110
    attack_damage = 16
    attack_interval = 1.8
    current_health = maximum_health
    if art_id == "":
        art_id = "spearman_blue"
    super._ready()
