extends Node2D

## Standalone 2.5D beat-'em-up prototype.
## This scene deliberately does not depend on production scripts so it can be
## tested in isolation while the real lane migration is designed.

const LANE_COUNT := 3
const LANE_MIN_Y := 690.0
const LANE_MAX_Y := 930.0
const WALK_MIN_X := 150.0
const WALK_MAX_X := 1770.0
const PLAYER_SPEED := 330.0
const DEPTH_TOLERANCE := 42.0
const ATTACK_RANGE_X := 116.0
const ATTACK_RANGE_Y := 52.0
const ATTACK_DURATION := 0.24
const PLAYER_MAX_HEALTH := 1200
const PLAYER_RADIUS := 26.0

const PAPER := Color("EDE4D0")
const INK := Color("12100E")
const CINNABAR := Color("C0392B")
const GOLD := Color("D4A017")
const INDIGO := Color("2F4F4F")
const JADE := Color("4E8C78")

var player_position := Vector2(420.0, 810.0)
var player_facing := 1
var player_health := PLAYER_MAX_HEALTH
var player_attack_timer := 0.0
var player_attack_cooldown := 0.0
var player_invulnerable := 0.0
var player_hit_flash := 0.0
var player_walk_phase := 0.0
var show_debug_shapes := true
var combo := 0
var combo_timer := 0.0
var kills := 0
var wave := 1
var wave_timer := 0.0
var shake := 0.0
var banner_text := "三道纵深 · 上下走位"
var banner_timer := 3.5

var dummies: Array[Dictionary] = []
var hit_sparks: Array[Dictionary] = []
var damage_numbers: Array[Dictionary] = []
var spawn_index := 0

var camera: Camera2D
var world_layer: Node2D
var actor_layer: Node2D
var hud_layer: CanvasLayer

func _ready() -> void:
    _ensure_prototype_input()
    _build_world()
    _build_hud()
    _spawn_initial_dummies()
    _update_camera()

func _ensure_prototype_input() -> void:
    _ensure_action("move_up", [KEY_W, KEY_UP])
    _ensure_action("move_down", [KEY_S, KEY_DOWN])

func _ensure_action(action: StringName, keys: Array[Key]) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action, 0.2)
    for key in keys:
        var has_key := false
        for event in InputMap.action_get_events(action):
            if event is InputEventKey and event.physical_keycode == key:
                has_key = true
                break
        if has_key:
            continue
        var input_event := InputEventKey.new()
        input_event.physical_keycode = key
        InputMap.action_add_event(action, input_event)

func _process(delta: float) -> void:
    player_attack_cooldown = maxf(player_attack_cooldown - delta, 0.0)
    player_attack_timer = maxf(player_attack_timer - delta, 0.0)
    player_invulnerable = maxf(player_invulnerable - delta, 0.0)
    player_hit_flash = maxf(player_hit_flash - delta, 0.0)
    combo_timer = maxf(combo_timer - delta, 0.0)
    banner_timer = maxf(banner_timer - delta, 0.0)
    shake = maxf(shake - delta * 34.0, 0.0)
    wave_timer -= delta
    if combo_timer <= 0.0:
        combo = 0

    _update_dummies(delta)
    _update_effects(delta)
    _update_wave(delta)
    _update_camera()
    _process_hud()
    queue_redraw()

func _physics_process(delta: float) -> void:
    if not is_inside_tree():
        return
    var direction := Vector2(
        _read_axis("move_left", "move_right", KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT),
        _read_axis("move_up", "move_down", KEY_W, KEY_S, KEY_UP, KEY_DOWN)
    )
    if direction.length_squared() > 1.0:
        direction = direction.normalized()

    if player_attack_timer > 0.0:
        direction.x *= 0.25
        direction.y *= 0.35

    if direction.x != 0.0:
        player_facing = 1 if direction.x > 0.0 else -1
    player_walk_phase += delta * (8.0 if direction.length_squared() > 0.01 else 2.0)

    player_position += direction * PLAYER_SPEED * delta
    _clamp_player_position()

    if Input.is_action_just_pressed("attack") and player_attack_cooldown <= 0.0:
        _player_attack()
    if Input.is_action_just_pressed("dash"):
        _player_dash(direction)
    if Input.is_action_just_pressed("jump"):
        _player_attack()

func _read_axis(
    negative_action: StringName,
    positive_action: StringName,
    negative_key: Key,
    positive_key: Key,
    negative_alt: Key,
    positive_alt: Key
) -> float:
    var value := 0.0
    if InputMap.has_action(negative_action):
        value -= Input.get_action_strength(negative_action)
    if InputMap.has_action(positive_action):
        value += Input.get_action_strength(positive_action)
    if Input.is_key_pressed(negative_key) or Input.is_key_pressed(negative_alt):
        value -= 1.0
    if Input.is_key_pressed(positive_key) or Input.is_key_pressed(positive_alt):
        value += 1.0
    return clampf(value, -1.0, 1.0)

func _player_attack() -> void:
    player_attack_timer = ATTACK_DURATION
    player_attack_cooldown = 0.30
    var did_hit := false
    for dummy in dummies:
        if bool(dummy.get("dead", false)):
            continue
        var target_pos: Vector2 = dummy.get("position", Vector2.ZERO)
        var dx := (target_pos.x - player_position.x) * float(player_facing)
        var dy := absf(target_pos.y - player_position.y)
        if dx >= -14.0 and dx <= ATTACK_RANGE_X and dy <= ATTACK_RANGE_Y:
            _hit_dummy(dummy)
            did_hit = true
    if did_hit:
        shake = 7.0
    else:
        _spawn_spark(player_position + Vector2(player_facing * 62.0, -78.0), PAPER)

func _player_dash(direction: Vector2) -> void:
    if player_invulnerable > 0.0:
        return
    var dash_dir := direction
    if dash_dir.length_squared() < 0.01:
        dash_dir = Vector2(float(player_facing), 0.0)
    dash_dir = dash_dir.normalized()
    player_position += dash_dir * 120.0
    _clamp_player_position()
    player_invulnerable = 0.24
    _spawn_spark(player_position + Vector2(0.0, -70.0), INDIGO)

func _clamp_player_position() -> void:
    player_position.x = clampf(player_position.x, WALK_MIN_X, WALK_MAX_X)
    player_position.y = clampf(player_position.y, LANE_MIN_Y, LANE_MAX_Y)

func _hit_dummy(dummy: Dictionary) -> void:
    var damage := 28 + (combo % 4) * 6
    dummy["health"] = int(dummy.get("health", 100)) - damage
    dummy["hit_flash"] = 0.16
    dummy["stun"] = 0.18
    dummy["position"] = (dummy.get("position", Vector2.ZERO) as Vector2) + Vector2(
        float(player_facing) * 22.0, 0.0
    )
    combo += 1
    combo_timer = 1.8
    _spawn_damage_number((dummy.get("position", Vector2.ZERO) as Vector2) + Vector2(0.0, -120.0), damage)
    _spawn_spark((dummy.get("position", Vector2.ZERO) as Vector2) + Vector2(0.0, -58.0), CINNABAR)
    if int(dummy.get("health", 0)) <= 0:
        dummy["dead"] = true
        dummy["dead_timer"] = 0.7
        kills += 1
        _spawn_spark((dummy.get("position", Vector2.ZERO) as Vector2) + Vector2(0.0, -64.0), GOLD)

func _update_dummies(delta: float) -> void:
    for dummy in dummies:
        dummy["hit_flash"] = maxf(float(dummy.get("hit_flash", 0.0)) - delta, 0.0)
        dummy["stun"] = maxf(float(dummy.get("stun", 0.0)) - delta, 0.0)
        dummy["bob"] = float(dummy.get("bob", 0.0)) + delta * 2.0
        if bool(dummy.get("dead", false)):
            dummy["dead_timer"] = maxf(float(dummy.get("dead_timer", 0.0)) - delta, 0.0)
            continue
        var pos: Vector2 = dummy.get("position", Vector2.ZERO)
        if float(dummy.get("stun", 0.0)) <= 0.0 and pos.distance_to(player_position) < 180.0:
            var toward := (player_position - pos).normalized()
            dummy["position"] = pos + toward * float(dummy.get("speed", 54.0)) * delta
        if float(dummy.get("stun", 0.0)) <= 0.0:
            var distance := pos.distance_to(player_position)
            if distance < 72.0 and player_invulnerable <= 0.0:
                player_health = maxi(player_health - 8, 0)
                player_invulnerable = 0.55
                player_hit_flash = 0.18
                shake = 5.0

func _update_effects(delta: float) -> void:
    for spark in hit_sparks:
        spark["life"] = float(spark.get("life", 0.0)) - delta
    hit_sparks = hit_sparks.filter(func(s: Dictionary) -> bool: return float(s.get("life", 0.0)) > 0.0)
    for number in damage_numbers:
        number["life"] = float(number.get("life", 0.0)) - delta
        number["offset"] = float(number.get("offset", 0.0)) + delta * 46.0
    damage_numbers = damage_numbers.filter(func(n: Dictionary) -> bool: return float(n.get("life", 0.0)) > 0.0)

func _update_wave(delta: float) -> void:
    if dummies.any(func(d: Dictionary) -> bool: return not bool(d.get("dead", false))):
        wave_timer = 4.0
        return
    if wave_timer > 0.0:
        return
    wave += 1
    banner_text = "第 %d 波 · 敌人从纵深压上" % wave
    banner_timer = 2.2
    wave_timer = 4.0
    dummies.clear()
    for i in 3:
        _spawn_dummy(Vector2(1180.0 + i * 96.0, 730.0 + i * 78.0))

func _spawn_initial_dummies() -> void:
    _spawn_dummy(Vector2(980.0, 740.0))
    _spawn_dummy(Vector2(1120.0, 820.0))
    _spawn_dummy(Vector2(1260.0, 900.0))
    _spawn_dummy(Vector2(1430.0, 780.0))

func _spawn_dummy(at: Vector2) -> void:
    spawn_index += 1
    dummies.append({
        "id": spawn_index,
        "position": at,
        "health": 100,
        "max_health": 100,
        "speed": 48.0 + float(spawn_index % 3) * 10.0,
        "hit_flash": 0.0,
        "stun": 0.0,
        "dead": false,
        "dead_timer": 0.0,
        "bob": float(spawn_index),
    })

func _spawn_spark(at: Vector2, color: Color) -> void:
    hit_sparks.append({
        "position": at,
        "life": 0.32,
        "max_life": 0.32,
        "color": color,
        "radius": 18.0 + randf() * 10.0,
    })

func _spawn_damage_number(at: Vector2, amount: int) -> void:
    damage_numbers.append({
        "position": at,
        "life": 0.8,
        "offset": 0.0,
        "text": str(amount),
    })

func _update_camera() -> void:
    if camera == null:
        return
    var target := Vector2(clampf(player_position.x, 760.0, 1160.0), 720.0)
    camera.position = target + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_F1:
            show_debug_shapes = not show_debug_shapes

func _build_world() -> void:
    world_layer = Node2D.new()
    world_layer.name = "World"
    add_child(world_layer)
    actor_layer = Node2D.new()
    actor_layer.name = "Actors"
    add_child(actor_layer)

    camera = Camera2D.new()
    camera.name = "Camera"
    camera.position = Vector2(760.0, 720.0)
    camera.zoom = Vector2(1.0, 1.0)
    add_child(camera)
    camera.make_current()

    var sky := ColorRect.new()
    sky.color = Color("D9CDB6")
    sky.position = Vector2(-1200.0, -400.0)
    sky.size = Vector2(4200.0, 2200.0)
    sky.z_index = -20
    world_layer.add_child(sky)

    for i in 5:
        var band := Polygon2D.new()
        band.z_index = -15 + i
        band.color = [
            Color("BFB39D"), Color("A99D88"), Color("918774"),
            Color("756C5C"), Color("5C554A"),
        ][i]
        var y := 260.0 + i * 92.0
        band.polygon = PackedVector2Array([
            Vector2(-1200.0, y),
            Vector2(3000.0, y - 40.0 + i * 8.0),
            Vector2(3000.0, y + 180.0),
            Vector2(-1200.0, y + 190.0),
        ])
        world_layer.add_child(band)

    var ground := Polygon2D.new()
    ground.z_index = -4
    ground.color = Color("8A806C")
    ground.polygon = PackedVector2Array([
        Vector2(-1200.0, LANE_MIN_Y - 96.0),
        Vector2(3000.0, LANE_MIN_Y - 110.0),
        Vector2(3000.0, 1180.0),
        Vector2(-1200.0, 1180.0),
    ])
    world_layer.add_child(ground)

func _draw() -> void:
    _draw_lane_guides()
    _draw_actors()
    _draw_effects()
    if show_debug_shapes:
        _draw_debug_shapes()

func _draw_lane_guides() -> void:
    var lane_ys := _lane_ys()
    for i in LANE_COUNT:
        var y: float = lane_ys[i]
        draw_line(Vector2(WALK_MIN_X - 80.0, y), Vector2(WALK_MAX_X + 80.0, y), Color(0.94, 0.89, 0.82, 0.18), 3.0)
        draw_string(ThemeDB.fallback_font, Vector2(WALK_MIN_X - 72.0, y - 10.0),
            "通道 %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.94, 0.89, 0.82, 0.45))
    draw_line(Vector2(WALK_MIN_X, LANE_MIN_Y - 20.0), Vector2(WALK_MIN_X, LANE_MAX_Y + 20.0), Color(0.75, 0.22, 0.17, 0.35), 2.0)
    draw_line(Vector2(WALK_MAX_X, LANE_MIN_Y - 20.0), Vector2(WALK_MAX_X, LANE_MAX_Y + 20.0), Color(0.75, 0.22, 0.17, 0.35), 2.0)

func _lane_ys() -> Array[float]:
    var result: Array[float] = []
    for i in LANE_COUNT:
        result.append(LANE_MIN_Y + (LANE_MAX_Y - LANE_MIN_Y) * float(i) / float(LANE_COUNT - 1))
    return result

func _draw_actors() -> void:
    var drawables: Array[Dictionary] = []
    for dummy in dummies:
        if bool(dummy.get("dead", false)) and float(dummy.get("dead_timer", 0.0)) <= 0.0:
            continue
        drawables.append({
            "y": (dummy.get("position", Vector2.ZERO) as Vector2).y,
            "kind": "dummy",
            "data": dummy,
        })
    drawables.append({"y": player_position.y, "kind": "player", "data": {}})
    drawables.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("y", 0.0)) < float(b.get("y", 0.0)))
    for entry in drawables:
        if str(entry.get("kind", "")) == "player":
            _draw_player()
        else:
            _draw_dummy(entry.get("data", {}) as Dictionary)

func _draw_player() -> void:
    var feet := player_position
    var bob := sin(player_walk_phase) * 2.0
    var body_color := CINNABAR if player_hit_flash <= 0.0 else PAPER
    draw_ellipse_shadow(feet, 34.0, 10.0)
    draw_line(feet + Vector2(-13.0, -3.0), feet + Vector2(-10.0, -58.0), INK, 13.0)
    draw_line(feet + Vector2(13.0, -3.0), feet + Vector2(10.0, -58.0), INK, 13.0)
    draw_rect(Rect2(feet + Vector2(-24.0, -106.0 + bob), Vector2(48.0, 58.0)), body_color)
    draw_rect(Rect2(feet + Vector2(-18.0, -100.0 + bob), Vector2(36.0, 8.0)), GOLD)
    draw_circle(feet + Vector2(0.0, -126.0 + bob), 19.0, Color("D7B99A"))
    draw_rect(Rect2(feet + Vector2(-22.0, -151.0 + bob), Vector2(44.0, 12.0)), INK)
    draw_line(feet + Vector2(0.0, -150.0 + bob), feet + Vector2(0.0, -166.0 + bob), GOLD, 5.0)

    var swing := 0.0
    if player_attack_timer > 0.0:
        var t := 1.0 - player_attack_timer / ATTACK_DURATION
        swing = sin(t * PI) * 0.9
    var blade_start := feet + Vector2(float(player_facing) * 18.0, -86.0 + bob)
    var blade_end := blade_start + Vector2(float(player_facing) * (48.0 + swing * 54.0), -18.0 + swing * 22.0)
    draw_line(blade_start, blade_end, PAPER, 7.0)
    draw_circle(blade_end, 4.0, GOLD)

    if player_invulnerable > 0.0:
        draw_arc(feet + Vector2(0.0, -72.0), 46.0, 0.0, TAU, 24, Color(0.31, 0.55, 0.47, 0.7), 3.0)

func _draw_dummy(dummy: Dictionary) -> void:
    var feet: Vector2 = dummy.get("position", Vector2.ZERO)
    var bob := sin(float(dummy.get("bob", 0.0))) * 2.0
    var dead := bool(dummy.get("dead", false))
    var alpha := 0.35 if dead else 1.0
    var body := Color(0.28, 0.31, 0.30, alpha)
    if float(dummy.get("hit_flash", 0.0)) > 0.0:
        body = Color(0.75, 0.22, 0.17, alpha)
    if dead:
        draw_line(feet + Vector2(-30.0, 0.0), feet + Vector2(30.0, 0.0), body, 8.0)
        return
    draw_ellipse_shadow(feet, 28.0, 8.0)
    draw_rect(Rect2(feet + Vector2(-18.0, -84.0 + bob), Vector2(36.0, 58.0)), body)
    draw_circle(feet + Vector2(0.0, -100.0 + bob), 15.0, Color("6D6252"))
    draw_rect(Rect2(feet + Vector2(-20.0, -118.0 + bob), Vector2(40.0, 10.0)), INK)
    var hp_ratio := clampf(float(dummy.get("health", 0)) / maxf(float(dummy.get("max_health", 1)), 1.0), 0.0, 1.0)
    draw_rect(Rect2(feet + Vector2(-26.0, -136.0), Vector2(52.0, 6.0)), Color(0.08, 0.07, 0.06, 0.75))
    draw_rect(Rect2(feet + Vector2(-26.0, -136.0), Vector2(52.0 * hp_ratio, 6.0)), CINNABAR)

func draw_ellipse_shadow(center: Vector2, rx: float, ry: float) -> void:
    var points := PackedVector2Array()
    for i in 20:
        var a := TAU * float(i) / 20.0
        points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
    draw_colored_polygon(points, Color(0.05, 0.04, 0.03, 0.28))

func _draw_effects() -> void:
    for spark in hit_sparks:
        var t := float(spark.get("life", 0.0)) / maxf(float(spark.get("max_life", 1.0)), 0.001)
        var pos: Vector2 = spark.get("position", Vector2.ZERO)
        var color: Color = spark.get("color", PAPER)
        color.a = t
        var radius := float(spark.get("radius", 18.0)) * (1.4 - t * 0.4)
        draw_arc(pos, radius, 0.0, TAU, 18, color, 3.0)
    for number in damage_numbers:
        var pos: Vector2 = number.get("position", Vector2.ZERO)
        pos.y -= float(number.get("offset", 0.0))
        var color := GOLD
        color.a = clampf(float(number.get("life", 0.0)) / 0.8, 0.0, 1.0)
        draw_string(ThemeDB.fallback_font, pos, str(number.get("text", "")),
            HORIZONTAL_ALIGNMENT_CENTER, -1, 28, color)

func _draw_debug_shapes() -> void:
    var lane_ys := _lane_ys()
    for y in lane_ys:
        draw_line(Vector2(WALK_MIN_X, y), Vector2(WALK_MAX_X, y), Color(0.75, 0.22, 0.17, 0.5), 2.0)
    var attack_center := player_position + Vector2(float(player_facing) * ATTACK_RANGE_X * 0.5, -56.0)
    draw_rect(Rect2(
        attack_center - Vector2(ATTACK_RANGE_X * 0.5, ATTACK_RANGE_Y),
        Vector2(ATTACK_RANGE_X, ATTACK_RANGE_Y * 2.0)
    ), Color(0.83, 0.63, 0.09, 0.22), false, 2.0)
    draw_arc(player_position, PLAYER_RADIUS, 0.0, TAU, 24, Color(0.75, 0.22, 0.17, 0.6), 2.0)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    hud_layer.name = "HUD"
    add_child(hud_layer)
    var label := Label.new()
    label.name = "Hint"
    label.position = Vector2(40.0, 30.0)
    label.add_theme_font_size_override("font_size", 24)
    label.add_theme_color_override("font_color", PAPER)
    label.text = "WASD 走位 · J 攻击 · K 闪避 · F1 判定框\n三条通道只是可读提示，纵向可自由移动"
    hud_layer.add_child(label)

    var title := Label.new()
    title.name = "Title"
    title.position = Vector2(40.0, 112.0)
    title.add_theme_font_size_override("font_size", 40)
    title.add_theme_color_override("font_color", GOLD)
    title.text = "真 2.5D 竖深原型"
    hud_layer.add_child(title)

    var stats := Label.new()
    stats.name = "Stats"
    stats.position = Vector2(1500.0, 32.0)
    stats.size = Vector2(380.0, 160.0)
    stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    stats.add_theme_font_size_override("font_size", 22)
    stats.add_theme_color_override("font_color", PAPER)
    stats.text = "HP %d / %d\n连击 %d\n击破 %d" % [player_health, PLAYER_MAX_HEALTH, combo, kills]
    stats.set_meta("kind", "stats")
    hud_layer.add_child(stats)

    var banner := Label.new()
    banner.name = "Banner"
    banner.position = Vector2(0.0, 210.0)
    banner.size = Vector2(1920.0, 80.0)
    banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    banner.add_theme_font_size_override("font_size", 34)
    banner.add_theme_color_override("font_color", CINNABAR)
    banner.set_meta("kind", "banner")
    hud_layer.add_child(banner)

    var bar_bg := ColorRect.new()
    bar_bg.name = "HealthBarBg"
    bar_bg.position = Vector2(40.0, 1010.0)
    bar_bg.size = Vector2(520.0, 28.0)
    bar_bg.color = Color(0.05, 0.04, 0.03, 0.8)
    hud_layer.add_child(bar_bg)

    var bar := ColorRect.new()
    bar.name = "HealthBar"
    bar.position = Vector2(43.0, 1013.0)
    bar.size = Vector2(514.0, 22.0)
    bar.color = CINNABAR
    bar.set_meta("kind", "health_bar")
    hud_layer.add_child(bar)

    var lane_label := Label.new()
    lane_label.name = "LaneLabel"
    lane_label.position = Vector2(40.0, 960.0)
    lane_label.add_theme_font_size_override("font_size", 20)
    lane_label.add_theme_color_override("font_color", Color(0.94, 0.89, 0.82, 0.7))
    lane_label.set_meta("kind", "lane_label")
    hud_layer.add_child(lane_label)

func _process_hud() -> void:
    var stats := hud_layer.get_node_or_null("Stats") as Label
    if stats != null:
        stats.text = "HP %d / %d\n连击 %d\n击破 %d" % [player_health, PLAYER_MAX_HEALTH, combo, kills]
    var bar := hud_layer.get_node_or_null("HealthBar") as ColorRect
    if bar != null:
        bar.size.x = 514.0 * clampf(float(player_health) / float(PLAYER_MAX_HEALTH), 0.0, 1.0)
    var lane_label := hud_layer.get_node_or_null("LaneLabel") as Label
    if lane_label != null:
        lane_label.text = "Y %.0f · 纵深通道 %d/3 · 波次 %d" % [
            player_position.y, _nearest_lane_index() + 1, wave
        ]
    var banner := hud_layer.get_node_or_null("Banner") as Label
    if banner != null:
        banner.text = banner_text if banner_timer > 0.0 else ""
        banner.modulate.a = clampf(banner_timer, 0.0, 1.0)

func _nearest_lane_index() -> int:
    var best := 0
    var best_dist := INF
    var lane_ys := _lane_ys()
    for i in lane_ys.size():
        var d := absf(player_position.y - lane_ys[i])
        if d < best_dist:
            best_dist = d
            best = i
    return best
