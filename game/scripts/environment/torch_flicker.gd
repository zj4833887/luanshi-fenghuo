extends Node2D

## Soft torch flame. The palisade used to draw the flame as a hard-edged orange
## polygon, which read as a pasted-on block at the edge of the frame. This node
## drives a radial glow sprite plus a two-tone flame and flickers both on
## stacked sines so the light feels alive without a particle system per torch.

@export var flicker_strength: float = 0.12
@export var glow_base_scale: float = 2.6

var _clock: float = 0.0
var _glow: Sprite2D = null
var _flame: Sprite2D = null
var _light: PointLight2D = null
var _light_energy: float = 0.85

func _ready() -> void:
    _clock = randf() * 12.0
    _glow = get_node_or_null("Glow") as Sprite2D
    _flame = get_node_or_null("Flame") as Sprite2D
    _light = get_node_or_null("Light") as PointLight2D
    if _light != null:
        _light_energy = _light.energy

func _process(delta: float) -> void:
    _clock += delta
    var wave := sin(_clock * 7.3) * 0.62 + sin(_clock * 13.1 + 1.7) * 0.38
    var pulse := 1.0 + wave * flicker_strength
    if _glow != null:
        _glow.scale = Vector2.ONE * glow_base_scale * pulse
        _glow.modulate = Color(1.0, 1.0, 1.0, clampf(0.82 + wave * 0.12, 0.55, 1.0))
    if _flame != null:
        _flame.scale = Vector2(1.0 + wave * 0.06, 1.0 + wave * 0.10)
        _flame.position.y = -wave * 2.0
    if _light != null:
        _light.energy = _light_energy * (1.0 + wave * 0.18)
