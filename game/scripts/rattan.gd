extends "res://game/scripts/enemy.gd"

## Rattan-armoured shock troop. Slow and very tough, and the lacquered rattan
## plate shrugs off part of every elemental tick, so the usual "burn it down"
## answer is much weaker against it. The counter-play is sustained focused
## damage instead of fire-and-forget effects.

@export var elemental_resistance: float = 0.55

func _ready() -> void:
    attack_range = 64.0
    move_speed = 66.0
    maximum_health = 260
    attack_damage = 16
    attack_interval = 1.7
    coin_count = 2
    current_health = maximum_health
    if art_id == "":
        art_id = "shieldman"
    art_tint = Color(0.5, 0.62, 0.34, 1.0)
    super._ready()

## Elemental ticks are the ones that arrive with no meaningful direction, so we
## classify them by a near-zero offset and soften only those. Ordinary weapon
## hits keep full damage so the unit still dies to sustained melee pressure.
func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    var incoming := amount
    var offset := source_position - global_position
    if incoming > 0 and offset.length() < 1.0:
        incoming = maxi(int(round(float(amount) * (1.0 - elemental_resistance))), 1)
    super.receive_authority_damage(incoming, source_position)
