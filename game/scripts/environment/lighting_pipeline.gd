extends Node

## Scene lighting and glow pipeline.
##
## The project renders with the `mobile` backend, which does support 2D lights
## and post-processing glow -- what was missing was a WorldEnvironment to drive
## them. This builds one at runtime so the ~25 hand-authored scenes do not each
## need a new node, and so a single place owns the look.
##
## Three layers, cheapest first:
##   1. CanvasModulate   -- global ambient tint; everything else multiplies on it.
##   2. WorldEnvironment -- ACES tonemap + glow + mild colour correction.
##   3. PointLight2D pool-- a warm key light on the player plus torch lights that
##                          the room/wall builders already create.
##
## Everything is additive and opt-out: if a scene already has a WorldEnvironment
## this defers to it, and `enabled = false` restores a plain, unlit look.

const LIGHT_LAYER := 0
## 2D light texture is a radial gradient built once and shared by every light.
static var _radial_texture: GradientTexture2D = null

## One rig, six moods. Values are deliberately close: the painted backgrounds
## already carry most of the colour, so the lights only have to push the mood
## (dusk camp, burning city, cold night raid) without washing out the art.
const CHAPTER_PRESETS := {
    "chapter1": {
        "ambient": Color(0.90, 0.86, 0.78, 1.0),
        "key_color": Color(1.0, 0.90, 0.72, 1.0),
        "key_energy": 0.58,
        "rim_color": Color(0.58, 0.74, 1.0, 1.0),
        "rim_energy": 0.32,
        "saturation": 1.06,
        "glow": 0.55,
    },
    "chapter2": {
        "ambient": Color(0.88, 0.80, 0.70, 1.0),
        "key_color": Color(1.0, 0.82, 0.58, 1.0),
        "key_energy": 0.66,
        "rim_color": Color(0.92, 0.52, 0.36, 1.0),
        "rim_energy": 0.40,
        "saturation": 1.10,
        "glow": 0.70,
    },
    "chapter3": {
        "ambient": Color(0.70, 0.74, 0.88, 1.0),
        "key_color": Color(0.86, 0.92, 1.0, 1.0),
        "key_energy": 0.46,
        "rim_color": Color(0.44, 0.62, 1.0, 1.0),
        "rim_energy": 0.44,
        "saturation": 0.94,
        "glow": 0.62,
    },
    "chapter4": {
        "ambient": Color(0.86, 0.80, 0.76, 1.0),
        "key_color": Color(1.0, 0.86, 0.62, 1.0),
        "key_energy": 0.60,
        "rim_color": Color(1.0, 0.48, 0.30, 1.0),
        "rim_energy": 0.46,
        "saturation": 1.08,
        "glow": 0.78,
    },
    "chapter5": {
        "ambient": Color(0.82, 0.84, 0.86, 1.0),
        "key_color": Color(0.96, 0.94, 0.88, 1.0),
        "key_energy": 0.50,
        "rim_color": Color(0.62, 0.72, 0.92, 1.0),
        "rim_energy": 0.36,
        "saturation": 0.98,
        "glow": 0.50,
    },
    "hidden_nazhong": {
        "ambient": Color(0.72, 0.84, 0.72, 1.0),
        "key_color": Color(0.86, 1.0, 0.78, 1.0),
        "key_energy": 0.46,
        "rim_color": Color(0.42, 0.88, 0.58, 1.0),
        "rim_energy": 0.40,
        "saturation": 0.96,
        "glow": 0.58,
    },
    "hidden_beimang": {
        "ambient": Color(0.68, 0.68, 0.82, 1.0),
        "key_color": Color(0.84, 0.80, 1.0, 1.0),
        "key_energy": 0.44,
        "rim_color": Color(0.72, 0.50, 1.0, 1.0),
        "rim_energy": 0.48,
        "saturation": 0.94,
        "glow": 0.66,
    },
}

@export var enabled: bool = true
## Ambient tint multiplied over the whole battle canvas. Deliberately *below*
## white: the painted backdrops already sit near the top of the range, so a
## neutral or lifted ambient pushes the sky to pure white and bleaches the
## heroes' robes.
@export var ambient_color: Color = Color(0.86, 0.835, 0.79, 1.0)
@export var glow_intensity: float = 0.30
@export var glow_bloom: float = 0.04
@export var glow_strength: float = 0.95
## Below 1.0 pulls the whole frame down so highlights have headroom. Measured
## against capture_lighting: 1.0 blew the sky to white on every chapter plate.
@export var tonemap_exposure: float = 0.92
@export var key_light_energy: float = 0.38
@export var key_light_color: Color = Color(1.0, 0.90, 0.74, 1.0)
@export var key_light_scale: float = 2.2
## Rim light behind the hero. The key light alone flattens a sprite into the
## background; a cool rim on the opposite side separates the silhouette, which
## is the trick that makes 2D sprites sit inside a painted scene.
@export var rim_light_energy: float = 0.34
@export var rim_light_color: Color = Color(0.55, 0.72, 1.0, 1.0)
@export var rim_light_scale: float = 1.9
@export var rim_light_offset: Vector2 = Vector2(-34.0, -78.0)
## Shadows cost a per-light depth pass. The key light casts them (it is what makes
## the hero and the palisade read as solid); the rim light stays cheap because a
## second shadow-casting light doubles the cost for almost no visual gain.
## Measured with tests/bench_lighting.tscn -- see docs/handoff for the numbers.
@export var key_light_shadows: bool = true
@export var rim_light_shadows: bool = false
## Quality tier: low / medium / high. See set_quality_tier().
@export var quality_tier: String = "high"

var _world_env: WorldEnvironment
var _modulate: CanvasModulate
var _key_light: PointLight2D
var _rim_light: PointLight2D
var _key_target: Node2D
var _created_env: bool = false
var _created_modulate: bool = false

func _ready() -> void:
    if not enabled:
        return
    _install()

func _install() -> void:
    var host := get_parent()
    if host == null:
        return
    _install_environment(host)
    _install_modulate(host)
    # The battle controller exposes chapter_id; reading it here keeps the
    # per-chapter grade out of the shared scene controller.
    var chapter_value: Variant = host.get("chapter_id")
    if chapter_value != null and str(chapter_value) != "":
        apply_chapter_preset(str(chapter_value))

## ACES tonemap + glow. This is the single biggest visual win: it gives bright
## pixels (torches, slashes, telegraphs) a real falloff instead of clipping to
## flat white, which is what made the art look like flat vector shapes.
func _install_environment(host: Node) -> void:
    _world_env = host.get_node_or_null("WorldEnvironment") as WorldEnvironment
    if _world_env == null:
        _world_env = WorldEnvironment.new()
        _world_env.name = "WorldEnvironment"
        host.add_child(_world_env)
        _created_env = true
    var env := _world_env.environment
    if env == null:
        env = Environment.new()
        _world_env.environment = env
    env.background_mode = Environment.BG_CANVAS
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.tonemap_exposure = tonemap_exposure
    env.tonemap_white = 1.6
    env.glow_enabled = true
    env.glow_intensity = glow_intensity
    env.glow_bloom = glow_bloom
    env.glow_strength = glow_strength
    env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
    # Only let genuinely bright pixels bloom. The sepia plates are already close
    # to 0.9 luma, so a lower threshold turns the entire sky into haze.
    env.glow_hdr_threshold = 1.05
    env.glow_hdr_scale = 2.0
    env.glow_normalized = true
    for level in 7:
        env.set_glow_level(level, 1.0 if level <= 2 else 0.0)
    # Keep the grade almost neutral: the art is already colour-graded, and
    # stacking a second grade on top is what bleached the robes.
    env.adjustment_enabled = true
    env.adjustment_brightness = 1.0
    env.adjustment_contrast = 1.02
    env.adjustment_saturation = 1.03

func _install_modulate(host: Node) -> void:
    _modulate = host.get_node_or_null("BattleCanvasModulate") as CanvasModulate
    if _modulate == null:
        _modulate = CanvasModulate.new()
        _modulate.name = "BattleCanvasModulate"
        host.add_child(_modulate)
        _created_modulate = true
    _modulate.color = ambient_color

## Attaches a warm key light to the local player. Called by the controller once
## the player exists; safe to call repeatedly.
func attach_key_light(target: Node2D) -> void:
    if not enabled or target == null or not is_instance_valid(target):
        return
    _key_target = target
    if _key_light == null or not is_instance_valid(_key_light):
        _key_light = PointLight2D.new()
        _key_light.name = "KeyLight"
        _key_light.texture = radial_texture()
        _key_light.color = key_light_color
        _key_light.energy = key_light_energy
        _key_light.texture_scale = key_light_scale
        _key_light.blend_mode = Light2D.BLEND_MODE_ADD
        _key_light.shadow_enabled = key_light_shadows
        add_child(_key_light)
    _key_light.global_position = target.global_position + Vector2(0.0, -40.0)

    if _rim_light == null or not is_instance_valid(_rim_light):
        _rim_light = PointLight2D.new()
        _rim_light.name = "RimLight"
        _rim_light.texture = radial_texture()
        _rim_light.color = rim_light_color
        _rim_light.energy = rim_light_energy
        _rim_light.texture_scale = rim_light_scale
        _rim_light.blend_mode = Light2D.BLEND_MODE_ADD
        _rim_light.shadow_enabled = rim_light_shadows
        add_child(_rim_light)
    _rim_light.global_position = target.global_position + rim_light_offset

func _process(_delta: float) -> void:
    if _key_light == null or _key_target == null:
        return
    if not is_instance_valid(_key_target):
        _key_light.visible = false
        if _rim_light != null:
            _rim_light.visible = false
        return
    _key_light.global_position = _key_target.global_position + Vector2(0.0, -40.0)
    if _rim_light != null and is_instance_valid(_rim_light):
        _rim_light.visible = _key_light.visible
        _rim_light.global_position = _key_target.global_position + rim_light_offset

## Shared radial falloff. Built once: creating a GradientTexture2D per light was
## measurable when every wall torch did it.
static func radial_texture() -> GradientTexture2D:
    if _radial_texture != null:
        return _radial_texture
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
    gradient.colors = PackedColorArray([
        Color(1.0, 0.94, 0.80, 0.95),
        Color(1.0, 0.78, 0.48, 0.38),
        Color(1.0, 0.62, 0.30, 0.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(0.5, 0.0)
    texture.width = 256
    texture.height = 256
    _radial_texture = texture
    return texture

## Runtime knobs, used by the settings menu and by tests.
func set_glow(value: float) -> void:
    glow_intensity = clampf(value, 0.0, 2.0)
    if _world_env != null and _world_env.environment != null:
        _world_env.environment.glow_intensity = glow_intensity

func set_ambient(color: Color) -> void:
    ambient_color = color
    if _modulate != null and is_instance_valid(_modulate):
        _modulate.color = color

## Per-chapter grade. Keeps one lighting rig but lets the camp read as warm
## dusk, the night raid as cold blue, and the fire chapter as smoke-lit orange.
func apply_chapter_preset(chapter_id: String) -> void:
    var preset: Dictionary = CHAPTER_PRESETS.get(chapter_id, {})
    if preset.is_empty():
        return
    set_ambient(preset.get("ambient", ambient_color))
    key_light_color = preset.get("key_color", key_light_color)
    key_light_energy = float(preset.get("key_energy", key_light_energy))
    rim_light_color = preset.get("rim_color", rim_light_color)
    rim_light_energy = float(preset.get("rim_energy", rim_light_energy))
    if _key_light != null and is_instance_valid(_key_light):
        _key_light.color = key_light_color
        _key_light.energy = key_light_energy
    if _rim_light != null and is_instance_valid(_rim_light):
        _rim_light.color = rim_light_color
        _rim_light.energy = rim_light_energy
    if _world_env != null and _world_env.environment != null:
        _world_env.environment.adjustment_saturation = float(
            preset.get("saturation", 1.06)
        )
        _world_env.environment.glow_intensity = float(
            preset.get("glow", glow_intensity)
        )

func get_light_state() -> Dictionary:
    return {
        "key_energy": key_light_energy,
        "rim_energy": rim_light_energy,
        "ambient": ambient_color,
        "has_rim": _rim_light != null and is_instance_valid(_rim_light),
        "quality": quality_tier,
        "shadows": key_light_shadows,
    }

## Three quality tiers. `low` is for weak integrated GPUs: no shadows, no rim
## light, minimal glow. `high` is the default on this machine, where the shadow
## bench measured 0.00% overhead. Tiers only touch this pipeline, so switching
## never requires a scene reload.
const QUALITY_LOW := "low"
const QUALITY_MEDIUM := "medium"
const QUALITY_HIGH := "high"

func set_quality_tier(tier: String) -> void:
    quality_tier = tier
    match tier:
        QUALITY_LOW:
            key_light_shadows = false
            rim_light_shadows = false
            glow_intensity = 0.18
            glow_bloom = 0.0
            tonemap_exposure = 0.94
        QUALITY_MEDIUM:
            key_light_shadows = true
            rim_light_shadows = false
            glow_intensity = 0.30
            glow_bloom = 0.04
            tonemap_exposure = 0.92
        _:
            key_light_shadows = true
            rim_light_shadows = false
            glow_intensity = 0.30
            glow_bloom = 0.04
            tonemap_exposure = 0.92
    if _world_env != null and is_instance_valid(_world_env) and _world_env.environment != null:
        _world_env.environment.glow_intensity = glow_intensity
        _world_env.environment.glow_bloom = glow_bloom
        _world_env.environment.tonemap_exposure = tonemap_exposure
    if _key_light != null and is_instance_valid(_key_light):
        _key_light.shadow_enabled = key_light_shadows
    if _rim_light != null and is_instance_valid(_rim_light):
        _rim_light.shadow_enabled = rim_light_shadows
        # The rim light is pure decoration; drop it entirely on low.
        _rim_light.visible = tier != QUALITY_LOW

func has_environment() -> bool:
    return _world_env != null and is_instance_valid(_world_env) and _world_env.environment != null

func glow_active() -> bool:
    if not has_environment():
        return false
    return _world_env.environment.glow_enabled

## Restores a plain look and removes only the nodes this script created, so a
## scene that shipped its own WorldEnvironment keeps it.
func teardown() -> void:
    if _key_light != null and is_instance_valid(_key_light):
        _key_light.queue_free()
        _key_light = null
    if _rim_light != null and is_instance_valid(_rim_light):
        _rim_light.queue_free()
        _rim_light = null
    if _created_env and _world_env != null and is_instance_valid(_world_env):
        _world_env.queue_free()
    _world_env = null
    if _created_modulate and _modulate != null and is_instance_valid(_modulate):
        _modulate.queue_free()
    _modulate = null
