《乱世烽火》美术交付接收区
================================

把画师给的图包直接放到这个文件夹即可，支持：

  *.pdf          自动提取内嵌图 + 整页渲染（tools/extract_art_pdf.py）
  *.png          按命名规范自动归位（tools/ingest_art_incoming.py）
  *.zip          请先解压到这个目录

然后运行（仓库根目录）：

  python tools/ingest_art_incoming.py --dry-run     # 先看会怎么分，不动文件
  python tools/ingest_art_incoming.py               # 真正复制进 assets/
  python tools/ingest_art_incoming.py --key-bg      # PDF 透明通道丢失时抠底
  python tools/ingest_art_incoming.py --force       # 允许覆盖同名旧图

命名规范见 docs/art-request-v5.md，摘要：

  guanyu_idle.png            角色动作条带      -> assets/actors/
  zhangjiao_skill.png        Boss 动作条带     -> assets/actors/
  elite_general_attack.png   精英将领          -> assets/actors/
  ui_hud_health_fill.png     UI 组件           -> assets/ui/hud/
  item_G01.png               道具图标          -> assets/ui/props/
  prop_tent.png              场景物件          -> assets/ui/props/
  chapter3_sky.png           分层背景          -> assets/backgrounds/layers/
  slash_01.png               特效单帧          -> assets/vfx/
  portrait_guanyu.png        头像              -> assets/portraits/

无法识别命名规则的文件会列在 ingest_report.json 的 unknown 里，不会乱放。

----------------------------------------------------------------
背景图（9 套分层）专用通道
----------------------------------------------------------------

分层背景请放到子目录 art_incoming/bg/，然后运行：

  python tools/ingest_backgrounds.py --dry-run
  python tools/ingest_backgrounds.py

它会自动识别中英文命名（第一章/天空/L1、c2_hulao_L4_战斗层、虎牢关_远景 等），
校验尺寸与透明通道，覆盖前自动备份到 art_incoming/_bg_backup/<时间戳>/，
并写出 art_incoming/bg_ingest_report.json。

验收（Godot headless）：

  Godot_v4.2.2-stable_win64_console.exe --headless --path . \
      --script tools/validate_backgrounds.gd
  Godot_v4.2.2-stable_win64_console.exe --headless --path . \
      tests/background_art_smoke.tscn

输出里的 placeholder=N 表示还有多少层仍是矢量占位图；
正式美术覆盖后这个数字应当变成 0。
