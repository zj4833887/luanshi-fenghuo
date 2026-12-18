extends Control

const CAMPAIGN_MAP_SCENE := preload("res://game/scenes/menus/campaign_map.tscn")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel
@onready var preview: TextureRect = $Preview
@onready var preview_title: Label = $PreviewTitle
@onready var preview_text: Label = $PreviewText

func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/chapter1.png", 0.72)
    UIFactory.add_header(self, Localization.t("select.title"), Localization.t("select.subtitle"))
    UIFactory.add_corner_mark(self, Localization.format("select.cycle", {
        "cycle": GameState.cycle_count + 1,
        "difficulty": GameState.selected_difficulty
    }))
    var back_button := UIFactory.add_back_button(
        self, Localization.t("select.back"), _on_back_pressed
    )
    _add_control_hint()

    var first_button: Button = null
    var chapter_buttons: Array[Control] = []
    var unlocked_count := 0
    for chapter_id in LevelDatabase.get_chapter_ids():
        if not Progression.is_chapter_unlocked(chapter_id):
            continue
        unlocked_count += 1
        var chapter := LevelDatabase.get_chapter(chapter_id)
        var button := Button.new()
        button.text = "%s   %s" % [
            _chapter_name(chapter_id, chapter), _chapter_subtitle(chapter_id)
        ]
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 23)
        button.set_meta("chapter_id", chapter_id)
        UIFactory.prepare_button(button, Vector2(520, 62))
        button.pressed.connect(_on_chapter_selected.bind(chapter_id))
        button.focus_entered.connect(_show_preview.bind(chapter_id))
        button.mouse_entered.connect(_show_preview.bind(chapter_id))
        options_box.add_child(button)
        chapter_buttons.append(button)
        if first_button == null:
            first_button = button
    chapter_buttons.append(back_button)
    UIFactory.link_focus_vertical(chapter_buttons)
    if unlocked_count == 0:
        status_label.text = Localization.t("select.empty")
        preview_title.text = Localization.t("select.not_started")
        preview_text.text = Localization.t("select.not_started_desc")
    else:
        status_label.text = Localization.t("select.hint")
        first_button.grab_focus()
        _show_preview(str(first_button.get_meta("chapter_id")))

func _add_control_hint() -> void:
    var hint := UIFactory.make_hint_label()
    hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    hint.offset_left = -720.0
    hint.offset_top = -74.0
    hint.offset_right = -96.0
    hint.offset_bottom = -42.0
    add_child(hint)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_back_pressed()

func _chapter_subtitle(chapter_id: String) -> String:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var layers: Array = chapter.get("layers", [])
    var cleared := int(Progression.get_chapter_layer(chapter_id))
    if Progression.cleared_chapters.has(chapter_id):
        return Localization.format("select.cleared", {"count": layers.size()})
    if cleared > 0:
        return Localization.format("select.progress", {
            "current": mini(cleared + 1, layers.size()),
            "total": layers.size()
        })
    return Localization.format("select.layers", {"count": layers.size()})

func _show_preview(chapter_id: String) -> void:
    if not Progression.is_chapter_unlocked(chapter_id):
        return
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var path := UIFactory.chapter_texture(chapter_id)
    if ResourceLoader.exists(path):
        preview.texture = load(path)
    preview_title.text = _chapter_name(chapter_id, chapter)
    var level_names: Array[String] = []
    for layer in chapter.get("layers", []):
        for level in layer:
            level_names.append(str(level.get("name", "")))
    preview_text.text = "%s\n\n%s" % [
        Localization.t("chapter.%s.line" % chapter_id),
        Localization.format("select.stages", {"levels": " · ".join(level_names)})
    ]

func _on_chapter_selected(chapter_id: String) -> void:
    GameState.selected_chapter = chapter_id
    if NetworkManager.is_network_active():
        if not NetworkManager.is_host:
            status_label.text = Localization.t("select.host_only")
            return
        NetworkManager.broadcast_chapter_selection(chapter_id)
    UIFactory.play_confirm()
    var map := CAMPAIGN_MAP_SCENE.instantiate()
    if map.has_method("set_chapter"):
        map.set_chapter(chapter_id)
    else:
        map.set("chapter_id", chapter_id)
    get_tree().root.add_child(map)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = map

func _on_back_pressed() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/character_select.tscn")

func _chapter_name(chapter_id: String, chapter: Dictionary) -> String:
    var key := "chapter.%s" % chapter_id
    if Localization.has_key(key):
        return Localization.t(key)
    return str(chapter.get("name", chapter_id))
