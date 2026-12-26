extends CanvasLayer

signal abandon_run_requested

const Localization := preload("res://game/scripts/meta/localization.gd")

@onready var pause_frame: Panel = $CenterContainer/PauseFrame
@onready var pause_box: VBoxContainer = $CenterContainer/PauseBox
@onready var title_label: Label = $CenterContainer/PauseBox/Title
@onready var subtitle_label: Label = $CenterContainer/PauseBox/Subtitle
@onready var resume_button: Button = $CenterContainer/PauseBox/ResumeButton
@onready var inventory_button: Button = $CenterContainer/PauseBox/InventoryButton
@onready var settings_button: Button = $CenterContainer/PauseBox/SettingsButton
@onready var abandon_button: Button = $CenterContainer/PauseBox/AbandonButton
@onready var menu_button: Button = $CenterContainer/PauseBox/MenuButton
@onready var status_label: Label = $CenterContainer/PauseBox/StatusLabel
@onready var hint_label: Label = $CenterContainer/PauseBox/HintLabel

var _paused: bool = false
var _returning_to_menu: bool = false
var _settings_panel: Control = null
var _inventory_panel: Control = null
var _submenu_open: bool = false

func _unhandled_input(event: InputEvent) -> void:
    if _submenu_open:
        return
    if _modal_panel_open():
        return
    if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
        _toggle_pause()

## Shop / inventory / settings panels pause the tree themselves. Let them own
## Escape while they are visible, otherwise the pause menu would resume the
## game underneath an open modal.
func _modal_panel_open() -> bool:
    var host := get_parent()
    if host == null:
        return false
    var inventory := host.get_node_or_null("HUD/InventoryPanel") as CanvasItem
    if inventory != null and inventory.visible:
        return true
    for child in host.get_children():
        if child == self:
            continue
        var script_path := str(child.get_script().resource_path) if child.get_script() != null else ""
        if script_path.ends_with("shop_panel.gd") or script_path.ends_with("settings_panel.gd"):
            if (child is CanvasItem and (child as CanvasItem).visible) \
                    or (child is CanvasLayer and not child.get_children().is_empty()
                    and (child.get_child(0) as CanvasItem) != null
                    and (child.get_child(0) as CanvasItem).visible):
                return true
    return false

func _toggle_pause() -> void:
    _paused = not _paused
    get_tree().paused = _paused
    visible = _paused
    if _paused:
        AudioDirector.pause_music()
        _refresh_status()
        resume_button.grab_focus()
    else:
        AudioDirector.resume_music()

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _apply_localization()
    if not GameSettings.language_changed.is_connected(_apply_localization):
        GameSettings.language_changed.connect(_apply_localization)
    resume_button.pressed.connect(_toggle_pause)
    inventory_button.pressed.connect(_on_open_inventory)
    settings_button.pressed.connect(_on_open_settings)
    abandon_button.pressed.connect(_on_abandon_run)
    menu_button.pressed.connect(_on_return_menu)
    for button in [resume_button, inventory_button, settings_button, abandon_button, menu_button]:
        button.focus_mode = Control.FOCUS_ALL
        UIFactory.prepare_button(button, Vector2(360, 56))
    UIFactory.apply_theme(pause_box)
    UIFactory.link_focus_vertical(
        [resume_button, inventory_button, settings_button, abandon_button, menu_button]
    )
    hint_label.text = UIFactory.control_hint_text()
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        pause_frame.add_theme_stylebox_override("panel", frame_style)
    else:
        pause_frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
    UIFactory.add_panel_gloss(pause_frame)
    _build_settings_panel.call_deferred()

func _apply_localization(_language: String = "") -> void:
    title_label.text = Localization.t("pause.title")
    subtitle_label.text = Localization.t("pause.subtitle")
    resume_button.text = Localization.t("pause.resume")
    inventory_button.text = Localization.t("pause.inventory")
    settings_button.text = Localization.t("pause.settings")
    abandon_button.text = Localization.t("pause.abandon")
    menu_button.text = Localization.t("pause.menu")
    hint_label.text = UIFactory.control_hint_text()
    _refresh_status()

func _build_settings_panel() -> void:
    var packed := load("res://game/scenes/ui/settings_panel.tscn") as PackedScene
    if packed == null:
        return
    _settings_panel = packed.instantiate()
    add_child(_settings_panel)
    _settings_panel.closed.connect(_on_submenu_closed)

func _refresh_status() -> void:
    if status_label == null:
        return
    if RunState != null:
        status_label.text = Localization.format("pause.status", {
            "summary": RunState.summary(),
            "count": RunState.levels_cleared
        })
    else:
        status_label.text = ""

func _on_open_inventory() -> void:
    _submenu_open = true
    var host := get_tree().current_scene
    if host == null:
        _submenu_open = false
        return
    if _inventory_panel == null or not is_instance_valid(_inventory_panel):
        _inventory_panel = host.get_node_or_null("HUD/InventoryPanel") as Control
    if _inventory_panel == null:
        var packed := load("res://game/scenes/ui/inventory_panel.tscn") as PackedScene
        if packed == null:
            _submenu_open = false
            return
        _inventory_panel = packed.instantiate()
        host.add_child(_inventory_panel)
        _inventory_panel.process_mode = Node.PROCESS_MODE_ALWAYS
    if not _inventory_panel.inventory_toggled.is_connected(_on_inventory_toggled):
        _inventory_panel.inventory_toggled.connect(_on_inventory_toggled)
    var player_node: Variant = host.get("player")
    if player_node != null and _inventory_panel.has_method("set_player"):
        _inventory_panel.set_player(player_node)
    _inventory_panel.open()

func _on_inventory_toggled(open: bool) -> void:
    if open:
        return
    _submenu_open = false
    if _paused:
        resume_button.grab_focus()

func _on_open_settings() -> void:
    _submenu_open = true
    if _settings_panel != null:
        _settings_panel.open()

func _on_submenu_closed() -> void:
    _submenu_open = false
    if _paused:
        settings_button.grab_focus()

func _on_abandon_run() -> void:
    if _returning_to_menu:
        return
    if RunState != null:
        RunState.end_run()
    _on_return_menu()

func _on_return_menu() -> void:
    if _returning_to_menu:
        return
    _returning_to_menu = true
    if RunState != null and RunState.active:
        var host := get_tree().current_scene
        if host != null and host.get("player") != null:
            RunState.snapshot_from_player(host.get("player"))
    get_tree().paused = false
    AudioDirector.stop_music()
    if NetworkManager.is_network_active():
        NetworkManager.notify_battle_leave()
    await NetworkManager.leave_game()
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
