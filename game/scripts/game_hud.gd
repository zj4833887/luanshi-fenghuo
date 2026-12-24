extends CanvasLayer

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const UISkin := preload("res://game/scripts/ui/ui_skin.gd")
const RoomMapPanel := preload("res://game/scripts/environment/room_map_panel.gd")
const DialogueBoxScene := preload("res://game/scenes/story/dialogue_box.tscn")
const DialogueDatabaseScript := preload("res://game/scripts/story/dialogue_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")
const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")

const INK := Color(0.035, 0.043, 0.050)
const PAPER := Color(0.93, 0.90, 0.82)
const MUTED := Color(0.60, 0.62, 0.62)
const GOLD := Color(0.84, 0.66, 0.28)
const GOLD_DARK := Color(0.35, 0.27, 0.14)
const BLOOD := Color(0.70, 0.15, 0.12)
const BLOOD_LIGHT := Color(0.93, 0.35, 0.22)
const JADE := Color(0.28, 0.68, 0.66)

const PLAYER_PORTRAITS := {
    "guanyu": "guanyu",
    "zhaoyun": "zhaoyun",
    "zhangfei": "zhangfei",
    "huangzhong": "huangzhong",
    "zhugeliang": "zhugeliang",
	"huaxiong": "huaxiong",
}

const BOSS_PORTRAIT_NAMES := {
    "张角": "zhangjiao",
    "吕布": "lvbu",
    "颜良文丑": "yanliang_wenchou",
    "周瑜": "zhouyu",
    "司马懿": "simayi",
    "孟获祝融": "menghuo_zhurong",
    "左慈": "zuoci",
	"华雄": "huaxiong",
    "颜良": "yanliang",
    "文丑": "wenchou",
    "孟获": "menghuo",
    "祝融": "zhurong",
}

const ELEMENT_LABEL_KEYS := {
    "金": "element.metal",
    "木": "element.wood",
    "水": "element.water",
    "火": "element.fire",
    "土": "element.earth",
    "无": "element.无",
    "诅咒": "element.诅咒",
}

var health_bar: ProgressBar
var health_text: Label
var kill_label: Label
var gold_label: Label
var item_label: Label
var skill_bar: ProgressBar
var rage_bar: ProgressBar
var talisman_bar: ProgressBar
var skill_state: Label
var talisman_state: Label
var rage_state: Label
var skill_slot_states: Array[Label] = []
var skill_slot_bars: Array[ProgressBar] = []
var objective_label: Label
var element_label: Label
var network_label: Label
var room_chip: Panel
var room_progress_label: Label
var room_progress_hint: Label
var room_progress_bar: ProgressBar
var room_map: Control
var boss_bar: ProgressBar
var boss_label: Label
var boss_panel: Panel
var boss_portrait: TextureRect
var level_label: Label
var player_portrait: TextureRect
var player_name_label: Label
var player_role_label: Label
var downed_panel: Panel
var downed_title: Label
var downed_timer: Label
var downed_hint: Label
var downed_bar: ProgressBar
var teammate_down_panel: Panel
var teammate_down_label: Label
var subtitle_panel: Panel
var subtitle_label: Label
var hex_chip: Panel
var hex_bar: HBoxContainer
var _hex_snapshot: Array = []
var _hex_icon_nodes: Array = []
var _subtitle_time_left: float = 0.0
var _subtitle_duration: float = 3.0
var _downed_seen: Dictionary = {}
var _boss_signal_bound: Node = null
var dialogue_layer: Control = null

var objective_manager: Node = null
var point_general_platform: Node = null

var item_count: int = 0
var player: Node = null

var kill_count: int = 0
var _last_enemy_count: int = 0
var player_alive: bool = true
var player_gold: int = 0
var _network_label_timer: float = 0.0
var _returning_after_host_left: bool = false
var _room_manager: Node = null
var _downed_tracking: bool = false
var _downed_display_remaining: float = 0.0
var _downed_display_total: float = 0.0
var _last_downed_reported: float = -1.0
static var _seen_dialogue_triggers: Dictionary = {}


func _ready() -> void:
    _build_ui()
    _build_dialogue_layer()
    _update_network_label()
    _connect_players()
    get_tree().node_added.connect(_on_node_added)
    NetworkManager.host_left.connect(_on_host_left)
    NetworkManager.reconnect_failed.connect(_on_reconnect_failed)


## 剧情对白挂在独立 CanvasLayer 上，不参与 HUD 的布局与血条刷新。
## 这样房间地图、Boss 条、倒地面板都不会被对白框挤压或遮挡。
func _build_dialogue_layer() -> void:
    var layer := CanvasLayer.new()
    layer.name = "DialogueLayer"
    layer.layer = 8
    add_child(layer)
    dialogue_layer = DialogueBoxScene.instantiate() as Control
    if dialogue_layer == null:
        return
    layer.add_child(dialogue_layer)


## 关卡控制器与 Boss 出场通过这个入口播对白；trigger 缺失时播放器自行忽略。
func show_dialogue(trigger_id: String) -> void:
    if dialogue_layer == null or not is_instance_valid(dialogue_layer):
        return
    if not dialogue_layer.has_method("play"):
        return
    dialogue_layer.call("play", trigger_id)


## 每局只播一次。用 run_seed + trigger_id 作键，HUD 重建后仍然有效；
## 先确认 trigger 存在再登记，避免拼错的 id 把同名对白永久吞掉。
func show_dialogue_once(trigger_id: String, once_per_run: bool = true) -> void:
    if dialogue_layer == null or not is_instance_valid(dialogue_layer):
        return
    if not dialogue_layer.has_method("play"):
        return
    if once_per_run:
        if not DialogueDatabaseScript.has_trigger(trigger_id):
            return
        var run_seed: int = GameState.run_seed if GameState != null else 0
        var seen_key := "%d:%s" % [run_seed, trigger_id]
        if _seen_dialogue_triggers.has(seen_key):
            return
        _seen_dialogue_triggers[seen_key] = true
    dialogue_layer.call("play", trigger_id)


func is_dialogue_playing() -> bool:
    if dialogue_layer == null or not is_instance_valid(dialogue_layer):
        return false
    if not dialogue_layer.has_method("is_playing"):
        return false
    return bool(dialogue_layer.call("is_playing"))


func _build_ui() -> void:
    var legacy := get_node_or_null("MarginContainer")
    if legacy != null:
        legacy.visible = false
        legacy.queue_free()
    var root := Control.new()
    root.name = "HUDRoot"
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    UIFactory.apply_theme(root)

    # Objective header ------------------------------------------------------
    var objective_panel := _panel(root, Vector2(840, 102), Color(0.56, 0.44, 0.22, 0.9))
    _anchor(objective_panel, 0.5, 0.0, 0.5, 0.0, -420, 22, 420, 124)
    level_label = _label(objective_panel, "", 27, GOLD, Vector2(20, 8), Vector2(800, 38), HORIZONTAL_ALIGNMENT_CENTER)
    objective_label = _label(objective_panel, "", 16, PAPER, Vector2(24, 50), Vector2(792, 44), HORIZONTAL_ALIGNMENT_CENTER)
    _rule(objective_panel, Vector2(16, 94), Vector2(808, 1), Color(0.84, 0.66, 0.28, 0.55))

    # Room progress chip ----------------------------------------------------
    room_chip = _chip_panel(root, Vector2(250, 82), Color(0.56, 0.44, 0.22, 0.9))
    _anchor(room_chip, 0.0, 0.0, 0.0, 0.0, 36, 22, 286, 104)
    room_chip.visible = false
    # The chip is 250 wide and the title can reach 第 5 层 · 已探 12 间, which at
    # font 22 plus a 3px outline ran past the gold bracket and read as a clipped
    # label. 18pt with a 214px box fits every layer/room count in the campaign.
    room_progress_label = _label(room_chip, "", 18, GOLD,
        Vector2(18, 4), Vector2(214, 28), HORIZONTAL_ALIGNMENT_CENTER)
    room_progress_hint = _label(room_chip, Localization.t("hud.room_title"), 11, MUTED,
        Vector2(18, 34), Vector2(214, 16), HORIZONTAL_ALIGNMENT_CENTER)
    room_progress_bar = _bar(room_chip, Vector2(14, 56), Vector2(222, 6), GOLD_DARK, GOLD)
    room_progress_bar.max_value = 1.0
    room_progress_bar.value = 1.0

    # Branch map. Drawn as a separate panel under the chip so the player can see
    # the actual braided shape of the run instead of a linear counter.
    room_map = RoomMapPanel.new()
    room_map.name = "RoomMap"
    room_map.visible = false
    root.add_child(room_map)
    # Same 250px width as the chip above, but with an 8px gap instead of a flush
    # 2px one: at 2px the map's top border sat on the chip's gold rule and the
    # card looked sliced. 212 still clears the palisade banner below.
    _anchor(room_map, 0.0, 0.0, 0.0, 0.0, 36, 112, 286, 212)

    # Boss header -----------------------------------------------------------
    boss_panel = _chip_panel(root, Vector2(840, 78), Color(0.62, 0.18, 0.14, 0.95))
    _anchor(boss_panel, 0.5, 0.0, 0.5, 0.0, -420, 132, 420, 210)
    boss_panel.visible = false
    var portrait_frame := _chip_panel(boss_panel, Vector2(62, 62), GOLD_DARK, 8)
    portrait_frame.position = Vector2(8, 8)
    boss_portrait = TextureRect.new()
    boss_portrait.position = Vector2(10, 10)
    boss_portrait.size = Vector2(58, 58)
    boss_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    boss_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    boss_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    boss_panel.add_child(boss_portrait)
    boss_label = _label(boss_panel, "", 19, Color(1.0, 0.89, 0.72), Vector2(82, 3), Vector2(744, 28))
    boss_bar = _bar(boss_panel, Vector2(82, 34), Vector2(744, 24), BLOOD, BLOOD_LIGHT)
    boss_bar.show_percentage = true

    # Top-right counters ----------------------------------------------------
    var counter_panel := _chip_panel(root, Vector2(370, 80), Color(0.45, 0.36, 0.20, 0.9))
    _anchor(counter_panel, 1.0, 0.0, 1.0, 0.0, -406, 26, -36, 106)
    kill_label = _label(counter_panel, Localization.format("hud.kills", {"count": 0}), 18, PAPER, Vector2(14, 24), Vector2(112, 32))
    gold_label = _label(
        counter_panel,
        Localization.format("hud.gold", {"value": 0}),
        18,
        PAPER,
        Vector2(130, 24),
        Vector2(112, 32)
    )
    item_label = _label(
        counter_panel,
        Localization.format("hud.items", {"count": 0}),
        18,
        PAPER,
        Vector2(246, 24),
        Vector2(112, 32)
    )
    # The label is drawn on top of the painted camp, which is a busy sepia plate:
    # 13pt with a 3px outline turned to mush. Give it the same dark plate the
    # rest of the HUD uses and a size that survives at 1080p.
    var net_chip := _chip_panel(root, Vector2(360, 30), Color(0.45, 0.36, 0.20, 0.9))
    _anchor(net_chip, 1.0, 0.0, 1.0, 0.0, -396, 106, -36, 136)
    network_label = _label(net_chip, "", 14, MUTED, Vector2(8, 0), Vector2(344, 30), HORIZONTAL_ALIGNMENT_RIGHT)

    # Hex augments -----------------------------------------------------------
    # Permanent run icons under the network chip. Hidden until the first pick,
    # so a fresh level does not show an empty plate.
    hex_chip = _chip_panel(root, Vector2(370, 54), Color(0.42, 0.30, 0.46, 0.9))
    _anchor(hex_chip, 1.0, 0.0, 1.0, 0.0, -406, 144, -36, 198)
    hex_chip.visible = false
    _label(hex_chip, "强化", 13, MUTED, Vector2(10, 15), Vector2(42, 24))
    hex_bar = HBoxContainer.new()
    hex_bar.name = "HexBar"
    hex_bar.position = Vector2(54, 9)
    hex_bar.size = Vector2(306, 36)
    hex_bar.add_theme_constant_override("separation", 6)
    hex_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hex_chip.add_child(hex_bar)

    # Player card -----------------------------------------------------------
    var card := _panel(root, Vector2(430, 176), Color(0.52, 0.42, 0.22, 0.92))
    _anchor(card, 0.0, 1.0, 0.0, 1.0, 36, -212, 466, -36)
    var player_frame := _chip_panel(card, Vector2(104, 116), GOLD_DARK, 10)
    player_frame.position = Vector2(14, 14)
    player_portrait = TextureRect.new()
    player_portrait.position = Vector2(17, 17)
    player_portrait.size = Vector2(98, 110)
    player_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    player_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    player_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(player_portrait)
    player_name_label = _label(card, "", 27, PAPER, Vector2(132, 8), Vector2(282, 36))
    player_role_label = _label(card, "", 13, MUTED, Vector2(132, 40), Vector2(282, 20))
    health_bar = _bar(card, Vector2(132, 64), Vector2(278, 22), BLOOD, BLOOD_LIGHT)
    health_text = _label(card, "1200 / 1200", 12, PAPER, Vector2(132, 65), Vector2(278, 20), HORIZONTAL_ALIGNMENT_CENTER)
    element_label = _label(card, Localization.t("hud.element_inactive"), 13, MUTED, Vector2(132, 92), Vector2(278, 20))
    _label(card, Localization.t("hud.controls"), 12, Color(0.62, 0.60, 0.55), Vector2(132, 126), Vector2(282, 36))

    # Downed / revive overlay ----------------------------------------------
    downed_panel = _panel(root, Vector2(620, 180), Color(0.62, 0.18, 0.14, 0.96))
    _anchor(downed_panel, 0.5, 0.5, 0.5, 0.5, -310, -90, 310, 90)
    downed_panel.visible = false
    downed_title = _label(downed_panel, Localization.t("hud.downed_teammate"), 32, Color(1.0, 0.82, 0.64),
        Vector2(20, 14), Vector2(580, 48), HORIZONTAL_ALIGNMENT_CENTER)
    downed_timer = _label(downed_panel, "", 22, PAPER,
        Vector2(20, 60), Vector2(580, 30), HORIZONTAL_ALIGNMENT_CENTER)
    downed_bar = _bar(downed_panel, Vector2(80, 102), Vector2(460, 24), BLOOD, BLOOD_LIGHT)
    downed_hint = _label(downed_panel, Localization.t("hud.downed_hold_e"), 15, MUTED,
        Vector2(20, 134), Vector2(580, 30), HORIZONTAL_ALIGNMENT_CENTER)

    teammate_down_panel = _panel(root, Vector2(360, 132), Color(0.62, 0.18, 0.14, 0.92))
    _anchor(teammate_down_panel, 1.0, 0.0, 1.0, 0.0, -396, 204, -36, 336)
    teammate_down_panel.visible = false
    teammate_down_label = _label(teammate_down_panel, "", 15, Color(1.0, 0.86, 0.72),
        Vector2(14, 8), Vector2(332, 116))

    # Skill dock ------------------------------------------------------------
    var dock := Control.new()
    dock.name = "SkillDock"
    dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(dock)
    _anchor(dock, 0.5, 1.0, 0.5, 1.0, -268, -146, 268, -34)
    skill_slot_states.clear()
    skill_slot_bars.clear()
    for slot in 4:
        var state_label := _skill_slot(
            dock, Vector2(slot * 106, 0), str(slot + 1),
            Localization.format("hud.skill_slot", {"slot": slot + 1}), false
        )
        skill_slot_states.append(state_label)
        skill_slot_bars.append(
            _bar(dock, Vector2(slot * 106 + 3, 101), Vector2(88, 4), GOLD_DARK, GOLD)
        )
    skill_state = skill_slot_states[0]
    skill_bar = skill_slot_bars[0]
    rage_state = _skill_slot(dock, Vector2(424, 0), "U", Localization.t("hud.skill_rage"), true)
    talisman_state = _skill_slot(dock, Vector2(538, 0), "T", Localization.t("hud.skill_talisman"), false)
    talisman_bar = _bar(dock, Vector2(541, 101), Vector2(88, 4), JADE, Color(0.55, 0.92, 0.86))
    rage_bar = _bar(dock, Vector2(427, 101), Vector2(100, 4), Color(0.40, 0.10, 0.08), BLOOD_LIGHT)
    skill_bar.max_value = 100.0
    skill_bar.value = 100.0
    rage_bar.max_value = 100.0
    talisman_bar.max_value = 100.0
    rage_state.text = "0%"
    talisman_state.text = "0%"
    talisman_bar.visible = true
    skill_bar.visible = true
    rage_bar.visible = true

    # Event subtitles ------------------------------------------------------
    subtitle_panel = _chip_panel(root, Vector2(880, 48), Color(0.72, 0.58, 0.28, 0.95))
    _anchor(subtitle_panel, 0.5, 1.0, 0.5, 1.0, -440, -208, 440, -160)
    subtitle_panel.visible = false
    subtitle_label = _label(subtitle_panel, "", 20, Color(1.0, 0.93, 0.78),
        Vector2(16, 0), Vector2(848, 48), HORIZONTAL_ALIGNMENT_CENTER)
    subtitle_label.clip_text = true

## Shows a short text prompt for events that already have a sound cue (boss
## phase, downed, revived, death). Gated by the accessibility subtitles toggle.
func show_subtitle(text: String, duration: float = 3.0) -> void:
    if text == "" or subtitle_panel == null:
        return
    if GameSettings != null and not GameSettings.subtitles_enabled:
        subtitle_panel.visible = false
        _subtitle_time_left = 0.0
        return
    subtitle_label.text = text
    subtitle_panel.visible = true
    _subtitle_duration = maxf(duration, 0.4)
    _subtitle_time_left = _subtitle_duration

func _tick_subtitle(delta: float) -> void:
    if subtitle_panel == null or not subtitle_panel.visible:
        return
    if GameSettings != null and not GameSettings.subtitles_enabled:
        subtitle_panel.visible = false
        _subtitle_time_left = 0.0
        return
    _subtitle_time_left = maxf(_subtitle_time_left - delta, 0.0)
    if _subtitle_time_left <= 0.0:
        subtitle_panel.visible = false


func _panel(parent: Control, panel_size: Vector2, accent: Color) -> Panel:
    var panel := Panel.new()
    panel.size = panel_size
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var textured: StyleBoxTexture = UISkin.frame_style("panel", "panel_1")
    if textured != null:
        textured.texture_margin_left = 28
        textured.texture_margin_right = 28
        textured.texture_margin_top = 28
        textured.texture_margin_bottom = 28
        textured.modulate_color = Color(accent.r * 0.55 + 0.45, accent.g * 0.55 + 0.45, accent.b * 0.55 + 0.45, 1.0)
        panel.add_theme_stylebox_override("panel", textured)
        parent.add_child(panel)
        return panel
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.022, 0.030, 0.036, 0.86)
    style.border_color = accent
    style.set_border_width_all(1)
    style.set_corner_radius_all(2)
    style.shadow_color = Color(0, 0, 0, 0.45)
    style.shadow_size = 6
    panel.add_theme_stylebox_override("panel", style)
    parent.add_child(panel)
    return panel

## Same as _panel, but for chips whose rect is smaller than the 256x256 panel
## art. That art carries a ~14px black bevel plus gold corner brackets; on a
## 250x82 chip the bevel eats a fifth of the height and reads as a black slab
## sitting on the label. Small chips therefore use a flat plate with a gold
## hairline, which stays legible at any size and matches the HUD's flat bars.
func _chip_panel(parent: Control, panel_size: Vector2, accent: Color, _margin: int = 12) -> Panel:
    var panel := Panel.new()
    panel.size = panel_size
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.075, 0.055, 0.045, 0.90)
    style.border_color = Color(accent.r, accent.g, accent.b, 0.85)
    style.set_border_width_all(1)
    style.border_width_top = 2
    style.set_corner_radius_all(3)
    style.shadow_color = Color(0, 0, 0, 0.45)
    style.shadow_size = 4
    panel.add_theme_stylebox_override("panel", style)
    parent.add_child(panel)
    return panel


func _label(parent: Control, text_value: String, font_size: int, color: Color,
        pos: Vector2, size_value: Vector2, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = size_value
    label.horizontal_alignment = alignment
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.9))
    label.add_theme_constant_override("outline_size", 3)
    parent.add_child(label)
    return label


func _bar(parent: Control, pos: Vector2, bar_size: Vector2, fill: Color, edge: Color) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.position = pos
    bar.size = bar_size
    bar.show_percentage = false
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var styles := UISkin.bar_styles(1, fill, edge)
    # The 9-slice bar art carries 12px side margins. Any bar shorter than about
    # 26px therefore squeezes the end caps into each other and leaves a stray
    # bracket glyph on the right; the 6px progress and 4px dock bars both hit
    # that. Below the art's minimum height use a flat fill so thin bars stay
    # clean instead of showing a crushed cap.
    var background: StyleBox = styles["background"]
    if bar_size.y < 18.0 and background is StyleBoxTexture:
        var flat := StyleBoxFlat.new()
        flat.bg_color = Color(0.015, 0.020, 0.024, 0.92)
        flat.border_color = Color(0.16, 0.15, 0.13, 1.0)
        flat.set_border_width_all(1)
        flat.set_corner_radius_all(2)
        background = flat
    var fill_style: StyleBox = styles["fill"]
    if bar_size.y < 18.0 and fill_style is StyleBoxFlat:
        # At 4-6px the fill's 1px border is as thick as the bar itself, so the
        # leading edge reads as a bright vertical slash. Drop the border and
        # keep only the rounded corners for thin progress/dock bars.
        var thin_fill := (fill_style as StyleBoxFlat).duplicate() as StyleBoxFlat
        thin_fill.set_border_width_all(0)
        thin_fill.set_corner_radius_all(2)
        fill_style = thin_fill
    bar.add_theme_stylebox_override("background", background)
    bar.add_theme_stylebox_override("fill", fill_style)
    bar.add_theme_font_size_override("font_size", 12)
    bar.add_theme_color_override("font_color", PAPER)
    parent.add_child(bar)
    return bar


func _skill_slot(parent: Control, pos: Vector2, key: String, title: String, ultimate: bool) -> Label:
    var slot_size := Vector2(106, 108) if ultimate else Vector2(94, 108)
    var accent := Color(0.72, 0.22, 0.16, 0.95) if ultimate else GOLD_DARK
    var slot := Control.new()
    slot.name = "SkillSlot_%s" % key
    slot.size = slot_size
    slot.position = pos
    slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(slot)
    var frame := TextureRect.new()
    frame.name = "SlotFrame"
    frame.position = Vector2.ZERO
    frame.size = Vector2(slot_size.x, slot_size.x)
    frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    frame.stretch_mode = TextureRect.STRETCH_SCALE
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var frame_path := "res://assets/ui/slot/slot_%d.png" % (2 if ultimate else 1)
    if ResourceLoader.exists(frame_path):
        frame.texture = load(frame_path)
        frame.modulate = Color(1.0, 0.82, 0.74, 1.0) if ultimate else Color(1.0, 1.0, 1.0, 1.0)
    slot.add_child(frame)
    var icon := TextureRect.new()
    icon.name = "SkillIcon"
    var icon_size := slot_size.x * 0.68
    icon.position = Vector2((slot_size.x - icon_size) * 0.5, (slot_size.x - icon_size) * 0.42)
    icon.size = Vector2(icon_size, icon_size)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.texture = load(_default_skill_icon(ultimate))
    icon.modulate = Color(1.0, 0.86, 0.58, 1.0)
    slot.add_child(icon)
    var key_bg := ColorRect.new()
    key_bg.position = Vector2(2, 2)
    key_bg.size = Vector2(20, 18)
    key_bg.color = Color(0.02, 0.02, 0.02, 0.72)
    key_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    slot.add_child(key_bg)
    _label(slot, key, 12, GOLD if not ultimate else Color(1.0, 0.55, 0.40), Vector2(2, 2), Vector2(20, 18), HORIZONTAL_ALIGNMENT_CENTER)
    var caption := ColorRect.new()
    caption.name = "SkillCaption"
    caption.position = Vector2(3, slot_size.x - 30)
    caption.size = Vector2(slot_size.x - 6, 27)
    caption.color = Color(0.02, 0.02, 0.02, 0.78)
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    slot.add_child(caption)
    var title_label := _label(slot, title, 13,
        PAPER if not ultimate else Color(1.0, 0.76, 0.60),
        Vector2(0, slot_size.x - 30), Vector2(slot_size.x, 15), HORIZONTAL_ALIGNMENT_CENTER)
    title_label.name = "SkillTitle"
    var state := _label(slot, Localization.t("hud.ready"), 10, MUTED,
        Vector2(0, slot_size.x - 16), Vector2(slot_size.x, 13), HORIZONTAL_ALIGNMENT_CENTER)
    state.name = "SkillState"
    return state

func _default_skill_icon(ultimate: bool) -> String:
    if ultimate:
        return "res://assets/ui/icon/icon_ring_crest.png"
    return "res://assets/ui/icon/icon_sword_1.png"

## Maps a skill entry to one of the sliced 24 UI icons so the dock reads as art
## rather than a row of text boxes.
const SKILL_ICON_BY_KEY := {
    "sweep": "icon_sword_2",
    "charge": "icon_sword_3",
    "taunt": "icon_helmet_face",
    "recover": "icon_leaf_stem",
    "thrust": "icon_arrow_up",
    "dash": "icon_arrow_up",
    "counter": "icon_shield_round",
    "seven_in": "icon_sword_1",
    "roar": "icon_drum",
    "stomp": "icon_mountain_snow",
    "shield": "icon_shield_cross",
    "arrow_rain": "icon_bow_arrow",
    "fire_arrow": "icon_bow_arrow",
    "trap": "icon_funnel",
    "summon": "icon_scroll",
    "heal": "icon_leaf_stem",
    "wind": "icon_waves",
    "poison": "icon_leaf_stem",
    "pierce": "icon_bow_arrow",
    "rain": "icon_arrow_up",
    "aim": "icon_moon",
    "fire": "icon_flag_red",
    "formation": "icon_waves",
    "east_wind": "icon_waves",
    "meditate": "icon_moon",
    "split": "icon_sword_2",
    "bleed": "icon_sword_1",
    "execute": "icon_sword_3",
}

## Icon textures are resolved once and kept for the session. The HUD asked for the
## same handful of paths every frame; the map makes that free.
var _icon_cache: Dictionary = {}

func _cached_icon(path: String) -> Texture2D:
    if path == "":
        return null
    if _icon_cache.has(path):
        return _icon_cache[path] as Texture2D
    var texture: Texture2D = null
    if ResourceLoader.exists(path):
        texture = load(path) as Texture2D
    _icon_cache[path] = texture
    return texture

func _icon_for_skill(entry: Dictionary, ultimate: bool) -> String:
    var key := str(entry.get("key", ""))
    var icon_name := str(SKILL_ICON_BY_KEY.get(key, ""))
    if icon_name == "":
        return _default_skill_icon(ultimate)
    return "res://assets/ui/icon/%s.png" % icon_name


func _rule(parent: Control, pos: Vector2, size_value: Vector2, color: Color) -> void:
    var line := ColorRect.new()
    line.position = pos
    line.size = size_value
    line.color = color
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(line)


func _anchor(control: Control, left: float, top: float, right: float, bottom: float,
        offset_left: float, offset_top: float, offset_right: float, offset_bottom: float) -> void:
    control.anchor_left = left
    control.anchor_top = top
    control.anchor_right = right
    control.anchor_bottom = bottom
    control.offset_left = offset_left
    control.offset_top = offset_top
    control.offset_right = offset_right
    control.offset_bottom = offset_bottom


func _on_node_added(node: Node) -> void:
    if node.is_in_group("players") and node.has_signal("health_changed"):
        _connect_single_player(node)


func _connect_players() -> void:
    var players := get_tree().get_nodes_in_group("players")
    for player_node in players:
        _connect_single_player(player_node)


func _connect_single_player(player_node: Node) -> void:
    if not player_node.has_signal("health_changed"):
        return
    if player_node.has_meta("hud_connected"):
        return
    player_node.set_meta("hud_connected", true)
    player_node.health_changed.connect(_on_player_health_changed.bind(player_node))
    player_node.shield_changed.connect(_on_player_shield_changed.bind(player_node))
    player_node.died.connect(_on_player_died.bind(player_node))
    player_node.gold_changed.connect(_on_player_gold_changed.bind(player_node))
    player_node.item_acquired.connect(_on_player_item_acquired.bind(player_node))
    player_node.rage_changed.connect(_on_player_rage_changed.bind(player_node))
    if player_node.has_signal("downed_state_changed"):
        player_node.downed_state_changed.connect(
            _on_player_downed_state_changed.bind(player_node)
        )
    if player_node.has_signal("revived"):
        player_node.revived.connect(_on_player_revived.bind(player_node))
    if player_node.has_signal("owner_ready"):
        player_node.owner_ready.connect(_on_player_owner_ready.bind(player_node))
    if player_node.get("is_local_player") == true and player == null:
        player = player_node
        health_bar.max_value = player.maximum_health
        health_bar.value = player.current_health
        rage_bar.value = player.rage
        _refresh_player_identity(player)


func _refresh_player_identity(player_node: Node) -> void:
    var character_id := str(player_node.get("character_id"))
    var character := CharacterDatabase.get_character(character_id)
    player_name_label.text = Localization.t_or("character.%s.name" % character_id,
            str(character.get("name", Localization.t("hud.hero_default"))))
    var passive: Dictionary = character.get("passive", {})
    var role_text := Localization.t_or("character.%s.role" % character_id,
            str(character.get("role", "")))
    if not passive.is_empty():
        role_text = "%s · %s" % [Localization.t_or("character.%s.passive_name" % character_id,
                str(passive.get("name", ""))), role_text]
    player_role_label.text = role_text
    var portrait_name := str(PLAYER_PORTRAITS.get(character_id, "guanyu"))
    var portrait_path := "res://assets/portraits/%s.png" % portrait_name
    if ResourceLoader.exists(portrait_path):
        player_portrait.texture = load(portrait_path)
    _refresh_health_text(player_node)


func _on_player_owner_ready(is_local: bool, player_node: Node) -> void:
    if is_local:
        player = player_node
        health_bar.max_value = player.maximum_health
        health_bar.value = player.current_health
        rage_bar.value = player.rage
        _refresh_player_identity(player)


func _update_network_label() -> void:
    if not NetworkManager.is_network_active():
        var seed_value: int = GameState.run_seed if GameState != null else 0
        network_label.text = Localization.format("hud.offline_seed", {"seed": seed_value})
        return
    var role := Localization.t("hud.role_host") if NetworkManager.is_host \
        else Localization.t("hud.role_client")
    var seed_value: int = GameState.run_seed if GameState != null else 0
    var cycle_text := ""
    if GameState.cycle_count > 0:
        cycle_text = Localization.format("hud.cycle", {
            "cycle": GameState.cycle_count,
            "pct": GameState.cycle_count * 30,
        })
    network_label.text = Localization.format("hud.network", {
        "role": role,
        "peer": multiplayer.get_unique_id(),
        "online": NetworkManager.connected_players.size(),
        "seed": seed_value,
        "cycle": cycle_text,
    })


func _process(_delta: float) -> void:
    _network_label_timer -= _delta
    if _network_label_timer <= 0.0:
        _network_label_timer = 1.0
        _update_network_label()
    _refresh_room_progress()
    var enemy_count := get_tree().get_nodes_in_group("enemies").size()
    if enemy_count < _last_enemy_count:
        kill_count += _last_enemy_count - enemy_count
        kill_label.text = Localization.format("hud.kills", {"count": kill_count})
    _last_enemy_count = enemy_count
    if player != null and is_instance_valid(player) and player.has_method("get_skill_loadout"):
        var loadout: Array = player.get_skill_loadout()
        for index in skill_slot_states.size():
            if index >= loadout.size():
                continue
            var entry: Dictionary = loadout[index]
            var progress := float(entry.get("progress", 1.0))
            if index < skill_slot_bars.size():
                skill_slot_bars[index].value = progress * 100.0
            var state_label: Label = skill_slot_states[index]
            if state_label != null:
                state_label.text = Localization.t("hud.ready") \
                    if progress >= 0.999 else "%d%%" % int(progress * 100.0)
            if state_label != null and state_label.get_parent() is Control:
                var parent_slot := state_label.get_parent() as Control
                var title_label := parent_slot.get_node_or_null("SkillTitle") as Label
                if title_label != null:
                    title_label.text = str(entry.get("name", ""))
                var icon := parent_slot.get_node_or_null("SkillIcon") as TextureRect
                if icon != null:
                    var icon_path := _icon_for_skill(entry, false)
                    # This ran every frame, four times, and called both
                    # ResourceLoader.exists() and load() each time. The texture only
                    # changes when the skill does, so resolve it once and remember
                    # it on the slot.
                    if str(parent_slot.get_meta("icon_path", "")) != icon_path:
                        parent_slot.set_meta("icon_path", icon_path)
                        icon.texture = _cached_icon(icon_path)
                    icon.modulate = Color(1.0, 0.86, 0.58, 1.0) if progress >= 0.999 \
                        else Color(0.40, 0.42, 0.44, 0.9)
    elif player != null and is_instance_valid(player) and player.has_method("get_skill_progress"):
        var skill_progress: float = player.get_skill_progress()
        skill_bar.value = skill_progress * 100.0
        if skill_state != null:
            skill_state.text = Localization.t("hud.ready") \
                if skill_progress >= 0.999 else "%d%%" % int(skill_progress * 100.0)
    if player != null and is_instance_valid(player) and player.has_method("get_talisman_progress"):
        talisman_bar.value = player.get_talisman_progress() * 100.0
        if talisman_state != null:
            talisman_state.text = "%d%%" % int(player.get_talisman_progress() * 100.0)
        if not player.talisman.is_empty():
            talisman_bar.tooltip_text = Localization.format("hud.talisman_tip", {
                "name": player.talisman.get("name", "")
            })
    if player != null and is_instance_valid(player):
        var rage_value := clampi(int(player.get("rage")), 0, 100)
        rage_bar.max_value = 100.0
        rage_bar.value = float(rage_value)
        if rage_state != null:
            rage_state.text = "%d%%" % rage_value
    if player != null and is_instance_valid(player) and player.get("_item_runtime") != null:
        var runtime: Node = player.get("_item_runtime")
        var sets: Dictionary = runtime.get_active_element_sets()
        var active_names: Array[String] = []
        for element in sets.keys():
            if bool(sets[element]):
                active_names.append(Localization.t_or(
                    str(ELEMENT_LABEL_KEYS.get(str(element), "")), str(element)
                ))
        if active_names.is_empty():
            element_label.text = Localization.t("hud.element_inactive")
        else:
            var joined := "、".join(active_names)
            if Localization.current_language() == "en":
                joined = ", ".join(active_names)
            element_label.text = Localization.format("hud.element_active", {"name": joined})
    if objective_manager != null and objective_manager.has_signal("objective_progress"):
        var objective_text := str(objective_manager.get_progress_text())
        objective_label.text = objective_text if objective_text != "" else Localization.t("obj.default")
    if point_general_platform != null and is_instance_valid(point_general_platform):
        if point_general_platform.is_completed:
            objective_label.text = Localization.t("obj.rally_done")
        else:
            objective_label.text = Localization.format("obj.rally_charge", {
                "percent": int(point_general_platform.progress / 18.0 * 100.0)
            })
    _tick_subtitle(_delta)
    _refresh_hex_bar()
    _refresh_downed_overlay(_delta)

## Rebuilds the persistent augment strip only when the owned list changes.
## Reads `player.hex_ids` so it works for the local hero and for a synced
## snapshot after reconnect.
func _refresh_hex_bar() -> void:
    if hex_chip == null or hex_bar == null:
        return
    var source_player := player
    if source_player == null or not is_instance_valid(source_player):
        hex_chip.visible = false
        return
    var raw_ids = source_player.get("hex_ids")
    if not (raw_ids is Array):
        hex_chip.visible = false
        return
    var current: Array = (raw_ids as Array).duplicate()
    if current == _hex_snapshot:
        hex_chip.visible = not current.is_empty()
        return
    _hex_snapshot = current
    for child in hex_bar.get_children():
        child.queue_free()
    _hex_icon_nodes.clear()
    for raw_id in current:
        var hex_entry := HexDatabase.get_hex(str(raw_id))
        if hex_entry.is_empty():
            continue
        var frame := PanelContainer.new()
        frame.custom_minimum_size = Vector2(32, 32)
        frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var rarity := str(hex_entry.get("rarity", "silver"))
        frame.add_theme_stylebox_override(
            "panel",
            UIFactory.make_panel_style(
                Color(0.07, 0.06, 0.055, 0.96), HexDatabase.rarity_color(rarity), 2
            )
        )
        var icon := TextureRect.new()
        icon.custom_minimum_size = Vector2(24, 24)
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var icon_path := "res://assets/ui/icon/%s.png" % str(hex_entry.get("icon", "icon_scroll"))
        if ResourceLoader.exists(icon_path):
            icon.texture = load(icon_path)
        frame.add_child(icon)
        frame.tooltip_text = "%s · %s" % [
            HexDatabase.rarity_name(rarity), HexDatabase.display_name(hex_entry)
        ]
        hex_bar.add_child(frame)
        _hex_icon_nodes.append(frame)
    hex_chip.visible = not _hex_icon_nodes.is_empty()

func _room_manager_ref() -> Node:
    if _room_manager != null and is_instance_valid(_room_manager):
        return _room_manager
    var controller := get_parent()
    if controller == null:
        return null
    var rooms: Node = controller.get_node_or_null("RoomManager")
    if rooms == null:
        return null
    _room_manager = rooms
    return rooms

func _refresh_room_progress() -> void:
    var rooms := _room_manager_ref()
    if rooms == null:
        room_chip.visible = false
        if room_map != null:
            room_map.visible = false
        return
    var total := int(rooms.get("total_rooms"))
    if total <= 0:
        room_chip.visible = false
        if room_map != null:
            room_map.visible = false
        return
    var current := clampi(int(rooms.get("current_room")) + 1, 1, total)
    room_chip.visible = true
    var visited := 1
    if rooms.has_method("visited_nodes"):
        visited = maxi((rooms.call("visited_nodes") as Array).size(), 1)
    var layer := 1
    if rooms.has_method("current_node"):
        var node: Dictionary = rooms.call("current_node")
        layer = int(node.get("layer", 0)) + 1
    room_progress_label.text = Localization.format("hud.room_progress", {
        "layer": layer, "visited": visited
    })
    room_progress_bar.max_value = float(total)
    room_progress_bar.value = float(clampi(visited, 1, total))
    if bool(rooms.get("is_transitioning")):
        room_progress_hint.text = Localization.t("hud.room_door")
    elif rooms.has_method("is_last_room") and bool(rooms.call("is_last_room")):
        room_progress_hint.text = Localization.t("hud.room_last")
    elif rooms.has_method("doors_open") and int(rooms.call("doors_open")) > 0:
        room_progress_hint.text = Localization.t("hud.room_cleared")
    else:
        room_progress_hint.text = Localization.t("hud.room_title")
    _refresh_room_map(rooms)

## Keeps the branch map bound to the current room manager. The panel caches the
## node layout, so it only needs rebinding when the manager instance changes.
func _refresh_room_map(rooms: Node) -> void:
    if room_map == null or not is_instance_valid(room_map):
        return
    room_map.visible = true
    if room_map.get("rooms") != rooms:
        room_map.call("bind", rooms)

func _has_teammate() -> bool:
    for candidate in get_tree().get_nodes_in_group("players"):
        if candidate == player:
            continue
        if is_instance_valid(candidate) and not candidate.is_queued_for_deletion():
            return true
    return false

func _refresh_downed_overlay(delta: float = 0.0) -> void:
    var downed_now := player != null and is_instance_valid(player) \
        and bool(player.get("is_downed"))
    if downed_now:
        var reported := maxf(float(player.get("downed_time_left")), 0.0)
        if not _downed_tracking:
            _downed_tracking = true
            _downed_display_remaining = reported
            _downed_display_total = maxf(reported, 0.01)
            _last_downed_reported = reported
        else:
            _downed_display_remaining = maxf(_downed_display_remaining - delta, 0.0)
            if reported > _last_downed_reported + 0.001:
                _downed_display_remaining = reported
                _downed_display_total = maxf(reported, 0.01)
            elif reported < _last_downed_reported - 0.001:
                _downed_display_remaining = minf(_downed_display_remaining, reported)
            _last_downed_reported = reported
        var remaining := _downed_display_remaining
        var progress := clampf(float(player.get("revive_progress")), 0.0, 1.0)
        downed_panel.visible = true
        if _has_teammate():
            downed_title.text = Localization.t("hud.downed_teammate")
            downed_timer.text = Localization.format("hud.downed_waiting", {
                "seconds": "%.0f" % ceilf(remaining)
            })
            downed_bar.value = progress * 100.0
            downed_hint.text = Localization.format("hud.downed_reviving", {
                "percent": int(progress * 100.0)
            }) if progress > 0.0 else Localization.t("hud.downed_hold_e")
        else:
            downed_title.text = Localization.format("hud.downed_solo_title", {
                "seconds": int(ceilf(_downed_display_total))
            })
            downed_timer.text = Localization.format("hud.downed_solo_timer", {
                "seconds": "%.1f" % remaining
            })
            downed_bar.value = clampf(
                remaining / _downed_display_total * 100.0, 0.0, 100.0
            )
            downed_hint.text = Localization.t("hud.downed_solo_hint")
    else:
        _downed_tracking = false
        _downed_display_remaining = 0.0
        _downed_display_total = 0.0
        _last_downed_reported = -1.0
        downed_panel.visible = false
    var lines: Array[String] = []
    for candidate in get_tree().get_nodes_in_group("players"):
        if candidate == player or not bool(candidate.get("is_downed")):
            continue
        lines.append(Localization.format("hud.teammate_down", {
            "name": str(candidate.get("character_name")),
            "seconds": "%.0f" % ceilf(float(candidate.get("downed_time_left"))),
            "percent": int(float(candidate.get("revive_progress")) * 100.0),
        }))
    teammate_down_panel.visible = not lines.is_empty()
    teammate_down_label.text = "\n".join(lines)

func _on_player_downed_state_changed(
    is_downed: bool, _remaining: float, _progress: float, player_node: Node
) -> void:
    var was_downed := bool(_downed_seen.get(player_node, false))
    _downed_seen[player_node] = is_downed
    _refresh_downed_overlay()
    if is_downed and not was_downed:
        if player_node == player:
            var solo := not _has_teammate()
            show_subtitle(Localization.t(
                "hud.subtitle_downed_solo" if solo else "hud.subtitle_downed"
            ), 3.2)
        else:
            var who := Localization.t_or(
                "character.%s.name" % str(player_node.get("character_id")),
                str(player_node.get("character_name"))
            )
            show_subtitle(Localization.format("hud.subtitle_teammate_downed", {"name": who}), 3.2)


func setup_objective(manager: Node) -> void:
    objective_manager = manager
    manager.objective_progress.connect(_on_objective_progress)


func show_point_general(platform: Node) -> void:
    point_general_platform = platform
    if platform == null:
        objective_label.text = ""


func show_boss_bar(boss: Node) -> void:
    if boss == null or not is_instance_valid(boss):
        boss_panel.visible = false
        return
    boss_panel.visible = true
    _bind_boss_phase_signal(boss)
    boss_bar.max_value = boss.maximum_health
    boss_bar.value = boss.current_health
    var title := ""
    var config = boss.get("_config")
    if config is Dictionary:
        title = str(config.get("title", ""))
    var boss_id := str(boss.get("boss_id")) if boss.get("boss_id") != null else ""
    var boss_name := str(boss.get("boss_name"))
    if boss_id != "":
        boss_name = Localization.t_or("boss.%s.name" % boss_id, boss_name)
        title = Localization.t_or("boss.%s.title" % boss_id, title)
    boss_label.text = boss_name
    if title != "":
        boss_label.text += " · " + title
    if boss_label.text == "":
        boss_label.text = Localization.t("hud.boss_general")
    var lookup := boss_id if boss_id != "" else str(boss.get("boss_name"))
    var portrait_name := str(BOSS_PORTRAIT_NAMES.get(lookup, lookup))
    if portrait_name == "":
        portrait_name = "zhangjiao"
    var portrait_path := "res://assets/portraits/%s.png" % portrait_name
    if ResourceLoader.exists(portrait_path):
        boss_portrait.texture = load(portrait_path)

## Boss phase two is announced by a roar + screen flash; mirror it as a
## subtitle so deaf / muted players get the same warning.
func _bind_boss_phase_signal(boss: Node) -> void:
    if boss == null or _boss_signal_bound == boss:
        return
    _boss_signal_bound = boss
    if boss.has_signal("boss_phase_changed") \
            and not boss.boss_phase_changed.is_connected(_on_boss_phase_changed):
        boss.boss_phase_changed.connect(_on_boss_phase_changed)

func _on_boss_phase_changed(phase: int) -> void:
    if phase < 2:
        return
    var raw_name := boss_label.text.split(" · ")[0] if boss_label != null else ""
    var boss_id := ""
    if _boss_signal_bound != null and is_instance_valid(_boss_signal_bound):
        boss_id = str(_boss_signal_bound.get("boss_id"))
    var intro := ""
    if boss_id != "":
        raw_name = Localization.t_or("boss.%s.name" % boss_id, raw_name)
        intro = Localization.t_or("boss.%s.phase2" % boss_id, "")
    if intro == "":
        intro = Localization.t("hud.subtitle_boss_phase")
    show_subtitle("%s  ·  %s" % [raw_name, intro], 3.5)

func _on_player_revived(_health_restored: int, player_node: Node) -> void:
    if player_node == player:
        show_subtitle(Localization.t("hud.subtitle_revived"), 2.4)


func show_level_name(text: String) -> void:
    level_label.text = text
    if objective_label.text == "":
        objective_label.text = Localization.t("obj.default")


func update_boss_bar(boss: Node) -> void:
    if boss == null or not is_instance_valid(boss):
        boss_panel.visible = false
        return
    if not boss_panel.visible:
        show_boss_bar(boss)
        return
    boss_bar.max_value = boss.maximum_health
    boss_bar.value = boss.current_health


func _on_objective_progress(text: String) -> void:
    objective_label.text = text


func _on_player_rage_changed(current: int, maximum: int, player_node: Node) -> void:
    if player_node != player:
        return
    rage_bar.max_value = maximum
    rage_bar.value = current
    if rage_state != null:
        rage_state.text = "%d%%" % int(float(current) / maxf(float(maximum), 1.0) * 100.0)


func _on_player_health_changed(current: int, maximum: int, player_node: Node) -> void:
    if player_node != player:
        return
    health_bar.max_value = maximum
    health_bar.value = current
    _refresh_health_text(player_node)


func _on_player_shield_changed(_current: int, player_node: Node) -> void:
    if player_node != player:
        return
    _refresh_health_text(player_node)


func _refresh_health_text(player_node: Node) -> void:
    var shield_value := int(player_node.get("shield_points"))
    if shield_value > 0:
        health_text.text = Localization.format("hud.shield_hp", {
            "current": player_node.current_health,
            "max": player_node.maximum_health,
            "shield": shield_value,
        })
    else:
        health_text.text = "%d / %d" % [
            player_node.current_health, player_node.maximum_health
        ]


func _on_player_died(player_node: Node) -> void:
    _downed_seen[player_node] = false
    show_subtitle(Localization.t("hud.subtitle_died"), 3.0)
    if player_node != player:
        return
    health_bar.value = 0
    health_text.text = "0 / %d" % health_bar.max_value


func _on_player_gold_changed(current: int, player_node: Node) -> void:
    if player_node != player:
        return
    gold_label.text = Localization.format("hud.gold", {"value": current})
    player_gold = current


func get_result_summary() -> String:
    return Localization.format("hud.result_summary", {
        "kills": kill_count, "gold": player_gold, "items": item_count
    })


func _on_player_item_acquired(_item_id: String, item_name: String, player_node: Node) -> void:
    if player_node != player:
        return
    item_count += 1
    item_label.text = Localization.format("hud.items", {"count": item_count})
    item_label.tooltip_text = Localization.format("hud.recent_pickup", {"name": item_name})


func _on_host_left() -> void:
    var key := "hud.host_left_saved" if RunState != null and RunState.has_save() else "hud.host_left"
    _return_to_menu_after_disconnect(Localization.t(key))


func _on_reconnect_failed() -> void:
    var key := "hud.reconnect_failed"
    if RunState != null and RunState.has_save():
        key = "hud.reconnect_failed_saved"
    _return_to_menu_after_disconnect(Localization.t(key))


func _return_to_menu_after_disconnect(message: String) -> void:
    if _returning_after_host_left:
        return
    _returning_after_host_left = true
    get_tree().paused = false
    network_label.text = message.replace("\n", " ")
    var notice := _label(
        get_node("HUDRoot"),
        message,
        30,
        Color(1.0, 0.82, 0.55),
        Vector2.ZERO,
        Vector2(720, 120),
        HORIZONTAL_ALIGNMENT_CENTER
    )
    _anchor(notice, 0.5, 0.5, 0.5, 0.5, -360, -60, 360, 60)
    notice.add_theme_constant_override("outline_size", 7)
    await get_tree().create_timer(2.0).timeout
    AudioDirector.stop_music()
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
