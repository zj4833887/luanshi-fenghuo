extends Control
class_name CombatReadabilityOverlay

## Read-only battle readability layer. It never writes combat values and never
## edits game_hud.gd: it reads the player's public health / skill loadout and
## decorates the existing HUD nodes from the outside.

const OVERLAY_NAME := "CombatReadabilityOverlay"
const OVERLAY_SCENE := "res://game/scenes/ui/combat_readability_overlay.tscn"
const DAMAGE_ARC := preload("res://game/scripts/ui/damage_direction_arc.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

const LOW_HEALTH_RATIO := 0.30
const SLOT_COUNT := 4

var player: Node = null
var vignette: TextureRect = null
var damage_arc_left: Control = null
var damage_arc_right: Control = null
var cooldown_covers: Array[ColorRect] = []
var cooldown_labels: Array[Label] = []
var ready_glows: Array[Panel] = []
var _glow_tweens: Array[Tween] = []
var skill_states: Array[Dictionary] = []

var health_ratio: float = 1.0
var low_health_active: bool = false
var last_damage_side: int = 0
var damage_taken_total: int = 0

## Presentation-only combat feedback. Neither node writes combat values.
var combo_label: Label = null
var combo_streak: int = 0
var wave_banner: Label = null
var wave_banner_tween: Tween = null
var wave_director: Node = null

## Cross-element synergy chips. Purely informational: it reads the player's
## ItemRuntime and never changes item counts or combat maths.
const SYNERGY_COLORS := {
    "蒸云": Color(0.55, 0.86, 0.92),
    "熔甲": Color(1.0, 0.62, 0.32),
    "壁垒": Color(0.62, 0.86, 0.52),
    "霜甲": Color(0.70, 0.90, 1.0),
    "碎冰": Color(0.78, 0.84, 1.0),
    "燎原": Color(1.0, 0.48, 0.24),
    "荆棘": Color(0.55, 0.88, 0.62),
    "崩山": Color(0.92, 0.78, 0.45),
}
var synergy_row: HBoxContainer = null
var _synergy_chips: Dictionary = {}
var _synergy_signature: String = ""

var _last_health: int = -1
var _vignette_alpha: float = 0.0
var _started_msec: int = 0
var _dock_ready: bool = false
var _dock_retries: int = 0

static func attach_to_hud(hud_node: Node) -> Node:
    if hud_node == null or not is_instance_valid(hud_node):
        return null
    var existing := hud_node.get_node_or_null(OVERLAY_NAME)
    if existing != null:
        return existing
    var packed := load(OVERLAY_SCENE) as PackedScene
    if packed == null:
        return null
    var overlay := packed.instantiate()
    overlay.name = OVERLAY_NAME
    hud_node.add_child(overlay)
    return overlay

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _started_msec = Time.get_ticks_msec()
    _build_vignette()
    _build_damage_arcs()
    _build_combo_counter()
    _build_wave_banner()
    _build_synergy_row()
    _ensure_player()
    _ensure_skill_slots.call_deferred()

## Five horizontal set bonuses, shown as small chips under the objective header
## so the player can see what a mixed build actually unlocked.
func _build_synergy_row() -> void:
    synergy_row = HBoxContainer.new()
    synergy_row.name = "SynergyRow"
    synergy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    synergy_row.alignment = BoxContainer.ALIGNMENT_CENTER
    synergy_row.add_theme_constant_override("separation", 10)
    synergy_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    synergy_row.offset_left = -380.0
    synergy_row.offset_right = 380.0
    synergy_row.offset_top = 214.0
    synergy_row.offset_bottom = 252.0
    add_child(synergy_row)

func _refresh_synergies() -> void:
    if synergy_row == null:
        return
    var runtime: Node = player.get("_item_runtime") if player != null else null
    if runtime == null or not is_instance_valid(runtime) or not runtime.has_method("get_active_synergy_names"):
        _set_synergy_chips([])
        return
    var names: Array = runtime.call("get_active_synergy_names")
    var signature := ",".join(names)
    if signature == _synergy_signature:
        return
    _synergy_signature = signature
    _set_synergy_chips(names)

func _set_synergy_chips(names: Array) -> void:
    for chip in _synergy_chips.values():
        if is_instance_valid(chip):
            chip.queue_free()
    _synergy_chips.clear()
    for name_value in names:
        var chip_name := str(name_value)
        var chip := _make_synergy_chip(chip_name)
        synergy_row.add_child(chip)
        _synergy_chips[chip_name] = chip
        chip.modulate.a = 0.0
        var tween := chip.create_tween()
        tween.tween_property(chip, "modulate:a", 1.0, 0.22)
        tween.tween_property(chip, "scale", Vector2(1.06, 1.06), 0.10)
        tween.tween_property(chip, "scale", Vector2.ONE, 0.14)

func _make_synergy_chip(chip_name: String) -> PanelContainer:
    var accent: Color = SYNERGY_COLORS.get(chip_name, Color(0.84, 0.66, 0.28))
    var chip := PanelContainer.new()
    chip.name = "Synergy_%s" % chip_name
    chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.03, 0.04, 0.05, 0.82)
    style.border_color = accent
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0
    style.content_margin_top = 3.0
    style.content_margin_bottom = 3.0
    chip.add_theme_stylebox_override("panel", style)
    var label := Label.new()
    label.text = Localization.format("overlay.combo_prefix", {
        "name": Localization.t_or("synergy.%s" % chip_name, chip_name)
    })
    label.add_theme_font_size_override("font_size", 17)
    label.add_theme_color_override("font_color", accent)
    label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
    label.add_theme_constant_override("outline_size", 3)
    chip.add_child(label)
    return chip

func _build_vignette() -> void:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.58, 1.0])
    gradient.colors = PackedColorArray([
        Color(0.30, 0.01, 0.01, 0.0),
        Color(0.36, 0.02, 0.02, 0.0),
        Color(0.46, 0.02, 0.02, 1.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    texture.width = 256
    texture.height = 256

    vignette = TextureRect.new()
    vignette.name = "LowHealthVignette"
    vignette.texture = texture
    vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    vignette.stretch_mode = TextureRect.STRETCH_SCALE
    vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    vignette.modulate.a = 0.0
    vignette.visible = false
    add_child(vignette)

func _build_damage_arcs() -> void:
    damage_arc_left = DAMAGE_ARC.new()
    damage_arc_left.name = "DamageArcLeft"
    damage_arc_left.set("from_left", true)
    damage_arc_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
    damage_arc_left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(damage_arc_left)

    damage_arc_right = DAMAGE_ARC.new()
    damage_arc_right.name = "DamageArcRight"
    damage_arc_right.set("from_left", false)
    damage_arc_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
    damage_arc_right.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(damage_arc_right)

## Big brush-style streak counter on the right edge. Fighting games put this
## where the eye already rests after a hit, and it gives the three-hit chain a
## reason to be chained.
func _build_combo_counter() -> void:
    combo_label = Label.new()
    combo_label.name = "ComboCounter"
    combo_label.text = ""
    combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    combo_label.add_theme_font_size_override("font_size", 52)
    combo_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
    combo_label.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.01, 0.95))
    combo_label.add_theme_constant_override("outline_size", 8)
    combo_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
    combo_label.add_theme_constant_override("shadow_offset_x", 3)
    combo_label.add_theme_constant_override("shadow_offset_y", 4)
    combo_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
    combo_label.offset_left = -420.0
    combo_label.offset_right = -56.0
    combo_label.offset_top = -240.0
    combo_label.offset_bottom = -160.0
    combo_label.modulate.a = 0.0
    add_child(combo_label)

## Centre-screen wave banner. The wave director already emits the signals, so
## this only renders them; it never drives spawning.
func _build_wave_banner() -> void:
    wave_banner = Label.new()
    wave_banner.name = "WaveBanner"
    wave_banner.text = ""
    wave_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    wave_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
    wave_banner.add_theme_font_size_override("font_size", 58)
    wave_banner.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
    wave_banner.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.015, 0.95))
    wave_banner.add_theme_constant_override("outline_size", 10)
    wave_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    wave_banner.offset_left = -420.0
    wave_banner.offset_right = 420.0
    wave_banner.offset_top = 196.0
    wave_banner.offset_bottom = 300.0
    wave_banner.modulate.a = 0.0
    add_child(wave_banner)

func _ensure_player() -> void:
    if player != null and is_instance_valid(player):
        return
    var candidates := get_tree().get_nodes_in_group("players")
    var fallback: Node = null
    for candidate in candidates:
        if not (candidate is Node):
            continue
        if fallback == null:
            fallback = candidate
        if candidate.get("is_local_player") == true:
            player = candidate
            break
    if player == null:
        player = fallback
    if player == null:
        return
    var health_value: Variant = player.get("current_health")
    if health_value == null:
        player = null
        return
    _last_health = int(health_value)
    if player.has_signal("health_changed") \
            and not player.health_changed.is_connected(_on_health_changed):
        player.health_changed.connect(_on_health_changed)
    if player.has_signal("combo_changed") \
            and not player.combo_changed.is_connected(_on_combo_changed):
        player.combo_changed.connect(_on_combo_changed)
    _bind_wave_director()

## The wave director is created by the level controller, usually after the HUD.
## Retry for a few frames rather than polling forever.
func _bind_wave_director() -> void:
    if wave_director != null and is_instance_valid(wave_director):
        return
    var scene := get_tree().current_scene
    if scene == null:
        return
    var director := scene.get_node_or_null("WaveDirector")
    if director == null:
        get_tree().create_timer(0.4).timeout.connect(_bind_wave_director)
        return
    wave_director = director
    if director.has_signal("wave_started"):
        director.wave_started.connect(_on_wave_started)
    if director.has_signal("wave_cleared"):
        director.wave_cleared.connect(_on_wave_cleared)

func _ensure_skill_slots() -> void:
    if _dock_ready:
        return
    var host := get_parent()
    var dock: Node = null
    if host != null:
        dock = host.get_node_or_null("HUDRoot/SkillDock")
    if dock == null:
        _dock_retries += 1
        if _dock_retries <= 8:
            _ensure_skill_slots.call_deferred()
        return
    for index in SLOT_COUNT:
        var slot := dock.get_node_or_null("SkillSlot_%d" % (index + 1)) as Control
        if slot == null:
            continue
        var frame := slot.get_node_or_null("SlotFrame") as Control
        var frame_position := Vector2(2.0, 2.0)
        var frame_size := Vector2(90.0, 62.0)
        if frame != null and frame.size.x > 4.0:
            frame_position = frame.position + Vector2(2.0, 2.0)
            frame_size = Vector2(frame.size.x - 4.0, frame.size.x - 30.0)

        var cover := ColorRect.new()
        cover.name = "CooldownCover%d" % (index + 1)
        cover.color = Color(0.015, 0.018, 0.020, 0.72)
        cover.position = frame_position
        cover.size = frame_size
        cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cover.visible = false
        slot.add_child(cover)
        cooldown_covers.append(cover)

        var seconds := Label.new()
        seconds.name = "CooldownLabel%d" % (index + 1)
        seconds.text = ""
        seconds.position = frame_position
        seconds.size = frame_size
        seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        seconds.add_theme_font_size_override("font_size", 28)
        seconds.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
        seconds.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.95))
        seconds.add_theme_constant_override("outline_size", 7)
        seconds.mouse_filter = Control.MOUSE_FILTER_IGNORE
        seconds.visible = false
        slot.add_child(seconds)
        cooldown_labels.append(seconds)

        var glow := Panel.new()
        glow.name = "ReadyGlow%d" % (index + 1)
        glow.position = Vector2.ZERO
        glow.size = Vector2(frame_size.x + 4.0, frame_size.x + 4.0)
        var style := StyleBoxFlat.new()
        style.bg_color = Color(0, 0, 0, 0)
        style.border_color = Color(0.96, 0.78, 0.36, 0.95)
        style.set_border_width_all(3)
        style.set_corner_radius_all(3)
        style.draw_center = false
        glow.add_theme_stylebox_override("panel", style)
        glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
        glow.visible = false
        slot.add_child(glow)
        ready_glows.append(glow)
        var glow_tween := glow.create_tween()
        glow_tween.set_loops()
        glow_tween.tween_property(glow, "modulate:a", 0.88, 0.85) \
            .from(0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        glow_tween.tween_property(glow, "modulate:a", 0.40, 0.85) \
            .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        glow_tween.pause()
        _glow_tweens.append(glow_tween)
    _dock_ready = not cooldown_covers.is_empty()

func _process(delta: float) -> void:
    if player == null or not is_instance_valid(player):
        _ensure_player()
    if player == null:
        return
    _refresh_health(delta)
    _refresh_cooldowns()
    _refresh_synergies()

func _refresh_health(delta: float) -> void:
    if vignette == null:
        return
    var maximum_value: Variant = player.get("maximum_health")
    var current_value: Variant = player.get("current_health")
    if maximum_value == null or current_value == null:
        return
    var maximum := float(maximum_value)
    var current := float(current_value)
    health_ratio = current / maximum if maximum > 0.0 else 0.0
    low_health_active = current > 0.0 and health_ratio < LOW_HEALTH_RATIO
    var target_alpha := 0.0
    if low_health_active:
        var depth := clampf((LOW_HEALTH_RATIO - health_ratio) / LOW_HEALTH_RATIO, 0.0, 1.0)
        target_alpha = lerpf(0.16, 0.62, depth)
    _vignette_alpha = move_toward(_vignette_alpha, target_alpha, delta * 1.9)
    vignette.modulate.a = _vignette_alpha
    vignette.visible = _vignette_alpha > 0.01

func _refresh_cooldowns() -> void:
    if cooldown_covers.is_empty() or not player.has_method("get_skill_loadout"):
        return
    var loadout: Array = player.get_skill_loadout()
    skill_states.clear()
    for index in cooldown_covers.size():
        var cover := cooldown_covers[index]
        var seconds := cooldown_labels[index]
        var glow := ready_glows[index]
        if index >= loadout.size():
            cover.visible = false
            seconds.visible = false
            glow.visible = false
            continue
        var entry: Dictionary = loadout[index]
        var ready := bool(entry.get("ready", false))
        var progress := float(entry.get("progress", 1.0))
        var cooldown := float(entry.get("cooldown", 0.0))
        var remaining := maxf((1.0 - progress) * cooldown, 0.0)
        cover.visible = not ready
        seconds.visible = not ready and remaining > 0.05
        if seconds.visible:
            seconds.text = _format_seconds(remaining)
        glow.visible = ready
        if glow.visible:
            var tween: Tween = _glow_tweens[index] if index < _glow_tweens.size() else null
            if tween != null and not tween.is_running():
                tween.play()
        else:
            var idle_tween: Tween = _glow_tweens[index] if index < _glow_tweens.size() else null
            if idle_tween != null:
                idle_tween.pause()
        skill_states.append({
            "slot": index + 1,
            "ready": ready,
            "remaining": remaining,
            "cover_visible": cover.visible,
            "seconds_text": seconds.text,
            "glow_visible": glow.visible,
        })

func _format_seconds(remaining: float) -> String:
    if remaining >= 10.0:
        return "%d" % int(ceilf(remaining))
    return "%.1f" % remaining

func _on_health_changed(current: int, _maximum: int) -> void:
    if _last_health >= 0 and current < _last_health:
        damage_taken_total += _last_health - current
        flash_damage_from_side(_nearest_enemy_side())
        # Taking a hit breaks the chain, same as dropping the attack window.
        if combo_streak > 0:
            _set_combo(0)
    _last_health = current

func _on_combo_changed(step: int) -> void:
    _set_combo(step)

## step 0 means the chain lapsed; otherwise show the swing number in the chain.
func _set_combo(step: int) -> void:
    if combo_label == null:
        return
    if step <= 0:
        combo_streak = 0
        var fade := create_tween()
        fade.tween_property(combo_label, "modulate:a", 0.0, 0.16)
        return
    combo_streak = step
    combo_label.text = Localization.format("overlay.combo", {"step": step})
    combo_label.modulate.a = 1.0
    combo_label.scale = Vector2(1.22, 1.22)
    combo_label.pivot_offset = Vector2(combo_label.size.x, combo_label.size.y * 0.5)
    var punch := create_tween()
    punch.tween_property(combo_label, "scale", Vector2.ONE, 0.18) \
        .set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_wave_started(index: int, total: int) -> void:
    if total > 0:
        _show_wave_banner(Localization.format("overlay.wave", {
            "index": index + 1, "total": total
        }), Color(0.96, 0.92, 0.80))

func _on_wave_cleared(index: int, total: int) -> void:
    if index + 1 >= total:
        _show_wave_banner(Localization.t("overlay.wave_general_down"), Color(1.0, 0.82, 0.42))
    else:
        _show_wave_banner(Localization.t("overlay.wave_clear"), Color(0.82, 0.92, 0.86))
    AudioDirector.play_varied("wave_clear", -6.0)

func _show_wave_banner(text: String, color: Color) -> void:
    if wave_banner == null:
        return
    if wave_banner_tween != null and wave_banner_tween.is_valid():
        wave_banner_tween.kill()
    wave_banner.text = text
    wave_banner.add_theme_color_override("font_color", color)
    wave_banner.modulate.a = 0.0
    wave_banner.position.y = 214.0
    wave_banner.scale = Vector2(1.06, 1.06)
    wave_banner.pivot_offset = Vector2(wave_banner.size.x * 0.5, wave_banner.size.y * 0.5)
    wave_banner_tween = create_tween()
    wave_banner_tween.set_parallel(true)
    wave_banner_tween.tween_property(wave_banner, "modulate:a", 1.0, 0.22)
    wave_banner_tween.tween_property(wave_banner, "position:y", 196.0, 0.34) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    wave_banner_tween.tween_property(wave_banner, "scale", Vector2.ONE, 0.34) \
        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    wave_banner_tween.chain().tween_interval(0.9)
    wave_banner_tween.chain().tween_property(wave_banner, "modulate:a", 0.0, 0.34)

func _nearest_enemy_side() -> int:
    if player == null or not is_instance_valid(player):
        return 1
    var player_position := Vector2.ZERO
    if player is Node2D:
        player_position = (player as Node2D).global_position
    var best_distance := INF
    var side := 0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not (enemy is Node2D):
            continue
        var offset: Vector2 = (enemy as Node2D).global_position - player_position
        if absf(offset.x) < best_distance:
            best_distance = absf(offset.x)
            side = -1 if offset.x > 0.0 else 1
    if side == 0:
        var velocity := Vector2.ZERO
        if player is CharacterBody2D:
            velocity = (player as CharacterBody2D).velocity
        side = 1 if velocity.x > 0.0 else -1
    return side

## side > 0: hit came from the left edge, side < 0: from the right edge.
func flash_damage_from_side(side: int) -> void:
    last_damage_side = 1 if side > 0 else -1
    if last_damage_side > 0:
        damage_arc_left.flash(1.0)
    else:
        damage_arc_right.flash(1.0)

func get_clarity_state() -> Dictionary:
    var ready_flags: Array[bool] = []
    var remaining_values: Array[float] = []
    var cover_flags: Array[bool] = []
    var second_texts: Array[String] = []
    for state in skill_states:
        ready_flags.append(bool(state.get("ready", false)))
        remaining_values.append(float(state.get("remaining", 0.0)))
        cover_flags.append(bool(state.get("cover_visible", false)))
        second_texts.append(str(state.get("seconds_text", "")))
    var left_strength := 0.0
    var right_strength := 0.0
    if damage_arc_left != null:
        left_strength = float(damage_arc_left.get("strength"))
    if damage_arc_right != null:
        right_strength = float(damage_arc_right.get("strength"))
    return {
        "health_ratio": health_ratio,
        "low_health_active": low_health_active,
        "vignette_visible": vignette != null and vignette.visible,
        "vignette_alpha": vignette.modulate.a if vignette != null else 0.0,
        "skill_ready": ready_flags,
        "skill_remaining": remaining_values,
        "cooldown_cover_visible": cover_flags,
        "cooldown_seconds_text": second_texts,
        "last_damage_side": last_damage_side,
        "synergy_names": _synergy_chips.keys(),
        "left_arc_strength": left_strength,
        "right_arc_strength": right_strength,
        "combo_streak": combo_streak,
        "combo_visible": combo_label != null and combo_label.modulate.a > 0.05,
        "wave_banner_text": wave_banner.text if wave_banner != null else "",
        "wave_banner_visible": wave_banner != null and wave_banner.modulate.a > 0.05,
    }

func get_run_stats() -> Dictionary:
    var elapsed := maxf(float(Time.get_ticks_msec() - _started_msec) / 1000.0, 0.0)
    var total_seconds: int = int(elapsed)
    var minutes: int = int(total_seconds / 60.0)
    var seconds: int = total_seconds % 60
    return {
        "damage_taken": damage_taken_total,
        "elapsed_seconds": elapsed,
        "elapsed_text": "%02d:%02d" % [minutes, seconds],
    }

func reset_run_stats() -> void:
    damage_taken_total = 0
    _started_msec = Time.get_ticks_msec()
