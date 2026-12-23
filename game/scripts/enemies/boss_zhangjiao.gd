extends "res://game/scripts/enemies/boss_generic.gd"

## Legacy single-boss scene. Campaign waves use boss_generic.tscn with
## configure("zhangjiao"), but keep this scene on the same skill/phase logic so
## the two entry points never drift apart.

func _ready() -> void:
    configure("zhangjiao")
    super._ready()
