# 玩法 2.5D 迁移方案：横版清版 + 3 条纵深通道

> 范围：本文只讨论从“视觉 2.5D”升级为“玩法 2.5D”的技术方案，不代表今天下午立即合入主线。  
> 结论：不转 Unity、不转全 3D。当前继续使用 Godot 4 横版框架，把战场改成“X 轴推进 + 3 条纵深通道”的横版清版结构。  
> 关于参考作品：本仓库无法确认《风暴敢死队》的具体实现；下面按横版清版游戏通用的纵深带做法设计，不复制任何具体作品。


---

## 1. 现状与目标

### 1.1 已经有的：视觉 2.5D

当前版本已经有：

- 2D 角色、2D 战斗、2D 碰撞。
- 5 层视差背景：`sky / far / mid / near / fore`。
- 玩家只能沿 X 轴移动和跳跃。
- 背景由 `game/scripts/environment/test_scene_controller.gd` 中的 `_setup_battle_backdrop()`、`_build_parallax_layers()`、`_update_parallax_backdrop()` 驱动。
- 分层素材位于 `assets/backgrounds/layers/`。

这解决的是“看起来有纵深”，不解决“战斗走位只有一条线”的问题。

### 1.2 目标：玩法 2.5D

目标不是把角色做成 3D，而是把战场从一条线扩展成三条可走位的地面带：

```text
画面后方  ┌──────────────────────────────┐  lane 0（后）
          │  远景 / 后排敌人 / 后排道具   │
          ├──────────────────────────────┤  lane 1（中）
          │  主战线 / 粮车 / 城门 / 旗帜  │
          ├──────────────────────────────┤  lane 2（前）
          │  前排敌人 / 近景遮挡 / 火区   │
          └──────────────────────────────┘
                       X 轴推进 →
```

玩家可以用上下方向在三条通道间换位，近战、远程弹道、范围技能都要把“纵深差”纳入判定。这样闪避、包抄、护送、守点、Boss 追击才有意义。

### 1.3 明确不做什么

- 不把 `CharacterBody2D` 改成 3D 物理。
- 不做自由 8 方向移动，不做无限制的 Y 轴自由走位。
- 不做 3D 模型、3D 相机、3D 寻路。
- 不在今天下午的稳定版上直接改核心战斗和联机协议。

---

## 2. 为什么不在今天下午直接硬改

这不是“加一个上下移动”那么简单。当前代码的战斗、AI、弹道、目标、联机同步都默认“只有一个地面高度”：

- `game/scripts/player.gd` 的 `_physics_process()` 只读取 `move_left/move_right`。
- `_in_attack_arc()` 用 `offset.y <= attack_range` 判断命中。
- 各角色技能在 `_use_skill()` 里分别用 `offset.y`、`distance()` 做范围判断。
- `game/scripts/enemy.gd` 只追击 X，攻击只看 X 距离。
- `game/scripts/arrow.gd` 用 `Area2D.body_entered` 做碰撞，箭矢是完整 2D 方向。
- `game/scripts/network/battle_authority.gd` 的命中请求只带一个 `Vector2` 位置。
- `game/scripts/environment/test_scene_controller.gd` 的玩家位置同步只同步 `Vector2`。
- `game/scripts/objectives/objective_manager.gd`、`game/scripts/combat/item_runtime.gd` 的范围判断都是 Euclidean 距离。

如果今天下午直接改，会同时动到：

1. 玩家移动和动画。
2. 所有角色的普攻、技能、大招。
3. 敌人追击、攻击、逃跑、Boss 技能。
4. 箭矢、投石、火焰、范围道具。
5. 夺旗、守城、护送、斩将目标。
6. 道具掉落、宝箱、祭坛、商店的世界坐标。
7. 主机命中判定和客户端位置同步。
8. 镜头、遮挡、阴影和关卡布景。

这会直接威胁已经完成的 M4 稳定版、局域网双机测试和美术交接。正确顺序是：

1. 今天先交付视觉 2.5D、美术规格和可直接覆盖的素材接口。
2. 用独立分支做玩法 2.5D。
3. 先单机验收，再联机验收。
4. 通过双机/四机测试后再合入主线。

---

## 3. 三通道方案

### 3.1 坐标约定

保留 `CharacterBody2D` 的地面物理，不把角色真正抬到三条不同高度的地板上。新增一个逻辑通道 `lane`，视觉和判定使用通道偏移。

| 项目 | 约定 |
| --- | --- |
| 通道编号 | `lane = 0 / 1 / 2`，分别表示后 / 中 / 前 |
| 默认通道 | `lane = 1` |
| 当前地面顶面 | `base_foot_y = 670`（对应 `test_plain.tscn` 的 `Ground`） |
| 通道间距 | `LANE_STEP = 48` 像素 |
| 后通道脚底 | `622` |
| 中通道脚底 | `670` |
| 前通道脚底 | `718` |
| 逻辑通道 | 主机权威的整数 `lane` |
| 视觉通道 | 客户端插值用的 `display_lane: float` |
| 跳跃 | 独立于 lane 的 `air_height`，不改变通道 |

角色物理体仍然站在原有地面上，视觉节点按 lane 做垂直偏移。也就是说：

- `global_position.y` 继续表示物理体中心，不直接代表纵深。
- 精灵、影子、血条、命中特效移动到 `visual_offset_y`。
- 攻击判定读取 `lane`，不读取精灵的视觉 Y。

这样做的好处：

- 不需要重写重力、地面碰撞和跳跃。
- 不会出现“换到前排就掉出地面”的问题。
- 网络同步只需要新增一个整数，不需要同步完整 3D 变换。
- 可以先把单机跑通，再接入主机权威。

### 3.2 视觉偏移

建议新增一个统一的视觉根节点，例如 `DepthVisual`，把以下节点放到它下面：

- `Sprite2D`
- 影子
- 血条 / 状态条
- 角色自身特效

`DepthVisual.position.y = (display_lane - 1.0) * LANE_STEP`

注意：

- 不要直接移动 `CollisionShape2D`。
- 不要给物理体本身加 Y 偏移。
- 缩放只对视觉生效，建议后 / 中 / 前为 `0.97 / 1.00 / 1.03`，不要做大幅缩放，否则会与攻击距离和美术比例冲突。
- 影子的脚底锚点必须跟 `DepthVisual` 一起移动，避免“人走了影子还在原地”。

### 3.3 玩家 Y 移动与跳跃

新增输入动作：

- `lane_up`：W / 手柄左摇杆上 / 十字键上。
- `lane_down`：S / 手柄左摇杆下 / 十字键下。

输入动作可配置在 `project.godot`，并同步到 `game/scripts/input_setup.gd` 的手柄映射。

移动规则：

1. 按住左右仍然是 X 轴移动。
2. 按上 / 下触发一次通道切换，`lane` 只能 `-1 / +1`，不能从 0 直接跳到 2。
3. 切换耗时 `0.14s`，期间再次输入不叠加；动画和视觉用缓出插值。
4. 切换冷却 `0.12s`，防止连按导致状态抖动。
5. 空中不允许切换通道；如果玩家在空中按上 / 下，可以缓存 `0.1s`，落地后执行，或者直接忽略。第一版建议直接忽略，降低判定复杂度。
6. 跳跃只改变 `air_height`，不改变 `lane`。
7. 冲刺期间锁定 lane，冲刺结束再允许换道。

为什么原型先做连续 Y，而本文仍保留离散通道：

| 方案 | 优点 | 代价 | 结论 |
| --- | --- | --- | --- |
| 自由 Y 连续走位 | 手感最自由 | 需要重做碰撞、AI、瞄准、镜头、网络和关卡；角色会到处漂浮 | 第一版不做 |
| 3 条离散通道 | 判定清楚、AI 简单、联机稳定、关卡可控 | 走位不如自由移动细腻 | 采用 |
| 5 条细通道 | 比 3 条更细 | 画面拥挤，判定和同步复杂度上升 | 后续可选 |

如果后续觉得 3 条不够，优先扩成 5 条离散通道，不要直接改成连续 Y。

### 3.4 命中判定

建议新增一个纯逻辑工具，例如 `game/scripts/combat/lane_space.gd`，所有角色、敌人、弹道、道具共用：

```gdscript
class_name LaneSpace

const LANE_COUNT := 3
const LANE_STEP := 48.0
const BASE_FOOT_Y := 670.0

static func lane_distance(a: int, b: int) -> int:
    return absi(a - b)

static func depth_distance(a: int, b: int) -> float:
    return float(lane_distance(a, b)) * LANE_STEP

static func within_lane_range(a: int, b: int, depth_range: int) -> bool:
    return lane_distance(a, b) <= depth_range
```

近战 / 扇形攻击：

```text
命中 = X 在攻击弧内
     且 lane 差 <= depth_range
     且 air_height 差 <= height_range
```

范围伤害：

```text
纵深距离 = abs(lane_a - lane_b) * LANE_STEP
有效距离 = sqrt(dx * dx + 纵深距离 * 纵深距离 + 高度差 * 高度差)
命中 = 有效距离 <= radius
```

建议的攻击纵深：

| 攻击类型 | `depth_range` | 说明 |
| --- | --- | --- |
| 普攻 / 轻击 | `0` | 只打同通道，换道可以躲普攻 |
| 重击 / 突进 | `0` | 仍然要求同通道，避免无脑跨道 |
| 大部分技能 | `1` | 可命中相邻通道，作为清场手段 |
| 大招 / 全屏技 | `2` | 三通道全命中 |
| 弓矢 / 投石 | `0` | 弹道有自己的 lane，换道可躲 |
| 火焰 / 毒区 / 范围道具 | 按半径计算 | 用纵深距离参与 Euclidean 距离 |

这套规则的目的：

- 让上下换道真的能躲开普攻和箭矢。
- 让技能和大招有“跨通道清场”的价值。
- 不要求每个技能都重写一套 3D 判定。

### 3.5 敌人 AI

当前 `game/scripts/enemy.gd` 只追 X，需要改成：

1. 目标选择：按 `abs(dx) + lane_penalty * abs(lane_diff)` 选最近玩家，优先同通道。
2. 追击：先靠近 X；如果与目标通道不同，进入换道状态。
3. 换道：敌人也有 `lane_change_cooldown`，不能每帧横跳；建议 `0.35–0.7s` 随机冷却。
4. 攻击：只有 `lane` 差在攻击允许范围内才出手。
5. 远程兵：保持自己的 lane，朝目标当前 lane 发射；玩家换道可以躲。
6. 逃跑将领：`game/scripts/enemies/general_enemy.gd` 的逃跑方向同时考虑 X 和 lane，优先向空通道逃跑。
7. 骑兵：可以比步兵更快换道，但要有明显前摇，不能瞬移。
8. 盾兵：可以缓慢换道，但正面减伤仍然只对同通道或相邻通道生效。

不建议第一版引入 Navigation2D。当前战场是单轴推进，用 `lane + X` 的轻量状态机就够。

### 3.6 投射物

当前 `game/scripts/arrow.gd` 是 `Area2D`，用 `body_entered` 命中玩家。视觉 2.5D 后，角色物理体仍在同一地面高度，直接沿用会出现“箭在画面上偏了但仍然命中”的假命中。

改法：

1. 箭矢增加 `lane: int` 和 `air_height: float`。
2. 箭矢仍按 X 方向飞行，视觉 Y 使用 `lane` 偏移。
3. 命中不再依赖 `Area2D.body_entered`，改为每帧查询：
   - X 进入箭矢碰撞宽度；
   - `abs(arrow.lane - target.lane) <= arrow.depth_range`；
   - 高度差在允许范围内。
4. 服务端生成权威箭矢；客户端只生成 `is_visual_only = true` 的箭矢。
5. 投石车、Boss 箭雨、火矢都复用同一套 lane 字段。

`game/scripts/archer.gd` 的 `_attack()` 现在把 `target.global_position - global_position` 归一化成 2D 方向，需要改成“X 方向 + 目标 lane”，不要把视觉 Y 当成弹道方向。

### 3.7 镜头

当前 `game/scenes/characters/player.tscn` 中 `Camera2D` 是玩家的子节点，`zoom = 1.45`，开启平滑。建议第一版保留“每个本地客户端自己的镜头”，但做以下调整：

1. X 轴跟随玩家，并加少量朝向前瞻。
2. Y 轴锁定在战场中心线，不跟跳跃上下抖。
3. 换道时只给 `8–12px` 的轻微 Y 偏移，使用 `0.15s` 缓动，不要整屏上下移动。
4. Boss 战或守城战使用房间边界，设置 `Camera2D.limit_left/right/top/bottom`。
5. 不把镜头挂到远端玩家身上；远端玩家在当前客户端只做位置和 lane 插值。
6. 后续如果 4 人经常走散，再加“队伍镜头”：以本地玩家为主，队友超出屏幕时显示方向箭头，而不是强制拉远。

### 3.8 遮挡与排序

建议使用显式 `z_index`，不要完全依赖 Y 排序。横版清版里角色、影子、前景遮挡和 VFX 的层级必须稳定。

| 层级 | `z_index` | 内容 |
| --- | --- | --- |
| 背景 | CanvasLayer `-10` | 5 层视差 |
| 地面装饰 | `-5` | 地面纹理、车道线、浅色阴影 |
| 后通道角色 | `90` | lane 0 |
| 中通道角色 | `100` | lane 1 |
| 前通道角色 | `110` | lane 2 |
| 地面 VFX | `150` | 火焰、毒区、尘土 |
| 前景遮挡 | `300` | 旗帜、柱子、草丛、栅栏 |
| 命中/刀光 | `400` | 不参与遮挡排序 |
| HUD | CanvasLayer `10` | 与战场分离 |

规则：

- 同通道内可以再按脚底 Y 或 X 做细排序，但不要改变通道层级。
- 前景遮挡物要单独放一层；玩家走到遮挡物后面时，遮挡物淡出到 `35%` 透明度，离开后恢复。
- 影子必须画在地面层，跟随 `lane` 的脚底位置，不能跟着角色跳跃高度一起飞。
- 血条、状态图标、Boss 名称跟随 `DepthVisual`，不要被前景遮挡物盖住。

### 3.9 关卡布景与目标

关卡需要从“单条地面”升级成“有纵深的战场带”：

- 地面视觉从当前的 `60px` 高地面扩展到约 `150px` 高的可读地面带。
- 三条通道用极淡的墨线、石板缝、草纹或阴影区分；不要画成三条明显的高速公路。
- 每个刷新点、道具、宝箱、祭坛、粮车、旗帜都带 `lane`。
- 火焰、毒雾、水洼可以只占一条通道，迫使玩家换道。
- 前景层可以放旗帜、栅栏、竹影，但必须可淡出。

目标规则的默认建议：

| 目标 | lane 规则 |
| --- | --- |
| 斩将 | 将领可以在三条通道间逃跑，玩家必须追到同一通道才能稳定输出 |
| 夺旗 | 旗帜占领区覆盖三条通道，或至少覆盖旗帜所在通道及相邻通道 |
| 护送 | 粮车固定在中间通道，护送者可以站相邻通道清怪 |
| 焚粮 | 粮仓占一条通道，火会向相邻通道蔓延 |
| 守城 | 城门覆盖三条通道，敌人可以从任意通道进攻 |
| 突围 | 出口覆盖三条通道，但路上用火区/拒马封锁部分通道 |

当前 `game/scripts/objectives/objective_manager.gd` 的 `_update_capture()` 和 `_apply_gate_pressure()` 都是纯 `distance_to()`，要改成“X 距离 + lane 距离”的判定。

---

## 4. 需要改动的模块清单

### 4.1 玩家与输入

| 文件 | 改动 |
| --- | --- |
| `game/scripts/player.gd` | 增加 `lane`、`display_lane`、`lane_change_cooldown`、`request_lane_change()`；`_physics_process()` 读取 `lane_up/lane_down`；`_in_attack_arc()` 改为 lane-aware；`_deal_damage()`、`_use_skill()`、`_use_ultimate()`、`_spawn_talisman_burst()` 接入纵深判定 |
| `game/scenes/characters/player.tscn` | 增加 `DepthVisual` 视觉根节点；`Camera2D` 增加 Y 限制/跟随参数；保留物理碰撞体在地面 |
| `game/scripts/input_setup.gd` | 增加手柄上下映射；键鼠 W/S 或方向键上下映射 |
| `project.godot` | 新增 `lane_up`、`lane_down` 输入动作 |

### 4.2 敌人与 Boss

| 文件 | 改动 |
| --- | --- |
| `game/scripts/enemy.gd` | 增加 `lane`；目标选择带 lane 权重；追击时换道；攻击前检查 lane；`sync_network_state()` 和位置同步增加 lane |
| `game/scripts/archer.gd` | 箭矢生成时写入当前 lane；目标选择考虑 lane；远程攻击允许玩家换道躲避 |
| `game/scripts/enemies/general_enemy.gd` | 逃跑方向加入 lane；半血后优先逃向空通道 |
| `game/scripts/enemies/boss_generic.gd` | 冲锋、箭雨、闪现、召唤全部带 lane；冲锋只沿当前 lane，箭雨按 lane 扩散 |
| `game/scripts/enemies/boss_zhangjiao.gd` | 检查其召唤/雷击是否依赖 Y 距离，统一改成 lane-aware |
| `game/scripts/enemy_spawner.gd` | `_pick_spawn_position()` 生成 lane；刷新 payload 带 lane；客户端重建敌人时恢复 lane |

### 4.3 投射物与范围效果

| 文件 | 改动 |
| --- | --- |
| `game/scripts/arrow.gd` | 增加 `lane`、`air_height`、`depth_range`；用 lane-aware 查询替代纯 `body_entered` |
| `game/scenes/enemies/arrow.tscn` | 可保留 Area2D 作为调试形状，但命中逻辑不再只依赖它 |
| `game/scripts/combat/item_runtime.gd` | `_aoe_damage()`、`_team_heal()`、`_burn_area()`、`_slow_area()` 的距离计算加入纵深距离 |
| `game/scripts/combat/prop_director.gd` | 道具/祭坛/宝箱布局增加 lane，避免所有交互物挤在中线 |
| `game/scripts/objectives/capture_flag.tscn` 及对应脚本 | 占领区改为多通道覆盖；visual 和判定范围一致 |
| `game/scripts/objectives/point_general_platform.gd` | 点将台交互半径加入 lane 判断 |
| `game/scripts/objectives/objective_manager.gd` | 夺旗、守城、突围、斩将的玩家/敌人距离判定加入 lane |

> 注：仓库里夺旗实体场景是 `game/scenes/objectives/capture_flag.tscn`，没有独立的 `capture_flag.gd`；具体逻辑目前在 `test_scene_controller.gd` 和 `objective_manager.gd` 中。

### 4.4 关卡与镜头

| 文件 | 改动 |
| --- | --- |
| `game/scenes/environment/test_plain.tscn` | 地面视觉加宽成可用纵深带；刷新点增加 lane；可加入车道参考线 |
| `game/scripts/environment/test_scene_controller.gd` | 玩家出生点带 lane；`_generate_props()` 的固定 Y 改为 lane 位置；`_update_parallax_backdrop()` 仍按 X 滚动；房间镜头边界；目标位置带 lane |
| `game/scripts/campaign/level_database.gd` | 关卡配置增加 `lane_layout` / `lane_hazards` / `lane_objectives` 元数据（如果当前关卡数据需要扩展） |
| `game/scripts/game_hud.gd` | 增加通道指示器；显示当前 lane；目标箭头带 lane 提示；保留现有护盾/生命/技能 UI |

### 4.5 联机与权威

| 文件 | 改动 |
| --- | --- |
| `game/scripts/network/battle_authority.gd` | 命中、敌人受伤、减速、护盾、锦囊全部加入 lane/height 参数；主机复核攻击几何 |
| `game/scripts/environment/test_scene_controller.gd` | `broadcast_player_position()` 和 `_remote_player_position()` 增加 lane；`_sync_full_state_to_peer()` 补 lane；重连快照补 lane |
| `game/scripts/enemy.gd` | `sync_network_state()`、`sync_enemy_position()` 增加 lane；客户端恢复敌人 lane |
| `game/scripts/enemy_spawner.gd` | `_spawn_enemy_remote()` 参数增加 lane；`sync_existing_enemies_to()` 带 lane |
| `game/scripts/network/network_manager.gd` | 新增可靠 `request_lane_change` / `lane_changed` RPC；保留原有种子、章节、战斗就绪逻辑 |
| `game/scripts/network/network_player_controller.gd` | 如果该控制器仍用于其他测试场景，位置同步也要带 lane，避免两套玩家控制器行为不一致 |

---

## 5. 分阶段实施顺序与验收

### 阶段 0：基线冻结（0.5–1 天）

工作：

- 从当前稳定版拉独立分支，例如 `codex/25d-lanes`。
- 不改主线；先记录当前通过项。
- 新增 `LaneSpace` 纯逻辑工具和调试叠层。
- 在调试叠层里显示每个角色的 `lane`、`display_lane`、`air_height`、当前命中范围。

验收：

- 单机、局域网双机、重连测试仍与改动前一致。
- 调试叠层可以开关，不影响正式 HUD。

### 阶段 1：单机换道与视觉（1–2 天）

工作：

- 玩家输入上下换道。
- `DepthVisual` 视觉偏移和影子。
- 地面带加宽，三条通道可读。
- 镜头 Y 轴稳定，换道只做轻微偏移。

验收：

- 站立、行走、攻击、跳跃时脚底不漂移。
- 换道不能跳过中间通道。
- 空中不能换道。
- 镜头在跳跃和换道时不明显上下抖。
- 关闭玩法 2.5D 开关后，仍能回到原来的单线模式。

### 阶段 2：单机战斗判定（2–3 天）

工作：

- 玩家普攻、技能、大招接入 lane 判定。
- 敌人近战、远程、Boss 技能接入 lane。
- 箭矢和范围道具接入 lane。
- 命中特效、伤害数字、刀光跟随视觉通道。

验收：

- 同通道普攻稳定命中。
- 相邻通道普攻明确落空，不出现“看不见的命中”。
- 技能可以打相邻通道，大招可以打三通道。
- 箭矢可以通过换道躲开。
- 火焰、毒区、范围道具的视觉范围和实际命中范围一致。

### 阶段 3：AI、刷怪、目标与布景（2 天）

工作：

- 敌人换道追击。
- 刷怪点分配 lane。
- 夺旗、守城、护送、斩将、突围按 lane 规则调整。
- 宝箱、祭坛、道具、商店带 lane。
- 前景遮挡和淡出。

验收：

- 敌人不会卡在通道边缘或来回抽搐。
- 三条通道都有敌人压力，不会只挤中线。
- 目标区域不会出现“人站在旁边但无法占领”。
- 前景遮挡不会长期挡住玩家和 Boss。

### 阶段 4：Boss 与特殊机制（1–2 天）

工作：

- Boss 冲锋、箭雨、闪现、召唤按 lane 重做。
- 火攻、水战、夜袭、风向、瘟疫等机制按 lane 部署。
- 将领逃跑路线带 lane。

验收：

- Boss 冲锋可以被换道躲开。
- Boss 箭雨有可读的通道空隙。
- 火焰不会跨通道乱烧，除非技能明确允许蔓延。
- 水战/移动平台不会把角色带出可走通道。

### 阶段 5：联机权威与同步（2–3 天）

工作：

- 主机保存每个玩家的权威 lane。
- 客户端发送换道意图，主机校验并广播。
- 命中事件带 lane/height，主机复核。
- 敌人位置和 lane 同步。
- 断线重连快照带 lane。

验收：

- 2 台机器：主机和客户端看到的通道一致。
- 2 台机器：同一发普攻，主机和客户端的命中/落空结果一致。
- 客户端连续换道不会瞬移，不会穿墙。
- 断线重连后，玩家回到正确 lane，不会回到中线。
- 4 台机器：每个客户端都能看到其他三人的通道变化。

### 阶段 6：回归与调优（1–2 天）

工作：

- 跑现有 smoke / campaign / lobby / reconnect 测试。
- 调整通道间距、换道速度、镜头偏移、技能纵深范围。
- 清理调试开关和日志。
- 补充操作提示和 HUD 说明。

验收：

- 现有 `tests/all_levels_smoke.tscn` 通过。
- 现有 `tests/campaign_smoke.tscn` 通过。
- `tests/run_pair.ps1` 双机流程通过。
- `tests/lobby_host.tscn` / `tests/lobby_client.tscn` 通过。
- `tests/reconnect_host.tscn` / `tests/reconnect_client.tscn` 通过。
- 单机完整跑一局 40–60 分钟无阻断。

---

## 6. 联机权威注意事项

### 6.1 当前联机模型

当前项目是：

- 主机权威：伤害、掉落、刷怪、敌人 AI、Boss 技能在主机计算。
- 玩家移动：本地客户端驱动自己的 `CharacterBody2D`，约每 `0.05s` 广播一次 `Vector2` 位置。
- 远端玩家：关闭物理处理，只接收位置。

这套模型可以继续用，但纵深必须补上“通道状态”，不能只同步位置。

### 6.2 推荐协议

玩家换道：

```text
Client -> Host: request_lane_change(owner_id, from_lane, to_lane, seq)
Host -> All:    lane_changed(owner_id, lane, seq)
```

规则：

- 只允许相邻通道切换。
- 主机检查：玩家存活、未冲刺、换道冷却结束、`from_lane` 与权威 lane 一致。
- 换道消息使用可靠传输。
- 视觉插值不广播；客户端收到目标 lane 后自己插值。
- 主机保存 `authoritative_lane[owner_id]`，命中判定只读这个值。

位置同步：

```text
Client -> Host -> Other clients: player_position(owner_id, Vector2)
```

保留现有 `Vector2` 位置同步，另外用可靠的 lane 消息维护通道。这样可以少改现有签名，但必须在以下时机补发 lane：

- 玩家进战斗。
- 玩家换道。
- 玩家复活。
- 玩家断线重连。
- 每 `0.5–1.0s` 的心跳校正。

如果实现时发现 lane 丢失导致远端错位，直接把位置同步扩展成 `(Vector2, lane, air_height)`，不要用视觉 Y 反推 lane。

### 6.3 命中权威

主机必须复核，而不是相信客户端“我打中了”：

1. 客户端发攻击请求时带 `attack_id`、攻击类型、自身位置、朝向、`attacker_lane`。
2. 主机用权威位置、权威 lane 和目标状态重新计算 X 范围、纵深范围、高度范围。
3. 只有主机确认命中后，才扣血、发命中事件、生成伤害数字和击杀奖励。
4. 客户端只播放预测动画和本地特效；收到主机结果后校正。
5. 范围道具、队友治疗、护盾、减速也由主机计算，客户端只表现。

第一版可以保留“客户端上报伤害数值，主机复核几何”的做法；后续再升级成“主机根据角色属性计算伤害”。这是两个不同的改造量，不要混在同一天做。

### 6.4 敌人和 Boss 的通道状态

- 敌人的 lane 由主机计算，客户端只读。
- 敌人位置同步建议扩展成 `(position, lane)`。
- Boss 冲锋、闪现、箭雨生成时，主机写入 lane；客户端只做视觉插值。
- 敌人死亡后，客户端不要再用旧的 lane 做命中判定。

### 6.5 重连

当前 `test_scene_controller.gd` 有 `_reset_client_battle_snapshot()` 和 `_sync_full_state_to_peer()`。纵深改造后，快照至少包含：

- 玩家位置。
- 玩家权威 lane。
- 玩家是否在换道中（可选）。
- 玩家生命、护盾、道具。
- 敌人位置和 lane。
- 当前目标进度。

验收时必须专门测“换道到一半断线，重连后回到哪个 lane”。建议主机在重连时直接以权威 lane 覆盖客户端预测值。

---

## 7. 风险与回退方案

| 风险 | 表现 | 缓解 |
| --- | --- | --- |
| 视觉与判定错位 | 看起来打中了却没伤害 | 统一用 `lane` 判定；调试叠层画判定带；不要用精灵 Y 反推 |
| 换道手感僵硬 | 上下移动像瞬移 | `0.14s` 插值、影子跟随、轻微镜头偏移、换道音效 |
| 敌人卡通道 | 敌人在两条通道间来回抖 | 换道冷却、目标锁定 0.3s、换道前摇 |
| 远程弹道假命中 | 箭偏了仍扣血 | 弹道自带 lane；禁用纯 `body_entered` 命中 |
| Boss 技能无法躲避 | 全屏必中 | 明确 `depth_range`，箭雨/冲锋留通道空隙 |
| 联机通道不同步 | 两人看到不同 lane | 可靠 lane 消息 + 序号 + 心跳校正 + 重连快照 |
| 镜头眩晕 | 换道/跳跃时整屏上下晃 | 镜头 Y 锁定，换道只做 8–12px 缓动 |
| 前景遮挡看不到人 | 玩家被旗帜/栅栏挡住 | 前景层单独 z_index；遮挡淡出 |
| 目标区域不可达 | 夺旗/守城判定过窄 | 目标配置 `lane_mask`，默认覆盖三通道或中间±1 |
| 改动破坏 M4 | 联机、重连、关卡回归失败 | 独立分支 + 功能开关 + 先单机后联机 + 现有 smoke 全跑 |

### 回退开关

建议加一个全局开关，例如：

```gdscript
const GAMEPLAY_25D_ENABLED := true
const LANE_STEP := 48.0
```

关闭时：

- 所有角色 `lane = 1`。
- `LANE_STEP` 视为 0。
- 换道输入忽略。
- 命中回退到原来的 X/Y 判定。
- 背景 5 层视差保留，不受影响。

这样即使玩法 2.5D 出问题，也能在一天内回到当前稳定版，而不是整体回滚美术和联机。

---

## 8. 建议工期

按 1 个开发者、每天 6–8 小时有效开发估算：

| 阶段 | 工期 | 累计 |
| --- | --- | --- |
| 0. 基线冻结、LaneSpace、调试叠层 | 0.5–1 天 | 1 天 |
| 1. 单机换道、视觉、镜头、地面带 | 1–2 天 | 3 天 |
| 2. 单机战斗、敌人、弹道、范围 | 2–3 天 | 6 天 |
| 3. AI、刷怪、目标、布景 | 2 天 | 8 天 |
| 4. Boss、特殊机制 | 1–2 天 | 10 天 |
| 5. 联机权威、同步、重连 | 2–3 天 | 13 天 |
| 6. 回归、调优、打包 | 1–2 天 | 15 天 |

结论：

- 纯开发约 `10–15` 个工作日。
- 含联机双机/四机测试和手感调整，建议预留 `3 周`。
- 如果每天只能投入半天，按 `4–5 周` 估算。
- 今天下午只适合做“视觉 2.5D + 美术交接 + 稳定版验收”，不适合把核心玩法 2.5D 硬塞进主线。

---

## 9. 最小可行版本（MVP）建议

如果要在最短时间内让玩家感觉到“不是只能平移”，先做这 5 件事：

1. 玩家上/下换三条通道，带 0.14s 插值和影子。
2. 普攻只打同通道，技能打相邻通道，大招打三通道。
3. 敌人和箭矢带 lane，换道可以躲。
4. 三条通道都有刷怪点，目标区域覆盖三通道。
5. 主机同步玩家和敌人的 lane，重连恢复 lane。

先不要做：

- 自由 Y 连续移动。
- 5 条通道。
- 3D 镜头。
- 通道内的复杂高低差。
- 每个技能单独一套 3D 弹道。
- 主机迁移。

---

## 10. 文档维护

实现时请同步更新：

- `docs/game-design.md`：把“横版 2D”改成“横版清版 + 3 通道”。
- `docs/status-report.md`：记录 2.5D 迁移阶段和验收结果。
- `docs/lan-test-checklist.md`：增加换道同步、命中一致性、重连 lane 恢复。
- `docs/art-request-v4.md`：增加三通道地面带、前景遮挡、通道提示的美术需求。

本文只定义方案，不修改任何游戏代码。实际实施前应先拉独立分支并在单机模式完成阶段 1–2 的验收。
