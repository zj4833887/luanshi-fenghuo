extends Node2D

const MASK_LAYER := 0

@export var vision_radius: float = 360.0
@export var enemy_fade_radius: float = 80.0
@export var darkness_color: Color = Color(0.015, 0.025, 0.055, 0.88)

var _mask_layer: CanvasLayer
var _mask_rect: ColorRect
var _hidden_enemies: Dictionary = {}
var _vision_target: Node2D

func _ready() -> void:
    add_to_group("chapter_night_vision")
    _build_mask()

func set_vision_target(target: Node2D) -> void:
    _vision_target = target
    _update_mask_position()

func get_vision_radius() -> float:
    return vision_radius

func is_enemy_visible(enemy_position: Vector2) -> bool:
    var focus := _get_focus_position()
    return focus.distance_to(enemy_position) <= vision_radius + enemy_fade_radius

func _process(_delta: float) -> void:
    if _mask_rect == null:
        return
    _update_mask_position()
    _update_enemy_visibility()

func _get_focus_position() -> Vector2:
    if _vision_target != null and is_instance_valid(_vision_target):
        return _vision_target.global_position
    var local_player := BattleAuthority.find_local_player()
    if local_player != null and is_instance_valid(local_player):
        return local_player.global_position
    return Vector2(960.0, 540.0)

func _build_mask() -> void:
    _mask_layer = CanvasLayer.new()
    _mask_layer.name = "NightMask"
    _mask_layer.layer = MASK_LAYER
    add_child(_mask_layer)
    _mask_rect = ColorRect.new()
    _mask_rect.name = "Darkness"
    _mask_rect.color = darkness_color
    _mask_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _mask_layer.add_child(_mask_rect)
    _mask_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # Headless has no display server; a shader-based mask still parses safely.
    var shader := Shader.new()
    shader.code = """
shader_type canvas_item;
uniform vec2 vision_center = vec2(960.0, 540.0);
uniform vec2 screen_size = vec2(1920.0, 1080.0);
uniform float vision_radius = 360.0;
uniform float fade_radius = 80.0;
uniform vec4 darkness_color : source_color = vec4(0.015, 0.025, 0.055, 0.88);
void fragment() {
    vec2 pixel = UV * screen_size;
    float dist = distance(pixel, vision_center);
    float visibility = 1.0 - smoothstep(vision_radius, vision_radius + fade_radius, dist);
    COLOR = vec4(darkness_color.rgb, darkness_color.a * (1.0 - visibility));
}
"""
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("vision_radius", vision_radius)
    material.set_shader_parameter("fade_radius", enemy_fade_radius)
    material.set_shader_parameter("darkness_color", darkness_color)
    material.set_shader_parameter("screen_size", get_viewport().get_visible_rect().size)
    _mask_rect.material = material

func _update_mask_position() -> void:
    if _mask_rect == null or _mask_rect.material == null:
        return
    var focus := _get_focus_position()
    var camera := get_viewport().get_camera_2d()
    var screen_position := focus
    if camera != null:
        var screen_size := get_viewport().get_visible_rect().size
        screen_position = (focus - camera.get_screen_center_position()) * camera.zoom + screen_size * 0.5
    var material := _mask_rect.material as ShaderMaterial
    material.set_shader_parameter("vision_center", screen_position)
    material.set_shader_parameter("screen_size", get_viewport().get_visible_rect().size)
    material.set_shader_parameter("vision_radius", vision_radius)

func _update_enemy_visibility() -> void:
    var focus := _get_focus_position()
    var still_present: Dictionary = {}
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy):
            continue
        still_present[enemy] = true
        var sprite := enemy.get_node_or_null("Sprite2D") as CanvasItem
        var visual := enemy.get_node_or_null("Visual") as CanvasItem
        if sprite == null and visual == null:
            continue
        var distance := focus.distance_to(enemy.global_position)
        var alpha := 1.0
        if distance > vision_radius:
            alpha = 0.28
        if distance > vision_radius + enemy_fade_radius:
            alpha = 0.0
        if sprite != null:
            var base_alpha := float(sprite.get_meta("night_base_alpha", sprite.modulate.a))
            if not sprite.has_meta("night_base_alpha"):
                sprite.set_meta("night_base_alpha", base_alpha)
            sprite.modulate.a = base_alpha * alpha
        if visual != null:
            var base_alpha := float(visual.get_meta("night_base_alpha", visual.modulate.a))
            if not visual.has_meta("night_base_alpha"):
                visual.set_meta("night_base_alpha", base_alpha)
            visual.modulate.a = base_alpha * alpha
        var label := enemy.get_node_or_null("NameLabel") as CanvasItem
        if label != null:
            label.modulate.a = alpha
        _hidden_enemies[enemy] = alpha
    for enemy in _hidden_enemies.keys():
        if still_present.has(enemy) or not is_instance_valid(enemy):
            continue
        var sprite := enemy.get_node_or_null("Sprite2D") as CanvasItem
        var visual := enemy.get_node_or_null("Visual") as CanvasItem
        if sprite != null:
            sprite.modulate.a = float(sprite.get_meta("night_base_alpha", 1.0))
            sprite.remove_meta("night_base_alpha")
        if visual != null:
            visual.modulate.a = float(visual.get_meta("night_base_alpha", 1.0))
            visual.remove_meta("night_base_alpha")
        _hidden_enemies.erase(enemy)
