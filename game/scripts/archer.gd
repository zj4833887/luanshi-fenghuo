extends "res://game/scripts/enemy.gd"

const ARROW_SCENE := preload("res://game/scenes/enemies/arrow.tscn")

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

func _attack() -> void:
    if not is_instance_valid(target):
        return
    var arrow := ARROW_SCENE.instantiate()
    var direction := (target.global_position - global_position).normalized()
    arrow.direction = direction
    get_parent().add_child(arrow)
    arrow.global_position = global_position + Vector2(direction.x * 24.0, -8.0)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_arrow_remote", [arrow.global_position, direction])

@rpc("authority", "call_remote", "reliable")
func _spawn_arrow_remote(spawn_position: Vector2, direction_value: Vector2) -> void:
    var arrow := ARROW_SCENE.instantiate()
    arrow.direction = direction_value
    arrow.is_visual_only = true
    get_parent().add_child(arrow)
    arrow.global_position = spawn_position
