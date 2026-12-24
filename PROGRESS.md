# PROGRESS — 乱世烽火

> 最后更新：2026-12-24（海克斯强化 + 20 分钟关卡节奏轮）。
> 代码工作区 `D:\UserData\ChatGPT\kapiao`，已 rebase 到远端 `f8621f8` 之上
> （含联机名单同步、动态 UI 本地化、防休眠）。
> **2026-12-24 本轮完成**：30 个海克斯强化（银 12 / 金 10 / 棱彩 8，60/30/10 权重；
> 关卡开始 + Boss 击败后三选一，主线一局 3–4 次（隐藏 2 层章节 2–3 次）；
> HUD 常驻强化条；主机权威校验并同步，
> 迟加入/断线重连快照带 `hex_ids`），测试 `hex_augment_smoke` 105/0；
> 20 分钟单章节奏模型 `campaign/level_pacing.gd`（45 关确定性扩波方案、Boss 波保留原样、
> 房间图适配、目标计时同步拉伸），`level_pacing_smoke` 361/0；
> 窗口模式实拍三张强化 UI 图已归档 `D:\deepseek\game\UI设计图\2026-12-24-hex`。
> **口径**：20 分钟是模型估算（主线各章 1160–1222 秒，隐藏章 875/942 秒），
> 仍需真人多局实测校准；无头冒烟默认关闭 pacing 与强化弹窗，旧波次断言保持不变。
>
> 上一轮（2026-12-18 v10 轮次）：Windows `v0.6.2` 包已重新打包（基于 `1d4a142`，
> 包含联机名单同步与动态界面本地化修复）。
> v10 轮完成：v10 美术入库（张飞/华雄/精英将领 + 4 词缀层、13 张透明头像）、
> 4.1 英文覆盖补齐（数据表 465 key，`localization_flow_smoke` 72/0）、
> 4.2 统一 UI Theme（九宫格按钮/面板 + OptionButton/CheckBox/ScrollBar 等，
> 逐屏主题截图 `theme_01..09` 已复核）、4.3 吕布「无双」与张角「雷法」
> 二阶段专属机制（`boss_phase_smoke` 50/0）、4.4 无障碍基础（UI 缩放、
> 菜单焦点链、事件字幕，`accessibility_smoke` 65/0；色盲模式只做调研，
> 见 `docs/accessibility-colorblind-research.md`）、4.5 四进程 30 分钟长稳见 4.6
> （名单同步修订号跨会话残留已修，重跑 30 分钟四端全部 `failed=0`，
> `QUAD_SOAK_RESULT=PASS`，内存平稳）、动态 UI 中文硬编码清理
> （HUD / 行囊 / 商店 / 战斗提示 / 关卡选择 / 重连提示，`localization_flow_smoke`
> 83/0、`localization_smoke` 33/0）；Release zip 重新打包并核对远端元数据/解压内容；
> 修正 `hud_clarity_smoke` 的终点房旧断言后全 PASS。
> **未冒充完成**：干净机验证、两个真实 Steam 账号跨机整局、4 名真人跨网整局、
> 正式 App ID 与 Steamworks 后台、实机录屏预告片 v2、真人平衡调优。
> v10 轮未改数值平衡/关卡波次/道具效果（Boss 阶段阈值沿用 `0.5` 配置）；
> 12-24 轮在不改原波表的前提下运行时扩波，并新增 30 个海克斯强化。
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
- **Boss 二阶段专属机制（4.3）**：阶段阈值由 `boss_database.gd` 的
  `phase_threshold` 配置，当前 10 个 Boss 的默认值都是 `0.5`（通用代码会
  限制在 `0.05–0.95`）。
  - 吕布「无双」：进入二阶段后先放金圈预警，接三连冲锋（每次带直线预警、
    由 `BattleAuthority` 结算伤害），收尾追加一记加长/加宽的大范围横扫。
  - 张角「雷法」：二阶段先放六枚符雷按顺时针错峰落雷（每枚独立预警），
    最后在目标脚下追加中心大落雷，逼迫玩家按节奏换位。
  - 新增测试 `tests/boss_phase_smoke.tscn` 50/0；`boss_variety_smoke` 101/0、
    `boss_arena_smoke` 117/0、`boss_telegraph_smoke` 15/0 回归通过。
- Boss 专属场地：`environment/boss_arena.gd`，10 个 Boss 映射 7 种场地机制
  （符雷柱、冲锋狭道、交叉火、火海、八门阵、兽火、镜花阵），伤害只经
  `BattleAuthority` 结算，客户端只同步预警/命中表现；
  测试 `boss_arena_smoke.tscn` 117/0。
- 专属 Boss BGM：7 条 WAV（张角、吕布、颜良文丑、周瑜、司马懿、孟获祝融、
  左慈），`tools/make_boss_music.py` 可重建；缺文件时回退 `music_boss`。
- Boss 正式序列帧：`assets/actors/bosses/` 下 9 个目录（双人 Boss 已拆分）。
- **v10 美术入库**：`assets/actors/heroes/zhangfei/`、`huaxiong/` 六条动作
  strip 已覆盖；`assets/actors/elite_general/` 的 6 条 strip 与 4 张
  256×420 词缀层（shielded / frenzied / summoner / fire_arrows）已接入
  `enemy.gd` 的精英换装与词缀叠加；13 张 1024 透明头像已按 `<id>.png`
  落 `assets/portraits/`。验收：`affix_smoke` 35/0、
  `hero_actions_smoke` 360/0（离屏截图见 `tests/artifacts/v10_01..05*.png`，
  已 gitignore）。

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
  8 组五行协同，测试 `synergy_smoke.tscn`（115/0）、`relic_smoke.tscn`（23/0）。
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
  迟加入、战斗同步、倒地救援、交接快照、第 4 人断线重连。**2026-12-18 实跑
  30 分钟（1800 秒，端口 24963）修复版**：
  - host `RESULT total=24 failed=0`；client1 `RESULT total=15 failed=0`；
    client2 `RESULT total=15 failed=0`；client3 `RESULT total=18 failed=0`
    （`client_reconnected_new_peer`、`client_reconnect_single_local` 均 PASS）。
  - `QUAD_SOAK_RESULT=PASS`，四端收尾均为 4 人；
    host/client1/client2/client3 的 `*_four_at_end` 全部 PASS。
  - 四端内存平稳（采样 54 次，约 30 秒间隔）：host 约 282,773→273,872 KB；
    client1 251,368→250,724 KB；client2 252,764→252,041 KB；
    client3 251,598→251,679 KB；四端 `*_memory_stable` 全部 PASS，未见持续增长。
  - 日志：`tests/artifacts/quad_30m_fix_summary.log`、`quad_soak_host.log`、
    `quad_soak_client1..3.log`（已 gitignore，不随仓库提交）。
  - 本轮修掉的问题：① `battle_authority.gd` 3 处多行 `rpc_id(1, ...)`
    改为 `NetworkManager.host_peer_id()`（Steam 主机 peer id 不是 1）；
    ② 玩家名单加单调修订号（`_player_list_revision`）+ 主机每 2 秒重发，
    客户端忽略过期名单；③ 本地端切换主机/新会话时 `_player_list_revision` 未清零，
    导致收尾名单同步被旧修订号拒绝——`network_manager.gd` 新增
    `_reset_player_list_sync_state()` 在 `host_game()`/`join_game()`/
    `_reset_to_offline_peer()` 调用；④ `tests/quad_soak.gd` 客户端收尾等待
    名单与节点收敛到 4 人（最多 6 秒），并新增 `tests/roster_sync_smoke.tscn`
    （11/0）覆盖修订号重置/过期忽略/重连/离线/新会话。
  - 此前 30 分钟版本曾出现 client1 `client_four_at_end` FAIL（`QUAD_SOAK_RESULT=FAIL`），
    根因即修订号跨会话残留；本次为修复后完整重跑，未掩盖旧失败记录。
  - 这是本机 4 进程自动化，仍不等于 4 名真人跨网络实测。

### 4.7 表现、UI 与音频

- 5 层视差背景 + 地面 tile：`assets/backgrounds/layers/`，9 个背景 ID。
- 全屏调色/vignette/颗粒：`environment/lighting_pipeline.gd`、
  `environment/light_occluders.gd`。
- **UI Theme（4.2）**：`ui/ui_factory.gd` 的 `build_theme()` 单进程复用一份
  统一 Theme，Button/CheckButton/CheckBox/OptionButton/SpinBox 使用
  `assets/ui/button` 九宫格，Panel/PanelContainer/PopupMenu/TabContainer
  使用 `panel_5`，补齐 VScrollBar/HScrollBar/ScrollContainer/Tooltip 样式；
  主菜单、选章、选难度、选将、战役地图、图鉴、设置、暂停、背包、商店、
  结算与 HUD 均通过 `UIFactory.style_screen/apply_theme` 或
  `UIFactory.prepare_button` 接入。`ui/settings_panel.gd` 改为 820×880
  居中滚动布局（720p 不再裁切），并修复 `make_responsive` 在面板释放后
  残留视口信号的问题；`campaign_map.tscn` 状态文字移到返回按钮右侧。
  离屏截图脚本 `tests/capture_theme_screens.tscn`
  （`tests/artifacts/theme_01..09*.png`，已 gitignore）逐屏核对焦点环、
  布局与文字裁切。
- **本地化（4.1）**：`meta/localization.gd` + `data/i18n.csv` +
  自动生成的 `meta/localization_data.gd`（465 个数据 key），覆盖
  关卡名/目标文案、道具名与说明、敌人/Boss 名、剧情对话、图鉴、行囊与
  战役地图，以及动态 HUD（击杀/房间进度/技能与锦囊/倒地与救援/网络状态/
  护体/结算摘要/拾取提示）、行囊、军需铺、战斗连击与波次横幅、关卡选择
  （休整/祭坛及其效果说明）、重连提示与结算后缀；`meta/localization_data.gd`
  由 `tools/dump_localization_data.gd` →
  `tools/gen_localization_data.py` 重建，改数据表后不要手改。中文回归与英文
  逐屏检查：`localization_smoke.tscn` 33/0、`localization_flow_smoke.tscn`
  83/0（新增行囊标题/副标题/提示/返回与军需铺标题/副标题/状态/返回/购 入
  英文断言，及英文本地化结算摘要解析）。
- **无障碍基础（4.4）**：`meta/game_settings.gd` v4 新增
  `ui_scale_index`（100% / 125% / 150%，经 `Window.content_scale_factor`
  生效）与 `subtitles_enabled`；设置面板新增「界面缩放」「提示字幕」两项；
  主菜单/选难度/选将/选章/战役地图/设置/暂停/结算/图鉴全部显式连接
  手柄/方向键焦点链并保留金色焦点环；`game_hud.gd` 新增事件字幕条，
  在 Boss 二阶段、倒地、队友倒地、复活、阵亡时显示中/英文提示，可用设置
  开关；新增 `tests/accessibility_smoke.tscn` 65/0。色盲模式本轮只写调研
  `docs/accessibility-colorblind-research.md`，未实装。
- 音频 112 个采样/音乐文件、Boss 阶段/咆哮提示音、7 条 Boss 专属 BGM，由
  `game/scripts/audio/audio_director.gd` 调度。
- 主菜单/章节页 Ken Burns 推拉 + 余烬粒子。

### 4.8 工程化

- 77 个 `*_smoke.tscn`（共 119 个测试/诊断 `.tscn`）；`tests/artifacts/`、
  日志、构建产物均已 gitignore。
- Windows 导出配置已就绪，本机已产出
  `build/windows/LuanshiFenghuo.exe`（313,187,584 字节，版本 `0.6.2.0`，产物不入库）
  与重新打包的 `build/verify/LuanshiFenghuo_v0.6.2_win64.zip`
  （247,538,820 字节，SHA-256
  `33da48fe1056cb887e7ccc16c8f748ab8d0ec76807aeeb5a41b78c30bb82bc73`，
  已补 `steam_appid.txt`=480；本机解压 `build/verify/extracted_v062_new/` 核对
  含 exe、GodotSteam DLL、`steam_api64.dll`、`steam_appid.txt`、`README.txt`）。
  该包尚未上传为新的 GitHub Release，也未在异地干净电脑实跑。
  本机解压后以 `--headless --quit-after 120` 启动，退出码 0（仅已知退出噪音）。
- 素材管线：`tools/slice_actor_sheets.py`（角色/杂兵/Boss 切片）、
  `tools/ingest_backgrounds.py`、`tools/slice_portraits.py`、
  `tools/make_boss_music.py`、`tools/make_steam_store_assets.py`。

### 4.9 海克斯强化与 20 分钟关卡节奏（2026-12-24）

- **海克斯强化 30 个**：`game/scripts/combat/hex_database.gd`，银 12 / 金 10 /
  棱彩 8，稀有度权重 60/30/10；`roll_offers` 按种子确定性三选一，排除已拥有。
  棱彩 `H23` 定名「破军乱舞」（避开「无双」商标风险）。
- **触发节奏**：每个战斗关卡开始时三选一；Boss 击败后再选一次战利品强化
  （选完才弹结算，客户端同步收到 `_client_boss_reward_offer`），主线一局 3–4 次
  （隐藏 2 层章节 2–3 次）。
  选择期间暂停玩家与波次导演，30 秒未选自动拿第一张防卡死。
- **运行时效果**：`combat/hex_runtime.gd` 挂在玩家上，数据驱动属性乘区与事件钩子
  （攻速/移速/暴击/护甲/减伤/吸血/怒气/金币/冷却/冲刺冷却/技能增伤/道具翻倍/
  大招免费与冷却/涅槃免死/斩杀、击杀爆炸、暴击溅射、连击刀气、第五击天雷、
  击杀减 CD、低血狂怒、闪避强化、站立护盾、混乱、血雪球、召唤援军等）；
  伤害/治疗/护盾均走 `BattleAuthority`，主机权威，客户端只表现。
  `combat/hex_ally.gd` 为召唤援军（主机模拟，客户端镜像）。
- **持久化与联机**：`RunState` 保存 `hex_ids` / `hex_offer_keys` / `hex_choices_made`；
  迟加入快照、断线重连与 `_sync_player_state_remote` 均同步 `hex_ids`；
  `BattleAuthority.request_hex_choice` 由主机查表校验、去重、上限 8 个并广播。
- **UI**：`ui/hex_choice_panel.gd` 三卡横排（稀有度边框色/图标/名称/描述，
  方向键/手柄切换，Enter/A 确认）；`game_hud.gd` 右上网络条下方常驻强化图标条。
  窗口模式实拍 `hex_01_stage_offer.png`、`hex_02_hud_bar.png`、
  `hex_03_rarity_showcase.png`（`tests/capture_hex_ui.*` 可重拍，归档在
  `D:\deepseek\game\UI设计图\2026-12-24-hex`）。
- **20 分钟节奏**：`game/scripts/campaign/level_pacing.gd`，
  `RUN_TARGET_SECONDS=1200`，按章节层数分摊每层目标（240–460 秒），
  原波表按每房约 16 敌确定性扩波（1–4 倍，房间数 3–16），Boss 波原样保留；
  估算模型 = 出生间隔 × 人数 + 每敌 2.1 秒 + 每房 3 秒，Boss 90 秒。
  当前估算：主线 chapter1 1222s / chapter2 1160s / chapter3 1186s /
  chapter4 1213s / chapter5 1218s，隐藏章 875s / 942s。
  `level_wave_director.gd` 支持 `apply_wave_plan`，`test_scene_controller.gd`
  按计划建房间图并拉伸焚粮/护送/守城/突围/坚守计时；结算显示用时。
- **开关与验证**：`enable_level_pacing` 默认开，但无头测试自动关闭，除非
  `force_pacing_for_test`；海克斯 UI 类似（`force_hex_choice_for_test`），
  因此旧波次/房间断言不受影响。新增 `tests/hex_augment_smoke.tscn` 105/0、
  `tests/level_pacing_smoke.tscn` 361/0。

## 5. 还没完成的功能

按优先级排列：

### P0 — 影响“别人能玩到”

1. **4.4.1 分发包已重打包并通过本机解压启动，仍缺异地干净电脑玩家验证**：
   `build/verify/LuanshiFenghuo_v0.6.2_win64.zip`（247,538,820 字节，
   SHA-256 `33da48fe1056cb887e7ccc16c8f748ab8d0ec76807aeeb5a41b78c30bb82bc73`）
   已补 `steam_appid.txt`=480；本机解压 `build/verify/extracted_v062_new/` 已看到
   exe、GodotSteam DLL、`steam_api64.dll`、`steam_appid.txt`、`README.txt`。
   解压后以 `--headless --quit-after 120` 启动，退出码 0。该包尚未上传为新的
   GitHub Release。**仍未完成**：把该 zip 拷到没有装 Godot 的另一台电脑双击
   跑完主菜单、开一局和联机入口。
2. ~~Steam 传输层未接~~ —— 已接：Steam Lobby + 公开房间列表 + 邀请浮层 +
   `SteamMultiplayerPeer` P2P（提交 `f8eab47`），测试 App ID 480。
   已补 Steam 平台层封装（成就/云存档/Rich Presence），仍缺：换成正式
   App ID、Steamworks 后台配置和两个真实 Steam 账号跨机整局验证。
3. **4 人真机联机未验证**：本机已有 1 主机 + 3 客户端 30 分钟自动化长稳
   （见 4.6，2026-12-18 实跑）；仍没有 4 台机器/4 个真人跨网络跑完一整局，
   真实延迟、真人配合和长局稳定性未知。

### P1 — 内容深度

4. **Boss 差异化仍需继续与实测**：已有 7 种场地机制、7 条专属 BGM，以及
   本轮吕布「无双」/张角「雷法」二阶段专属机制；其余 8 个 Boss 仍共用通用
   AI 骨架，部分场地机制按 Boss 家族复用，需要真人多局调平衡。
5. **章节机制仍需实测**：已有 4 个关卡组合和教学提示，但组合深度、
   难度曲线和不同人数下体验尚未经过真人多局验证。
6. ~~精英词缀的召唤/火矢行为未生效~~ —— 已核实为**误报**：四个词缀全部有
   真实行为；v10 精英将领/词缀层入库后 `tests/affix_smoke.tscn` 35/0，
   覆盖召唤刷兵与火矢点燃及词缀层叠加位置。
7. ~~遗物没有 Boss 专属保底池~~ —— 已做：每个 Boss 在 `boss_database.gd`
   配 `relic`，击杀优先掉专属遗物，已有则回退未拥有遗物。
8. ~~交互物迟加入状态不完整~~ —— 已在 `test_scene_controller.gd` 的
   `_sync_prop_state_remote` 里同步宝箱/神龛的已使用状态。
- **海克斯 30 项强度与 20 分钟节奏需真人校准**：本轮只有确定性冒烟与模型估算，
  尚无真人整局实测；扩波后的手感、Boss 战时长、道具+强化组合强度需要多局调参。

### P2 — 打磨与上架

9. ~~UI 未完全 Theme 化~~ —— 已完成基础落地：统一 Theme、九宫格
   Button/Panel、OptionButton/CheckBox/SpinBox/Tab/Popup/ScrollBar/Tooltip
   样式，并在主菜单/选章/选难度/选将/战役地图/图鉴/设置/暂停/背包/商店/
   结算接入；逐屏截图与 `ui_flow_smoke` 167/0、`panels_smoke` 28/0 通过。
   仍缺：个别界面（如商店/背包）的专属美术插画和真人高分辨率观感验收。
10. **平衡/混音**：已新增 `balance_config.gd` 集中曲线与 7 条 Boss BGM，
    但仍需真人多局调平和独立混音总线。
12. **存档健壮性**：局外进度可存；局内金币/道具不持久化（设计如此，
    但缺“继续上局”的完整校验）。
13. **无障碍基础已做，色盲模式未做**：已完成 UI 缩放 100/125/150%、
    事件字幕开关、主菜单→选关/选难度/选将/选章→战役地图→设置→暂停→
    结算/图鉴焦点链与焦点环，`accessibility_smoke` 65/0；色盲配色只写
    调研 `docs/accessibility-colorblind-research.md`，未实装。真实手柄走
    菜单链的人工验收也仍待补。
14. **多语言覆盖已补齐，配音未做**：本轮补齐关卡名/目标、道具/敌人/Boss
    说明、剧情对话、图鉴/行囊/地图等共 465 个数据 key（`localization_data.gd`），
    并清掉动态 HUD、行囊、军需铺、战斗连击/波次、关卡选择、重连提示与结算
    后缀里的中文硬编码，`localization_flow_smoke` 83/0、`localization_smoke` 33/0；
    仍缺语音配音，以及非中/英语言与数据表里个别描述性文案的复核。
15. **性能/长稳**：见 4.6 的本轮 30 分钟四进程自动化结果；仍缺 4 人真人
    20 分钟单章整局验证与 Steam Deck 实机曲线。
    30 分钟长稳修复版 `QUAD_SOAK_RESULT=PASS`（四端全 `failed=0`、收尾均 4 人、
    内存平稳）；旧版 `client1 client_four_at_end` 失败由名单修订号跨会话残留引起，
    已由 `_reset_player_list_sync_state()` + `roster_sync_smoke` 覆盖。
16. **上架项**：正式 App ID、Steamworks 后台成就/云配置、真实双账号
    跨机整局、Steam Deck 实机验证尚未完成。

### 美术缺口（需画师，非代码）

- `chapter6.png` / `chapter7.png` 已入库，但**没有对应章节数据引用**
  （当前只有 chapter1–5 + hidden_nazhong / hidden_beimang）。
- 部分 Boss 仍共用/占位图集，需逐 Boss 替换。
- 道具图标以 `game/scripts/item_database.gd` 实际数为准共 **56 件**
  （五行 40 + 遗物 R01–R08 + 诅咒 C01–C05 + 锦囊 T01–T03），
  `assets/ui/icon/icon_<ID>.png` 56 张齐全；其中新增 12 件是脚本生成的
  扁平图标，若画师出正式图，按 `icon_<ID>.png` 同名覆盖即可。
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
9. **2026-12-18 晚间 v10 轮次**：4.1 英文覆盖补齐（465 个数据 key，
   `localization_flow_smoke` 72/0、`localization_smoke` 33/0，生成器移入
   `tools/gen_localization_data.py` + `tools/dump_localization_data.gd`）；
   4.2 统一 UI Theme 落地 + 逐屏主题截图 `theme_01..09` 复核并复制到
   `D:\deepseek\game\UI设计图\2026-12-18-theme`，修复 `make_responsive`
   lambda 信号泄漏与战役地图状态文字遮挡（`ui_flow_smoke` 167/0、
   `panels_smoke` 28/0）；4.3 吕布「无双」/张角「雷法」二阶段专属机制
   （`boss_phase_smoke` 50/0、`boss_variety_smoke` 101/0、`boss_arena_smoke` 117/0）；
   4.4 无障碍基础（UI 缩放 100/125/150%、事件字幕、菜单焦点链，
   `accessibility_smoke` 65/0，色盲模式仅调研）；4.5 四进程 30 分钟长稳
   实跑（host 24/0、client2 15/0、client3 18/0，**client1 15/1
   `client_four_at_end` FAIL → `QUAD_SOAK_RESULT=FAIL`**，内存四端平稳）；
   核对 Release zip 本地/远端元数据与解压内容；修正 `hud_clarity_smoke`
   终点房旧断言后全 PASS；补充 `tests/capture_v10_art.*` 等入库。
10. **2026-12-18 晚收尾轮**：修复名单修订号跨会话残留（
   `network_manager.gd` 的 `_reset_player_list_sync_state()` 在 `host_game()`/
   `join_game()`/`_reset_to_offline_peer()` 重置修订号；`quad_soak.gd` 收尾等待
   名单收敛；新增 `tests/roster_sync_smoke.tscn` 11/0）；重跑 30 分钟四进程长稳
   全 PASS（host 24/0、client1 15/0、client2 15/0、client3 18/0，收尾均 4 人，
   `QUAD_SOAK_RESULT=PASS`，内存平稳）。同时清理动态 UI 中文硬编码：
   `game_hud.gd`（击杀/房间/技能/锦囊/倒地救援/网络/护体/结算/拾取/元素/Boss 条）、
   `inventory_panel.gd`（标题/副标题/提示/返回，并修 open/close 时提示刷新）、
   `shop_panel.gd`（标题/副标题/状态/返回/购买/缺货）、
   `combat_readability_overlay.gd`（连击/组合/波次/清场）、
    `settings_panel.gd`（改键动作名）、`level_choice.gd`、
    `test_scene_controller.gd`（休整/祭坛选择、重连提示、出口/城门、结算后缀）、
    `result_screen.gd`（中英文结算摘要解析）；新增 key 写入 `data/i18n.csv`
    与 `meta/localization.gd`。回归：`localization_smoke` 33/0、
    `localization_flow_smoke` 83/0、`ui_flow_smoke` 167/0、`panels_smoke` 28/0、
    `hud_clarity_smoke` failed=0、`all_levels_smoke` 309/0、`campaign_smoke` 45 关
    全 PASS、`downed_revive_smoke` 13/13、`affix_smoke` 35/0、`run_state_smoke` 28/0、
    `host_leave_smoke` 26/0、`network_4p_smoke` 12/0、`roster_sync_smoke` 11/0。
   静态检查同步更新「护体」文案断言（改为检查 `hud.shield_hp` key 及
   `data/i18n.csv` 中文原文）：`verify_network_surface.ps1` 91/0。
11. **2026-12-18 v0.6.2 重新打包**：将 `project.godot` 与 `export_presets.cfg`
   从 `0.6.1` 升到 `0.6.2`，基于 `1d4a142` 重新导出
   `build/windows/LuanshiFenghuo.exe`（313,187,584 字节），并打包
   `build/verify/LuanshiFenghuo_v0.6.2_win64.zip`（247,538,820 字节，
   SHA-256 `33da48fe1056cb887e7ccc16c8f748ab8d0ec76807aeeb5a41b78c30bb82bc73`）；
   包内含 exe、两个 DLL、`steam_appid.txt` 与 `README.txt`；解压后无头启动退出码 0。
   本次只改版本号并重导出，未重跑完整回归；该包未上传 GitHub Release、未做干净机验证。
12. **2026-12-24 海克斯强化 + 20 分钟节奏轮**：
   - 海克斯：新增 `combat/hex_database.gd`（30 个定义）、`combat/hex_runtime.gd`、
     `combat/hex_ally.gd`、`ui/hex_choice_panel.gd`；接入 `player.gd`、`enemy.gd`、
     `skill_effects.gd`、`item_runtime.gd`、`run_state.gd`、`battle_authority.gd`、
     `game_hud.gd`、`test_scene_controller.gd` 与 `localization.gd`。
   - 节奏：新增 `campaign/level_pacing.gd`，接入 `level_wave_director.gd` 与
     `test_scene_controller.gd`；45 关确定性扩波，Boss 波原样保留，无头默认关闭。
   - 测试：`hex_augment_smoke` 105/0、`level_pacing_smoke` 361/0；回归
     `all_levels_smoke` 309/0、`campaign_smoke` 45 关全 PASS、`wave_pacing_smoke` 1340/0、
     `localization_smoke` 33/0、`localization_flow_smoke` 83/0、`hud_clarity_smoke` failed=0、
     `ui_flow_smoke` 167/0、`accessibility_smoke` 65/0、`panels_smoke` 28/0、
     `downed_revive_smoke` 13/13、`affix_smoke` 35/0、`run_state_smoke` 28/0、
     `heavy_units_smoke` 47/0、`relic_smoke` 23/0、`enemy_roster_smoke` 51/0、
     `room_mode_smoke`/`room_route_smoke`/`room_objective_smoke` failed=0、
     `boss_phase_smoke` 50/0、`boss_telegraph_smoke` 15/0、`hero_actions_smoke` 360/0、
     `keep_awake_smoke` 6/0、`roster_sync_smoke` 11/0、`verify_network_surface.ps1` 91/0。
   - 合并：rebase 到 `f8621f8`，解决 `test_scene_controller.gd` 与 `meta/localization.gd`
     冲突，保留远端的本地化结算后缀/防休眠/名单同步改动；新增 `result.suffix_duration`
     并让结算用时随语言切换。
   - 截图：`tests/capture_hex_ui.*` 窗口实拍三张图，归档
     `D:\deepseek\game\UI设计图\2026-12-24-hex`。

## 7. 下一步建议

1. **把重新打包的 `build/verify/LuanshiFenghuo_v0.6.2_win64.zip` 拷到另一台
   没装 Godot 的电脑，双击验证主菜单、开一局和联机入口**；本机解压核对与
   无头启动已通过，仍缺干净机实跑。
2. **用两个真实 Steam 账号跨网络跑完整一局**（公开建房、邀请、加入、Boss、
   掉线重连、通关结算），再切换正式 App ID 并配置 Steamworks 后台。
3. **4 名真人局域网/Steam 跑一整局**，重点观察 4 人难度、主机退出交接、
   长局内存与延迟；本机 4 进程 30 分钟自动化已跑完，下一步需要真人整局，
   必要时再补 60 分钟自动化。
4. **预告片 v1 已生成（静帧剪辑版）**；如需更接近实机的效果，下一步用
   0.6.2 导出包录 30–60 秒真实战斗/Boss 画面替换为 v2。
5. **继续打磨其余 Boss 与真人平衡**：吕布/张角二阶段专属机制已落地，
   其余 Boss 仍共用通用 AI 骨架；火攻+风向等章节组合需要真人多局调参。
6. **补色盲模式与真实手柄验收**：先落入
   `docs/accessibility-colorblind-research.md` 的红色弱/绿色弱配色与形状辅助，
   再用真实手柄走一遍菜单链并截图留档。
7. **真人试玩校准 20 分钟节奏与海克斯强度**：先用当前导出包跑完一整章记录实际
   用时（对照 `level_pacing_smoke` 的 1160–1222 秒估算），再按实测调整
   `level_pacing.gd` 的每敌/房间常数与 `hex_database.gd` 的数值；
   同时确认联机下各玩家独立选强化、断线重连后强化条恢复。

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
