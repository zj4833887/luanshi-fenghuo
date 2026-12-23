extends Control

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")
const ELEMENT_KEYS := {
    "金": "element.metal", "木": "element.wood", "水": "element.water",
    "火": "element.fire", "土": "element.earth", "无": "element.无",
    "诅咒": "element.诅咒",
}

const CHALLENGES := [
    {"id": "first_clear", "name": "首战告捷", "desc": "通关任意一章"},
    {"id": "three_chapters", "name": "转战三章", "desc": "通关 3 个章节"},
    {"id": "all_main_chapters", "name": "天下归心", "desc": "通关全部 5 个主线章节"},
    {"id": "slayer_100", "name": "百人斩", "desc": "单局击杀 100 名敌人"},
    {"id": "cycle_1", "name": "再入乱世", "desc": "进入轮回 1"},
    {"id": "cycle_3", "name": "百战余生", "desc": "进入轮回 3"},
    {"id": "curse_accepted", "name": "饮鸩止渴", "desc": "在血祭祭坛接受诅咒"},
]

@onready var summary_label: Label = $SummaryLabel
@onready var items_box: VBoxContainer = $Scroll/Content/ItemsColumn/ItemsBox
@onready var enemies_box: VBoxContainer = $Scroll/Content/EnemiesColumn/EnemiesBox
@onready var challenges_box: VBoxContainer = $Scroll/Content/ChallengesColumn/ChallengesBox
@onready var back_button: Button = $BackButton
@onready var title_label: Label = $Title
@onready var items_title: Label = $Scroll/Content/ItemsColumn/ItemsTitle
@onready var enemies_title: Label = $Scroll/Content/EnemiesColumn/EnemiesTitle
@onready var challenges_title: Label = $Scroll/Content/ChallengesColumn/ChallengesTitle

func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/chapter1.png", 0.86)
    back_button.pressed.connect(_on_back_pressed)
    back_button.text = Localization.t("codex.back")
    title_label.text = Localization.t("codex.title")
    items_title.text = Localization.t("codex.items_title")
    enemies_title.text = Localization.t("codex.enemies_title")
    challenges_title.text = Localization.t("codex.challenges_title")
    UIFactory.prepare_button(back_button, Vector2(240, 48))
    back_button.grab_focus()
    _add_control_hint()
    summary_label.text = Progression.get_codex_summary()
    _build_items()
    _build_enemies()
    _build_challenges()

func _add_control_hint() -> void:
    var hint := UIFactory.make_hint_label()
    hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
    hint.offset_left = -360.0
    hint.offset_top = -122.0
    hint.offset_right = 360.0
    hint.offset_bottom = -94.0
    add_child(hint)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_back_pressed()

func _build_items() -> void:
    var discovered: Array = Progression.discovered_items
    var normal_total := 0
    var normal_found := 0
    for item in ItemDatabase.ITEMS:
        if item.get("talisman", false):
            continue
        normal_total += 1
        var item_id: String = item["id"]
        var found: bool = discovered.has(item_id)
        if found:
            normal_found += 1
        var label := Label.new()
        if found:
            var element: String = str(item["element"])
            var element_text := Localization.t_or(str(ELEMENT_KEYS.get(element, "")), element)
            label.text = "%s  %s [%s]" % [
                item_id,
                Localization.data("item", item_id, "name", str(item["name"])),
                element_text,
            ]
        else:
            label.text = "%s  %s" % [item_id, Localization.t("codex.undiscovered_item")]
            label.modulate = Color(0.45, 0.45, 0.45)
        items_box.add_child(label)
    var header := Label.new()
    header.text = Localization.format("codex.items_header", {"found": normal_found, "total": normal_total})
    items_box.add_child(header)
    items_box.move_child(header, 0)

func _build_enemies() -> void:
    var enemy_names := {
        "enemy": "黄巾步兵",
        "spearman": "黄巾枪兵",
        "archer": "黄巾弓兵",
        "shieldman": "青甲盾兵",
        "warlock": "白衣术士",
        "cavalry": "西凉骑兵",
        "catapult": "霹雳投石车",
        "rattan": "藤甲蛮兵",
        "beast": "南蛮战兽",
        "general_enemy": "敌方将领",
        "boss_zhangjiao": "张角"
    }
    var discovered: Array = Progression.discovered_enemies
    var header := Label.new()
    header.text = Localization.format("codex.enemies_header", {
        "found": discovered.size(), "total": enemy_names.size()
    })
    enemies_box.add_child(header)
    for enemy_id in enemy_names.keys():
        var label := Label.new()
        if discovered.has(enemy_id):
            label.text = Localization.t_or("enemy." + str(enemy_id), str(enemy_names[enemy_id]))
        else:
            label.text = Localization.t("codex.undiscovered_enemy")
            label.modulate = Color(0.45, 0.45, 0.45)
        enemies_box.add_child(label)

func _build_challenges() -> void:
    var header := Label.new()
    header.text = Localization.t("codex.challenges_header")
    challenges_box.add_child(header)
    for challenge in CHALLENGES:
        var label := Label.new()
        var done: bool = Progression.has_challenge(challenge["id"])
        var ch_id := str(challenge["id"])
        label.text = "%s %s - %s" % [
            "✔" if done else "○",
            Localization.t_or("codex.challenge.%s.name" % ch_id, str(challenge["name"])),
            Localization.t_or("codex.challenge.%s.desc" % ch_id, str(challenge["desc"])),
        ]
        if not done:
            label.modulate = Color(0.5, 0.5, 0.5)
        challenges_box.add_child(label)
    var record := Label.new()
    record.text = Localization.format("codex.record", {
        "cycle": Progression.highest_cycle,
        "kills": Progression.best_kills,
        "chapters": Progression.cleared_chapters.size(),
    })
    challenges_box.add_child(record)
    var chapters := Label.new()
    var names: Array[String] = []
    for chapter_id in Progression.cleared_chapters:
        var chapter: Dictionary = LevelDatabase.get_chapter(chapter_id)
        names.append(Localization.t_or("chapter." + str(chapter_id), str(chapter.get("name", chapter_id))))
    chapters.text = Localization.format("codex.cleared", {
        "names": "、".join(names) if not names.is_empty() else Localization.t("codex.cleared_none")
    })
    challenges_box.add_child(chapters)

func _on_back_pressed() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
