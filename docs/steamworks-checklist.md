# Steamworks 上架清单与平台层说明

> 适用版本：`0.6.1`（Godot 4.4.1 + GodotSteam 4.24）
> 当前测试 App ID：`480`（Spacewar）。正式上架前必须换成 Steamworks 后台分配的真实 App ID。
> 本文是工程与后台配置清单，不替代 Valve 官方文档、IARC 问卷或法律意见。

## 1. 平台层文件与职责

| 文件 | 职责 |
| --- | --- |
| `game/scripts/network/steam_session.gd` | App ID 解析、惰性初始化、Lobby、成就、Steam Cloud、Rich Presence 的底层封装；Steam 不可用时返回 false / 空数据。 |
| `game/scripts/meta/steam_platform.gd` | 自动加载 `SteamPlatform`；成就常量与条件刷新、云存档 helper、Rich Presence 状态联动、事件监听。 |
| `project.godot` | `config/version="0.6.1"`；`[autoload]` 末尾注册 `SteamPlatform`。 |
| `export_presets.cfg` | 两个 Windows 预设已填公司名、版权、`0.6.1.0` 版本号，并把 `steam_appid.txt` 加入 `include_filter`。 |
| `steam_appid.txt` | 仓库内保持 `480`，供自动化测试与本地 Spacewar 联调；**不能作为正式包的唯一 App ID 来源**。 |
| `tests/steam_platform_smoke.tscn` | 76 项冒烟：App ID 解析、成就常量、无 Steam no-op、云存档 helper、导出字段、自动加载可加载。 |

`SteamPlatform` 的自动加载顺序必须在 `NetworkManager`、`CombatEventBus`、`GameSettings`、`Progression`、`MetaProgression` 之后；当前放在 `[autoload]` 最后一行。

## 2. 正式 App ID 切换步骤

### 2.1 解析优先级

`SteamSession.resolve_app_id()` 的优先级：

1. 环境变量 `LUANSHI_STEAM_APP_ID`（最高，适合 CI/发布脚本注入）
2. 编辑器/工程内运行：`res://steam_appid.txt`
3. 编辑器/工程内运行：可执行文件同目录 `steam_appid.txt`
4. 导出包运行：可执行文件同目录 `steam_appid.txt`
5. 导出包运行：`res://steam_appid.txt`（打进 PCK 的内嵌文件）
6. 兜底 `480`

> 导出包把“可执行文件同目录”放在 `res://` 之前，是为了让正式包无需重新打包也能用外置 `steam_appid.txt` 覆盖内嵌测试 ID。编辑器/工程内运行则优先 `res://`，避免 Godot 安装目录里恰好有别的 `steam_appid.txt` 干扰。

### 2.2 操作步骤

1. 在 Steamworks 后台创建游戏，记下真实 App ID（纯数字）。
2. 在后台启用 Steam Cloud、配置成就、Rich Presence（见后文）。
3. 本地联调任选其一：
   - 设置环境变量：`set LUANSHI_STEAM_APP_ID=<真实AppID>`（PowerShell 用 `$env:LUANSHI_STEAM_APP_ID="<真实AppID>"`）；
   - 在导出包 `.exe` 同目录放一个内容为真实 App ID 的 `steam_appid.txt`。
4. 正式发布包必须保证解析结果等于真实 App ID：
   - 推荐做法：发布流水线设置 `LUANSHI_STEAM_APP_ID`，或导出后在 `.exe` 同目录放真实 App ID 的 `steam_appid.txt`；
   - 也可以在发布分支把仓库 `steam_appid.txt` 改成真实 App ID 后重新导出；
   - **不要把内容为 `480` 的 `steam_appid.txt` 作为正式包的唯一来源发给玩家**，否则 `steamInitEx(480)` 会连到 Spacewar 测试 App。
5. 仓库主分支若继续跑 `tests/steam_transport_smoke.gd`，该测试会断言 `steam_appid.txt == "480"`。建议主分支保持 `480`，用环境变量或外置文件给正式包注入真实 App ID；若直接改仓库文件，需同步更新该断言。
6. 用**导出的 exe**（不是编辑器运行）从 Steam 库启动测试一次，确认：
   - 日志中 `Setting breakpad minidump AppID = <真实AppID>`；
   - Steam 覆盖层可打开；
   - `NetworkManager.steam.active_app_id` 等于真实 App ID。

### 2.3 已知发布注意事项

- 当前代码未调用 `SteamAPI_RestartAppIfNecessary`。从 Steam 库启动没有问题；如果玩家绕过 Steam 直接双击 exe，Steam 未运行时会按设计 no-op（单机/ENet 仍可用），但不会自动拉起 Steam。正式上架前可评估是否增加重启到 Steam 的检查。
- Steam 覆盖层在编辑器里运行常常不可用，必须用导出包测试。
- `include_filter` 目前包含 `steam_appid.txt`。若正式发布策略是不带该文件，请从发布分支的 `include_filter` 移除，并确保由环境变量或外置文件提供真实 App ID。

## 3. Steam Cloud 设置

### 3.1 后台配置

1. Steamworks → Steam Cloud → 启用 Steam Cloud。
2. 使用 Cloud API（`ISteamRemoteStorage`），不是 Auto-Cloud；当前代码直接调用 `fileWrite` / `fileRead` / `fileExists` / `getFileSize`。
3. 配额建议至少 1 MiB（当前 3 个 `.cfg` 文件通常只有几 KB）；文件数上限至少 10。
4. 无需在后台预先登记文件名；但文件名必须与代码一致：

| Cloud 文件名 | 本地路径 | 说明 |
| --- | --- | --- |
| `settings.cfg` | `user://settings.cfg` | 音量、画质、分辨率、键位、震动、无障碍 |
| `progression_save.cfg` | `user://progression_save.cfg` | 章节解锁、图鉴、挑战、难度 |
| `meta_progression.cfg` | `user://meta_progression.cfg` | 魂火、天赋等级、累计局数 |

`user://run_save.cfg`（单局临时进度）**不参与云同步**，避免不同机器/不同队友的局内状态互相覆盖。

### 3.2 代码行为

- 启动时（非 headless 且 Steam 可用）：`SteamPlatform._bootstrap()` 调用 `restore_all_saves_from_cloud(false)`，**只补回本地缺失的存档，不覆盖已有本地文件**；随后刷新成就并设置主菜单 Rich Presence。
- 进度变化（每 2 秒轮询 `Progression` / `MetaProgression` 签名）和退出时（`_exit_tree`）自动调用 `sync_all_saves_to_cloud()`。
- 手动接口：
  - `SteamPlatform.sync_save_file(local_path, cloud_name)` / `restore_save_file(local_path, cloud_name, overwrite)`
  - `SteamPlatform.sync_all_saves_to_cloud()` / `restore_all_saves_from_cloud(overwrite = false)`
  - 底层：`SteamPlatform.save_cloud_file(name, bytes)`、`load_cloud_file(name)`、`cloud_file_exists(name)`
- 文件名安全校验：拒绝空名、`..`、以 `/` 或 `\` 开头、包含 `:`；单文件上限 4 MiB。
- 全部接口在 Steam 不可用或 headless 测试下安全返回 `false` / 空 `PackedByteArray`，不会抛错。

### 3.3 验证方法

1. 两台机器（或同一 Steam 账号切换设备）分别运行导出包，确认缺失存档会自动从云恢复。
2. 在游戏内修改设置/通关一局，退出后重新启动，确认 Steam Cloud 时间戳更新。
3. 需要强制用云端覆盖本地时，手动调用 `SteamPlatform.restore_all_saves_from_cloud(true)`，再重启或等待 `_reload_runtime_state()` 生效。
4. 用 Steam 客户端的“Steam Cloud”状态/冲突提示检查是否有文件冲突；正式发布前决定是否开启 Steam 的云冲突 UI。

## 4. 成就列表与触发点

### 4.1 后台创建要求

在 Steamworks → 统计与成就中，按下面的 **API ID 原样**创建成就（大小写敏感，全部小写蛇形），并上传 64×64 的未解锁/已解锁图标：

| API ID | 显示名 | 说明 | 代码触发点 |
| --- | --- | --- | --- |
| `first_clear` | 初战告捷 | 首次通关任意章节 | `Progression.cleared_chapters.size() >= 1` |
| `boss_slayer` | 斩将夺旗 | 通关 3 个不同章节 | `Progression.cleared_chapters.size() >= 3` |
| `campaign_clear` | 烽火平定 | 通关全部 5 个主线章节 | `chapter1`–`chapter5` 均在 `cleared_chapters` |
| `all_chapters` | 乱世终章 | 通关全部 7 个章节（含隐藏） | 5 主线 + `hidden_nazhong` + `hidden_beimang` |
| `coop_4p` | 四人同心 | 4 名玩家在同一房间集结 | `player_registered` / `connected` 时人数或 Steam Lobby 成员 ≥ 4 |
| `all_heroes` | 群英荟萃 | 解锁全部 6 名武将 | `Progression.unlocked_characters.size() >= 6` |
| `relic_hunter` | 寻宝初成 | 图鉴发现 10 件道具 | `Progression.discovered_items.size() >= 10` |
| `collector` | 宝库通鉴 | 图鉴发现 25 件道具 | `Progression.discovered_items.size() >= 25` |
| `slayer_100` | 百人斩 | 单局击杀达到 100 | `Progression.best_kills >= 100` 或挑战标记 `slayer_100` |
| `cycle_3` | 轮回不息 | 进入第 3 次轮回 | `Progression.highest_cycle >= 3` |
| `veteran` | 百战之躯 | 累计完成 10 局 | `MetaProgression.total_runs >= 10` |
| `challenge_master` | 挑战者 | 解锁 5 个挑战标记 | `Progression.challenge_flags.size() >= 5` |

### 4.2 代码行为

- 常量定义在 `SteamPlatform.ACH_*` / `ACHIEVEMENT_IDS` / `ACHIEVEMENT_META`。
- 解锁入口：
  - `SteamPlatform.refresh_achievements()`：启动、进度签名变化（2 秒轮询）、Boss 击杀事件、开局/返回地图时调用；
  - `SteamPlatform.unlock_achievement(id)`：手动解锁；
  - `SteamPlatform.is_achievement_unlocked(id)`：查询；
  - 底层 `SteamSession.unlock_achievement(id)` 会调用 `Steam.setAchievement()` 并立刻 `Steam.storeStats()`。
- `clear_achievement(id)` 只在底层 `SteamSession` 提供，用于 QA/测试控制台，不接入 UI。
- 未解锁条件不满足、Steam 未运行或成就尚未在后台创建时，接口返回 false，不崩溃。

### 4.3 当前限制与注意

- **联机成就归属**：当前 `Progression` 只在主机/离线模式写入，客户端不会收到主机的 `cleared_chapters` 等数据。因此合作模式下 `first_clear`、`campaign_clear` 等剧情成就会在主机端解锁；`coop_4p` 通过玩家列表在两端都能触发。若要让客户端也解锁剧情成就，下一阶段需要主机→客户端成就 RPC（或由主机同步进度快照）。
- **`all_heroes`**：当前版本默认解锁全部 6 名武将，所以会在首次同步时直接解锁；如果后续改为逐个解锁，条件本身无需修改。
- Spacewar（480）没有配置这些成就，`setAchievement` 可能返回 false；必须在真实 App ID 下验证解锁。
- 测试前可用 `SteamSession.clear_achievement(id)` 重置单个成就，或使用 Steamworks 的测试工具。

## 5. Rich Presence

### 5.1 状态与文本

| 状态 | `status` 文本 | 典型触发 |
| --- | --- | --- |
| `menu` | 主菜单 | 启动、断线、返回主菜单 |
| `lobby` | 大厅集结中 | Steam 房间创建成功、网络连接成功、返回地图且仍在联机 |
| `in_game` | 战斗进行中 | `game_started`、非 Boss 关卡开始、Boss 战结束 |
| `boss` | Boss 战 | `level_selected` 的 `is_boss_level=true`，或当前战斗场景存在 `Boss_*` 节点 / `is_boss_level=true`（2 秒轮询同时覆盖单人模式） |

`detail` 键当前写入章节 ID（如 `chapter1`），用于区分进度。

### 5.2 接口

- `SteamPlatform.set_presence_state(state, detail = "")`
- `SteamPlatform.set_rich_presence(key, value)`
- `SteamPlatform.clear_rich_presence()`
- 底层对应 `SteamSession.set_rich_presence()` / `clear_rich_presence()`。

### 5.3 后台与验证

- 当前直接写入明文 `status` / `detail`；好友列表/覆盖层是否显示以及显示方式取决于 Steam 客户端与后台 Rich Presence 配置。如果后续要做多语言或稳定展示，再在 Steamworks 配置 `steam_display` 与本地化 token，并修改 `set_presence_state`。
- 验证方式：两个 Steam 账号互为好友，启动游戏后检查好友列表状态是否随菜单/大厅/战斗/Boss 变化；关闭游戏后状态应消失。

## 6. 年龄分级 / 内容问卷草稿

> 以下为填写 Steamworks 内容问卷与 IARC 分级时的草稿，最终以 Valve/IARC 实际问卷和地区要求为准。

- **游戏类型**：2D 横版动作、轻度肉鸽、1–4 人合作。
- **暴力**：卡通/水墨风格战斗；敌兵与 Boss 被击败后倒地并化为烟雾消散；无肢解、无写实血腥、无断肢特写。
- **血腥/恐怖**：无写实血腥；含“血祭祭坛”等暗黑奇幻主题文字与场景元素，但无血液喷溅特写。
- **性/裸露**：无。
- **粗口/冒犯性语言**：无（发布前需再核对全部文本）。
- **酒精/烟草/毒品**：无。
- **赌博**：游戏内有“赌坊”玩法，使用局内虚拟金币，**无真实货币下注、无现金兑换、无开箱付费**。如问卷询问“模拟赌博”，建议如实勾选并说明为虚拟货币。
- **在线互动**：Steam 大厅、邀请、公开房间列表、ENet 直连/局域网；无游戏内聊天、无语音、无用户生成内容（UGC）。
- **内购**：当前无内购、无 DLC、无订阅。
- **建议年龄**：12+ / Teen（以 IARC/Steam 实际评级为准）。

## 7. 隐私政策草案

> 发布前请把方括号中的主体、联系邮箱替换为真实信息，并由法务/发行复核。以下内容与当前代码行为一致。

**《乱世烽火》隐私政策（草案）**

最后更新：2026-12-17

1. **我们收集什么**
   - 本游戏不包含遥测、广告 SDK、行为分析或崩溃上报服务。
   - 游戏设置、章节进度、魂火/天赋等存档默认保存在玩家本机（Godot `user://` 目录，Windows 通常位于 `%APPDATA%\Godot\app_userdata\乱世烽火`）。
   - 如果玩家启用 Steam Cloud，上述部分存档会由 Valve 的 Steam 服务同步；该同步受 Steam 隐私政策约束。
2. **联机时传输什么**
   - 通过 Steam 联机时，游戏使用 Steam 大厅/ID 建立连接，并向其他玩家显示 SteamID、Steam 昵称、房间信息和游戏状态（Rich Presence）。
   - 通过 ENet 直连/局域网联机时，玩家设备之间会直接交换 IP 地址与端口，用于建立点对点连接。
   - 当前版本没有开发者自建服务器，不把联机数据上传到开发者服务器。
3. **我们如何使用数据**
   - 仅用于在本机保存进度、通过 Steam 展示成就/云存档/好友状态，以及在玩家之间建立联机会话。
   - 我们不出售、不共享玩家个人数据用于广告或营销。
4. **数据保存与删除**
   - 本机存档可由玩家直接删除 `user://` 下对应 `.cfg` 文件，或在游戏内重置相关进度。
   - Steam Cloud 中的副本可通过 Steam 客户端的云存档管理或 Steam 隐私设置删除。
   - 开发者不保留服务器端玩家数据库，因此没有额外的服务器删除流程。
5. **儿童隐私**
   - 本游戏不主动收集儿童个人信息；如适用地区法律要求，请通过下方联系方式联系我们。
6. **政策变更**
   - 重大变更会更新本政策日期并在商店页/游戏内公示。
7. **联系方式**
   - 主体：[待填写]
   - 邮箱：[待填写]

## 8. 版本号策略

- 游戏版本使用语义化版本 `MAJOR.MINOR.PATCH`：当前 `project.godot` 为 `0.6.1`。
- Windows 文件版本/产品版本使用四段式：`0.6.1.0`，两个导出预设（`Windows Desktop`、`Windows Debug`）保持一致。
- 功能/内容批次升 MINOR，修复升 PATCH，正式上架后破坏性变更才升 MAJOR。
- **联机协议或房间字段变化必须升版本**：Steam 房间列表按 `ProjectSettings` 的 `application/config/version` 过滤（`SteamSession.KEY_VERSION`），不同版本互相看不到房间。所有玩家需使用同一版本。
- 每次发布流程：改 `project.godot` 与 `export_presets.cfg` 两处版本号 → 跑回归 → 导出 Windows/Linux → 上传 SteamPipe depot → 设置 beta 分支测试 → 再 set live。

## 9. Steam Deck 注意点

- Steam Deck 运行 Linux；Windows `.exe` 需要 Proton，优先准备 **Linux x86_64 导出**（Godot 4.4.1 Linux 模板 + `addons/godotsteam/linux64`）。
- 手柄：游戏已有键鼠/手柄映射与震动（`InputSetup`、`tests/gamepad_binding_smoke.tscn`）；需在 Deck 上逐项确认移动、攻击、翻滚、技能、交互/救援、菜单返回。
- 分辨率：Deck 为 1280×800（16:10），而工程基准是 1920×1080（16:9），当前拉伸策略为 `canvas_items` + `keep`；需检查黑边、HUD 字号、Boss 血条与提示是否可读。
- 性能：目标 60 FPS；在 Deck 上检查大量敌人、Boss 弹幕、光照/前景层时是否掉帧，必要时用低画质档（`GameSettings.quality_index`）测试。
- 渲染：项目使用 `mobile` 渲染器，移动端回退 `gl_compatibility`；验证 Vulkan/OpenGL 两条路径，避免 Deck 上黑屏或着色器编译卡顿。
- 系统行为：测试休眠/唤醒后的音频、输入、Steam Cloud 同步与联机重连；确认没有启动器、没有额外运行库安装步骤。
- 覆盖层：Steam Deck 上按 Steam 键呼出覆盖层，验证邀请好友与成就提示。
- 上架前用 Steamworks 的 Steam Deck 兼容性检查清单逐项自测，再提交 Valve 验证。

## 10. 导出前检查项

- [ ] 正式 App ID 已注入，导出包解析结果不是 `480`；没有把测试 `steam_appid.txt` 当成正式包唯一来源。
- [ ] Steamworks 后台：App ID、Steam Cloud 配额、12 个成就（ID 完全一致 + 图标）、Rich Presence、年龄/内容问卷、隐私政策 URL 已配置。
- [ ] `export_presets.cfg`：`company_name`、`copyright`、`file_version/product_version = 0.6.1.0`、`include_filter` 与 `exclude_filter` 复核。
- [ ] GodotSteam 运行库随导出包带上：`addons/godotsteam/win64/steam_api64.dll` 与 `libgodotsteam.windows.template_release.x86_64.dll`（Linux 对应 `linux64`）。
- [ ] 用**导出后的 exe** 从 Steam 库启动，测试覆盖层、Lobby 创建/加入/邀请/离开、公开房间列表版本过滤、重连。
- [ ] 验证成就：真实 App ID 下至少手动触发 `first_clear`、`coop_4p`，确认 Steam 客户端弹出提示并持久化。
- [ ] 验证云存档：写入/读取/缺失恢复/退出同步；确认 `run_save.cfg` 未被同步。
- [ ] 验证 Rich Presence：主菜单 → 大厅 → 战斗 → Boss → 返回地图/断线，好友列表显示正确。
- [ ] 验证无 Steam / 离线：单机与 ENet 局域网可玩，Steam 封装接口安全 no-op，不崩溃。
- [ ] 跑回归：`steam_platform_smoke`（76/0）、`steam_transport_smoke`（29/0）、`run_state_smoke`（28/0）、`ui_flow_smoke`（167/0），以及完整回归集。
- [ ] SteamPipe 上传 beta 分支，在干净机器和 Steam Deck 上安装测试后再 set live。

### 当前已知缺口（不阻塞本轮，但上架前需决策）

1. 合作模式下客户端不写 `Progression`，剧情成就目前只在主机/离线解锁；需要主机→客户端同步。
2. 未调用 `SteamAPI_RestartAppIfNecessary`，从 Steam 外直接启动不会自动拉起 Steam。
3. `steam_appid.txt` 的 `480` 必须通过发布流程覆盖/替换，不能作为正式包结果。
4. `all_heroes` 因当前默认全武将解锁，会在首次同步直接解锁；若后续改为逐个解锁则自然生效。
5. Steam 商店页胶囊图、截图、预告片、Steam Deck 实机验证与正式年龄分级尚未完成（属发行素材/后台工作，不在代码平台层内）。
