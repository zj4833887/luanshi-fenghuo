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

## Per-chapter black-point compensation. The painted plates differ hugely in
## exposure: the dusk camp sits near 40% luma, the night raid near 4%. One
## grade cannot serve both, so the chapters with crushed blacks get a lift and
## the bright ones stay untouched.
const SHADOW_LIFT := {
    "chapter2": 0.085,
    "c2_hulao": 0.085,
    "c2_luoyang": 0.095,
    "hidden_beimang": 0.095,
    "chapter4": 0.055,
    "chapter3": 0.030,
    "chapter1": 0.0,
    "chapter5": 0.0,
    "hidden_nazhong": 0.0,
}

func set_chapter(chapter_id: String) -> void:
    if grade == null:
        return
    var material := grade.material as ShaderMaterial
    if material == null:
        return
    material.set_shader_parameter(
        "shadow_lift", float(SHADOW_LIFT.get(chapter_id, 0.0))
    )
