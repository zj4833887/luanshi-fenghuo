# 《乱世烽火》美术缺口与商店页收尾需求 v10

> 给 Muse / 外包美术 / 原型师
> 日期：2026-12-18
> 适用版本：`0.6.1`（Godot 4.4.1）
> 说明：v9 的 8 张商店胶囊/头图/库背景/Logo/商店背景**已定版并入库**，
> 8 张 1920×1080 游戏内截图**已补齐**。本单只列仍然缺的图与可替换项，
> 交付仍走 `art_incoming/`，由开发侧验收后同名覆盖，代码零改动。

## 一、已经到位，不用再做

| 项 | 位置 | 状态 |
| --- | --- | --- |
| 商店胶囊/头图/库封面/库大背景/透明 Logo/商店背景 8 张 | `art_incoming/steam_store/`、`docs/steam-store/` | v9 定版，已入库 |
| 商店截图 8 张（1920×1080） | `docs/steam-store/screenshots/` | 0.6.1 实机捕获，已入库 |
| 截图总览 `contact_sheet.png` | 同上 | 已按 8 张重排 |
| 商店文案草稿 `store-copy.md` | `docs/steam-store/` | 已写，中文 + 英文短描述 |
| 六武将 6 组动作（idle/walk/attack/skill/hit/death） | `assets/actors/heroes/<id>/` | 已落地，可替换 |
| 9 套 Boss 序列帧（每套 18 帧） | `assets/actors/bosses/<id>/` | 已落地，可替换 |

## 二、P0：上架前最需要的图

### 1. 预告片（v1 静帧版已生成；实机录屏版待补）

- 规格：30–60 秒，1920×1080，30fps，H.264 MP4。
- 建议结构：标题 3s → 3 人合作战斗 15s → Boss 预警与大招 15s →
  道具构筑 8s → 结尾 Logo 4s。
- 现状：`docs/steam-store/trailer/luanshi_trailer_v1.mp4` 已生成（33.1 秒、
  1920×1080 30fps、H.264 + AAC），由 8 张真实 0.6.1 截图 + v9 主视觉 +
  游戏内 `music_battle.wav` 做静帧推拉剪辑，可用于商店页占位，**不是实机录屏**。
- 仍需：用 0.6.1 导出包录一段真实战斗/Boss 实机画面，替换或补成 v2；
  交付放 `art_incoming/trailer/`，附 `README.txt` 写清录制版本、是否自动化、
  账号名是否已遮挡。

### 2. 张飞 / 华雄 原创角色整版（目前是供体换色）

- 现状：`assets/actors/heroes/manifest.json` 里 `zhangfei` 源为
  `spearman_blue.png`、`huaxiong` 源为 `infantry_blue.png`（`mode: rebuild`），
  能分辨但非原创设计。
- 规格：每人 6 条动作，单帧 256×420，脚底对齐 `y=392`，朝右，四周 ≥40px
  透明边；`idle` 8 帧、`walk` 8 帧、`attack` 6 帧、`skill` 10 帧、
  `hit` 3 帧、`death` 8 帧。
- 交付：`assets/actors/heroes/<id>/<id>_<action>_NN.png` 或
  `<id>/<action>_strip.png`；覆盖后跑 `tests/hero_actions_smoke.tscn`。
- 验收：缩到 160×160 纯黑剪影，六名武将能一眼分清。

### 3. 精英将领 + 4 词缀色变层

- `elite_general` 一套 6 组动作（规格同武将）。
- 4 个叠加色变层（透明底）：护盾冷蓝、狂暴暗红、召唤紫、火矢橙。
- 交付：`assets/actors/elite_general/`；色变层命名
  `affix_shield.png` / `affix_berserk.png` / `affix_summon.png` / `affix_fire_arrow.png`。

## 三、P1：可替换的现有占位/程序图

### 4. 背景 9 套 × 6 层（当前是程序绘制水墨分层）

- 现状：`tools/paint_backgrounds.py` 生成，能用但非画师手绘。
- 规格与命名（同名覆盖，不改尺寸）：
  - `<id>_sky.png` 2400×1080（不透明、可横向循环）
  - `<id>_far.png` 2400×1080（低对比约 50% 雾）
  - `<id>_mid.png` 2400×1080
  - `<id>_near.png` 2400×1080（战斗层，地面线 `y≈980`）
  - `<id>_fore.png` 2400×1080（**必须透明**）
  - `<id>_tile.png` 1024×256（左右无缝）
- 9 个 ID：`chapter1`、`c2_hulao`、`c2_luoyang`、`chapter2`、`chapter3`、
  `chapter4`、`chapter5`、`hidden_nazhong`、`hidden_beimang`。
- 交付：放 `art_incoming/bg/`，开发侧跑 `python tools/ingest_backgrounds.py`。

### 5. 水墨特效 6 组（当前是整版网格切图）

- 规格：512×512 逐帧 PNG，15fps，透明底，命名 `<动作>_01.png` 起连续编号。
- 动作与帧数：`arrow` 4、`burst` 6、`impact` 6、`slash` 8、`bigburst` 8、
  `dissolve` 10。放 `assets/vfx/`。

### 6. 头像 13 张改透明 PNG

- 规格：1024×1024 透明 PNG，命名 `portrait_<id>.png`，放 `assets/portraits/`。
- 现有为带灰底 JPG，抠底易脏边，需重出。

## 四、P2：可选打磨

- 道具图标：56 件已有 `assets/ui/icon/icon_<ID>.png`；其中新增 12 件是脚本
  生成的扁平图，画师可按 `data/items.csv` 的 ID 同名覆盖为 256×256 正式图标。
- 剧情插画 4 张（1920×1080）。
- 场景物件约 15 件（256/512 透明 PNG，`prop_<名称>.png`）。
- 主菜单背景 1 张（1920×1080）。
- 章节地图底图 7 张。

## 五、交付格式与验收

1. 原始交付放 `art_incoming/<类别>/`，保持文件名；不要只发一张压缩总览图。
2. PNG-32，放进黑底不出现白框；图内不出现任何文字、假 Logo、假评分。
3. 同一角色所有帧尺寸一致、脚底线一致、一律朝右。
4. 交付附 `README.txt`：批次号、数量、尺寸、透明通道、是否自动化/参考素材。
5. 画师素材授权记录随交付保留（CC0/署名要求逐项写清）。
6. 开发侧验收后同名覆盖 `assets/` 或 `docs/steam-store/`，并跑对应冒烟测试。

## 六、优先级

1. 预告片实机录屏 v2（上架必需；v1 静帧版 33.1 秒已生成，见
   `docs/steam-store/trailer/luanshi_trailer_v1.mp4`，本项只差实机录屏替换）
2. 张飞 / 华雄 原创整版
3. 精英将领 + 4 词缀色变层
4. 背景 9 套手绘替换
5. 水墨特效 6 组、头像透明 PNG
6. 道具图标 / 剧情插画 / 场景物件 / 地图底图
