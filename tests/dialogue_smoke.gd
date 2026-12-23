extends Node

const DialogueDatabaseScript := preload("res://game/scripts/story/dialogue_database.gd")
const DialoguePlayerScript := preload("res://game/scripts/story/dialogue_player.gd")
const DIALOGUE_SCENE := preload("res://game/scenes/story/dialogue_box.tscn")
const EXPECTED_TRIGGERS := [
    "chapter1_intro", "chapter2_intro", "chapter3_intro",
    "chapter4_intro", "chapter5_intro", "hidden_nazhong_intro",
    "hidden_beimang_intro",
    "boss_zhangjiao", "boss_lvbu", "boss_yanliang",
    "boss_menghuo", "boss_zhouyu", "boss_zuoci",
]
const BAD_LINE_STARTS := "，。！？；：、」』"

var _total: int = 0
var _failed: int = 0


func _ready() -> void:
    await get_tree().process_frame
    _check_csv_parse()
    _check_expected_triggers()
    await _check_skip()
    await _check_typewriter_progress()
    _check_punctuation_wrap()
    await _check_four_players()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)


func _check(label: String, condition: bool) -> void:
    _total += 1
    if condition:
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)


func _check_csv_parse() -> void:
    DialogueDatabaseScript.clear_cache()
    _check("csv_loads", DialogueDatabaseScript.load_database(true))
    _check("csv_no_error", DialogueDatabaseScript.get_last_error() == "")
    var ids: Array[String] = DialogueDatabaseScript.get_trigger_ids()
    _check("csv_has_at_least_7", ids.size() >= 7)
    var all_have_lines := true
    for trigger_id in ids:
        var lines: Array = DialogueDatabaseScript.get_lines(trigger_id)
        if lines.size() < 2:
            all_have_lines = false
        for line in lines:
            if str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "":
                all_have_lines = false
    _check("csv_lines_at_least_2", all_have_lines)


func _check_expected_triggers() -> void:
    for trigger_id in EXPECTED_TRIGGERS:
        _check("trigger_%s" % trigger_id, DialogueDatabaseScript.has_trigger(trigger_id))
    _check("alias_yanliang_wenchou",
        DialogueDatabaseScript.has_trigger("boss_yanliang_wenchou"))
    _check("alias_menghuo_zhurong",
        DialogueDatabaseScript.has_trigger("boss_menghuo_zhurong"))
    _check("alias_returns_lines",
        DialogueDatabaseScript.get_lines("boss_yanliang_wenchou").size() >= 2)


func _check_skip() -> void:
    var player := DIALOGUE_SCENE.instantiate()
    add_child(player)
    await get_tree().process_frame
    _check("starts_hidden", not player.visible)
    _check("play_returns_true", bool(player.play("chapter1_intro")))
    _check("play_visible", player.visible and player.is_playing())
    player.skip()
    _check("skip_ends_immediately", not player.is_playing() and not player.visible)
    player.queue_free()
    await get_tree().process_frame


func _check_typewriter_progress() -> void:
    var player := DIALOGUE_SCENE.instantiate()
    player.characters_per_second = 45.0
    add_child(player)
    await get_tree().process_frame
    player.play("boss_lvbu")
    var previous := -1.0
    var monotonic := true
    var saw_partial := false
    for _frame in 8:
        await get_tree().process_frame
        var progress := float(player.get_progress())
        if progress + 0.0001 < previous:
            monotonic = false
        if progress > 0.0 and progress < 1.0:
            saw_partial = true
        previous = progress
    _check("typewriter_progress_monotonic", monotonic)
    _check("typewriter_shows_partial_text", saw_partial)
    player.advance()
    _check("accept_completes_line", player.is_line_complete())
    var first_index: int = player.get_current_index()
    player.advance()
    _check("accept_advances_line", player.get_current_index() == first_index + 1)
    player.skip()
    player.queue_free()
    await get_tree().process_frame


func _check_punctuation_wrap() -> void:
    var sample := "苍天已死，黄天当立。黄巾贼众焚我乡里，掠我百姓。乱世之中，刀兵最无情。护住百姓，再破黄巾。"
    var wrapped: String = DialoguePlayerScript.wrap_dialogue_text(sample, 10)
    var bad_starts: Array[String] = []
    for line in wrapped.split("\n"):
        if line.is_empty():
            continue
        if BAD_LINE_STARTS.contains(line.substr(0, 1)):
            bad_starts.append(line)
    _check("punctuation_not_line_start", bad_starts.is_empty())
    var rejoined := wrapped.replace("\n", "")
    _check("wrap_keeps_all_text", rejoined == sample)
    _check("wrap_inserts_breaks", wrapped.contains("\n"))


func _check_four_players() -> void:
    var players: Array[Node] = []
    for index in 4:
        var player := DIALOGUE_SCENE.instantiate()
        add_child(player)
        players.append(player)
    await get_tree().process_frame
    var trigger_ids := ["chapter1_intro", "chapter3_intro", "chapter5_intro", "boss_zhangjiao"]
    var all_started := true
    for index in players.size():
        if not bool(players[index].play(trigger_ids[index])):
            all_started = false
    await get_tree().process_frame
    var all_alive := true
    for player in players:
        if not is_instance_valid(player) or not player.visible:
            all_alive = false
    _check("four_players_start", all_started)
    _check("four_players_survive_frame", all_alive)
    for player in players:
        player.skip()
    await get_tree().process_frame
    _check("four_players_skip", not players[0].is_playing())
    for player in players:
        player.queue_free()
    await get_tree().process_frame
