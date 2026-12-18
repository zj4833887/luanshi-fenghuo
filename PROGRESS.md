# PROGRESS — 乱世烽火

> 最后更新：2026-12-18，Windows `v0.6.1` 预览包已发布（代码提交 `5587500`）。
> 本轮完成：4 人长稳 10 分钟实跑全 PASS（含内存曲线）、大厅 UI 重做并重截
> 4 人大厅图、8 张商店截图补齐、`store-copy.md` 文案草稿、`show_dialogue_once`
> 冒烟结案（29/0）、33 秒预告片 v1 生成。本轮未改数值平衡/关卡波次/道具效果。
> 本文件记录**当前真实状态**；细节以代码和 `tests/` 里的冒烟结果为准。
> `docs/` 下部分旧文档（如 `docs/status-report.md` 的“主要缺口”章节）已滞后，
> 提到“倒地救援未实现”“2.5D 未接主线”的地方不要再照做。

## 1. 这个游戏是什么

三国题材的 **2D 横版 + 纵深走位（2.5D）合作肉鸽动作游戏**。

- 1–4 人联机：ENet 局域网 / IPv6 直连 + Steam Lobby / P2P，主机权威。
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
│  └─ audio/                        # 112 个采样/音乐文件（含 7 条 Boss 专属 BGM）
├─ data/                            # items.csv、skills.csv、dialogue.csv
├─ tests/                           # 70 个冒烟场景，共 105 个测试/诊断场景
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
  新增关卡参数覆盖（`c2_night` 火+夜、`c4_fire_ship`/`c4_chain` 风+火、
  `c5_final` 齐射+火）和 6 组游戏内触发/应对教学提示；
  测试 `chapter_mechanics_smoke.tscn`。

### 4.4 敌人与 Boss

- 兵种：步兵 `enemy.gd`、弓手 `archer.gd`、枪兵 `spearman.gd`、
  盾兵 `shieldman.gd`、骑兵 `cavalry.gd`、术士 `warlock.gd`、
  藤甲兵 `rattan.gd`、猛兽 `beast.gd`、投石车 `catapult.gd` + `boulder.gd`。
- 精英词缀：护盾池、狂暴二阶段、召唤、火矢（`game/scripts/enemies/enemy_affix.gd`）。
- 10 个 Boss：`campaign/boss_database.gd`、`enemies/boss_generic.gd`、
  `enemies/boss_zhangjiao.gd`；每个 Boss 有 7 招、0.6–0.9s 地面预警、
  二阶段表现（`boss_visual_state.gd`）。
- Boss 专属场地：`environment/boss_arena.gd`，10 个 Boss 映射 7 种场地机制
  （符雷柱、冲锋狭道、交叉火、火海、八门阵、兽火、镜花阵），伤害只经
  `BattleAuthority` 结算，客户端只同步预警/命中表现；
  测试 `boss_arena_smoke.tscn` 117/0。
- 专属 Boss BGM：7 条 WAV（张角、吕布、颜良文丑、周瑜、司马懿、孟获祝融、
  左慈），`tools/make_boss_music.py` 可重建；缺文件时回退 `music_boss`。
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
- **Steam 平台层**：`meta/steam_platform.gd`（autoload）封装 12 个成就、
  Steam Cloud 局外存档（settings/progression/meta）、Rich Presence
  （菜单/大厅/战斗/Boss）；App ID 支持环境变量 `LUANSHI_STEAM_APP_ID`、
  `steam_appid.txt`、最后回退 480；测试 `steam_platform_smoke.tscn` 76/0。
- **主机退出交接**：`network/session_handoff.gd` 每秒广播本局快照，房主离开
  或重连耗尽后客户端合并自身金币/道具并保存，可从主菜单继续单人；
  不等同于主机迁移。测试 `host_leave_smoke.tscn` 26/0。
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
- **4 进程自动化长稳**：`tests/run_quad.ps1` 起 1 主机 + 3 客户端，覆盖
  迟加入、战斗同步、倒地救援、交接快照、第 4 人断线重连；**2026-12-18 已实跑
  10 分钟（600 秒）全 PASS**：host 24/0、client1 15/0、client2 15/0、
  client3 18/0，`QUAD_SOAK_RESULT=PASS`。四端内存平稳（采样 62 次）：
  host 283,519→275,899 KB（峰值采样 283,519 / 引擎峰值 295,902），
  client1 257,229→256,629 KB，client2 257,228→256,630 KB，
  client3 258,017→259,924 KB；四端 `*_memory_stable` 均 PASS。
  - 本轮修掉两个问题：① `battle_authority.gd` 3 处多行 `rpc_id(1, ...)`
    改为 `NetworkManager.host_peer_id()`（Steam 主机 peer id 不是 1）；
    ② 玩家名单加单调修订号（`_player_list_revision`）+ 主机每 2 秒重发，
    客户端忽略过期名单；同时修了测试收尾阶段未关闭自动重连导致的
    名单中间态（现在客户端等主机结束信号、主机等 3 个客户端 ack 后退出）。
  - 这是本机 4 进程自动化，仍不等于 4 名真人跨网络实测。

### 4.7 表现、UI 与音频

- 5 层视差背景 + 地面 tile：`assets/backgrounds/layers/`，9 个背景 ID。
- 全屏调色/vignette/颗粒：`environment/lighting_pipeline.gd`、
  `environment/light_occluders.gd`。
- UI：`ui/ui_factory.gd`、`ui/ui_skin.gd`、`settings_panel.gd`（音量/画质/
  分辨率/键位）、`pause_menu.gd`、`result_screen_v2.gd`。
- 本地化：`meta/localization.gd` + `data/i18n.csv`，设置面板可切中/英文，
  已覆盖主菜单、设置、HUD、选章、选难度、选将、战役地图、暂停和两套结算页；
  暂停/结算会随语言设置即时刷新。测试 `localization_smoke.tscn` 33/0、
  `localization_flow_smoke.tscn` 39/0。
- 音频 112 个采样/音乐文件、Boss 阶段/咆哮提示音、7 条 Boss 专属 BGM，由
  `game/scripts/audio/audio_director.gd` 调度。
- 主菜单/章节页 Ken Burns 推拉 + 余烬粒子。

### 4.8 工程化

- 70 个 `*_smoke.tscn`（共 105 个测试/诊断场景）；`tests/artifacts/`、
  日志、构建产物均已 gitignore。
- Windows 导出配置已就绪，本机已产出
  `build/windows/LuanshiFenghuo.exe`（303,916,448 字节，版本 `0.6.1.0`，产物不入库）
  与 `build/windows/LuanshiFenghuo_v0.6.1_win64.zip`（238,299,351 字节）。
- 素材管线：`tools/slice_actor_sheets.py`（角色/杂兵/Boss 切片）、
  `tools/ingest_backgrounds.py`、`tools/slice_portraits.py`、
  `tools/make_boss_music.py`、`tools/make_steam_store_assets.py`。

## 5. 还没完成的功能

按优先级排列：

### P0 — 影响“别人能玩到”

1. **4.4.1 分发包已在本机导出，仍缺异地干净电脑玩家验证**：已下载 Godot 4.4.1
   导出模板（D 盘 `_templates/4.4.1.stable/`，未入库），从提交 `5587500`
   重新导出 `build/windows/LuanshiFenghuo.exe`（303,916,448 字节）并打成
   `build/windows/LuanshiFenghuo_v0.6.1_win64.zip`（238,299,351 字节）。
   独立目录解压后的无头启动退出码为 0；还需拷到另一台没装 Godot 的电脑
   双击验证完整流程。可分发 zip 已上传到 GitHub Release
   `v0.6.1-preview`：`https://github.com/zj4833887/luanshi-fenghuo/releases/tag/v0.6.1-preview`
   ，SHA-256 `2259AC7C55C40D55EBFC44818F57A679BB4F0FC460662D45C69026F1E57F375C`。
   **2026-12-18 核对**：`gh release view` 显示附件大小 238,299,351 字节、
   digest `sha256:2259ac7c...`，与本地导出记录一致；但本机网络到
   GitHub release-assets CDN 多次中断（下载到 8 MB / 10 MB / 55 MB 断流），
   未能完整下载解压核对内容，此项**仍未完成**，需在另一台网络正常的机器上
   下载后解压检查 exe / GodotSteam DLL / `steam_appid.txt` / 玩家说明。
2. ~~Steam 传输层未接~~ —— 已接：Steam Lobby + 公开房间列表 + 邀请浮层 +
   `SteamMultiplayerPeer` P2P（提交 `f8eab47`），测试 App ID 480。
   已补 Steam 平台层封装（成就/云存档/Rich Presence），仍缺：换成正式
   App ID、Steamworks 后台配置和两个真实 Steam 账号跨机整局验证。
3. **4 人真机联机未验证**：已有 1 主机 + 3 客户端自动化 30 秒长稳；
   仍没有 4 台机器/4 个真人跑完一整局，真实延迟与长局稳定性未知。

### P1 — 内容深度

4. **Boss 同质化仍存在**：已有 7 种场地机制 + 7 条专属 BGM，但 10 个
   Boss 仍共用通用 AI 骨架，部分场地机制按 Boss 家族复用，需要真人调平衡。
5. **章节机制仍需实测**：已有 4 个关卡组合和教学提示，但组合深度、
   难度曲线和不同人数下体验尚未经过真人多局验证。
6. ~~精英词缀的召唤/火矢行为未生效~~ —— 已核实为**误报**：四个词缀全部有
   真实行为，`tests/affix_smoke.tscn` 19/0 覆盖召唤刷兵与火矢点燃。
7. ~~遗物没有 Boss 专属保底池~~ —— 已做：每个 Boss 在 `boss_database.gd`
   配 `relic`，击杀优先掉专属遗物，已有则回退未拥有遗物。
8. ~~交互物迟加入状态不完整~~ —— 已在 `test_scene_controller.gd` 的
   `_sync_prop_state_remote` 里同步宝箱/神龛的已使用状态。

### P2 — 打磨与上架

9. **UI 未完全 Theme 化**：设计稿与切件已接入一部分，九宫格与统一
   Theme 还没全部落地。
10. **平衡/混音**：已新增 `balance_config.gd` 集中曲线与 7 条 Boss BGM，
    但仍需真人多局调平和独立混音总线。
12. **存档健壮性**：局外进度可存；局内金币/道具不持久化（设计如此，
    但缺“继续上局”的完整校验）。
13. **无障碍**：色盲模式、字幕、UI 缩放、手柄焦点顺序未做。
14. **多语言覆盖不全**：主菜单到选关/选将/暂停/结算的完整菜单链路已支持
    中英文；关卡名与目标文案、道具/敌人说明、剧情对话和配音仍未覆盖。
15. **性能/长稳**：已有 4 进程 10 分钟自动化长稳与四端内存曲线（见 4.6）；
    仍缺 4 人真人 40–60 分钟整局验证。
16. **上架项**：正式 App ID、Steamworks 后台成就/云配置、真实双账号
    跨机整局、Steam Deck 实机验证尚未完成。

### 美术缺口（需画师，非代码）

- `chapter6.png` / `chapter7.png` 已入库，但**没有对应章节数据引用**
  （当前只有 chapter1–5 + hidden_nazhong / hidden_beimang）。
- 部分 Boss 仍共用/占位图集，需逐 Boss 替换。
- 道具图标 53 件已全部有专属图；但新增 12 件是脚本生成的扁平图标，
  若画师出正式图，按 `icon_<ID>.png` 同名覆盖即可。
- `docs/art-request-v9-steam.md` 是给画师/ Muse 的商店图需求文档；
  画师 v9 定版 8 张商店图已进入 `art_incoming/steam_store/` 并同名覆盖到
  `docs/steam-store/`；该目录现有 **8 张 0.6.1 游戏内截图**（01 主菜单、
  02 选将、03 战役地图、04 战斗、05 Boss、06 四人联机大厅、07 行囊、
  08 倒地救援）+ `contact_sheet.png` + **预告片 v1**
  `trailer/luanshi_trailer_v1.mp4`（33.1 秒、1920×1080 30fps、H.264+AAC，
  由真实截图 + v9 主视觉 + 游戏 BGM 静帧剪辑，非实机录屏），文案草稿在
  `store-copy.md`。
- 美术剩余缺口与交付规范见 `docs/art-request-v10-steam-store-missing.md`
  （已建 GitHub issue #1 通知 Muse，但 Muse 不是仓库协作者，需张杰加权限或
  直接把文档发给画师）。

## 6. 最后正在做的事

1. 三路并行完成 Boss 场地/专属 BGM、章节组合/平衡配置、主机退出交接、
   4 进程长稳、本地化、Steam 成就/云存档/Rich Presence。
2. 生成 `docs/steam-store/` 商店胶囊/头图/库背景/透明 Logo/商店背景和
   游戏内截图，并写好 `docs/art-request-v9-steam.md`。
3. 更新 `export_presets.cfg`（0.6.0、公司/版权、包含 `steam_appid.txt`）
   和 `docs/steamworks-checklist.md`（App ID、成就表、Cloud、分级、
   隐私政策、版本策略、Steam Deck 注意点）。
4. Godot 4.4.1 导入与回归：`steam_platform_smoke` 76/0、`boss_arena_smoke`
   117/0、`host_leave_smoke` 26/0、`localization_smoke` 33/0、
   `steam_transport_smoke` 29/0（真实建/离 Lobby）、`all_levels_smoke` 309/0、
   `campaign_smoke` 45 关全 PASS、`ui_flow_smoke` 167/0；4 进程 30 秒
   `QUAD_SOAK_RESULT=PASS`；`verify_network_surface.ps1` 90 checks / 0 failed。
5. 下载 Godot 4.4.1 Windows 导出模板并通过目录联接接入不占 C 盘；排除
   `*.bak` 后重新导出 0.6.0 单 exe，并连同 GodotSteam DLL/说明打成 zip；
   全新目录解压后 `--headless` 与 Vulkan 离屏窗口均启动成功、退出码 0；
   已创建预发布 `v0.6.0-preview` 并上传附件，GitHub 远端 SHA-256 与本地一致。
6. 拉取画师提交 `a1e9a4a`，把 v9 定版 8 张商店图同名覆盖进
   `docs/steam-store/`；同时补齐选章、选难度、选将、战役地图、暂停与两套
   结算页的英文文案，并新增 `tests/localization_flow_smoke.tscn`（39/0）。
7. 把版本升到 `0.6.1`，从提交 `5587500` 重新导出 Windows 包并上传为
   GitHub Release `v0.6.1-preview`；独立解压启动退出码 0，远端附件大小与
   SHA-256 均与本地一致。
8. **2026-12-18 本轮**：重做联机大厅 UI（水墨背景 + 出征队伍席位卡）；
   补拍并入库 8 张商店截图（06 为 ENet 本机 4 进程自动化演示、08 为测试
   注入队友触发的真实倒地/救援状态，均未写成真人联机）；新增
   `docs/steam-store/store-copy.md`；新增 `tools/make_steam_trailer.py` 并
   生成 `docs/steam-store/trailer/luanshi_trailer_v1.mp4`（33.1 秒、
   1920×1080 30fps、H.264+AAC 192k、14.3 MB）；`dialogue_once_smoke` 29/0 结案；
   4 人 10 分钟长稳全 PASS；回归：`all_levels_smoke` 309/0、
   `campaign_smoke` 45 关全 PASS + 祭坛流程 9 PASS、`downed_revive_smoke` 13/13、
   `affix_smoke` 19/0、`panels_smoke` 28/0、`run_state_smoke` 28/0、
   `heavy_units_smoke` 47/0、`relic_smoke` 23/0、`enemy_roster_smoke` 51/0、
   `network_4p_smoke` 12/0、`host_leave_smoke` 26/0、`ui_flow_smoke` 167/0、
   `localization_flow_smoke` 39/0、`steam_transport_smoke` 全部 PASS、
   `verify_network_surface.ps1` 90/0、`lobby_host/lobby_client` PASS。

## 7. 下一步建议

1. **把 `build/windows/LuanshiFenghuo_v0.6.1_win64.zip` 拷到另一台没装 Godot 的
   电脑，双击验证主菜单、开一局和联机入口**；本机导出与解压启动已通过。
2. **用两个真实 Steam 账号跨网络跑完整一局**（公开建房、邀请、加入、Boss、
   掉线重连、通关结算），再切换正式 App ID 并配置 Steamworks 后台。
3. **4 名真人局域网/Steam 跑一整局**，重点观察 4 人难度、主机退出交接、
   长局内存与延迟；在现有 `run_quad.ps1` 基础上延长到 30–60 分钟。
4. **预告片 v1 已生成（静帧剪辑版）**；如需更接近实机的效果，下一步用
   0.6.1 导出包录 30–60 秒真实战斗/Boss 画面替换为 v2。
5. **继续打磨 Boss 专属阶段与章节组合**：优先把吕布/张角和火攻+风向
   做成能明显改变打法的机制，而不是只换颜色。
6. **补全英文覆盖与 UI Theme**：章节剧情、角色/道具说明、结算页，以及
   统一九宫格和游戏内设置页样式。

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
