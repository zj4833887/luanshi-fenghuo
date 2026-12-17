extends RefCounted

## Lightweight zh/en string table.
##
## We deliberately do not add an autoload (project.godot is shared ownership):
## callers preload this script and call `Localization.t(key)`. The table is
## embedded so exported builds always have strings; when `data/i18n.csv` is
## present in the editor or a loose build it is loaded on top for easy editing.

const DEFAULT_LANGUAGE := "zh"
const SUPPORTED_LANGUAGES := ["zh", "en"]
const LANGUAGE_LABELS := ["简体中文", "English"]
const CSV_PATH := "res://data/i18n.csv"

const STRINGS := {
    "menu.kicker": ["THREE KINGDOMS · CO-OP ROGUELITE", "THREE KINGDOMS · CO-OP ROGUELITE"],
    "menu.title": ["乱世烽火", "Luanshi Fenghuo"],
    "menu.subtitle": [
        "群雄逐鹿 · 四人同袍 · 以战养战",
        "Warlords rise · Four fight as one · Grow through battle"
    ],
    "menu.continue": ["继续本局", "Continue Run"],
    "menu.continue_with_run": [
        "继续本局 ｜ {chapter} · 已过 {count} 关",
        "Continue ｜ {chapter} · {count} cleared"
    ],
    "menu.single": ["单人出征", "Solo Campaign"],
    "menu.host": ["一键建房（当房主）", "Host Game"],
    "menu.steam_host": ["Steam 公开建房", "Host Public Steam Room"],
    "menu.steam_rooms": ["Steam 公开房间", "Public Steam Rooms"],
    "menu.share_title": [
        "把有内容的那行发给朋友，他点「加入房间」粘贴即可",
        "Send the filled address to a friend; they paste it into Join Room"
    ],
    "menu.share_wait": ["正在为你的房间开洞…", "Preparing your room address…"],
    "menu.share_v6_wait": ["正在检测公网 IPv6…", "Checking public IPv6…"],
    "menu.scan": ["自动找房间（同一 WiFi）", "Find Room (same Wi-Fi)"],
    "menu.address_placeholder": [
        "粘贴房主给的地址，例如 1.2.3.4:24565",
        "Paste the host address, e.g. 1.2.3.4:24565"
    ],
    "menu.join": ["加入房间", "Join Room"],
    "menu.codex": ["图鉴与战绩", "Codex & Records"],
    "menu.soul": ["魂火天赋（永久强化）", "Soul Talents (Permanent)"],
    "menu.settings": ["设置", "Settings"],
    "menu.quit": ["退出游戏", "Quit Game"],
    "menu.status": ["未连接", "Not connected"],
    "menu.info_title": ["战况简报", "Briefing"],
    "menu.info_text": [
        "7 章 · 45 关完整路线\n手柄：X 普攻 / A 跳跃 / B 冲刺 / Y 技能\nRB 大招 / LB 锦囊 / Start 暂停",
        "7 chapters · 45 stages\nGamepad: X Attack / A Jump / B Dash / Y Skill\nRB Ultimate / LB Talisman / Start Pause"
    ],
    "chapter.chapter1": ["黄巾之乱", "Yellow Turban Rebellion"],
    "chapter.chapter2": ["讨伐董卓", "Campaign Against Dong Zhuo"],
    "chapter.chapter3": ["官渡之战", "Battle of Guandu"],
    "chapter.chapter4": ["赤壁之战", "Battle of Red Cliffs"],
    "chapter.chapter5": ["入蜀北伐", "Northern Expeditions"],
    "chapter.hidden_nazhong": ["南蛮之地", "Southern Lands"],
    "chapter.hidden_beimang": ["北邙山", "Mount Beimang"],
    "settings.title": ["设 置", "OPTIONS"],
    "settings.subtitle": ["OPTIONS · 声音 / 手感 / 画面", "OPTIONS · AUDIO / FEEL / DISPLAY"],
    "settings.language": ["语言", "Language"],
    "settings.master": ["总音量", "Master Volume"],
    "settings.music": ["音乐", "Music"],
    "settings.sfx": ["音效", "Sound Effects"],
    "settings.vibration": ["手柄震动", "Gamepad Rumble"],
    "settings.fullscreen": ["全屏显示", "Fullscreen"],
    "settings.display": ["画面", "Display"],
    "settings.resolution": ["分辨率", "Resolution"],
    "settings.quality": ["画质", "Quality"],
    "settings.frame_cap": ["帧率上限", "Frame Cap"],
    "settings.accessibility": ["辅助", "Accessibility"],
    "settings.shake": ["震屏强度", "Screen Shake"],
    "settings.damage_numbers": ["伤害数字", "Damage Numbers"],
    "settings.controls": ["操作", "Controls"],
    "settings.rebind": ["自定义按键", "Rebind Keys"],
    "settings.back": ["返 回", "BACK"],
    "settings.on": ["开启", "On"],
    "settings.hint_keyboard": ["Enter 确认 · Esc 返回 · 方向键选择", "Enter Confirm · Esc Back · Arrows Navigate"],
    "settings.hint_gamepad": ["A 确认 · B 返回 · 十字键选择", "A Confirm · B Back · D-Pad Navigate"],
    "rebind.title": ["自定义按键", "Rebind Keys"],
    "rebind.hint": [
        "点击按键名后按下新按键；Esc 取消，Delete 恢复默认。",
        "Select a key, then press the new key. Esc cancels; Delete resets."
    ],
    "rebind.reset": ["恢复默认", "Reset Defaults"],
    "rebind.close": ["关 闭", "CLOSE"],
    "rebind.press_key": ["按下新按键…", "Press a key…"],
    "rebind.conflict": ["该按键已被占用，请换一个。", "That key is already in use."],
    "resolution.follow": ["跟随桌面", "Follow Desktop"],
    "quality.low": ["低（省电）", "Low (Battery Saver)"],
    "quality.medium": ["中（均衡）", "Medium (Balanced)"],
    "quality.high": ["高（最佳画面）", "High (Best Visuals)"],
    "frame_cap.format": ["{value} 帧", "{value} FPS"],
    "hud.host_left": ["房主已离开\n2 秒后返回主菜单", "Host left\nReturning to menu in 2s"],
    "hud.host_left_saved": [
        "房主已离开\n本局进度已保存，可单人继续",
        "Host left\nProgress saved — continue solo from the menu"
    ],
    "hud.reconnect_failed": [
        "与房主断开且重连失败\n2 秒后返回主菜单",
        "Disconnected and reconnection failed\nReturning to menu in 2s"
    ],
    "hud.reconnect_failed_saved": [
        "与房主断开且重连失败\n本局进度已保存，可单人继续",
        "Disconnected and reconnection failed\nProgress saved — continue solo from the menu"
    ],
    "hud.gold": ["金币: {value}", "Gold: {value}"],
    "hud.items": ["道具: {count}", "Items: {count}"],
}

static var _entries: Dictionary = {}
static var _loaded: bool = false

static func _parse_csv_line(line: String) -> Array[String]:
    var fields: Array[String] = []
    var current := ""
    var quoted := false
    var index := 0
    while index < line.length():
        var character := line[index]
        if character == "\"":
            if quoted and index + 1 < line.length() and line[index + 1] == "\"":
                current += "\""
                index += 1
            else:
                quoted = not quoted
        elif character == "," and not quoted:
            fields.append(current)
            current = ""
        else:
            current += character
        index += 1
    fields.append(current)
    return fields

static func _ensure_loaded() -> void:
    if _loaded:
        return
    _loaded = true
    _entries.clear()
    for key in STRINGS.keys():
        var pair: Array = STRINGS[key]
        _entries[str(key)] = {
            "zh": str(pair[0]) if pair.size() > 0 else str(key),
            "en": str(pair[1]) if pair.size() > 1 else str(pair[0]),
        }
    var file := FileAccess.open(CSV_PATH, FileAccess.READ)
    if file == null:
        return
    var first := true
    while not file.eof_reached():
        var line := file.get_line()
        if first:
            first = false
            continue
        if line.strip_edges() == "":
            continue
        var fields := _parse_csv_line(line)
        if fields.size() < 3:
            continue
        var key := fields[0].strip_edges()
        if key == "" or key.begins_with("#"):
            continue
        _entries[key] = {
            "zh": fields[1].replace("\\n", "\n"),
            "en": fields[2].replace("\\n", "\n"),
        }

static func reload() -> void:
    _loaded = false
    _entries.clear()
    _ensure_loaded()

static func normalize_language(language: String) -> String:
    var code := language.strip_edges().to_lower()
    if code.begins_with("en"):
        return "en"
    if code.begins_with("zh"):
        return "zh"
    return DEFAULT_LANGUAGE

static func current_language() -> String:
    var tree := Engine.get_main_loop() as SceneTree
    if tree != null and tree.root != null:
        var settings := tree.root.get_node_or_null("GameSettings")
        if settings != null:
            return normalize_language(str(settings.get("language")))
    return DEFAULT_LANGUAGE

static func translate(key: String, language: String = "") -> String:
    _ensure_loaded()
    var code := normalize_language(language) if language != "" else current_language()
    var entry = _entries.get(key)
    if entry is Dictionary:
        var value := str((entry as Dictionary).get(code, ""))
        if value != "":
            return value
        return str((entry as Dictionary).get("zh", key))
    return key

static func t(key: String) -> String:
    return translate(key)

static func format(key: String, args: Dictionary, language: String = "") -> String:
    var text := translate(key, language)
    for arg_key in args.keys():
        text = text.replace("{%s}" % str(arg_key), str(args[arg_key]))
    return text

static func has_key(key: String) -> bool:
    _ensure_loaded()
    return _entries.has(key)

static func key_count() -> int:
    _ensure_loaded()
    return _entries.size()
