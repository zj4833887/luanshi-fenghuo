extends Control

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

const TEST_SCENE := preload("res://game/scenes/environment/test_plain.tscn")

const CHAPTER_LINES := {
    "chapter1": "苍天已死，黄巾四起。官军溃散，唯有以刀止乱。",
    "chapter2": "虎牢关外落日如血，洛阳城头烽火连天。",
    "chapter3": "官渡对峙，粮道即命脉，一炬可定北方。",
    "chapter4": "长江风急，火船顺流，赤壁一夜改写天下。",
    "chapter5": "剑阁崔嵬，五丈原秋风，北伐之路无归期。",
    "hidden_nazhong": "毒瘴深林，蛮兵与象阵潜伏于雾中。",
    "hidden_beimang": "北邙鬼火，术士与亡魂盘踞旧都。",
}

@export var chapter_id: String = "chapter1"

var current_layer: int = 0
var _seed_rng := RandomNumberGenerator.new()
var _selection_pending: bool = false

@onready var title_label: Label = $TitleLabel
@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel
@onready var preview: TextureRect = $Preview
@onready var preview_title: Label = $PreviewTitle
@onready var preview_text: Label = $PreviewText

const TYPE_COLORS := {
    "battle": Color(0.86, 0.68, 0.27),
    "event": Color(0.22, 0.78, 0.88),
    "rest": Color(0.42, 0.72, 0.46),
    "curse_altar": Color(0.48, 0.30, 0.72),
    "boss": Color(0.82, 0.22, 0.20),
}

const OBJECTIVE_LABELS := {
    "survive": "坚守",
    "defend": "守城",
    "kill_general": "斩将",
    "capture_flag": "夺旗",
    "escape": "突围",
    "escort": "护送",
    "burn_granary": "焚粮",
    "boss": "讨伐",
    "altar": "献祭",
}

func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/%s.png" % chapter_id, 0.80)
    UIFactory.add_header(self, "战役地图", "CAMPAIGN MAP / 选择下一战")
    UIFactory.add_back_button(self, "返回章节", _on_open_chapter_selector)
    if not NetworkManager.level_selected.is_connected(_on_network_level_selected):
        NetworkManager.level_selected.connect(_on_network_level_selected)
    if not NetworkManager.chapter_selected.is_connected(_on_network_chapter_selected):
        NetworkManager.chapter_selected.connect(_on_network_chapter_selected)
    if not NetworkManager.chapter_progress_synced.is_connected(_on_chapter_progress_synced):
        NetworkManager.chapter_progress_synced.connect(_on_chapter_progress_synced)
    if not NetworkManager.run_seed_synced.is_connected(_on_run_seed_synced):
        NetworkManager.run_seed_synced.connect(_on_run_seed_synced)
    if not NetworkManager.reconnect_succeeded.is_connected(_on_reconnect_succeeded):
        NetworkManager.reconnect_succeeded.connect(_on_reconnect_succeeded)
    if GameState.run_seed == 0:
        GameState.begin_run()
    if RunState != null and not RunState.active:
        if not RunState.load_run():
            RunState.begin_run()
    if RunState != null:
        var subtitle := root_subtitle_with_run()
        var subtitle_label := get_node_or_null("Subtitle") as Label
        if subtitle_label != null:
            subtitle_label.text = subtitle
    if current_layer == 0:
        current_layer = Progression.get_chapter_layer(chapter_id)
    if current_layer >= LevelDatabase.get_chapter(chapter_id).get("layers", []).size():
        current_layer = 0
    _selection_pending = false
    _seed_rng.seed = GameState.run_seed + hash(chapter_id) + current_layer * 7919
    _show_layer()
    _broadcast_altar_state_to_clients.call_deferred()
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        _request_altar_state.call_deferred()

func root_subtitle_with_run() -> String:
    if RunState == null or not RunState.active:
        return "CAMPAIGN MAP / 选择下一战"
    return "CAMPAIGN MAP / 选择下一战 ｜ %s" % RunState.summary()

func set_chapter(value: String) -> void:
    chapter_id = value
    GameState.selected_chapter = value
    if is_inside_tree():
        current_layer = Progression.get_chapter_layer(chapter_id)
        _show_layer()

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_open_chapter_selector()

func _show_layer() -> void:
    for child in options_box.get_children():
        child.queue_free()

    if not Progression.is_chapter_unlocked(chapter_id):
        status_label.text = "章节未解锁"
        options_box.add_child(_create_chapter_switcher())
        _refresh_preview()
        return

    var chapter := LevelDatabase.get_chapter(chapter_id)
    if chapter.is_empty():
        status_label.text = "未找到章节"
        return

    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        status_label.text = _client_waiting_text()
        options_box.add_child(_create_waiting_label())
        _refresh_preview()
        return

    var layers: Array = chapter["layers"]
    if current_layer >= layers.size():
        status_label.text = "章节完成"
        _refresh_preview()
        return

    var cycle_text := ""
    if GameState.cycle_count > 0:
        cycle_text = " · 轮回 %d" % GameState.cycle_count
    if current_layer == 0 and Progression.cleared_chapters.has(chapter_id):
        status_label.text = "本章已通关 ｜ 可重打或进入轮回"
    else:
        status_label.text = "种子 %d ｜ 选择下一战" % GameState.run_seed
    title_label.text = "%s - 第 %d 层%s" % [chapter["name"], current_layer + 1, cycle_text]

    if is_altar_claimed():
        status_label.text += " ｜ 已献祭"
        if is_free_chest_claimed():
            status_label.text += " · 免费宝箱已领取"

    var cards := _build_layer_cards(current_layer)
    var has_playable := false
    for level in cards:
        if str(level.get("type", "battle")) != "curse_altar":
            has_playable = true
        options_box.add_child(_create_level_card(level))
    if not has_playable:
        # 祭坛只是 Boss 前的可选奖励，不能单独占满一层；否则会没有可进入的关卡。
        # 数据层出现“整层只有祭坛”时，回退到上一层最后一个战斗节点，避免战役地图卡死。
        var fallback_layer := current_layer - 1
        while fallback_layer >= 0:
            var fallback_levels: Array = layers[fallback_layer]
            for level in fallback_levels:
                if str(level.get("type", "battle")) != "curse_altar":
                    status_label.text = "祭坛层数据异常，已回退到上一层"
                    options_box.add_child(_create_level_card(level))
                    has_playable = true
                    break
            if has_playable:
                break
            fallback_layer -= 1
        if not has_playable:
            status_label.text = "本章暂无可进入关卡"
            _refresh_preview()
            return
    if Progression.has_challenge("all_main_chapters"):
        var cycle_button := Button.new()
        cycle_button.text = "进入轮回 +%d（通关全部主线后解锁）" % (GameState.cycle_count + 1)
        UIFactory.prepare_button(cycle_button, Vector2(780, 56))
        cycle_button.pressed.connect(_on_cycle_pressed)
        options_box.add_child(cycle_button)
    if NetworkManager.is_network_active():
        var chapter_button := Button.new()
        chapter_button.text = "切换章节（房主）"
        UIFactory.prepare_button(chapter_button, Vector2(780, 56))
        chapter_button.pressed.connect(_on_open_chapter_selector)
        options_box.add_child(chapter_button)
    _refresh_preview()
    UIFactory.focus_first(options_box)

func _build_layer_cards(layer_index: int) -> Array:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var layers: Array = chapter.get("layers", [])
    if layer_index < 0 or layer_index >= layers.size():
        return []

    var cards: Array = []
    var has_altar := false
    var has_boss := false
    for level in layers[layer_index]:
        var level_type := str(level.get("type", "battle"))
        if level_type == "curse_altar":
            has_altar = true
            if is_altar_claimed():
                continue
        if level_type == "boss":
            has_boss = true
        var card: Dictionary = level.duplicate(true)
        card["_map_layer"] = layer_index - 1 if level_type == "curse_altar" else layer_index
        cards.append(card)

    if layer_index == layers.size() - 2:
        if not has_altar and not is_altar_claimed():
            cards.append({
                "id": "%s_altar_cycle%d" % [chapter_id, GameState.cycle_count],
                "name": "血祭祭坛",
                "type": "curse_altar",
                "difficulty": 0,
                "objective": "altar",
                "_map_layer": layer_index - 1,
            })
        if not has_boss:
            var boss_level := _find_next_boss_level(layer_index + 1)
            if not boss_level.is_empty():
                cards.append(boss_level)
    return cards

func _find_next_boss_level(from_layer: int) -> Dictionary:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var layers: Array = chapter.get("layers", [])
    for layer_index in range(maxi(from_layer, 0), layers.size()):
        for level in layers[layer_index]:
            if str(level.get("type", "")) == "boss":
                var boss_level: Dictionary = level.duplicate(true)
                boss_level["_map_layer"] = layer_index
                return boss_level
    return {}

func get_layer_cards(layer_index: int) -> Array:
    return _build_layer_cards(layer_index)

func _altar_flag() -> String:
    return "altar_claimed_%s_s%d_c%d" % [chapter_id, GameState.run_seed, GameState.cycle_count]

func _altar_chest_flag() -> String:
    return "altar_chest_%s_s%d_c%d" % [chapter_id, GameState.run_seed, GameState.cycle_count]

func is_altar_claimed() -> bool:
    return Progression.has_challenge(_altar_flag())

func is_free_chest_claimed() -> bool:
    return Progression.has_challenge(_altar_chest_flag())

func _can_write_altar_state() -> bool:
    return not NetworkManager.is_network_active() or NetworkManager.is_host

func _mark_altar_reward_claimed() -> void:
    if not _can_write_altar_state():
        return
    Progression.unlock_challenge(_altar_flag())
    Progression.unlock_challenge(_altar_chest_flag())
    Progression.save_progress()

func _broadcast_altar_state_to_clients() -> void:
    if not NetworkManager.is_network_active() or not NetworkManager.is_host:
        return
    _sync_altar_state.rpc(is_altar_claimed(), is_free_chest_claimed())

func _request_altar_state() -> void:
    if not NetworkManager.is_network_active() or NetworkManager.is_host:
        return
    _server_altar_state_request.rpc_id(NetworkManager.host_peer_id())

@rpc("any_peer", "call_remote", "reliable")
func _server_altar_state_request() -> void:
    if not NetworkManager.is_network_active() or not multiplayer.is_server():
        return
    _sync_altar_state.rpc_id(
        multiplayer.get_remote_sender_id(), is_altar_claimed(), is_free_chest_claimed()
    )

@rpc("authority", "call_remote", "reliable")
func _sync_altar_state(altar_claimed: bool, chest_claimed: bool) -> void:
    if altar_claimed and not Progression.has_challenge(_altar_flag()):
        Progression.challenge_flags.append(_altar_flag())
    if chest_claimed and not Progression.has_challenge(_altar_chest_flag()):
        Progression.challenge_flags.append(_altar_chest_flag())
    if not is_inside_tree():
        return
    _show_layer()

func _create_level_card(level: Dictionary) -> Button:
    var level_type := str(level.get("type", "battle"))
    var accent: Color = TYPE_COLORS.get(level_type, UIFactory.GOLD)
    var difficulty := int(level.get("difficulty", 0))
    var objective := str(level.get("objective", "survive"))
    var button := Button.new()
    button.custom_minimum_size = Vector2(780, 76)
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_font_size_override("font_size", 22)
    button.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78))
    var stars := "★".repeat(clampi(difficulty, 0, 5)) if difficulty > 0 else "—"
    button.text = "  %s   %s\n       %s ｜ 难度 %s ｜ %s" % [
        _get_type_icon(level_type),
        str(level.get("name", "关卡")),
        _get_type_display(level_type),
        stars,
        str(OBJECTIVE_LABELS.get(objective, "战斗"))
    ]
    button.add_theme_stylebox_override("normal", UIFactory.make_card_style(accent, false))
    button.add_theme_stylebox_override("hover", UIFactory.make_card_style(accent, true))
    button.add_theme_stylebox_override("focus", UIFactory.make_card_style(accent, true))
    button.add_theme_stylebox_override("pressed", UIFactory.make_card_style(accent, true))
    button.set_meta("level_name", str(level.get("name", "")))
    button.set_meta("level_type", level_type)
    button.set_meta("level_objective", objective)
    button.set_meta("level_difficulty", difficulty)
    button.pressed.connect(_on_level_selected.bind(level))
    button.focus_entered.connect(_show_level_preview.bind(button))
    button.mouse_entered.connect(_show_level_preview.bind(button))
    UIFactory.prepare_button(button, Vector2(780, 76))
    return button

func _get_type_icon(level_type: String) -> String:
    match level_type:
        "battle": return "⚔"
        "event": return "✦"
        "rest": return "⌂"
        "curse_altar": return "☠"
        "boss": return "♛"
    return "◆"

func _show_level_preview(button: Button) -> void:
    var level_type := str(button.get_meta("level_type", "battle"))
    var objective := str(button.get_meta("level_objective", "survive"))
    var difficulty := int(button.get_meta("level_difficulty", 0))
    preview_title.text = str(button.get_meta("level_name", ""))
    var hint := ""
    match objective:
        "survive": hint = "在敌潮中坚守到计时结束。"
        "defend": hint = "守住城门，撑过进攻波次。"
        "kill_general": hint = "直取敌将，斩首即胜。"
        "capture_flag": hint = "站入旗圈完成占领。"
        "escape": hint = "在时限内抵达突围出口。"
        "escort": hint = "护送粮车到终点，别让它被毁。"
        "burn_granary": hint = "突入粮仓，在时限内烧毁全部粮囤。"
        "boss": hint = "先完成点将充能，再讨伐关底主将。"
        "altar": hint = "以生命为代价换取强力诅咒，Boss 前可选。"
    preview_text.text = "%s\n\n类型：%s\n难度：%s\n\n%s\n\n操作：WASD 移动 · J 攻击 · K 冲刺 · L 技能 · U 大招 · T 锦囊 · Start 暂停" % [
        str(CHAPTER_LINES.get(chapter_id, "")),
        _get_type_display(level_type),
        "★".repeat(clampi(difficulty, 0, 5)) if difficulty > 0 else "—",
        hint
    ]

func _refresh_preview() -> void:
    var path := UIFactory.chapter_texture(chapter_id)
    if ResourceLoader.exists(path):
        preview.texture = load(path)
    var chapter := LevelDatabase.get_chapter(chapter_id)
    if preview_title.text == "":
        preview_title.text = str(chapter.get("name", ""))
    if preview_text.text == "":
        preview_text.text = str(CHAPTER_LINES.get(chapter_id, ""))

func _create_waiting_label() -> Label:
    var label := Label.new()
    label.text = "房主正在选择下一战"
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label

func _client_waiting_text() -> String:
    if is_altar_claimed():
        if is_free_chest_claimed():
            return "房主已献祭 ｜ 免费宝箱已领取 ｜ 等待房主选择下一战…"
        return "房主已献祭 ｜ 等待房主选择下一战…"
    return "等待房主选择关卡…"

func _create_chapter_switcher() -> Button:
    var button := Button.new()
    button.text = "切换到已解锁章节"
    button.pressed.connect(_on_open_chapter_selector)
    return button

func _on_open_chapter_selector() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        return
    get_tree().change_scene_to_file("res://game/scenes/menus/chapter_select.tscn")

func _get_type_display(type: String) -> String:
    match type:
        "battle": return "战斗"
        "event": return "事件"
        "rest": return "休整"
        "curse_altar": return "祭坛"
        "boss": return "Boss"
    return "关卡"

func _on_level_selected(level: Dictionary) -> void:
    if _selection_pending:
        return
    if str(level.get("type", "battle")) == "curse_altar" and is_altar_claimed():
        status_label.text = "本章已献祭 ｜ 免费宝箱已领取"
        return
    _selection_pending = true
    var config := prepare_level_launch(level)
    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            NetworkManager.broadcast_level_selection(config)
            _start_level.call_deferred(config)
        return
    _start_level(config)

func prepare_level_launch(level: Dictionary) -> Dictionary:
    var config := build_level_config(level)
    if str(level.get("type", "battle")) == "curse_altar":
        if is_altar_claimed():
            config["already_claimed"] = true
            return config
        _mark_altar_reward_claimed()
    return config

func build_level_config(level: Dictionary) -> Dictionary:
    return {
        "level_id": str(level["id"]),
        "level_type": str(level["type"]),
        "chapter_id": chapter_id,
        "objective_type": str(level.get("objective", "survive")),
        "difficulty": GameState.selected_difficulty,
        "is_boss_level": level["type"] == "boss",
        "is_curse_altar": level["type"] == "curse_altar",
        "selected_character": GameState.selected_character,
        "run_seed": GameState.run_seed,
        "cycle_count": GameState.cycle_count,
        "map_layer": int(level.get("_map_layer", current_layer))
    }

func _on_network_level_selected(config: Dictionary) -> void:
    _start_level(config)

func _on_network_chapter_selected(next_chapter: String) -> void:
    if NetworkManager.is_host or next_chapter == chapter_id:
        return
    set_chapter(next_chapter)
    current_layer = Progression.get_chapter_layer(chapter_id)
    _show_layer()

func _on_chapter_progress_synced(synced_chapter: String, layer: int) -> void:
    if NetworkManager.is_host or synced_chapter != chapter_id:
        return
    current_layer = layer
    _show_layer()

func _on_run_seed_synced(_seed_value: int, _cycle: int) -> void:
    if NetworkManager.is_host:
        return
    Progression.chapter_layer_progress.clear()
    current_layer = 0
    _show_layer()

func _on_reconnect_succeeded() -> void:
    if NetworkManager.is_host:
        return
    _selection_pending = false
    current_layer = Progression.get_chapter_layer(chapter_id)
    _show_layer()

func _start_level(config: Dictionary) -> void:
    var instance := TEST_SCENE.instantiate()
    instance.set("level_id", config["level_id"])
    instance.set("level_type", str(config.get("level_type", "battle")))
    instance.set("chapter_id", config["chapter_id"])
    instance.set("objective_type", config["objective_type"])
    instance.set("difficulty", config["difficulty"])
    instance.set("is_boss_level", config["is_boss_level"])
    instance.set("is_curse_altar", config["is_curse_altar"])
    instance.set("selected_character", config["selected_character"])
    instance.set("run_seed", config["run_seed"])
    instance.set("cycle_count", config["cycle_count"])
    instance.set("map_layer", config["map_layer"])
    instance.set("return_map_path", scene_file_path)
    GameState.run_seed = instance.get("run_seed")
    GameState.cycle_count = instance.get("cycle_count")
    var previous := get_tree().current_scene
    get_tree().root.add_child(instance)
    get_tree().current_scene = instance
    if previous != null and is_instance_valid(previous):
        previous.queue_free()

func _on_curse_altar_selected() -> void:
    if _selection_pending:
        return
    if is_altar_claimed():
        status_label.text = "本章已献祭 ｜ 免费宝箱已领取"
        return
    _selection_pending = true
    _mark_altar_reward_claimed()
    var config := {
        "level_id": "%s_altar_cycle%d" % [chapter_id, GameState.cycle_count],
        "level_type": "curse_altar",
        "chapter_id": chapter_id,
        "objective_type": "altar",
        "difficulty": GameState.selected_difficulty,
        "is_boss_level": false,
        "is_curse_altar": true,
        "selected_character": GameState.selected_character,
        "run_seed": GameState.run_seed,
        "cycle_count": GameState.cycle_count,
        "map_layer": current_layer - 1
    }
    if NetworkManager.is_network_active():
        if NetworkManager.is_host:
            NetworkManager.broadcast_level_selection(config)
            _start_level.call_deferred(config)
        return
    _start_level(config)

func _on_cycle_pressed() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        return
    GameState.next_cycle()
    NetworkManager.sync_run_seed(GameState.run_seed, GameState.cycle_count)
    Progression.reset_chapter_layers()
    Progression.unlock_challenge("cycle_%d" % GameState.cycle_count)
    Progression.save_progress()
    current_layer = 0
    _show_layer()
