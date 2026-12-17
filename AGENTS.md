# AGENTS.md — 乱世烽火（luanshi-fenghuo）

给 AI 编码代理（Codex / Claude / 其他）的项目说明书。**动手前先读完这一页。**

> 多 AI 并行开发（Codex + DeepSeek）时，先读 `docs/ai-split-handoff.md`：里面有写集分工、接口契约、提交规则和一键自检脚本 `tests/verify_handoff.ps1`。跨线改文件前先写 `docs/ai-inbox.md`。

---

## 1. 项目是什么

三国题材 2D 横版合作肉鸽动作游戏，Godot **4.4.1** + **GDScript**。

- **引擎已随 Steam 联机提交升级到 Godot 4.4.1**（`project.godot` features = "4.4"）。
  GodotSteam 4.24 的 GDExtension 要求 `compatibility_minimum = "4.4"`，
  `SteamMultiplayerPeer` 与 Steam Lobby 在 4.2.2 下无法加载，别再用 4.2.2 跑本项目。
- 中文项目名「乱世烽火」，目录名 `DY`，git 远程 `https://github.com/zj4833887/luanshi-fenghuo.git`。
- 当前规模：7 章 45 关、6 武将、10 个 Boss、56 件道具（8 遗物）、单人 + ENet 局域网 + Steam Lobby 联机。

---

## 2. 本机环境（照抄即可跑）

| 用途 | 路径 |
| --- | --- |
| Godot 4.4.1 GUI | `D:\DY\tools\godot44\Godot_v4.4.1-stable_win64.exe` |
| Godot 4.4.1 无头 console | `D:\DY\tools\godot44\Godot_v4.4.1-stable_win64_console.exe` |
| git | `C:\Program Files\Git\cmd\git.exe`（**不在默认 PATH**，需先加） |
| Python + Pillow | `C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe` |

Godot 4.4.1 引擎放在 `D:\DY\tools\godot44`（不占 C 盘）。每次开新终端先：

```powershell
$g = 'D:\DY\tools\godot44'
$env:Path = "$g;C:\Program Files\Git\cmd;$env:Path"
$godot = "$g\Godot_v4.4.1-stable_win64_console.exe"
```

导出模板同样需要 4.4.1（`_templates/` 已被 gitignore）。

---

## 3. 跑起来

```powershell
cd D:\DY\luanshi-fenghuo
& $godot --headless --path . --editor --quit-after 600    # 首次/换素材后：生成 .import
& $godot --path .                                         # 正常运行（有窗口）
```

主场景 `res://game/scenes/menus/main_menu.tscn`。

**改完 `.tscn` / 新增资源后，必须无头跑一次 `--editor --quit-after`**，否则运行时报资源缺失。

---

## 4. 测试：改完必跑

单个冒烟（最常用，秒级）：

```powershell
& $godot --headless --path . res://tests/<name>.tscn
```

**判定标准看末尾那行 `RESULT ...`，两种格式都要认得：**

| 格式 | 例子 | 判定 |
| --- | --- | --- |
| 逐项 | `RESULT a:PASS b:PASS c:FAIL` | 含 `FAIL` 即失败 |
| 汇总 | `RESULT total=169 failed=0` | `failed=` 必须为 0 |

脚本式冒烟：

```powershell
godot_console.exe --headless --path . --script tests/all_levels_smoke.gd
```

双进程联机回归（主机 + 客户端各一个进程）：

```powershell
powershell -NoProfile -File tests\run_pair.ps1 -HostScene lobby_host -ClientScene lobby_client -Prefix lobby_local -TimeoutSeconds 60
powershell -NoProfile -File tests\run_pair.ps1 -HostScene combat_host -ClientScene combat_client -Prefix combat_local -TimeoutSeconds 60
```

> 本机**没有 `pwsh`（PowerShell 7）**，只有 `powershell.exe`（5.1）。上面命令里写 `powershell`，别用 `pwsh`。

日志落 `tests/artifacts/`（**已 gitignore，永不提交**）。

### 提交前的最小回归集

```powershell
godot_console.exe --headless --path . res://tests/all_levels_smoke.tscn    # RESULT total=169 failed=0
godot_console.exe --headless --path . res://tests/campaign_smoke.tscn      # 95 PASS
godot_console.exe --headless --path . res://tests/downed_revive_smoke.tscn # 13 PASS
godot_console.exe --headless --path . res://tests/affix_smoke.tscn         # RESULT total=8  failed=0
godot_console.exe --headless --path . res://tests/panels_smoke.tscn        # RESULT total=26 failed=0
godot_console.exe --headless --path . res://tests/run_state_smoke.tscn     # RESULT total=28 failed=0
godot_console.exe --headless --path . res://tests/heavy_units_smoke.tscn   # RESULT total=47 failed=0
godot_console.exe --headless --path . res://tests/relic_smoke.tscn         # RESULT total=15 failed=0
godot_console.exe --headless --path . res://tests/enemy_roster_smoke.tscn  # RESULT total=51 failed=0
powershell -NoProfile -File tests\verify_network_surface.ps1               # 90 PASS
```

## 新增敌人时必做的四步（缺一步就不会真的出现）

1. `game/scripts/<unit>.gd` + `game/scenes/enemies/<unit>.tscn`（`groups=["enemies"]`）。
2. `game/scripts/campaign/level_waves.gd`：**追加**到 `ENEMY_ORDER`（索引会广播给客户端，
   **只能追加不能重排**）、加 `ENEMY_SCENES`、加 `enemy_unlock_chapter()` 分支。
3. `game/scenes/environment/test_plain.tscn`：加进 `enemy_scenes` 数组，**并同步 `load_steps`**
   （= ext_resource 数 + sub_resource 数 + 1）。
4. `game/scripts/combat/director_budget.gd` 的 `ENEMY_CARDS`：`id` / `cost` / `weight` /
   `min_tier` / `scene_index`（`scene_index` 必须等于它在 `ENEMY_ORDER` 里的下标）。

外加：`game/scripts/menus/codex_screen.gd` 的中文名表，否则图鉴里显示不出名字。
`tests/enemy_roster_smoke.tscn` 会自动校验以上四处是否一致。

**已知无害噪音**（不算失败）：
- `ObjectDB instances leaked at exit` / `Resources still in use at exit`
- `Can't change this state while flushing queries`（`all_levels_smoke` 退出时出现）
- `hit-stop`/物理相关 WARNING

---

## 5. 架构约定（照现有结构写，别自创）

### 自动加载（`project.godot` 的 `[autoload]`，全局可用）

| 名字 | 职责 |
| --- | --- |
| `NetworkManager` | ENet 主机/客户端、大厅、断线重连 |
| `BattleAuthority` | **主机权威结算中枢**：伤害、治疗、护盾、掉落、拾取、目标进度、救援 |
| `CombatEventBus` | 战斗事件总线（命中/击杀/受伤/技能） |
| `GameState` / `Progression` | 局外存档、章节解锁 |
| `GameSettings` / `RunState` | 设置项、局内金币/道具 |
| `InputSetup` | 键鼠 + 手柄映射（含中文输入法 keycode 修正） |
| `AudioDirector` | 音效调度 |

### 目录

```
game/scripts/{audio,campaign,characters,combat,enemies,environment,menus,meta,network,objectives,objects,prototype,ui,vfx}
game/scenes/{characters,enemies,environment,menus,network,objectives,objects,prototype,ui,vfx}
tests/            # 冒烟测试，*.gd + 同名 *.tscn
tools/            # Python/PS 素材管线
assets/           # 切好的图、音频（入库）
art_incoming/     # 画师原始交付（只入 README 和目录结构，大文件不入库）
docs/             # 设计与状态文档
```

### 联机铁律

- **敌人只在主机模拟**；客户端只发输入和请求。
- 任何影响战斗结果的数值（伤害/治疗/护盾/金币/道具/目标进度/救援）**必须走 `BattleAuthority`**，客户端只表现结果。
- 新逻辑若涉及多人，**同时想清楚"迟加入快照"怎么恢复**。
- 参考实现：`game/scripts/network/battle_authority.gd`（613 行，权威结算的唯一入口）。

### 代码风格

- GDScript，**4 空格缩进**，静态类型尽量写全（`func f(a: int) -> void:`）。
- 信号命名过去式：`downed_state_changed`、`revived`。
- 节点路径用 `@onready var x := $A/B`，不用 `get_node("...")` 字符串硬编码。
- 中文注释可以，**标识符一律英文**。

---

## 6. 别踩的坑（都是真踩过的）

1. **中文输入法吞按键**：已在 `InputSetup` 里用 `physical_keycode` 修正，**不要改回 `keycode` 字符串匹配**。
2. **`.godot/` 是缓存**，已 gitignore；资源不显示就先无头跑 `--editor --quit-after`。
3. **`.gitignore` 里有 `tools_*.gd`、`_tmp*`、`_dbg*`、`*.log`、`*.err`**：临时调试文件命名**别用这些前缀**，否则静默不入库。
4. **`tests/artifacts/` 永不提交**，`*.log`/`*.err` 同理。
5. **hit-stop 曾把整个游戏冻住**（`hit_stop_restorer.gd` 用墙钟恢复），改时间缩放相关逻辑前先看那个文件。
6. **Boss 图集曾被切成 18 列导致不可见**：切图统一走 `tools/slice_boss_strips.py`，别手切。
7. **真 2.5D 原型（`lane_25d.tscn`）未接主线**：正式关卡仍是单轴横版，别假设玩家能上下走位。
8. **Steam 传输层已接（需 Steam 客户端）**：`addons/godotsteam/` + `game/scripts/network/steam_session.gd`，
   Steam Lobby + `SteamMultiplayerPeer` P2P，测试 App ID 480（`steam_appid.txt`），
   正式上架前要换成自己的 App ID。ENet 仍保留为局域网/离线调试通道。
   Steam 建房后客户端也会收到 `lobby_joined`，`steam_session.gd` 只在 `pending_join_id`
   匹配时才把它当“加入成功”，别把这段守卫删掉。

---

## 7. 素材管线

画师交付 → `art_incoming/`（保持原目录）→ 用 `tools/` 切 → 落 `assets/`。

| 来源 | 目标 | 工具 |
| --- | --- | --- |
| `bosses/*/` 整版序列帧 | `assets/actors/`（18 帧） | `tools/slice_actor_sheets.py` |
| 单个透明 PNG（UI） | `assets/ui/` | 直接放 |
| 分层背景 `<id>_sky\|far\|mid\|near\|fore\|tile.png` | `assets/backgrounds/layers/` | `tools/ingest_backgrounds.py` |
| 头像 1024 | `assets/portraits/` | `tools/slice_portraits.py` |

九个背景 ID：`chapter1` `c2_hulao` `c2_luoyang` `chapter2` `chapter3` `chapter4` `chapter5` `hidden_nazhong` `hidden_beimang`。
**同尺寸同名覆盖即可，代码零改动**；换完跑 `--import` 或无头 `--editor --quit-after`。

---

## 8. 提交规矩

```powershell
git add -A
git status --short     # 确认没混进日志/截图/大素材
git commit -m "feat(scope): 一句话说清改了什么"
git push origin main
```

- **只推 `main`，不开新分支。**
- 提交信息用 `feat|fix|test|chore|docs(scope): ...` 前缀。
- 提交前跑过第 4 节最小回归集。
- **不要 `git add -f` 强推被 ignore 的东西。**

---

## 9. 当前真实状态（2026-12-17 核对，勿信旧文档）

**已完成（有测试证明）：**
- 7 章 45 关、6 武将、10 个 Boss、56 件道具（40 五行 + 8 遗物 + 5 诅咒 + 3 锦囊）、五行 3 件套、8 组五行协同。
- **Boss 专属神装保底**：`boss_database.gd` 每个 Boss 配 `relic`，`boss_generic.gd` 优先掉专属遗物，
  已拥有才回退到任意未拥有遗物（`tests/relic_smoke.tscn` 23/0）。
- **倒地救援已完整实现**：倒地→30 秒计时→救援进度→取消重置→30% 血复活→1.5 秒无敌→超距拒绝。测试 `tests/downed_revive_smoke.tscn` **13/13 PASS**。（`docs/status-report.md` 里"倒地救援未实现"已过时。）
- ENet 局域网 + IPv6 直连 + Steam Lobby：大厅、4 人上限、主机权威、迟加入快照、断线重连（5 次）。
  `tests/steam_transport_smoke.tscn` 在 Steam 运行时真实创建/离开 Lobby（29 PASS）。
- 目标机制：坚守、守城、斩将、夺旗、突围、护送、焚粮、Boss、血祭祭坛。
- 5 层视差背景 + 地面 tile（9 个背景 ID）。
- 手柄映射、音频调度、打击手感（顿帧/震屏/闪白）。
- Boss 场地机制 7 种覆盖 10 个 Boss（`environment/boss_arena.gd`）+
  7 条专属 BGM；章节机制新增 4 个关卡组合与 6 组教学提示。
- Steam 平台层：12 个成就、Steam Cloud 局外存档、Rich Presence、
  可配置 App ID（`meta/steam_platform.gd`、`network/steam_session.gd`）。
- 主机退出交接保存（可单人继续，不等同于主机迁移）与 4 进程自动化长稳
  （`tests/run_quad.ps1`，30 秒实跑 PASS）。
- 中/英文核心界面切换（`meta/localization.gd` + `data/i18n.csv`，覆盖主菜单/
  设置/HUD）。
- 可预览 Steam 商店素材 `docs/steam-store/` 与 Muse 需求单
  `docs/art-request-v9-steam.md`。

**最近几轮已落地**：
- 房间掉落更“胡”：战斗房掉率 55%，精英房 2 件，宝箱房 3 件；新增神装遗物 `R06 太平要术`、`R07 霸王戟`、`R08 青囊天书`。
- Steam Lobby 传输层、公开房间浏览器、Steam 好友邀请浮层（提交 `f8eab47`）。
- 引擎升级到 Godot 4.4.1 + GodotSteam 4.24（同上提交）。

**真实缺口（按可做性排序）：**

| 优先级 | 任务 | 说明 |
| --- | --- | --- |
| P0 | **Steam 正式 App ID** | 目前用测试 App ID 480（Spacewar），上架前换成自己的 App ID 并重新导出 |
| P0 | **异地干净电脑验证分发包** | 本机已用 4.4.1 导出 exe 并打成 zip，需拷到没装 Godot 的电脑双击验证 |
| P0 | **4 人/双账号真机验证** | 已有 4 进程 30 秒自动化，仍缺真实 4 人整局和双 Steam 账号跨网络 |
| P1 | **Boss 深度** | 已有 7 种场地机制与专属 BGM，但 10 个 Boss 仍共用通用 AI 骨架 |
| P1 | **章节机制组合与调平** | 已有 4 个组合和教学提示，仍需真人多局调参 |
| P2 | UI Theme + 九宫格 | 设计稿在 `docs/ui-design.md` |
| P2 | 英文覆盖、无障碍、长局性能 | 目前仅核心界面英文；缺 60 分钟长局与内存曲线 |
| P2 | 正式 Steamworks 后台 | 正式 App ID、成就/云配置、Steam Deck 验证未完成 |

**美术缺口**（需画师，非代码任务）：部分 Boss 仍共用/占位图集、新增 12 件道具图标是脚本生成的扁平图；
商店图目前是仓库素材合成预览版，Muse 正式图按 `docs/art-request-v9-steam.md` 交付。

---

## 10. 给代理的工作方式建议

1. **先读**：本文件 → `docs/status-report.md` → 你要改的那个脚本。
2. **小步改**：一次一个功能点，改完立刻跑对应冒烟测试。
3. **别信文档写的"未实现"**：`docs/` 里部分内容滞后（如倒地救援），**以代码和测试为准**。
4. **改完更新**：动了功能就顺手更新 `docs/status-report.md` 对应条目。
5. **不确定就问**：涉及联机权威、存档格式、素材覆盖这类破坏性改动，先说方案再动手。
