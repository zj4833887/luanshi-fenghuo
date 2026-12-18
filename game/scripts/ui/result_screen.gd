extends CanvasLayer

signal restart_requested
signal map_requested

const Localization := preload("res://game/scripts/meta/localization.gd")

@onready var result_frame: Panel = $CenterContainer/ResultFrame
@onready var kicker_label: Label = $CenterContainer/ResultFrame/Margin/ResultBox/KickerLabel
@onready var title_label: Label = $CenterContainer/ResultFrame/Margin/ResultBox/TitleLabel
@onready var detail_label: Label = $CenterContainer/ResultFrame/Margin/ResultBox/DetailLabel
@onready var stats_grid: GridContainer = $CenterContainer/ResultFrame/Margin/ResultBox/StatsGrid
@onready var hint_label: Label = $CenterContainer/ResultFrame/Margin/ResultBox/HintLabel
@onready var restart_button: Button = $CenterContainer/ResultFrame/Margin/ResultBox/Buttons/RestartButton
@onready var map_button: Button = $CenterContainer/ResultFrame/Margin/ResultBox/Buttons/MapButton

var _stat_labels: Dictionary = {}
var _stat_captions: Dictionary = {}
var _last_victory: bool = true
var _has_result: bool = false

func _ready() -> void:
    UIFactory.apply_theme(result_frame)
    _build_backdrop()
    _build_stats()
    hint_label.text = UIFactory.control_hint_text()
    UIFactory.make_responsive(result_frame, Vector2(820, 520))
    UIFactory.prepare_button(restart_button, Vector2(280, 62))
    UIFactory.prepare_button(map_button, Vector2(280, 62))
    UIFactory.link_focus_horizontal([restart_button, map_button])
    restart_button.pressed.connect(func(): restart_requested.emit())
    map_button.pressed.connect(func(): map_requested.emit())
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        result_frame.add_theme_stylebox_override("panel", frame_style)
    else:
        result_frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
    UIFactory.add_panel_gloss(result_frame)
    restart_button.text = Localization.t("result.again_once")
    map_button.text = Localization.t("result.map_chapter")
    if not GameSettings.language_changed.is_connected(_apply_localization):
        GameSettings.language_changed.connect(_apply_localization)

func show_result(victory: bool, detail: String = "", stats: Dictionary = {}) -> void:
    _has_result = true
    _last_victory = victory
    kicker_label.text = Localization.t(
        "result.kicker_victory" if victory else "result.kicker_defeat"
    )
    kicker_label.add_theme_color_override(
        "font_color",
        Color(0.90, 0.72, 0.30) if victory else Color(0.82, 0.32, 0.26)
    )
    title_label.text = Localization.t(
        "result.title_victory" if victory else "result.title_defeat"
    )
    title_label.add_theme_color_override(
        "font_color",
        Color(1.0, 0.86, 0.44) if victory else Color(0.92, 0.28, 0.22)
    )
    title_label.add_theme_constant_override("outline_size", 12 if victory else 9)
    if detail.strip_edges() == "":
        detail_label.text = Localization.t(
            "result.detail_victory" if victory else "result.detail_defeat"
        )
    else:
        detail_label.text = detail
    _populate_stats(detail, stats)
    restart_button.visible = true
    map_button.visible = true
    stats_grid.visible = true
    hint_label.visible = true
    restart_button.text = Localization.t("result.again_once")
    map_button.text = Localization.t("result.map_chapter")
    visible = true
    AudioDirector.play("victory" if victory else "defeat")
    restart_button.grab_focus()

func show_connection_status(title: String, detail: String) -> void:
    kicker_label.text = "SYSTEM"
    kicker_label.add_theme_color_override("font_color", Color(0.86, 0.50, 0.28))
    title_label.text = title
    title_label.add_theme_color_override("font_color", Color(0.92, 0.34, 0.24))
    detail_label.text = detail
    stats_grid.visible = false
    hint_label.visible = false
    restart_button.visible = false
    map_button.visible = false
    visible = true

func _build_backdrop() -> void:
    var backdrop := get_node_or_null("Backdrop") as ColorRect
    if backdrop != null:
        return
    backdrop = ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.020, 0.86)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(backdrop)
    move_child(backdrop, 0)

func _build_stats() -> void:
    if stats_grid.get_child_count() > 0:
        return
    var entries := [
        [Localization.t("result.kills"), "0", Color(0.90, 0.34, 0.26), "KillLabel"],
        [Localization.t("result.gold"), "0", Color(0.94, 0.78, 0.38), "GoldLabel"],
        [Localization.t("result.damage"), "0", Color(0.82, 0.30, 0.48), "DamageLabel"],
        [Localization.t("result.time"), "--", Color(0.40, 0.76, 0.82), "TimeLabel"],
    ]
    for entry in entries:
        var block := UIFactory.make_stat_block(
            str(entry[0]), str(entry[1]), entry[2] as Color, str(entry[3])
        )
        stats_grid.add_child(block)
        var caption_label := block.find_child("Caption", true, false) as Label
        if caption_label != null:
            _stat_captions[str(entry[3])] = caption_label
        var value_label := block.find_child(str(entry[3]), true, false) as Label
        _stat_labels[str(entry[3])] = value_label

func _apply_localization(_language: String = "") -> void:
    restart_button.text = Localization.t("result.again_once")
    map_button.text = Localization.t("result.map_chapter")
    hint_label.text = UIFactory.control_hint_text()
    var caption_keys := {
        "KillLabel": "result.kills",
        "GoldLabel": "result.gold",
        "DamageLabel": "result.damage",
        "TimeLabel": "result.time",
    }
    for label_name in caption_keys.keys():
        var caption := _stat_captions.get(label_name) as Label
        if caption != null:
            caption.text = Localization.t(str(caption_keys[label_name]))
    if _has_result:
        kicker_label.text = Localization.t(
            "result.kicker_victory" if _last_victory else "result.kicker_defeat"
        )
        title_label.text = Localization.t(
            "result.title_victory" if _last_victory else "result.title_defeat"
        )

func _populate_stats(detail: String, stats: Dictionary) -> void:
    var kills := _extract_int("(?:击杀|Kills)\\s*(\\d+)", detail)
    var gold := _extract_int("(?:金币|Gold)\\s*(\\d+)", detail)
    var damage_taken := 0
    var duration_text := "--"
    var has_damage := stats.has("damage_taken")
    var has_duration := stats.has("duration_seconds") or stats.has("duration_text")

    if stats.has("kills"):
        kills = int(stats["kills"])
    if stats.has("gold"):
        gold = int(stats["gold"])
    if has_damage:
        damage_taken = int(stats["damage_taken"])
    if stats.has("duration_text"):
        duration_text = str(stats["duration_text"])
    elif stats.has("duration_seconds"):
        duration_text = _format_duration(float(stats["duration_seconds"]))

    if not (has_damage and has_duration):
        var overlay := _find_overlay()
        if overlay != null and overlay.has_method("get_run_stats"):
            var run_stats: Dictionary = overlay.call("get_run_stats")
            if not has_damage:
                damage_taken = int(run_stats.get("damage_taken", 0))
            if not has_duration:
                duration_text = str(run_stats.get("elapsed_text", "--"))

    _set_stat("KillLabel", str(kills))
    _set_stat("GoldLabel", str(gold))
    _set_stat("DamageLabel", str(damage_taken))
    _set_stat("TimeLabel", duration_text)

func _set_stat(label_name: String, text_value: String) -> void:
    var label := _stat_labels.get(label_name) as Label
    if label != null:
        label.text = text_value

func _find_overlay() -> Node:
    var host := get_parent()
    if host != null:
        var direct := host.get_node_or_null("HUD/CombatReadabilityOverlay")
        if direct != null:
            return direct
    var current := get_tree().current_scene
    if current != null:
        return current.get_node_or_null("HUD/CombatReadabilityOverlay")
    return null

func _extract_int(pattern: String, text_value: String) -> int:
    var regex := RegEx.new()
    if regex.compile(pattern) != OK:
        return 0
    var matched: RegExMatch = regex.search(text_value)
    if matched == null:
        return 0
    return int(matched.get_string(1))

func _format_duration(seconds: float) -> String:
    var total := maxi(int(seconds), 0)
    return "%02d:%02d" % [int(total / 60.0), total % 60]
