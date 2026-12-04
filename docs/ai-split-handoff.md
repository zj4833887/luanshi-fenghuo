# AI 分工与交接 · 乱世烽火

> 维护者：Codex（本文档由 Codex 维护，DeepSeek 只读；需要改规则请先发 `docs/ai-inbox.md`）
> 更新时间：2026-12-05 01:25
> 适用：Codex 与 DeepSeek Harness 在同一台机器、同一个工作树上并行开发

---

## 0. 五条硬规则（先读）

1. **同一工作树，文件实时共享**：按第 2 节的写集分工，**不跨线改文件**。
2. **任何时候 HEAD 必须可运行**：提交前跑本线冒烟；未提交的 WIP 也必须保持 GDScript 可解析，不能把树留在“打开就报解析错”的状态。
3. **提交只用显式路径**：`git add <file1> <file2>`，禁止 `git add -A`。
4. **不 push**：DeepSeek 只提交到本地 `main`；由 Codex 统一 `fetch + rebase + push origin main`。
5. **要改对方文件，先发信箱**：在 `docs/ai-inbox.md` 追加请求，等对方确认或落地后再动；**禁止双方同时编辑同一文件**。

---

## 1. 仓库与环境（只认这一份）

| 项 | 值 |
| --- | --- |
| 工作树 | `D:\DY\luanshi-fenghuo` |
| 远程 | `https://github.com/zj4833887/luanshi-fenghuo.git` |
| 分支 | `main`（只推 main，不开新分支） |
| 引擎 | Godot **4.2.2** + GDScript（不转 Unity、不升 4.3+） |
| 旧副本 | `C:\Users\18406\Documents\ChatGPT\DY` 是 stale 副本，**不要运行、不要修改** |

每次新开终端先设置 PATH（Godot console 与 git 都不在默认 PATH）：

```powershell
$g = 'C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe'
$env:Path = "$g;C:\Program Files\Git\cmd;$env:Path"
cd D:\DY\luanshi-fenghuo
```

- 本机只有 `powershell.exe` 5.1，**没有 `pwsh`**。
- Python + Pillow + PyMuPDF：`C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe`
- 测试日志落 `tests/artifacts/`，已 gitignore，永不提交。

---

## 2. 写集分工（文件所有权）

### 2.1 DeepSeek 线：分支房间 / 关卡流程

可写：

- `game/scripts/campaign/room_graph.gd`
- `game/scripts/environment/room_door.gd`
- `game/scripts/environment/room_manager.gd`
- `game/scripts/environment/test_scene_controller.gd`（**只改房间接入段**，别动玩家/网络/UI 段）
- `game/scripts/campaign/level_wave_director.gd`（manual mode 部分）
- `game/scripts/game_hud.gd`（**只改房间 chip**，其余 HUD 不动）
- `tests/room_mode_smoke.gd` / `.tscn`
- `tests/level_playthrough_smoke.gd`（房间相关断言）
- `docs/room-*.md`（新建房间设计/调参文档）

### 2.2 Codex 线：手感 / 战斗表现 / UI / 联机

可写：

- `game/scripts/player.gd`（移动、纵深、相机、受击反馈）
- `game/scripts/enemy.gd`（纵深 AI、难度缩放）
- `game/scripts/enemies/**`（`boss_generic.gd`、`boss_database.gd`、`boss_zhangjiao.gd`）
- `game/scripts/ui/**`、`game/scenes/ui/**`
- `game/scripts/menus/**`（`game_hud.gd` 除外）
- `game/scripts/network/**`、`game/scenes/network/**`
- `game/scripts/vfx/boss_telegraph.gd`
- `tests/` 下：`free_move_smoke`、`depth_skill_smoke`、`enemy_depth_smoke`、`boss_variety_smoke`、`ui_flow_smoke`、`hud_clarity_smoke`、`network_4p_smoke`、`downed_revive_smoke`、`feel_smoke`
- `assets/**`、`tools/**`、`art_incoming/**`（素材管线）
- `docs/ai-split-handoff.md`、`docs/ai-inbox.md`、`tests/verify_handoff.ps1`

### 2.3 冻结区（改之前必须发信箱并等回复）

- `project.godot`（autoload / 输入映射 / 主场景）
- `game/scenes/environment/test_plain.tscn`（关卡骨架、`load_steps`）
- `game/scenes/characters/player.tscn`（玩家场景结构、节点路径）
- `game/scripts/combat/battle_authority.gd`（联机权威结算，Codex 4 人线正在改）
- `game/scripts/input_setup.gd`
- `assets/**` 下的文件名/目录约定

> 冻结区不等于“永不改”，而是**只能有一方在改，且改完立刻跑全量自检**。

---

## 3. 边界接口契约（谁都不能破坏）

### 3.1 玩家 ↔ 房间管理器

`room_manager.gd` 通过 `get_tree().get_nodes_in_group("players")` 找玩家，并直接读写：

```gdscript
player_node.global_position
player_node.velocity
player_node.get_node_or_null("Camera2D")   # 设 limit_left/right/top/bottom
```

Codex 必须保证：

- 玩家节点始终在 `"players"` 组里。
- 节点路径 `Camera2D` 不变；相机 `offset/zoom` 可做手感，但**不要覆盖 `limit_*`**（limit 归房间线管）。
- 以下公开成员不改名、不删：
  - `network_owner_id: int`
  - `is_local_player: bool`
  - `depth_offset: float`、`depth_limit: float`
  - `DEPTH_Y_SCALE`（敌人用它同步视觉纵深）
  - `setup_network_owner(owner_id: int, local: bool)`
  - `apply_character_data(character: Dictionary)`
  - `take_damage(amount: int, source_position: Vector2)`
  - `heal(amount: int)`、`add_shield(amount: int)`

DeepSeek 必须保证：

- 换房时只挪 `global_position` 并把 `velocity` 清零，不改玩家内部状态机。
- 不把玩家 `depth_offset` 重置为 0（否则玩家的纵向站位会被房间切换吞掉）。

### 3.2 房间图 ↔ 关卡控制器

```gdscript
# 生成
RoomGraph.build(wave_count: int, has_boss: bool, seed_value: int) -> Dictionary

# 房间节点字段
{ "id": int, "layer": int, "column": int, "wave": int, "kind": String }
RoomGraph.has_combat(node: Dictionary) -> bool

# 管理器
RoomManager.setup(controller: Node, graph: Dictionary) -> void
RoomManager.connect_director(director: Node) -> void
RoomManager.current_node() -> Dictionary
RoomManager.begin_current_room() -> void
RoomManager.enter_node(node_id: int) -> void

# 信号
room_started(index: int, total: int)
room_cleared(index: int, total: int)
branch_chosen(from_node: int, to_node: int)
```

种子规则（主机/客户端必须一致）：

```gdscript
var graph_seed: int = run_seed + cycle_count * 104729 + hash(level_id)
```

### 3.3 波次导演（manual mode）

```gdscript
wave_director.set_manual_mode(true)
wave_director.start_wave(node.wave)
wave_director.finish_level()      # 最终房清完后交还控制权
wave_director.total_waves() -> int
```

- 房间模式下**不要**再让波次导演自动串行推进。
- Boss 关（`is_boss_level`）不走房间图，保持原流程。
- 最终房必须 `finish_level()`，否则结算不触发。

### 3.4 HUD

- `game/scripts/game_hud.gd` 的写权限归 DeepSeek（房间 chip：层数 / 已探索 / 开门提示）。
- Codex 的 HUD 增强走**独立场景**：`game/scenes/ui/combat_readability_overlay.tscn` 等，不塞进 `game_hud.gd`。
- 若 Codex 需要在 `game_hud.gd` 加一行，先发信箱，由 DeepSeek 落。

### 3.5 联机铁律

- 敌人只在主机模拟；客户端只发输入和请求。
- 伤害/治疗/护盾/金币/道具/目标进度/救援必须走 `BattleAuthority`。
- 房间图、门选择、清房进度是**主机权威**；客户端只表现。
- 新逻辑必须想清楚“迟加入快照”如何恢复。

---

## 4. 各自怎么跑（self-run）

### 4.1 首次/换素材后导入

先确认没有别的 Godot 进程在跑（避免两个进程同时写 `.godot`）：

```powershell
Get-Process godot* -ErrorAction SilentlyContinue
godot_console.exe --headless --path . --import
```

> 不要用 `--editor --quit-after` 代替 `--import`；项目大时 scan 容易超时。

### 4.2 正常运行（有窗口）

```powershell
godot_console.exe --path .
```

主场景 `res://game/scenes/menus/main_menu.tscn`。

### 4.3 DeepSeek 自检（房间线）

```powershell
godot_console.exe --headless --path . res://tests/room_mode_smoke.tscn
godot_console.exe --headless --path . res://tests/level_playthrough_smoke.tscn
```

通过标准：末尾 `RESULT` 不含 `FAIL`，且 `failed=0`；进程退出码 0。

### 4.4 Codex 自检（手感/UI/联机线）

```powershell
powershell -NoProfile -File tests\verify_handoff.ps1 -Quick
```

`-Quick` 只跑核心 6 项；不带参数跑全量（含房间线）。

### 4.5 联合自检（任何一方合并/推送前）

```powershell
powershell -NoProfile -File tests\verify_handoff.ps1
```

期望末尾输出：

```text
HANDOFF CHECK: PASS (n/n)
```

任何 `FAIL` 都不许提交/推送。缺测试文件会显示 `SKIP`，不算失败。

---

## 5. 协作节奏与提交协议

### 5.1 提交

```powershell
git add game/scripts/player.gd tests/free_move_smoke.gd tests/free_move_smoke.tscn
git status --short          # 确认只有自己的文件
git commit -m "feat(feel): depth-aligned melee and trauma camera"
```

前缀约定：

- DeepSeek：`feat(rooms): ...` / `fix(rooms): ...`
- Codex：`feat(feel)` / `fix(feel)` / `feat(ui)` / `feat(net)` / `fix(player)` / `test(...)`
- 两边都可以用：`docs(...)` / `chore(...)`

**绝对不提交**：

- `data/*.translation`（Godot 导入生成的二进制噪音）
- `tests/artifacts/**`、`*.log`、`*.err`
- `*.zip`、`art_incoming/_v7_pdf/**`、`art_incoming/_v3_pack/**`
- 对方的未完成文件

### 5.2 同步

- DeepSeek 只 commit，不 push。
- Codex 在推送前：

```powershell
git fetch origin
git log --oneline HEAD..origin/main
git rebase origin/main     # 有远端新提交时
git push origin main
```

- 如果 rebase 冲突落在自己写集：自己解；落在对方写集：停手，发信箱。

### 5.3 半成品交接

如果必须离开电脑：

1. 该文件保持可解析（至少跑一次 `godot_console.exe --headless --import`）。
2. 在 `docs/ai-inbox.md` 写一条 `WIP`：文件、完成到哪、下一步、预计多久。
3. 不要把半成品 commit 进 `main`；留在工作区即可。

---

## 6. 已知坑（都是真踩过的）

1. **GDScript 把警告当错误**：`var x := dict.get("k")` 会推断成 Variant 报错；必须写显式类型，例如 `var x: Node = dict.get("k")`。
2. **Godot 版本锁定 4.2.2**：4.3 改了 tile/资源格式，会大面积坏档。
3. **两个 Godot 进程同时导入会抢 `.godot`**：导入前先 `Get-Process godot*`。
4. **`.godot/` 是缓存**，已 gitignore；资源不显示就先 `--import`。
5. **中文输入法吞按键**：`InputSetup` 已用 `physical_keycode` 修正，不要改回 `keycode` 字符串匹配。
6. **Boss 图集必须走 `tools/slice_boss_strips.py`**，手切容易切成 18 列导致不可见。
7. **hit-stop 曾把整个游戏冻住**：动 `Engine.time_scale` 前先看 `hit_stop_restorer.gd`。
8. **2.5D 纵深只在主机模拟**：客户端目前不同步 `depth_offset`，这是已知风险，联机表现验收时以主机画面为准。
9. **测试末尾的 `ObjectDB instances leaked` / `Resources still in use` / `Can't change this state while flushing queries` 是无害噪音**，不算失败。

---

## 7. 当前任务队列（按优先级）

### DeepSeek

1. 分支房间全链路：进房 → 清怪 → 开门 → 选门 → 转场 → Boss 房 → 结算。
2. 门可读性（层数/房型/已探索）、换房相机 limits、宝库房掉落。
3. 主机/客户端房间图一致（同 seed）、迟加入恢复到当前房。
4. `room_mode_smoke` 40/0、`level_playthrough_smoke` 绿。
5. **不要碰** `player.gd`、`boss_*`、`ui/**`、`network/**`。

### Codex

1. `player.gd`：纵深命中判定、trauma 相机、zoom punch、尘埃/暖色氛围；新增 `free_move_smoke`。
2. Boss 差异化：预警 0.5–0.9s、二阶段闪屏/描边、技能配色、间隔 ≥1.2s。
3. UI 质感：水墨暗金主题、三态按钮、冷却灰罩、低血 vignette、受伤方向弧、结算 4 数据块。
4. 4 人联机：人数上限、出生点、快照恢复、`docs/how-to-4p.md`。
5. 汇总提交并 push。

---

## 8. 明早“能玩”验收清单

- [ ] 主菜单 → 黄巾之乱 → 进关，不报错。
- [ ] 玩家可上下左右走位，纵深差过大时普攻不命中、对齐时命中。
- [ ] 清完房间能开门、选门、进下一房，最终房能结算。
- [ ] 6 武将都能选中并放 4 个技能。
- [ ] 9 套分层背景、42 帧水墨特效正常显示。
- [ ] 4 人按 `docs/how-to-4p.md` 能进同一局。
- [ ] `powershell -NoProfile -File tests\verify_handoff.ps1` → PASS。
