# 《乱世烽火》Steam 商店页素材包

> 生成日期：2026-12-17
> 生成脚本：`tools/make_steam_store_assets.py`
> 状态：**可上传/可预览的预发布素材**。主视觉由仓库现有分层背景与透明头像确定性合成，截图来自游戏内捕获；正式送审前请用 `docs/art-request-v9-steam.md` 的 Muse 正式图同名覆盖。

## 文件清单

| 文件 | 尺寸 | 用途 | 状态 |
| --- | --- | --- | --- |
| `key_art_master.png` | 1920×1080 | 主视觉母版 / 宣传图 | 合成预发布版 |
| `main_capsule.png` | 1232×706 | Steam 主胶囊 | 合成预发布版 |
| `small_capsule.png` | 462×174 | Steam 小胶囊 | 合成预发布版 |
| `header_capsule.png` | 920×430 | Steam 头图胶囊 | 合成预发布版 |
| `library_capsule.png` | 600×900 | Steam 库竖版封面 | 合成预发布版 |
| `library_hero.png` | 3840×1240 | Steam 库大背景 | 合成预发布版 |
| `library_logo.png` | 1280×720 | 透明 Logo | 合成预发布版 |
| `page_background.png` | 1438×810 | 商店页背景 | 合成预发布版 |
| `screenshots/screenshot_01_main_menu.png` | 1920×1080 | 主菜单 | 游戏内截图 |
| `screenshots/screenshot_02_character_select.png` | 1920×1080 | 武将选择 | 游戏内截图 |
| `screenshots/screenshot_03_campaign_map.png` | 1920×1080 | 战役地图 | 游戏内截图 |
| `screenshots/screenshot_04_battle.png` | 1920×1080 | 战斗与 HUD | 游戏内截图 |
| `screenshots/screenshot_05_boss.png` | 1920×1080 | Boss 战 | 游戏内截图 |
| `screenshots/screenshot_06_loot_shop.png` | 1920×1080 | 军需铺与场景 | 游戏内截图 |
| `screenshots/contact_sheet.png` | 自动排版 | 六张截图总览 | 审核辅助 |

## 当前素材来源

- 背景：`assets/backgrounds/layers/` 中的 `chapter1`、`chapter5`、`c2_hulao` 五层视差合成。
- 人物：`assets/portraits/` 中的关羽、赵云、张飞、吕布、张角透明头像。
- 标题：Windows 自带书法字体 `STXINGKA.TTF`；正文为 `msyh.ttc` / `msyhbd.ttc`。
- 截图：`tests/artifacts/` 下由 `tests/capture_*.gd` 捕获的 1920×1080 游戏画面，复制到本目录入库；`tests/artifacts/` 本身仍被 `.gitignore` 排除。

## 重新生成

```powershell
$py='C:\Users\18406\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
& $py tools\make_steam_store_assets.py
```

只重做胶囊和 Logo、不动截图：

```powershell
& $py tools\make_steam_store_assets.py --skip-screenshots
```

## 送审前替换规则

1. 让 Muse 按 `docs/art-request-v9-steam.md` 交付，原始投放放 `art_incoming/steam_store/`（该目录只保留说明，不把大图强推入库）。
2. 验收通过后，用正式图按本目录同名覆盖，尺寸不得变化。
3. 截图必须来自当前版本游戏，不叠加宣传文字；每张保留 1920×1080、无拉伸、无鼠标指针。
4. 正式主视觉到位前，本目录图片可作为开发预览与 GitHub 展示，不应标成“最终美术”。
5. Steamworks 后台仍缺正式 App ID、年龄问卷、隐私政策、成就/云存档配置；这些不在图片包内，见 `docs/steamworks-checklist.md`。
