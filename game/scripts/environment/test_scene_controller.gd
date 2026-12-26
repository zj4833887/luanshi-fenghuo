extends Node2D

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")
const RESULT_SCREEN_SCENE := preload("res://game/scenes/ui/result_screen.tscn")
const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const OBJECTIVE_MANAGER_SCENE := preload("res://game/scenes/objectives/objective_manager.tscn")
const CURSE_ALTAR_SCENE := preload("res://game/scenes/objectives/curse_altar.tscn")
const CHEST_SCENE := preload("res://game/scenes/objects/chest.tscn")
const GENERAL_SCENE := preload("res://game/scenes/enemies/general_enemy.tscn")
const CAPTURE_FLAG_SCENE := preload("res://game/scenes/objectives/capture_flag.tscn")
const POINT_GENERAL_PLATFORM_SCENE := preload("res://game/scenes/objectives/point_general_platform.tscn")
const LEVEL_CHOICE_SCENE := preload("res://game/scenes/objectives/level_choice.tscn")
const PropDirector := preload("res://game/scripts/combat/prop_director.gd")
const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const ChapterMechanics := preload("res://game/scripts/environment/chapter_mechanics.gd")
const BossArena := preload("res://game/scripts/environment/boss_arena.gd")
const LevelWaveDirector := preload("res://game/scripts/campaign/level_wave_director.gd")
const RoomManager := preload("res://game/scripts/environment/room_manager.gd")
const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")
const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const TORCH_FLICKER_SCRIPT := preload("res://game/scripts/environment/torch_flicker.gd")
const LightingPipeline := preload("res://game/scripts/environment/lighting_pipeline.gd")
const LightOccluders := preload("res://game/scripts/environment/light_occluders.gd")
const HeroTraitHost := preload("res://game/scripts/characters/hero_trait_host.gd")
const DepthFloorScript := preload("res://game/scripts/environment/depth_floor.gd")
const DepthDressingScript := preload("res://game/scripts/environment/depth_dressing.gd")
const BACKDROP_BLUR_SHADER := preload("res://game/scripts/vfx/backdrop_blur.gdshader")
const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")
const HexChoicePanel := preload("res://game/scripts/ui/hex_choice_panel.gd")
const HexAllyScript := preload("res://game/scripts/combat/hex_ally.gd")
const LevelPacing := preload("res://game/scripts/campaign/level_pacing.gd")

const CHAPTER_THEMES := {
    "chapter1": {"sky": Color(0.043, 0.086, 0.110), "ground": Color(0.12, 0.13, 0.13), "accent": Color(0.85, 0.72, 0.25)},
    "chapter2": {"sky": Color(0.110, 0.067, 0.055), "ground": Color(0.16, 0.12, 0.10), "accent": Color(0.72, 0.24, 0.18)},
    "chapter3": {"sky": Color(0.075, 0.098, 0.086), "ground": Color(0.13, 0.15, 0.12), "accent": Color(0.36, 0.52, 0.36)},
    "chapter4": {"sky": Color(0.110, 0.063, 0.043), "ground": Color(0.13, 0.11, 0.10), "accent": Color(0.86, 0.44, 0.20)},
    "chapter5": {"sky": Color(0.102, 0.075, 0.133), "ground": Color(0.14, 0.12, 0.16), "accent": Color(0.52, 0.44, 0.62)},
    "hidden_nazhong": {"sky": Color(0.078, 0.098, 0.063), "ground": Color(0.12, 0.15, 0.10), "accent": Color(0.42, 0.62, 0.28)},
    "hidden_beimang": {"sky": Color(0.102, 0.075, 0.133), "ground": Color(0.13, 0.12, 0.15), "accent": Color(0.52, 0.40, 0.62)},
}

const CAPTURE_FLAG_POSITION := Vector2(1200, 620)
const ESCAPE_EXIT_POSITION := Vector2(2760, 620)
const DEFEND_GATE_POSITION := Vector2(960, 560)
const PLAYER_SPAWN_POSITIONS := [
    Vector2(480, 520), Vector2(620, 520), Vector2(760, 520), Vector2(900, 520)
]
const PARALLAX_LAYERS := [
    {"suffix": "sky", "shift": 14.0, "alpha": 1.0},
    {"suffix": "far", "shift": 46.0, "alpha": 0.98},
    {"suffix": "mid", "shift": 88.0, "alpha": 0.96},
    {"suffix": "near", "shift": 140.0, "alpha": 0.94},
    {"suffix": "fore", "shift": 200.0, "alpha": 0.9},
]
const PARALLAX_ANCHOR_X := 480.0
const PARALLAX_SPAN := 2400.0
## The painted plates are 2400x1080 with the horizon/ground contact at this
## row (see tools/paint_backgrounds.py). Aligning that row onto the physical
## ground line is what keeps art and collision from drifting apart.
const PARALLAX_ART_GROUND_Y := 980.0
## World-space Y of the walkable surface (Ground sits at y=700, half height 30).
const PARALLAX_GROUND_WORLD_Y := 670.0

@export var selected_character: String = "guanyu"
@export var level_id: String = ""
@export var level_type: String = "battle"
@export var chapter_id: String = "chapter1"
@export var difficulty: int = 1
@export var is_boss_level: bool = false
@export var objective_type: String = "survive"
@export var is_curse_altar: bool = false
@export var run_seed: int = 0
@export var cycle_count: int = 0
@export var map_layer: int = 0
@export var return_map_path: String = ""
## Level pacing expands each stage's waves to hit the ~20 minute chapter run
## target. Headless smoke tests keep the authored tables unless they opt in,
## so legacy assertions about exact room ids / wave counts stay stable.
@export var enable_level_pacing: bool = true
@export var force_pacing_for_test: bool = false
@export var force_hex_choice_for_test: bool = false

var objective_manager: Node
var _general_alive: bool = false
var _run_rng := RandomNumberGenerator.new()

var result_screen: CanvasLayer
var _finished: bool = false

var player: CharacterBody2D
var _player_nodes: Dictionary = {}
var _boss_node: Node
var _boss_nodes: Array[Node] = []
var _general_node: Node
var _client_synced: bool = false
var _curse_altar: Node
var _point_general_platform: Node
var _curse_options: Array = []
var _curse_pending: bool = false
var _next_coin_id: int = 1
var _next_prop_id: int = 1
var _shop_spawned: bool = false
var _escape_exit: Node2D
var _defend_gate: Node2D
var _capture_flag: Node2D
var _level_choice: Node
var _choice_options: Array = []
var _disconnected_player_states: Dictionary = {}
var _awaiting_resync_after_reconnect: bool = false
var _parallax_layers: Array = []
var _parallax_focus_x: float = PARALLAX_ANCHOR_X
var chapter_mechanics: Node2D
var boss_arena: Node2D
var wave_director: Node
var room_manager: Node
var lighting_pipeline: Node
var depth_floor: Node2D = null
var depth_dressing: Node2D = null
var _foreground_root: Node2D = null
var _pacing_active: bool = false
var _pacing_plan: Dictionary = {}
var _level_started_msec: int = 0
var _result_shown: bool = false
var _hex_panel: CanvasLayer = null
var _hex_offer: Array = []
var _hex_offer_key: String = ""
var _hex_choice_pending: bool = false
var _hex_offer_token: int = 0
var _pending_result_after_hex: bool = false
var _pending_result_victory: bool = true
var _pending_result_detail: String = ""
var _hex_ally_serial: int = 0

func _ready() -> void:
    _initialize_seed()
    _level_started_msec = Time.get_ticks_msec()
    _pacing_active = enable_level_pacing \
        and (DisplayServer.get_name() != "headless" or force_pacing_for_test) \
        and not _is_non_battle_level() and not is_curse_altar
    _apply_level_theme()
    _show_level_name()
    if is_boss_level:
        AudioDirector.play_boss_music(chapter_id)
    else:
        AudioDirector.play_music("battle")
    NetworkManager.player_registered.connect(_on_player_registered)
    NetworkManager.player_removed.connect(_on_player_removed)
    NetworkManager.disconnected_from_host.connect(_on_host_disconnected)
    NetworkManager.reconnecting.connect(_on_reconnecting)
    NetworkManager.reconnect_failed.connect(_on_reconnect_failed)
    NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    NetworkManager.session_reconnected.connect(_on_session_reconnected)
    NetworkManager.battle_ready_requested.connect(_on_battle_ready_requested)
    NetworkManager.return_to_map_requested.connect(_on_return_map)
    NetworkManager.restart_requested.connect(_on_restart)
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.global_difficulty = difficulty
        if spawner.has_method("set_cycle"):
            spawner.set_cycle(cycle_count)
        if _is_non_battle_level():
            spawner.set_physics_process(false)
    _setup_players()
    _play_intro_dialogue()

    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            if not NetworkManager.battle_ready.is_connected(_on_battle_ready):
                NetworkManager.battle_ready.connect(_on_battle_ready)
            NetworkManager.notify_battle_ready()
        else:
            NetworkManager.notify_battle_ready()

    if is_boss_level and _can_spawn_authoritative():
        _setup_point_general_platform()

    if _is_non_battle_level():
        _setup_level_choice()
        result_screen = RESULT_SCREEN_SCENE.instantiate()
        add_child(result_screen)
        result_screen.restart_requested.connect(_request_restart)
        result_screen.map_requested.connect(_request_return_map)
        return

    _setup_objective()
    _setup_depth_floor()
    _setup_depth_dressing()
    _setup_lighting()
    _setup_wave_director()
    if _can_spawn_authoritative() and not is_curse_altar:
        _generate_props()
    if objective_type == "kill_general" and _can_spawn_authoritative():
        _spawn_general()
    if objective_type == "capture_flag":
        _spawn_capture_flag()
    if objective_type == "escape" and _can_spawn_authoritative():
        _spawn_escape_exit()
    if objective_type == "defend" and _can_spawn_authoritative():
        _spawn_defend_gate()
    if is_curse_altar:
        _setup_curse_altar()
    _setup_chapter_mechanics()

    result_screen = RESULT_SCREEN_SCENE.instantiate()
    add_child(result_screen)
    result_screen.restart_requested.connect(_request_restart)
    result_screen.map_requested.connect(_request_return_map)
    _open_stage_hex_offer()


## 章节开场对白只在主机/离线播放，客户端跟随主机同步的战斗流程。
func _play_intro_dialogue() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        return
    _get_hud().show_dialogue_once("%s_intro" % chapter_id, true)


func _initialize_seed() -> void:
    if run_seed == 0:
        run_seed = GameState.run_seed
    if run_seed == 0:
        run_seed = int(Time.get_unix_time_from_system())
        GameState.run_seed = run_seed
    if cycle_count <= 0:
        cycle_count = GameState.cycle_count
    _run_rng.seed = run_seed + cycle_count * 104729 + hash(level_id)
    seed(run_seed + cycle_count * 7919)

func _apply_level_theme() -> void:
    var theme: Dictionary = CHAPTER_THEMES.get(chapter_id, CHAPTER_THEMES["chapter1"])
    var background := get_node_or_null("Background") as ColorRect
    if background != null:
        background.color = theme["sky"]
        background.mouse_filter = Control.MOUSE_FILTER_IGNORE
        background.visible = false
    _setup_battle_backdrop(theme)
    _setup_foreground_occluders(theme)
    call_deferred("_upgrade_torch_flames")
    var ground_visual := get_node_or_null("Ground/Visual") as Polygon2D
    if ground_visual != null:
        ground_visual.color = theme["ground"]
    var decoration_root := Node2D.new()
    decoration_root.name = "Decorations"
    add_child(decoration_root)
    move_child(decoration_root, 1)
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(level_id) + 7717
    for index in 10:
        var marker := Node2D.new()
        marker.position = Vector2(
            160.0 + float(index) * 300.0 + rng.randf_range(-60.0, 60.0), 670.0
        )
        # Background banners: thin poles with a small hanging pennant, kept dim
        # so they read as scenery instead of gameplay arrows.
        var height := rng.randf_range(120.0, 190.0)
        var pole := Polygon2D.new()
        pole.color = Color(0.16, 0.15, 0.14, 1.0)
        pole.polygon = PackedVector2Array([
            Vector2(-3, -height), Vector2(3, -height), Vector2(3, 0), Vector2(-3, 0)
        ])
        marker.add_child(pole)
        var pennant := Polygon2D.new()
        # Saturated yellow under an additive key light clips to pure white.
        # Desaturate and drop the value so the pennant reads as dyed cloth.
        var cloth: Color = theme["accent"]
        pennant.color = cloth.lerp(Color(0.30, 0.14, 0.06), 0.55).darkened(0.25)
        pennant.polygon = PackedVector2Array([
            Vector2(3, -height + 6.0),
            Vector2(3 + 34.0, -height + 20.0),
            Vector2(3 + 20.0, -height + 34.0),
            Vector2(3 + 34.0, -height + 48.0),
            Vector2(3, -height + 40.0),
        ])
        marker.add_child(pennant)
        # A darker inner panel keeps the cloth from reading as a flat highlight
        # sticker once bloom touches the edge.
        var fold := Polygon2D.new()
        fold.color = pennant.color.darkened(0.35)
        fold.polygon = PackedVector2Array([
            Vector2(3, -height + 20.0),
            Vector2(3 + 22.0, -height + 27.0),
            Vector2(3 + 14.0, -height + 37.0),
            Vector2(3, -height + 34.0),
        ])
        marker.add_child(fold)
        decoration_root.add_child(marker)

## Silhouette grass tufts and rocks pinned to the very front of the frame. They
## give the fight a real foreground plane, which is the single cheapest way to
## stop a flat 2D scene from reading as a diorama. Drawn in world space above
## every actor and nudged sideways faster than the camera so they parallax.
func _setup_foreground_occluders(theme: Dictionary) -> void:
    var existing := get_node_or_null("ForegroundOccluders") as Node2D
    if existing != null:
        existing.queue_free()
    var root := Node2D.new()
    root.name = "ForegroundOccluders"
    root.z_index = 100
    add_child(root)
    _foreground_root = root
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(level_id) + hash(chapter_id) + 9137
    var ink := Color(0.035, 0.026, 0.020, 0.95)
    var rim := theme.get("accent", Color(0.85, 0.72, 0.25)) as Color
    var x := -260.0
    while x < PARALLAX_SPAN + 260.0:
        var tuft := Node2D.new()
        tuft.position = Vector2(x, 800.0 + rng.randf_range(-6.0, 22.0))
        var blades := 4 + rng.randi_range(0, 4)
        for blade in blades:
            var height := rng.randf_range(30.0, 68.0)
            var lean := rng.randf_range(-40.0, 40.0)
            var width := rng.randf_range(3.5, 7.0)
            var shape := Polygon2D.new()
            shape.polygon = _blade_polygon(height, lean, width)
            shape.color = ink
            tuft.add_child(shape)
            var edge := Polygon2D.new()
            edge.polygon = _blade_edge_polygon(height, lean, width)
            edge.color = Color(rim.r, rim.g, rim.b, 0.16)
            tuft.add_child(edge)
        if rng.randf() < 0.28:
            var rock := Polygon2D.new()
            var rock_w := rng.randf_range(46.0, 92.0)
            rock.polygon = PackedVector2Array([
                Vector2(-rock_w * 0.5, 6.0),
                Vector2(-rock_w * 0.34, -rock_w * 0.22),
                Vector2(0.0, -rock_w * 0.34),
                Vector2(rock_w * 0.32, -rock_w * 0.2),
                Vector2(rock_w * 0.5, 6.0),
            ])
            rock.color = Color(0.035, 0.026, 0.020, 0.94)
            tuft.add_child(rock)
            var rock_rim := Polygon2D.new()
            rock_rim.polygon = PackedVector2Array([
                Vector2(-rock_w * 0.34, -rock_w * 0.22),
                Vector2(0.0, -rock_w * 0.34),
                Vector2(rock_w * 0.32, -rock_w * 0.2),
                Vector2(rock_w * 0.24, -rock_w * 0.12),
                Vector2(0.0, -rock_w * 0.24),
                Vector2(-rock_w * 0.26, -rock_w * 0.14),
            ])
            rock_rim.color = Color(rim.r, rim.g, rim.b, 0.20)
            tuft.add_child(rock_rim)
        root.add_child(tuft)
        x += rng.randf_range(150.0, 320.0)

## Tapered, curved blade. Sampling a quadratic curve (instead of a 5-point
## spike) keeps the silhouette organic at 1080p without needing AA.
func _blade_polygon(height: float, lean: float, width: float) -> PackedVector2Array:
    var steps := 9
    var left_side := PackedVector2Array()
    var right_side := PackedVector2Array()
    for index in steps + 1:
        var t := float(index) / float(steps)
        var curve := Vector2(lean * t * t, -height * t)
        var taper := width * pow(1.0 - t, 0.85)
        var normal := Vector2(1.0, lean * 2.0 * t / maxf(height, 1.0)).normalized()
        left_side.append(curve - normal * taper)
        right_side.append(curve + normal * taper)
    var points := left_side
    for index in range(right_side.size() - 1, -1, -1):
        points.append(right_side[index])
    return points

func _blade_edge_polygon(height: float, lean: float, width: float) -> PackedVector2Array:
    var steps := 7
    var points := PackedVector2Array()
    for index in steps + 1:
        var t := float(index) / float(steps)
        var curve := Vector2(lean * t * t, -height * t)
        var taper := width * pow(1.0 - t, 0.85)
        var normal := Vector2(1.0, lean * 2.0 * t / maxf(height, 1.0)).normalized()
        points.append(curve + normal * taper * 0.35)
    for index in range(steps, -1, -1):
        var t := float(index) / float(steps)
        var curve := Vector2(lean * t * t, -height * t)
        var taper := width * pow(1.0 - t, 0.85)
        points.append(curve + Vector2(taper * 0.05, 0.0))
    return points

func _setup_battle_backdrop(theme: Dictionary) -> void:
    var backdrop_layer := get_node_or_null("BattleBackdrop") as CanvasLayer
    if backdrop_layer == null:
        backdrop_layer = CanvasLayer.new()
        backdrop_layer.name = "BattleBackdrop"
        backdrop_layer.layer = -10
        add_child(backdrop_layer)
        move_child(backdrop_layer, 0)
    var color_rect := backdrop_layer.get_node_or_null("Sky") as ColorRect
    if color_rect == null:
        color_rect = ColorRect.new()
        color_rect.name = "Sky"
        color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
        color_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        backdrop_layer.add_child(color_rect)
    color_rect.color = theme["sky"]
    var parallax_key := _resolve_parallax_key()
    if _build_parallax_layers(backdrop_layer, parallax_key):
        var layered_art := backdrop_layer.get_node_or_null("ChapterArt") as TextureRect
        if layered_art != null:
            layered_art.visible = false
        var layered_fade := backdrop_layer.get_node_or_null("SeamFade") as Control
        if layered_fade != null:
            layered_fade.visible = false
        _parallax_focus_x = _get_parallax_focus_x()
        return
    var texture_path := "res://assets/backgrounds/%s.png" % chapter_id
    if not ResourceLoader.exists(texture_path):
        return
    var texture_rect := backdrop_layer.get_node_or_null("ChapterArt") as TextureRect
    if texture_rect == null:
        texture_rect = TextureRect.new()
        texture_rect.name = "ChapterArt"
        texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
        texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        # The painted backdrops are 1920x640 panoramas. Anchor them to the lower
        # part of the screen and fade their top edge into the sky colour.
        texture_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
        texture_rect.offset_left = 0.0
        texture_rect.offset_right = 0.0
        texture_rect.offset_top = -1000.0
        texture_rect.offset_bottom = -280.0
        texture_rect.grow_horizontal = Control.GROW_DIRECTION_BOTH
        texture_rect.grow_vertical = Control.GROW_DIRECTION_BEGIN
        backdrop_layer.add_child(texture_rect)
    texture_rect.visible = true
    _setup_backdrop_fade(backdrop_layer, theme["sky"])
    texture_rect.texture = load(texture_path)
    texture_rect.modulate = Color(1.0, 1.0, 1.0, 0.92)

func _resolve_parallax_key() -> String:
    for candidate in [level_id, chapter_id]:
        var key := str(candidate)
        if key == "":
            continue
        if ResourceLoader.exists("res://assets/backgrounds/layers/%s_sky.png" % key):
            return key
        if ResourceLoader.exists("res://assets/backgrounds/layers/%s_mid.png" % key):
            return key
    return ""

func _build_parallax_layers(backdrop_layer: CanvasLayer, key: String) -> bool:
    if key == "":
        return false
    var available: Array = []
    for definition in PARALLAX_LAYERS:
        var suffix := str(definition["suffix"])
        var path := "res://assets/backgrounds/layers/%s_%s.png" % [key, suffix]
        if ResourceLoader.exists(path):
            available.append({"definition": definition, "path": path})
    if available.is_empty():
        return false
    var root := backdrop_layer.get_node_or_null("ParallaxRoot") as Control
    if root == null:
        root = Control.new()
        root.name = "ParallaxRoot"
        root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        backdrop_layer.add_child(root)
    # Solid plate under the painted ground row: the plates are 1080 tall and
    # the camera can show further down than that, so without this the sky
    # colour would leak below the terrain.
    var ground_fill := root.get_node_or_null("GroundFill") as ColorRect
    if ground_fill == null:
        ground_fill = ColorRect.new()
        ground_fill.name = "GroundFill"
        ground_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
        # 底色是「阴影里的泥土」，不是纯黑。之前用 0.055 的近黑，再叠上
        # screen_grade 的 floor_darken，画面下三分之一直接变成 (0,0,0) 的空洞，
        # 一眼就是没做完的 demo。留一点暖色底，阴影才有材质。
        ground_fill.color = Color(0.165, 0.118, 0.082, 1.0)
        root.add_child(ground_fill)
        root.move_child(ground_fill, 0)
    # Tiling ground texture sits on top of the flat fill so the area below the
    # walk line reads as dirt rather than a solid band.
    var ground_tile := root.get_node_or_null("GroundTile") as TextureRect
    if ground_tile == null:
        ground_tile = TextureRect.new()
        ground_tile.name = "GroundTile"
        ground_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
        ground_tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ground_tile.stretch_mode = TextureRect.STRETCH_TILE
        ground_tile.anchor_right = 0.0
        ground_tile.anchor_bottom = 0.0
        root.add_child(ground_tile)
        root.move_child(ground_tile, 1)
    var tile_path := "res://assets/backgrounds/layers/%s_tile.png" % key
    if ResourceLoader.exists(tile_path):
        ground_tile.texture = load(tile_path)
        ground_tile.modulate = Color(1.0, 1.0, 1.0, 1.0)
    else:
        ground_tile.texture = null
    # The ground band runs to the bottom of the frame. Without a gradient the
    # repeated tile reads as a flat strip; this fades it into shadow so the
    # band gains depth and the eye stays on the walk line.
    var ground_shade := root.get_node_or_null("GroundShade") as TextureRect
    if ground_shade == null:
        ground_shade = TextureRect.new()
        ground_shade.name = "GroundShade"
        ground_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        ground_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ground_shade.stretch_mode = TextureRect.STRETCH_SCALE
        ground_shade.anchor_right = 0.0
        ground_shade.anchor_bottom = 0.0
        root.add_child(ground_shade)
        root.move_child(ground_shade, 2)
    ground_shade.texture = _make_ground_shade_texture()
    ground_shade.modulate = Color(1.0, 1.0, 1.0, 1.0)
    # The tiled ground plate begins on a hard opaque row, which reads as a
    # ruled line straight across the walk line. A short gradient in the
    # plate's own haze colour dissolves that seam.
    var ground_seam := root.get_node_or_null("GroundSeam") as TextureRect
    if ground_seam == null:
        ground_seam = TextureRect.new()
        ground_seam.name = "GroundSeam"
        ground_seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
        ground_seam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ground_seam.stretch_mode = TextureRect.STRETCH_SCALE
        ground_seam.anchor_right = 0.0
        ground_seam.anchor_bottom = 0.0
        root.add_child(ground_seam)
        root.move_child(ground_seam, 3)
    ground_seam.texture = _make_ground_seam_texture()
    # The near/fore plates now fade out under the walk line, so a haze band on
    # top of the tile only adds a pale strip. Keep it as a whisper of contact
    # light instead of a visible ledge.
    ground_seam.modulate = Color(1.0, 1.0, 1.0, 0.35)
    _parallax_layers.clear()
    for entry in available:
        var definition: Dictionary = entry["definition"]
        var suffix := str(definition["suffix"])
        var node_name := "Layer_%s" % suffix.capitalize()
        var layer := root.get_node_or_null(node_name) as TextureRect
        if layer == null:
            layer = TextureRect.new()
            layer.name = node_name
            layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
            layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            layer.stretch_mode = TextureRect.STRETCH_SCALE
            layer.anchor_right = 0.0
            layer.anchor_bottom = 0.0
            root.add_child(layer)
        layer.texture = load(str(entry["path"]))
        var alpha := float(definition.get("alpha", 1.0))
        layer.modulate = Color(1.0, 1.0, 1.0, alpha)
        layer.material = _make_layer_material(suffix)
        layer.position = Vector2.ZERO
        _parallax_layers.append({
            "node": layer,
            "shift": float(definition.get("shift", 0.0)),
        })
    return true

## Aerial perspective: the further back a plate sits, the blurrier, flatter and
## cooler it gets. Painted plates are all equally crisp, which is the main
## reason the parallax read as a stack of posters rather than a landscape.
func _make_layer_material(suffix: String) -> ShaderMaterial:
    var settings := {
        "sky": {"blur": 6.0, "desat": 0.18, "tint": 0.12},
        "far": {"blur": 4.2, "desat": 0.22, "tint": 0.15},
        "mid": {"blur": 1.1, "desat": 0.10, "tint": 0.05},
        "near": {"blur": 0.3, "desat": 0.04, "tint": 0.02},
        "fore": {"blur": 0.0, "desat": 0.0, "tint": 0.0},
    }
    var entry: Dictionary = settings.get(suffix, settings["mid"])
    var material := ShaderMaterial.new()
    material.shader = BACKDROP_BLUR_SHADER
    material.set_shader_parameter("blur_radius", float(entry["blur"]))
    material.set_shader_parameter("desaturate", float(entry["desat"]))
    material.set_shader_parameter("aerial_strength", float(entry["tint"]))
    # The near/fore plates are painted right past the walk line and end on an
    # opaque row of dirt. Drawn over the tiled ground that row reads as a hard
    # ruled seam, so fade those two plates out just below the art ground row and
    # let the tile carry the play field.
    if suffix == "near" or suffix == "fore":
        material.set_shader_parameter("ground_fade_start", 0.895)
        material.set_shader_parameter("ground_fade_end", 1.0)
    return material

## Vertical gradient laid over the tiled ground so the band darkens toward the
## bottom of the frame instead of ending in a hard repeated edge.
func _make_ground_shade_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    # The play field should read as a shadowed plane that recedes, not a lit
    # orange plate: start with a soft scrim right under the walk line, keep a
    # sliver of bounce in the middle, and sink to near-black at the frame edge.
    # The old curve ended at 86% near-black. Combined with screen_grade's
    # floor_darken and the vignette that multiplied the bottom sixth of the
    # frame down to literal (0,0,0), which read as a hole in the render. Keep
    # the recession but stop well short of opaque so the dirt still has grain.
    # Alpha here is a multiply against the tile, so a near-black scrim at 0.52
    # plus screen_grade's floor_darken and the vignette crushed the bottom
    # sixth to literal (0,0,0). The scrim now peaks at 0.34 and uses a warm
    # shadow tone, which keeps the dirt grain readable all the way to the edge.
    gradient.offsets = PackedFloat32Array([0.0, 0.10, 0.42, 0.72, 1.0])
    gradient.colors = PackedColorArray([
        Color(0.16, 0.10, 0.06, 0.22),
        Color(0.16, 0.10, 0.06, 0.10),
        Color(0.15, 0.095, 0.058, 0.18),
        Color(0.14, 0.088, 0.055, 0.27),
        Color(0.13, 0.082, 0.052, 0.34),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.0, 0.0)
    texture.fill_to = Vector2(0.0, 1.0)
    texture.width = 8
    texture.height = 256
    return texture

## Blend band that sits on the ground plate's top edge. It starts in the haze
## colour the painted terrain ends on and fades out, so the tile looks like it
## continues the ground instead of being pasted on.
func _make_ground_seam_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.30, 0.68, 1.0])
    gradient.colors = PackedColorArray([
        Color(0.74, 0.66, 0.54, 0.92),
        Color(0.70, 0.61, 0.49, 0.55),
        Color(0.66, 0.56, 0.44, 0.18),
        Color(0.62, 0.52, 0.40, 0.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.0, 0.0)
    texture.fill_to = Vector2(0.0, 1.0)
    texture.width = 8
    texture.height = 128
    return texture

func _get_parallax_focus_x() -> float:
    if room_manager != null and is_instance_valid(room_manager):
        return float(room_manager.call("parallax_anchor_x"))
    if player != null and is_instance_valid(player):
        return player.global_position.x
    for peer_id in _player_nodes:
        var node = _player_nodes[peer_id]
        if node != null and is_instance_valid(node):
            return node.global_position.x
    return PARALLAX_ANCHOR_X

func _update_parallax_backdrop(delta: float) -> void:
    if _parallax_layers.is_empty():
        return
    var target_x := _get_parallax_focus_x()
    _parallax_focus_x = lerpf(_parallax_focus_x, target_x, 1.0 - exp(-7.0 * delta))
    var viewport_size := get_viewport().get_visible_rect().size
    var camera := _get_active_camera()
    if camera == null:
        return
    var zoom := maxf(camera.zoom.x, 0.01)
    var cam_pos := camera.get_screen_center_position()
    # World units visible on screen, plus margin so the plates always cover.
    var world_w := viewport_size.x / zoom
    var world_h := viewport_size.y / zoom
    var art_w := 2400.0
    var art_h := 1080.0
    var world_per_px := maxf(world_w / art_w, world_h / art_h) * 1.06
    var screen_per_px := world_per_px * zoom
    # Room mode shifts Ground by whole 900px bands. Reading the collision top
    # keeps the painted ground row and foreground tufts glued to the walk line
    # in every branch room; a fixed 670 world Y leaves them a band behind.
    var ground_world_y := PARALLAX_GROUND_WORLD_Y
    var ground_body := get_node_or_null("Ground") as StaticBody2D
    if ground_body != null:
        var shape_node := ground_body.get_node_or_null("CollisionShape2D") as CollisionShape2D
        if shape_node != null and shape_node.shape is RectangleShape2D:
            ground_world_y = ground_body.global_position.y \
                - (shape_node.shape as RectangleShape2D).size.y * 0.5
    var ground_screen_y := (ground_world_y - cam_pos.y) * zoom + viewport_size.y * 0.5
    _update_foreground_occluders(cam_pos, zoom, viewport_size, ground_screen_y)

    var root := _parallax_layers[0]["node"].get_parent() as Control
    var ground_fill := root.get_node_or_null("GroundFill") as ColorRect if root != null else null
    var ground_tile := root.get_node_or_null("GroundTile") as TextureRect if root != null else null
    var ground_shade := root.get_node_or_null("GroundShade") as TextureRect if root != null else null
    var ground_seam := root.get_node_or_null("GroundSeam") as TextureRect if root != null else null
    var below_ground := maxf(0.0, viewport_size.y - ground_screen_y)
    if ground_fill != null:
        ground_fill.position = Vector2(0.0, ground_screen_y)
        ground_fill.size = Vector2(viewport_size.x, below_ground)
    if ground_tile != null and ground_tile.texture != null:
        ground_tile.position = Vector2(0.0, ground_screen_y)
        ground_tile.size = Vector2(viewport_size.x, below_ground)
        # The tile art is a warm mid-brown; at 0.55 it dominates the frame and
        # the play field turns into an orange carpet. Keep it as a texture hint
        # on a dark plane instead.
        ground_tile.modulate = Color(0.86, 0.76, 0.63, 0.52)
    if ground_shade != null and ground_shade.texture != null:
        ground_shade.position = Vector2(0.0, ground_screen_y)
        ground_shade.size = Vector2(viewport_size.x, below_ground)
    if ground_seam != null and ground_seam.texture != null:
        # Overlap the plate slightly so the fade starts above the hard row.
        ground_seam.position = Vector2(0.0, ground_screen_y - 8.0)
        ground_seam.size = Vector2(viewport_size.x, 30.0)

    for entry in _parallax_layers:
        var layer := entry["node"] as TextureRect
        if layer == null or not is_instance_valid(layer) or layer.texture == null:
            continue
        var texture_size := layer.texture.get_size()
        if texture_size.x <= 0.0 or texture_size.y <= 0.0:
            continue
        layer.size = texture_size * screen_per_px
        # 0 = pinned to the anchor, 1 = locked to the camera (nearest layer).
        var depth := clampf(float(entry["shift"]) / 200.0, 0.0, 1.0)
        var anchor_x := PARALLAX_ANCHOR_X
        if room_manager != null and is_instance_valid(room_manager):
            anchor_x = float(room_manager.call("parallax_anchor_x"))
        var art_center_world_x := anchor_x \
            + (_parallax_focus_x - anchor_x) * (1.0 - depth * 0.92)
        var center_screen_x := (art_center_world_x - cam_pos.x) * zoom + viewport_size.x * 0.5
        var plate_w := texture_size.x * screen_per_px
        # The painted plate must always cover the viewport; near the room edge
        # the parallax offset would otherwise expose a strip of raw sky.
        var left_x := minf(center_screen_x - plate_w * 0.5, 0.0)
        left_x = maxf(left_x, viewport_size.x - plate_w)
        layer.position = Vector2(
            left_x,
            ground_screen_y - PARALLAX_ART_GROUND_Y * screen_per_px
        )

## Foreground silhouettes live in world space, so they need to slide against the
## camera faster than the play field. Moving the whole row by a fraction of the
## camera delta keeps them glued to the frame edge instead of drifting away.
func _update_foreground_occluders(
    cam_pos: Vector2, zoom: float, viewport_size: Vector2, ground_screen_y: float
) -> void:
    if _foreground_root == null or not is_instance_valid(_foreground_root):
        return
    # Sit just under the walk line so the tufts overlap the actors' shins. That
    # is what sells the depth; anchored at the frame bottom they vanish behind
    # the HUD instead.
    var desired_screen_y := ground_screen_y + 96.0
    var world_y := cam_pos.y + (desired_screen_y - viewport_size.y * 0.5) / zoom
    var drift := (cam_pos.x - PARALLAX_ANCHOR_X) * 0.14
    _foreground_root.position = Vector2(drift, world_y - 800.0)

## The palisade draws its flame as flat polygons. Once the room walls exist,
## swap that block for a flickering glow sprite + point light so the torches
## read as fire instead of an orange sticker. Runs deferred because the walls
## are built by RoomManager after the theme pass.
func _upgrade_torch_flames() -> void:
    var torches: Array = []
    _collect_torches(self, torches)
    for torch in torches:
        _replace_torch_flame(torch)

func _collect_torches(node: Node, out: Array) -> void:
    # Match on the authored node name instead of the flame colour: the palette
    # is tuned per chapter, and a colour match silently stops finding torches
    # the moment the art is retinted.
    if node.name == "TorchFlameOuter":
        out.append(node.get_parent())
        return
    for child in node.get_children():
        _collect_torches(child, out)

func _replace_torch_flame(holder: Node) -> void:
    if holder == null or holder.has_node("Flicker"):
        return
    var anchor := Vector2.ZERO
    var found := false
    for child in holder.get_children():
        if child is Polygon2D:
            var polygon := child as Polygon2D
            var is_flame := polygon.name == "TorchFlameOuter" \
                or polygon.name == "TorchFlameInner" \
                or polygon.name == "TorchGlow"
            if is_flame:
                if not found and polygon.name == "TorchFlameOuter":
                    for point in polygon.polygon:
                        anchor += point
                    anchor /= float(polygon.polygon.size())
                    found = true
                polygon.queue_free()
    if not found:
        return
    var flicker := Node2D.new()
    flicker.name = "Flicker"
    flicker.set_script(TORCH_FLICKER_SCRIPT)
    flicker.position = anchor
    holder.add_child(flicker)
    var glow := Sprite2D.new()
    glow.name = "Glow"
    glow.texture = _make_torch_glow_texture()
    # 2.4x of a 128px gradient is a 300px halo: it washed the whole palisade
    # into flat orange. The light should pool at the flame, not flood the wall.
    glow.scale = Vector2(1.35, 1.35)
    glow.modulate = Color(1.0, 1.0, 1.0, 0.40)
    flicker.add_child(glow)
    var flame := Sprite2D.new()
    flame.name = "Flame"
    flame.texture = _make_flame_texture()
    flame.scale = Vector2(0.52, 0.68)
    flame.modulate = Color(1.0, 1.0, 1.0, 0.92)
    flicker.add_child(flame)

func _make_torch_glow_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.68, 1.0])
    gradient.colors = PackedColorArray([
        Color(1.0, 0.86, 0.60, 0.42),
        Color(1.0, 0.62, 0.26, 0.22),
        Color(1.0, 0.42, 0.14, 0.07),
        Color(1.0, 0.34, 0.10, 0.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(0.5, 0.0)
    texture.width = 128
    texture.height = 128
    return texture

## Teardrop flame: warm core, orange body, faint smoke tip. Drawn into an
## ImageTexture so it can be tinted and scaled by the flicker node.
func _make_flame_texture() -> ImageTexture:
    var size := 64
    var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
    for y in size:
        for x in size:
            var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
            var v := 1.0 - (float(y) + 0.5) / float(size)
            # Taper toward the top so the silhouette reads as a flame.
            var width := pow(1.0 - v, 0.72) * 0.92
            var edge := 1.0 - smoothstep(width * 0.62, width, absf(u))
            if v > 0.98 or v < 0.02:
                edge = 0.0
            var core := 1.0 - smoothstep(0.0, width * 0.5, absf(u))
            var hot := clampf((v - 0.18) * 1.5, 0.0, 1.0) * core
            var color := Color(0.98, 0.42, 0.10).lerp(Color(1.0, 0.92, 0.62), hot)
            image.set_pixel(x, y, Color(color.r, color.g, color.b, edge))
    return ImageTexture.create_from_image(image)

func _get_active_camera() -> Camera2D:
    if player != null and is_instance_valid(player):
        var cam := player.get_node_or_null("Camera2D") as Camera2D
        if cam != null and cam.is_current():
            return cam
    for peer_id in _player_nodes:
        var node = _player_nodes[peer_id]
        if node == null or not is_instance_valid(node):
            continue
        var cam := node.get_node_or_null("Camera2D") as Camera2D
        if cam != null and cam.is_current():
            return cam
    return get_viewport().get_camera_2d()

func _setup_backdrop_fade(backdrop_layer: CanvasLayer, sky: Color) -> void:
    var fade := backdrop_layer.get_node_or_null("SeamFade") as Control
    if fade == null:
        fade = Control.new()
        fade.name = "SeamFade"
        fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        backdrop_layer.add_child(fade)
        for index in range(16):
            var strip := ColorRect.new()
            strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
            strip.anchor_right = 1.0
            strip.anchor_top = 1.0
            strip.anchor_bottom = 1.0
            strip.offset_left = 0.0
            strip.offset_right = 0.0
            strip.offset_top = -1000.0 + index * 10.0
            strip.offset_bottom = strip.offset_top + 10.0
            fade.add_child(strip)
    for index in range(fade.get_child_count()):
        var strip := fade.get_child(index) as ColorRect
        if strip != null:
            strip.color = Color(sky.r, sky.g, sky.b, 1.0 - float(index) / 15.0)

func _show_level_name() -> void:
    var display_name := ""
    var chapter := LevelDatabase.get_chapter(chapter_id)
    for layer in chapter.get("layers", []):
        for level in layer:
            if str(level.get("id", "")) == level_id:
                display_name = Localization.t_or("level." + level_id, str(level.get("name", "")))
                break
    if display_name == "":
        display_name = Localization.t_or("chapter." + str(chapter_id), str(chapter.get("name", "")))
    var hud := _get_hud()
    if hud != null and hud.has_method("show_level_name"):
        var chapter_name := Localization.t_or("chapter." + str(chapter_id), str(chapter.get("name", "")))
        if display_name == chapter_name or display_name.begins_with(chapter_name):
            hud.show_level_name(display_name)
        else:
            hud.show_level_name("%s · %s" % [chapter_name, display_name])

func get_run_seed() -> int:
    return run_seed

func get_cycle_count() -> int:
    return cycle_count

func _on_battle_ready(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    _sync_full_state_to_peer(peer_id)

func _exit_tree() -> void:
    NetworkManager.notify_battle_leave()

func _process(delta: float) -> void:
    if _finished:
        return
    _update_parallax_backdrop(delta)
    if chapter_mechanics != null and is_instance_valid(chapter_mechanics):
        if chapter_mechanics.has_mechanic("night"):
            var night: Node = chapter_mechanics.get_mechanic("night")
            if night != null and player != null and is_instance_valid(player):
                night.set_vision_target(player)
    if _boss_node != null and is_instance_valid(_boss_node):
        if _get_hud().has_method("update_boss_bar"):
            _get_hud().update_boss_bar(_boss_node)
    _check_escape_reached()
    if not is_boss_level:
        return
    if _boss_node == null or not is_instance_valid(_boss_node):
        return
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        _point_general_platform.queue_free()
        _point_general_platform = null
        _get_hud().show_point_general(null)

func _check_escape_reached() -> void:
    if objective_type != "escape" or _finished:
        return
    if objective_manager == null or not is_instance_valid(objective_manager):
        return
    if _escape_exit == null or not is_instance_valid(_escape_exit):
        return
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.global_position.distance_to(_escape_exit.global_position) <= 120.0:
            objective_manager.notify_escape_reached()
            return

func _is_non_battle_level() -> bool:
    return level_type == "event" or level_type == "rest"

func _setup_level_choice() -> void:
    _level_choice = LEVEL_CHOICE_SCENE.instantiate()
    add_child(_level_choice)
    _level_choice.choice_made.connect(_on_level_choice_made)
    if not _can_spawn_authoritative():
        _level_choice.setup(
            Localization.t("level_choice.wait_title"),
            Localization.t("level_choice.wait_hint"), []
        )
        _request_level_choice()
        return
    _choice_options = _generate_level_choices()
    _level_choice.setup(
        _get_level_choice_title(),
        _get_level_choice_hint(),
        _choice_options
    )

func _get_level_choice_title() -> String:
    if level_type == "rest":
        return Localization.t("level_choice.rest_title")
    return Localization.t("level_choice.altar_title")

func _get_level_choice_hint() -> String:
    if level_type == "rest":
        return Localization.t("level_choice.rest_hint")
    return Localization.t("level_choice.altar_hint")

func _generate_level_choices() -> Array:
    var pool: Array = []
    if level_type == "rest":
        var heal := {
            "kind": "heal",
            "title": Localization.t("level_choice.heal_title"),
            "desc": Localization.t("level_choice.heal_desc"),
            "heal_ratio": 0.4
        }
        pool.append(heal)
    var normal_pool := ItemDatabase.get_random_normal_item()
    var candidates: Array = []
    if not normal_pool.is_empty():
        candidates.append(normal_pool)
    while candidates.size() < 3:
        var item := ItemDatabase.get_random_normal_item()
        if item.is_empty():
            break
        var duplicated := false
        for existing in candidates:
            if str(existing.get("id", "")) == str(item.get("id", "")):
                duplicated = true
                break
        if not duplicated:
            candidates.append(item)
    for item in candidates:
        var item_id := str(item.get("id", ""))
        pool.append({
            "kind": "item",
            "title": Localization.data("item", item_id, "name",
                    str(item.get("name", Localization.t("level_choice.loot_fallback")))),
            "desc": Localization.data("item", item_id, "desc", _describe_item(item)),
            "item": item
        })
    return pool

func _describe_item(item: Dictionary) -> String:
    var custom := str(item.get("description", ""))
    if custom != "":
        return custom
    var effect_type := str(item.get("effect_type", ""))
    if effect_type != "":
        var key := "level_choice.effect.%s" % effect_type
        if Localization.has_key(key):
            return Localization.format(key, {"value": int(item.get("value", 0))})
    if item.get("talisman", false):
        return Localization.t("level_choice.item_talisman")
    return Localization.t("level_choice.item_stat")

func _request_level_choice() -> void:
    await get_tree().create_timer(0.5).timeout
    var attempts: int = 0
    while _choice_options.is_empty() and attempts < 10 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == NetworkManager.host_peer_id():
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        _client_level_choice_ready.rpc_id(NetworkManager.host_peer_id())
        await get_tree().create_timer(0.75).timeout
        attempts += 1

@rpc("any_peer", "call_remote", "reliable")
func _client_level_choice_ready() -> void:
    if not multiplayer.is_server() or _choice_options.is_empty():
        return
    _sync_level_choice.rpc_id(multiplayer.get_remote_sender_id(), _choice_options)

@rpc("authority", "call_remote", "reliable")
func _sync_level_choice(options: Array) -> void:
    _choice_options = options.duplicate()
    if _level_choice != null and is_instance_valid(_level_choice):
        _level_choice.setup(
            _get_level_choice_title(),
            _get_level_choice_hint(),
            _choice_options
        )

func _on_level_choice_made(index: int) -> void:
    if _finished:
        return
    if _can_spawn_authoritative():
        _apply_level_choice(index)
        return
    _server_level_choice.rpc_id(NetworkManager.host_peer_id(), index)

@rpc("any_peer", "call_remote", "reliable")
func _server_level_choice(index: int) -> void:
    if not multiplayer.is_server() or _finished:
        return
    _apply_level_choice(index)

func _apply_level_choice(index: int) -> void:
    if _finished or index < 0 or index >= _choice_options.size():
        return
    _finished = true
    var option: Dictionary = _choice_options[index]
    var players := get_tree().get_nodes_in_group("players")
    if str(option.get("kind", "")) == "heal":
        for player_node in players:
            if player_node.has_method("heal"):
                player_node.heal(int(float(player_node.maximum_health) * float(option.get("heal_ratio", 0.4))))
    elif option.has("item"):
        var item: Dictionary = option["item"]
        for player_node in players:
            if player_node.has_method("apply_item"):
                player_node.apply_item(item)
    if Progression != null and (not NetworkManager.is_network_active() or multiplayer.is_server()):
        Progression.advance_chapter_layer(chapter_id, map_layer)
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, map_layer + 1)
    var summary: String = _get_hud().get_result_summary() + Localization.format(
        "result.suffix_choice", {"title": str(option.get("title", ""))}
    )
    result_screen.show_result(true, summary)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_show_result", [true, summary])
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_level_choice_done", [index])

@rpc("authority", "call_remote", "reliable")
func _client_level_choice_done(index: int) -> void:
    if _finished:
        return
    _finished = true
    if _level_choice != null and is_instance_valid(_level_choice):
        _level_choice.disable_choices()

func _setup_players() -> void:
    var scene_player := get_node_or_null("Player")
    if scene_player != null:
        scene_player.queue_free()

    if not NetworkManager.is_network_active():
        _spawn_player_node(1, true)
        return

    if NetworkManager.is_host:
        for peer_id in NetworkManager.connected_players:
            _spawn_player_node(peer_id, peer_id == multiplayer.get_unique_id())
        return

    _request_battle_sync()

func _can_spawn_authoritative() -> bool:
    return not NetworkManager.is_network_active() or multiplayer.is_server()

func _request_battle_sync() -> void:
    await get_tree().create_timer(0.5).timeout
    var attempts: int = 0
    while not _client_synced and attempts < 26 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == NetworkManager.host_peer_id():
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        if not NetworkManager.is_connection_ready():
            await get_tree().create_timer(0.25).timeout
            continue
        NetworkManager.notify_battle_ready()
        _client_battle_ready.rpc_id(NetworkManager.host_peer_id())
        await get_tree().create_timer(0.75).timeout
        attempts += 1

func _on_battle_ready_requested() -> void:
    if not NetworkManager.is_network_active() or multiplayer.is_server():
        return
    NetworkManager.notify_battle_ready()
    _client_battle_ready.rpc_id(NetworkManager.host_peer_id())

@rpc("any_peer", "call_remote", "reliable")
func _client_battle_ready() -> void:
    if not multiplayer.is_server():
        return
    _sync_full_state_to_peer(multiplayer.get_remote_sender_id())

func _broadcast_battle_state() -> void:
    if not _can_spawn_authoritative():
        return
    for peer_id in NetworkManager.connected_players:
        if peer_id != multiplayer.get_unique_id():
            _sync_full_state_to_peer(peer_id)

func _sync_full_state_to_peer(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    if not NetworkManager.connected_players.has(peer_id):
        return
    if not NetworkManager.is_peer_battle_ready(peer_id):
        return
    for existing_peer in NetworkManager.connected_players:
        _spawn_player_remote.rpc_id(peer_id, existing_peer)
    for boss_entry in _boss_nodes:
        if boss_entry == null or not is_instance_valid(boss_entry):
            continue
        _spawn_boss_remote.rpc_id(
            peer_id,
            boss_entry.global_position,
            boss_entry.maximum_health,
            boss_entry.current_health,
            boss_entry.attack_damage,
            cycle_count,
            str(boss_entry.boss_id)
        )
    if _general_node != null and is_instance_valid(_general_node):
        _spawn_general_remote.rpc_id(
            peer_id,
            _general_node.global_position,
            _general_node.maximum_health,
            _general_node.current_health,
            _general_node.attack_damage
        )
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        _spawn_point_general_remote.rpc_id(
            peer_id,
            _point_general_platform.global_position,
            _point_general_platform.progress,
            _point_general_platform.is_completed
        )
    for prop in get_tree().get_nodes_in_group("world_props"):
        if prop.name.begins_with("Prop_"):
            var prop_blessing := ""
            if prop.has_method("setup_blessing"):
                prop_blessing = str(prop.blessing_id)
            _spawn_prop_remote.rpc_id(
                peer_id,
                str(prop.get_meta("prop_type", "chest")),
                int(str(prop.name).trim_prefix("Prop_")),
                prop.global_position,
                prop_blessing
            )
            _sync_prop_state_remote.rpc_id(
                peer_id,
                int(str(prop.name).trim_prefix("Prop_")),
                _is_prop_used(prop),
                _get_prop_label(prop)
            )
    for pickup in get_tree().get_nodes_in_group("item_pickups"):
        _spawn_pickup_remote.rpc_id(
            peer_id,
            int(pickup.pickup_id),
            pickup.global_position,
            pickup.item
        )
    for coin in get_tree().get_nodes_in_group("coins"):
        _spawn_coin_remote.rpc_id(peer_id, int(coin.coin_id), coin.global_position, int(coin.value))
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_nodes.has(int(player_node.network_owner_id)):
            continue
        _sync_player_state_remote.rpc_id(
            peer_id,
            int(player_node.network_owner_id),
            player_node.global_position,
            int(player_node.current_health),
            int(player_node.maximum_health),
            int(player_node.gold),
            player_node.items.duplicate(),
            player_node.talisman.duplicate(),
            player_node.hex_ids.duplicate()
        )
    if objective_manager != null and objective_manager.has_method("sync_full_state_to_peer"):
        objective_manager.sync_full_state_to_peer(peer_id)
    var spawner := get_node_or_null("EnemySpawner")
    if spawner != null and spawner.has_method("sync_existing_enemies_to"):
        spawner.sync_existing_enemies_to(peer_id)

func _is_prop_used(prop: Node) -> bool:
    if "_used" in prop:
        return bool(prop.get("_used"))
    if "_opened" in prop:
        return bool(prop.get("_opened"))
    return false

func _get_prop_label(prop: Node) -> String:
    var label := prop.get_node_or_null("Label")
    if label is Label:
        return label.text
    return ""

func _on_player_registered(peer_id: int) -> void:
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    var session_id := NetworkManager.get_session_for_peer(peer_id)
    if session_id != "" and NetworkManager.has_pending_session(session_id):
        _restore_reconnected_player(peer_id, session_id)
        return
    _spawn_player_node(peer_id, false)
    for target_peer in NetworkManager.connected_players:
        if target_peer == multiplayer.get_unique_id() or target_peer == peer_id:
            continue
        _spawn_player_remote.rpc_id(target_peer, peer_id)
    if _awaiting_resync_after_reconnect:
        _awaiting_resync_after_reconnect = false
        _client_synced = false
        _request_battle_sync()

func _restore_reconnected_player(peer_id: int, session_id: String) -> void:
    var old_peer_id := NetworkManager.consume_pending_session(session_id)
    var restored: Dictionary = _disconnected_player_states.get(old_peer_id, {})
    _spawn_player_node(peer_id, false)
    for target_peer in NetworkManager.connected_players:
        if target_peer == multiplayer.get_unique_id() or target_peer == peer_id:
            continue
        _spawn_player_remote.rpc_id(target_peer, peer_id)
    if restored.is_empty():
        return
    var target: Node = _player_nodes.get(peer_id, null)
    if target == null or not is_instance_valid(target):
        return
    target.global_position = restored["position"]
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(restored["items"], restored["talisman"])
    if target.has_method("sync_hex_snapshot"):
        target.sync_hex_snapshot(restored.get("hex_ids", []))
    target.maximum_health = int(restored["maximum_health"])
    target.current_health = int(restored["health"])
    target.gold = int(restored["gold"])
    if target.has_signal("health_changed"):
        target.health_changed.emit(target.current_health, target.maximum_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(target.gold)
    _disconnected_player_states.erase(old_peer_id)

func _on_player_removed(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        if is_instance_valid(removed) and NetworkManager.is_network_active():
            _disconnected_player_states[peer_id] = {
                "position": removed.global_position,
                "health": int(removed.current_health),
                "maximum_health": int(removed.maximum_health),
                "gold": int(removed.gold),
                "items": removed.items.duplicate(),
                "talisman": removed.talisman.duplicate(),
                "hex_ids": removed.hex_ids.duplicate() if "hex_ids" in removed else []
            }
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()
    if not _can_spawn_authoritative() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remove_player_remote", [peer_id])

func _on_session_reconnected(old_peer_id: int, new_peer_id: int) -> void:
    if not _can_spawn_authoritative() or old_peer_id == new_peer_id:
        return
    if _player_nodes.has(new_peer_id):
        _restore_reconnected_player_state(new_peer_id, old_peer_id)
        return
    var waited := 0.0
    while waited < 2.0 and not _player_nodes.has(new_peer_id):
        await get_tree().create_timer(0.05).timeout
        waited += 0.05
    if not is_inside_tree():
        return
    if not _player_nodes.has(new_peer_id):
        _spawn_player_node(new_peer_id, false)
        for target_peer in NetworkManager.connected_players:
            if target_peer == multiplayer.get_unique_id() or target_peer == new_peer_id:
                continue
            _spawn_player_remote.rpc_id(target_peer, new_peer_id)
    _restore_reconnected_player_state(new_peer_id, old_peer_id)

func _restore_reconnected_player_state(new_peer_id: int, old_peer_id: int) -> void:
    var restored: Dictionary = _disconnected_player_states.get(old_peer_id, {})
    var target: Node = _player_nodes.get(new_peer_id, null)
    if restored.is_empty() or target == null or not is_instance_valid(target):
        return
    target.global_position = restored["position"]
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(restored["items"], restored["talisman"])
    if target.has_method("sync_hex_snapshot"):
        target.sync_hex_snapshot(restored.get("hex_ids", []))
    target.maximum_health = int(restored["maximum_health"])
    target.current_health = int(restored["health"])
    target.gold = int(restored["gold"])
    if target.has_signal("health_changed"):
        target.health_changed.emit(target.current_health, target.maximum_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(target.gold)
    _disconnected_player_states.erase(old_peer_id)
    for peer_id in NetworkManager.connected_players:
        if peer_id == multiplayer.get_unique_id() or peer_id == new_peer_id:
            continue
        _remove_player_remote.rpc_id(peer_id, old_peer_id)
        _sync_player_state_remote.rpc_id(
            peer_id,
            new_peer_id,
            target.global_position,
            target.current_health,
            target.maximum_health,
            target.gold,
            target.items.duplicate(),
            target.talisman.duplicate(),
            target.hex_ids.duplicate()
        )

@rpc("authority", "call_remote", "reliable")
func _remove_player_remote(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        var removed: Node = _player_nodes[peer_id]
        _player_nodes.erase(peer_id)
        if is_instance_valid(removed):
            removed.queue_free()

func _on_host_disconnected() -> void:
    if _finished or NetworkManager.is_reconnecting:
        return
    _finished = true
    result_screen.show_connection_status(
        Localization.t("reconnect.disconnected_title"),
        Localization.t("reconnect.disconnected_body")
    )

func _on_reconnecting(attempt: int, max_attempts: int) -> void:
    if result_screen == null or not is_instance_valid(result_screen):
        return
    result_screen.show_connection_status(
        Localization.format("reconnect.retrying", {"attempt": attempt, "max": max_attempts}),
        Localization.t("reconnect.restoring")
    )

func _on_reconnect_failed() -> void:
    if result_screen == null or not is_instance_valid(result_screen):
        return
    result_screen.show_connection_status(
        Localization.t("reconnect.failed_title"),
        Localization.t("reconnect.failed_body")
    )

func _on_reconnect_succeeded() -> void:
    if not NetworkManager.is_network_active() or multiplayer.is_server():
        return
    _awaiting_resync_after_reconnect = true
    _finished = false
    _client_synced = false
    if result_screen != null:
        result_screen.visible = false
    _reset_client_battle_snapshot()
    _setup_objective()
    if objective_type == "kill_general" and _can_spawn_authoritative():
        _spawn_general()
    if objective_type == "capture_flag":
        _spawn_capture_flag()
    _request_battle_sync()

func _reset_client_battle_snapshot() -> void:
    var remove_queue: Array[Node] = []
    for group_name in ["players", "enemies", "coins", "item_pickups", "world_props"]:
        for node in get_tree().get_nodes_in_group(group_name):
            if node == self or not is_ancestor_of(node):
                continue
            remove_queue.append(node)
    for node in remove_queue:
        if is_instance_valid(node):
            if node.get_parent() != null:
                node.get_parent().remove_child(node)
            node.queue_free()
    _player_nodes.clear()
    player = null
    _awaiting_resync_after_reconnect = true
    _boss_node = null
    _boss_nodes.clear()
    _general_node = null
    _point_general_platform = null
    if objective_manager != null and is_instance_valid(objective_manager):
        if objective_manager.get_parent() != null:
            objective_manager.get_parent().remove_child(objective_manager)
        objective_manager.queue_free()
    objective_manager = null
    if chapter_mechanics != null and is_instance_valid(chapter_mechanics):
        chapter_mechanics.queue_free()
    chapter_mechanics = null
    if _get_hud().has_method("show_point_general"):
        _get_hud().show_point_general(null)

func spawn_coin_reward(coin_position: Vector2) -> void:
    if not _can_spawn_authoritative():
        return
    var coin_id := _next_coin_id
    _next_coin_id += 1
    _spawn_coin_node(coin_id, coin_position, 1)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_spawn_coin_remote", [coin_id, coin_position, 1])

@rpc("authority", "call_remote", "reliable")
func _spawn_coin_remote(coin_id: int, coin_position: Vector2, value: int) -> void:
    _spawn_coin_node(coin_id, coin_position, value)

func _spawn_coin_node(coin_id: int, coin_position: Vector2, value: int) -> void:
    if _find_coin(coin_id) != null:
        return
    var coin := preload("res://game/scenes/objects/coin.tscn").instantiate()
    coin.set("coin_id", coin_id)
    coin.value = value
    add_child(coin)
    coin.global_position = coin_position

func _find_coin(coin_id: int) -> Node:
    for coin in get_tree().get_nodes_in_group("coins"):
        if int(coin.coin_id) == coin_id:
            return coin
    return null

func broadcast_player_position(owner_id: int, position_value: Vector2) -> void:
    if not NetworkManager.is_network_active() or not NetworkManager.is_connection_ready():
        return
    if multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_remote_player_position", [owner_id, position_value])
    else:
        _remote_player_position.rpc_id(NetworkManager.host_peer_id(), owner_id, position_value)

@rpc("any_peer", "call_remote", "unreliable")
func _remote_player_position(owner_id: int, position_value: Vector2) -> void:
    var sender := multiplayer.get_remote_sender_id()
    if sender != owner_id and sender != NetworkManager.host_peer_id():
        return
    var player_node: Node = _player_nodes.get(owner_id, null)
    if player_node != null and is_instance_valid(player_node):
        player_node.global_position = position_value
    if multiplayer.is_server() and sender != NetworkManager.host_peer_id():
        NetworkManager.broadcast_to_ready(self, "_remote_player_position", [owner_id, position_value])

func broadcast_enemy_position(enemy_name: String, position_value: Vector2) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remote_enemy_position", [enemy_name, position_value])

@rpc("authority", "call_remote", "unreliable")
func _remote_enemy_position(enemy_name: String, position_value: Vector2) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null:
        enemy.global_position = position_value

func broadcast_enemy_health(
    enemy_name: String, current: int, maximum: int, shield: int = -1, shield_max: int = -1
) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(
        self, "_remote_enemy_health", [enemy_name, current, maximum, shield, shield_max]
    )

@rpc("authority", "call_remote", "reliable")
func _remote_enemy_health(
    enemy_name: String, current: int, maximum: int, shield: int = -1, shield_max: int = -1
) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null and enemy.has_method("apply_remote_health"):
        enemy.apply_remote_health(current, maximum, shield, shield_max)

func broadcast_enemy_death(enemy_name: String) -> void:
    if not multiplayer.is_server() or not NetworkManager.is_network_active():
        return
    NetworkManager.broadcast_to_ready(self, "_remote_enemy_death", [enemy_name])

@rpc("authority", "call_remote", "reliable")
func _remote_enemy_death(enemy_name: String) -> void:
    var enemy := get_node_or_null(NodePath(enemy_name))
    if enemy != null and enemy.has_method("apply_remote_death"):
        enemy.apply_remote_death()

@rpc("authority", "call_remote", "reliable")
func _spawn_player_remote(peer_id: int) -> void:
    if _player_nodes.has(peer_id):
        return
    _spawn_player_node(peer_id, peer_id == multiplayer.get_unique_id())
    if peer_id == multiplayer.get_unique_id():
        _client_synced = true

func _spawn_player_node(peer_id: int, local: bool) -> void:
    if _player_nodes.has(peer_id):
        return
    var index: int = _player_nodes.size() % PLAYER_SPAWN_POSITIONS.size()
    var new_player := PLAYER_SCENE.instantiate()
    new_player.name = "Player_%d" % peer_id
    add_child(new_player)
    new_player.global_position = PLAYER_SPAWN_POSITIONS[index]
    var character := CharacterDatabase.get_character(selected_character)
    if new_player.has_method("apply_character_data"):
        new_player.apply_character_data(character)
    if new_player.has_method("setup_network_owner"):
        new_player.setup_network_owner(peer_id, local)
    new_player.died.connect(_on_player_died)
    _player_nodes[peer_id] = new_player
    _attach_hero_traits(new_player)
    if local:
        player = new_player
        if RunState != null and RunState.active:
            RunState.apply_to_player(new_player)
        _bind_inventory_panel(new_player)

## Attaches the hero's passive/variant traits as a child node rather than editing
## player.gd, so the trait system stays out of another agent's write set.
func _attach_hero_traits(player_node: Node) -> void:
    if player_node == null or not is_instance_valid(player_node):
        return
    if player_node.get_node_or_null("HeroTraits") != null:
        return
    var host := HeroTraitHost.new()
    host.name = "HeroTraits"
    player_node.add_child(host)
    host.call("setup", selected_character)

func _bind_inventory_panel(player_node: Node) -> void:
    var panel := get_node_or_null("HUD/InventoryPanel")
    if panel != null and panel.has_method("set_player"):
        panel.set_player(player_node)

func _setup_objective() -> void:
    if is_boss_level or is_curse_altar:
        return
    objective_manager = OBJECTIVE_MANAGER_SCENE.instantiate()
    add_child(objective_manager)
    match objective_type:
        "capture_flag":
            objective_manager.objective_type = objective_manager.ObjectiveType.CAPTURE_FLAG
            objective_manager.capture_position = CAPTURE_FLAG_POSITION
        "kill_general":
            objective_manager.objective_type = objective_manager.ObjectiveType.KILL_GENERAL
        "defend":
            objective_manager.objective_type = objective_manager.ObjectiveType.DEFEND
            objective_manager.defend_gate_position = DEFEND_GATE_POSITION
        "escape":
            objective_manager.objective_type = objective_manager.ObjectiveType.ESCAPE
        "escort":
            objective_manager.objective_type = objective_manager.ObjectiveType.ESCORT
            objective_manager.escort_start = Vector2(420, 620)
            objective_manager.escort_end = Vector2(2460, 620)
        "burn_granary":
            objective_manager.objective_type = objective_manager.ObjectiveType.BURN_GRANARY
            objective_manager.burn_position = Vector2(1720, 600)
            objective_manager.burn_duration = 75.0
        _:
            objective_manager.objective_type = objective_manager.ObjectiveType.SURVIVE
    _apply_pacing_to_objective()
    objective_manager.objective_completed.connect(_on_objective_completed)
    objective_manager.objective_failed.connect(_on_player_died)
    _get_hud().setup_objective(objective_manager)

## Stretches time-based objective windows to the paced stage budget. Room-mode
## objectives (defend / capture / kill_general) are driven by the room count
## instead; only the linear timers need explicit scaling.
func _apply_pacing_to_objective() -> void:
    if not _pacing_active or objective_manager == null:
        return
    var target: float = LevelPacing.stage_target_seconds(
        map_layer, LevelPacing.chapter_layer_count(chapter_id)
    )
    match objective_type:
        "burn_granary":
            objective_manager.burn_duration = clampf(target * 0.6, 75.0, 300.0)
        "escort":
            var distance: float = objective_manager.escort_start.distance_to(objective_manager.escort_end)
            objective_manager.escort_move_speed = maxf(distance / maxf(target * 0.6, 60.0), 8.0)
        "defend":
            objective_manager.defend_duration = clampf(target * 0.6, 60.0, 260.0)
        "escape":
            objective_manager.escape_duration = maxf(objective_manager.escape_duration, target * 0.6)
        "survive":
            objective_manager.survive_duration = maxf(objective_manager.survive_duration, target * 0.8)

func _setup_wave_director() -> void:
    if is_curse_altar:
        return
    if not LevelWaves.has_level(level_id):
        return
    if LevelWaves.is_non_combat(level_id):
        return
    if LevelWaves.wave_count(level_id) <= 0:
        return
    if is_boss_level and not LevelWaves.has_boss_wave(level_id):
        return
    wave_director = LevelWaveDirector.new()
    wave_director.name = "WaveDirector"
    add_child(wave_director)
    var started: bool = wave_director.setup(
        level_id, objective_manager, get_node_or_null("EnemySpawner"), self,
        difficulty, cycle_count
    )
    if not started:
        wave_director.queue_free()
        wave_director = null
        return
    if _pacing_active:
        _pacing_plan = LevelPacing.build_plan(
            level_id,
            map_layer,
            LevelPacing.chapter_layer_count(chapter_id),
            _live_player_total()
        )
        var plan_waves: Array = _pacing_plan.get("waves", [])
        if not plan_waves.is_empty():
            wave_director.call("apply_wave_plan", plan_waves)
    _setup_room_manager()

## Lighting + glow. Built here rather than in each scene so all 25 levels share
## one look and one place to tune it.
func _setup_lighting() -> void:
    if lighting_pipeline != null and is_instance_valid(lighting_pipeline):
        return
    lighting_pipeline = LightingPipeline.new()
    lighting_pipeline.name = "LightingPipeline"
    add_child(lighting_pipeline)
    if player != null and is_instance_valid(player):
        lighting_pipeline.call("attach_key_light", player)

## The floor slab used to be a 60px grey strip while the collision box was a
## 1730px-deep room, so walking up/down read as sliding along a line. This
## paints the whole depth band as a lit plane, parented to Ground so it follows
## room swaps and boss arenas without extra bookkeeping.
func _setup_depth_floor() -> void:
    if depth_floor != null and is_instance_valid(depth_floor):
        return
    var ground := get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    depth_floor = DepthFloorScript.new() as Node2D
    depth_floor.name = "DepthFloor"
    ground.add_child(depth_floor)
    # 必须和 player.gd 的 depth_limit 一致，否则地面画得比能走的地方窄，
    # 玩家走出地面边缘会看起来悬空。
    var player_band := 300.0
    if player != null and is_instance_valid(player):
        player_band = float(player.get("depth_limit"))
    depth_floor.set("depth_top", -player_band)
    depth_floor.set("depth_bottom", player_band)
    depth_floor.set("y_scale", 0.82)
    _apply_depth_floor_theme()
    var legacy_visual := ground.get_node_or_null("Visual") as CanvasItem
    if legacy_visual != null:
        # The painted depth band replaces the flat strip; keeping both would
        # draw a grey bar straight through the new floor.
        legacy_visual.visible = false
    _refresh_depth_floor()

## The painted plates only cover a thin strip of dirt near the horizon, so the
## lane floor needs its own chapter-coloured grain. Same tile as the ground band
## keeps the two from looking like different materials.
func _apply_depth_floor_theme() -> void:
    if depth_floor == null or not is_instance_valid(depth_floor):
        return
    var theme: Dictionary = CHAPTER_THEMES.get(chapter_id, CHAPTER_THEMES["chapter1"])
    var dirt: Color = theme["ground"]
    # CHAPTER_THEMES ground values are tuned for a lit slab; the depth plane is
    # a shadowed plane, so lift the luminance a touch instead of going muddy.
    depth_floor.call("set_ground_tint", Color(
        minf(dirt.r * 2.2 + 0.16, 0.62),
        minf(dirt.g * 2.0 + 0.12, 0.52),
        minf(dirt.b * 1.9 + 0.08, 0.42),
        1.0
    ))
    var tile_key := _resolve_parallax_key()
    if tile_key == "":
        return
    var tile_path := "res://assets/backgrounds/layers/%s_tile.png" % tile_key
    depth_floor.call("set_floor_texture", tile_path)

## Ground is resized and moved by RoomManager on every room swap, so the floor
## band has to re-anchor to the new collision top and width.
func _refresh_depth_floor() -> void:
    if depth_floor == null or not is_instance_valid(depth_floor):
        return
    var ground := get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    var shape_node := ground.get_node_or_null("CollisionShape2D") as CollisionShape2D
    if shape_node == null or not (shape_node.shape is RectangleShape2D):
        return
    var shape := shape_node.shape as RectangleShape2D
    if not is_equal_approx(float(depth_floor.get("width")), shape.size.x):
        depth_floor.set("width", shape.size.x)
        depth_floor.call("rebuild")
    depth_floor.position = Vector2(0.0, -shape.size.y * 0.5)

## DepthFloor 只解决「地面看起来有纵深」，但玩家上下走位还需要参照物才知道
## 自己站在哪一层。DepthDressing 把营帐/木栅/旗帜按不同纵深摆进房间，z_index
## 跟随纵深，于是走到道具后面会被遮住，纵深关系才成立。
func _setup_depth_dressing() -> void:
    if depth_dressing != null and is_instance_valid(depth_dressing):
        return
    depth_dressing = DepthDressingScript.new() as Node2D
    depth_dressing.name = "DepthDressing"
    add_child(depth_dressing)
    _refresh_depth_dressing()

func _refresh_depth_dressing() -> void:
    if depth_dressing == null or not is_instance_valid(depth_dressing):
        return
    var left := 200.0
    var width := 1400.0
    var origin_y := 0.0
    if room_manager != null and is_instance_valid(room_manager):
        var bounds: Vector2 = room_manager.call("current_bounds")
        left = bounds.x
        width = bounds.y - bounds.x
        origin_y = float(room_manager.call("current_room_y"))
    depth_dressing.call(
        "rebuild",
        left,
        width,
        origin_y + 670.0,
        run_seed + cycle_count * 104729 + hash(level_id)
    )

## Props that stand on the walk line block the player's key light, so they get a
## matching occluder. Sizes are per-type because a chest is knee-high while a
## furnace is taller than the hero.
const PROP_OCCLUDER_SIZES := {
    "chest": Vector2(56.0, 40.0),
    "shrine": Vector2(64.0, 96.0),
    "blood_altar": Vector2(88.0, 64.0),
    "war_drum": Vector2(64.0, 64.0),
    "furnace": Vector2(72.0, 112.0),
    "gambling": Vector2(72.0, 72.0),
    "shop": Vector2(120.0, 104.0),
}

func _add_prop_occluder(prop: Node, prop_type: String) -> void:
    if prop == null or not is_instance_valid(prop) or not (prop is Node2D):
        return
    var size: Vector2 = PROP_OCCLUDER_SIZES.get(prop_type, Vector2.ZERO)
    if size == Vector2.ZERO:
        return
    var occluder := LightOccluders.rect(size, Vector2(0.0, -size.y * 0.5))
    LightOccluders.attach(prop as Node2D, occluder, "PropOccluder")

func _setup_room_manager() -> void:
    if wave_director == null:
        return
    if is_boss_level:
        return
    var wave_total: int = wave_director.call("total_waves")
    if wave_total <= 1:
        return
    # Escort carts and granaries are authored against one continuous stretch of
    # ground; rebasing their paths per room is not implemented yet. Keeping
    # these two level types on the linear wave flow avoids stranding the
    # objective actor in a room the player has already left.
    if objective_type in ["escort", "burn_granary"]:
        return
    var has_boss: bool = bool(LevelWaves.has_boss_wave(level_id))
    var graph_seed: int = run_seed + cycle_count * 104729 + hash(level_id)
    var graph: Dictionary = RoomGraph.build(wave_total, has_boss, graph_seed)
    room_manager = RoomManager.new()
    room_manager.name = "RoomManager"
    add_child(room_manager)
    if objective_manager != null and is_instance_valid(objective_manager):
        objective_manager.rooms_mode = true
        objective_manager.rooms_finale = false
    # Room-driven mode: the manager decides which authored wave plays next, so
    # the map can branch instead of marching through waves 0,1,2,...
    wave_director.call("set_manual_mode", true)
    room_manager.setup(self, graph)
    room_manager.connect_director(wave_director)
    if room_manager.has_signal("room_cleared"):
        room_manager.room_cleared.connect(_on_room_cleared)
    if room_manager.has_signal("room_started"):
        room_manager.room_started.connect(_on_room_started)
    _start_current_room_wave()

## Spawn the quartermaster only once the room is cleared, so walking into a
## live fight never gets interrupted by a shop panel. Other props keep the
## level-start layout so their placement and rewards stay stable.
func _on_room_cleared(_index: int, _total: int) -> void:
    if not _can_spawn_authoritative() or _shop_spawned:
        return
    _shop_spawned = true
    var props := get_tree().get_nodes_in_group("world_props")
    var has_shop := false
    for prop in props:
        if is_instance_valid(prop) and str(prop.get_meta("prop_type", "")) == "shop":
            has_shop = true
            break
    if has_shop:
        return
    var prop := PropDirector.instantiate_prop("shop")
    if prop == null:
        return
    var prop_id := _next_prop_id
    _next_prop_id += 1
    prop.name = "Prop_%d" % prop_id
    prop.add_to_group("world_props")
    prop.set_meta("prop_type", "shop")
    add_child(prop)
    var bounds: Vector2 = room_manager.call("current_bounds")
    var origin_y := float(room_manager.call("current_room_y"))
    prop.global_position = Vector2(
        bounds.x + RoomManager.ROOM_WIDTH * 0.72,
        RoomManager.FLOOR_TOP - 30.0 + origin_y
    )
    _add_prop_occluder(prop, "shop")
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_prop_remote", [
            "shop", prop_id, prop.global_position, ""
        ])
    room_manager.call("_place_world_props")

func _start_current_room_wave() -> void:
    # RoomManager resizes Ground during setup(), before room_started is wired
    # up, so the first room also needs an explicit re-anchor.
    _refresh_depth_floor()
    _refresh_depth_dressing()
    if room_manager == null or wave_director == null:
        return
    var node: Dictionary = room_manager.call("current_node")
    if node.is_empty():
        return
    if room_manager.has_method("begin_current_room"):
        room_manager.call("begin_current_room")
    if not RoomGraph.has_combat(node):
        return
    wave_director.call("start_wave", int(node.get("wave", 0)))

func _on_room_started(_index: int, _total: int) -> void:
    _refresh_depth_floor()
    _refresh_depth_dressing()
    _retarget_objective_actors()
    if objective_manager != null and is_instance_valid(objective_manager):
        objective_manager.rooms_finale = bool(room_manager.call("is_last_room"))
    # A shop left over from the previous cleared room belongs to that room's
    # floor band. Move it with the world props so it is reachable in the new room.
    if _shop_spawned:
        room_manager.call("_place_world_props")
    _start_current_room_wave()

## Room mode moves the world 2000px per layer. Objective actors spawned at
## fixed level coordinates (the 斩将 general, the capture flag, the defend gate,
## the escape gate) would otherwise be left behind or fall through the shifted
## floor, which soft-locks the level. Keep them in the room the player is in.
func _retarget_objective_actors() -> void:
    if room_manager == null or not is_instance_valid(room_manager):
        return
    var bounds: Vector2 = room_manager.call("current_bounds")
    var floor_y := float(room_manager.call("current_room_y")) + RoomManager.FLOOR_TOP
    var center_x := bounds.x + RoomManager.ROOM_WIDTH * 0.55
    if objective_type == "kill_general" and _general_node != null and is_instance_valid(_general_node):
        _general_node.global_position = Vector2(center_x, floor_y - 60.0)
    elif objective_type == "capture_flag":
        var flag_pos := Vector2(center_x, floor_y - 20.0)
        if _capture_flag != null and is_instance_valid(_capture_flag):
            _capture_flag.global_position = flag_pos
        if objective_manager != null and is_instance_valid(objective_manager):
            objective_manager.capture_position = flag_pos
    elif objective_type == "defend":
        var gate_pos := Vector2(bounds.x + RoomManager.ROOM_WIDTH * 0.45, floor_y - 40.0)
        if _defend_gate != null and is_instance_valid(_defend_gate):
            _defend_gate.global_position = gate_pos
        if objective_manager != null and is_instance_valid(objective_manager):
            objective_manager.defend_gate_position = gate_pos
    elif objective_type == "escape":
        if _escape_exit != null and is_instance_valid(_escape_exit):
            _escape_exit.global_position = Vector2(bounds.x + RoomManager.ROOM_WIDTH * 0.75, floor_y - 20.0)

## Guards the finale finish: an open objective (斩将 target alive, flag not
## captured, cart not delivered, granary not burnt) must not be skipped.
func can_complete_level() -> bool:
    if objective_type == "kill_general":
        return not _general_alive
    if objective_type in ["capture_flag", "defend", "escape", "escort", "burn_granary"]:
        return objective_manager != null and is_instance_valid(objective_manager) \
            and bool(objective_manager.call("is_completed"))
    return true

func _setup_chapter_mechanics() -> void:
    var mechanic_ids: Array = ChapterMechanics.get_mechanic_ids(chapter_id, level_id)
    if mechanic_ids.is_empty():
        return
    chapter_mechanics = ChapterMechanics.new()
    chapter_mechanics.name = "ChapterMechanics"
    add_child(chapter_mechanics)
    chapter_mechanics.setup(chapter_id, level_id, objective_manager, run_seed + cycle_count * 104729)
    if chapter_mechanics.has_mechanic("night"):
        var night: Node = chapter_mechanics.get_mechanic("night")
        if night != null:
            # Keep the raid readable: a 360px spotlight hides the whole screen
            # and the wall/ground geometry, which reads as a blackout bug.
            night.set("vision_radius", 1400.0)
            night.set("enemy_fade_radius", 400.0)
            night.set("darkness_color", Color(0.015, 0.025, 0.055, 0.42))
            if player != null and is_instance_valid(player):
                night.set_vision_target(player)

func get_wind_offset(delta: float) -> Vector2:
    if chapter_mechanics == null or not is_instance_valid(chapter_mechanics):
        return Vector2.ZERO
    return chapter_mechanics.get_wind_offset(delta)

func _generate_props() -> void:
    var total_budget := 18.0 + float(difficulty) * 3.0
    var layout := PropDirector.generate_layout(total_budget, _run_rng.randi())
    for entry in layout:
        var prop_type: String = str(entry.get("type", ""))
        if prop_type == "shop" and room_manager != null and is_instance_valid(room_manager):
            _shop_spawned = true
            continue
        var blessing_id := ""
        var prop := PropDirector.instantiate_prop(prop_type)
        if prop == null:
            continue
        var prop_id := _next_prop_id
        _next_prop_id += 1
        prop.name = "Prop_%d" % prop_id
        prop.add_to_group("world_props")
        prop.set_meta("prop_type", prop_type)
        add_child(prop)
        prop.global_position = Vector2(
            float(entry["position_x"]) * 3200.0,
            610.0 + float(entry["position_y"]) * 40.0
        )
        if prop_type == "shrine" and prop.has_method("setup_blessing"):
            var blessing_roll := _run_rng.randi() % 3
            blessing_id = "power" if blessing_roll == 0 else ("guard" if blessing_roll == 1 else "haste")
            prop.blessing_id = blessing_id
            prop.setup_blessing(blessing_id)
        _add_prop_occluder(prop, prop_type)
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_spawn_prop_remote", [
                prop_type,
                prop_id,
                prop.global_position,
                blessing_id
            ])
    if room_manager != null and is_instance_valid(room_manager):
        room_manager.call("_place_world_props")

@rpc("authority", "call_remote", "reliable")
func _spawn_prop_remote(prop_type: String, prop_id: int, prop_position: Vector2, blessing_id: String) -> void:
    if has_node("Prop_%d" % prop_id):
        return
    var prop := PropDirector.instantiate_prop(prop_type)
    if prop == null:
        return
    prop.name = "Prop_%d" % prop_id
    prop.add_to_group("world_props")
    prop.set_meta("prop_type", prop_type)
    add_child(prop)
    prop.global_position = prop_position
    if prop_type == "shrine" and prop.has_method("setup_blessing"):
        prop.blessing_id = blessing_id
        prop.setup_blessing(blessing_id)

@rpc("authority", "call_remote", "reliable")
func _sync_prop_state_remote(prop_id: int, used: bool, label_text: String) -> void:
    var prop := get_node_or_null("Prop_%d" % prop_id)
    if prop == null:
        return
    if "_used" in prop:
        prop.set("_used", used)
    if "_opened" in prop:
        prop.set("_opened", used)
    if used:
        var visual := prop.get_node_or_null("Visual")
        if visual is CanvasItem:
            visual.visible = false if prop.get_meta("prop_type", "") == "chest" else true
            if visual is CanvasItem and prop.get_meta("prop_type", "") != "chest":
                visual.modulate = Color(0.45, 0.45, 0.45)
    var label := prop.get_node_or_null("Label")
    if label is Label and label_text != "":
        label.text = label_text

@rpc("authority", "call_remote", "reliable")
func _spawn_pickup_remote(pickup_id: int, pickup_position: Vector2, item: Dictionary) -> void:
    if BattleAuthority.find_pickup_by_id(pickup_id) != null:
        return
    var pickup := preload("res://game/scenes/objects/item_pickup.tscn").instantiate()
    pickup.pickup_id = pickup_id
    pickup.item = item
    add_child(pickup)
    pickup.global_position = pickup_position

@rpc("authority", "call_remote", "reliable")
func _sync_player_state_remote(
    peer_id: int,
    state_position: Vector2,
    health: int,
    max_health: int,
    gold_value: int,
    item_ids: Array,
    talisman_item: Dictionary,
    hex_ids_snapshot: Array = []
) -> void:
    var target: Node = _player_nodes.get(peer_id, null)
    if target == null or not is_instance_valid(target):
        return
    target.global_position = state_position
    if target.has_method("sync_item_snapshot"):
        target.sync_item_snapshot(item_ids, talisman_item)
    if target.has_method("sync_hex_snapshot"):
        target.sync_hex_snapshot(hex_ids_snapshot)
    target.maximum_health = max_health
    target.current_health = health
    target.gold = gold_value
    if target.has_method("receive_authority_player_health"):
        target.receive_authority_player_health(health, max_health)
    if target.has_signal("gold_changed"):
        target.gold_changed.emit(gold_value)

func _setup_curse_altar() -> void:
    _curse_altar = CURSE_ALTAR_SCENE.instantiate()
    add_child(_curse_altar)
    _curse_altar.curse_chosen.connect(_on_curse_chosen)
    if _can_spawn_authoritative():
        _curse_options = _curse_altar.generate_options()
        _curse_altar.setup_options(_curse_options)
    else:
        _curse_altar.set_waiting()
        _request_altar_options()

func _request_altar_options() -> void:
    await get_tree().create_timer(0.5).timeout
    var attempts: int = 0
    while _curse_options.is_empty() and attempts < 10 and NetworkManager.is_network_active():
        if multiplayer.get_unique_id() == NetworkManager.host_peer_id():
            await get_tree().create_timer(0.75).timeout
            attempts += 1
            continue
        _client_altar_ready.rpc_id(NetworkManager.host_peer_id())
        await get_tree().create_timer(0.75).timeout
        attempts += 1

@rpc("any_peer", "call_remote", "reliable")
func _client_altar_ready() -> void:
    if not multiplayer.is_server() or _curse_options.is_empty():
        return
    _sync_altar_options.rpc_id(multiplayer.get_remote_sender_id(), _curse_options)

@rpc("authority", "call_remote", "reliable")
func _sync_altar_options(options: Array) -> void:
    _curse_options = options.duplicate()
    if _curse_altar != null and is_instance_valid(_curse_altar):
        _curse_altar.setup_options(_curse_options)

func _on_curse_chosen(item: Dictionary) -> void:
    if _finished or _curse_pending:
        return
    if _can_spawn_authoritative():
        _apply_curse_choice(item)
        return
    _curse_pending = true
    _server_curse_choice.rpc_id(NetworkManager.host_peer_id(), item)

@rpc("any_peer", "call_remote", "reliable")
func _server_curse_choice(item: Dictionary) -> void:
    if not multiplayer.is_server() or _finished:
        return
    _apply_curse_choice(item)

func _apply_curse_choice(item: Dictionary) -> void:
    if _finished:
        return
    _finished = true
    var players := get_tree().get_nodes_in_group("players")
    for player_node in players:
        if player_node.has_method("apply_item"):
            player_node.apply_item(item)
    var reward_chest := CHEST_SCENE.instantiate()
    reward_chest.name = "CurseRewardChest"
    reward_chest.item_count = 2
    add_child(reward_chest)
    var reward_position := Vector2(720, 620)
    if player != null and is_instance_valid(player):
        reward_position = player.global_position + Vector2(120.0, 0.0)
    reward_chest.global_position = reward_position
    if Progression != null and (not NetworkManager.is_network_active() or multiplayer.is_server()):
        Progression.advance_chapter_layer(chapter_id, map_layer)
        Progression.unlock_challenge("curse_accepted")
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, map_layer + 1)
    var detail: String = _get_hud().get_result_summary() + Localization.format(
        "result.suffix_curse", {"name": item["name"]}
    )
    result_screen.show_result(true, detail)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_curse_result", [item["name"], reward_position])
    _return_to_campaign_map_after_altar()

func _return_to_campaign_map_after_altar() -> void:
    await get_tree().create_timer(8.0).timeout
    if not is_inside_tree():
        return
    var map_path := return_map_path
    if map_path == "":
        return
    if NetworkManager.is_network_active():
        if multiplayer.is_server():
            NetworkManager.request_return_to_map()
    else:
        get_tree().change_scene_to_file(map_path)

@rpc("authority", "call_remote", "reliable")
func _client_curse_result(item_name: String, reward_position: Vector2) -> void:
    if _finished:
        return
    _finished = true
    if _curse_altar != null and is_instance_valid(_curse_altar):
        _curse_altar.disable_choices()
    var reward_chest := CHEST_SCENE.instantiate()
    reward_chest.name = "CurseRewardChest"
    reward_chest.item_count = 2
    add_child(reward_chest)
    reward_chest.global_position = reward_position
    result_screen.show_result(true, _get_hud().get_result_summary() + Localization.format(
        "result.suffix_curse", {"name": item_name}
    ))

func _spawn_boss() -> void:
    if _boss_node != null and is_instance_valid(_boss_node):
        return
    var boss_ids := BossDatabase.get_bosses_for_chapter(chapter_id)
    _boss_nodes.clear()
    if not boss_ids.is_empty():
        _setup_boss_arena(str(boss_ids[0]))
        AudioDirector.play_boss_music(chapter_id, str(boss_ids[0]))
    var spawn_origin := Vector2(1440, 520)
    # Squad size is read once per spawn so every boss in a multi-boss wave
    # (颜良文丑 / 孟获祝融) shares the same tuning.
    var squad_total := _live_player_total()
    for index in boss_ids.size():
        var boss := BOSS_SCENE.instantiate()
        var boss_id: String = boss_ids[index]
        if boss.has_method("configure"):
            boss.configure(boss_id)
        if boss.has_method("apply_run_difficulty"):
            boss.apply_run_difficulty(difficulty)
        if boss.has_method("apply_squad_size"):
            boss.apply_squad_size(squad_total)
        add_child(boss)
        boss.global_position = spawn_origin + Vector2(index * 170.0, 0.0)
        if boss.has_method("apply_cycle_scale"):
            boss.apply_cycle_scale(cycle_count)
        boss.boss_defeated.connect(_on_boss_defeated)
        _boss_nodes.append(boss)
        if index == 0:
            _get_hud().show_dialogue_once("boss_%s" % boss_id, true)
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_spawn_boss_remote", [
                boss.global_position,
                boss.maximum_health,
                boss.current_health,
                boss.attack_damage,
                cycle_count,
                boss_id
            ])
    if _boss_nodes.is_empty():
        return
    _boss_node = _boss_nodes[0]
    _light_boss_arena()
    _get_hud().show_boss_bar(_boss_node)
    AudioDirector.play("boss_roar", -5.0)

func _setup_boss_arena(primary_boss_id: String = "") -> void:
    if boss_arena != null and is_instance_valid(boss_arena):
        return
    var resolved_boss_id := primary_boss_id
    if resolved_boss_id == "":
        var boss_ids := BossDatabase.get_bosses_for_chapter(chapter_id)
        if not boss_ids.is_empty():
            resolved_boss_id = boss_ids[0]
    boss_arena = BossArena.new()
    boss_arena.name = "BossArena"
    boss_arena.setup(
        resolved_boss_id, chapter_id, run_seed + cycle_count * 104729 + 37
    )
    add_child(boss_arena)

## Night maps (官渡) use a vision mask that would swallow the boss arena.
## Boss fights are lit by braziers, so widen the mask to cover the whole field.
func _light_boss_arena() -> void:
    if chapter_mechanics == null:
        return
    if not chapter_mechanics.has_mechanic("night"):
        return
    var night: Node = chapter_mechanics.get_mechanic("night")
    if night == null:
        return
    night.set("vision_radius", 1400.0)
    night.set("enemy_fade_radius", 400.0)
    night.set("darkness_color", Color(0.015, 0.025, 0.055, 0.42))

func _setup_point_general_platform() -> void:
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        return
    _point_general_platform = POINT_GENERAL_PLATFORM_SCENE.instantiate()
    add_child(_point_general_platform)
    # The Ring is a 110px-radius disc centred on the node. At y=620 the lower
    # half sat below the 670 walk line and vanished into the ground plate, so
    # the charge zone looked like a missing circle. Lift it so the bottom edge
    # rests on the floor while the drum stays within the 110px interact radius.
    _point_general_platform.global_position = Vector2(1100, 560)
    _point_general_platform.charge_completed.connect(_on_point_general_completed)
    _get_hud().show_point_general(_point_general_platform)

func _on_point_general_completed() -> void:
    if _finished:
        return
    if _can_spawn_authoritative():
        _spawn_boss()

@rpc("authority", "call_remote", "reliable")
func _spawn_point_general_remote(
    spawn_position: Vector2, progress_value: float, completed: bool
) -> void:
    if _point_general_platform != null and is_instance_valid(_point_general_platform):
        return
    _point_general_platform = POINT_GENERAL_PLATFORM_SCENE.instantiate()
    _point_general_platform.progress = progress_value
    _point_general_platform.is_completed = completed
    _point_general_platform.is_active = progress_value > 0.0 and not completed
    add_child(_point_general_platform)
    _point_general_platform.global_position = spawn_position
    _point_general_platform.charge_completed.connect(_on_point_general_completed)
    _get_hud().show_point_general(_point_general_platform)

@rpc("authority", "call_remote", "reliable")
func _spawn_boss_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    cycle: int = 0,
    boss_id: String = "zhangjiao"
) -> void:
    var duplicate := false
    for existing in _boss_nodes:
        if is_instance_valid(existing) and str(existing.boss_id) == boss_id:
            duplicate = true
            break
    if duplicate:
        return
    var boss := BOSS_SCENE.instantiate()
    if boss.has_method("configure"):
        boss.configure(boss_id)
    add_child(boss)
    boss.global_position = spawn_position
    boss.maximum_health = max_health
    boss.current_health = current_health_value
    boss.attack_damage = damage
    boss.boss_defeated.connect(_on_boss_defeated)
    _boss_nodes.append(boss)
    _setup_boss_arena(boss_id)
    AudioDirector.play_boss_music(chapter_id, boss_id)
    if _boss_node == null or not is_instance_valid(_boss_node):
        _boss_node = boss
        _get_hud().show_boss_bar(boss)
        _get_hud().show_dialogue_once("boss_%s" % boss_id, true)

func _spawn_general() -> void:
    _general_alive = true
    var general := GENERAL_SCENE.instantiate()
    add_child(general)
    general.global_position = Vector2(1200, 520)
    if general.has_method("apply_cycle_scale"):
        general.apply_cycle_scale(cycle_count)
    general.died.connect(_on_general_defeated)
    _general_node = general

@rpc("authority", "call_remote", "reliable")
func _spawn_general_remote(
    spawn_position: Vector2,
    max_health: int,
    current_health_value: int,
    damage: int,
    cycle: int = 0
) -> void:
    if _general_node != null and is_instance_valid(_general_node):
        return
    _general_alive = true
    var general := GENERAL_SCENE.instantiate()
    add_child(general)
    general.global_position = spawn_position
    general.maximum_health = max_health
    general.current_health = current_health_value
    general.attack_damage = damage
    _general_node = general

func _spawn_capture_flag() -> void:
    if _capture_flag != null and is_instance_valid(_capture_flag):
        return
    _capture_flag = CAPTURE_FLAG_SCENE.instantiate()
    add_child(_capture_flag)
    _capture_flag.global_position = CAPTURE_FLAG_POSITION

func _spawn_escape_exit() -> void:
    if _escape_exit != null and is_instance_valid(_escape_exit):
        return
    var exit_node := Node2D.new()
    exit_node.name = "EscapeExit"
    var ring := Polygon2D.new()
    ring.color = Color(0.83, 0.63, 0.09, 0.35)
    var points := PackedVector2Array()
    for index in 12:
        var angle := TAU * float(index) / 12.0
        points.append(Vector2(cos(angle), sin(angle)) * 110.0)
    ring.polygon = points
    exit_node.add_child(ring)
    var pole := Polygon2D.new()
    pole.color = Color(0.24, 0.24, 0.24)
    pole.polygon = PackedVector2Array([
        Vector2(-5, -150), Vector2(5, -150), Vector2(5, 10), Vector2(-5, 10)
    ])
    exit_node.add_child(pole)
    var banner := Polygon2D.new()
    banner.color = Color(0.24, 0.55, 0.32)
    banner.polygon = PackedVector2Array([
        Vector2(5, -144), Vector2(110, -126), Vector2(78, -96), Vector2(110, -66), Vector2(5, -80)
    ])
    exit_node.add_child(banner)
    var label := Label.new()
    label.text = Localization.t("world.escape_exit")
    label.position = Vector2(-90, -196)
    label.size = Vector2(180, 32)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_constant_override("outline_size", 4)
    label.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.1))
    exit_node.add_child(label)
    add_child(exit_node)
    exit_node.global_position = ESCAPE_EXIT_POSITION
    _escape_exit = exit_node

func _spawn_defend_gate() -> void:
    if _defend_gate != null and is_instance_valid(_defend_gate):
        return
    var gate := StaticBody2D.new()
    gate.name = "DefendGate"
    gate.collision_layer = 1
    gate.collision_mask = 0
    var wall := Polygon2D.new()
    wall.color = Color(0.36, 0.3, 0.24)
    wall.polygon = PackedVector2Array([
        Vector2(-70, -220), Vector2(70, -220), Vector2(70, 0), Vector2(-70, 0)
    ])
    gate.add_child(wall)
    var collision := CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = Vector2(140, 220)
    collision.shape = rect
    collision.position = Vector2(0, -110)
    gate.add_child(collision)
    var label := Label.new()
    label.text = Localization.t("world.castle_gate")
    label.position = Vector2(-80, -262)
    label.size = Vector2(160, 30)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_constant_override("outline_size", 4)
    label.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.1))
    gate.add_child(label)
    add_child(gate)
    gate.global_position = DEFEND_GATE_POSITION
    _defend_gate = gate

func _on_general_defeated() -> void:
    _general_alive = false
    if _finished or objective_type != "kill_general":
        return
    if objective_manager != null:
        objective_manager.complete()
    else:
        _on_objective_completed()

func _on_boss_defeated() -> void:
    var survivor: Node = null
    for boss_entry in _boss_nodes:
        if is_instance_valid(boss_entry) and boss_entry.current_health > 0:
            survivor = boss_entry
            break
    if survivor != null:
        if _boss_node != survivor:
            _boss_node = survivor
            _get_hud().show_boss_bar(survivor)
        return
    if _finished:
        return
    _finished = true
    if boss_arena != null and is_instance_valid(boss_arena):
        boss_arena.stop_arena()
    if Progression != null and (not NetworkManager.is_network_active() or multiplayer.is_server()):
        if RunState != null:
            RunState.bank_from_player(player)
        Progression.unlock_next_difficulty()
        var next_chapter := Progression.get_next_chapter_id(chapter_id)
        if next_chapter != "":
            Progression.unlock_chapter(next_chapter)
        Progression.unlock_hidden_chapters_if_eligible()
        Progression.total_kills += _get_hud().kill_count
        Progression.total_gold += _get_hud().player_gold
        Progression.record_boss_clear(chapter_id, cycle_count, _get_hud().kill_count)
        _settle_soul_for_run()
        if map_layer >= 0:
            Progression.chapter_layer_progress.erase(chapter_id)
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, 0)
    var summary: String = _get_hud().get_result_summary() + _duration_suffix()
    var reward_key := "boss:%s:%d:%d" % [chapter_id, cycle_count, run_seed]
    if _hex_ui_enabled() and RunState != null and not RunState.hex_offer_keys.has(reward_key):
        _pending_result_after_hex = true
        _pending_result_victory = true
        _pending_result_detail = summary
        _begin_hex_offer(reward_key, true)
        if NetworkManager.is_network_active() and multiplayer.is_server():
            for peer_id in NetworkManager.connected_players:
                if peer_id == multiplayer.get_unique_id():
                    continue
                _client_boss_reward_offer.rpc_id(peer_id, reward_key, summary)
        return
    _show_final_result(true, summary)

@rpc("authority", "call_remote", "reliable")
func _client_boss_reward_offer(reward_key: String, summary: String) -> void:
    if not _hex_ui_enabled() or RunState == null:
        return
    _pending_result_after_hex = true
    _pending_result_victory = true
    _pending_result_detail = summary
    _begin_hex_offer(reward_key, true)

## Shows the result screen once and (on the host) tells clients to do the same.
## Kept separate from the boss/objective handlers because the boss victory path
## waits for the boss-trophy hex pick before calling it.
func _show_final_result(victory: bool, detail: String) -> void:
    _result_shown = true
    if result_screen != null and is_instance_valid(result_screen):
        result_screen.show_result(victory, detail)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_show_result", [victory, detail])

## How many heroes are actually in this battle. Used by the boss squad scaling
## so a 4-person room fights a boss sized for 4 people. Falls back to 1 when the
## group has not populated yet (offline boot, early headless tests).
func _live_player_total() -> int:
    var total := get_tree().get_nodes_in_group("players").size()
    if total <= 0:
        total = _player_nodes.size()
    return maxi(total, 1)

@rpc("authority", "call_remote", "reliable")
func _client_show_result(victory: bool, detail: String) -> void:
    if _finished and _result_shown:
        return
    _finished = true
    _result_shown = true
    var full_detail := detail
    if not full_detail.contains("用时") and not full_detail.contains("Time "):
        full_detail += _duration_suffix()
    if result_screen != null and is_instance_valid(result_screen):
        result_screen.show_result(victory, full_detail)

func _on_player_died() -> void:
    if _finished:
        return
    _finished = true
    if RunState != null:
        RunState.end_run()
    _settle_soul_for_run(false)
    _show_final_result(false, _get_hud().get_result_summary() + _duration_suffix())


## 一局结束（胜或败）都把战绩折算成魂火。失败也有收益，
## 否则新手连输两把就不想再开，肉鸽的"下一局更强"循环会断掉。
func _settle_soul_for_run(victory: bool = true) -> void:
    if MetaProgression == null:
        return
    if NetworkManager.is_network_active() and not multiplayer.is_server():
        return
    var kills: int = _get_hud().kill_count
    var chapters_cleared := 1 if victory else 0
    var bosses_killed := 1 if victory and chapter_id != "" else 0
    MetaProgression.settle_run(kills, chapters_cleared, bosses_killed)

func _on_objective_completed() -> void:
    if _finished:
        return
    _finished = true
    if RunState != null:
        RunState.bank_from_player(player)
    if Progression != null and (not NetworkManager.is_network_active() or multiplayer.is_server()):
        Progression.advance_chapter_layer(chapter_id, map_layer)
        Progression.save_progress()
        NetworkManager.sync_chapter_progress(chapter_id, map_layer + 1)
    var objective_suffix := Localization.t("result.suffix_objective")
    _show_final_result(true, _get_hud().get_result_summary() + objective_suffix + _duration_suffix())

## ------------------------------------------------------------ hex augments

func _hex_ui_enabled() -> bool:
    return force_hex_choice_for_test or DisplayServer.get_name() != "headless"

## Stage-start pick: every combat stage opens with a three-card hex choice.
## A chapter has 3-4 layers, so this plus the boss-trophy pick yields the
## 3-4 picks per run promised by the design.
func _open_stage_hex_offer() -> void:
    if not _hex_ui_enabled() or is_curse_altar or _is_non_battle_level():
        return
    if RunState == null:
        return
    var key := "stage:%s:%d:%d" % [level_id, map_layer, cycle_count]
    if RunState.hex_offer_keys.has(key):
        return
    _begin_hex_offer(key, false)

func _hex_offer_seed(key: String, owner_id: int) -> int:
    return absi(hash("%d|%s|%d|%s" % [run_seed, key, owner_id, GameState.selected_character]))

func _begin_hex_offer(key: String, is_boss_reward: bool) -> void:
    if RunState == null:
        _resume_after_hex_choice()
        return
    if not RunState.hex_offer_keys.has(key):
        RunState.hex_offer_keys.append(key)
    var owner_id := 1
    if player != null and is_instance_valid(player):
        owner_id = int(player.network_owner_id)
    var exclude: Array = RunState.hex_ids.duplicate()
    _hex_offer = HexDatabase.roll_offers(_hex_offer_seed(key, owner_id), 3, exclude)
    _hex_offer_key = key
    if _hex_offer.is_empty():
        _resume_after_hex_choice()
        if _pending_result_after_hex and not _result_shown:
            _pending_result_after_hex = false
            _show_final_result(_pending_result_victory, _pending_result_detail)
        return
    _hex_choice_pending = true
    _hex_offer_token += 1
    var token := _hex_offer_token
    if _hex_panel == null or not is_instance_valid(_hex_panel):
        _hex_panel = HexChoicePanel.new()
        _hex_panel.name = "HexChoicePanel"
        add_child(_hex_panel)
        _hex_panel.hex_chosen.connect(_on_hex_chosen)
    var subtitle := Localization.format(
        "hex.boss_subtitle" if is_boss_reward else "hex.stage_subtitle",
        {"n": RunState.hex_choices_made + 1}
    )
    _hex_panel.call("open", _hex_offer, subtitle)
    if _can_spawn_authoritative() and wave_director != null and is_instance_valid(wave_director):
        wave_director.set_physics_process(false)
    if player != null and is_instance_valid(player):
        player.set_physics_process(false)
    _auto_pick_hex_after(token, 30.0)

## Never let a disconnected/away player freeze the host's wave director.
func _auto_pick_hex_after(token: int, seconds: float) -> void:
    await get_tree().create_timer(seconds, true, false, true).timeout
    if not is_inside_tree() or token != _hex_offer_token or not _hex_choice_pending:
        return
    var fallback := ""
    if not _hex_offer.is_empty():
        fallback = str(_hex_offer[0].get("id", ""))
    _on_hex_chosen(fallback)

func _on_hex_chosen(hex_id: String) -> void:
    if not _hex_choice_pending:
        return
    _hex_choice_pending = false
    _hex_offer_token += 1
    if hex_id == "":
        _resume_after_hex_choice()
        return
    if player != null and is_instance_valid(player) and player.has_method("apply_hex"):
        player.apply_hex(hex_id)
    if RunState != null:
        RunState.hex_choices_made += 1
        if not RunState.hex_ids.has(hex_id):
            RunState.hex_ids.append(hex_id)
    var hex_entry := HexDatabase.get_hex(hex_id)
    if not hex_entry.is_empty() and _get_hud() != null and _get_hud().has_method("show_subtitle"):
        _get_hud().show_subtitle(
            Localization.format("hud.subtitle_hex", {"name": HexDatabase.display_name(hex_entry)}),
            3.0
        )
    _resume_after_hex_choice()
    if _pending_result_after_hex and not _result_shown:
        _pending_result_after_hex = false
        _show_final_result(_pending_result_victory, _pending_result_detail)
    _pending_result_after_hex = false

func _resume_after_hex_choice() -> void:
    if player != null and is_instance_valid(player):
        player.set_physics_process(true)
    if _can_spawn_authoritative() and wave_director != null and is_instance_valid(wave_director) and not _finished:
        wave_director.set_physics_process(true)

## Host-side hook used by HexRuntime for "召唤援军"; clients get a visual copy.
func spawn_hex_ally(
    owner_id: int, ally_position: Vector2, serial: int, damage: int, lifetime: float
) -> void:
    if not _can_spawn_authoritative():
        return
    _spawn_hex_ally_local(owner_id, ally_position, serial, damage, lifetime)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(
            self, "_spawn_hex_ally_remote", [owner_id, ally_position, serial, damage, lifetime]
        )

@rpc("authority", "call_remote", "reliable")
func _spawn_hex_ally_remote(
    owner_id: int, ally_position: Vector2, serial: int, damage: int, lifetime: float
) -> void:
    _spawn_hex_ally_local(owner_id, ally_position, serial, damage, lifetime)

func _spawn_hex_ally_local(
    owner_id: int, ally_position: Vector2, serial: int, damage: int, lifetime: float
) -> void:
    _hex_ally_serial += 1
    var ally := HexAllyScript.new()
    ally.name = "HexAlly_%d_%d_%d" % [owner_id, serial, _hex_ally_serial]
    var owner_node: Node = _player_nodes.get(owner_id, null)
    ally.setup(owner_node, owner_id, lifetime, damage)
    add_child(ally)
    ally.global_position = ally_position

func get_elapsed_seconds() -> float:
    return maxf(float(Time.get_ticks_msec() - _level_started_msec) / 1000.0, 0.0)

func _duration_suffix() -> String:
    return Localization.format("result.suffix_duration", {
        "time": _format_duration(get_elapsed_seconds())
    })

static func _format_duration(seconds: float) -> String:
    var total := maxi(int(round(seconds)), 0)
    return "%d:%02d" % [total / 60, total % 60]

func _get_hud() -> Node:
    return $HUD

func _on_restart() -> void:
    var current := get_tree().current_scene
    if current == self:
        get_tree().reload_current_scene()
        return
    get_tree().change_scene_to_file(scene_file_path)

func _request_restart() -> void:
    if NetworkManager.is_network_active():
        NetworkManager.request_restart()
        return
    _on_restart()

func _request_return_map() -> void:
    if NetworkManager.is_network_active():
        NetworkManager.request_return_to_map()
        return
    _on_return_map()

func _on_return_map() -> void:
    var map_path := return_map_path
    if map_path == "":
        map_path = "res://game/scenes/menus/campaign_map.tscn"
    var packed := load(map_path) as PackedScene
    if packed == null:
        return
    var map := packed.instantiate()
    if map.has_method("set_chapter"):
        map.set_chapter(chapter_id)
    elif "chapter_id" in map:
        map.set("chapter_id", chapter_id)
    get_tree().root.add_child(map)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = map
