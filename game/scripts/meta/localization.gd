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
const DataStrings := preload("res://game/scripts/meta/localization_data.gd")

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
    "chapter.chapter1.line": [
        "苍天已死，黄巾四起。官军溃散，唯有以刀止乱。",
        "The Han falters and the Yellow Turbans rise. With the army broken, only steel can end the chaos."
    ],
    "chapter.chapter2.line": [
        "虎牢关外落日如血，洛阳城头烽火连天。",
        "A blood-red sun sets beyond Hulao Pass while beacon fires crown Luoyang."
    ],
    "chapter.chapter3.line": [
        "官渡对峙，粮道即命脉，一炬可定北方。",
        "At Guandu the supply roads decide the war; one flame can claim the north."
    ],
    "chapter.chapter4.line": [
        "长江风急，火船顺流，赤壁一夜改写天下。",
        "Strong winds drive fire ships down the Yangtze; one night at Red Cliffs changes the realm."
    ],
    "chapter.chapter5.line": [
        "剑阁崔嵬，五丈原秋风，北伐之路无归期。",
        "Steep passes and autumn winds guard the northern expeditions with no promise of return."
    ],
    "chapter.hidden_nazhong.line": [
        "毒瘴深林，蛮兵与象阵潜伏于雾中。",
        "Poisoned mists hide warriors and war elephants deep in the southern forest."
    ],
    "chapter.hidden_beimang.line": [
        "北邙鬼火，术士与亡魂盘踞旧都。",
        "Ghost fires haunt Mount Beimang, where sorcerers and the dead hold the old capital."
    ],
    "select.title": ["选择章节", "Select Chapter"],
    "select.subtitle": ["CAMPAIGN / 逐鹿中原", "CAMPAIGN / Choose Your Path"],
    "select.cycle": ["第 {cycle} 轮 · 难度 {difficulty}", "Cycle {cycle} · Difficulty {difficulty}"],
    "select.back": ["返回武将", "Back to Heroes"],
    "select.empty": ["暂无已解锁章节", "No Chapters Unlocked"],
    "select.not_started": ["尚未启程", "Not Yet Begun"],
    "select.not_started_desc": [
        "完成前一章后可解锁新的战场。",
        "Clear the previous chapter to unlock a new battlefield."
    ],
    "select.hint": ["选择章节后进入战役地图", "Select a chapter to enter the campaign map"],
    "select.host_only": ["只有房主可以选择章节", "Only the host can select a chapter"],
    "select.cleared": ["已通关 · {count} 层", "Cleared · {count} stages"],
    "select.progress": ["进行中 · 第 {current}/{total} 层", "In progress · Stage {current}/{total}"],
    "select.layers": ["{count} 层", "{count} stages"],
    "select.stages": ["关卡：{levels}", "Stages: {levels}"],
    "difficulty.back": ["返回主菜单", "Back to Main Menu"],
    "difficulty.1.name": ["轻松", "Easy"],
    "difficulty.1.desc": ["适合首次体验 · 敌人伤害较低", "First playthrough · Lower enemy damage"],
    "difficulty.2.name": ["普通", "Normal"],
    "difficulty.2.desc": ["标准战场节奏 · 推荐 1-2 人", "Standard pace · Recommended for 1-2 players"],
    "difficulty.3.name": ["困难", "Hard"],
    "difficulty.3.desc": ["精英开始携带词缀 · 补给更少", "Affixed elites · Fewer supplies"],
    "difficulty.4.name": ["噩梦", "Nightmare"],
    "difficulty.4.desc": ["夜袭与火攻频率提升 · 敌人会追击", "More night raids and fire attacks · Enemies pursue"],
    "difficulty.5.name": ["炼狱", "Inferno"],
    "difficulty.5.desc": ["为四人队伍准备的极限战场", "The ultimate battlefield for a four-player team"],
    "difficulty.stats": [
        "敌军血量  {enemy}%\n首领血量  {boss}%\n金币收益  {gold}%",
        "Enemy HP  {enemy}%\nBoss HP  {boss}%\nGold  {gold}%"
    ],
    "difficulty.enter": ["进入战场", "Enter Battle"],
    "difficulty.replay": ["重游此难度", "Replay Difficulty"],
    "difficulty.locked": ["尚未解锁", "Locked"],
    "character.back": ["返回难度", "Back to Difficulty"],
    "character.element": ["五行 · {element}", "Element · {element}"],
    "character.hp": ["生命", "Health"],
    "character.attack": ["攻击", "Attack"],
    "character.mobility": ["机动", "Mobility"],
    "character.skill": ["【L】{skill}", "[L] {skill}"],
    "character.controls": [
        "J 普攻 · K 冲刺 · L 技能 · U 大招 · T 锦囊",
        "J Attack · K Dash · L Skill · U Ultimate · T Talisman"
    ],
    "element.metal": ["金", "Metal"],
    "element.wood": ["木", "Wood"],
    "element.water": ["水", "Water"],
    "element.fire": ["火", "Fire"],
    "element.earth": ["土", "Earth"],
    "character.guanyu.name": ["关羽", "Guan Yu"],
    "character.guanyu.role": ["近战重型", "Heavy Melee"],
    "character.guanyu.skill_name": ["青龙斩", "Green Dragon Slash"],
    "character.guanyu.skill_desc": [
        "向前挥出大范围刀势，命中积攒怒气。",
        "Sweep a wide arc forward and build rage on hit."
    ],
    "character.zhaoyun.name": ["赵云", "Zhao Yun"],
    "character.zhaoyun.role": ["近战敏捷", "Agile Melee"],
    "character.zhaoyun.skill_name": ["龙胆突", "Dragon's Courage"],
    "character.zhaoyun.skill_desc": [
        "快速突进，短时间内无视敌人碰撞。",
        "Dash forward and briefly pass through enemies."
    ],
    "character.zhangfei.name": ["张飞", "Zhang Fei"],
    "character.zhangfei.role": ["坦克", "Tank"],
    "character.zhangfei.skill_name": ["燕人咆哮", "Yan's Roar"],
    "character.zhangfei.skill_desc": [
        "震退周围敌人，并短暂降低所受伤害。",
        "Repel nearby enemies and briefly reduce incoming damage."
    ],
    "character.huangzhong.name": ["黄忠", "Huang Zhong"],
    "character.huangzhong.role": ["远程弓手", "Ranged Archer"],
    "character.huangzhong.skill_name": ["烈火箭", "Blazing Arrow"],
    "character.huangzhong.skill_desc": [
        "射出贯穿箭矢，暴击时造成额外伤害。",
        "Fire a piercing arrow that deals bonus damage on a critical hit."
    ],
    "character.zhugeliang.name": ["诸葛亮", "Zhuge Liang"],
    "character.zhugeliang.role": ["法师/军师", "Mage / Strategist"],
    "character.zhugeliang.skill_name": ["八阵图", "Eight Trigrams"],
    "character.zhugeliang.skill_desc": [
        "布下法阵，持续灼烧范围内的敌人。",
        "Deploy a formation that burns enemies within it."
    ],
    "character.huaxiong.name": ["华雄", "Hua Xiong"],
    "character.huaxiong.role": ["重装破阵", "Armored Breaker"],
    "character.huaxiong.skill_name": ["裂阵斩", "Formation Splitter"],
    "character.huaxiong.skill_desc": [
        "重刀破防，对精英与首领造成额外伤害。",
        "Break armor with a heavy blade and deal bonus damage to elites and bosses."
    ],
    "pause.title": ["暂 停", "PAUSED"],
    "pause.subtitle": ["PAUSED · 战局已冻结", "PAUSED · Battle Frozen"],
    "pause.resume": ["继续游戏", "Resume"],
    "pause.inventory": ["行 囊", "Inventory"],
    "pause.settings": ["设 置", "Options"],
    "pause.abandon": ["放弃本局", "Abandon Run"],
    "pause.menu": ["返回主菜单", "Main Menu"],
    "pause.status": ["本局：{summary} ｜ 已过 {count} 关", "Run: {summary} ｜ {count} stages cleared"],
    "result.victory": ["胜利", "Victory"],
    "result.defeat": ["失败", "Defeat"],
    "result.subtitle_victory": ["VICTORY · 破阵战报", "VICTORY · Battle Report"],
    "result.subtitle_defeat": ["DEFEAT · 折戟战报", "DEFEAT · After-Action Report"],
    "result.rewards": ["战 利 品", "SPOILS"],
    "result.empty_rewards": ["此战未获战利品", "No spoils earned this battle"],
    "result.kills": ["击杀", "Kills"],
    "result.gold": ["金币", "Gold"],
    "result.damage": ["受伤", "Damage Taken"],
    "result.time": ["用时", "Time"],
    "result.again": ["再 战", "Retry"],
    "result.map": ["返回地图", "Back to Map"],
    "result.item_fallback": ["道具", "Item"],
    "result.kicker_victory": ["VICTORY · 破 阵", "VICTORY · TRIUMPH"],
    "result.kicker_defeat": ["DEFEAT · 折 戟", "DEFEAT · BROKEN"],
    "result.title_victory": ["胜利！", "Victory!"],
    "result.title_defeat": ["战斗失败", "Defeat"],
    "result.detail_victory": ["敌军已破，烽火暂息", "The enemy is broken and the fires rest."],
    "result.detail_defeat": ["主公力竭，重整旗鼓", "The commander has fallen; rally and return."],
    "result.again_once": ["再战一次", "Retry Battle"],
    "result.map_chapter": ["返回章节地图", "Back to Campaign Map"],
    "map.title": ["战役地图", "Campaign Map"],
    "map.subtitle": ["CAMPAIGN MAP / 选择下一战", "CAMPAIGN MAP / Choose Your Next Battle"],
    "map.subtitle_run": [
        "CAMPAIGN MAP / 选择下一战 ｜ {summary}",
        "CAMPAIGN MAP / Next Battle ｜ {summary}"
    ],
    "map.back": ["返回章节", "Back to Chapters"],
    "map.locked": ["章节未解锁", "Chapter Locked"],
    "map.missing": ["未找到章节", "Chapter Not Found"],
    "map.complete": ["章节完成", "Chapter Complete"],
    "map.cycle": [" · 轮回 {cycle}", " · Cycle {cycle}"],
    "map.cleared": ["本章已通关 ｜ 可重打或进入轮回", "Chapter cleared ｜ Replay or enter a new cycle"],
    "map.seed_select": ["种子 {seed} ｜ 选择下一战", "Seed {seed} ｜ Choose your next battle"],
    "map.altared": [" ｜ 已献祭", " ｜ Sacrifice claimed"],
    "map.free_chest": [" · 免费宝箱已领取", " · Free chest claimed"],
    "map.fallback": ["祭坛层数据异常，已回退到上一层", "Invalid altar layer; returned to the previous stage"],
    "map.no_levels": ["本章暂无可进入关卡", "No playable stages in this chapter"],
    "map.cycle_button": [
        "进入轮回 +{next}（通关全部主线后解锁）",
        "Enter Cycle +{next} (unlocks after clearing the campaign)"
    ],
    "map.switch_chapter": ["切换章节（房主）", "Change Chapter (Host)"],
    "map.host_selecting": ["房主正在选择下一战", "The host is choosing the next battle"],
    "map.waiting_altar_chest": ["房主已献祭 ｜ 免费宝箱已领取 ｜ 等待房主选择下一战…", "Altar and free chest claimed ｜ Waiting for the host…"],
    "map.waiting_altar": ["房主已献祭 ｜ 等待房主选择下一战…", "Altar claimed ｜ Waiting for the host…"],
    "map.waiting_level": ["等待房主选择关卡…", "Waiting for the host to choose a stage…"],
    "map.switch_unlocked": ["切换到已解锁章节", "Switch to an Unlocked Chapter"],
    "map.status.altar_claimed": ["本章已献祭 ｜ 免费宝箱已领取", "Altar claimed ｜ Free chest claimed"],
    "map.altar_name": ["血祭祭坛", "Blood Altar"],
    "map.type.battle": ["战斗", "Battle"],
    "map.type.event": ["事件", "Event"],
    "map.type.rest": ["休整", "Rest"],
    "map.type.curse_altar": ["祭坛", "Altar"],
    "map.type.boss": ["Boss", "Boss"],
    "map.type.level": ["关卡", "Stage"],
    "map.objective.survive": ["坚守", "Survive"],
    "map.objective.defend": ["守城", "Defend"],
    "map.objective.kill_general": ["斩将", "Assassinate"],
    "map.objective.capture_flag": ["夺旗", "Capture"],
    "map.objective.escape": ["突围", "Escape"],
    "map.objective.escort": ["护送", "Escort"],
    "map.objective.burn_granary": ["焚粮", "Burn Supplies"],
    "map.objective.boss": ["讨伐", "Boss"],
    "map.objective.altar": ["献祭", "Sacrifice"],
    "map.objective_default": ["战斗", "Battle"],
    "map.card": [
        "  {icon}   {name}\n       {type} ｜ 难度 {stars} ｜ {objective}",
        "  {icon}   {name}\n       {type} ｜ Difficulty {stars} ｜ {objective}"
    ],
    "map.stage_title": ["{chapter} - 第 {layer} 层{cycle}", "{chapter} - Stage {layer}{cycle}"],
    "map.hint.survive": ["在敌潮中坚守到计时结束。", "Hold out against the enemy waves until time expires."],
    "map.hint.defend": ["守住城门，撑过进攻波次。", "Defend the gate and endure the assault."],
    "map.hint.kill_general": ["直取敌将，斩首即胜。", "Cut through to the enemy commander and defeat them."],
    "map.hint.capture_flag": ["站入旗圈完成占领。", "Stand inside the flag zone to capture it."],
    "map.hint.escape": ["在时限内抵达突围出口。", "Reach the escape point before time expires."],
    "map.hint.escort": ["护送粮车到终点，别让它被毁。", "Escort the supply cart to the goal before it is destroyed."],
    "map.hint.burn_granary": ["突入粮仓，在时限内烧毁全部粮囤。", "Break into the granary and burn every store in time."],
    "map.hint.boss": ["先完成点将充能，再讨伐关底主将。", "Charge the rally point first, then defeat the chapter boss."],
    "map.hint.altar": ["以生命为代价换取强力诅咒，Boss 前可选。", "Trade health for a powerful curse; optional before the boss."],
    "map.preview": [
        "{line}\n\n类型：{type}\n难度：{stars}\n\n{hint}\n\n操作：WASD 移动 · J 攻击 · K 冲刺 · L 技能 · U 大招 · T 锦囊 · Start 暂停",
        "{line}\n\nType: {type}\nDifficulty: {stars}\n\n{hint}\n\nControls: WASD Move · J Attack · K Dash · L Skill · U Ultimate · T Talisman · Start Pause"
    ],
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
    "settings.ui_scale": ["界面缩放", "UI Scale"],
    "settings.subtitles": ["提示字幕", "Event Subtitles"],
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
    "hud.subtitle_boss_phase": ["进入第二阶段！", "enters phase two!"],
    "hud.subtitle_downed": ["你已倒地！等待队友救援", "You are downed! Wait for a teammate to revive you."],
    "hud.subtitle_downed_solo": ["你已倒地！无人救援", "You are downed! No one can revive you."],
    "hud.subtitle_teammate_downed": ["{name} 倒地了！快去救援", "{name} is downed! Go revive them."],
    "hud.subtitle_revived": ["已被救起，重新投入战斗！", "Revived! Back in the fight!"],
    "hud.subtitle_died": ["已阵亡", "You have fallen."],
    "hud.kills": ["击杀: {count}", "Kills: {count}"],
    "hud.room_progress": ["第 {layer} 层 · 已探 {visited} 间", "Stage {layer} · {visited} explored"],
    "hud.room_door": ["穿过门 · 前往下一间", "Through the door · next room"],
    "hud.room_last": ["最后一间 · 击败敌将", "Final room · defeat the commander"],
    "hud.room_cleared": ["已肃清 · 选一扇门继续", "Cleared · pick a door to continue"],
    "hud.room_title": ["房间进度", "Room Progress"],
    "hud.skill_slot": ["技{slot}", "S{slot}"],
    "hud.skill_rage": ["绝", "ULT"],
    "hud.skill_talisman": ["囊", "TAL"],
    "hud.ready": ["就绪", "READY"],
    "hud.offline_seed": ["离线模式 · 种子 {seed}", "Offline · Seed {seed}"],
    "hud.role_host": ["房主", "Host"],
    "hud.role_client": ["客户端", "Client"],
    "hud.cycle": [" · 轮回 {cycle}（敌强度 +{pct}%）", " · Cycle {cycle} (Enemy +{pct}%)"],
    "hud.network": [
        "{role} · Peer {peer} · 在线 {online} · 种子 {seed}{cycle}",
        "{role} · Peer {peer} · Online {online} · Seed {seed}{cycle}"
    ],
    "hud.talisman_tip": ["锦囊：{name}（T 键）", "Talisman: {name} (T)"],
    "hud.element_inactive": ["五行：未激活", "Element: inactive"],
    "hud.element_active": ["五行：{name} 三件套", "Element: {name} set"],
    "hud.downed_teammate": ["倒地！等待救援", "Downed! Wait for rescue"],
    "hud.downed_waiting": ["等待救援 {seconds} 秒", "Rescue in {seconds}s"],
    "hud.downed_reviving": ["救援中 {percent}%", "Reviving {percent}%"],
    "hud.downed_hold_e": ["队友靠近后按住 E 救援", "Teammate near: hold E to revive"],
    "hud.downed_solo_title": ["倒地！单人 {seconds} 秒后阵亡", "Downed! Death in {seconds}s"],
    "hud.downed_solo_timer": ["阵亡倒计时 {seconds} 秒", "Death in {seconds}s"],
    "hud.downed_solo_hint": ["单人模式 · 无人救援", "Solo mode · no one can revive"],
    "hud.teammate_down": [
        "{name} 倒地 · 剩余 {seconds}s · 救援 {percent}%",
        "{name} down · {seconds}s left · revive {percent}%"
    ],
    "hud.shield_hp": ["{current} / {max}  ·  护体 {shield}", "{current} / {max}  ·  Guard {shield}"],
    "hud.result_summary": [
        "击杀 {kills} | 金币 {gold} | 道具 {items}",
        "Kills {kills} | Gold {gold} | Items {items}"
    ],
    "hud.recent_pickup": ["最近拾取：{name}", "Recent pickup: {name}"],
    "hud.controls": [
        "WASD 移动 · 空格 跳跃 · J 普攻 · K 冲刺",
        "WASD Move · Space Jump · J Attack · K Dash"
    ],
    "hud.hero_default": ["武将", "Hero"],
    "hud.boss_general": ["敌将", "Commander"],
    "ui.back": ["返 回", "BACK"],
    "inventory.title": ["行囊", "Inventory"],
    "inventory.subtitle": ["战利品 · 六乘四格", "Spoils · 6x4 grid"],
    "inventory.tab_close": ["Tab 关闭行囊", "Tab Close Inventory"],
    "inventory.tab_open": ["Tab 打开行囊", "Tab Open Inventory"],
    "shop.title": ["军需铺", "Quartermaster"],
    "shop.subtitle": ["Gold and steel · 三件珍品", "Gold and steel · three treasures"],
    "shop.status": ["选择一件，即刻入囊。", "Pick one to take it now."],
    "shop.buy": ["购 入", "BUY"],
    "shop.no_item": ["道具缺失", "Item missing"],
    "shop.no_gold": ["金币不足", "Not enough gold"],
    "overlay.combo": ["连击 {step}", "Combo {step}"],
    "overlay.combo_prefix": ["组合 · {name}", "Combo · {name}"],
    "overlay.wave": ["第 {index} / {total} 波", "Wave {index} / {total}"],
    "overlay.wave_clear": ["清场", "Clear"],
    "overlay.wave_general_down": ["敌将已破", "Commander down"],
    "action.move_left": ["左移", "Move Left"],
    "action.move_right": ["右移", "Move Right"],
    "action.move_up": ["上移", "Move Up"],
    "action.move_down": ["下移", "Move Down"],
    "action.jump": ["跳跃", "Jump"],
    "action.attack": ["攻击", "Attack"],
    "action.dash": ["闪避", "Dash"],
    "action.skill": ["技能", "Skill"],
    "action.ultimate": ["大招", "Ultimate"],
    "action.talisman": ["锦囊", "Talisman"],
    "action.revive": ["救援", "Revive"],
    "action.skill_1": ["技能 1", "Skill 1"],
    "action.skill_2": ["技能 2", "Skill 2"],
    "action.skill_3": ["技能 3", "Skill 3"],
    "action.skill_4": ["技能 4", "Skill 4"],
    "level_choice.wait_title": ["等待主机选择", "Waiting for host"],
    "level_choice.wait_hint": ["主机正在决定事件结果…", "The host is resolving the event…"],
    "level_choice.rest_title": ["休整营地", "Rest Camp"],
    "level_choice.altar_title": ["废弃祭坛", "Abandoned Altar"],
    "level_choice.rest_hint": ["全队回复 40% 生命，并选择一件补给", "Party heals 40% HP and picks one supply"],
    "level_choice.altar_hint": ["三选一：接受一件战利品或承受代价", "Pick one of three: take a spoil or pay the price"],
    "level_choice.heal_title": ["疗伤", "Heal"],
    "level_choice.heal_desc": ["全队回复 40% 生命", "Party heals 40% HP"],
    "level_choice.loot_fallback": ["战利品", "Spoils"],
    "level_choice.item_talisman": ["锦囊道具", "Talisman item"],
    "level_choice.item_stat": ["属性提升", "Stat boost"],
    "level_choice.option": ["{title}：{desc}", "{title}: {desc}"],
    "level_choice.effect.damage": ["攻击 +{value}", "Attack +{value}"],
    "level_choice.effect.damage_percent": ["攻击 +{value}%", "Attack +{value}%"],
    "level_choice.effect.crit_damage": ["暴击伤害 +{value}", "Crit damage +{value}"],
    "level_choice.effect.max_health": ["最大生命 +{value}", "Max HP +{value}"],
    "level_choice.effect.speed": ["移速 +{value}", "Move speed +{value}"],
    "level_choice.effect.skill_damage": ["技能伤害 +{value}", "Skill damage +{value}"],
    "level_choice.effect.heal": ["立即回复 {value} 生命", "Heal {value} HP now"],
    "level_choice.effect.heal_on_kill": ["击杀回复 {value} 生命", "Heal {value} HP on kill"],
    "level_choice.effect.regen": ["每秒回复 {value} 生命", "Regenerate {value} HP/s"],
    "level_choice.effect.kill_attack_buff": ["击杀后攻击 +{value}", "Attack +{value} after a kill"],
    "level_choice.effect.talisman_fire": ["锦囊：火计（T 键）", "Talisman: Fire (T)"],
    "level_choice.effect.talisman_dash": ["锦囊：疾行（T 键）", "Talisman: Dash (T)"],
    "level_choice.effect.talisman_heal": ["锦囊：回春（T 键）", "Talisman: Rejuvenate (T)"],
    "level_choice.effect.curse_attack_for_health": ["攻击 +{value}，最大生命 -150", "Attack +{value}, Max HP -150"],
    "level_choice.effect.curse_skill_for_health": ["技能 +{value}，最大生命 -120", "Skill +{value}, Max HP -120"],
    "level_choice.effect.curse_damage_for_speed": ["攻击 +{value}，移速 -60", "Attack +{value}, move speed -60"],
    "level_choice.effect.curse_attack_for_cooldown": ["攻击 +{value}，普攻变慢", "Attack +{value}, slower attacks"],
    "level_choice.effect.curse_health_cost_damage": ["攻击 +{value}，立即受伤 100", "Attack +{value}, take 100 damage now"],
    "reconnect.disconnected_title": ["连接中断", "Connection lost"],
    "reconnect.disconnected_body": ["正在自动重连房主…", "Reconnecting to the host…"],
    "reconnect.retrying": ["重连中 {attempt}/{max}", "Reconnecting {attempt}/{max}"],
    "reconnect.restoring": ["正在恢复战斗进度，请稍候…", "Restoring battle progress…"],
    "reconnect.failed_title": ["重连失败", "Reconnect failed"],
    "reconnect.failed_body": [
        "房主可能已离开，请返回主菜单重新加入。",
        "The host may have left. Return to the main menu and join again."
    ],
    "world.escape_exit": ["突围出口", "Escape Exit"],
    "world.castle_gate": ["城门", "Gate"],
    "result.suffix_objective": [" | 目标完成", " | Objective complete"],
    "result.suffix_choice": [" | 选择：{title}", " | Choice: {title}"],
    "result.suffix_curse": [
        " | 诅咒：{name} | 奖励宝箱已生成",
        " | Curse: {name} | Reward chest spawned"
    ],
    "result.suffix_duration": [" | 用时 {time}", " | Time {time}"],
    "hex.title": ["海克斯强化 · 三选一", "Hex Augment · Pick One"],
    "hex.subtitle": ["选择一项强化，本局永久生效", "Choose one augment — it lasts for the whole run"],
    "hex.stage_subtitle": [
        "关卡开始 · 第 {n} 次强化 · 选择后生效",
        "Stage start · Augment #{n} · Pick one to begin"
    ],
    "hex.boss_subtitle": [
        "首领战利品 · 第 {n} 次强化 · 选择后生效",
        "Boss trophy · Augment #{n} · Pick one"
    ],
    "hex.hint": ["← → 选择 · Enter / 手柄 A 确认", "← → Select · Enter / Gamepad A Confirm"],
    "hex.pick": ["选择此强化", "Choose this augment"],
    "hex.chosen": ["已获得强化：{name}", "Augment acquired: {name}"],
    "hud.subtitle_hex": ["获得海克斯强化：{name}", "Hex augment acquired: {name}"],
    "hud.subtitle_cheat_death": ["涅槃发动！原地复活", "Nirvana! Revived on the spot"],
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
    for key in DataStrings.DATA_STRINGS.keys():
        var data_pair: Array = DataStrings.DATA_STRINGS[key]
        _entries[str(key)] = {
            "zh": str(data_pair[0]) if data_pair.size() > 0 else str(key),
            "en": str(data_pair[1]) if data_pair.size() > 1 else str(data_pair[0]),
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

## Translate when the key exists, otherwise return the caller's fallback
## (usually the Chinese literal from a data table). Used for data-driven
## strings so an untranslated row never shows a raw key on screen.
static func t_or(key: String, fallback: String, language: String = "") -> String:
    _ensure_loaded()
    if _entries.has(key):
        return translate(key, language)
    return fallback

static func data(prefix: String, id: String, field: String, fallback: String = "",
        language: String = "") -> String:
    var key := "%s.%s" % [prefix, id]
    if field != "":
        key += "." + field
    return t_or(key, fallback, language)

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
