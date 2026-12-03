extends Area2D

@export var speed: float = 520.0
@export var damage: int = 12
@export var lifetime: float = 2.0

const DAMAGE_NUMBER_SCENE := preload("res://game/scenes/vfx/damage_number.tscn")

var direction: Vector2 = Vector2.RIGHT
var is_visual_only: bool = false
var _remaining_lifetime: float

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    rotation = direction.angle()
    _remaining_lifetime = lifetime

func _physics_process(delta: float) -> void:
    position += direction * speed * delta
    _remaining_lifetime -= delta
    if _remaining_lifetime <= 0.0:
        queue_free()

func _on_body_entered(body: Node2D) -> void:
    if is_visual_only:
        if body is StaticBody2D:
            queue_free()
        return
    if body.is_in_group("players") and body.has_method("take_damage"):
        body.take_damage(damage, global_position)
        var damage_number := DAMAGE_NUMBER_SCENE.instantiate()
        get_parent().add_child(damage_number)
        damage_number.global_position = body.global_position + Vector2(0, -48)
        damage_number.set_amount(damage)
        AudioDirector.play_varied("arrow", -10.0)
        queue_free()
    elif body is StaticBody2D:
        queue_free()
