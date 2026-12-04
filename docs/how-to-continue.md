# 换电脑继续开发 · 操作手册

> 生成时间：2026-12-04
> 适用：把仓库迁到另一台电脑，或新成员接手后，能最快跑起来并继续做下去。

## 0. 当前仓库状态（先读这里）

- 代码：`main` 分支已推送到 `https://github.com/zj4833887/luanshi-fenghuo.git`。
- 引擎：**Godot 4.2.2 + GDScript**（不是 Unity，不转 Unity）。
- 已实现：7 章 25 关可进、6 武将、7 个 Boss 实体、单人 + 局域网联机、38 道具/诅咒/锦囊/祭坛、护送/焚粮、HUD、选将页、水墨特效、物件图标。
- 视觉 2.5D：第 1–5 章与 2 个隐藏章已有 5 层视差背景 + 地面 tile。
- 真 2.5D 竖深原型独立可跑，但**未接主线**；正式关卡仍是单轴横版。
- 已接入正式图：11 套角色 18 帧图集、14 张头像、7 张章节背景、42 张特效帧、物件图标。
- **未收到**：`art_incoming/` 那批「9 Boss 序列帧 + 65 UI + 分层关卡背景」的交付包（301 文件）。当前本机 Downloads 里只有 TapNow 的 JPG 概念图，没有这套可拆件 PNG。继续前先在下一节确认素材到位。

## 1. 新电脑首次跑通（5 分钟）

```powershell
# 1) 装 Godot 4.2.2（推荐 winget，装完有 console 和 GUI 两个 exe）
winget install -e --id GodotEngine.GodotEngine

# 2) 克隆仓库
git clone https://github.com/zj4833887/luanshi-fenghuo.git
cd luanshi-fenghuo

# 3) 用编辑器打开（会自动导入资源）
godot --path . --editor
```

打开后直接按 `F5` 跑主场景，或菜单里选「项目 → 运行」。

### 本机 Godot 路径（换到这台电脑时用）

- GUI：`C:\Users\18406\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.2.2-stable_win64.exe`
- 无头 console：同目录 `Godot_v4.2.2-stable_win64_console.exe`
- 建议把无头 console 目录加入 `PATH`，测试脚本用得上。

### 操作按键

- 键盘：`WASD` 移动、`Space` 跳、`J` 普攻、`K` 冲刺、`L` 技能、`U` 大招、`T` 锦囊。
- 手柄：左摇杆移动、`A` 跳、`X` 普攻、`B` 冲刺、`Y` 技能、`RB` 大招、`LB` 锦囊、`Start` 暂停。

## 2. 素材怎么放（重点）

外部画师交付物先放到 `art_incoming/`（保持其原有目录），不要直接覆盖 `assets/`。

映射关系：

| `art_incoming/` 来源 | 项目目标目录 | 说明 |
| ---- | ---- | ---- |
| `bosses/*/` 整版序列帧 | `tools/` 切图输入 | 用 `tools/slice_actor_sheets.py` 切成 18 帧 → `assets/actors/` |
| `ui/panel/hud/icon/portrait/` 单个透明 PNG | `assets/ui/` | 65 件 UI 组件直接放 `assets/ui/` |
| 分层关卡背景（天空/远景/中景/战斗层/前景 + tile） | `assets/backgrounds/` | 命名 `chapter1_l1..l5.png` 等，引擎按章节读取 |
| 头像 1024 | `assets/portraits/` | 用 `tools/slice_portraits.py` 二次裁切后放这里 |

### 用现有管线切图（示例）

```powershell
# 需 Python + Pillow；本机 Python：
# C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe

python tools/slice_actor_sheets.py --help   # 先看参数
python tools/slice_vfx.py --help
python tools/generate_prop_icons.py --help
python tools/slice_portraits.py --help
```

切完的新图都要在 Godot 里重新导入：无头编辑器跑一次

```powershell
godot_console.exe --headless --editor --quit-after 400
```

## 3. 跑自动化测试

```powershell
# 单进程冒烟（关卡/流程/战斗/出生点）
godot_console.exe --headless --path . --script tests/all_levels_smoke.gd
godot_console.exe --headless --path . --script tests/flow_smoke.gd
godot_console.exe --headless --path . --script tests/campaign_smoke.gd
godot_console.exe --headless --path . --script tests/attack_smoke.gd
godot_console.exe --headless --path . --script tests/spawn_positions.gd

# 双进程联机回归（需 console 在 PATH）
pwsh -NoProfile -File tests\run_pair.ps1 -HostScene lobby_host -ClientScene lobby_client -Prefix lobby_local -TimeoutSeconds 60
pwsh -NoProfile -File tests\run_pair.ps1 -HostScene combat_host -ClientScene combat_client -Prefix combat_local -TimeoutSeconds 60
```

测试日志与截图写入 `tests/artifacts/`（`.gitignore` 已排除，不入库）。

补充冒烟：

```powershell
godot_console.exe --headless --path . res://tests/objective_escort_burn_smoke.tscn
godot_console.exe --headless --path . res://tests/shield_authority_smoke.tscn
godot_console.exe --headless --path . res://tests/campaign_map_guard.tscn
godot_console.exe --headless --path . --script tests/lane_25d_smoke.gd
pwsh -NoProfile -File tests\verify_network_surface.ps1
```

## 4. 当前还差什么（按优先级）

1. **关卡背景 6 套分层**（最疼）：测试平原 / 黄巾营地 / 颍川 / 广宗 / 虎牢关 / 洛阳焚城，每套 5 层 PNG + 1 张 1024×256 无缝 tile。现在是 7 张章节背景，不是分层战斗背景。
2. **六武将完整动作库**：关羽/赵云/张飞/黄忠/诸葛亮/华雄，每人 待机8/行走8/普攻6/技能10/受击3/死亡8。当前只有待机/行走/攻击三组，且张飞/华雄无正式图集。扩展点在 `game/scripts/combat/actor_animation.gd`（现在只有 IDLE/WALK/ATTACK 状态）。
3. **精英将领 + 词缀色变层**：ENM-101 精英将领正式版；护盾冷蓝 / 狂暴暗红 / 召唤紫 / 火矢橙四个色变层。关联 `game/scripts/enemies/`；召唤/火矢行为本身也还没真正生效。
4. **P2 内容**：剩余关卡分层背景、38 个道具图标、4 剧情插画、约 25 场景模块、主菜单背景、7 章节地图底图。

## 5. 提交与推送

```powershell
git add -A
git status --short          # 确认没有误提交测试日志/截图
git commit -m "描述本次改动"
git push origin main
```

- 只推 `main`，不要开新分支。
- `tests/artifacts/` 与 `*.log` 已 gitignore，不要手动 `git add -f`。

## 6. 换机最常踩的坑

- 首次打开项目会在项目根生成 `.godot/`（已 gitignore），属正常。
- 若资源不显示，先无头跑一次 `--editor --quit-after` 生成 `.import`。
- 中文输入法会吞按键，游戏启动时已自动切换 keycode 匹配，无需手动切输入法。
- 联机测试只在「本机双进程」层面验证过；真机局域网/公网延迟、4 人同局仍未实测。
- Steam 传输层未接；不要在当前版本承诺 Steam 好友邀请可用。
