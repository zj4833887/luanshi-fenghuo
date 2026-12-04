extends CanvasLayer

## Full-screen colour grade + vignette + grain. Sits on CanvasLayer 0 so the
## HUD (layer 1) and room fades (layer 128) still render above it.

@onready var grade: ColorRect = $Grade

func _ready() -> void:
    layer = 0
    if grade == null:
        return
    grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_low_health(ratio: float) -> void:
    if grade == null:
        return
    var material := grade.material as ShaderMaterial
    if material == null:
        return
    var pressure := clampf(1.0 - ratio / 0.32, 0.0, 1.0)
    material.set_shader_parameter("pulse", pressure * 0.28)

func set_aberration(value: float) -> void:
    if grade == null:
        return
    var material := grade.material as ShaderMaterial
    if material == null:
        return
    material.set_shader_parameter("aberration", clampf(value, 0.0, 0.02))
