extends CanvasLayer

@onready var health_bar: ProgressBar = $MarginContainer/TopBar/HealthBar
@onready var kill_label: Label = $MarginContainer/TopBar/KillLabel
@onready var gold_label: Label = $MarginContainer/TopBar/GoldLabel
@onready var item_label: Label = $MarginContainer/TopBar/ItemLabel
@onready var skill_bar: ProgressBar = $MarginContainer/SkillBar
@onready var rage_bar: ProgressBar = $MarginContainer/RageBar
@onready var talisman_bar: ProgressBar = $MarginContainer/TalismanBar
@onready var objective_label: Label = $MarginContainer/ObjectiveLabel
@onready var element_label: Label = $MarginContainer/ElementLabel
@onready var network_label: Label = $MarginContainer/NetworkLabel
@onready var boss_bar: ProgressBar = $MarginContainer/BossBar
@onready var boss_label: Label = $MarginContainer/BossLabel
@onready var level_label: Label = $MarginContainer/LevelLabel

var objective_manager: Node = null
var point_general_platform: Node = null

var item_count: int = 0
var player: Node = null

var kill_count: int = 0
var _last_enemy_count: int = 0
var player_alive: bool = true
var player_gold: int = 0
var _network_label_timer: float = 0.0

func _ready() -> void:
    _update_network_label()
    _connect_players()
    get_tree().node_added.connect(_on_node_added)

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
    player_node.died.connect(_on_player_died.bind(player_node))
    player_node.gold_changed.connect(_on_player_gold_changed.bind(player_node))
    player_node.item_acquired.connect(_on_player_item_acquired.bind(player_node))
    player_node.rage_changed.connect(_on_player_rage_changed.bind(player_node))
    if player_node.has_signal("owner_ready"):
        player_node.owner_ready.connect(_on_player_owner_ready.bind(player_node))
    if player_node.get("is_local_player") == true and player == null:
        player = player_node
        health_bar.max_value = player.maximum_health
        health_bar.value = player.current_health
        rage_bar.value = player.rage

func _on_player_owner_ready(is_local: bool, player_node: Node) -> void:
    if is_local:
        player = player_node
        health_bar.max_value = player.maximum_health
        health_bar.value = player.current_health
        rage_bar.value = player.rage

func _update_network_label() -> void:
    if not NetworkManager.is_network_active():
        var seed_value: int = GameState.run_seed if GameState != null else 0
        network_label.text = "离线模式 | 种子 %d" % seed_value
        return
    var role := "房主" if NetworkManager.is_host else "客户端"
    var seed_value: int = GameState.run_seed if GameState != null else 0
    var cycle_text := ""
    if GameState.cycle_count > 0:
        cycle_text = " | 轮回 %d（敌强度 +%d%%）" % [
            GameState.cycle_count, GameState.cycle_count * 30
        ]
    network_label.text = "%s | Peer %d | 在线 %d | 种子 %d%s" % [
        role, multiplayer.get_unique_id(), NetworkManager.connected_players.size(),
        seed_value, cycle_text
    ]

func _process(_delta: float) -> void:
    _network_label_timer -= _delta
    if _network_label_timer <= 0.0:
        _network_label_timer = 1.0
        _update_network_label()
    var enemy_count := get_tree().get_nodes_in_group("enemies").size()
    if enemy_count < _last_enemy_count:
        kill_count += _last_enemy_count - enemy_count
        kill_label.text = "击杀: %d" % kill_count
    _last_enemy_count = enemy_count
    if player != null and is_instance_valid(player) and player.has_method("get_skill_progress"):
        skill_bar.value = player.get_skill_progress() * 100.0
    if player != null and is_instance_valid(player) and player.has_method("get_talisman_progress"):
        talisman_bar.value = player.get_talisman_progress() * 100.0
        if not player.talisman.is_empty():
            talisman_bar.tooltip_text = "锦囊：%s（T 键）" % player.talisman.get("name", "")
    if player != null and is_instance_valid(player) and player.get("_item_runtime") != null:
        var runtime: Node = player.get("_item_runtime")
        var sets: Dictionary = runtime.get_active_element_sets()
        var active_names: Array[String] = []
        for element in sets.keys():
            if bool(sets[element]):
                active_names.append(str(element))
        if active_names.is_empty():
            element_label.text = "五行：未激活"
        else:
            element_label.text = "五行：%s 三件套" % "、".join(active_names)
    if objective_manager != null and objective_manager.has_signal("objective_progress"):
        objective_label.text = objective_manager.get_progress_text()
    if point_general_platform != null and is_instance_valid(point_general_platform):
        if point_general_platform.is_completed:
            objective_label.text = "点将完成，Boss 已现身"
        else:
            objective_label.text = "点将台充能 %.0f%%（站入圈内坚守）" % (
                point_general_platform.progress / 18.0 * 100.0
            )

func setup_objective(manager: Node) -> void:
    objective_manager = manager
    manager.objective_progress.connect(_on_objective_progress)

func show_point_general(platform: Node) -> void:
    point_general_platform = platform
    if platform == null:
        objective_label.text = ""

func show_boss_bar(boss: Node) -> void:
    if boss == null or not is_instance_valid(boss):
        boss_bar.visible = false
        boss_label.visible = false
        return
    boss_bar.visible = true
    boss_label.visible = true
    boss_bar.max_value = boss.maximum_health
    boss_bar.value = boss.current_health
    boss_label.text = str(boss.get("boss_name"))

func show_level_name(text: String) -> void:
    level_label.text = text

func update_boss_bar(boss: Node) -> void:
    if boss == null or not is_instance_valid(boss):
        boss_bar.visible = false
        boss_label.visible = false
        return
    if not boss_bar.visible:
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

func _on_player_health_changed(current: int, maximum: int, player_node: Node) -> void:
    if player_node != player:
        return
    health_bar.max_value = maximum
    health_bar.value = current

func _on_player_died(player_node: Node) -> void:
    if player_node != player:
        return
    health_bar.value = 0

func _on_player_gold_changed(current: int, player_node: Node) -> void:
    if player_node != player:
        return
    gold_label.text = "金币: %d" % current
    player_gold = current

func get_result_summary() -> String:
    return "击杀 %d | 金币 %d | 道具 %d" % [kill_count, player_gold, item_count]

func _on_player_item_acquired(_item_id: String, item_name: String, player_node: Node) -> void:
    if player_node != player:
        return
    item_count += 1
    item_label.text = "道具: %d（%s）" % [item_count, item_name]
