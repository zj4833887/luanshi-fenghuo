# PROGRESS — 乱世烽火

> 最后更新：2026-12-05，代码提交 `af8b370` 之后。
> 本文件记录**当前真实状态**；细节以代码和 `tests/` 里的冒烟结果为准。
> `docs/` 下部分旧文档（如 `docs/status-report.md` 的“主要缺口”章节）已滞后，
> 提到“倒地救援未实现”“2.5D 未接主线”的地方不要再照做。

## 1. 这个游戏是什么

三国题材的 **2D 横版 + 纵深走位（2.5D）合作肉鸽动作游戏**。

- 1–4 人局域网联机，ENet 主机权威（Host 模拟敌人与结算，客户端只发输入）。
- 7 章 25 关：5 章主线 + 2 章隐藏支线，分支选关。
- 6 名可选武将（关羽/赵云/张飞/黄忠/诸葛亮/华佗），每人一套技能表。
- 10 个 Boss（含双人 Boss 拆分为颜良、文丑、孟获、祝融）。
- 局内金币、商店、宝箱、赌坊、丹炉、神龛、血祭祭坛；局外章节解锁与难度。
- 目标机制：坚守、守城、斩将、夺旗、突围、护送、焚粮、Boss、血祭。

## 2. 技术栈

| 项 | 选择 |
| --- | --- |
| 引擎 | **Godot 4.2.2 stable**（锁定，不转 Unity、不升 4.3+） |
| 语言 | GDScript（4 空格缩进，静态类型优先） |
| 渲染 | Forward Mobile / Vulkan |
| 联机 | Godot 内置 ENet，主机权威 |
| 素材工具 | Python + Pillow（`tools/*.py`） |
| 测试 | GDScript 冒烟场景 + PowerShell 双进程脚本 |
| 打包 | `export_presets.cfg`（`Windows Desktop` / `Windows Debug`） |

自动加载（`project.godot`）：
`NetworkManager`、`BattleAuthority`、`CombatEventBus`、`GameState`、
`Progression`、`GameSettings`、`RunState`、`InputSetup`、`AudioDirector`。

主场景：`game/scenes/menus/main_menu.tscn`。

## 3. 目录结构

```
DY/luanshi-fenghuo/
├─ game/
│  ├─ scripts/
│  │  ├─ player.gd                  # 玩家移动/攻击/翻滚/纵深判定
│  │  ├─ game_hud.gd                # 战斗 HUD（血条/技能/道具/队友）
│  │  ├─ enemy.gd / archer.gd ...   # 兵种
│  │  ├─ characters/                # character_database.gd、hero_traits.gd
│  │  ├─ combat/                    # 动画、事件总线、顿帧、道具运行时
│  │  ├─ campaign/                  # level_database、boss_database、房间图
│  │  ├─ environment/               # 背景层、房间、光照、章节机制
│  │  ├─ enemies/                   # Boss 通用逻辑、词缀
│  │  ├─ network/                   # network_manager、battle_authority、大厅
│  │  ├─ objectives/                # 目标管理器与护送/焚粮/祭坛
│  │  ├─ ui/                        # 设置、背包、商店、暂停、结算
│  │  └─ meta/                      # 存档、设置、局内状态
│  └─ scenes/                       # 与 scripts 对应的场景（menus/enemies/ui/…）
├─ assets/
│  ├─ actors/bosses/<id>/           # 9 套 Boss 18 帧序列 + 条带
│  ├─ actors/*_yellow.png           # 杂兵整版条带（18 格单行）
│  ├─ backgrounds/                  # 章节背景 + layers/ 五层视差
│  ├─ portraits/                    # 头像
│  ├─ ui/                           # 面板、图标、HUD 切件
│  └─ audio/                        # 105 个采样音效（wav/ogg）
├─ data/                            # items.csv、skills.csv、dialogue.csv
├─ tests/                           # 92 个冒烟场景（*.tscn + *.gd）
├─ tools/                           # 切图/背景/头像等素材管线
├─ art_incoming/                    # 画师原始投放（大图不入库，见 .gitignore）
├─ docs/                            # 设计、状态、美术需求、交接文档
└─ export_presets.cfg               # Windows 导出配置
```

## 4. 已经完成的功能

### 4.1 战斗与操作

- 2.5D 八方向走位：上下移动改变纵深，普攻按纵深容差判定；脚底阴影、
  远层角色缩放，视觉上不再“漂浮”（`game/scripts/player.gd`、
  `game/scripts/environment/depth_floor.gd`）。
- 输入手感：跳跃缓冲 0.12s、土狼时间 0.10s、可变跳高、普攻缓冲 0.18s、
  冲刺/翻滚缓冲 0.15s（`game/scripts/input_setup.gd`）。
- 打击感：顿帧（`game/scripts/combat/hit_stop_restorer.gd`）、震屏、
  受击闪白/色差、伤害数字（`game/scripts/damage_number.gd`）、
  命中/死亡特效（`hit_effect.gd`、`death_effect.gd`）。
- 相机 trauma 震屏、朝向 look-ahead、受击/暴击/大招 zoom punch。
- 手柄映射 + 震动（`input_setup.gd`，`tests/gamepad_binding_smoke.tscn`）。

### 4.2 角色与技能

- 6 名武将数值与技能：`game/scripts/characters/character_database.gd`。
- 技能表 `data/skills.csv`：每人 6 行——被动 / 普攻 / 技能 / 位移 / 大招 / 变体。
- 被动与特质：`game/scripts/characters/hero_traits.gd`、`hero_trait_host.gd`。
- 动作资源加载：`game/scripts/combat/hero_action_loader.gd`。
- 验证：`tests/hero_roster_smoke.tscn` 60/0、`hero_actions_smoke.tscn` 360/0、
  `hero_traits_smoke.tscn`、`skills_smoke.tscn`。

### 4.3 关卡、房间与目标

- 7 章 25 关：`game/scripts/campaign/level_database.gd`。
- **房间制**（一张图一个房间、门与房间切换）：`room_graph.gd`、
  `game/scripts/environment/room_manager.gd`、`room_door.gd`、`room_map_panel.gd`，
  测试 `room_mode_smoke.tscn`、`room_route_smoke.tscn`、`room_rewards_smoke.tscn`。
- 分支选关：`campaign_map.gd`、`level_choice.gd`。
- 目标：`objective_manager.gd` + 护送 `escort_objective.gd`、焚粮
  `burn_granary_objective.gd`、血祭 `curse_altar.gd`、斩将平台
  `point_general_platform.gd`。
- 章节机制已落地六个：火攻蔓延 `fire_spread.gd`、夜袭视野 `night_vision.gd`、
  风向 `wind_zone.gd`、毒瘴 `poison_zone.gd`、攻城齐射 `siege_barrage.gd`、
  冰霜场 `frost_field.gd`，由 `chapter_mechanics.gd` 挂到关卡；
  测试 `chapter_mechanics_smoke.tscn`。

### 4.4 敌人与 Boss

- 兵种：步兵 `enemy.gd`、弓手 `archer.gd`、枪兵 `spearman.gd`、
  盾兵 `shieldman.gd`、骑兵 `cavalry.gd`、术士 `warlock.gd`、
  藤甲兵 `rattan.gd`、猛兽 `beast.gd`、投石车 `catapult.gd` + `boulder.gd`。
- 精英词缀：护盾池、狂暴二阶段、召唤、火矢（`game/scripts/enemies/enemy_affix.gd`）。
- 10 个 Boss：`campaign/boss_database.gd`、`enemies/boss_generic.gd`、
  `enemies/boss_zhangjiao.gd`；每个 Boss 有 7 招、0.6–0.9s 地面预警、
  二阶段表现（`boss_visual_state.gd`）。
- Boss 正式序列帧：`assets/actors/bosses/` 下 9 个目录（双人 Boss 已拆分）。

### 4.5 道具与经济

- 道具定义 `game/scripts/item_database.gd`，数据表 `data/items.csv`
  （五行 / 遗物 / 诅咒 / 锦囊）。
- 运行时效果与协同：`game/scripts/combat/item_runtime.gd`，
  8 组五行协同，测试 `synergy_smoke.tscn`、`relic_smoke.tscn`。
- 商店 / 背包 / 宝箱 / 祭坛：`ui/shop_panel.gd`、`ui/inventory_panel.gd`、
  `chest.gd`、`objectives/curse_altar.gd`。

### 4.6 联机

- ENet 主机权威：`game/scripts/network/network_manager.gd`、
  `network/battle_authority.gd`（伤害/治疗/护盾/掉落/拾取/目标/救援唯一入口）。
- 4 人上限、大厅在线列表、房主开局：`network/network_lobby.gd`。
- 迟加入快照、断线重连（最多 5 次）：`network_manager.gd`，测试
  `network_4p_smoke.tscn`、`rpc_hardening_smoke.tscn`。
- 倒地救援：倒地计时 → 救援进度 → 30% 血复活 → 1.5s 无敌，
  测试 `tests/downed_revive_smoke.tscn` 全 PASS。
- 波次按人数缩放：`game/scripts/campaign/level_wave_director.gd` 按
  `1 + 0.45 × (人数-1)` 放大编写数量（上限 2.6×），并同步收紧出怪间隔。
  此前房间制波次是写死数量，4 人局反而比单人轻松。
  测试 `tests/squad_scaling_smoke.tscn` 18/0。
- Boss 人数缩放：`game/scripts/enemies/boss_generic.gd` 的
  `apply_squad_size()` 按 `1 + 0.75 × (人数-1)` 放大血量（上限 3.6×），
  技能间隔最多收紧 32%；血量随主机广播同步。此前 4 人局 DPS 翻 4 倍
  而 Boss 血量不变。测试 `tests/boss_squad_smoke.tscn` 15/0。

### 4.7 表现、UI 与音频

- 5 层视差背景 + 地面 tile：`assets/backgrounds/layers/`，9 个背景 ID。
- 全屏调色/vignette/颗粒：`environment/lighting_pipeline.gd`、
  `environment/light_occluders.gd`。
- UI：`ui/ui_factory.gd`、`ui/ui_skin.gd`、`settings_panel.gd`（音量/画质/
  分辨率/键位）、`pause_menu.gd`、`result_screen_v2.gd`。
- 音频 105 个采样文件、Boss 阶段/咆哮等提示音，由
  `game/scripts/audio/audio_director.gd` 调度。
- 主菜单/章节页 Ken Burns 推拉 + 余烬粒子。

### 4.8 工程化

- 92 个冒烟测试场景；`tests/artifact`、日志、构建产物均已 gitignore。
- Windows 导出配置已就绪，本机已产出
  `build/windows/LuanshiFenghuo.exe`（约 259 MB，产物不入库）。
- 素材管线：`tools/slice_actor_sheets.py`（角色/杂兵/Boss 切片）、
  `tools/ingest_backgrounds.py`、`tools/slice_portraits.py`。

## 5. 还没完成的功能

按优先级排列：

### P0 — 影响“别人能玩到”

1. **可分发包未在干净机器验证**：`export_presets.cfg` 与本地 exe 已有，
   但没在没装 Godot 的电脑上双击验证过；也还没做安装包/压缩包分发。
2. **Steam 传输层未接**：目前只有 ENet 直连/局域网；Steam Lobby、
   好友邀请、P2P、App ID 均未实现。不要向玩家承诺 Steam 邀请可用。
3. **4 人真机联机未验证**：自动化最多 2 进程；没有 4 台机器/4 个真人
   跑完一整局，真实延迟与长局稳定性未知。

### P1 — 内容深度

4. **Boss 专属战场/阶段仍不足**：技能有差异，但多数 Boss 仍复用通用
   场景与 AI 骨架，缺少专属机制与专属配乐。
5. **章节机制偏浅**：六个机制已能运行，但缺关卡级调参、组合与教学提示。
6. ~~精英词缀的召唤/火矢行为未生效~~ —— 已核实为**误报**：四个词缀全部有
   真实行为，`tests/affix_smoke.tscn` 19/0 覆盖召唤刷兵与火矢点燃。
7. **遗物没有 Boss 专属保底池**，仍混在普通掉落里。
8. **交互物迟加入状态不完整**：宝箱/神龛的“已开启”状态不一定随快照恢复。

### P2 — 打磨与上架

9. **UI 未完全 Theme 化**：设计稿与切件已接入一部分，九宫格与统一
   Theme 还没全部落地。
10. **音乐**：有音效与 Boss 提示音，但没有完整 BGM 体系与混音总线。
11. **平衡**：数值分散在脚本与数据表，缺统一曲线和长时间调平。
12. **存档健壮性**：局外进度可存；局内金币/道具不持久化（设计如此，
    但缺“继续上局”的完整校验）。
13. **无障碍**：色盲模式、字幕、UI 缩放、手柄焦点顺序未做。
14. **多语言**：未做。
15. **性能/长稳**：没有 4 人 60 分钟长局与内存曲线测试。
16. **上架项**：Steam 商店页、成就、云存档、Steam 输入、Rich Presence 未接。

### 美术缺口（需画师，非代码）

- `chapter6.png` / `chapter7.png` 已入库，但**没有对应章节数据引用**
  （当前只有 chapter1–5 + hidden_nazhong / hidden_beimang）。
- 部分 Boss 仍共用/占位图集，需逐 Boss 替换。
- 道具图标尚未做到 38 个全部有专属图（`docs/art-request-v8.md` 为最新需求）。

## 6. 最后正在做的事

1. 接入 Strider 交付的 v4 素材共 22 张：
   - 13 张序列帧（10 名角色 + 新杂兵 `shield_yellow` / `sorcerer_yellow` /
     `cavalry_yellow`），全部经 `tools/slice_actor_sheets.py` 切片；
   - 4 张头像 → `assets/portraits/`；
   - 2 张背景 → `assets/backgrounds/chapter6.png`、`chapter7.png`；
   - 3 张图标白底抠透明 → `assets/ui/icon/`。
2. 修复切图脚本三处问题：行高误用整图高、双峰行漏拆、死亡帧缩放过小；
   新增 `--enemy` 输出 4608×420 单行 18 格。
3. 接线：`shieldman.gd` / `warlock.gd` / `cavalry.gd` 的 `art_id`，
   `game_hud.gd` 的四个新头像，`boss_generic.gd` 的 `menghuo_zhurong` 映射。
4. 回归：`heavy_units_smoke` 47/0、`boss_art_smoke` 36/0、
   `all_levels_smoke` 169/0，其余套件此前全绿。
5. 用隐藏窗口启动游戏本体实测，`run_game.err.log` 无脚本报错，进程已关闭。
6. 提交并推送：`af8b370 art: add all v4 art assets from Strider`。

## 7. 下一步建议

1. **先验证可分发**：把 `build/windows/LuanshiFenghuo.exe` 拷到没装 Godot
   的电脑双击，确认能进主菜单、能开一局；再打成 zip 发给朋友。
2. **4 人真机跑一局**：局域网 4 台机器，重点看迟加入、掉线重连、倒地救援。
3. **做一个 Boss 的专属战场 + 专属阶段**（建议吕布或张角），验证模板后再铺开。
4. **挑 1–2 个章节机制做透**（火攻蔓延最有表现力），其余保持现状。
5. **UI Theme 统一**：把 `ui_skin.gd` 扩成完整 Theme + 九宫格，替换默认控件。
6. 最后再做 Steam 传输层、成就、云存档、多语言。

## 8. 本机环境速查

```powershell
cd D:\DY\luanshi-fenghuo
$g='C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe'
$env:Path="$g;C:\Program Files\Git\cmd;$env:Path"
godot_console.exe --headless --editor --quit-after 400
godot_console.exe --path .
```

- 本机只有 `powershell.exe` 5.1，没有 `pwsh`。
- 测试判定看末尾 `RESULT ...`：含 `FAIL` 或 `failed=` 非 0 即失败。
- 已知无害噪音：`ObjectDB instances leaked at exit`、`Resources still in use at exit`。
