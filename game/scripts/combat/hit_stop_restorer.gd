extends Node

## Restores Engine.time_scale after a hit-stop using wall-clock time.
##
## Godot 4.2 scales SceneTreeTimer and _process delta by Engine.time_scale even
## when ignore_time_scale is requested, so a hit-stop that slows the engine to
## 4% can never unfreeze itself with those mechanisms. This node is added to
## the root with PROCESS_MODE_ALWAYS and polls Time.get_ticks_msec(), which is
## real time, then restores speed and frees itself.

var duration_msec: int = 60
var player: Node
var _end_msec: int = 0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _end_msec = Time.get_ticks_msec() + duration_msec
    set_process(true)

func _process(_delta: float) -> void:
    if Time.get_ticks_msec() < _end_msec:
        return
    if player != null and is_instance_valid(player) and player.has_method("_restore_from_hit_stop"):
        player.call("_restore_from_hit_stop")
    else:
        Engine.time_scale = 1.0
    queue_free()
