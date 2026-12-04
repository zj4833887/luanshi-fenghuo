# 乱世烽火

三国题材、2D/2.5D 横版合作肉鸽动作游戏。当前是 Godot 4.2 可运行原型：单机与局域网本机双开验证通过；Steam 联机尚未接入。

## 最新可玩版本（2026-12-04）

- 7 章 25 关全部可进入，含普通战、坚守、守城、斩将、夺旗、突围、护送、焚粮、事件、休整、血祭祭坛与 7 名 Boss。
- 6 名可选武将均有独立头像、属性、技能文案；11 套角色已接入 18 帧待机/行走/攻击动画。
- 战斗 UI 重做为暗墨金线风格：目标栏、Boss 头像血条、玩家卡、五人技能槽、击杀/金币/道具计数。
- 新增毛笔斩击、墨爆受击、人物消散、箭矢拖尾特效；保留顿帧、震屏、击退、受击闪白与手柄震动。
- 场景物件换成宝箱、神龛、战鼓、赌坊、丹炉、血祭坛图标，并修正落地位置。
- 第 1–5 章与 2 个隐藏章已接 5 层视差背景 + 地面 tile；真 2.5D 竖深原型独立可跑，未接主线。
- 38 个道具：25 五行 + 5 遗物 + 5 诅咒 + 3 锦囊；五行 3 件套已生效。
- 护送、焚粮、斩将、夺旗目标已接主机权威；7 个 Boss 有差异化技能。
- 血祭祭坛在 Boss 前可选，接受后全队获得诅咒并生成免费宝箱。
- 键盘：`WASD` 移动、`Space` 跳跃、`J` 普攻、`K` 冲刺、`L` 技能、`U` 大招、`T` 锦囊。
- 手柄：左摇杆移动、`A` 跳跃、`X` 普攻、`B` 冲刺、`Y` 技能、`RB` 大招、`LB` 锦囊、`Start` 暂停。
- 剩余美术缺口与出图规格见 [素材需求 v4](docs/art-request-v4.md)。

## 文档

- [游戏设计文档](docs/game-design.md)
- [道具表](docs/items.md)
- [角色技能表](docs/skills.md)
- [美术素材清单](docs/art-assets.md)
- [UI 设计稿与组件规范](docs/ui-design.md)
- [剩余素材需求 v4](docs/art-request-v4.md)
- [今日美术外包清单](docs/art-request-today.md)
- [真 2.5D 原型说明](docs/25d-prototype-notes.md)
- [局域网/Steam 测试计划](docs/lan-steam-test-plan.md)
- [换电脑继续开发 · 操作手册](docs/how-to-continue.md)

## 当前目标

1. 接 Steam 传输层（Lobby + P2P），保留 ENet 局域网调试。
2. 做 4 人真机测试与倒地救援。
3. 把真 2.5D 竖深战斗接进主线。
4. 替换张飞、华雄、5 个占位 Boss 与 HUD 九宫格。
5. 补角色 1 被动 + 4 主动 + 1 变体。

## M1 原型状态

已创建 Godot 4.2 单机原型骨架：

- 关羽占位角色：移动、跳跃、普攻、冲刺、受伤。
- 基础敌人：追踪、攻击、死亡。
- 弓兵：远程射击；枪兵：更长攻击距离。
- 打击反馈：命中特效、伤害数字、镜头震动、顿帧、死亡墨迹。
- HUD：生命条、击杀计数。
- 导演系统雏形：每 30 秒提升难度，缩短刷怪间隔，增加上限，并强化敌人生命与伤害。
- 金币系统：敌人死亡掉落金币，玩家靠近吸附拾取，HUD 显示金额；难度越高掉落越多。
- 宝箱与道具：宝箱开启后掉落随机道具，拾取后立即生效；HUD 显示道具数量和最近获得道具。
- 技能「拖刀斩」：按 `L` 释放，范围伤害、刀气特效、冷却 8 秒；HUD 显示冷却进度。
- 测试平原场景、刷怪器、基础 HUD。

### 运行方式

1. 安装 Godot 4.2+（本机已通过 winget 安装 4.2.2）。
2. 在仓库目录运行：`godot --path .`
3. 主菜单：单人游戏 → 选择角色；创建房间/加入房间可进行局域网联机。
4. 操作：`A/D` 移动，`Space` 跳跃，`J` 或鼠标左键攻击，`K` 冲刺，`L` 技能，`U` 大招。

> 注：若系统输入法处于中文状态，部分按键会被输入法吞掉。游戏启动时会自动关闭窗口输入法并改用
> `keycode` 匹配按键，因此无需手动切换中英文。

## 当前开发状态

- **M1 完成**：单机战斗原型、打击感、敌人差异化、金币/宝箱/道具、技能与大招。
- **M2 联机原型通过**：ENet 局域网 host/join、按 Peer 生成玩家、主菜单、联机大厅；本机双开验证了伤害、Boss/将领、金币、夺旗结算与迟加入补发。
- **M3 骨架完成**：黄巾之乱分支地图、角色选择、关卡节点流程。
- **M4 主体完成**：6 名角色、38 道具、7 章 25 关、分支地图、难度/章节选择、进度存档。
- **角色差异化**：6 名角色已有独立生命/伤害/速度/技能参数；关羽横扫、赵云突刺、张飞范围吼击、黄忠穿云箭、诸葛亮火阵、华雄裂阵斩。
- **联机权威结算**：新增 `BattleAuthority`；伤害请求统一走主机，敌人仅主机模拟，位置/数值由主机同步，掉落 RPC 广播。
- **玩家侧权威结算**：玩家受伤、金币拾取、道具拾取均由主机结算并广播，客户端只表现结果。
- **多人大厅进战斗**：大厅显示在线玩家，房主点击开始后全员同步进入战斗场景。
- **断线返回主菜单**：客户端与主机断开后自动回主菜单，并保留上次主机地址方便重连。
- **诅咒道具**：5 个高风险高收益诅咒道具；普通掉落池 12% 概率开出，暗紫图标标识。
- **血祭祭坛**：Boss 前可选节点，随机 3 个诅咒选项，接受后全队获得道具并进入奖励结算。
- **第 2 章目标**：虎牢关斩将、洛阳焚城护送；完成与失败均由主机同步。
- **斩将目标**：第 2 章虎牢关改为斩将；将领血量过半后逃跑，全员追击；主机权威同步位置与击杀结算。
- **夺旗目标**：第 3 章官渡营寨新增夺旗；站入旗区累积进度，离开缓慢回退，满进度胜利；主机权威同步。
- **焚粮目标**：第 3 章乌巢粮仓新增焚粮；粮仓有耐久与燃烧进度，完成/失败主机同步。
- **局域网实测收尾**：断线后恢复离线权威、HUD 显示联机身份与人数；敌人/金币/道具改走稳定 ID 或名字同步，消除节点释放后的残包；重试与返回地图改为主机广播。测试清单见 [docs/lan-test-checklist.md](docs/lan-test-checklist.md)。
- **祭坛额外奖励**：接受诅咒后全队生效，并在玩家旁生成一个免费宝箱（含 2 件道具）。
- **UI 设计稿**：10 张 1920×1080 PNG（总览 + 9 屏）与一套水墨组件规范；仓库内入口见 [docs/ui-design.md](docs/ui-design.md)；尚未替换游戏内默认控件。
- **真 2.5D 原型**：八方向走位、脚底排序、纵深攻击判定独立可跑；未接主线，见 [docs/25d-prototype-notes.md](docs/25d-prototype-notes.md)。
- 状态与差距报告见 [docs/status-report.md](docs/status-report.md)（最新：难度选择、章节解锁联动、诅咒道具、联机大厅/断线处理均已实现）。

> 说明：代码第六位角色是**华雄**，不是原设计里的华佗。选人、技能、美术需求都以华雄为准；华佗保留为后续扩展。

## 多进程联机回归

测试场景与脚本位于 `tests/`，测试日志写入 `tests/artifacts/`（不入库）。先确保 `godot_console.exe` 在 `PATH` 中：

```powershell
pwsh -NoProfile -File tests\run_pair.ps1 -HostScene lobby_host -ClientScene lobby_client -Prefix lobby_local -TimeoutSeconds 60
pwsh -NoProfile -File tests\run_pair.ps1 -HostScene combat_host -ClientScene combat_client -Prefix combat_local -TimeoutSeconds 60
pwsh -NoProfile -File tests\run_pair.ps1 -HostScene reconnect_host -ClientScene reconnect_client -Prefix reconnect_local -TimeoutSeconds 55
```

单进程目标/护盾/2.5D 原型冒烟：

```powershell
godot_console.exe --headless --path . res://tests/objective_escort_burn_smoke.tscn
godot_console.exe --headless --path . res://tests/shield_authority_smoke.tscn
godot_console.exe --headless --path . res://tests/campaign_map_guard.tscn
godot_console.exe --headless --path . --script tests/lane_25d_smoke.gd
pwsh -NoProfile -File tests\verify_network_surface.ps1
```
