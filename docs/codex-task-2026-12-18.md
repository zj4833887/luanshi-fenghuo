# 给桌面 Codex 的任务指令（2026-12-18，可直接粘贴）

先 `git pull`。Strider 已把 v9 商店 P0 胶囊定版图直传仓库，提交 `a1e9a4a`，在 `art_incoming/steam_store/`，共 8 张：key_art_master、main_capsule、header_capsule、small_capsule、library_capsule、library_hero、library_logo、page_background（画风为张杰 12-17 定的 v2 水墨厚涂版）。今晚请完成下面四项，做完更新 PROGRESS.md 并给张杰简短汇报（每项做到哪一步、测试 RESULT、还卡什么；没做到的如实写，不要用"应该没问题"代替实测）。

1. **商店素材换定版图**
   - 把 `art_incoming/steam_store/` 的 8 张定版图同步进 `docs/steam-store/`，替换之前的合成预发布图（尤其 main_capsule，旧图右下角有 "STORE KEY ART · PRE-RELEASE COMPOSITE" 小字，必须去掉）。
   - 重新生成 contact_sheet，更新该目录 README：标注胶囊已是定版、截图仍是当前版本实机图、预告片未做。

2. **补齐正式截图到 8 张**
   - 现有 6 张，缺：联机大厅（Steam 建房界面）、倒地救援或大招释放。按 `docs/art-request-v9-steam.md` 的编号和 1920×1080 规格补拍，现有编号与 v9 对不上的（现 06 是 loot_shop）一并理顺。
   - 必须是真实游戏画面，不许用合成图冒充。

3. **show_dialogue_once 崩溃结案**
   - 符号还在：`game/scripts/game_hud.gd:135` 定义，`test_scene_controller.gd` 三处调用（章节 intro、Boss 登场两处）。写冒烟测试覆盖首次触发显示、once_per_run 第二次不重复、HUD 未就绪/场景切换时调用不崩，放 `tests/` 按现有 *_smoke 规范命名，实跑记录 RESULT；若复现崩溃，修掉并复测写明根因。在 PROGRESS.md 明确结案，不要再留未验证项。

4. **分发 zip 内容核对**
   - 核对 GitHub Release 上的 `LuanshiFenghuo_v0.6.0_win64.zip`（约 238MB）解压后包含：exe、GodotSteam 相关 DLL、steam_appid.txt、玩家说明。缺任何一样就重新打包上传并说明。
   - 干净机（没装 Godot）启动验证仍未做，这项需要张杰找另一台电脑，你不用假装做过，在 PROGRESS.md 里继续如实标注未验证。

5. **长稳与干净环境替代验证**
   - `tests/run_quad.ps1` 延长到 10 分钟长稳（1 主机 + 3 客户端），记录内存起止峰值，确认无持续增长、无断线未恢复。
   - 干净环境替代：Windows 沙盒（若可用）或新建本地用户 + 清空 Godot/Steam 缓存，解压 0.6.0 zip 启动，进主菜单、开一局单人、打开联机入口各截图留档；做不到如实写卡在哪一步。结果标注"替代验证"，不要写成干净机器已验证。

6. **正式 App ID 切换准备（只准备，不切换）**
   - 核对 App ID 读取链（环境变量 `LUANSHI_STEAM_APP_ID` → `steam_appid.txt` → 回退 480），确认换正式 ID 只需改一处，步骤写进 `docs/steamworks-checklist.md`；成就 ID、云存档、Rich Presence 与后台待配置项逐项对照，标注"待张杰在后台操作"。不要改 `steam_appid.txt` 现值。

7. **商店页文案草稿**
   - 写 `docs/steam-store/store-copy.md`：短描述（300 字内）、长描述、5 条特性要点、系统需求（按 4.4.1 Forward Mobile 实际要求，不许夸大）。只写已实现内容（7 章 45 关、6 武将、56 道具、10 Boss、1–4 人联机），未验证项不要写成卖点。中文先行，英文只做短描述和特性要点。

不要动什么：数值平衡/关卡波次/道具效果；`art_incoming/` 定版图内容（只允许复制覆盖到 docs）；Godot 版本锁定 4.4.1；ENet/IPv6 联机路径；build 产物不入库。不要向任何文档写"4 人联机已验证""干净机器已验证""正式 App ID 已切换"。

不在今晚范围（需要真人/张杰本人，列进汇报提醒即可）：zip 拷到没装 Godot 的电脑验证、双真实 Steam 账号跨机整局、4 人真机联机、Steamworks 后台配置、预告片录制、Boss 平衡真人调优。

## 汇报与关机

全部任务做完后：
1. 更新 PROGRESS.md 为真实状态：每项做到哪一步、测试 RESULT、还卡着什么，没做到的如实写。
2. 代码与文档提交并推送到 GitHub，确认推送成功（git log 能看到新提交）。
3. **确认推送成功后，执行 Windows 关机：`shutdown /s /t 60`。** 推送失败则不要关机，在 PROGRESS.md 写明失败原因后停下等张杰处理。
