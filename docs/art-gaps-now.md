# 《乱世烽火》还差什么图 —— 2026-12-04 当前口径

> 只列**引擎能直接吃**的东西。概念图/设定板/效果图不算交付。
> 完整规范见 `docs/art-request-v5.md`，本文只回答「现在缺哪些、缺多少」。

## 一、已经到位，不用再做

| 项 | 数量 | 状态 |
| --- | --- | --- |
| Boss 序列帧 | 9 个 × 18 帧 = 162 帧 | 已切好进 `assets/actors/bosses/` |
| UI 拆件 | 7 类 64 件透明 PNG | 已切好进 `assets/ui/`，带 manifest |
| 头像 | 13 张 | 有 JPG，**待换透明 PNG** |
| 六武将动作库 | 6 人 × 6 动作 = 294 帧 | **已全部落地**，见下 |

## 二、真正还缺的（按优先级）

### 1. 六武将动作库 —— 已完成（美术可跳过此项）

六名英雄的 6 组动作已全部落进 `assets/actors/heroes/<id>/`，引擎加载器
优先读这里，所以游戏里已经不用占位图了。分两种来源：

| 英雄 | idle / walk / attack | skill / hit / death |
| --- | --- | --- |
| 关羽 / 赵云 / 黄忠 / 诸葛亮 | **画师原图**（18 格整版切片） | 由原图帧派生（同剪影同配色） |
| 张飞 | 供体换色（`spearman_blue` → 玄铁重甲） | 同左，六组同源 |
| 华雄 | 供体换色（`infantry_blue` → 西凉紫甲） | 同左，六组同源 |

派生方式：技能 = 前摇 2 帧 + 普攻 6 帧 + 收势 2 帧；受击 = 3 帧后仰回正；
死亡 = 8 帧缓出旋转倒地。全部保持 256×420、脚底 `y=392`、朝右。

**仍需画师补的**：张飞、华雄的**原创整版**（目前是供体改造，剪影能分辨但
不是本人设计）。画好后按下面规格覆盖即可，代码零改动。

每人 6 条横向条带，**单帧 256×420**，脚底对齐 `y=392`，朝右，四周 ≥40px 透明边：

| 文件 | 帧数 | 动作 |
| --- | --- | --- |
| `<id>_idle.png` | 8 | 待机（呼吸/衣摆） |
| `<id>_walk.png` | 8 | 行走（带武器摆动） |
| `<id>_attack.png` | 6 | 普攻第一段 |
| `<id>_skill.png` | 10 | 技能（前摇/爆发/后摇） |
| `<id>_hit.png` | 3 | 受击后仰 |
| `<id>_death.png` | 8 | 死亡倒地 |

六人 ID：`guanyu` `zhaoyun` `zhangfei` `huangzhong` `zhugeliang` `huaxiong`

交付路径：`assets/actors/heroes/<id>/<id>_<action>_NN.png` 逐帧，
或 `<id>/<action>_strip.png` 整条（例：`guanyu/attack_strip.png`）。

验收：缩到 160×160 纯黑剪影，六个人能一眼分清。

### 2. 背景 9 套 × 6 层 —— 已是手绘级程序图，仍可被替换

54 张现在由 `tools/paint_backgrounds.py` 生成**水墨分层图**（每套独立配色 +
主题物件：营帐/城墙/城门/焚城/战船/栈道/棕榈/墓碑），不再是早期那版纯色矢量。
尺寸、命名、地面线全部锁定，**同名覆盖即生效，不要改文件名、不要改尺寸**。

画师若出正式图，直接覆盖下面这些文件即可，代码零改动；覆盖后
`tools/stamp_background_provenance.py` 不要再跑（否则会把它重新标成占位）。

| 文件 | 尺寸 | 要求 |
| --- | --- | --- |
| `<id>_sky.png` | 2400×1080 | 天空，不透明，可横向循环 |
| `<id>_far.png` | 2400×1080 | 远景，低对比约 50% 雾 |
| `<id>_mid.png` | 2400×1080 | 中景，营帐/树林 |
| `<id>_near.png` | 2400×1080 | 战斗层，地面线对齐 `y≈980` |
| `<id>_fore.png` | 2400×1080 | 前景，**必须透明**（雾/枝/火星） |
| `<id>_tile.png` | 1024×256 | 地面贴片，左右无缝 |

九套 ID：`chapter1`（黄巾/颍川/广宗）、`c2_hulao`（虎牢关）、`c2_luoyang`（洛阳焚城）、
`chapter3`（官渡）、`chapter4`（赤壁）、`chapter5`（入蜀北伐）、
`hidden_nazhong`（南蛮毒瘴）、`hidden_beimang`（北邙山）、`chapter2`（讨董兜底）

交付：放 `art_incoming/bg/`（可以按章节建子目录、可以用中文名），
然后跑 `python tools/ingest_backgrounds.py`，会自动识别、校验、备份、归位。

### 3. 精英将领 + 4 词缀色变层

`elite_general` 一套 6 组动作（规格同武将），外加 4 个色变层：
护盾冷蓝 / 狂暴暗红 / 召唤紫 / 火矢橙（每个一层叠加图，透明底）。

### 4. 水墨特效 6 组重出

现在是整版网格切出来的，尺寸不统一。要 **512×512 逐帧单帧 PNG**、15fps：

| 动作 | 帧数 |
| --- | --- |
| arrow 箭矢拖影 | 4 |
| burst 墨点炸散 | 6 |
| impact 命中冲击 | 6 |
| slash 笔锋弧光 | 8 |
| bigburst 墨爆裂地 | 8 |
| dissolve 化烟消散 | 10 |

命名 `<动作>_01.png` 起连续编号，放 `assets/vfx/`。

### 5. 头像改透明

现有 13 张是带灰底的 JPG，抠底会脏边。要 **1024×1024 透明 PNG**，
命名 `portrait_<id>.png`，放 `assets/portraits/`。

### 6. P2（可以最后做）

- 道具图标 30 个：256×256，`item_<ID>.png`，ID 以 `data/items.csv` 为准
- 剧情插画 4 张：1920×1080
- 场景物件约 15 件：256/512 透明 PNG，`prop_<名称>.png`
- 主菜单背景 1 张：1920×1080
- 章节地图底图 7 张

## 三、交付前自查

1. 所有图是 **PNG-32**，放进黑底不出现白框。
2. 图里**没有任何文字**（按钮、图标、条带都不许有字）。
3. 同一角色所有帧尺寸完全一致，脚底线一致。
4. 角色一律朝右。

## 四、开发侧验收命令

```powershell
python tools/ingest_backgrounds.py --dry-run          # 背景先看会怎么放
python tools/ingest_backgrounds.py                    # 正式归位

Godot_v4.2.2-stable_win64_console.exe --headless --path . --script tools/validate_backgrounds.gd
Godot_v4.2.2-stable_win64_console.exe --headless --path . tests/background_art_smoke.tscn
Godot_v4.2.2-stable_win64_console.exe --headless --path . tests/hero_actions_smoke.tscn
Godot_v4.2.2-stable_win64_console.exe --headless --path . tests/ui_atlas_smoke.tscn
```

`validate_backgrounds` 输出的 `placeholder=N` 就是还剩多少层占位图，正式图覆盖后应变成 0。
