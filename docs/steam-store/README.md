# 《乱世烽火》Steam 商店页素材包

> 生成日期：2026-12-18（更新）
> 状态：**v9 定版商店图已到位，8 张游戏内截图已补齐，33 秒预告片已生成**。8 张胶囊/头图/库背景/Logo/商店背景已由画师交付并从 `art_incoming/steam_store/` 同名覆盖；8 张截图来自 `0.6.1` 游戏内捕获。
> 来源记录：`art_incoming/steam_store/README.txt`。预发布合成脚本仍保留为无画师素材时的兜底。

## 文件清单

| 文件 | 尺寸 | 用途 | 状态 |
| --- | --- | --- | --- |
| `key_art_master.png` | 1920×1080 | 主视觉母版 / 宣传图 | v9 定版 |
| `main_capsule.png` | 1232×706 | Steam 主胶囊 | v9 定版 |
| `small_capsule.png` | 462×174 | Steam 小胶囊 | v9 定版 |
| `header_capsule.png` | 920×430 | Steam 头图胶囊 | v9 定版 |
| `library_capsule.png` | 600×900 | Steam 库竖版封面 | v9 定版 |
| `library_hero.png` | 3840×1240 | Steam 库大背景 | v9 定版 |
| `library_logo.png` | 1280×720 | 透明 Logo | v9 定版 |
| `page_background.png` | 1438×810 | 商店页背景 | v9 定版 |
| `screenshots/screenshot_01_main_menu.png` | 1920×1080 | 主菜单 | 游戏内截图 |
| `screenshots/screenshot_02_character_select.png` | 1920×1080 | 武将选择 | 游戏内截图 |
| `screenshots/screenshot_03_campaign_map.png` | 1920×1080 | 战役地图 | 游戏内截图 |
| `screenshots/screenshot_04_battle.png` | 1920×1080 | 战斗与 HUD | 游戏内截图 |
| `screenshots/screenshot_05_boss.png` | 1920×1080 | Boss 战 | 游戏内截图 |
| `screenshots/screenshot_06_coop_lobby.png` | 1920×1080 | 4 人联机大厅（ENet 自动化 4 进程演示） | 游戏内截图 |
| `screenshots/screenshot_07_loot_shop.png` | 1920×1080 | 行囊 / 道具与稀有度 | 游戏内截图 |
| `screenshots/screenshot_08_revive_or_skill.png` | 1920×1080 | 倒地救援条 | 游戏内截图 |
| `screenshots/contact_sheet.png` | 自动排版 | 八张截图总览 | 审核辅助 |
| `trailer/luanshi_trailer_v1.mp4` | 1920×1080 30fps 33.1s | 商店预告片（H.264 + AAC） | 由真实 0.6.1 截图 + v9 主视觉合成 |

## 当前素材来源

- 8 张商店图：画师 v9 定版，原始交付在 `art_incoming/steam_store/`；文件内不含生成文字、假 Logo 或评分。
- 截图：`tests/artifacts/` 下由 `tests/capture_*.gd` 捕获的 1920×1080 游戏画面，复制到本目录入库；`tests/artifacts/` 本身仍被 `.gitignore` 排除。
- 截图来源如实说明：
  - `01_main_menu`、`02_character_select`、`03_campaign_map`、`04_battle`、`05_boss`：单人实机画面。
  - `06_coop_lobby`：**ENet 本机 4 进程自动化演示**（1 个带窗口主机 + 3 个无头客户端），不是 4 人真人联机，也不是 Steam 正式联机截图。
  - `07_loot_shop`：单人战斗场景打开行囊面板，展示 7 件不同稀有度道具与 320 金币。
  - `08_revive_or_skill`：单人战斗场景内由测试注入队友并触发真实的倒地/救援状态（走 `BattleAuthority` 权威路径），不是真人双人局。
- 合成兜底：`tools/make_steam_store_assets.py` 仍可用仓库分层背景、头像和系统字体重建预发布版；不要在已有 v9 定版时误运行覆盖正式图。
- 预告片：`tools/make_steam_trailer.py` 用 `docs/steam-store/screenshots/` 的 8 张真实 0.6.1 截图 + `key_art_master.png` + `library_logo.png` + 游戏内 `music_battle.wav` 合成，33.1 秒、1920×1080、30fps、H.264 High + AAC 192k，字幕在顶部、不遮挡底部技能栏；不含虚构画面，**不是实机录屏**，是静帧推拉剪辑。需要实机录屏版时另录后替换同名文件即可。

## 重新生成

```powershell
$py='C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
& $py tools\make_steam_store_assets.py
```

仅在需要重建预发布兜底时重做胶囊和 Logo、不动截图：

```powershell
& $py tools\make_steam_store_assets.py --skip-screenshots
```

只按 `screenshots/screenshot_*.png` 重新排版总览（不改动任何正式图）：

```powershell
& $py tools\make_steam_store_assets.py --contact-sheet-only
```

重新生成预告片（需要 `pip install imageio-ffmpeg`）：

```powershell
& $py tools\make_steam_trailer.py
```

## 送审前检查规则

1. 画师后续修订先投 `art_incoming/steam_store/`，验收后按本目录同名覆盖，尺寸不得变化。
2. 核对主胶囊缩小到 308×176 后仍能辨认标题与三名主角，透明 Logo 的 alpha 通道正常。
3. 截图必须来自当前版本游戏，不叠加宣传文字；每张保留 1920×1080、无拉伸、无鼠标指针。
4. Steamworks 后台仍缺正式 App ID、年龄问卷、隐私政策、成就/云存档配置；这些不在图片包内，见 `docs/steamworks-checklist.md`。
5. 文案草稿在 `store-copy.md`（中文短/长描述、5 条特性、系统需求、英文短描述）。
6. 预告片 `trailer/luanshi_trailer_v1.mp4` 是静帧剪辑版（33.1 秒），可用于商店页占位；实机录屏版待录。
