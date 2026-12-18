# 乱世烽火

三国题材 **2.5D 横版合作肉鸽动作游戏**，Godot **4.4.1** + GDScript。
当前版本 `0.6.1`（预览包见 GitHub Release `v0.6.1-preview`）。

## 当前状态（2026-12-18）

- **内容**：7 章 45 关（5 章主线 + 2 章隐藏支线），分支选关 + 模块化随机房间；
  6 名可选武将（关羽/赵云/张飞/黄忠/诸葛亮/华佗），每人普攻/技能/位移/大招/被动
  与可替换变体技能；10 个 Boss（含颜良、文丑、孟获、祝融拆分）；56 件道具
  （40 五行 + 8 遗物 + 5 诅咒 + 3 锦囊），五行 3 件套与 8 组协同。
- **目标机制**：坚守、守城、斩将、夺旗、突围、护送、焚粮、Boss、血祭祭坛。
- **联机**：1–4 人，ENet 局域网 / IPv6 直连 + Steam Lobby / P2P（测试 App ID 480），
  主机权威结算（`BattleAuthority`）、迟加入快照、断线重连、主机退出交接。
- **长稳**：4 进程（1 主机 + 3 客户端）10 分钟自动化实跑 PASS，四端内存平稳。
- **平台层**：12 个成就、Steam Cloud 局外存档、Rich Presence；中/英文核心界面。
- **商店素材**：v9 定版 8 张胶囊/头图/库背景/Logo/商店背景 + 8 张 1920×1080
  游戏内截图 + 33 秒预告片 `docs/steam-store/trailer/luanshi_trailer_v1.mp4`
  + 文案草稿 `docs/steam-store/store-copy.md`。

## 还没完成

- 正式 Steam App ID 与 Steamworks 后台配置（成就/云存档/商店页上线）。
- 4 人真人整局、双真实 Steam 账号跨机验证。
- 导出包在没装 Godot 的干净电脑上双击验证。
- 预告片 v1 是静帧剪辑版；实机录屏版（30–60 秒）待录。
- 部分美术可替换项（张飞/华雄原创整版、精英将领与词缀色变层、手绘背景、
  水墨特效逐帧、透明头像、12 件道具图标）——见 `docs/art-request-v10-steam-store-missing.md`。

完整状态、测试结果与缺口见 [PROGRESS.md](PROGRESS.md)；
给画师/ Muse 的商店图需求见 [v9](docs/art-request-v9-steam.md) 与
[v10 缺口单](docs/art-request-v10-steam-store-missing.md)。

## 运行

```powershell
$godot='D:\tools\godot-4.4.1\Godot_v4.4.1-stable_win64_console.exe'
& $godot --path .                                   # 正常运行（有窗口）
& $godot --headless --path . res://tests/all_levels_smoke.tscn   # 冒烟
```

主场景 `res://game/scenes/menus/main_menu.tscn`。
键盘：`WASD` 移动、`Space` 跳跃、`J` 普攻、`K` 冲刺、`L` 技能、`U` 大招、`T` 锦囊。
手柄：左摇杆移动、`A` 跳跃、`X` 普攻、`B` 冲刺、`Y` 技能、`RB` 大招、`LB` 锦囊、`Start` 暂停。

## 文档

- [进度与真实状态](PROGRESS.md)
- [游戏设计文档](docs/game-design.md)
- [道具表](docs/items.md) · [角色技能表](docs/skills.md)
- [美术素材清单](docs/art-assets.md) · [UI 设计规范](docs/ui-design.md)
- [Steam 商店素材说明](docs/steam-store/README.md) · [商店文案草稿](docs/steam-store/store-copy.md)
- [Steamworks 上架清单](docs/steamworks-checklist.md)
- [局域网/Steam 测试计划](docs/lan-steam-test-plan.md)
- [换电脑继续开发 · 操作手册](docs/how-to-continue.md)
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
