extends Area2D

## A gate at the edge of a cleared room. Walking into it commits to that branch.
## Built in code so the graph can spawn any number of them without authoring a
## scene per link.

signal entered(target_node: int)

const WIDTH := 96.0
const HEIGHT := 150.0

var target_node: int = -1
var label_text: String = ""
var _armed: bool = false
var _prompt: Label
var _body_entered_once: bool = false

func _ready() -> void:
    collision_layer = 0
    collision_mask = 3
    monitoring = true
    _build_visual()
    body_entered.connect(_on_body_entered)
    # Small delay so the player standing on the door tile does not instantly
    # re-enter the room they just walked out of.
    var timer := get_tree().create_timer(0.35)
    timer.timeout.connect(func() -> void: _armed = true)

func _build_visual() -> void:
    var frame := Polygon2D.new()
    frame.name = "Frame"
    frame.polygon = PackedVector2Array([
        Vector2(-WIDTH * 0.5, -HEIGHT),
        Vector2(WIDTH * 0.5, -HEIGHT),
        Vector2(WIDTH * 0.5, 0.0),
        Vector2(-WIDTH * 0.5, 0.0),
    ])
    frame.color = Color(0.08, 0.06, 0.05, 0.92)
    add_child(frame)

    var glow := Polygon2D.new()
    glow.name = "Glow"
    glow.polygon = PackedVector2Array([
        Vector2(-WIDTH * 0.5 + 8.0, -HEIGHT + 8.0),
        Vector2(WIDTH * 0.5 - 8.0, -HEIGHT + 8.0),
        Vector2(WIDTH * 0.5 - 8.0, -6.0),
        Vector2(-WIDTH * 0.5 + 8.0, -6.0),
    ])
    glow.color = Color(0.95, 0.72, 0.28, 0.20)
    add_child(glow)

    var arch := Polygon2D.new()
    arch.name = "Arch"
    var points := PackedVector2Array()
    var steps := 14
    for step in steps + 1:
        var t := float(step) / float(steps)
        var angle := PI * t
        points.append(Vector2(cos(angle) * WIDTH * 0.54, -HEIGHT - sin(angle) * 26.0))
    for step in range(steps, -1, -1):
        var t := float(step) / float(steps)
        var angle := PI * t
        points.append(Vector2(cos(angle) * WIDTH * 0.40, -HEIGHT - sin(angle) * 16.0))
    arch.polygon = points
    arch.color = Color(0.94, 0.74, 0.34, 0.95)
    add_child(arch)

    var beam := Polygon2D.new()
    beam.name = "Beam"
    beam.polygon = PackedVector2Array([
        Vector2(-WIDTH * 0.22, -HEIGHT + 20.0),
        Vector2(WIDTH * 0.22, -HEIGHT + 20.0),
        Vector2(WIDTH * 0.32, -6.0),
        Vector2(-WIDTH * 0.32, -6.0),
    ])
    beam.color = Color(1.0, 0.86, 0.52, 0.16)
    add_child(beam)

    _prompt = Label.new()
    _prompt.name = "Prompt"
    _prompt.text = label_text
    _prompt.position = Vector2(-WIDTH * 0.5, -HEIGHT - 56.0)
    _prompt.size = Vector2(WIDTH, 30.0)
    _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _prompt.add_theme_font_size_override("font_size", 18)
    _prompt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
    _prompt.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
    _prompt.add_theme_constant_override("outline_size", 5)
    add_child(_prompt)

    var shape := CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = Vector2(WIDTH, HEIGHT)
    shape.shape = rect
    shape.position = Vector2(0.0, -HEIGHT * 0.5)
    add_child(shape)

    var light := PointLight2D.new()
    light.name = "GateLight"
    light.position = Vector2(0.0, -HEIGHT * 0.5)
    light.color = Color(1.0, 0.80, 0.45)
    light.energy = 0.9
    light.texture_scale = 1.8
    light.texture = _make_glow_texture()
    add_child(light)

func _make_glow_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
    gradient.colors = PackedColorArray([
        Color(1.0, 0.86, 0.56, 0.50),
        Color(1.0, 0.62, 0.24, 0.20),
        Color(1.0, 0.42, 0.12, 0.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(0.5, 0.0)
    texture.width = 96
    texture.height = 96
    return texture

func _process(_delta: float) -> void:
    if _prompt == null:
        return
    # Gentle bob so the gate reads as interactive.
    _prompt.position.y = -HEIGHT - 56.0 + sin(Time.get_ticks_msec() * 0.003) * 3.0

func _on_body_entered(body: Node2D) -> void:
    if not _armed or _body_entered_once:
        return
    if not body.is_in_group("players"):
        return
    if not bool(body.get("is_local_player")):
        return
    _body_entered_once = true
    AudioDirector.play("ui_confirm", -8.0)
    entered.emit(target_node)
