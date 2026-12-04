# AGENTS.md — 乱世烽火（luanshi-fenghuo）

给 AI 编码代理（Codex / Claude / 其他）的项目说明书。**动手前先读完这一页。**

> 多 AI 并行开发（Codex + DeepSeek）时，先读 `docs/ai-split-handoff.md`：里面有写集分工、接口契约、提交规则和一键自检脚本 `tests/verify_handoff.ps1`。跨线改文件前先写 `docs/ai-inbox.md`。

---

## 1. 项目是什么

三国题材 2D 横版合作肉鸽动作游戏，Godot **4.2.2** + **GDScript**。

- **引擎锁定 Godot 4.2.2，不转 Unity / 不升 4.3+**（4.3 改了 tile 与资源格式，会大面积坏档）。
- 中文项目名「乱世烽火」，目录名 `DY`，git 远程 `https://github.com/zj4833887/luanshi-fenghuo.git`。
- 当前规模：92 个 `.gd`、约 15,400 行、7 章 25 关、6 武将、7 Boss、单人 + ENet 局域网联机。

---

## 2. 本机环境（照抄即可跑）

| 用途 | 路径 |
| --- | --- |
| Godot GUI | `C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.2.2-stable_win64.exe` |
| Godot 无头 console | 同目录 `godot_console.exe`（已配好，见下） |
| git | `C:\Program Files\Git\cmd\git.exe`（**不在默认 PATH**，需先加） |
| Python + Pillow | `C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe` |

`godot_console.exe` 与 `godot.exe` **已在该目录建好**（console 版要求同目录有 `godot.exe`，缺了会报 `Main executable ... godot.exe not found`）。
但该目录**不在 PATH**，每次开新终端先：

```powershell
$g = 'C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe'
$env:Path = "$g;C:\Program Files\Git\cmd;$env:Path"
```

之后即可直接用 `godot_console.exe`（`tests/run_pair.ps1` 也依赖这个名字）。

---

## 3. 跑起来

```powershell
cd C:\Users\18406\Documents\ChatGPT\DY
godot_console.exe --headless --editor --quit-after 400   # 首次/换素材后：生成 .import
godot_console.exe --path .                                # 正常运行（有窗口）
```

主场景 `res://game/scenes/menus/main_menu.tscn`。

**改完 `.tscn` / 新增资源后，必须无头跑一次 `--editor --quit-after`**，否则运行时报资源缺失。

---

## 4. 测试：改完必跑

单个冒烟（最常用，秒级）：

```powershell
godot_console.exe --headless --path . res://tests/<name>.tscn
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
8. **Steam 传输层未接**：当前只有 ENet 直连/局域网，**不要承诺 Steam 好友邀请可用**。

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

## 9. 当前真实状态（2026-12-04 核对，勿信旧文档）

**已完成（有测试证明）：**
- 7 章 25 关、6 武将、7 Boss、38 道具（25 五行 + 5 遗物 + 5 诅咒 + 3 锦囊）、五行 3 件套。
- **倒地救援已完整实现**：倒地→30 秒计时→救援进度→取消重置→30% 血复活→1.5 秒无敌→超距拒绝。测试 `tests/downed_revive_smoke.tscn` **13/13 PASS**。（`docs/status-report.md` 里"倒地救援未实现"已过时。）
- ENet 局域网：大厅、4 人上限、主机权威、迟加入快照、断线重连（5 次）。
- 目标机制：坚守、守城、斩将、夺旗、突围、护送、焚粮、Boss、血祭祭坛。
- 5 层视差背景 + 地面 tile（9 个背景 ID）。
- 手柄映射、音频调度、打击手感（顿帧/震屏/闪白）。

**最近一轮已落地（提交 `d986f2a`）**：
- 设置面板（音量/画质/按键）、商店与背包、`GameSettings` / `RunState` 两个 autoload。
- 精英词缀真正生效：召唤（summoner）与火矢（fire-arrow），有 `tests/affix_smoke.tscn` 覆盖。
- 暂停菜单改模态、修复暂停期间仍能操作的问题。

**真实缺口（按可做性排序）：**

| 优先级 | 任务 | 说明 |
| --- | --- | --- |
| P0 | **真 2.5D 接主线** | 原型 `lane_25d.tscn` 已跑通八方向+脚底排序+纵深判定，需接进正式关卡与联机 |
| P0 | **Steam 传输层** | GodotSteam + Lobby + P2P，保留 ENet 作局域网调试通道 |
| P1 | **角色 1 被动 + 4 主动 + 1 变体** | 现在每人只有 1 个主动技能；先做关羽、赵云 |
| P1 | **精英词缀补全** | 召唤/火矢两个词缀只接了名字，行为未生效 |
| P1 | **新敌人**：盾兵/骑兵/投石车/术士/藤甲兵/猛兽 | ✅ 已全部落地（9 种单位） |
| P1 | **章节机制**：火攻蔓延/夜袭/水战/风向/毒瘴/草船借箭 | 现在只有命名 |
| P2 | UI 设计稿 → Godot `Theme` + 九宫格 | 设计稿在 `docs/ui-design.md` |
| P2 | 4 人真机联机压测、长稳测试 | 现在自动化只有 2 进程 |

**美术缺口**（需画师，非代码任务）：张飞/华雄原创动作条带、精英将领、5 个占位 Boss、13 张头像改 1024 透明 PNG、30 个道具图标。

---

## 10. 给代理的工作方式建议

1. **先读**：本文件 → `docs/status-report.md` → 你要改的那个脚本。
2. **小步改**：一次一个功能点，改完立刻跑对应冒烟测试。
3. **别信文档写的"未实现"**：`docs/` 里部分内容滞后（如倒地救援），**以代码和测试为准**。
4. **改完更新**：动了功能就顺手更新 `docs/status-report.md` 对应条目。
5. **不确定就问**：涉及联机权威、存档格式、素材覆盖这类破坏性改动，先说方案再动手。
