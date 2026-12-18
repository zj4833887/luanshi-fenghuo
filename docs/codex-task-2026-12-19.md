# 给桌面 Codex 的任务指令（2026-12-19，可直接粘贴）

先 `git pull`。当前远程最新为 Strider 的 v10 P0 美术提交 `31a962e`
（张飞/华雄原创整版 + 精英将领 + 4 词缀层，在 `art_incoming/heroes/`、
`art_incoming/elite_general/`），以及本任务单与 P1 头像 13 张
（`art_incoming/portraits/`，见第 1.2 项）。本轮按下面顺序做，做完更新
`PROGRESS.md` 并给张杰简短汇报：每项做到哪一步、测试 RESULT、还卡什么。
没做到的如实写，不许用"应该没问题"代替实测，不许冒充真人验证（第 6 项）。

## 1. 美术入库验收（P0 + P1 头像）

### 1.1 P0：张飞 / 华雄 / 精英将领 + 词缀

- 按 `art_incoming/heroes/README.txt` 入库：
  `art_incoming/heroes/zhangfei/`、`huaxiong/` 的 6 条动作 strip
  （idle 8 / walk 8 / attack 6 / skill 10 / hit 3 / death 8，单帧 256×420、
  脚底 y=392）覆盖到 `assets/actors/heroes/zhangfei/`、
  `assets/actors/heroes/huaxiong/` 对应路径；
  `art_incoming/elite_general/` 的 6 条 strip + 4 张词缀层
  （`affix_shield` / `affix_berserk` / `affix_summon` / `affix_fire_arrow`，
  256×420）覆盖到 `assets/actors/elite_general/`。
- 入库前先核对现有 `assets/actors/heroes/manifest.json` 的加载约定
  （strip 命名 / 切帧方式），与新文件对不上时以现有加载器为准改名，
  不要改加载逻辑去迁就文件名；改了什么写进汇报。
- 验收：跑 `tests/hero_actions_smoke.tscn`，把 RESULT 原样贴进汇报和
  `PROGRESS.md`；另外实机（或离屏截图）确认张飞/华雄/精英将领在战斗中
  朝向、脚底线、缩放与其它武将一致，词缀层叠加位置正确。
  缩到 160×160 纯黑剪影，六名武将能一眼分清（v10 验收标准）。

### 1.2 P1：头像 13 张透明 PNG

- `art_incoming/portraits/portrait_<id>.png` 共 13 张，1024×1024 PNG-32 透明：
  武将 guanyu / zhaoyun / zhangfei / huangzhong / zhugeliang / huaxiong；
  Boss zhangjiao / lvbu / yanliang_wenchou / zhouyu / simayi /
  menghuo_zhurong / zuoci。来源与已知瑕疵见该目录 `README.txt`
  （现有原图重出、无新增绘制细节；赵云/诸葛亮白衣部分原抠图已吃掉，
  深色底不显、浅底可见——入库时不要假装已修复）。
- 入库：复制到 `assets/portraits/` 并**去掉 `portrait_` 前缀**
  （代码加载 `res://assets/portraits/<id>.png`），让 Godot 重新生成
  `.import`；不要直接跑 `tools/ingest_art_incoming.py` 就完事——它会保留
  `portrait_` 前缀，代码读不到。
- 验收：选将界面、HUD 玩家/Boss 头像、对话头像三处实机或离屏截图确认
  不拉伸、不裁脸、黑底无白框；跑相关冒烟（如 `ui_flow_smoke`）贴 RESULT。

## 2. 修正两个已知文档不一致

1. **预告片口径**：`docs/art-request-v10-steam-store-missing.md` 第六节
   优先级仍写"预告片（上架必需，目前 0%）"，与同文档第一节及
   `docs/steam-store/trailer/luanshi_trailer_v1.mp4` 已生成（33.1 秒静帧版）
   矛盾。改成"v1 静帧版已生成，实机录屏 v2 待补"，全文搜索同类表述一并统一。
2. **道具图标数量**：以代码实际数为准——`game/scripts/item_database.gd`
   共 56 件（五行 40 + 遗物 R01–R08 + 诅咒 C01–C05 + 锦囊 T01–T03），
   `assets/ui/icon/icon_<ID>.png` 56 张齐全。`PROGRESS.md` 美术缺口一节
   "道具图标 53 件"是旧数，改成 56；全文搜索 "53 件 / 53个" 同类表述统一，
   并注明其中新增 12 件为脚本扁平图、可同名覆盖。

## 3. 分发 zip 核对重试

- 目标：GitHub Release `v0.6.1-preview` 的
  `LuanshiFenghuo_v0.6.1_win64.zip`（238,299,351 字节，
  SHA-256 `2259AC7C55C40D55EBFC44818F57A679BB4F0FC460662D45C69026F1E57F375C`）。
  上轮本机下载多次断流（8 / 10 / 55 MB），未能完整核对。
- 本轮重试：用支持断点续传的方式分段下载（如 `curl -C -` 多次续传或
  `gh release download` 后校验），下完先算 SHA-256 与上面比对，
  一致再解压核对包含：exe、GodotSteam 相关 DLL、`steam_appid.txt`、
  玩家说明；缺任何一样就重新打包上传并说明。
- 仍断流/校验不一致：如实记录断点位置、已下载字节数、校验结果，
  写进 `PROGRESS.md`，不要写成"已核对"。本地导出包与远程附件大小/digest
  一致只能写"元数据一致"，不等于内容核对完成。

## 4. A 类代码任务（按优先级，每项带验收）

### 4.1 英文覆盖补全

- 现状：主菜单→选关/选将/暂停/结算菜单链已中英双语
  （`meta/localization.gd` + `data/i18n.csv`）；未覆盖：关卡名与目标文案、
  道具/敌人说明、剧情对话（配音不在本项）。
- 做：把上述文案全部接入 i18n key，英文译文补齐；切英文后逐屏检查
  无中文残留、无 key 原样显示、无溢出裁切。
- 验收：扩 `tests/localization_flow_smoke.tscn` 覆盖新增 key
  （每类至少抽查 + 全量 key 双语非空断言），贴 RESULT；
  中文模式回归不破（`localization_smoke` 一并跑）。

### 4.2 UI Theme 落地

- 现状：设计稿与切件接入一部分，九宫格与统一 Theme 未全部落地
  （`PROGRESS.md` P2 第 9 项）。
- 做：建统一 Theme 资源（按钮/面板/标签/进度条等基础控件），
  主菜单、选章、选将、设置、暂停、结算、HUD 逐屏切换到 Theme，
  去掉各屏散落的硬编码样式；视觉保持现有水墨风，不换风格。
- 验收：逐屏离屏截图对照切换前后（布局不位移、文字不裁切）；
  跑 `ui_flow_smoke`、`panels_smoke` 贴 RESULT。

### 4.3 Boss 专属阶段机制（吕布 / 张角优先）

- 现状：10 个 Boss 共用通用 AI 骨架 + 7 种场地机制，专属阶段不足
  （`PROGRESS.md` P1 第 4 项）。本项只做吕布、张角两个，
  做成"能明显改变打法"的阶段机制，不是只换颜色/数值：
  - 吕布：二阶段进入"无双"状态——招式组合与移动模式改变
    （如连续冲锋 + 范围横扫衔接），带明确预警与阶段转换表现。
  - 张角：二阶段"雷法"——场地落雷点位机制改变走位
    （如符雷柱激活顺序/落雷圈），伤害仍只经 `BattleAuthority` 结算，
    客户端只同步预警/命中表现。
- 约束：不改其它 Boss、不改数值平衡曲线（阶段触发血量阈值可配，
  默认值写进汇报）；联机下主机权威，4 进程冒烟不能 desync。
- 验收：新增或扩 `tests/boss_*_smoke` 覆盖两 Boss 阶段触发、
  预警生成、伤害结算、客户端表现同步；跑 `boss_arena_smoke`、
  `boss_variety_smoke` 回归，贴全部 RESULT。

### 4.4 无障碍基础项

- 现状：色盲模式、字幕、UI 缩放、手柄焦点顺序未做
  （`PROGRESS.md` P2 第 13 项）。本项做基础三件：
  1. UI 缩放设置（至少 100% / 125% / 150%，设置面板可调、持久化）；
  2. 手柄焦点顺序：主菜单→选章→选将→设置→暂停→结算全程可手柄走通，
     焦点高亮可见；
  3. 关键提示字幕/文字提示：Boss 阶段、倒地救援等已有音效提示的事件
     同步出文字提示（可开关）。
  色盲模式本轮可只做调研记录，不强行落地；做了就写清方案。
- 验收：新增 `tests/accessibility_smoke.tscn`（缩放档位生效、
  焦点链可遍历、字幕开关生效），贴 RESULT；手柄实机走一遍菜单链截图。

### 4.5 30–60 分钟长稳

- 在已有 4 进程 10 分钟全 PASS 基础上，用 `tests/run_quad.ps1`
  延长到 30 分钟起步（能跑满 60 分钟更好，写清实际时长）：
  记录四端内存起止/峰值曲线、断线重连、名单同步，确认无持续内存增长、
  无未恢复断线。结果标注"本机 4 进程自动化"，不等于 4 真人整局。
- 验收：`QUAD_SOAK_RESULT` 与四端 RESULT 原样贴汇报和 `PROGRESS.md`；
  失败如实记录失败点和日志位置，不要重跑到 PASS 为止掩盖偶发失败
  （偶发失败要记录次数与现象）。

## 5. 不要动什么

- 数值平衡 / 关卡波次 / 道具效果（4.3 的阶段阈值除外）；
- `art_incoming/` 美术文件内容本身（只允许复制入库改名）；
- Godot 版本锁定 4.4.1；ENet/IPv6 联机路径；
- `steam_appid.txt` 现值（仍是测试 480）；
- build 产物不入库。

## 6. 明确禁止冒充真人验证（待张杰/真人项，只列不做）

以下四项本轮**不做、也不许写成已验证**，在汇报和 `PROGRESS.md` 里
继续如实标注"待真人"：

1. 干净机验证：没装 Godot 的另一台电脑双击 zip 跑完整流程；
2. 双真实 Steam 账号跨机整局（公开建房/邀请/Boss/重连/结算）；
3. 4 名真人跨网络整局（自动化 4 进程不算）；
4. 正式 App ID 切换与 Steamworks 后台配置（成就/云存档/Rich Presence
   后台项、Steam Deck 实机）。

同理：预告片实机录屏 v2、Boss/章节机制真人平衡调优，也不在本轮冒充完成。

## 7. 完成标准与关机

1. 上面 1–4 项逐项做完或如实标注卡点；`PROGRESS.md` 更新为真实状态
   （每项做到哪一步、测试 RESULT、还卡什么）。
2. 代码与文档提交并推送到 GitHub，确认推送成功（`git log` 能看到新提交，
   且远程 `main` 与本地一致）。
3. **确认推送成功后，执行 Windows 关机：`shutdown /s /t 60`。**
   推送失败则不要关机，在 `PROGRESS.md` 写明失败原因后停下等张杰处理。
