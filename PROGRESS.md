# PROGRESS — 乱世烽火

> 最后更新：2026-12-17，代码提交 `f8eab47` 之后（本次改动待提交）。
> 本文件记录**当前真实状态**；细节以代码和 `tests/` 里的冒烟结果为准。
> `docs/` 下部分旧文档（如 `docs/status-report.md` 的“主要缺口”章节）已滞后，
> 提到“倒地救援未实现”“2.5D 未接主线”的地方不要再照做。

## 1. 这个游戏是什么

三国题材的 **2D 横版 + 纵深走位（2.5D）合作肉鸽动作游戏**。

- 1–4 人局域网联机，ENet 主机权威（Host 模拟敌人与结算，客户端只发输入）。
- 7 章 45 关：5 章主线 + 2 章隐藏支线，分支选关。
- 6 名可选武将（关羽/赵云/张飞/黄忠/诸葛亮/华佗），每人一套技能表。
- 10 个 Boss（含双人 Boss 拆分为颜良、文丑、孟获、祝融）。
- 局内金币、商店、宝箱、赌坊、丹炉、神龛、血祭祭坛；局外章节解锁与难度。
- 目标机制：坚守、守城、斩将、夺旗、突围、护送、焚粮、Boss、血祭。

## 2. 技术栈

| 项 | 选择 |
| --- | --- |
| 引擎 | **Godot 4.4.1 stable**（Steam 提交把 `project.godot` 升到 4.4；4.2.2 无法加载 GodotSteam 4.24） |
| 语言 | GDScript（4 空格缩进，静态类型优先） |
| 渲染 | Forward Mobile / Vulkan |
| 联机 | Godot 内置 ENet + IPv6 直连 + Steam Lobby（GodotSteam 4.24 / `SteamMultiplayerPeer`），主机权威 |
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

- 7 章 45 关：`game/scripts/campaign/level_database.gd`。本轮在原有 25 关
  基础上补了 20 个战斗关卡（每章 +2～4 关），波次表
  `campaign/level_waves.gd` 与奖励表 `campaign/level_rewards.gd` 同步扩充；
  每章敌人总量仍严格递增（88 → 110 → 150 → 195 → 250 → 300 → 360）。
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
- **道具总数 56 件**：五行每系 8 件（G01–G08 / W01–W08 / H01–H08 /
  F01–F08 / E01–E08），遗物 R01–R08，诅咒 C01–C05，锦囊 T01–T03。
  56 件全部有专属 `icon_<ID>.png`（`tests/item_icons_smoke.tscn` 451/0）。
  其中 R06 太平要术 / R07 霸王戟 / R08 青囊天书是神装遗物，图标由
  `tools/make_item_icons.py` 生成；每个 Boss 在 `boss_database.gd` 配了
  `relic` 专属保底，击杀时优先掉落（已有则回退任意未拥有遗物）。
  房间掉落：战斗房 55% 掉 1 件，精英房 2 件，宝箱房 3 件。
  新增 12 件的图标由 `tools/make_item_icons.py` 生成（扁平矢量风，
  画师专属图同名覆盖即可）。
- 运行时效果与协同：`game/scripts/combat/item_runtime.gd`，
  8 组五行协同，测试 `synergy_smoke.tscn`（115/0）、`relic_smoke.tscn`（15/0）。
  新道具的堆叠上限/衰减规则在 `item_runtime.gd` 的 `STACK_CAPS` /
  `STACK_KINDS` 里，白 5 层、绿/红 1 层。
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
- **零安装联机（同 WiFi）**：`network/lan_discovery.gd` 走 UDP 广播
  （24566，`LSFH_PROBE_V1`/`LSFH_ROOM_V1`），主菜单「自动找房间」。
- **Steam Lobby 联机（不同网络）**：`network/steam_session.gd` +
  `network_manager.gd`，支持公开建房、公开房间列表、好友邀请浮层、
  Lobby 状态同步与重连；使用测试 App ID 480（`steam_appid.txt`），
  正式上架前需换自己的 App ID。`tests/steam_transport_smoke.tscn`
  在有 Steam 客户端时会真实创建并离开 Lobby（29 PASS）。
- **不同网络（公网）**：
  - IPv6 直连：`network/network_transport.gd` 自动挑本机可全球路由的
    IPv6（跳过 Tailscale / Clash `Meta` TUN / 链路本地），房主面板显示
    `[2409:...]:24565`，对方粘贴即可。本机已用真实帧循环跨进程验证
    `::1` 与公网 IPv6 地址均能连上（ENet 4.2.2 支持 IPv6）。
  - IPv4 UPnP 自动开洞：`network_transport.gd` 调 `UPNP.discover` +
    `add_port_mapping`。**本机路由器实测不支持**（1900 无响应、
    `discover` 返回 27 / devices=0），所以对本人这条会失败并回退。
  - 失败时的兜底提示：面板会说明"路由器没开 UPnP / 需手动转发 UDP 24565"，
    不会假装成功。
  - 加入框支持 `1.2.3.4:24565`、`[2409::1]:24565`、裸 IPv6 三种写法，
    以及路由器常见的十进制 IPv4（如 1796481857 → 107.20.35.65）；
    解析与错误码翻译测试在 `net_transport_smoke.tscn`（29/0）。
  - 连接错误不再只显示数字：错误码 19/20/21/22 会翻成
    “地址解析失败 / 连不上 / 连接被断开 / 端口被占用”的具体提示。
  - 注意：本机装了 Clash 类代理（`Meta` TUN 抢默认路由），公网 IP 探测
    会返回代理出口 IP；IPv6 地址来自本机网卡，不受此影响。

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
2. ~~Steam 传输层未接~~ —— 已接：Steam Lobby + 公开房间列表 + 邀请浮层 +
   `SteamMultiplayerPeer` P2P（提交 `f8eab47`），测试 App ID 480。
   仍缺：换成正式 App ID、Steam 成就/云存档/Rich Presence、两个真实
   Steam 账号跨机整局验证。
3. **4 人真机联机未验证**：自动化最多 2 进程；没有 4 台机器/4 个真人
   跑完一整局，真实延迟与长局稳定性未知。

### P1 — 内容深度

4. **Boss 专属战场/阶段仍不足**：技能有差异，但多数 Boss 仍复用通用
   场景与 AI 骨架，缺少专属机制与专属配乐。
5. **章节机制偏浅**：六个机制已能运行，但缺关卡级调参、组合与教学提示。
6. ~~精英词缀的召唤/火矢行为未生效~~ —— 已核实为**误报**：四个词缀全部有
   真实行为，`tests/affix_smoke.tscn` 19/0 覆盖召唤刷兵与火矢点燃。
7. ~~遗物没有 Boss 专属保底池~~ —— 已做：每个 Boss 在 `boss_database.gd`
   配 `relic`，击杀优先掉专属遗物，已有则回退未拥有遗物。
8. ~~交互物迟加入状态不完整~~ —— 已在 `test_scene_controller.gd` 的
   `_sync_prop_state_remote` 里同步宝箱/神龛的已使用状态。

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
- 道具图标 53 件已全部有专属图；但新增 12 件是脚本生成的扁平图标，
  若画师出正式图，按 `icon_<ID>.png` 同名覆盖即可。
- `docs/art-request-v8.md` 仍是给画师的最新需求文档。

## 6. 最后正在做的事

1. 拉取并适配远程 Steam 提交 `f8eab47`：引擎升级到 Godot 4.4.1，
   本机引擎放在 `D:\DY\tools\godot44`（不占 C 盘）。
2. 修复 Steam 建房后误触发“客户端加入”的真实 bug：
   `steam_session.gd` 只在 `pending_join_id` 匹配时才发出 `lobby_joined_ok`。
3. 新增 Boss 专属神装保底：`boss_database.gd` 每个 Boss 配 `relic`，
   `boss_generic.gd` 优先掉专属遗物，已拥有再回退任意未拥有遗物。
4. 更新 `AGENTS.md` / `PROGRESS.md` 到 4.4.1 + Steam + 56 道具的真实状态。
5. 回归（Godot 4.4.1）：`steam_transport_smoke` 29/0（含真实建/离 Lobby）、
   `relic_smoke` 23/0、`boss_variety_smoke` 101/0、`ui_flow_smoke` 167/0、
   `all_levels_smoke` 309/0、`campaign_smoke` 45 关全 PASS、`affix_smoke` 19/0。

## 7. 下一步建议

1. **验证 Steam 跨网络联机**：用两个 Steam 账号实测“公开建房 → 搜索加入 /
   好友邀请 → 打一关”，确认 `SteamMultiplayerPeer` 的 host peer id 在大厅、
   战斗、重连全程一致；IPv6 直连保留作无 Steam 时的兜底。
2. **先验证可分发**：把 `build/windows/LuanshiFenghuo.exe` 拷到没装 Godot
   的电脑双击，确认能进主菜单、能开一局；再打成 zip 发给朋友。
3. **4 人真机跑一局**：局域网 4 台机器，重点看迟加入、掉线重连、倒地救援。
4. **做一个 Boss 的专属战场 + 专属阶段**（建议吕布或张角），验证模板后再铺开。
5. **挑 1–2 个章节机制做透**（火攻蔓延最有表现力），其余保持现状。
6. **UI Theme 统一**：把 `ui_skin.gd` 扩成完整 Theme + 九宫格，替换默认控件。
7. Steam 正式 App ID、成就、云存档、多语言留到上架阶段。

## 8. 本机环境速查

```powershell
cd D:\DY\luanshi-fenghuo
$g='D:\DY\tools\godot44'
$env:Path="$g;C:\Program Files\Git\cmd;$env:Path"
& "$g\Godot_v4.4.1-stable_win64_console.exe" --headless --path . --editor --quit-after 600
& "$g\Godot_v4.4.1-stable_win64_console.exe" --path .
```

- 本机只有 `powershell.exe` 5.1，没有 `pwsh`。
- 测试判定看末尾 `RESULT ...`：含 `FAIL` 或 `failed=` 非 0 即失败。
- 已知无害噪音：`ObjectDB instances leaked at exit`、`Resources still in use at exit`。
