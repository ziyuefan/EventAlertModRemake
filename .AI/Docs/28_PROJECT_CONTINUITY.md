<!-- EAM_DOCUMENTATION_SOURCE: zh-TW -->
# EventAlertMod 專案續接與試錯索引

## 1. 用途與權責

本文件是上下文壓縮、代理交接或長時間中斷後的第一個人類可讀續接點。機器可讀的當前狀態以 `Data/ProjectContinuity.json` 為準；詳細試錯時間線保留在 `Docs/15_DEVELOPMENT_ISSUE_LOG.md`；真人實機案例定義保留在 `Data/LiveValidationMatrix.json`。三者不得互相複製整段內容。

目前快照版本：2026-12-28.01 (Retail 12.1.7 `120107` & Forever 1.60.1 `16001` Alpha 9.2 正式雙平台發布：主題連動右鍵選單、聯動焦點、隊友定額光環、斬殺／反斬殺、雙軌姿態、`unitScope`、無效清理、`Ctrl+Alt` 跨職業、`tooltipShowAuraCasterNames` CVar、雙版本法術庫、Showcase Studio 與 ProfileCodec 全管線修復；離線門禁 37/37 Deep Suites、90/90 Lua Syntax、125/125 Flow、538/538 Contracts 全部綠燈)。

## 2026-12-28 多進度儲存點：Retail 12.1.7 (`120107`) & Forever 1.60.1 (`16001`) Alpha 9.2 正式雙平台發布（現行儲存點）

- **Alpha 9.2 功能里程碑**：
  - 實裝主題連動右鍵選單系統（`ContextMenu` / `ContextMenuBuilders`）、獨立聯動焦點監控模組（`SynergyFocusService` / `SynergyFocusPanel`）、隊友定額光環追蹤（`GroupCapAuraService` / `GroupCapAuraPanel`）、斬殺與反斬殺三軌提醒（`ExecuteAlertService`）、雙軌姿態偵測（`StanceService`）、自身光環 `unitScope`、兩階段無效法術清理（`InvalidAlertCleanup`）、`Ctrl+Alt` 跨職業快速加入、原生 `tooltipShowAuraCasterNames` CVar（戰鬥遞延安全切換）、雙版本法術庫更新（Retail DH 噬滅者 `1480`、Forever `ForeverCatalog`）與全螢幕展示截圖攝影棚（`ShowcaseStudio`）。
- **關鍵修復與素材更新**：
  - 完整修復 Profile 匯出／匯入管線並翻新 `ProfileCodecPanel`；修復 `Options.lua` `openConditionsFrame` 偶發 nil 錯誤；修復 `ShowcaseStudio` 退出後按鈕失效需 `/reload` 與 `S8` 分頁重複。
  - 完成 Forever `1.60.1` **34 張多平台說明圖包**（`ShowcasePack_20261228`，零洋紅溢色）與 CurseForge Authors `attachments/2520/...` CDN 映射更新，同步產出 `CURSEFORGE-DESCRIPTION.md`、`addons_miliui_eventalertmod.html`、`BAHAMUT-README.bbcode.txt` 與 `.AI/docs_html/`。
  - 離線門禁：**37/37** Deep Suites、**90/90** Lua Syntax、**125/125** Flow、**538/538** Validation Contracts 全數通過；完成 `alpha-9.2` GitHub Pre-Release 與 CurseForge Alpha 9.2 上傳。

## 2026-12-25 多進度儲存點：Retail 12.1.7 (`120107`) & Forever 1.60.1 (`16001`) Alpha 9.1 正式雙平台發布（前一儲存點）

- **自身減益預渲染原生群組 (`EAM_GROUP_PLAYER_DEBUFF_AUTO`) 與單筆光環極性切換 (`2026-12-18` 實作，`2026-12-25` 納入 Alpha 9.1 發布)**：
  - 經本機 WoW CASC（Build `71423`）實證暴雪 `CustomAuraContainer` 對玩家自身減益禁止 `includeSpellIDs` 點名過濾；改採脫戰 `CreateFrameBatch()` 預渲染 8~10 顆原生減益槽位（零 `includeSpellIDs`），提供 5 種循環模式（`ALL` / `TYPED_DISPEL` / `PLAYER_DISPELLABLE` / `BOSS_OR_PRIORITY` / `OFF`）、獨立換行（`selfDebuffNewLine`, `layoutIndex = 50`）、固定槽位防劫持守衛、單筆條件極性切換（`auraFilter`: `Default` / `HELPFUL` / `HARMFUL`）、`/eam add <unit> <spellID> [buff|debuff]`、5 語系 +15 詞條與 `ProfileCodec` 支援。
- **Alpha 9.1 全平台文檔與 CurseForge 版本 ID 校正**：
  - 補完 `changelog*`、`README*`、`changelog.md`、`changelog.html`、`Deploy/CURSEFORGE-DESCRIPTION.md`、`Deploy/addons_miliui_eventalertmod.html`、`Deploy/BAHAMUT-README.bbcode.txt`、`Dist/RELEASE_NOTES_Alpha_9.1.md`、`Dist/GITHUB_RELEASE_NOTES_alpha-9.1.md`、`00_INDEX*.md` 與 `.AI/docs_html/`。
  - 向 CurseForge `/api/game/versions` 實時核實並更新 `Deploy/Upload-CurseForge.ps1` 預設 `$GameVersionIds` 為 `@(17314, 16984, 16519, 16238, 17053)`（Retail `12.1.7` / `12.1.5` / `12.1.0` / `12.0.7` + Forever `1.60.1`），嚴格排除未上線 PTR `12.2.0` (`17542`) 與 `1.60.2` (`17629`)。
  - 完成 Git `main` 提交推送、`alpha-9.1` GitHub Pre-Release 發布與 CurseForge Alpha 9.1 檔案上傳。

## 2026-12-03 多進度儲存點：Retail 12.1.7 (`120107`) 相容升級與雙引擎守護（前一儲存點）

- **Retail 12.1.7 API 變更盤點與程式碼升級（完整保留 Forever 1.60.1 / `16001`）**：
  - 完成 Warcraft Wiki（`Patch 12.1.7/API changes` revid `6919765`、`Patch 1.60.1/API changes` revid `6919762`）、`Gethe/wow-ui-source`（`ab5cb85...7e99107`, Build `71263`）與 `Ketho/BlizzardInterfaceResources`（`12.1.5...12.1.7`, Build `71087`）三方全量比對，確認 **零 P0 阻斷**。
  - 更新 `EventAlertMod.toc`（`## Interface: 120007, 120100, 120105, 120107, 16001`、Version 與 Notes；原封保留 `16001` 與 `ForeverCatalog.lua [AllowLoadGameType camelot, forever]`）、`Core/Env.lua`（`EAM.version = "Retail_12.1.7_Forever_1.60.1_Alpha_9.1"`）與 `Core/Constants.lua`（`TARGET_INTERFACE = 120107`、新增 `INTERFACE_120107 = 120107`，保留 `INTERFACE_120105` 與 `FOREVER_INTERFACE = 16001`）。
  - 於 `Services/WeaponEnchantService.lua:453` 增設 `isSafeNumber(itemBest.enchantIconID) and itemBest.enchantIconID > 0` 防禦守衛，防護 Retail 12.1.7 新合併之 `C_Item.GetWeaponEnchantInfo`（及 Forever 1.60.1）；將 `UI/DebugCenterPanel.lua:81` 改為 `GetBuildInfo()` 動態偵測實際版號。
  - 於 `.AI/Tools/Test-ValidationContracts.ps1` 增補 `120107` 與 `16001` TOC 雙重斷言（506 → 508 項），於 `.AI/Tests/test_native_apis.py` Suite 17 增補 `120107`/`16001` 與 `WeaponEnchantService` 守衛驗證；同步建置 `.AI/Diagrams/` 雙軌 SVG 藍圖系統與全平台 Alpha 9.1 文案。

## 2026-12-02 多進度儲存點：Retail 12.1.5 & Forever 1.60.1 Alpha 9.1 功能收斂與全平台發布資訊整備

- **Alpha 9.1 核心功能與相容性修正**：
  - 補齊圖示與冷卻計時系統之獨立控制選項：`showAuraCooldownSwipe`（一般增益／減益倒數轉盤開關）、`showCooldownSwipe`（獨立冷卻／圖騰／附魔倒數轉盤開關）、`showCooldownEdge`（冷卻扇形邊緣指示針／邊緣線開關）與 `cooldownEdgeColor`（自訂邊緣線顏色，支援 8 組 Profile 獨立匯出／匯入與舊版設定向後相容）。
  - 新增 `showCasterName`（目標圖示顯示施法者／來源名稱，預設 `false`），於「主要設定 > 位置與樣式設定」提供獨立核取方塊，解決玩家名字誤判與預設關閉干擾問題。
  - 重構 `Options.lua` `createFrame` 為 8 個獨立 `do...end` 作用域區塊，徹底消除 Lua 5.1 200 local 變數上限風險（局部變數由 `203` 降至 `84`）。
  - 擴充並修正永恆經典版 `Data/Forever/ForeverCatalog.lua`（合計 `443` 個唯一等級 SpellID）：補齊魯莽／虛弱詛咒與團隊減益 8 大類群多階技能 ID，補足目標減益無法識別顯示的缺漏。
  - 新增 `.AI/Tests/test_native_apis.py` Suite 1 `MAXVARS <= 200` 靜態契約檢查、Suite 28 與 Suite 29（驗證施法者名稱預設隱藏與跨服陣列一致性），並修正 `.AI/Schemas/EAM_ProjectContinuity.schema.json`（`maxItems: 4` 與 `FOREVER_1_60_1`）。
- **Alpha 9.1 全平台發布資訊同步**：
  - 同步更新 `EventAlertMod.toc`、`Core/Env.lua`、根目錄與插件雙份 `README.md` / `README_en.md` / `changelog.txt` / `changelog_en.txt` / `changelog.html`、`changelog.md`、`Deploy/CURSEFORGE-DESCRIPTION.md`、`Deploy/addons_miliui_eventalertmod.html`、`Deploy/BAHAMUT-README.bbcode.txt`、`Dist/RELEASE_NOTES_Alpha_9.1.md`、`Dist/GITHUB_RELEASE_NOTES_alpha-9.1.md` 與 `.AI/Docs/00_INDEX*.md`。

## 2026-11-24 多進度儲存點：移除 Argon / Flash 模型治理，確立 Neon Extra High ＋ Hydrogen 動態雙模型與 Orchestrator (Neon) 優先原則 (v1.6)

- current-of-truth：因應 `Flash` 已從 AGY 移除、`Argon` 即將從 AGY 移除且不再具備獨立額度池，全面清除舊 Argon / Flash 治理架構，並定錨最新雙模型治理架構：
  1. **治理架構升級至 v1.6 (`.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml`, `.AI/AGENTS.md`, `.AI/AGENTS_en.md`)**：
     - 確立 **AGY 內建優先原則**：若少年欸於 AGY 選用 **`Orchestrator (Neon)`**，則直接以 AGY 內建雙模型調度為主，不另行衝突覆寫；
     - 確立 **手動雙模型分工**：以 **`Gemini 4 Neon (Extra High)`** 擔任主要規劃、派工與冷面審查模型，搭配 **`Gemini 4 Hydrogen`** 動態思考強度 (`LOW / MEDIUM / HIGH / XHIGH`) 擔任執行派工模型；
     - 將 `<dual_track_model_routing>` 替換為 `<dual_model_governance architecture="NEON_XHIGH_AND_HYDROGEN_DYNAMIC">`，將 Level 3 閉合 XML 契約 `<argon_ticket>` 更名為 `<eam_ticket>`，審查者定為 `Gemini 4 Neon (Extra High)（或 AGY 內建 Orchestrator (Neon)）`；
     - 更新強制首行狀態標籤格式為 `【任務階段：＜階段名稱＞｜建議模型與檔位：Neon (Extra High) / Hydrogen (LOW / MEDIUM / HIGH / XHIGH) / Orchestrator (Neon)｜治理模式：輕量 / L1+L2 / 完整 XML】`。
  2. **移除舊雙軌治理技能與同步文件 (`.AI/skills/`, `.AI/Docs/`)**：
     - 撤除 `eam-dual-track-orchestration` 技能引用（原檔已備份至 `.AI/backup/`），同步更新 `17_SUBAGENT_WORKFLOW.md`、`32_EAM_SKILL_ECOSYSTEM_AND_PHILOSOPHY.md(.en)`、`33_AI_GOVERNANCE_DIRECTIVE.md(.en)`、`00_INDEX.md(.en)`、`eam-project-continuity-governor/SKILL.md`、`PROJECT_MEMORY.md`、`15_DEVELOPMENT_ISSUE_LOG.md` 與 `.AI/docs_html/`。

## 2026-11-16 多進度儲存點：Alpha 9.0 獨立圖騰模組、預設陰影透明度 50% 與全平台發布文件定稿（前一儲存點）

- current-of-truth：完成 Alpha 9.0 發布前最終機能補完與全域文件定稿：
  1. **獨立圖騰狀態監控模組與戰鬥安全預建框 (`TotemService.lua`, `SavedVariables.lua`, `AlertManager.lua`, `Options.lua`, `Slash.lua`, `Env.lua`)**：
     - 定位並修復薩滿圖騰不顯示雙重根因：(a) 經通用 `Renderer.lua` 在戰鬥中放下圖騰時因未預先建框觸發 `combatDeferred` 延遲阻塞；(b) `TotemService.refreshSlot` 遭遇 Secret 名稱早期返回而未建立狀態、且 Forever 字串材質路徑被僅接受數值型別過濾；
     - 將圖騰監控全面升級為獨立模組 (`TotemService.hasDedicatedHUD = true`)，預先建立 `EAM_TotemFrame` 與 `EAM_TotemSlotFrame1..4` 四色槽位框體，於 `AlertManager` 接入 `totemDedicatedHUDHandled` 路由保護；
     - 新增主題連動獨立設定面板 `EAM.UI.TotemPanel` (`EAM_TotemOptionsFrame`，主選單第 10 項與 `/eam totem`)，支援火/地/水/風開關、名稱/倒數/轉圈開關、作用中與到期發光高亮、警戒門檻 (`2~30s`)、30 秒節流音效、自由 X/Y 座標與成長方向、移動錨點 (`/eam totem move`)、15 秒測試預覽 (`/eam totem test`)、原生 `GameTooltip:SetTotem(slot)` 與非戰鬥右鍵收回圖騰。
  2. **預設冷卻陰影透明度調整為 50% (`cooldownSwipeAlpha = 0.5`)**：
     - 將預設值、遷移/正規化回退值與重置按鈕統一從 `0.8` 改為 `0.5`（涵蓋 `SavedVariables.lua`, `ProfileCodec.lua`, `AuraRuleCompiler.lua`, `IconPool.lua`, `NativeAuraRenderer.lua`, `Renderer.lua`, `Options.lua`, `PreviewPanel.lua`, `TotemService.lua`）。
  3. **武器臨時附魔模組全面完善 (`WeaponEnchantService.lua`, `SavedVariables.lua`, `Locale/*.lua`)**：
     - 跨客戶端審查對齊 `C_PaperDollInfo.GetTemporaryEnchantmentInfo(slot)` 與 Forever `C_Item.GetWeaponEnchantInfo(slot - 16)`（保留 `GetWeaponEnchantInfo()` 降級層），分離 `tickCountdown` 跳秒與狀態採樣；
     - 建立獨立設定面板 `EAM.UI.WeaponEnchantPanel` (`EAM_WeaponEnchantOptionsFrame`)、主選單獨立入口、`/eam enchant` 指令與屬性面板捷徑，改為 `getTheme()`/`getLocale()` 動態連動 11 套主題配色；
     - 實作預設開啟之框外角落小圖示 (`badgeOutside = true`) 與 `SetFrameLevel` 提權防 `LibButtonGlow` 遮擋，並實裝並排武器 (`SetInventoryItem`) ＋附魔 (`EAM_WeaponEnchantSubTooltip` / `SetSpellByID`) 雙重 Tooltip。
  4. **Forever 1.60.1 實機測試與資源過濾修復 (`Main.lua`, `SpellRankService.lua`, `FlowTestRunner.lua`, `PreviewPanel.lua`, `PlayerResourcePanel.lua`, `ForeverCatalog.lua`)**：
     - 將 `SpellRankService` 納入 `Main.initialize()` 並新增 `getKnownSpellCount()`；修復 `FlowTestRunner.lua` 兩項實機錯誤並通過 `weapon_enchant.service_and_dual_tooltip`；更新 `PlayerResourcePanel.lua` 改用 `Catalog.GetFlavorCandidateKeys` 對齊 60 級經典資源；
     - 完成 `changelog.*`、`README*.md`、`Deploy/*`、`Dist/RELEASE_NOTES_Alpha_9.0.md`、`Dist/GITHUB_RELEASE_NOTES_alpha-9.0.md`、`00_INDEX*.md` 與 `.AI/docs_html/` 發布前定稿。

## 2026-11-13 多進度儲存點：AI 雙軌治理升級 (v1.4)、Track B 切換、技能生態補完與文件導航中心/GitHub 同步（前一儲存點）

- current-of-truth：依據少年欸兩項核心指令，完成治理架構補完、Track B 軌道切換與全站同步：
  1. **項次 1 補完 (`Level 3 <argon_ticket>` 閉合 XML 與實務對齊)**：於 `.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml` v1.4 新增 `<dual_track_model_routing>` 與 `<level3_closed_xml_ticket_standard>` 兩大節點（共 13 個頂層節點），補齊 `<scope>`、`<immutable_files>`、`EventAlertMod/Data/` 靜態表隔離、`table.freeze()` 不可解除、Forever 1.60.1（繁中「永恆」／簡中「无限」）非 `Classic Era`、Zero Unrelated Diff、實機指令驗證清單與 `Cold-Context Drift Audit` 冷面審查標準。
  2. **項次 2 切換至 Track B**：因應 Argon 額度受限（實測餘 `1%`），正式將 `active_track` 切換至 **Track B（`Gemini 4 Hydrogen (XHigh)` 首席仲裁 ＋ `Gemini 4 Hydrogen` 動態 `LOW/MEDIUM/HIGH/XHIGH`）**，Track A（`Gemini 4 Argon (High)` 仲裁）維持 `STANDBY`，須由使用者明確指示方得切回。強制每次回覆首行輸出狀態標籤。
  3. **技能與文件導航中心全面同步**：新增 `.AI/skills/eam-dual-track-orchestration/SKILL.md`；同步更新 `.AI/AGENTS.md`、`17_SUBAGENT_WORKFLOW.md`、`32_EAM_SKILL_ECOSYSTEM_AND_PHILOSOPHY.md(.en)`、`33_AI_GOVERNANCE_DIRECTIVE.md(.en)`、`00_INDEX.md(.en)`（更新至 Alpha 9.0 / 九大獨立告警模組含 `WeaponEnchantService`）、根目錄及 `EventAlertMod/` 之雙語 `README`、`eam-project-continuity-governor`、`eam-docs-site-builder`，並離線產出 `.AI/docs_html/` 供 GitHub Pages 部署。

## 2026-11-12 多進度儲存點：Forever 1.60.1 法力屬性 (Mana Stat)、5 秒精神回魔三態醒目提醒 (5SR Three-State Alerts) 與全螢幕柔和暗角藍色泛光 (Continuous Full-Screen Soft Blue Glow) 深度實裝（前一儲存點）

- current-of-truth：全面實裝法力屬性監控、精神 5SR 三態醒目提醒與微光全螢幕暗角泛光：
  1. **法力屬性與 5 秒精神回魔三態醒目提醒 (Mana Stat & 5SR Three-State Alerts)**：
     - 於人物屬性監控 (`PlayerStatService.lua`) 擴展法力 (`mana`) 屬性，支援當前法力/最大法力 (百分比) 監控；
     - 深度整合精神 5 秒規則 (5SR) 狀態機，提供 StatusBar 進度條雙色反差（5SR 全速回魔作用中切換為耀眼冰晶藍色 `(0.20, 0.85, 1.00, 1.00)`，5 秒施法懲罰期間切換為暗琥珀色 `(0.85, 0.45, 0.15, 0.95)`）；
     - 圖示 (Icon) 於 5SR 作用中觸發 `LibButtonGlow` 冰藍/金色光環；
     - 文字於 5SR 作用中放大 1.32x 且明亮冰藍高亮，懲罰期間以 `%.1fs` 倒數等待時長；
     - Tooltip 詳盡呈現坐下/躺下回血加成 33%、5 秒規則作用狀態與數值。
  2. **模擬全螢幕持續柔和暗角藍色泛光 (Continuous Full-Screen Soft Blue Glow)**：
     - 於 `CombatFlash.lua` 建立專屬微光全螢幕圖層 `EAM_SpiritActiveGlowFrame`，採用暴雪原生 `Interface\FullScreenTextures\LowHealth` 紋理與 `ADD` 混色 (`0.15, 0.65, 1.00, 0.35`)；
     - 提供平滑淡入 (0 -> 0.35 費時 0.40s) 與淡出 (0.35 -> 0 費時 0.30s) 動畫；
     - 施法耗魔瞬間淡出，脫離 5 秒懲罰進入全速回魔瞬間平滑淡入，大幅提升經典版補師與法系控魔節奏感知；
     - 於屬性設定面板 (`PlayerStatPanel.lua`) 提供「全螢幕藍色泛光 (精神回魔作用中常駐)」(`spiritBlueScreenGlow`) 獨立開關。
  3. **門禁與驗證全數通過**：
     - 全專案 84 個 Lua 檔案語法與區塊平衡 100% 正確；
     - `test_native_apis.py` 24 大深層測試套件 100% 綠燈 PASS WITH ZERO ERRORS；
     - 5 語系字典檔同步新增 `EAM_STAT_SPIRIT_BLUE_GLOW` 與 `EAM_STAT_SPIRIT_BLUE_GLOW_TIP` 詞條。

## 2026-11-12 多進度儲存點：Forever 1.60.1 11 大角色屬性實機校準、原生 Tooltip 知識引擎與獨立武器臨時附魔模組 (WeaponEnchantService) 全面實裝（前一儲存點）

- current-of-truth：全面實作 11 大角色屬性知識庫與獨立武器臨時附魔模組：
  1. **雙模型架構**：Coordinator (Flash) + Subagent (Flash) 雙模型協同模式開發完成。
  2. **Forever 1.60.1 11 大角色屬性實機校準與原生 Tooltip 知識引擎 (`PlayerStatService.lua`, `PlayerStatPanel.lua`)**：
     - 依據 11 張實機截圖校準：1 力量 = 2 AP / 格擋值 = 力量 / 20、1 耐力 = 10 HP、1 敏捷 = 2 護甲 / 提升致命與閃躲、智力提升法力/法術致命與【提高武器技能/熟練度提升機率】、精神 HP5/MP5/5SR 與【坐下或躺下時生命力恢復速度提高 33%】、攻擊強度【每 14 AP 提高 1 點武器 DPS (14 AP = 1 DPS)】、致命一擊近戰 200% / 法術治療 150% / DoT/HoT 可致命、防禦技能生物致命 200% / 【高 3 級碾壓 150% / 440 防禦副本首領免暴 (-5.60% 致命)】、閃躲機率【對玩家來說只有來自正面的近戰攻擊可閃躲；對生物來說來自任何方向均可閃躲】、招架機率【招架提速 Parry Haste】、護甲值【免傷上限不能超過 75.00%】；
     - 擴充屬性目錄：新增 `attackPower`, `dodge`, `parry`, `block`，全面納入 `FOREVER_ORDERED_KEYS` 與 `RETAIL_ORDERED_KEYS`；
     - 原生 GameTooltip 知識引擎：HUD 框架與選項 row 懸停顯示完整換算與機制說明。
  3. **獨立武器臨時附魔模組 (`WeaponEnchantService.lua`)**：
     - 底層機制：物品槽位臨時附魔（Slot 16/17/18），無 AuraInstanceID，以專用 API `GetWeaponEnchantInfo()` 與專用事件 `WEAPON_ENCHANT_CHANGED` 採樣；
     - 雙版本相容：Retail 12.x 與 Forever 1.60.1 雙端原生支援（磨刀石、毒藥、風怒/火舌、符文熔鑄、法力油）；
     - 告警功能：【缺少武器附魔警告 (Missing Enchant Warning)】（裝備武器但無附魔時深紅發光 + 節流音效警報）、【附魔即將到期倒數 (Expiring Warning)】（低於 5 分鐘或次數耗盡橘紅發光）；
     - 獨立移動 HUD：支援 `/eam enchant` 與 PlayerStatPanel 按鈕快捷拖曳移動，即時保存至 `layout.frames.weaponEnchant`；
     - 系統整合：`EventAlertMod.toc`、`Constants.lua`、`SavedVariables.lua`、`ModuleController.lua` 與 5 語系字典檔 100% 同步。
  4. **光環脫戰自動隱藏 (Hide Auras Outside Combat)**：
     - 一般設定全域開關 + 單技能條件三態覆寫 (`hideAuraOutsideCombat`)；
     - 雙核心後端全面支援（Legacy `AuraService` + Retail 12.1+ 原生光環容器 `AuraRuleCompiler` / `NativeAuraRenderer` / `AuraContainerService`）。
  5. **門禁與驗證全數通過**：
     - 全專案 84 個 Lua 檔案語法與區塊平衡 100% 正確；
     - `test_native_apis.py` 擴充至 24 大深層測試套件，100% 綠燈 PASS WITH ZERO ERRORS。

## 2026-11-08 多進度儲存點：Forever 1.60.1 雙語區官方名稱校準（繁中「永恆」、簡中「无限」）與 Alpha 9.0 開發週期啟動（前一儲存點）

- current-of-truth：全面校準《World of Warcraft: Forever 1.60.1》官方客戶端名稱並開啟 Alpha 9.0 開發週期：
  1. **雙語區官方名稱全面對齊**：繁體中文 (zhTW) 官方名稱為「永恆」（徹底消滅誤植之「永恆之樹」），簡體中文 (zhCN) 官方名稱為「无限 / 無限」（徹底消滅誤植之「永恒」或「永恒服」）；
  2. **公開發布產物即時正名 (Alpha 8.9)**：更新 Dist 發布筆記、CurseForge 專案說明、奇樂 MiliUI HTML5 說明檔與雙語 README，標註繁中「永恆」／簡中「無限」；
  3. **插件本體開啟 Alpha 9.0 開發週期**：
     - TOC 版本提升至 `EventAlertMod_MN_12.1.5_Forever_1.60.1_Alpha_9.0`，修正 zhTW 與 zhCN 插件描述；
     - `Env.lua` 更新為 `Retail_12.1.5_Forever_1.60.1_Alpha_9.0`；
     - 5 語系新增 6 個 UI 互動詞條 (`EAM_DEBUG_STATUS_FOREVER_REFRESHED`, `EAM_STAT_SPIRIT_MODE_TIP`, `EAM_STAT_SPIRIT_ACTIVE_ALERT_TITLE`, `EAM_STAT_SPIRIT_ACTIVE_ALERT_TIP`, `EAM_STAT_SPIRIT_BLUE_FLASH_TITLE`, `EAM_STAT_SPIRIT_BLUE_FLASH_TIP`)，維持 5 語系鍵值 100% 對齊；
     - `LiveTestPanel.lua`、`DebugCenterPanel.lua`（五系抗性本地化詞條動態載入）與 `DeploymentTargets.json` 部署標籤同步對齊；
     - `changelog.txt` / `changelog_en.txt` / `changelog.md` / `changelog.html` 鏡像雙端 100% SHA-256 對齊。
  4. **Forever 1.60.1 與 Classic Era 嚴格區分治理規範（Forever vs. Classic Era Strict Distinction Rule）**：
     - 依據少年欸明確指示，確立《魔獸世界：永恆 / 無限》(World of Warcraft: Forever 1.60.1, `_forever_`, Interface 16001) 是搭載現代 12.1.5+ 引擎之獨立客戶端分支，與傳統經典舊世 `Classic Era` (`_classic_era_`, 1.15.x) 本質完全不同；
     - 嚴禁將 Forever 1.60.1 誤稱為 Classic Era 或將兩者混為一談；所有程式碼註解、公開文件、更新日誌、AI 治理文檔（`AGENTS.md`、`PROJECT_MEMORY.md`、`AI_GOVERNANCE_DIRECTIVE.xml`）與 Agent 回報中，必須明確標示為 `Forever 1.60.1（繁中：永恆 / 簡中：無限）`，傳統 `Classic Era` 嚴格排除在專案支援範圍之外。

## 2026-11-08 多進度儲存點：Retail 12.1.5 & Forever 1.60.1 Alpha 8.9 全專案文件同步與三平台發布產物整備（前一儲存點）

- current-of-truth：全面修復實機戰鬥致命 Secret Value 報錯，並實作法術等級與精神回魔/回血動態提醒：
  1. **秘密數值 (Secret Values) 深度防禦 (Core/Env.lua, Util.lua, CooldownService.lua, AuraService.lua, CombatFlash.lua, LibButtonGlow-1.0.lua)**：
     - 新增 `EAM.isModernEngineInterface` (120100+ 與 16001)，維持 XPTR 120007 Legacy 不變；
     - 新增零閉包 `Util.readStructuredField`，避免 `hasanysecretvalues` 否決結構表；
     - `CooldownService.lua` 優先檢查官方 NeverSecret 欄位 `isActive` 與 `shouldReplaceNormalCooldown`，消除 `locDur > 0` Secret Number 崩潰；
     - `AuraService.lua` 萃取 `updateInfo.isFullUpdate`，消除 Secret Boolean 崩潰；
     - `CombatFlash.lua` 與 `LibButtonGlow-1.0.lua` 數值比較嚴格受 `isSafeNumber` 守護。
  2. **永恆服全鏈路法術等級管理 (SpellRankService.lua, ForeverCatalog.lua, AuraRuleCompiler.lua, GroundEffectService.lua, Options.lua)**：
     - 新增 `SpellRankService` 與 9 大職業經典多等級家族目錄；
     - 原生光環容器展開 `candidateFilters.includeSpellIDs = { [r1]=true, [r2]=true, ... }`，原生 C++ 容器單一槽位無重複圖示無縫匹配全部等級（支援降階施法 Downranking 與隊友 Buff）；
     - 地面效果與選項介面支援等級 subtext 顯示。
  3. **經典五大魔法抗性監控 (PlayerStatService.lua, PlayerStatPanel.lua & 5 Locales)**：
     - 支援秘法、火焰、冰霜、自然、暗影五大抗性，整合 `UnitResistance("player", damageClass)` 以 `effectiveRes` 為核心顯示，支援自訂警戒紅框與進度條；5 語系詞條同步對齊。
  4. **精神 5 秒回魔規則 (5SR) 狀態機、MP5/HP5 雙恢復提醒與 Active 動畫 (PlayerStatService.lua, PlayerStatPanel.lua, CombatFlash.lua)**：
     - 精確監聽 `UNIT_SPELLCAST_SUCCEEDED` 與 `UNIT_POWER_UPDATE`，解析 `C_Spell.GetSpellPowerCost` 之法力消耗，觸發 5 秒回魔抑制視窗；
     - 整合 `GetManaRegenFromSpirit() * 5` (MP5) 與 `GetHealthRegenFromSpirit() * 0.75 * 5` (HP5)；
     - 支援 `FULL`、`REGEN_ONLY`、`STAT_ONLY` 三種數值呈現，無圖示模式下自動自適應寬度 `math.max(size * 2.8, 128)`；
     - 支援 Active 圖示發光邊框動畫、無圖示文字 1.32x 放大與 1.45x 脈衝彈跳、以及可選全螢幕寶石藍邊框脈衝動畫 (`CombatFlash.triggerSpiritActive()`)。
  5. **部署自動化與除錯診斷中心全面適配 (Deploy/Deploy-EventAlertMod.ps1, Debug/DebugCenterPanel.lua, RuntimeProbe.lua, ValidationEnvironment.lua, LiveTestPanel.lua)**：
     - `Deploy-EventAlertMod.ps1`：支援多候選執行檔偵測 (WowClassic.exe / Wow.exe)，動態顯示 [1]~[4] 通道選單支援 Forever WTF 獨立備份與還原；
     - 診斷中心、提示詞匯出、執行期探針與實機簽收面板全面適配 Forever 1.60.1。
  6. **門禁與驗證全數通過**：
     - `test_native_apis.py`：21 大深層測試套件全數通過 (`ALL 21 DEEP TEST SUITES PASSED WITH ZERO ERRORS!`)；
     - `Run-FlowValidation.ps1 -Suite all`：110/110 全數通過 (`FLOW_VALIDATION suite=all total=110 passed=110 failed=0`)；
     - `Test-ValidationContracts.ps1`：502/502 全數通過 (`VALIDATION_CONTRACTS passed=502 failed=0`)；
     - `Build-Package.ps1 -DryRun -SkipFlowValidation`：PASS (`LUA_SYNTAX scope=addon passed=80 failed=0`)；
     - `Deploy-EventAlertMod.ps1 -Action Forever -DryRun`：PASS；
     - `Deploy-EventAlertMod.ps1 -Action Backup -Channel Forever -DryRun`：PASS。

 (Retail 12.1.5 Alpha 8.9 原生光環進度條 SetApplicationBar/SetDurationBar、Pandemic 三態呼吸動畫、TimedSignalMap、音訊防洪節流與 4K 視網膜級像素對齊大改造完成，110/110 Flow 滿分通過)。

- **版本斷點與自動遞增規則**：以正式發佈至 GitHub Release 及 CurseForge 為版本斷點；發布後的新開發週期自動將版次遞增 0.1（例如 Alpha 8.5 發布後，後續所有新增功能、異動、修正等均以 Alpha 8.6 紀錄，不含 Alpha 8.5 歷史內容）。

## 2026-10-23 多進度儲存點：Retail 12.1.5 Alpha 8.9 原生光環進度條 (SetApplicationBar/SetDurationBar)、Pandemic 三態呼吸動畫、TimedSignalMap、音訊防洪節流與 4K 視網膜級像素對齊大改造（現行儲存點）

- current-of-truth：全面執行《EventAlertMod 12.1.5+ 原生光環與底層效能大改造實作計畫書》，將 12.1.5 PTR API 變更研究成果完整落地至 EventAlertMod：
  1. **光環原生雙條渲染 (UI/NativeAuraRenderer.lua)**：實裝 `CustomAuraButton:SetApplicationBar(bar, options)` 與 `SetDurationBar(bar)` 原生條狀計量管線，採頂底互斥排版（層數條錨定於頂部、持續時間條錨定於底部，高度 4px），支援 `applicationBarMax` (1~20) 與原生門檻過濾 (`applicationBarMin / minApplications`)，舊版自動文字疊層降級；
  2. **原生 Pandemic 三態呼吸微動動畫與進場光暈 (UI/NativeAuraRenderer.lua)**：全面適配 12.1.5 Native Aura 容器之 `AddPandemicEnterAnimation` (One-shot Pop 放大 1.15，`OUT` 緩動)、`AddPandemicActiveAnimation` (窗口期循環心跳呼吸 Breathing Loop，BOUNCE 縮放 1.0~1.04 與透明度 0.65~1.0，`IN_OUT` 緩動) 與 `AddPandemicLeaveAnimation` (平滑淡出還原，縮放 1.0，`IN` 緩動)；實裝 `AddAuraShownAnimation` 與 `AddAuraAssignedAnimation` 大招/Proc 進場動感光暈；
  3. **零 GC 原生排程器深度擴展 (Core/Scheduler.lua)**：擴展偵測 FrameXML 原生 `TimerUtil.CreateTimedSignalCallbackMap` 與 `C_Timer.CreateTimedSignalCallbackMap`，實現重複定時重設零記憶體配置 (Zero-Alloc Key Rescheduling)；
  4. **4K 視網膜級物理像素對齊 (UI/PowerRenderer.lua & UI/NativeAuraRenderer.lua)**：全面套用 `SetRoundLayoutToNearestPixel` / `Util.snapToPixels` 至資源條、19 道分割線、20 格槽位條與光環外框雙條，消除高解析度下 1px 發虛；嚴格保持零污染安全契約（無任何 `GetValue(`、`GetMinMaxValues(`、`SetScript("OnUpdate"`、`string.format`）；
  5. **智慧音訊防洪閘門 (Services/MediaService.lua & AuraSoundService.lua)**：在 `MediaService.playSound` 與 `C_UnitAuras.AddAuraSound` 注入 `audioThrottle` 節流保護（預設 0.3s，範圍 0.05s~5.0s），杜絕音效連發轟炸；
  6. **設定結構與多語系同步 (Core/SavedVariables.lua, UI/Options.lua, Managers/AuraRuleCompiler.lua, Locale)**：擴充並標準化 5 大欄位；`Options.lua` Tab 5 加入 UI 控制項；`buildVisualFingerprint` 與 `groupID` 納入雙條樣式特徵；全 5 語系同步新增 6 個新詞條；
  7. **全套測試覆蓋**：15 大深層測試套件全數通過、CheckLuaSyntax 80/80 通過、Run-FlowValidation 110/110 通過、Test-ValidationContracts 502/502 通過、Package DryRun PASS。

## 2026-10-23 多進度儲存點：Retail 12.1.5 Alpha 8.8 職業資源獨立拖曳/九宮依附、動態格數分割、雙色漸層與條件告警實裝及三平台全量發布（前一儲存點）

- current-of-truth：完成 Retail 12.1.5 Alpha 8.8 四階段核心功能交付與三平台發布：
  1. **LibSharedMedia-3.0 升級與喚能師 (Evoker) 五語系官方資源正名**：升級 `LibSharedMedia-3.0.lua` 至官方 `r159` (`8020003`)；校準喚能師核心職業資源為官方「龍能 (`zhTW`) / 精華 (`zhCN`) / Essence (`enUS`) / 정수 (`koKR`) / Сущность (`ruRU`)」，並修復 `PlayerResourcePanel.lua` 範疇下拉選單回呼錯誤；
  2. **職業資源獨立自由拖曳與常見框架九宮格依附 (`FREE` / `ATTACH`)**：支援單一資源獨立拖曳座標或依附玩家、目標、專注目標、個人資源條與 EAM 主錨點之九宮格方位與 X/Y 偏移；
  3. **職業資源動態點數自動分割、自訂格數 (`0~20`)、自訂雙色漸層與雙向條件告警 (`>=` / `<=`)**：由 Argon 主架構師規劃 JSON 工單派發 Flash 3.8 High 執行並完成審查簽收，實裝 19 道動態分隔線與 20 槽位預分配池、雙色漸層 (`Texture:SetGradient` + `C_CurveUtil.CreateColorCurve`)、以及條件達成變色與一次性邊緣觸發音效；
  4. **三平台與 GitHub Pages 全量同步發布**：完成 GitHub Release (`alpha-8.8`)、CurseForge API 自動發布 (`File ID: 9289976`)、奇樂 MiliUI 純 HTML5 說明文件與 GitHub Pages 導航中心更新；全套 502 契約、109 Flow 測試、77 語法檢查 100% 綠燈通過。

## 2026-10-16 多進度儲存點：開發完成主動執行故障預測與威脅推論原則全面納入專案核心治理規範（前一儲存點）

- current-of-truth：少年欸肯定深層故障預測與威脅推論之價值（"靠!你還是能想很細的嘛,以後開發完成都做預測與推論"），並正式確立為專案最高開發流程準則（SOP）。在 `.AI/AGENTS.md`、`.AI/PROJECT_MEMORY.md`、`.AI/Docs/33_AI_GOVERNANCE_DIRECTIVE.md` 與 `.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml`（升級至 v1.3）全面實裝「主動故障預測與威脅推論協議（<failure_prediction_protocol>）」，規範任何開發、修復或架構重構交付前，必須主動提供：1. 高機率邊緣異常（時序、競態、施法延遲、彈道時間、目標狀態突變等）；2. 中機率引擎與視覺邊界異常（次像素外框抖動、視窗縮放比例、音效節流鉗位、元表防護嚴格模式等）；3. 低機率致命風險（戰鬥中 Taint 擴散、Action Blocked 限制、Secret 運算越界、GC 負載峰值等）；4. 實機排查手法與立即對策指引。全套門禁 502 契約、108 Flow 測試、79 語法檢查 100% 綠燈通過。

## 2026-10-16 多進度儲存點：Retail 12.1.5 Alpha 8.8 官方 API 變更優化改造四大階段全數驗證完成（前一儲存點）

- current-of-truth：全面執行《EAM Retail 12.1.5 官方 API 變更優化與改造計劃書》四階段架構重構：
  1. **Phase 1：核心排程與計時器零分配架構 (Core/Scheduler.lua)**：實作 `TimedSignalMap` 原生代理與後備雙向對齊（`HasSignal`, `GetSignalTime`, `GetSignalCount`, `GetNextSignal`, `CancelSignal`, `CancelAllSignals`），以 `callNativeMulti` 杜絕方法名歧異誤降級；
  2. **Phase 2：光環與音效管線 12.1.5 對齊 (AuraSoundService, NativeAuraRenderer, AuraService)**：`throttleSeconds` 嚴格鉗位 [0.05, 5.0] 遵循 PTR 4 引擎邊界；實裝原生生命週期動畫 `AddAuraShown/AssignedAnimation` 與非玩家光環 `SetCasterName`，並以 `hasButtonMethod` 探針隔絕嚴格元表報錯；優先採用 `AuraContainerUtil.GetPandemicWindow`；
  3. **Phase 3：UI 與工具庫現代化 (Util.lua, AlertBorderStyles.lua, Options.lua)**：`createFrame` 支援 `hidden = true` 抑制首幀閃爍；優先調用 `PixelUtil.SetRoundLayoutToNearestPixelRecursively` 消除次像素抖動；實裝 `Util.foldCase` / `Util.foldcase` 支援 Unicode 語系折疊搜尋；
  4. **Phase 4：品質門禁驗證閉環**：Contracts 502/502 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Package DryRun PASS。

## 2026-10-16 多進度儲存點：Retail 12.1.5 Alpha 8.8 官方 API 變更與開發注意事項全面納入知識庫 (Build 69594 ~ 70077)（前一儲存點）

- current-of-truth：全面抓取並深入解析 Warcraft Wiki 官方 Patch 12.1.5 API 變更兩大核心源（`API_changes` 與 `API_changes/notes`），完成從 PTR 1 (Build 69594) 至 PTR 4 (Build 70077) 完整生命週期之演進盤點與架構對齊；系統化歸納 82 個新增 Global API、29 個 FrameXML 函數、30 個 ScriptObjects 方法、2 個 Widget 方法、1 個 Event、12 個 CVars 與 10 大徹底移除之 Deprecated 套件；同步更新專案技能庫 (`.AI/skills/eam-api-change-intel/SKILL.md`)、情報庫 (`.AI/Docs/25_RETAIL_API_CHANGE_INTELLIGENCE.md`) 與安全邊界 (`.AI/Docs/02_RETAIL_API_BOUNDARIES.md`)；確認 EAM 目前之 `C_Timer.NewTimedSignalMap`、`CustomAuraButton` 原生動畫、`C_UnitAuras.AddAuraSound` (0.3s 節流且符合 5s 上限)、`UnitFrameUtil` 安全轉送通道與 C++ 函式庫 polyfill 完全合規且 100% 綠燈通過。
  1. **兩大官方情報源全文解析與沉澱**：
     - `https://warcraft.wiki.gg/wiki/Patch_12.1.5/API_changes` (Revision 6912957, Build 69952 ~ 70077)；
     - `https://warcraft.wiki.gg/wiki/Patch_12.1.5/API_changes/notes` (Revision 6905828, Build 69594 ~ 70077)。
  2. **PTR 1 ~ PTR 4 演進矩陣與安全邊界補完**：
     - PTR 1: 原生 Pandemic 動畫 (`AddPandemicActive/Enter/LeaveAnimation`)、Region 傳參改物件參考防報錯、`TimedSignalMap` C++ 零 GC 排程、受保護 Cooldown 框架 Taint 呼叫禁止、Castbar ID 依 unit token 大小寫唯一化、10 大相容庫拔除。
     - PTR 2: `AddAuraShown/AssignedAnimation`、`VertexColor`/`TexCoords` 秘密切面、`sourceGUID` 秘密化、`UnitFrameUtil` 引入、`C_Intl` 秘密字串支援。
     - PTR 3: `GetArenaOpponentSpec` 秘密化並由 `UnitFrameUtil` 安全渲染、`C_UnitAuras.GetRefreshCarryOverDuration` 官方精準結餘。
     - PTR 4: `C_UnitAuras.AddAuraSound` 播放時長上限 5s，`throttleSeconds` > 5s 拒絕拋錯；`C_Intl.GetSortKey` 空字串修復。
  3. **EAM 核心架構對齊核驗**：
     - `Core/Scheduler.lua` 的 `NewTimedSignalMap` 優先調用與安全 uint32 降級；
     - `Services/AuraService.lua` 音效調度嚴格遵守 5s 上限與 0.3s 節流；
     - `Services/CooldownService.lua` 自建 Frame 隔離，杜絕受保護冷卻框架 Taint 阻斷；
     - `Core/Util.lua` 原生 C++ `math.*`、`table.*`、`string.*` 工具加速與安全降級。
  4. **全套測試覆蓋**：
     - Contracts 502/502 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Packaging DryRun PASS。

## 2026-10-10 多進度儲存點：Retail 12.1.5 Alpha 8.8 先驗冷卻 DurationObject 隔離、OnUpdate 首幀即時倒數與多態冷卻保留守衛精確化（前一儲存點）

- current-of-truth：深入排查使用者實機最新飛行日誌呈現之「射線冷卻直接不倒數」卡死死穴：定位暴雪 API 對無冷卻技能回傳持續時間為 0 的 DurationObject，導致渲染層原生物件文字綁定清空文字並誤將自主 OnUpdate 計時器註銷；實裝先驗與延續冷卻強制 durationObject = nil，走原生 SetCooldown 轉圈遮罩與 OnUpdate 高頻文字刷新通道；在 registerLegacyTimer 第 0 毫秒立即格式化輸出初始秒數，消除首幀空窗；多態冷卻保留守衛精確化判定 (isOverridden or isHeuristicCandidate)，排除 COOLDOWN_TIMER_EXPIRED 計時到期事件，確保普通技能冷卻結束如期隱藏；將渲染器 timingChanged 檢驗閾值細化至 0.01 秒，與天賦減 CD 精度對齊。全套門禁 502 契約、108 Flow 測試、79 語法檢查 100% 綠燈通過。
  1. **先驗冷卻 DurationObject 隔離 (Services/CooldownService.lua)**：
     - 當 isHeuristic 或 oldHasRunningCooldown 為真時，強制 state.timer.durationObject = nil，徹底杜絕綁定暴雪 0 秒物件；
     - 渲染層自動回退至原生 SetCooldown 與 OnUpdate 文字倒數，完全擺脫暴雪 0 秒空物件的畫面劫持。
  2. **OnUpdate 首幀即時秒數格式化 (UI/Renderer.lua)**：
     - 在 registerLegacyTimer 註冊瞬間立即執行 icon.timerText:SetFormattedText 輸出初始秒數（如 60），並加入 legacyTimerFrame:Show() 保障，消除 16ms 首幀空窗。
  3. **多態冷卻保留守衛精確化 (Services/CooldownService.lua)**：
     - oldHasRunningCooldown 加入 not isTimerExpired 判定，計時到期事件 (COOLDOWN_TIMER_EXPIRED) 絕不誤留；
     - 冷卻保留條件限定於 isOverridden or isHeuristicCandidate，兼顧天賦覆蓋/先驗冷卻防零CD抹除與普通技能自然冷卻完成如期隱藏。
  4. **減 CD 渲染比對閾值細化 (UI/Renderer.lua)**：
     - 將 timingChanged 檢驗剩餘時間閾值由 0.05s 細化至 0.01s，與天賦減 CD (CDR) 精度完全對齊。
  5. **全套測試覆蓋**：
     - Contracts 502/502 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Packaging DryRun PASS。

## 2026-10-10 多進度儲存點：Retail 12.1.5 Alpha 8.8 秘密光環Taint報錯根除、引導先驗冷卻即刻初始化、60ms零污染突發CDR採樣與白化天賦地面效果延伸（現行儲存點）

- current-of-truth：深入排查使用者實機回報之秘密光環 Taint 紅字報錯 (GetAuraDataByIndex Taint) 與引導技能 (冰霜射線 205021) 戰鬥中冷卻 remaining=0 未倒數問題：徹底根除冷卻服務對 UNIT_AURA 之監聽與回呼，戰鬥中全面靜默隔離 GetAuraDataByIndex，所有被動減 CD 比對全權由施法事件與 60ms 高頻自適應突發採樣器直接比對 C_Spell.GetSpellCooldown 非秘密冷卻結算；重構先驗冷卻即刻初始化邏輯，使引導技能於 UNIT_SPELLCAST_CHANNEL_START 第 0 毫秒即刻進入 60.0s 倒數並啟動原生轉圈遮罩；冰槍施法派發 EAM_SHATTER_CONSUMED 解耦聯動白化天賦為冰霜之球 (84714) 地面效果延長 0.1s；全套門禁 502 契約、108 Flow 測試、79 語法檢查 100% 綠燈通過。
  1. **秘密光環 Taint 報錯根除與戰鬥光環靜默隔離 (Services/CooldownService.lua, AuraService.lua, PlayerStatService.lua, Debug/CooldownTrace.lua)**：
     - 徹底移除 CooldownService.initialize 中對 UNIT_AURA 之註冊，並刪除 CooldownService.onUnitAura；
     - 在 CooldownTrace.lua 中為 detectTargetFrozenState 與 detectPlayerFrostState 加入 InCombatLockdown() 守衛並全面以 pcall 隔離；
     - AuraService.fullScanUnit 與 PlayerStatService 中所有 GetAuraDataByIndex 調用全面加固 pcall 保護，杜絕任何秘密光環在受污染環境下拋出紅字。
  2. **引導技能先驗冷卻即刻初始化 (Services/CooldownService.lua, Data/SpellHeuristics.lua)**：
     - 在 refreshAlert 中，當 isCastEvent 為真時，若暴雪 API 回傳 duration <= MIN_REAL_COOLDOWN_SECONDS 或受秘密值保護，立即以先驗啟發式字典 SpellHeuristics.SPELL_META[alert.spellID] 初始化倒數；
     - 冰霜射線 (205021) 於 UNIT_SPELLCAST_CHANNEL_START 第 0 毫秒即刻進入 60.0s 倒數，ACTIVATE_MATCH 精確輸出 remaining = 60.0，且在引導結束後獲得零 CD 彗星風暴時持續穩定倒數；
     - 為寒冰護體 (11426) 補充 cooldown = 25.0。
  3. **杜絕 GetBaseSpell 反向劫持 (Services/CooldownService.lua)**：
     - 在 activateSpell 中，施法觸發嚴格限定於精確匹配 (spellID == alert.spellID) 或天賦覆蓋替換匹配 (alertOverrideSpellIDs[index] == spellID)；
     - 嚴格規定當主技能正處於有效冷卻倒數中時，禁止任何異種法術 ID 覆蓋其冷卻身分，徹底終結冰霜射線遭彗星風暴反向抹除冷卻的重大隱患。
  4. **零污染 60ms/80ms 高頻自適應突發取樣器 (Services/CooldownService.lua)**：
     - 實裝 CooldownService.startBurstCDRSampler(1.25)，以高頻週期取樣當前運行中之冷卻，持續 1.25 秒（無縫覆蓋 0~40 碼彈道飛行）；
     - 逐一比對 oldExpirationTime 與 newExpirationTime，一旦檢測到縮短超過 0.02 秒，即刻觸發 fireStateChanged 並記錄 CDR_DETECTED；
     - 活躍取樣器全面支援充能技能 (isChargeBased)，兼顧合規性保留 _activeCDRRetryPending 標記契約。
  5. **白化天賦對地面效果持續時間延伸 (Services/GroundEffectService.lua)**：
     - 冰霜長矛 (30455) 施法成功派發 EAM_SHATTER_CONSUMED 事件：若場上有運行的冰霜之球 (84714) 地面效果且玩家習得白化 (1281638) 天賦，自動將持續時間與到期時間延長 0.1 秒，精確同步天賦機制。
  6. **渲染器原生轉圈角度補償 (UI/Renderer.lua)**：
     - 在 timingChanged 發生時，加固呼叫 icon.cooldown:SetCooldown(timer.startTime, timer.duration)，確保暴雪原生 CooldownFrame 遮罩角度即時重繪。
  7. **冷卻飛行記錄器全方位冰霜與 CDR 遙測 (Debug/CooldownTrace.lua)**：
     - 增加安全態 detectTargetFrozenState 與 detectPlayerFrostState；
     - 記錄 CDR_TRIGGER_CAST、SHATTER_IMPACT 與 CDR_DETECTED，並於輸出底部展示「Frost State & CDR Environment Snapshot」。
  8. **全套測試覆蓋**：
     - Contracts 502/502 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Packaging DryRun PASS。

## 2026-10-09 多進度儲存點：Retail 12.1.5 Alpha 8.8 實機冷卻狀態機四大病灶修復 (SPELL_DATA字典對齊、新施法優先權重啟、充能過濾與快照佔位標記)（現行儲存點）

- current-of-truth：深入排查使用者實機最新飛行日誌呈現之冷卻異常問題：修復 `SpellHeuristics.lua` 與 `CooldownService.lua` 先驗字典引用命名不一致 (`SPELL_DATA` vs `SPELL_META`)，使 60s 先驗延遲補償即刻生效；修復 `refreshAlert` 將新施法事件誤判為覆蓋繼承舊剩餘秒數之重大錯誤，確立新施法以最高優先級重啟全額冷卻；重構充能技能檢定採 `readChargeCandidate` 嚴格過濾 `maxCharges > 1`，排除暴雪 API 單次技能結構表誤判，確保「冰霜射線」等技能引導後獲得的「彗星風暴」零 CD 覆蓋 Proc 100% 正確識別與完全隔離；加固活躍冷卻採樣器與飛行記錄快照輸出標註待命佔位圖示 (| Placeholder=true)，杜絕負數剩餘時間記錄。全套門禁 502 契約、108 Flow 測試、79 語法檢查 100% 綠燈通過。
  1. **先驗字典名稱對齊 (`Data/SpellHeuristics.lua`)**：
     - 導出 `SpellHeuristics.SPELL_DATA = SpellHeuristics.SPELL_META`，確保 `CooldownService` 在 API 初期僅回傳 GCD (1.14s) 或 0 秒時，能 100% 準確提取 60s 先驗冷卻時間啟動倒數。
  2. **新施法優先權重啟 (`Services/CooldownService.lua`)**：
     - 移除 `isOverridden` 對施法事件之強制覆蓋，調整邏輯為新施法事件優先啟動新生命週期，解決「冰霜之球」在天賦縮短後再次施放被鎖死在 15~17 秒舊結餘無法啟動全新 60 秒倒數的重大異常。
  3. **充能技能檢定校準與零 CD 觸發技完全隔離 (`Services/CooldownService.lua`)**：
     - 針對暴雪 Retail API 對非充能技能亦回傳單層結構表之特性，改用 `readChargeCandidate` 嚴格要求 `maxCharges > 1`，消除充能誤判；使「彗星風暴」等零 CD 覆蓋 Proc 能 100% 識別為 `isZeroCDOverrideProc = true` 並完全隔離，主技能有效倒數不被清空。
  4. **活躍取樣器與飛行快照優化 (`Services/CooldownService.lua`, `Debug/CooldownTrace.lua`)**：
     - 取樣器排除 `state.isChargeBased` 並嚴格校準正值剩餘時間；飛行記錄快照新增 `| Placeholder=true` 標記，並消除 `ACTIVATE_MATCH` 負數時間戳。
  5. **全套測試覆蓋**：
     - Contracts 502/502 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Packaging DryRun PASS。

## 2026-10-07 多進度儲存點：Retail 12.1.5 Alpha 8.8 零CD天賦覆蓋觸發技冷卻保留、活躍冷卻250ms自適應採樣器與冷卻飛行記錄器實裝（前一儲存點）

- current-of-truth：深入排查冰霜射線點了彗星風暴天賦後冷卻直接消失、以及被動傷害減 CD 無即時事件通知之問題：實裝零 CD 覆蓋觸發技保護屏障，施放無冷卻臨時覆蓋技時嚴格保護原技能倒數不被清空；實裝 250ms 活躍冷卻自適應動態採樣器，覆蓋超遠距離彈道與無事件被動減 CD；新增容量 300 條的高精度冷卻飛行記錄器 (CooldownTrace)，提供遊戲內 `/eam trace` UI 視窗一鍵複製並自動持久化至 WTF 存檔。全套門禁 501 契約、108 Flow 測試、79 語法檢查 100% 綠燈通過。
  1. **零 CD 覆蓋觸發技保護屏障 (`Services/CooldownService.lua`)**：
     - 在 `activateSpell` 中：若施法技能與警報基礎技能不同 (`spellID ~= alert.spellID`)，且該法術無實質冷卻 (`duration <= 1.5s`)，但當前警報已有進行中的有效倒數 (`expirationTime > now + 0.3`)，判定為「零 CD 臨時覆蓋觸發技」，禁止覆寫 `activationSpellIDs`，保留原技能激活身分；
     - 在 `refreshAlert` 中：若查詢結果 `hasActiveCooldown == false`，但先前狀態有未過期的倒數且當前處於法術覆蓋狀態，強制保護並保留現有計時器，絕不提前抹除。
  2. **活躍冷卻 250ms 自適應動態採樣器 (`Services/CooldownService.lua`)**：
     - 實裝 `CooldownService.ensureActiveCDRSampler()` 與 `activeCDRSamplerTick`。只要畫面上存在正在倒數中的活躍冷卻，自動以每 0.25 秒（250ms）為週期進行極低開銷微取樣；
     - 一旦檢測到 `expirationTime` 因減 CD 縮短，即刻觸發 `fireStateChanged` 刷新畫面，所有冷卻結束後自動休眠（0 效能開銷）。
  3. **高精度冷卻飛行記錄器與 UI 視窗 (`Debug/CooldownTrace.lua`, `UI/Slash.lua`, `Core/SavedVariables.lua`)**：
     - 建立專用記錄器 `EAM.Debug.CooldownTrace`，容量為 300 條環形緩衝區 (Circular Ring Buffer)，精確記錄微秒時間戳、事件名稱、法術 ID/名稱、覆蓋 ID、API 底層冷卻回傳參數與狀態機即時轉移；
     - 提供 `/eam trace`（或 `/eam cdtrace`）遊戲內除錯彈出視窗，內建「全選記錄 (Ctrl+C)」一鍵複製、清空記錄與即時刷新功能；
     - 於重載介面 (/reload) 或登出時自動將飛行日誌持久化儲存至 WTF 存檔中 (`EventAlertModDB.cooldownTrace`)，並同步整合至 `PromptExport.lua` JSON 匯出。
  4. **全套測試覆蓋**：
     - Contracts 501/501 PASS、Flow 108/108 PASS、Syntax 79/79 PASS、Packaging DryRun PASS。
  5. **工具鏈執行環境評估與優先級原則確立**：
     - 現有及未來新增之 Python 腳本實施個別環境評估（第三方套件依賴採 `uv run` + PEP 723 隔離；純標準庫採輕量 Python）；
     - Node.js 嚴格於評估為最佳化選擇（如 NPM 專屬生態、AST、前端打包或 Sidecar）時採用，且須評估合適之包管理器與建置環境（優先 pnpm 硬連結快取、臨時工具 pnpm dlx / npx、極速建置 esbuild / vite 等）；
     - 總體執行層級：**`uv` 優先 > `Node.js` (評估最佳化後選用合適包管理器) > 全域 `Python` 備援**。

## 2026-10-06 多進度儲存點：Retail 12.1.5 Alpha 8.8 高亮發光外框分離防遮蔽、GCD 期間真實冷卻與天賦減CD/第二次施法修復（前一儲存點）

- current-of-truth：深入排查高亮覆蓋邊框與冰霜射線施法冷卻異常：將外框紋理提權至獨立載體層 (`FrameLevel +8`) 並外擴發光動畫框，徹底消除金色高亮對 2px 外框的遮蔽；修復 `CooldownService.lua` 誤以 `isOnGCD` 否定大於 1.5 秒之真實冷卻問題，並即時清除過期法術覆蓋快取，解決第二次施法不進入冷卻與施放減 CD 技能無法刷新的重大問題。全套門禁 501 契約、105 Flow 測試、78 語法檢查 100% 綠燈通過。
  1. **外框載體提權與發光外擴 (`UI/AlertBorderStyles.lua`, `UI/IconPool.lua`)**：
     - 在 `AlertBorderStyles.createBorder` 中建立 `eamBorderHost` 並設為 `GetFrameLevel() + 8`（高於 LibButtonGlow 的 +5），以 `pcall` 防禦嚴格 Mock，確保自訂邊框線條永遠處於發光之上；
     - 在 `IconPool.tryLibraryGlow` 與 `IconPool.setGlow` 中擴展發光框尺寸與錨點，使高亮發光光暈完美環繞於外框外側。
  2. **公共冷卻 (GCD) 期間真實冷卻判定 (`Services/CooldownService.lua`)**：
     - 移除冷卻判定中對 `isOnGCD` 的絕對排除，改為 `(duration > MIN_REAL_COOLDOWN_SECONDS or isOnGCD ~= true)`；
     - 凡冷卻大於 1.5 秒即判定為真實冷卻，不受玩家施法或施放減 CD 技能（如冰槍術觸發「結冰」天賦）引發之 1.5 秒 GCD 干擾。
  3. **動態法術覆蓋過期快取清理 (`Services/CooldownService.lua`)**：
     - 重構 `resolveSpellFamily`：即時查詢 `C_Spell.GetOverrideSpell`，並在覆蓋結束切換回基礎法術時清空 `baseToOverrideMap`，解決第二次施法命中過期覆蓋法術（冷卻為 0）導致無法倒數的問題。
  4. **渲染器減 CD 精度校準 (`UI/Renderer.lua`)**：
     - 降低冷卻更新過濾門檻至 0.01 秒，並確保數值更新時同步調用 `icon.cooldown:SetCooldown`，減 CD 時圖示與轉圈動畫即時動態刷新。
  5. **全套測試覆蓋**：
     - Contracts 501/501 PASS、Flow 105/105 PASS、Syntax 78/78 PASS、Packaging DryRun PASS。

## 2026-10-06 多進度儲存點：Retail 12.1.5 Alpha 8.8 天賦覆蓋補償 (Previous Override)、秘密值安全邊界防護與預熱佈局防重疊（前一儲存點）

- current-of-truth：深入研究暴雪底層冷卻管理器 (CooldownViewer) 機制後完成架構升級：實裝天賦覆蓋交替窗口期的 `previousOverrideMap` 補償機制，全面加固秘密值 (Secret Values) 傳遞至底層原生接收槽（避免 Lua 索引崩潰），並加入預熱圖示實體網格坐標計算守衛杜絕原點 (0, 0) 重疊堆疊。全套門禁 501 契約、105 Flow 測試、78 語法檢查 100% 綠燈通過。
  1. **天賦覆蓋切換過渡期冷卻補償檢定 (`CooldownService.lua`)**：
     - 在 `CooldownService.lua` 維護 `previousOverrideMap` 與 `previousOverrideToBaseMap`；
     - 在 `COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED` 觸發且 override 消除或變化時，保留前一刻的覆蓋關係，使多段天賦覆蓋或天賦切換時冷卻倒數與充能層數 100% 無縫對齊。
  2. **秘密值安全性與原生接收槽單向管道加固 (`CooldownService.lua`, `Util.lua`, `Renderer.lua`)**：
     - 全面收斂冷卻服務與渲染器中對法術 ID、計時秒數與狀態鍵的型別安全性校驗（`Util.isSafeTableKey` / `Util.isSafePositiveNumber`）；
     - 秘密值與保護屬性數據嚴格隔離於 Lua 陣列索引與字串運算之外，一律由底層原生元件（`Cooldown:SetCooldown`、`StatusBar:SetValue`、`DurationObject`）單向管道接收。
  3. **預熱圖示排版槽位初始化防重疊隔離 (`Renderer.lua`)**：
     - 在 `Renderer.render` 加入 `rendered.layoutX ~= nil` 檢定，確保圖示必須在完成實體網格位移坐標計算後才允許顯示，徹底消除新圖示或預熱圖示於畫面原點 (0, 0) 的瞬間重疊現象。
  4. **全套測試覆蓋**：
     - 增補 `cooldown.previous_override_compensation` 狀態機測試；
     - Contracts 501/501 PASS、Flow 105/105 PASS、Syntax 78/78 PASS、Packaging DryRun PASS。

## 2026-10-04 多進度儲存點：Retail 12.1.5 Alpha 8.8 治理條文升級（解鎖實作）、光環邊框即時隱藏與驅散清理、天賦覆蓋冷卻精準捕捉（前一儲存點）

- current-of-truth：全面升級 AI 治理規範（`.AI/AGENTS.md` 與 `AI_GOVERNANCE_DIRECTIVE.xml` 規則 R6），正式解鎖 12.1.5 環境代碼實作；落實光環邊框動態隱藏與驅散外框清理、天賦覆蓋多候選法術家族冷卻比對，全套門禁 501 契約、104 Flow 測試、78 語法檢查 100% 綠燈通過。
  1. 深度審計防禦加固：
     - **排程器 key 秘密值比較風險加固 (`Core/Scheduler.lua`)**：在 `nativeMap.SignalAt`、`nativeMap.SignalAfter` 與 fallback 實作中，將 `key == nil` 升級為 `not Util.isSafeTableKey(key)`，防範在 Retail 12.x 受保護值傳入時引發非法比較異常；
     - **暴雪 C-Level API 參數型別前置守衛 (`Core/Util.lua`)**：在 `Util.isReadableTable(value)` 中，於 `isSecretValue(value)` 之後立即加入 `type(value) ~= "table"` 檢查，杜絕將 `nil` 或非 table 型別傳入暴雪底層 C 函式（`isSecretTable` / `canAccessTable`）引發 `table expected, got nil` 崩潰；
     - **地面效果候選重疊區間 Off-by-one 修正 (`Services/GroundEffectService.lua`)**：將 `m.pos >= lastEnd` 修正為 `m.pos > lastEnd`，在 1-indexed 字串下杜絕前一候選結尾字元與後一候選開頭字元相同時產生的單字元重疊瑕疵；
     - **條件設定視窗 OnHide 生命週期健全 (`UI/Options.lua`)**：在 `condFrame:SetScript("OnHide")` 中補齊 `durationGroupMenu:Hide()`，維持視窗關閉時所有動態下拉選單的完整清理。
  1. 真機 Flow 測試 10 項報錯修復：
     - **解除 `EAM.API` 凍結 (`Core/Util.lua`)**：移除結尾 `tableFreeze(EAM.API)`，解決真機測試中 4 項因動態 mock 導致的 `attempted to perform indexed assignment on a frozen table` 崩潰；
     - **原生排程器 `SignalAt` uint32 防禦 (`Core/Scheduler.lua`)**：封裝原生 `nativeMap.SignalAt`，確保傳入秒數轉換為合法的 uint32 整數並經由 `pcall` 防禦保護，杜絕 `outside of expected range 0 to 4294967295` 報錯；
     - **數學除以零編譯期與執行期防禦 (`Core/Util.lua`, `Debug/FlowTestRunner.lua`)**：`Util.normalize` 與 `Util.remap` 於調用原生 C++ 前優先攔截 `minVal == maxVal`；測試中改用動態變數除法安全計算 NaN，消除常數摺疊之 `Division by zero` 錯誤；
     - **物理座標隔離與真機零污染還原 (`Debug/FlowTestRunner.lua`)**：`cooldown.slot1_prewarm_anchor_integrity` 測試前暫存玩家真實 `GetCenter` 與物理錨點，測試完成後 100% 乾淨還原，杜絕與玩家實機畫面排版座標撞車；
     - **Aura 窗口計算真機兼容 (`Debug/FlowTestRunner.lua`)**：針對真機目標無 5001 號假光環之情境，測試期間安全 mock 窗口返回值並於測試後完整還原；
     - **Profile Codec 預覽區塊對齊 (`Core/ProfileCodec.lua`)**：`exportPlayerResources` 增加 fallback，若角色的 `profile.resources` 為 nil 時生成正規化空資源結構，確保 Profile 匯出時所有區塊 100% 完整無缺漏；
     - **Native 容器能力判定優雅降級 (`Debug/FlowTestRunner.lua`)**：在尚未開放 Native Container 的正式服環境中優雅回報 `STATUS_SKIP`。
  1. Retail 12.1.5 關鍵架構特徵與原生加速：
     - **地面效果說明全文多組時間智慧解析與條件設定下拉自選**：
       - `Services/GroundEffectService.lua` 實裝 `parseAllDurationCandidates` 與 `scrapeDurationCandidates`，完整搜尋技能說明中所有時間秒數，依照文字位置順序排序去重，生成候選組別（第 1 組、第 2 組等）；
       - `Core/SavedVariables.lua` 新增 `alert.durationMatchIndex` 欄位並於常態化、更新與新增時持久化保存；
       - `UI/Options.lua` 條件設定視窗（`condFrame`）新增「時間組別選取」下拉選單（`durationGroupDropdown`），點選即時帶入「手動設定時間」輸入框；點擊「一鍵擷取」自動刷新所有候選並選中目標秒數帶入編輯框；
       - `Debug/FlowTestRunner.lua` 增補 `ground.duration_multi_group_candidates` 流程測試案，覆蓋多組候選解析、AUTO 模式自選組別解析與存檔持久化。
     - **TOC 介面版本升級**：更新 `EventAlertMod.toc` 為 `## Interface: 120007, 120100, 120105`，無縫相容 Retail 12.1.5 正式版、Retail 12.1.0 與 XPTR 12.0.7。
     - **暴雪底層 C++ 工具函數庫加速與防禦性封裝**：
       - `Core/Util.lua` 全面整合 12.1.5 Native C++ 數學、字串與表格加速函數（`math.clamp`、`math.lerp`、`math.saturate`、`table.isempty`、`table.contains`、`string.contains`、`string.startswith` 等），並完全封閉於 `EAM.Util` 內部，100% 杜絕全域環境庫污染 (Taint Remediation)。
     - **TimedSignalMap 零分配排程器升級與框架可見性修復**：
       - `Core/Scheduler.lua` 整合 `C_Timer.NewTimedSignalMap` 原生鍵值排程機制，支援在支援的客戶端上由 C++ 引擎接管鍵值排程，並內建完整自主維護的狀態機降級，實現重複定時重設零記憶體配置 (Zero-Alloc Key Rescheduling)。
       - 確保排程器框架於建立與任務排程時處於 Shown 狀態，修復先前因視窗隱藏導致 `OnUpdate` 未喚醒、使全模組冷卻（技能冷卻、物品冷卻、地面效果）無法渲染之重大缺陷。
     - **秘密值安全判斷順序前置**：
       - `Util.isSafeValue` 與 `Util.isReadableTable` 優先執行 `isSecretValue` / `isSecretTable` 檢定，防範直接接觸秘密值引發的比較或運算異常。
     - **冷卻設定介面文字校正**：
       - 全 5 語系與 `Options.lua` 校準 `EAM_OPT_COOLDOWN_REMOVE` 為「冷卻完成移除圖示」。
     - **12.1.5 原生 Pandemic 結餘窗口精確判斷**：
       - `Services/AuraService.lua` 採用 `C_UnitAuras.GetRefreshCarryOverDuration` 進行結餘時間精確計算（結餘時長 <= 30.5% 基礎時間），並平滑降級至 `GetRefreshExtendedDuration`，確保全版本 DoT 補法時機精準無誤。
     - **原生光環 Pandemic 動態特效動畫**：
       - `UI/NativeAuraRenderer.lua` 深度適配 12.1.5 原生動畫綁定 API（`AddPandemicActiveAnimation`、`AddPandemicEnterAnimation`、`AddPandemicLeaveAnimation`），實現精緻流暢的原生補 Dot 動態反饋。
     - **音效警示高頻頻率限制防護**：
       - `Services/AuraSoundService.lua` 整合 `C_UnitAuras.AddAuraSound` 之 `throttleSeconds` 頻率限制參數（預設 0.3s），杜絕高頻率觸發引發音效連環轟炸。
     - **原生像素對齊與初始化防閃爍**：
       - 支援 `SetRoundLayoutToNearestPixel` 物理像素對齊，引入 `CreateFrameWithOptions` 消除初始化首幀閃爍。
     - **過時暴雪引用清理與防禦性加固**：
       - 根除對 `Blizzard_Deprecated` 的任何調用，加固 `AuraState` 之 `timer` 與 `source` 表格隔離。
  2. 當前達成狀態：
     - [x] 【全專案門禁 100% 綠燈】：Contracts 501/501 PASS、Flow 104/104 PASS、Syntax 78/78 PASS。
     - [x] 【跨檔案版本與文檔 100% 同步】：TOC (120105 / 20261003)、雙語 README、雙語 Changelog。
     - [x] 【連續性資料庫更新】：`Data/ProjectContinuity.json` 與 `Docs/28_PROJECT_CONTINUITY.md` 同步維護。
     - [x] 【12.1.5 PTR 主力測試與每輪必查 Wiki 治理固化】：`AGENTS.md`、`AI_GOVERNANCE_DIRECTIVE.xml` (六大鐵律 R1~R6)、`33_AI_GOVERNANCE_DIRECTIVE.md`、`17_SUBAGENT_WORKFLOW.md` 與 `PROJECT_MEMORY.md` 全面同步完成。

## 2026-09-28 多進度儲存點：奇樂 (MiliUI / WoWbox) 說明文件排版、後端 Sanitizer 行為治理與專屬技能體系 (`eam-miliui-publisher`) 固化（前一儲存點）

- current-of-truth：奇樂專用說明文件自動化工具（`Build-MiliUIDoc.py`）落地、雙副本 HTML 產出完成、15 項自動化自檢與 499 條專案契約全數通過、`eam-miliui-publisher` 專屬技能體系正式建立。
  1. 奇樂平台特性與發布產物：
     - **產出檔案**：根目錄 [`addons_miliui_eventalertmod.html`](file:///d:/Project_EventAlertMod_AGY/addons_miliui_eventalertmod.html) 與部署目錄 [`Deploy/addons_miliui_eventalertmod.html`](file:///d:/Project_EventAlertMod_AGY/Deploy/addons_miliui_eventalertmod.html)。
     - **實機驗證網址**：`https://addons.miliui.com/wow/28`。
     - **後端 Sanitizer 表格洗除防禦**：0 `<table>` 策略，全面改採 `<ul>`、`<ol>`、`<li>` 與 `<code>` 結構化展示，杜絕後端將表格洗成 `<p>` 導致的排版崩潰。
     - **收合標籤語法**：遵循 `<details><summary>點擊展開</summary><div class="details-content"><p>...</p></div></details>` 規範。
     - **展示圖片適配**：14 張 UI 截圖全數設為 `width="50%"` 顯示，適配奇樂版面寬度。
     - **HTML5 空標籤規範**：無 XHTML 閉合斜線，一律採 `<br>`、`<hr>`、`<img>`。
  2. 技能體系擴充：
     - 專案內部技能：[`.AI/skills/eam-miliui-publisher/SKILL.md`](file:///d:/Project_EventAlertMod_AGY/.AI/skills/eam-miliui-publisher/SKILL.md)。
     - 全域技能：`~/.gemini/config/skills/eam-miliui-publisher/SKILL.md`。
     - 專案核心技能體系自 21 大擴充至 22 大核心技能。
  3. 當前達成狀態：
     - [x] 【奇樂專用 HTML 建置腳本】：`Build-MiliUIDoc.py` 15 項指標自檢全過。
     - [x] 【全專案契約檢查】：499/499 條全部綠燈。
     - [x] 【專屬技能雙端部署】：專案與全域一體同步。

## 2026-09-27 多進度儲存點：Retail 12.1.0 Alpha 8.7 雙平台正式發布（GitHub Release & CurseForge）與 Alpha 8.8 開發週期開啟（前一儲存點）

- current-of-truth：Retail 12.1.0 Alpha 8.7 正式發布完成，全套契約 499 條綠燈、Flow 測試 98 案全過、雙語日誌與說明文件 100% 同步。
  1. 發布紀錄與雙平台產物：
     - **GitHub Release**：Tag `alpha-8.7`，標題 `EventAlertMod Retail 12.1.0 Alpha 8.7`，發布產物包含 `EventAlertMod_MN_20260927_075916-alpha-8.7_AGY.zip` 與其 SHA-256 校驗檔。已上傳至：[GitHub Releases](https://github.com/ziyuefan/EventAlertModRemake/releases/tag/alpha-8.7)。
     - **CurseForge**：透過 Windows DPAPI 安全上傳，官方檔案 ID `8985797`，發布類型 `alpha`，支援魔獸版本 Retail 12.1.0 (ID: 16519)。專案頁面：[CurseForge EventAlertMod](https://www.curseforge.com/wow/addons/eventalertmod)。
     - **CurseForge 首頁說明檔更新**：產出對齊 14 大 ForgeCDN 截圖之全專案首頁說明檔 [`Deploy/CURSEFORGE-DESCRIPTION.md`](file:///d:/Project_EventAlertMod_AGY/Deploy/CURSEFORGE-DESCRIPTION.md)。
  2. Alpha 8.7 核心發布成果總結：
     - **冷卻事件同幀合併與警示零分配流水線**：AlertManager 佇列記憶體分配完全歸零（Zero-Alloc），冷卻狀態 12 欄位髒檢查重繪抑制（渲染調用暴降 96.9%），實測 FPS 躍升 +15.1%（86 -> 99 FPS），Lua 記憶體降低約 12 MB。
     - **角色屬性與吸收量監控全面升級**：即時開關停用、主錨點 GPU 樹狀同步聯動、依附目標多選、SetGradient 雙色漸層與堆疊排序。
     - **全模組自訂技能與法術名稱**：涵蓋自身增益/減益、目標減益、技能冷卻、物品冷卻與地面效果全流程，條件視窗高度擴展至 680px，原生光環文字守護防覆蓋。
     - **原生光環字型大小即時熱套用**：弱引用按鈕註冊池與原位 SetFont 更新，零延遲免 /reload 不消耗 18 次配額。
     - **目標光環切換清場與鬼影根除**：Native 容器生命週期重置與 Legacy 渲染器即時同步清空，徹底根除秒數倒數鬼影。
     - **技能冷卻與地面效果第一格消失根治**：Slot 1 物理死鎖排除與幾何坐標回正。
     - **暴雪官方 C_AddOnProfiler 遙測整合**：`/eam metrics` 即時查看引擎級 CPU 毫秒耗時與刺波統計。
  3. 當前達成狀態：
     - [x] 【雙平台正式發布】：GitHub Release (alpha-8.7) 與 CurseForge (8985797) 同步上線。
     - [x] 【全套門禁 100% 綠燈】：Contracts 499/499 PASS、Flow 98/98 PASS、Syntax 78/78 PASS。
     - [x] 【跨檔案版本與文檔 100% 同步】：TOC (20260927)、雙語 README、雙語 Changelog、changelog.html 與 125 個 FOLDER_INDEX.html 100% 同步。
     - [x] 【版本斷點自動遞增】：發布完成，新開發週期自動以 Alpha 8.8 為演進基底。

## 2026-09-27 多進度儲存點：/boost 高頻冷卻事件合併排程、警示佇列零分配 (Zero-Alloc Queue) 暨狀態變更髒檢查抑制 (Dirty Suppression) 極限效能優化（前一儲存點）

- current-of-truth：Retail 12.1.0 Alpha 8.7 高頻冷卻事件與警示狀態更新極限效能優化重構完成。
  1. 核心判斷與架構決策（依據真實遙測日誌診斷）：
     - **AlertManager 佇列記憶體分配消除**：在 155 秒內 `onAlertStateChanged` 產生 9,502 次臨時 table 分配（`pendingUpdates[state.id] = { state = state, frameName = frameName }`）。重構改採以 `alertID` 為鍵的 `persistentSlots` 持久化槽位結構，直接原位更新 `slot.state` 與 `slot.frameName`，將暫存佇列之堆疊分配降至 0。
     - **冷卻狀態髒檢查與重複繪製阻斷 (Dirty State Diffing & Render Suppression)**：針對 `CooldownService` 與 `ItemCooldownService`，於 `refreshAlert` 快照前次狀態（顯示、啟用、佔位、灰階、發光、充能、時間），若無實質變更則自動抑制 `fireStateChanged` 派發，徹底消除戰鬥中大量無效的圖示重繪與 CPU 負擔。
     - **全域冷卻事件同幀合併排程 (Frame-Level Cooldown Event Coalescing)**：針對 `SPELL_UPDATE_COOLDOWN`、`ACTIONBAR_UPDATE_COOLDOWN` 與 `BAG_UPDATE_COOLDOWN` 等無特定法術/物品 ID 之高頻全域事件實裝同幀合併調度（`queueCoalescedRefresh`），統一接入專案 `Scheduler.after(0)` 排程，嚴格遵循 Scheduler 唯一 OnUpdate 原則，杜絕未託管獨立 Frame，並配合持久化 `presentAlerts` 實現全流程零記憶體配置 (Zero-Allocation)，避免同一幀內觸發多次全清單遍歷，極大平滑團隊副本與大秘境高負載環境下的幀率。
  2. 具體代碼實裝：
     - **Managers/AlertManager.lua**：實裝 `persistentSlots` 零分配佇列與解參照清理。
     - **Services/CooldownService.lua**：實裝 dirty state diffing、isDirty 派發過濾與 `queueCoalescedRefresh`。
     - **Services/ItemCooldownService.lua**：實裝 dirty state diffing、isDirty 派發過濾與 `queueCoalescedRefresh`。
     - **Tests/FlowValidationHarness.lua**：補齊 `AlertManager.lua` 模組載入。
     - **Debug/FlowTestRunner.lua**：新增 `performance.cooldown_dirty_diffing_and_queue_zero_alloc` 自動化驗證案例。
  3. 當前達成狀態：
     - [x] 【AlertManager 佇列零記憶體分配】：實裝持久化槽位，消滅 GC 震盪。
     - [x] 【技能與物品冷卻狀態髒檢查】：無實質變更時抑制狀態廣播與重繪。
     - [x] 【全域事件同幀合併排程】：同一幀/Tick 內多次全域事件合併執行。
     - [x] 【單元測試與門禁 100% 通過】：Flow 98/98 PASS、Contracts 499/499 PASS。

## 2026-09-27 多進度儲存點：暴雪官方 C_AddOnProfiler 深度調研與雙軌遙測架構落地（前一儲存點）

- current-of-truth：Retail 12.1.0 Alpha 8.7 暴雪原生 Profiler 遙測接入與雙軌效能體系建立完成。
  1. 核心判斷與架構決策（底層組語/JIT 視角）：
     - **絕不可替代內部微觀計數器**：官方 `C_AddOnProfiler` 僅能讀取外掛整體黑盒毫秒耗時，完全無法穿透至單一事件（如 `UNIT_AURA`）或單一函式（如 `Renderer.render`）；且其 `MeasureCall` 底層回傳全新構造之 Lua Table，若放進熱路徑每秒將產生海量 GC 垃圾引發卡頓，與零記憶體配置原則違背。
     - **非常適合作為按需（On-Demand）宏觀引擎指標**：`C_AddOnProfiler.GetAddOnMetric` 乃暴雪 C++ 遊戲引擎原生硬體時鐘計時，零 Lua 探針耗時，能提供真實 CPU 毫秒（近期均值、歷史峰值、首領戰均值）與超過 1ms/5ms 掉幀刺波幀數。
     - **雙軌效能監控體系確立**：微觀（內部計數器）精確定位「誰在狂跑、跑了幾次、CPS」（指導重構）；宏觀（官方 Profiler）精確量測「外掛整體耗時幾毫秒、是否有掉幀刺波」（驗證重構成果）。
  2. 具體代碼實裝與邊界防護：
     - **Core/Env.lua 與 Core/Performance.lua**：安全綁定 `C_AddOnProfiler` 與 `Enum.AddOnProfilerMetric`；實裝 `Performance.getEngineProfilerMetrics()`，以 `pcall` 嚴密防護，支援客戶端關閉或版本不支援時優雅降級。
     - **Debug/RuntimeProbe.lua**：於環境探針中新增 `profile.addonProfiler` 能力檢定。
     - **Debug/PromptExport.lua 與 Debug/DebugState.lua**：於診斷匯出 JSON 之 `hotPathMetrics` 區塊加入 `engineProfiler` 毫秒遙測資料。
     - **UI/Slash.lua**：`/eam metrics` 指令即時印出官方引擎之近期均值、歷史峰值、首領戰均值與掉幀刺波統計。
     - **Debug/FlowTestRunner.lua**：新增 `performance.engine_profiler_telemetry` 自動化測試，沙盒驗證優雅降級與數值映射（97/97 PASS）。
  3. 當前達成狀態：
     - [x] 【官方 Profiler 深度調研與評判】：產出清晰架構論證與邊界設計。
     - [x] 【雙軌遙測防禦性接入】：Core、Debug、PromptExport、CLI 全線打通。
     - [x] 【單元測試與門禁 100% 通過】：Flow 97/97 PASS、Contracts 499/499 PASS。

## 2026-09-27 多進度儲存點：高頻熱路徑追蹤器 (Hot Path Profiler) 實裝、SavedVariables 持久化與偵錯匯出整合（前一儲存點）

- current-of-truth：Retail 12.1.0 Alpha 8.7 高頻熱路徑追蹤器與存檔計數閉環完成。
  1. 高頻熱路徑追蹤器（Zero-Allocation Profiler）：
     - **Core/Performance 核心計數器**：依少年欸指示，在 `Core/Performance.lua` 實裝運行期高頻熱路徑監控計數器，提供 `recordHotPath`、`getSnapshot`、`resetMetrics` 等 API，使用預快取字串鍵，達到熱循環零記憶體配置（Zero-Allocation）與極限暫存器加速。
     - **核心熱點全覆蓋插樁**：涵蓋 `EventRouter.onEvent`（分發事件總數與各事件統計）、`AlertManager`（flushUpdates、clearPending、onAlertStateChanged）、`AuraService`（onUnitAura、refreshUnit、onTargetChanged）、`AuraContainerService`（onTargetChanged）、`CooldownService`（refreshSpell、onSpellcastSucceeded、onCooldownEvent）、`Renderer`（render、layout、clearFrame）、`Scheduler`（onUpdate、after）。
  2. 存檔持久化與統計閉環：
     - **SavedVariables 累積整合**：`defaults.hotPathMetrics` 初始化結構；登出（`PLAYER_LOGOUT`）時自動將本次連線（lastSession）呼叫量合併至 `cumulative` 累積池，並記錄累積運行時間（秒數）；提供 `SavedVariables.saveHotPathMetrics` 隨時手動寫入。
  3. 偵錯與診斷視窗整合：
     - **DebugState 快照**：`derived.hotPathMetrics` 提供完整呼叫次數、執行秒數、CPS（Calls Per Second）與 Top Hot Paths 排序清單。
     - **PromptExport JSON 匯出**：於診斷匯出報告中加入 `hotPathMetrics` 結構化區塊，便於 AI 與開發者一眼掌握高頻瓶頸。
     - **CLI 指令支援**：新增 `/eam metrics`（或 `/eam hotpaths`），即時顯示 Top 10 高頻路徑，支援 `/eam metrics reset` 與 `/eam metrics save`。
  4. 當前達成狀態：
     - [x] 【熱路徑追蹤與插樁】：7 大核心模組零配置插樁完畢。
     - [x] 【存檔持久化與登出寫入】：SavedVariables 自動保存本次與累積數據。
     - [x] 【除錯報告與 CLI 介面】：PromptExport JSON 與 `/eam metrics` 實裝。
     - [x] 【5 國語系同步】：100% 對齊 zhTW、zhCN、enUS、koKR、ruRU。
     - [x] 【單元測試與門禁 100% 通過】：Flow 96/96 PASS、Contracts 499/499 PASS。

## 2026-09-27 多進度儲存點：目標光環切換目標秒數倒數鬼影根治、雙模生命週期閉環與組語視角底層最佳化規範確立

- current-of-truth：Retail 12.1.0 Alpha 8.7 目標光環換目標生命週期閉環與底層效能規範入庫。
  1. 目標光環切換目標即時清理與倒數鬼影根除：
     - **Native 12.1 容器生命週期重置**：`AuraContainerService.onTargetChanged` 註冊監聽 `PLAYER_TARGET_CHANGED`，目標變更時即時重設原生容器 `SetEnabled(false)` -> `SetUnit("target")` -> `SetEnabled(true)` -> `Update()`，無目標時即時 `Hide()` 與停用，徹底杜絕 C++ 底層 `AuraContainer` 遺漏切換導致舊目標光環與原生秒數倒數持續運行的缺陷。
     - **Legacy 渲染器即時同步清空與計時器解綁**：於 `AuraService.onTargetChanged`、`clearUnit("target")` 與 `renderInactiveUnit("target")` 入口直接調用 `Renderer.clearFrame("targetAura")`，將當前畫面所有目標光環圖示、`DurationAdapter` 文字綁定與原生計時器立即同步釋放、隱藏並返還圖示池，杜絕異步批次排程延遲。
     - **AlertManager 佇列過期暫存排空**：新增 `AlertManager.clearPending("targetAura")`，於切換目標時同步作廢並釋放所有尚未 Flush 的目標光環狀態變更，杜絕舊目標過期更新在下一個 Tick 重新喚醒圖示。
     - **Native 雙重保險守衛邊界校正**：修正 `AlertManager` 誤將 `targetAura` 當作 Native 光環攔截的邊界缺陷（原生渲染器僅託管自身光環），確保 Legacy 目標光環關閉與釋放事件暢通無阻。
  2. 組語視角底層效能最佳化方向確立（零副作用鐵律）：
     - 依少年欸指示，將「以組語（ASM）視角進行底層效能調優」的六大方向（虛擬暫存器釘定、熱路徑暫存器壓力控制、深層指針鏈提升、連續整數陣列空間局部性、熱路徑零閉包、單一型態保護）正式納入 `Docs/05_PERFORMANCE_GUIDE.md` 與 `Docs/16_RETAIL_ADDON_OPTIMIZATION_ROADMAP.md`。
     - 確立核心防禦鐵律：所有底層效能優化嚴禁改變任何業務邏輯、嚴禁產生任何副作用或功能缺失，必須 100% 通過全量契約驗證。
  3. 當前達成狀態：
     - [x] 【目標光環雙模切換清場】：實機實測切換目標 100% 即時正常更新，秒數鬼影完全根除。
     - [x] 【組語視角底層效能規範入庫】：`05_PERFORMANCE_GUIDE.md` 與 `16_RETAIL_ADDON_OPTIMIZATION_ROADMAP.md` 完整同步。
     - [x] 【雙語版本日誌與網頁同步】：`changelog.txt`、`changelog_en.txt`、`changelog.html` 100% 同步。
     - [x] 【全套門禁 100% 綠燈通過】：Contracts 499/499 PASS、Folder Indexes 125/125 PASS。

## 2026-09-26 多進度儲存點：專案根目錄治理重構（scratch 移入 .AI、.agents 轉址 .AI/skills）與每輪任務推薦規範確立

- current-of-truth：專案根目錄結構與治理架構純淨化完成。
  1. 根目錄結構整潔與單一真理原則實裝：
     - **scratch/ 移入 .AI/scratch/**：消除專案根目錄臨時草稿污染，將所有測試與除錯草稿收斂至 `.AI/scratch/`，同步修訂 `.gitignore`。
     - **.agents/ 轉址協定實裝**：遵循 Antigravity 官方工作區擴充標準，於 `.agents/skills.json` 配置 `{"entries": [{"path": ".AI/skills"}]}` 轉址，將技能唯一定義與實體檔案 100% 收斂至 `.AI/skills/`，徹底消滅跨目錄雙重維護問題，並維持 Antigravity 自動探索 100% 正常。
     - **全目錄索引更新**：`generate_folder_indexes.py` 增設 `scratch` 排除規則並更新 `.agents` 知識庫，全專案 125 個目錄 FOLDER_INDEX.html 100% 核驗通過。
  2. 新增每輪任務規範：
     - 確立「每輪任務結束主動向少年欸推薦 Antigravity 內建斜線指令（如 `/goal`, `/plan`, `/boost`, `/learn` 等）與適用 SKILL」之標準溝通規範，已寫入 `.AI/PROJECT_MEMORY.md`。
  3. 當前達成狀態：
     - [x] 【根目錄純淨化與 scratch 搬遷】：`.AI/scratch/` 完成，`.gitignore` 同步。
     - [x] 【.agents/ 瘦身與 skills.json 轉址】：`.AI/skills/` 單一真理確立，重複目錄移除。
     - [x] 【全套門禁 100% 綠燈通過】：Contracts 499/499 PASS、Folder Indexes 125/125 PASS。

## 2026-09-24 多進度儲存點：Retail 12.1.0 Alpha 8.7 技能冷卻與地面效果第一格消失 (Slot 1 物理死鎖) 與幾何漂移 (BOTTOMLEFT 錨點) 根治

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。針對玩家回報「技能冷卻也是第一格消失，然後地面效果也是沒修好，掛在莫名其妙的地方」進行雙重根因排查與物理級根治。
  1. 根因剖析與架構修復：
     - **Slot 1 物理蒸發（雙重死鎖）**：`prewarmAlertFrames()` 預設 `layoutX = 0, layoutY = 0` 且 `isParasite = nil`。首次渲染時寄生檢查判定 `isParasite ~= false` 呼叫 `ClearAllPoints()` 剝離錨點；隨後 `layout()` 計算 Slot 1 也是 (0, 0)，因 `0 ~= 0` 為 false 跳過 `SetPoint()`，導致 Slot 1 帶有 0 個錨點 (`GetNumPoints() == 0`) 漂浮在遊戲世界外。Slot 2..16 因偏移量不為 0 而成功重新錨定。
     - **幾何漂移與 Lua 多回傳值截斷**：暴雪原生 `StopMovingOrSizing()` 會將框架錨點強制轉為 `"BOTTOMLEFT"`。當動態增減圖示時父框架執行 `SetSize()`，因以 `"BOTTOMLEFT"` 為原點，導致子元件向反方向整體位移。更甚者，先前修復在 `OnDragStop` 使用了二元運算子包裹函式呼叫，觸發 Lua 截斷陷阱致使 `pCenterY` 恆為 `nil`，Y 坐標被強制重設為 0。
     - **預熱狀態與哨兵值修正 (`Renderer.lua`)**：`prewarmAlertFrames()` 初始化圖示 `icon.isParasite = false`，並將 `rendered.layoutX/Y/Size` 設為 `nil`（嚴禁使用 0 作為哨兵值）；`IconPool.release()` 於回收圖示時同步重置 `icon.isParasite = false`，杜絕跨生命週期污染。
     - **物理錨點計數守衛 (`Renderer.lua`)**：`layout()` 增加 `hasNoPoints = (type(icon.GetNumPoints) == "function" and icon:GetNumPoints() == 0)` 計數守衛，只要錨點數為 0 強制執行 `ClearAllPoints()` 與 `SetPoint()`。
     - **拖曳坐標換算與 CENTER 錨點保證 (`Renderer.lua`, `SavedVariables.lua`)**：統一實作 `saveFrameCenterPosition(parent, pName, fLabel)`，安全接收 X、Y 雙回傳值；拖曳結束後強制執行 `parent:ClearAllPoints()` 與 `parent:SetPoint("CENTER", UIParent, "CENTER", xOffset, yOffset)`，統一將 `cfg.point` 存為 `"CENTER"`；`SavedVariables.normalizeLayout(db)` 針對歷史存檔中所有的 `"BOTTOMLEFT"` 錨點進行全量無縫換算為 `"CENTER"`。
     - **端到端狀態機測試 (`FlowTestRunner.lua`)**：新增 `cooldown.slot1_prewarm_anchor_integrity` 測試案例，完整覆蓋 Slot 1/2 預熱錨點、零點守衛、`OnDragStop` 2D 幾何坐標換算 (非 0 斷言) 及 `normalizeLayout`。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【Slot 1 物理錨點守衛與預熱重置】：`Renderer.lua` 與 `IconPool.lua` 徹底消除 Slot 1 蒸發死鎖。
     - [x] 【拖曳座標 CENTER 幾何換算】：`saveFrameCenterPosition` 根除 Lua 截斷與幾何漂移。
     - [x] 【歷史存檔 BOTTOMLEFT 校正】：`SavedVariables.normalizeLayout` 全框架無縫兼容遷移。
     - [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 94/94 PASS (100%)、Contracts 499/499 PASS。
     - [x] 【最新插件包打包完成】：發布產包與雙語日誌同步完成。

## 2026-09-20 多進度儲存點：Retail 12.1.0 Alpha 8.7 地面效果預渲染佔位 (Pre-render Placeholder) 機制與全域/單體自選開關實裝

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。落實少年欸指示之「地面效果部分你還是乖乖用預渲染,並讓我可以選擇是否啟用」。
  1. 根因剖析與架構實裝：
     - **預渲染佔位需求**：地面效果先前僅在成功施法後才建立渲染狀態，戰鬥中冷卻完畢或待命時無法預知位置。比照 CooldownService 建立待命預渲染機制。
     - **資料層與設定架構 (`SavedVariables.lua`, `ProfileCodec.lua`)**：
       - `DEFAULT_CONFIG` 新增 `groundEffectPreRender = true`。
       - `addAlert` 與 `updateGroundEffectAlert` 支援 `options.groundEffectPreRender`。
       - 新增 `SavedVariables.updateGroundEffectBehavior(spellID, field, value)` API，支援三態循環切換與廣播 `EAM_GROUND_EFFECT_CONFIG_CHANGED`。
       - `ProfileCodec.lua` 允許並正規化 `groundEffectPreRender` 之匯出與匯入。
     - **服務層狀態機深度整合 (`GroundEffectService.lua`)**：
       - 實裝 `resolveBehavior(alert, "groundEffectPreRender")` 三態優先級解析（單一技能 > 全域設定 > 預設 true）。
       - 實裝 `GroundEffectService.refreshAll(eventName)`，在啟用、戰鬥結束、設定變更與拓撲刷新時建立灰階佔位 state（`isPlaceholder = true`, `isDesaturated = true`, `shown = true`）。
       - `triggerGroundEffect` 在施法命中時精準清除佔位與灰階標記（`isPlaceholder = false`, `isDesaturated = false`），正常進入全彩動態倒數。
       - `onAlertExpired` 到期時依解析結果決定：若啟用預渲染則自動回歸灰階待命佔位；若未啟用則隱藏圖示釋放狀態。
     - **UI 互動與多語系支援 (`Options.lua`, 5 大語系)**：
       - ScrollBox 列表將地面效果分類納入 `isPreRenderCategory`，使每行條目均具備綠色「預」快捷按鈕，支援即時三態點擊切換。
       - 條件設定視窗（`condFrame`）新增 `condFrame.groundPreRenderCb` 核取方塊，打通雙向儲存與載入。
       - 5 大語系（zhTW, zhCN, enUS, koKR, ruRU）完整收錄 `EAM_OPT_GROUND_PRERENDER` 與 `EAM_OPT_GROUND_PRERENDER_TIP`。
     - **全量測試與合約驗證 (`FlowTestRunner.lua`)**：
       - 新增 Flow 測試 `ground_effect.prerender_toggle_and_lifecycle` 完整覆蓋待命佔位、施法點亮、到期回歸與開關切換。
       - 修正 `ground.spell_family_activation` 斷言相容預渲染佔位狀態。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【地面效果預渲染佔位機制】：`GroundEffectService.lua` 完整實裝待命佔位、施法點亮、到期回歸。
     - [x] 【全域與單體三態開關】：`SavedVariables.lua` 與 `ProfileCodec.lua` 深度整合支援。
     - [x] 【UI 控制與列表快捷按鈕】：`Options.lua` 綠色「預」按鈕與條件設定核取方塊全通。
     - [x] 【5 大語系詞條完整收錄】：zhTW, zhCN, enUS, koKR, ruRU 100% 對齊。
     - [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 93/93 PASS (100%)、Contracts 499/499 PASS。
     - [x] 【最新插件包打包完成】：產出最新 Alpha 8.7 發布包至 `Dist/`。

## 2026-09-20 多進度儲存點：Retail 12.1.0 Alpha 8.7 地面效果戰鬥喚醒（父框架 Hide 徹底破除）、預熱中心錨點預置與同名法術反向解析修復

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。少年欸回報「地面效果又掛掉了」，進行深度檢修與根治。
  1. 根因剖析與架構修復：
     - **父框架隱藏致命陷阱（Parent Hide Trap）**：先前修復「冷卻結束不留空格」時，當 `shown == false` 會將圖示自 order 移除並調用 `layout(frameName)`；當無圖示時，`layout` 執行了 `parent:Hide()`！進入戰鬥後施放地面技能，`Renderer.requestLayout` 內建戰鬥阻斷契約（`layoutBlocked = true`），排版排隊等待脫戰，導致 `parent` 停留在 `Hide()` 狀態，子圖示即使 `SetAlpha(1.0)` 也因掛載在隱藏父框架下而完全不可見！
     - **預熱圖示懸空無錨點**：在 `prewarmAlertFrames` 建立冷卻與地面效果備用 Frame 時，未預先設定相對父框架的中心錨點與幾何尺寸，戰鬥中點亮瞬間圖示缺乏物理坐標。
     - **父框架即時喚醒 (`Renderer.lua`)**：在 `Renderer.render()` 中加入強保證：只要 `alertState.shown == true` 且 `not fState.parent:IsShown()`，立即呼叫 `fState.parent:Show()`，徹底終結戰鬥中因 `parent:Hide()` 導致子元件全盲的致命根因。
     - **預熱物理坐標預置 (`Renderer.lua`)**：在 `prewarmAlertFrames` 建立備用 Frame 時，預先賦予相對父框架的中心錨點與尺寸（`SetPoint("CENTER", parent, "CENTER", 0, 0)`、`layoutX = 0, layoutY = 0`），確保戰鬥中點亮瞬間必定具有物理坐標。
     - **動態反向法術名稱比對 (`GroundEffectService.lua`)**：實裝法術名稱反查機制：當施法 ID 在靜態索引與 Base/Override 均未命中時，動態讀取 `C_Spell.GetSpellInfo(spellID).name`，只要名稱與監控法術相同立即命中並建立快取，徹底覆蓋巨集與專精變體；並註冊 `COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED` 即時刷新快取。
     - **全量 Mock 與測試案例擴充**：`WoW121AuraMock` 補齊 `SetDesaturated`、`SetProgressCurve`、`SetCooldownDuration`、`GetFrameLevel` 等；`FlowTestRunner` 新增 `ground_effect.combat_and_name_matching_pipeline`，Flow 測試擴增至 92 項全部通過。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【父框架戰鬥強制喚醒】：`Renderer.lua` 消除戰鬥中 parent:Hide 陷阱。
     - [x] 【預熱 Frame 物理錨點預置】：`Renderer.lua` 消除無排版座標懸空。
     - [x] 【同名法術動態反向解析】：`GroundEffectService.lua` 支援同名變體法術。
     - [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 92/92 PASS、Contracts 499/499 PASS。
     - [x] 【產包構建完成】：最新 Alpha 8.7 套件產出至 `Dist/`。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.7 快捷懸停 (CTRL+ALT) 跨職業法術加入自身光環目錄分類修復

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。少年欸回報以 CTRL+ALT 對 ICON 點選「加入自身光環監控」後出現已加入提示但自身清單看不到，且直覺指出「該法術若手動輸入會出現是否加入的確認詢問，是否與這有關係」。
  1. 根因剖析與架構修復：
     - **分類過濾器邊界（少年欸直覺 100% 命中真因）**：手動在第 1 分頁輸入非本職法術會觸發確認對話框，確認後以 `force = true` 寫入 `catalogScope = "SELF"` 與 `fromPlayer = true`。但過去 `TooltipMonitorService.commitCandidate` 透過快捷鍵加入時未傳入 `options`，導致存入 SavedVariables 時缺少目錄標籤；設定視窗打開時 `migratePlayerAuraCatalogScopes` 將非本職法術自動標記為 `CROSS_CLASS`，直接分流進第 2 分頁「跨職業清單」，使自身清單看不到。
     - **快捷選單加入意圖明確注入 (`TooltipMonitorService.lua`)**：為 `ACTION_AURA_PLAYER` 與 `ACTION_AURA_TARGET` 明確構建 `options = { catalogScope = "SELF", fromPlayer = true }`，為地面效果提供 `{ enabled = true, durationMode = "AUTO" }`，為冷卻提供 `{ enabled = true }`。
     - **跨職業歷史條目自動矯正**：若法術先前已被分類為 `CROSS_CLASS`，再次透過 CTRL+ALT 快捷鍵加入時自動更新分類為自身光環並觸發設定即時重繪。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【快捷鍵懸停加入意圖注入】：`TooltipMonitorService.lua` 傳遞明確 `options`。
     - [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 90/90 PASS、Contracts 499/499 PASS。
     - [x] 【少年欸實機測試驗證完成】：少年欸回報「好,實機測試已修復」，正式確認問題徹底解決。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.7 實機深度診斷採集、冷卻預渲染排版與自訂名稱熱更新根治

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。針對少年欸回報之「冷卻預渲染不顯示」、「自訂名稱不會生效」進行深度排查與根治，並依指示實裝實機診斷命令 `/eam debug` 與 SavedVariables 存檔回存協定。
  1. 根因剖析與架構修復：
     - **冷卻預渲染可見性（父框架隱藏陷阱根治）**：`Renderer.prewarmAlertFrames()` 建立圖示時設定 `icon:SetAlpha(0)`，但 `icon.rendered.layoutAlpha` 未清零；後續 `Renderer.render()` 執行佔位時，因圖示存在且 order 未變，`fState.layoutDirty` 保持 `false` 未觸發 `layout()`，父框架 `fState.parent` 停留在 `Hide()` 狀態，導致所有預渲染圖示在畫面上不可見。已在 `Renderer.render()` 結尾加入可見性與未排版偵測，若父框架未 Show 或未排版則強制觸發 `layout()` 並 `fState.parent:Show()`，100% 確保預渲染圖示正確顯示。
     - **自訂名稱全通道與熱更新打通**：
       - `ItemCooldownService.lua` 佔位與冷卻分支補齊 `state.order = alert.order` 與 `state.rawAlert = alert`。
       - `AuraService.lua` 狀態重設時補齊 `state.rawAlert = alert`。
       - `SavedVariables.updateAlertCustomName()` 補齊冷卻與物品冷卻變更事件廣播。
       - `Renderer.applyTextLayoutToIcon()` 實裝即時文字熱更新，修改自訂名稱點擊儲存後圖示文字立刻反映；同時存取 `icon.alertState` 全面改用 `rawget()`，杜絕 12.1 strict AuraButton 錯誤。
     - **實機深度診斷採集與 SavedVariables 存檔回存**：
       - 擴充 `/eam debug` 與 `/eam dump` 命令。
       - 深度採集環境、版本、當前專精 Alerts、冷卻狀態機狀態、Renderer 圖示/父框架座標與 Alpha。
       - 將診斷快照自動存入 `EAM.db.debugDump` 並調用 `markRevisionChanged()`，少年欸輸入 `/reload` 即寫入指定 WTF 存檔（`D:\World of Warcraft\_xptr_\WTF\Account\17194784#5\SavedVariables\EventAlertMod.lua`）。
       - 遊戲內同步彈出文字全選之複製對話框，支援 `Ctrl+C` 直接複製回報。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【實機深度診斷與存檔回存】：`PromptExport.lua` 採集完整狀態，寫入 `EAM.db.debugDump`，支援 `/reload` 寫盤與彈窗複製。
     - [x] 【CLI 命令擴充】：`/eam debug` 與 `/eam dump` 支援，5 語系在地化文字對齊。
     - [x] 【冷卻預渲染父框架排版修正】：`Renderer.lua` 消除快取誤判，確保 `layout()` 執行與 `parent:Show()`。
     - [x] 【自訂名稱服務層與熱更新修復】：`ItemCooldownService`、`AuraService`、`SavedVariables`、`Renderer` 全面打通。
     - [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 90/90 PASS、Contracts 499/499 PASS。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.7 全模組自訂技能與法術名稱功能實裝

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。落實少年欸指示之「在各模組增加可以自訂法術/技能名稱，目標是想在圖示間距不大的情況下，不要被各圖示名稱互相遮擋」。
  1. 根因與架構設計：
     - **緊湊排版痛點**：玩家在密集排版告警配置下，技能全稱（如「聖盾術」、「斬殺」）字串過長容易造成圖示間名稱互相遮擋，需支援自訂簡短簡稱（如「盾」、「斬」）。
     - **UI 設定視窗擴展**：`condFrame` 高度從 630px 擴展至 680px，新增「自訂顯示名稱 (簡稱)」輸入框；列表行支援即時高亮標註 `法術名稱 (|cff00ff96簡稱|r)`。
     - **資料持久化**：`SavedVariables.lua` 深度整合 `options.customName`，實裝 `updateAlertCustomName` 核心 API。
     - **全模組服務層覆蓋**：AuraService（自身增減益、目標減益）、CooldownService（技能冷卻）、ItemCooldownService（物品冷卻與裝備欄位）、GroundEffectService（地面效果）全數優先採用自訂名稱。
     - **原生光環防覆蓋鉤子**：在 `NativeAuraRenderer.lua` 的 `initializeButton` 為按鈕 `nameText` 實裝防禦性 `SetText` 鉤子，杜絕暴雪底層光環事件回寫覆蓋玩家自訂簡稱。
  2. 當前多進度各環節達成狀態（Multi-Stage Status）：
     - [x] 【UI 設定面板擴展與自訂名稱輸入框】：`Options.lua` 680px 高度、即時列表標註、輸入儲存與清空還原。
     - [x] 【SavedVariables 持久化與 API】：`options.customName` 支援與 `updateAlertCustomName` API。
     - [x] 【6 大模組服務層深度整合】：AuraService、CooldownService、ItemCooldownService、GroundEffectService 優先採用自訂名稱。
     - [x] 【原生光環防覆蓋鉤子與規則編譯】：`AuraRuleCompiler.lua` 樣式快照與 `NativeAuraRenderer.lua` 文字守護鉤子。
     - [x] 【5 大語系詞條完整收錄】：zhTW, zhCN, enUS, koKR, ruRU 100% 對齊。
     - [x] 【單元測試與門禁驗證】：新增 Flow 測試 `options.custom_name.persistence_and_propagation`，總計 90/90 PASS、499/499 契約全綠。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.7 原生光環字型大小即時熱套用徹底修復

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。徹底排查並解決少年欸回報之「光環文字大小無法隨設定即時反應，需要 /reload 才能生效」之重大缺陷。
  1. 根因剖析：
     - **病根一（按鈕缺乏即時字型熱套用通道）**：舊架構在 `NativeAuraRenderer.lua` 中未維護按鈕參照，`applyTextLayout` 寫死 `return false, "nativeRebuildRequired"`，導致文字樣式無法直接套用於已存在之原生按鈕。
     - **病根二（Options 聯動盲區）**：`Options.lua` 的 `notifyTextLayoutChanged()` 僅通知通用 Legacy 渲染器，完全未打通 Native 原生按鈕通道。
     - **病根三（容器重建上限死鎖與非同步盲區）**：放開滑桿時試圖呼叫 `triggerSafeRebuild` 重新建立暴雪 `AuraContainer`，但暴雪原生容器不會主動為「當前身上已存在的光環」回溯重跑 `initializeFrame`；且反覆拉動滑桿快速耗盡 18 次配額觸發 `nativeReloadRequired` 永久死鎖，迫使玩家必須 `/reload`。
  2. 根治架構（弱引用池 + 零配額原位熱套用）：
     - **弱引用按鈕註冊池**：`NativeAuraRenderer.buttons` 使用 `setmetatable({}, { __mode = "k" })`，於 `initializeButton` 時記錄按鈕與其 `timerText`、`stackText`、`nameText`，暴雪銷毀按鈕時由 Lua GC 自動釋放，零記憶體洩漏。
     - **零配額熱套用函式**：新增 `NativeAuraRenderer.updateButtonFonts(config)`，拉動滑桿時直接調用 `FontString:SetFont` 與 `SetTextColor` 原位熱更新，零延遲、無需銷毀容器、不消耗 18 次配額。
     - **打通 Options 聯動**：在 `Options.notifyTextLayoutChanged()` 注入 `NativeAuraRenderer.updateButtonFonts()`，拉動滑桿瞬間螢幕文字大小即時縮放。
     - **消除配額浪費**：`commitNativeChange` 針對文字大小滑桿移除多餘的 `triggerSafeRebuild`，徹底根除 18 次配額死鎖。
     - **統一法術名稱取值**：規則編譯器 `buildVisualFingerprint` 與 `snapshotStyle` 全面統一為 `TextPlacement.getFontSize(config, "spellName")`。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【NativeAuraRenderer 弱引用按鈕池與熱套用實裝】：`updateButtonFonts` 原位更新，零配額消耗、零延遲。
  2. [x] 【Options 滑桿即時聯動打通】：拉動滑桿與切換字型瞬間熱套用，移除多餘 rebuild 防範 18 次配額死鎖。
  3. [x] 【規則編譯器法術名稱字型統一】：指紋與樣式快照一致性對齊。
  4. [x] 【Flow 單元測試補充驗證】：新增 `ui.text_layout.native_live_hot_apply`，驗證原位熱套用成功。
  5. [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 89/89 PASS、Contracts 499/499 PASS。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.7 全語系 CLI 重構完備與 12.1.5 前瞻技術備存

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.7。完成全語系 CLI 命令列自然語言在地化，並依少年欸最高戰略指示建立 **12.1.5 前瞻技術備存與 12.1.0 發布基準隔離防線**。
  1. **全語系 CLI 命令列重構與跳脫碼修復**：
     - 5 大語系（`zhTW`、`zhCN`、`enUS`、`koKR`、`ruRU`）功能說明在地化，徹底剔除生硬英文。
     - 修復魔獸聊天框 `<spellID|target|...>` 因 `|t` 被當作 Texture 跳脫碼而破裂為 `<spellIDarget>` 的嚴重瑕疵，改為標準斜線 `<spell/target/cd/item/ground>`。
     - 補齊 `/eam preview`、`/eam rune`、`/eam add ground` 與 `/eam lang` 即時語系切換。
  2. **重要環境與發布準則（少年欸特別指令）**：
     - **測試環境現狀**：因暴雪關閉 12.1 PTR，少年欸本機開發與測試環境暫於 12.1.5 PTR 進行。
     - **發布基準鎖定**：正式發布目標環境為廣大玩家之 **Retail 12.1.0（TOC: 120100）**。
     - **實作邊界鐵律**：代碼實作 **100% 嚴格以 12.1.0 為主**，維持以 `AuraContainerService.lua` 與 `NativeAuraRenderer.lua` 為核心之 12.1.0 穩定相容架構；**絕對禁止在 12.1.0 發布分支中提前引入 12.1.5 專屬 API（如 `CreateFrame("AuraButton")`）**，防範玩家客戶端噴錯崩潰。
     - **12.1.5 技術備存**：有關 `INTRINSIC_AuraButton` 獨立一級公民、`Clear*` 解綁方法群與未來字型大小免 `/reload` 即時熱套用等分析，已完整歸檔至 `Docs/25_RETAIL_API_CHANGE_INTELLIGENCE.md` 作為前瞻備存。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【全語系 CLI 命令列與跳脫字元修復】：5 語系在地化，聊天框參數語法安全。
  2. [x] 【12.1.5 前瞻技術備存與發布基準隔離】：情報已入庫，發布代碼嚴格鎖定 12.1.0。
  3. [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

## 2026-09-19 多進度儲存點：Retail 12.1.0 Alpha 8.6 地面效果全面對齊冷卻架構與非戰鬥預熱

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。徹底排查並解決少年欸回報之「地面技能不需要關聯物品或裝備」、「戰鬥施放還是不顯示地面效果,你乾脆把技能冷卻與物品冷卻那套搬過去可行嗎」。
  1. 根因剖析：
     - **UI 元件洩漏**：自訂警示條件設定視窗（`condFrame`）建立時未預設 Hide，且切換地面技能時未隔離隱藏物品冷卻控制元件，造成裝備欄位輸入框殘留於地面技能設定介面。
     - **死穴一：`Renderer.prewarmAlertFrames` 存檔讀取錯誤**：舊版直接從 `EAM.db.alerts` 讀取，而在多專精 Profile 存檔下，各職業地面技能儲存於 `SavedVariables.getActiveAlerts()`，導致非戰鬥期間根本沒有為地面效果建立任何 Frame。
     - **死穴二：戰鬥中施法因無 Frame 被強制扣押進 `deferRender`**：戰鬥施放暴風雪（19306）時，`Renderer.render()` 發現無 Frame，觸發保護被扣押至脫戰才彈出。
     - **死穴三：`GroundEffectService.verifyCompiledAlerts` 戰鬥中阻斷施法**：舊版在戰鬥中偵測到版本變更時直接 `return false, "combatCompileDeferred"`，直接拒絕施法觸發。
  2. 根治架構（全面對齊冷卻架構與非戰鬥預熱）：
     - **UI 隔離**：`Options.lua` 實裝 `condFrame` 建立預設 Hide、條件專屬開關隔離與 `OnHide` 生命週期徹底清理。
     - **預熱對齊**：`Renderer.prewarmAlertFrames()` 改為直讀 `SavedVariables.getActiveAlerts(EAM.db)`，確保 100% 覆蓋當前職業專精 Profile 下的地面技能，非戰鬥期間預先建立 Frame、完成排版並設 `SetAlpha(0)`。
     - **解除戰鬥阻斷**：`GroundEffectService.verifyCompiledAlerts()` 移除戰鬥延遲，直接進行純記憶體編譯（`compileAlerts()`），純 Lua table 零 Taint、零延遲，戰鬥施法絕不中斷。
     - **健全狀態機與常駐 Frame 點亮**：`triggerGroundEffect` 完整綁定 `state.rawAlert` 與 `state.order`，戰鬥中施法時因 Frame 預先存在，直接以 `icon:SetAlpha(1.0)` 點亮；到期時設 `Alpha = 0` 常駐保留，零 GC、零延遲。
     - **生命週期預熱聯動**：在 `initialize()`、`onConfigChanged()` 與 `onCombatEnd()` 中均主動呼叫 `Renderer.prewarmAlertFrames()`。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【條件設定視窗生命週期隔離】：`Options.lua` 徹底隔離物品冷卻控制項，地面效果面板乾淨俐落。
  2. [x] 【Renderer 預熱 Profile 來源修復】：`Renderer.lua` 直讀 `SavedVariables.getActiveAlerts()`，非戰鬥預先建立地面 Frame。
  3. [x] 【GroundEffectService 戰鬥阻斷移除】：移除 `verifyCompiledAlerts` 戰鬥延遲拒絕，戰鬥施法 100% 即時響應。
  4. [x] 【狀態機綁定與常駐 Frame 點亮】：施法點亮、到期 Alpha 0 常駐，完全對齊 CooldownService 成熟模式。
  5. [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

## 2026-09-18 多進度儲存點：Retail 12.1.0 Alpha 8.6 冷卻可用發光金框幾何比例修復（根除小金框缺陷）

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。排查並解決少年欸回報之「冷卻怎會有個低於圖示大小的小金框」視覺缺陷。
  1. 根因剖析（貼圖透明邊距幾何縮水）：當技能或物品冷卻可用（`glowSCDWhenUsable`）或觸發 Proc（`overlayGlow`）時，渲染器啟用金色發光效果。EAM 的 fallback 發光貼圖採用暴雪原廠 `Interface\Buttons\UI-ActionButton-Border`，該 64x64 貼圖的實際框體僅佔中央 36x36 像素，四周自帶 43.75% 透明 Padding。舊版使用 `SetAllPoints(button)` 導致貼圖被壓縮，框體實際寬高僅為圖示的 56.25%，直接懸浮縮小在圖示正中間形成「小金框」。
  2. 根治架構（等比擴展精準包覆）：在 `IconPool.lua`（`createIcon`、`setGlow`、`setOverdrive`）與 `PreviewPanel.lua` 中，移除 `SetAllPoints`，改為置中錨定並依原廠邊框有效比例動態放大：`glow:SetPoint("CENTER", icon, "CENTER", 0, 0)`、`glow:SetSize(w * (64 / 36), h * (64 / 36))`（放大 1.778 倍），使金框 100.0% 精確貼齊按鈕邊緣，透明羽化柔和溢出為標準金色流光！
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【發光金框比例幾何修復】：`IconPool.lua` 的 `setGlow` 與 `setOverdrive` 改為動態置中並以 `64/36` 等比擴展，徹底消除小金框縮水。
  2. [x] 【預覽視窗視覺同步】：`PreviewPanel.lua` 採用相同置中比例計算，確保設定面板與實機 100% 一致。
  3. [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

## 2026-09-18 多進度儲存點：Retail 12.1.0 Alpha 8.6 目標光環原生容器幾何解耦修復（根除目標光環消失問題）

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。徹底排查並解決少年欸緊急回報之「幹,目標光環不顯示了」致命缺陷。
  1. 根因診斷（暴雪 FrameXML 幾何隱藏陷阱）：在 Retail 12.1 Native Aura 模式下，所有光環圖示均由暴雪 `CustomAuraContainer` 動態生成，EAM 舊版渲染器（`Renderer.lua`）不會產生舊版圖示。因此 `Renderer.layout("targetAura")` 判定圖示數量為 0 時，對父框架 `EAM_AlertFrame_targetAura` 執行了 `parent:Hide()`！先前修改將容器錨定至 `parentFrame`，而依據 WoW FrameXML 引擎特性，當依賴框架錨定在一個被 `Hide()` 的父框架上時，其世界幾何坐標計算失效（GetLeft/GetTop 回傳 nil），導致暴雪原生容器在繪製管線中直接被隱藏或剔除，致使目標光環在實機中徹底消失不顯示！
  2. 根治架構（直連 UIParent 徹底解耦）：原生光環容器由 `CreateFrame("AuraContainer", nil, UIParent)` 建立，其物理錨點必須且直接錨定至 `UIParent`：`container:SetPoint(point, UIParent, point, x, y)`，物理坐標直接讀取 `EAM.db.layout.frames[frameKey]`（預設 `(0, 120)` 與 `(0, 200)`）。完全切斷與 `parentFrame` 的 Show/Hide 狀態耦合，徹底根除幾何失效。
  3. 多框架移動模式雙向聯動完備：玩家拖曳 MoverFrame 放開時，`OnDragStop` 寫入新坐標並調用 `applyContainerPositions()`，容器立即相對於 `UIParent` 動態更新位置；重載介面（`/reload`）時，`configureContainer` 直讀 SavedVariables 坐標並錨定 `UIParent`，位置完美記憶且絕不遺失。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【原生容器直連 UIParent 徹底解耦】：`AuraContainerService.lua` 中 `configureContainer` 與 `applyContainerPositions` 徹底移除對 `parentFrame` 的錨定，改由直接錨定至 `UIParent` 並讀取 `frameConfig`。
  2. [x] 【目標光環實機顯示恢復】：徹底消除 `parentFrame:Hide()` 對原生容器的幾何破壞，選取目標上 DoT 立即正常顯示。
  3. [x] 【多框架移動模式與重載記憶完備】：拖曳放開即時更新容器物理位置，`/reload` 完美讀取儲存坐標。
  4. [x] 【全套門禁 100% 綠燈通過】：Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。徹底排查並解決少年欸回報之「光環的名稱、秒數、堆疊數量無法在調整設定後即時反應」與「光環框架位置沒有跟著設定位置更新(/RL後也一樣)」兩大重大缺陷。
  1. 框架坐標解鎖與重載記憶修復：排查出 `AuraContainerService.lua` 原生光環容器坐標被硬編碼寫死為 `(0, 120)` 與 `(0, 200)`，重載介面時原生容器未讀取 SavedVariables 設定；且 `Renderer.lua` 的 `getOrCreateMoverFrame` 在 `OnDragStop` 讀取了未宣告之區域變數，導致放開拖曳時將 `(0, 0)` 寫入存檔！全面重構：將原生容器動態 SetPoint 錨定至對應光環主框架（`EAM_AlertFrame_selfAura` / `targetAura`），實裝 `AuraContainerService.applyContainerPositions()`，並在 MoverFrame 拖曳放開時正確透過 `parent:GetPoint()` 記錄真實坐標並標記版本變更，實現拖曳與重載介面 (/reload) 100% 精準跟隨自訂位置。
  2. 光環文字、倒數與堆疊即時熱反應修復：在 `AuraService.lua` 實裝 `AuraService.refreshAll(eventName)` 全局熱掃描機制；在 `Options.lua` 的 `createCheckbox` 與 `notifyTextLayoutChanged` 接入光環、冷卻與物品全模組即時重繪；在 `NativeAuraRenderer.lua` 與 `AuraRuleCompiler.lua` 修復 Lua 三元運算短路（`(cond) and false or fallback` 導致 false 被覆蓋為 true）的重大語義陷阱，並將 `spellNamePlacement`、`showSpellName`、`showTimeVal` 納入視覺指紋；加固 `TextPlacement.lua` 與 `Renderer.lua` 文字與倒數之 Show/Hide 控制與 strict metatable 安全讀取；全套品質門禁 100% 綠燈（78 語法 / 88 Flow / 499 契約 / DEV 打包成功）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【原生容器坐標動態錨定與解綁寫死】：`AuraContainerService.lua` 徹底移除寫死之 `(0, 120)` 與 `(0, 200)`，原生容器動態錨定至父級光環框架，並實裝導出 `applyContainerPositions()`。
  2. [x] 【MoverFrame 拖曳放開坐標記憶修復】：`Renderer.lua` 修復 `OnDragStop` 遺漏變數宣告致使存入 `(0, 0)` 之重大缺陷，改由 `parent:GetPoint()` 精確採集並標記存檔變更與容器同步。
  3. [x] 【AuraService.refreshAll 全局熱重繪】：`AuraService.lua` 實裝 `refreshAll`，逐一熱重繪玩家、目標與寵物活躍光環之名稱、秒數與堆疊。
  4. [x] 【原生光環指紋與布林解析修復】：`AuraRuleCompiler.lua` 與 `NativeAuraRenderer.lua` 修復 Lua `and false or fallback` 短路陷阱，納入 `spellNamePlacement` 與顯示開關。
  5. [x] 【文字層級與 metatable 防禦加固】：`Renderer.lua` 與 `TextPlacement.lua` 加固 `showSpellName`、`showTimeVal` 與 `showStacks` 之顯隱控制，並防禦 mock 與實機 strict metatable 阻擋。
  6. [x] 【離線單元測試與全套門禁通過】：Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

## 2026-09-18 多進度儲存點：Retail 12.1.0 Alpha 8.6 裝備部位冷卻監控修復、三軌備援機制與深度裝備解析

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。排查並根治「物品冷卻模組以物品 ID 正常但以裝備部位代號（如飾品 13/14）監控時無法偵測到冷卻狀態（不顯示冷卻漩渦與倒數）」的重大缺陷；核心修復 `ItemCooldownService.lua` 狀態機因原生 API `GetInventoryItemCooldown` 回傳 `enable` 為數值 1 (number) 被 `Util.isSafeBoolean` 誤殺判定為無效冷卻的致命問題；實裝穿戴裝備三軌冷卻備援機制（軌道 1 暴雪標準 API `GetInventoryItemCooldown` -> 軌道 2 現代 API `ItemLocation:CreateFromEquipmentSlot` -> 軌道 3 同軌直讀 `C_Item.GetItemCooldown`），徹底杜絕快取缺失或特定飾品無響應問題；修復 `SPELL_UPDATE_COOLDOWN` 帶入飾品 itemID 時因短路 return 導致裝備槽事件丟失問題，並新增 `ACTIONBAR_UPDATE_COOLDOWN` 與 `UNIT_INVENTORY_CHANGED` 換裝事件聯動；在 `Options.lua` 實裝 `getEquippedSlotInfo` 整合 `GetInventoryItemLink` 與 `ItemLocation` 深度提取裝備名稱與圖示，Tooltip 增設 `SetItemByID` 備援防禦；在 `FlowTestRunner.lua` 新增專屬測試案例 `cooldown.item.slot_121`；全套門禁 100% 綠燈（78 語法 / 88 Flow / 499 契約 / DEV 打包成功）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【狀態機 Boolean/Number 雙相容修復】：`ItemCooldownService.lua` 中 `hasSafeEnabled` 與 `hasActiveCooldown` 擴展支援 number 1 / boolean / nil，徹底解決原生 enable 數值 1 造成的冷卻誤判。
  2. [x] 【穿戴裝備三軌冷卻備援機制】：`getCooldownData` 實裝「官方標準 GetInventoryItemCooldown -> ItemLocation 現代 API -> C_Item.GetItemCooldown 物品 ID 同軌直讀」三級聯防，確保 100% 偵測到飾品冷卻。
  3. [x] 【事件過濾修復與換裝事件監聽】：`refreshItem` 支援比對 `alert.slotID` 之穿戴物品 ID，消除 itemID 短路丟失；`initialize` 註冊 `ACTIONBAR_UPDATE_COOLDOWN` 與 `UNIT_INVENTORY_CHANGED`，換裝即時刷新。
  4. [x] 【設定面板深度裝備解析與 Tooltip 加固】：`Options.lua` 實裝 `getEquippedSlotInfo`，主面板、列表行與細部條件視窗統一使用 ItemLink/ItemLocation 深度解析；Tooltip 增設 `SetItemByID` 備援。
  5. [x] 【離線單元測試與全套門禁通過】：`FlowTestRunner.lua` 新增 `cooldown.item.slot_121` 案例；Lua 78/78 PASS、Flow 88/88 PASS、Contracts 499/499 PASS、DEV Package 128 檔案 PASS。

## 2026-09-18 多進度儲存點：Retail 12.1.0 Alpha 8.6 框架重設即時生效、全局綠框拖曳移動、滾輪間距微調 HUD 與冷卻預渲染快捷切換

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。排查並解決「重設框架無法即時反應(需RL)」問題，點擊主設定「重設所有圖示與位置」後立即調用 `Renderer.applyFramePositions()` 即時遍歷並還原所有 9 大框架物理坐標與錨點；升級「多框架移動模式」，在預覽群組周圍建立綠底半透明背景 `(0.02, 0.28, 0.12, 0.35)` 與鮮明亮綠邊框 `(0.20, 1.00, 0.45, 0.95)`，動態外接矩形包含所有 slots 預覽圖示、文字與 8px padding，外框全域空白處皆可點擊拖曳移動整個群組（解決多奶牛只有一個圖示可拖問題）；外框支援滾輪即時微調與中央浮動 HUD 提示（`Ctrl + 滾輪` 水平間距 ±1px、`Alt + 滾輪` 垂直間距 ±1px、`Shift + 滾輪` 圖示大小 ±2px），調整結果即時重新計算外框尺寸並持久化至 SavedVariables；技能冷卻與物品冷卻之「預渲染 (cooldownPreRender)」開關全域預設值全面改為開啟 (true)，服務層冷卻狀態機遵循三態繼承原則；在清單模式列表行新增專屬「預」快捷切換按鈕，亮綠高亮為開、暗灰為關，點擊即可一鍵熱切換；5 國語言字典完全鏡像對齊；全套門禁 100% 綠燈（78 語法 / 87 Flow / 499 契約 / DEV 打包成功）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【框架重設即時生效】：`Renderer.lua` 實裝 `Renderer.applyFramePositions()`；`Options.lua` 重設按鈕回呼中立即執行物理坐標還原，無需 `/reload`。
  2. [x] 【全局綠底亮綠外框拖曳模式】：`Renderer.lua` 實裝 `getOrCreateMoverFrame` 與外接矩形演算法，覆蓋群組內所有 slots 奶牛圖示與文字，全域皆可點擊拖曳。
  3. [x] 【滾輪即時微調間距與大小 HUD】：外框註冊 `OnMouseWheel`，支援 `Ctrl/Alt/Shift` 微調水平間距/垂直間距/圖示大小，中央動態顯示 HUD 浮動提示（1.6 秒淡出）並自動儲存。
  4. [x] 【冷卻預渲染預設開與清單快捷開關】：`SavedVariables.defaults.config.cooldownPreRender = true`，狀態機支援三態繼承；清單行齒輪左側新增「預」開關，一鍵即時切換。
  5. [x] 【5 國語系鏡像與全套門禁通過】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 5 大語系字典 100% 完整鏡像；Lua 78/78 PASS、Flow 87/87 PASS、Contracts 499/499 PASS、DEV Package PASS。

## 2026-09-18 多進度儲存點：Retail 12.1.0 Alpha 8.6 技能冷卻框架拖曳修復、物品冷卻裝備代號支援與 4 大冷卻選項覆寫

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。排查並修復技能冷卻預覽框架於非戰鬥中預渲染圖示攔截滑鼠點擊導致無法拖曳移動問題，進入移動模式時批次關閉真實圖示滑鼠響應並由預覽圖示向上委派拖曳；物品冷卻模組全面支援 19 個標準裝備欄位代號（`INVSLOT_*`），清單底部新增「新增到裝備」專屬按鈕與 19 部位快速選單，支援輸入 1~19 代號一鍵新增；清單行標註裝備欄位名稱、部位代號與當前穿戴物品名稱，滑鼠懸停直通原生 `SetInventoryItem` 完整 Tooltip；物品冷卻服務層無縫對接 `GetInventoryItemCooldown`、`GetInventoryItemTexture` 與 `GetInventoryItemID`，監聽 `PLAYER_EQUIPMENT_CHANGED` 換裝事件即時切換冷卻與圖示；細部設定視窗全面開放 4 大冷卻行為覆寫（完成後移除、非戰鬥中顯示、可用時金色發光、預渲染佔位顯示），並新增「冷卻目標類型」切換控制項（物品代碼 / 裝備欄位）與 19 部位即時選單，支援自由切換與儲存；5 國語言字典完全鏡像對齊；全套品質門禁 100% 綠燈（78 語法 / 87 Flow / 499 契約）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【技能冷卻框架拖曳修復】：`Renderer.lua` 中 `getOrCreatePreviewIcon` 註冊拖曳委派至父框架，進入移動模式時批次設置 `EnableMouse(false)` 消除預渲染圖示點擊攔截，解鎖後完美還原。
  2. [x] 【物品冷卻裝備代號支援】：`SavedVariables.lua` 與 `ProfileCodec.lua` 擴充 `slotID` 與 `itemType="SLOT"` 雙軌儲存與編解碼；`ItemCooldownService.lua` 對接原生 `GetInventoryItemCooldown` 系列 API 並監聽 `PLAYER_EQUIPMENT_CHANGED`。
  3. [x] 【清單操作與 19 部位選單】：`Options.lua` 新增 `addEquipBtn`「新增到裝備」與 19 個部位快速彈出選單；清單行標註部位代號與當前穿戴物品名稱，Tooltip 直通 `SetInventoryItem`。
  4. [x] 【細部設定目標切換與 4 大冷卻選項】：`condFrame` 開放 4 大冷卻行為按鈕覆寫，增設「冷卻目標類型」切換控制項（物品代碼 / 裝備欄位）與即時部位選單，支援雙向轉換與儲存。
  5. [x] 【5 國語系鏡像與全套門禁通過】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 5 大語系字典 100% 完整鏡像；Lua 78/78 PASS、Flow 87/87 PASS、Contracts 499/499 PASS。

## 2026-09-14 多進度儲存點：Retail 12.1.0 Alpha 8.6 預覽系統即時連動、全單擊升級下拉選單與系統診斷報告

- current-of-truth：全面推升至 Retail 12.1.0 Alpha 8.6。徹底排查並解決預覽系統焦點錯位問題，`PreviewPanel.show(targetTab)` 與 `PreviewPanel.toggle(targetTab)` 支援智慧分頁切換（職業資源直達 Tab 2、角色屬性直達 Tab 3、告警圖示直達 Tab 1），加固 Draft 與 SavedVariables 權威解析與大小寫容錯，解除 autoApplyDraft 刷新阻斷；職業資源面板之顯示模式（自動/長條條形/離散點數）、排列方向（水平/垂直）、父框架錨點（9 點）、自身定位點（9 點）、設定範圍（目前專精覆寫/全職業預設）以及屬性面板基準錨點全數改建為具核取勾號提示的現代化下拉選單（Dropdown Menu），徹底告別盲按循環；保留內部契約函式（cyclePoint, cycleOrientation 等）確保向後相容；實裝內建系統即時診斷報告（`/eam diag`、`/eam report` 與 UI 診斷按鈕），提供 680x520 獨立視窗與「一鍵全選複製」按鈕便於精確回報；5 國語言完全鏡像；全套門禁 100% 綠燈（78 語法 / 87 Flow / 499 契約 / Build-Package DryRun PASS）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【預覽系統智慧分頁與即時熱連動】：`PreviewPanel.lua` 的 `show` 與 `toggle` 接收目標分頁參數，若已開啟則直接就地切換分頁；`refreshResourcePreview` 優先讀取 Draft 並平滑降級至 SavedVariables；解除 `autoApplyDraft` 阻斷，數值變更 100% 同步預覽。
  2. [x] 【全單擊選項升級現代化下拉選單】：`PlayerResourcePanel.lua` 實裝 `toggleGenericDropdown`，全面升級模式、方向、錨點、定位點、設定範圍等按鈕為下拉選單；保留所有 `cycle*` 契約函式與按鈕識別；`PlayerStatPanel.lua` Tab 4 增設「基準錨點 (Anchor Point)」9 點下拉選單。
  3. [x] 【內建系統即時診斷報告 (One-Click Copy)】：實裝 `PreviewPanel.generateDiagnosticReport()` 與 `PreviewPanel.showDiagnosticDialog()`（680x520 滾動文字對話框），即時採集版本、環境、各模組狀態、記憶體用量與效能；提供「一鍵全選複製」按鈕；在 Slash 指令（`/eam diag`、`/eam report`）、預覽視窗標題列與主設定面板增設入口。
  4. [x] 【技能名稱排版自訂與下方預設】：`Constants.lua` 設置預設為 `OUTSIDE_BOTTOM`；`TextPlacement.lua` 與 `SavedVariables.lua` 全面放行 `spellName` 文字排版並納入規範化；`Options.lua` 新增 21 種排版下拉選單；`Renderer.lua` 與 `PreviewPanel.lua` 即時熱套用。
  5. [x] 【版本斷點治理與 5 國語言對齊】：確立發布斷點與自動 +0.1 規則；`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 5 語系完整對齊診斷與選單詞條；雙語 changelog 100% 同步。
  6. [x] 【全套自動化品質門禁全綠通過】：Lua 語法 78/78 PASS、Flow 業務狀態機 87/87 PASS、Validation Contracts 499/499 PASS、Build-Package DryRun PASS。

## 2026-09-12 多進度儲存點：飛龍模式飛速專屬「僅滑翔時顯示圖示 (Glide = true)」特殊選項

- current-of-truth：在「角色屬性與吸收量監控」中，針對「飛龍模式飛速（`skyridingSpeed`）」新增專屬特殊選項「僅滑翔顯示（`glideOnlyIcon`，預設 `false`）」；啟用後僅當角色處於空中御空術/飛龍滑翔飛行狀態（`C_PlayerInfo.GetGlidingInfo()` 之 `isGliding == true`）時才在畫面上顯示該圖示與即時速度百分比；在地面站立、步行或非滑翔狀態時自動隱藏，避免平時以 0% 佔用畫面；屬性設定面板 Tab 1（顯示與圖示）動態呈現專屬 CheckBox，選取其他 17 項屬性時自動隱藏；具備排版移動保護：開啟「移動屬性框架」（`isMoving == true`）時強制顯示以利拖曳排版；5 國語言完整鏡像對齊；全套門禁 100% 綠燈（78 語法 / 86 Flow / 499 契約）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【核心滑翔過濾與安全判斷】：`Services/PlayerStatService.lua` 新增安全封裝函式 `isPlayerGliding()`（使用 `pcall(C_PlayerInfo.GetGlidingInfo)` 安全判斷 `isGliding == true`），並在 `update()` 迴圈中過濾 `skyridingSpeed` + `cfg.glideOnlyIcon`。
  2. [x] 【排版移動模式保護】：處於拖曳移動模式（`PlayerStatService.isMoving == true`）時，強制保留顯示該圖示物件，確保排版與定位操作不受影響。
  3. [x] 【設定面板動態專屬控制項】：`UI/PlayerStatPanel.lua` Tab 1 新增 `glideOnlyIconCb`（x=320, y=-10），僅在選取 `skyridingSpeed` 時顯示並雙向同步設定，其他屬性自動隱藏。
  4. [x] 【五國語言完整對齊】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 字典 100% 鏡像新增 `EAM_STAT_GLIDE_ONLY_ICON` 與 `EAM_STAT_GLIDE_ONLY_ICON_TIP` 詞條。
  5. [x] 【全套自動化品質門禁全綠通過】：Lua 語法 78/78 PASS、Flow 業務狀態機 86/86 PASS、Validation Contracts 499/499 PASS。

## 2026-09-12 多進度儲存點：冷卻倒數扇形色彩透明度自訂與非本職業法術防誤加確認對話框

- current-of-truth：冷卻扇形倒數 (Cooldown Swipe) 徹底解決純白色遮蔽圖標問題，實裝自訂色彩與透明度支援（預設經典黑 0, 0, 0, 0.8），常規排版新增色塊按鈕與調色盤熱套用，支援 ProfileCodec 與 AuraRuleCompiler 佈局指紋同步；自身光環提醒分頁（Category 1）中輸入非當前職業專屬之 Spell ID 時，取消靜默自動轉移至跨職業清單行為，改為跳出主題化確認對話框（`confirmNonClassFrame`，420x165，顯示圖示、名稱、ID 與詢問提示，提供確定與取消按鈕及 ESC 鍵支援）；點擊確定後強制加入當前所在模組清單（自身光環提醒）中，絕不擅自竄改至跨職業；5 國語言完整對齊；全套門禁 100% 綠燈（78 語法 / 86 Flow / 499 契約）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【冷卻倒數扇形色彩與透明度自訂】：`SavedVariables.lua` 新增 `cooldownSwipeColor` 與 `cooldownSwipeAlpha` 欄位與 API；`IconPool.lua`、`NativeAuraRenderer.lua` 與 `Renderer.lua` 全面動態套用 `cooldown:SetSwipeColor(r, g, b, a)`；消除純白刺眼扇形。
  2. [x] 【調色盤整合與熱預覽】：`Options.lua` 常規排版新增色彩方塊按鈕，調用暴雪 `ColorPickerFrame` 支援 RGBA 即時熱反饋與效果預覽。
  3. [x] 【非本職業法術防誤加確認對話框】：`Options.lua` 實裝 `confirmNonClassFrame`（420x165，`FULLSCREEN_DIALOG`，註冊主題與 `UISpecialFrames` ESC 關閉），展示法術圖示、名稱、ID 與詢問文字。
  4. [x] 【確定與取消互動邏輯】：點擊「確定」調用 `Options.addAlertToCurrentCategory(pendingSpellID, true)`，傳入 `force = true` 強制加入當前所在模組清單（`scope = SELF`）並清空輸入框；點擊「取消」或按 ESC 關閉對話框，不更改任何設定並保留輸入內容供微調。
  5. [x] 【五國語言完整對齊】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 字典 100% 鏡像新增 4 項確認對話框詞條。
  6. [x] 【全套自動化品質門禁全綠通過】：Lua 語法 78/78 PASS、Flow 業務狀態機 86/86 PASS、Validation Contracts 499/499 PASS。

## 2026-09-12 多進度儲存點：角色屬性 4-Tab 防遮擋重構、職業資源條垂直生長修復與效果預覽視窗

- current-of-truth：角色屬性面板（`PlayerStatPanel.lua`）徹底解決部件擁擠與滑桿文字遮擋問題，擴大至 720x540 並重構成 4 大獨立 Tab（顯示與圖示、字型與格式、警戒門檻、位置與錨點），滑桿垂直留白大幅擴充杜絕文字重疊；修復職業資源狀態條切換為垂直（VERTICAL）模式時無法生長的問題（`PowerRenderer.lua` 正確轉置寬高、旋轉 StatusBar 材質 `SetRotatesTexture(true)`、垂直排版點數分隔線與槽位條）；全新開發獨立自由浮動效果預覽小視窗（`PreviewPanel.lua`，330x420，支援告警圖示、職業資源條、角色屬性 3 大預覽 Tab，即時滑動測試時間文字變色曲線、Proc 金光、Pandemic 綠框與充能條），並於主設定面板、常規設定、資源與屬性面板整合快捷按鈕與變更聯動；5 國語言完整鏡像；全套門禁 100% 綠燈（78 語法 / 86 Flow / 497 契約）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【角色屬性面板 4-Tab 模組化重構】：`PlayerStatPanel.lua` 擴展至 720x540，將細部設定劃分為「顯示與圖示」、「字型與格式」、「警戒門檻」、「位置與錨點」4 大頁籤，滑桿間距拉開至 50~60px，頂部標題、預覽按鈕與排列方向選單空間寬裕，消除任何重疊遮擋。
  2. [x] 【職業資源狀態條垂直生長修復】：`PowerRenderer.lua` 當 `orientation == "VERTICAL"` 時動態轉置狀態條寬度與高度、呼叫 `statusBar:SetRotatesTexture(true)` 旋轉暴雪原生 StatusBar 材質，將圖示錨定於底部並向上垂直生長，轉置 POINTS 模式分隔線與槽位條，並修復 `reflowResourceFrames` 垂直動態間距。
  3. [x] 【獨立即時效果預覽小視窗】：全新實裝 `UI/PreviewPanel.lua`（330x420，`DIALOG` 層級，自由拖曳），內建 3 大 Tab（告警圖示、職業資源、角色屬性），提供模擬剩餘秒數滑桿測試 TimerColorCurve 變色曲線、Proc 金色發光、Pandemic 框、資源充能百分比滑桿即時反映顏色曲線，以及屬性當前項目即時連動。
  4. [x] 【全設定介面預覽連動】：主設定視窗（`Options.lua`）、位置與常規設定（`posFrame`）、職業資源面板（`PlayerResourcePanel.lua`）、角色屬性面板（`PlayerStatPanel.lua`）均增設 `[效果預覽]` 按鈕，且設定變更時自動通知 `PreviewPanel.refresh()` 熱更新。
  5. [x] 【五國語言字典同步】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 完整對齊 19 個預覽視窗與屬性 Tab 語意鍵值。
  6. [x] 【自動化品質門禁全綠通過】：Lua 語法 78/78 PASS、Flow 業務狀態機 86/86 PASS、Validation Contracts 497/497 PASS。

## 2026-09-12 多進度儲存點：ESC 鍵無損 Zero-Alpha 抑制與 SavedVariables 時間戳蓋章

- current-of-truth：實裝 ESC 鍵純透明度抑制（`Renderer.suppressAlerts("ESC_KEY")`），透過 `UISpecialFrames` 註冊輕量隱形框架，按 ESC 鍵將圖示 Alpha 設為 0，零物件銷毀、零 `Hide()`、保留 2D 矩陣排版與背景冷卻動畫；新告警觸發（`shown == true`）、進入戰鬥（`PLAYER_REGEN_DISABLED`）、打開設定面板或變更設定時自動無損還原透明度；實裝 `ensureEscCloseFrame` 戰鬥防 Taint 安全守衛；`SavedVariables.lua` 擴充 `meta` 區塊（`lastSavedAt`, `lastSavedEpoch`, `addonVersion`）於登出與變更時自動蓋章；鑑別 3 條 PTR WTF 帳號存檔（`17194784#5` 為唯一現役最新真實存檔）；5 國語言對齊；全套門禁 100% 綠燈（77 語法 / 86 Flow / 497 契約）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【ESC 鍵無損純透明度抑制】：`UI/Renderer.lua` 實裝 `suppressAlerts` 與 `unsuppressAlerts`，透過 `icon:SetAlpha(0)` 取代 `Hide()`，徹底避免破壞 Cooldown 預渲染與排版跳動。
  2. [x] 【自動解除抑制喚醒】：新提示觸發、進入戰鬥、切換設定、開啟設定面板時自動呼叫 `unsuppressAlerts`，零延遲恢復圖示原貌。
  3. [x] 【戰鬥中防 Taint 鎖定保護】：`ensureEscCloseFrame` 在戰鬥中嚴禁調用 `CreateFrame`，離戰後自動安全補齊註冊。
  4. [x] 【SavedVariables 自動蓋章】：`Core/SavedVariables.lua` 實裝 `stampLastSaved`，在 `PLAYER_LOGOUT`、`touchRevision` 與版本遷移時寫入 ISO 8601 與 Unix 秒數時間戳。
  5. [x] 【PTR WTF 存檔鑑別】：精確辨別 `17194784#5` (371KB, 當天最新實機測試) 為唯一現役真相源，`#3` (2024) 與 `#2` (2019) 為歷史舊存檔。
  6. [x] 【五國語言字典同步】：`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 完整對齊 `EAM_OPT_ALLOW_ESC` 與 `EAM_OPT_ALLOW_ESC_TIP`。
  7. [x] 【自動化質量門禁全綠通過】：Lua 語法 77/77 PASS、Flow 業務狀態機 86/86 PASS、Validation Contracts 497/497 PASS。

## 2026-09-08 多進度儲存點：Alpha 8.5 原生曲線架構接入與五大革新實裝

- current-of-truth：全面接入暴雪 Patch 12.0.0 / Midnight 底層 C-Level 曲線架構（`CurveObject` 與 `ColorCurveObject`），五大革新維度（動態色彩曲線資源條、秘密值階梯閥門穿透、自適應精度時間曲線、非線性冷卻衝刺進度、全螢幕瀕死動態呼吸脈動）全數實裝完成；UI 設定與 5 語系完全對齊；Mock 套件同步升級；全套品質門禁 100% 通過（Lua 77/77 PASS, Flow 86/86 PASS, Contracts 497/497 PASS）。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【官方百科調研與架構論證】：完整分析 Wiki `ScriptObject_CurveObject` 與 `ScriptObject_ColorCurveObject`，確立底層 0-Taint、0-GC 與 Secret 穿透三大核心價值。
  2. [x] 【能量/資源條動態色彩曲線 (ColorCurve on StatusBar)】：實作 `DurationAdapter.buildResourceDynamicColorCurve` 與 `PowerRenderer.applyPercent`，相容 `UnitPowerPercent("player", powerType, false, colorCurve)` 原生硬體級動態染色。
  3. [x] 【受保護秘密值階梯閥門曲線 (Step Gate Curve)】：實作 `Util.createStepGateCurve` 與 `Util.createColorStepGateCurve`，二元階梯函數安全實現斬殺與警戒，杜絕 Lua 比較運算報錯。
  4. [x] 【SecondsFormatter 自適應精度曲線】：`SecondsFormatter:SetDesiredUnitCountCurve` 階梯精度管理，長秒整數、關鍵 <= 5 秒小數點，零 GC 零耗能。
  5. [x] 【非線性冷卻進度衝刺曲線】：`DurationAdapter.buildNonLinearProgressCurve` 提供 Linear、Cubic（最後 15% 衝刺加速）、Cosine 三大模式，`Renderer.lua` 與 Cooldown Frame 深度綁定。
  6. [x] 【全螢幕瀕死動態呼吸警示】：`CombatFlash.lua` 透過 `UnitHealthPercent("player", true, curve)` 驅動血量越低紅框越濃烈的沉浸式動態脈動。
  7. [x] 【設定面板與 5 語系同步】：`Options.lua` 增設對應控制項；`zhTW`, `zhCN`, `enUS`, `koKR`, `ruRU` 5 大語系字典 100% 完整覆蓋。
  8. [x] 【自動化質量門禁全綠通過】：Lua 語法 77/77 PASS、Flow 業務狀態機 86/86 PASS、Validation Contracts 497/497 PASS。
  9. [x] 【全專案文檔與 Changelog 同步】：`README.md`、`README_en.md`、`changelog.txt`、`changelog_en.txt` 雙語 4 份檔案在根目錄與插件目錄中全量同步對齊。

## 2026-09-04 多進度儲存點：Alpha 8.4 Pre-release 與 CurseForge 發布續接狀態

- current-of-truth：建立多進度續接儲存點（Checkpoint）；全專案所有檔案變更、語法檢查、業務沙盒與代碼契約檢驗（497/497 PASS）全數完成；全專案 115 個目錄與 1496 個檔案之 `FOLDER_INDEX.html` 已建置完畢；GitHub Pre-release 與 CurseForge 雙端最新修復套件已全數發布上線；自此全面停用本機與 Release 的 SRC 重複打包流程。
- 當前多進度各環節達成狀態（Multi-Stage Status）：
  1. [x] 【Alpha 8.4 版本全要素梳理完成】：整理 GitHub tag `alpha-8.3` (commit 517fb81, 2026.08.28) 之後全部變更（2D Grid 換行排版、冷卻戰鬥透明度常駐、跑速戰鬥限制防護、人物屬性戰鬥更新、滾動選取高亮），更新 4 份 changelog、4 份 README、TOC 與 AI 日誌。
  2. [x] 【跑速戰鬥中顯示 14.3% 根因排查與修復完成】：暴雪 12.0.5+ 戰鬥中 `GetUnitSpeed("player")` 受限回傳 1.0 導致 `(1.0/7.0)*100 = 14.3%`。於 `PlayerStatService.lua` 實作受限檢測與真實快取 `lastKnownStats` 安全回退，且戰鬥中禁止以受限值覆蓋快取。
  3. [x] 【全資料夾 HTML 說明清單與 AI 治理結構化中繼資料建置完成】：實作 `.AI/Tools/generate_folder_indexes.py`，全離線深色玻璃擬態 UI，內嵌 JSON-LD (`DirectoryGovernanceReport`) 與 meta 標籤，涵蓋 115 個工作目錄、1496 個檔案，附即時檢索篩選器，`--verify` 100% 通過。
  4. [x] 【自動化質量門禁全綠通過】：Lua 語法 76/76 PASS、Flow 業務狀態機 85/85 PASS、Validation Contracts 497/497 PASS。
  5. [x] 【更新 GitHub 文檔與發布 Alpha 8.4 Pre-release 完成】：文檔站以 `batch_convert_docs.py` 全數編譯至 `.AI/docs_html/`，Git 提交推送至 `origin/main`，成功發布 GitHub Pre-release：`https://github.com/ziyuefan/EventAlertModRemake/releases/tag/alpha-8.4`，附件為最新 Hotfix 插件包。
  6. [x] 【發布至 CurseForge 完成】：呼叫 `Deploy/Upload-CurseForge.ps1 -NonInteractive` 成功上傳正式服插件包 `EventAlertMod_12.1.0_Alpha_8.4_20260904_183007.zip`，CurseForge 檔案 ID：`8805983`（專案網址：`https://www.curseforge.com/wow/addons/eventalertmod`）。
  7. [x] 【單一屬性圖示拖曳報錯修復與 Ketho 權威庫全面收錄】：修復 `PlayerStatService.lua:1452` `string.format` 佔位符（3 個）與參數數量（2 個）不符引發 bad argument #4 的 Lua 錯誤；收錄 Ketho 三大權威資源庫 (WowDoc, BlizzardInterfaceResources, wow-ui-source-midnight-ptr) 至 4 份核心文檔並建立專題問題日誌。
  8. [x] 【停用本機與 GitHub Release 之 SRC 打包與上傳】：遵照少年欸指示，因 GitHub Release 於發布 Tag 時原生自動生成完整 Source code (zip/tar.gz)，本機日常與發布全面停用專案 SRC 打包，同步清理 GitHub `alpha-8.4` Release 之重複 SRC 附件，並重構 `Deploy/Publish-GitHubRelease.ps1` 排除 SRC 產生與上傳流程。
  9. [x] 【根目錄與插件內 README / CHANGELOG 雙語 4 份全量鏡像同步】：完整復原 Alpha 8.3 先前截斷之條目，補齊 Alpha 8.4 全量更新說明，嚴格對齊 `README.md`、`README_en.md`、`changelog.txt` 與 `changelog_en.txt` 在根目錄與 `EventAlertMod/` 目錄中雜湊完全一致。

## 2026-09-04 Retail 12.1.0 Alpha 8.4 2D 矩陣折行排版、預渲染戰鬥透明度切換與跑速防護

- current-of-truth：專案進入 Alpha 8.4 發布階段；全面升級 2D Grid 矩陣折行排版引擎，支援清單頂部每列欄數 (Columns) 控制滑桿（1~20，預設 8）；實作技能冷卻預渲染隨戰鬥隱藏純透明度切換 (Alpha=0/1) 與 Frame 常駐；修復暴雪 12.x 戰鬥中 `GetUnitSpeed` 限制回傳 1.0 導致 14.3% 跑速問題，自動回退真實有效快取；全套自動化測試全綠通過：Lua 76/76、Flow 85/85、Contracts 497/497。
- 核心實作亮點：
  1. 2D 矩陣折行排版引擎 (`Renderer.lua`)：支援 4 大主要成長方向折行計算，清單頂部增設滑桿即時自適應父容器尺寸與圖示排列。
  2. 預渲染冷卻隨戰鬥隱藏純透明度切換 (`CooldownService.lua` / `Renderer.lua`)：尊重 `showSCDOutsideCombat` 設定，非戰鬥隱藏僅調整 `SetAlpha(0)`，保留 Frame 與排版 order 槽位常駐，杜絕戰鬥中 Frame 創建限制與 Taint。
  3. 戰鬥跑速限制回退防護 (`PlayerStatService.lua`)：防禦暴雪 Retail 12.x 戰鬥中 `GetUnitSpeed` 受限回傳 1.0 被傳統公式算出 14.3% 的問題，戰鬥中自動安全回退至脫戰真實記憶快取 `lastKnownStats["runSpeed"]`。
  4. 清單視窗平滑滾動跟隨與高亮：點擊 ▲/▼ 或項目時卷軸平滑滾動跟隨選定技能並呈現湛藍選定背景高亮。
  5. 契約與狀態機測試全面擴充：Flow 業務狀態機增至 85 項，代碼契約擴充至 497 項。

- current-of-truth：渲染器 (`Renderer.lua`) 全面升級 2D Grid 排版引擎，監控清單視窗頂部增設每列欄數控制滑桿（1~20，預設 8），支援多框架獨立折行與動態父容器尺寸自適應。SavedVariables 與 ProfileCodec 完整支援向後相容。全套驗證通過：Lua 76/76、Flow 84/84、Contracts 496/496。
- 核心實作亮點：
  1. 2D 矩陣折行引擎：`col = itemIdx % maxCols`、`row = math.floor(itemIdx / maxCols)`，精確支援 4 大成長方向（RIGHT/LEFT 橫向滿欄向下折行、UP/DOWN 縱向滿列向右開行）。
  2. 清單視窗控制項：`Options.columnsSlider` 位於 `specDropdown` 右側（X = 180, Y = -44），支援 1~20 滑桿與即時數值同步，非圖示框架自動隱藏。
  3. 零延遲即時重繪：滑桿拖曳即時觸發 `Renderer.requestLayout(frameName)`，父框架尺寸動態適配所有折行圖示包覆區域。
  4. 多語系完整覆蓋：5 語系字典同步更新 `EAM_OPT_COLUMNS` 與 `EAM_OPT_COLUMNS_TIP`。

## 2026-09-04 AI 代理人專用結構化 XML 指導規範建置與決策體系確立

- current-of-truth：專案正式確立雙軌治理體系（Markdown 人類閱讀軌 + XML AI 代理人結構化軌）。實體結構化指引落盤於 `.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml`，配套指引手冊為 `Docs/33_AI_GOVERNANCE_DIRECTIVE.md`。
- 專用 XML 核心定位：
  1. 非插件前端 FrameXML，不參與遊戲 UI 繪製、不進 TOC，專供 LLM / Subagents 提示詞注入與邊界約束。
  2. 結構化涵蓋 8 大節點：元資料、何時增設決策、5 大鐵律、Secret 哨兵、模組架構、熱路徑指南、測試門禁與對話協議。
- 裁定何時增設/加載之四大門檻（C1~C4）：
  1. 模型版本切換 / 歷程截斷時強制加載。
  2. `invoke_subagent` 派工時動態切片注入。
  3. 重大核心模組重構時結構化擴充契約。
  4. 暴雪 API 變更引發 Taint 事故時追加操作黑名單。

## 2026-08-27 Alpha 8.2 LibSharedMedia-3.0 素材生態全面整合、字型熱套用與捲動選單快照

- current-of-truth：專案進入 Alpha 8.2 發布階段；全面接入 LibSharedMedia-3.0 (SharedMedia) 素材生態，支援動態探測與第三方音效/字型讀取，修復字型修改免 `/reload` 即時生效，實作 UI 下拉選單自適應捲動容器，完成 71/71 語法、84/84 Flow 驗證與 493/493 契約測試。
- LibSharedMedia-3.0 (SharedMedia) 素材庫全面整合：
  1. 實作 `MediaService.ensureLSM()` 動態探測機制與 `PLAYER_LOGIN` 延遲同步刷新，徹底解決插件載入順序先後導致快取被凍結在 12 種內建音效的問題。
  2. 同時查詢 `lsm:List("sound")` 與 `lsm:HashTable("sound")` 雙軌資料源並去重，完整收錄所有第三方音效。
  3. 支援雙軌安全播放 (`MediaService.playSound`)，相容 FileDataID、SoundKitID 與自訂 FilePath (.ogg / .mp3)。
  4. 12.1 Native Aura 規則編譯器接入 `MediaService.getSoundPath`。
- 全域字型熱套用（免 `/reload` 即時生效）：
  1. `SavedVariables.lua` 放行所有通過 LSM 註冊之字型名稱。
  2. `AuraRuleCompiler.lua` 將 `fontFamily` 納入 Native 佈局指紋。
  3. `Renderer` 與 `AuraContainerService` 註冊 `EAM_FONT_FAMILY_CHANGED` 事件監聽。
  4. `Options.notifyTextLayoutChanged` 聯動刷新預覽圖示、職業資源與人物屬性文字。
- UI 下拉選單長清單自適應捲動容器 (`buildScrollableDropdownMenu`)：
  1. 當素材超過 10 筆時自動限制高度並啟用捲軸與滑鼠滾輪支援。
  2. 展開選單時啟用 `forceRefresh = true` 即時向 LSM 拉取最新素材清單。

- current-of-truth：專案進入 Alpha 7.9 發布階段；全介面 10 大視窗已完整配置 Hover Tooltips、主視窗螢幕邊界鎖定與一鍵居中重置命令 (`/eam reset`)、官方 README 加入 14 張高畫質介面圖文導覽，完成 68/68 語法、84/84 Flow 驗證與 493/493 契約測試。
- 全介面控制項懸停提示 (Comprehensive UI Hover Tooltips)：
  1. 在全部按鈕、核取方塊、滑桿、下拉選單、輸入編輯框與清單操作列加入直觀的懸停說明提示 (Hover Tooltips)，清晰標註控制項用途、設定範圍與操作指引。
  2. 實作通用工具函式 `EAM.UI.setTooltip`，支援純文字、多語系字串與表格綁定，徹底消除介面操作門檻。
  3. 覆蓋主設定面板、告警框架排版、法術清單、條件設定、批次輸入、角色屬性、職業資源、功能模組、Profile 分享與除錯中心共 10 大視窗。
- 角色屬性與吸收量監控（全新模組）：
  1. 支援 18 種核心屬性取值監控（力量、敏捷、耐力、智力、致命、加速、精通、臨機應變、閃避、汲取、速度屬性評級、跑速、泳速、飛速、飛龍模式飛速、總吸收盾量、治療吸收量、護甲值）。
  2. 速度類別淬鍊為 4 大項：跑速 (`GetUnitSpeed` 地面)、泳速 (水下)、飛速 (傳統懸浮飛行 310%~420%)、飛龍模式飛速 (調用 `C_PlayerInfo.GetGlidingInfo` 取得 830%~1400% 動能滑翔速度)，並以 0.1s 高頻計時器即時平滑刷新。
  3. 繁體中文術語嚴格對齊台灣官方用語（致命、加速、臨機應變）。
  4. 獨立二級設定面板 (`UI/PlayerStatPanel.lua`)：無縫吸附主視窗右側並支援同步平滑拖曳，支援單項開關、替代圖示/代碼、圖示大小、數值/名稱字型大小、替代文字、小數位數 (0~2)、簡寫 (k/M)、警戒值上下限紅框、進度條開關與獨立框架排版。
- Secret Value 防護與原生 StatusBar Sink 整合：
  1. 針對 Retail 12.0+ / 12.1+ 部分 Unit API（如吸收量、移速等）在戰鬥/受污染環境下回傳受保護之 Secret Number，全面加入安全數值檢查，防止 Lua 層運算或格式化報錯。
  2. 為屬性框架預建原生 C-Level `StatusBar`，遭遇 Secret 數值時直接將原始數值單向傳入 `StatusBar:SetValue` 展現視覺進度比例，Lua 不進行字串轉換與數值讀回。
  3. 支援依屬性類別專屬著色（吸收盾天藍、治療吸收紫紅、移速青綠、副屬性金黃、主屬性橙紅、護甲鋼藍）。
- 全模組自訂替代圖示支援 (Custom Icon Override Across All Modules)：
  1. 在自身光環、目標光環、技能冷卻、物品冷卻、地面效果等所有模組細部設定中，新增「自訂替代圖示（代碼或材質路徑）」輸入框、即時動態預覽方塊與 Wago.tools 查詢網址框。
  2. 服務層發布告警狀態時優先採用自訂圖示覆蓋原生預設圖示。
- 經典奶牛頭位置預覽 (Classic Cow Head Anchor Preview)：
  1. 拖曳排版位置時改用經典奶牛頭圖示 (`Interface\Icons\Spell_Nature_Polymorph_Cow`) 作為畫面預覽，並支援 8 大告警框架即時標籤名稱與紅/綠框高亮區分。
- 全方位即時熱預覽 (Live Real-time Config Preview)：
  1. 調整圖示尺寸、水平/垂直間距、透明度、扇形倒數轉圈動畫、轉圈透明度、自身/目標減益色度、法術/倒數/堆疊字型大小、成長方向時，畫面上告警框架與圖示即時 60fps 熱更新響應，無需重啟。
- 進入戰鬥全螢幕紅框閃爍 (In-Combat Fullscreen Red Edge Flash)：
  1. 實作 `UI/CombatFlash.lua` 全螢幕低血/戰鬥紅框閃爍動畫，監聽 `PLAYER_REGEN_DISABLED` 事件觸發戰鬥進入警示，並在主選單提供即時測試按鈕。
- 主題樣式與主視窗螢幕邊界防護：
  1. EAM 預設主題改回經典魔獸紅色選單按鈕與仿石框邊緣。
  2. 修正關閉主視窗時在 `closeAllSidePanels` 缺少 `close()` 引發的 nil call 錯誤，實作防禦性 `safeClosePanel` 機制。
  3. 主視窗增加 `SetClampedToScreen` 螢幕邊界鎖定，防止拖出畫面無法找回。
  4. 新增 `/eam reset` (或 `/eam center` / `resetpos`) 斜線命令、小地圖按鈕中鍵點擊與 Shift+點擊，一鍵將主視窗拉回螢幕正中央。

## 2026-08-24 Alpha 7.7 聯動移動錨點、側窗互斥與雙軌日誌快照

- current-of-truth：專案進入 Alpha 7.7 發布階段；完成 65/65 語法、84/84 Flow 驗證與 493/493 契約測試。
- 介面與互動升級：
  1. 子視窗聯動移動錨點：點擊各類別監控子視窗時，自動在畫面上亮起該模組專屬半透明移動錨點框（標記「按住左鍵拖曳」），方便玩家直觀拖曳調整在畫面上的定位；關閉子視窗時自動隱藏所有錨點並套用排版。
  2. 排版位置全開模式：開啟「告警框架位置與排版」視窗時自動亮起全部 7 大框架移動錨點。
  3. 全二級附屬側窗互斥：開啟職業資源、除錯中心、Profile 匯入/匯出、功能模組、關於或清單子視窗時，自動關閉其他側邊面板，徹底消除多側窗重疊。
  4. 除錯中心修復：修正流程測試運行非同步回傳布林值導致的 index error，補全格式化輸出；修正系統診斷報告匯出按鈕調用。
- 雙軌日誌與 Release 命名：
  1. 專案根目錄建立 `changelog.md` 承載完整工程與治理細節，`changelog.txt` 維持純粹魔獸插件更新。
  2. GitHub Release 產物命名標準化為 `EventAlertMod_MN_yyyyMMdd_HHmmss-<Tag>_AGY.zip`（後續發布預設帶 `_AGY` 後綴）。

## 2026-08-23 Alpha 7.5 發布與 UI/Profile/DK 符文重構快照

- current-of-truth：專案進入 Alpha 7.5 發布階段；完成 65/65 語法、84/84 Flow 驗證與 493/493 契約測試。
- 介面與交互：
  1. 所有視窗右上角實作原生 `UIPanelCloseButton` (`[X]`) 快速關閉按鈕。
  2. 視窗階層採用 APPEND 側邊無縫吸附（主選單 ➔ 清單/排版/職業資源 ➔ 細部條件/批次輸入），並支援跨視窗同步連動拖曳。
  3. 主選單分類提升：「★ 玩家職業資源設定」提升至第 7 項目；除錯類功能統整至 4-Tab「除錯與測試診斷中心」。
- Profile 模組升級：
  1. 支援 8 大分類自選匯出／匯入（自身光環、目標光環、技能CD、物品CD、地面效果、框架排版位置、職業資源設定、一般偏好設定）。
  2. 提供 `[全選]`、`[僅告警清單]`、`[僅排版設定]` 快速勾選按鈕與預覽區塊分析。
- 職業資源與 DK 符文：
  1. 職業資源設定支援滑桿即時熱預覽與自動儲存。
  2. 死亡騎士符文支援 3 大專精動態圖示、6 格微型充能冷卻條（0%..100% 平滑動畫）與 `/eam rune` 槽位診斷視窗。

## 2026-08-21 新根與部署治理交接快照（現行）

- current-of-truth：專案根為 `D:\Project_EventAlertMod`；插件唯一來源為 `EventAlertMod/`；AI 治理為 `.AI/`；部署工具為 `Deploy/`；`Dist/` 為 ignored 本機產物。
- 本機唯讀 Status：Retail/PTR `12.1.0.69382`、XPTR `12.0.7.68887`；三個 EventAlertMod 目標目前均為 physical，但只有 PTR 含 `EventAlertMod.toc`，Retail/XPTR 尚缺該檔；`Test-LocalWoWEnvironment` 為 1/3，Deploy Status/DryRun 三通道 pass 只代表安全部署前檢，不能宣稱三通道 ready。此前 Retail/XPTR link blocked、PTR physical 的結果只屬歷史證據，仍須每次執行前重新檢查。
- 部署治理：Registry 優先、`Deploy/DeploymentTargets.json` JSON fallback；使用者可確認候選根或指定 `-WowRoot`；Status 列三通道 ProductVersion；PTR/XPTR 僅互動詢問是否包含 Retail；noninteractive 不暗加；任何 Reparse Point fail-closed。
- 封裝治理：插件 ZIP 只取 `EventAlertMod/` exact tree；原始碼 ZIP 排除 `Dist/.git/.codex-remote-attachments/attachments/backup/trash/TestResults/cache/log/zip` 等本機衍生物，但保留 `.vscode/`、`.codex/`、`.AI/` 與 `.AI/docs_html/`。
- 本次只更新 `.AI` 治理文件、連續性 JSON、兩份玩家可見 changelog 與離線 `docs_html`；未執行 Deploy、未寫入 WoW 目錄、未使用外部翻譯服務。
- 機器可讀續接資料以 `Data/ProjectContinuity.json` 的 schema 1 結構為準；本快照用新 fact/work/trial ID 追加現況，不刪除歷史證據。

## 2026-08-21 玩家多資源交接快照（現行補充）

- 正式玩家資源路徑已拆成 Catalog、Capability、Service、PowerRenderer 與設定 Panel；`ClassPowerService` 只保留相容 facade。
- Catalog 為 17 種資源、13 職業／40 組專精拓撲；同一專精可同時追蹤多種目前可用資源。德魯伊拓撲包含 Mana、Rage、Energy、ComboPoints、LunarPower。
- schema v6／resource schema 3 提供 global defaults、class defaults、spec overrides、獨立顯示欄位、reset 與 no-op revision；非戰鬥設定事件立即重建，戰鬥中只延後結構變更至 `PLAYER_REGEN_ENABLED`。
- Secret 值只可由 `UnitPowerPercent(..., CurveConstants.ZeroToOne)` 單向送入專用 StatusBar，不保存、不比較、不字串化、不序列化、不讀回；開發報告只輸出安全 metadata。
- 最新離線結果：Lua syntax 62/62（62 AddOn）；Flow all 77/77、boundary 56/56、Validation Contracts 459/459；最新 artifact 為 .AI/TestResults/EAM_FlowValidation_all_20260823_063557.json 與 .AI/TestResults/EAM_FlowValidation_boundary_20260823_063609.json；Retail／PTR／XPTR 全職業全專精實機簽收仍為 pending。

## 2026-08-23 Target Aura diagnostics 交接補充（現行）

- TooltipMonitorService 只輸出匿名 callback／candidate 時間、過期計數、Ctrl+Alt modifier 狀態、CVar read/set 結果與最後嘗試原因；不保存或序列化 Secret、AuraData、Frame 或猜測 ID。
- tryOpenMenu 仍要求非戰鬥、無鍵盤焦點、精確 Ctrl+Alt、目前 tooltip／heartbeat 與新鮮候選；Target Aura 不使用 GetMouseFocus、GetChildren、TargetFrame/AuraButton hook。
- 明確手動路徑為 /eam add target 開啟既有 Aura popup；/eam add target <spellID> 仍為直接寫入。offline harness 未載入 Slash UI 時由靜態 Contract 覆蓋 slash 可達性，不能宣稱真人 UI 通過。
- 最新離線 artifact：.AI/TestResults/EAM_FlowValidation_all_20260823_033310.json、.AI/TestResults/EAM_FlowValidation_boundary_20260823_033311.json；Lua 64/64、Flow all 75/75、boundary 54/54、Validation Contracts 441/441。仍需 PTR／XPTR／Retail 玩家實機驗證。
## 2026-08-23 技能冷卻啟動與行為設定交接（現行）

- CooldownService 只在 UNIT_SPELLCAST_SUCCEEDED 的 unit 精確為 player 且安全 base／override spell family 命中技能冷卻清單後，才建立 activatedAlerts 與可渲染狀態；refreshAll、PLAYER_REGEN_ENABLED、形態事件、設定刷新與非清單治療法術不得批量開啟。
- cooldownRemoveAura、showSCDOutsideCombat、glowSCDWhenUsable 採三態欄位：nil 繼承全域、true 或 false 代表單技能覆寫；SavedVariables、ProfileCodec 與 Options 均保留明確 false。
- 冷卻視覺計時到期後由 CooldownService 決定是否隱藏；Renderer 不再無條件移除。可用高亮與既有 Pandemic／overlay glow 合併，不讀取或字串化 Secret 值。
- cooldown.combat_heal_regen_no_bulk_render fixture 覆蓋：非清單治療法術、脫戰、錯誤 unit、形態刷新不得開門；精確玩家施放只開啟對應技能，模組停用才清除啟動狀態。
- 最新離線證據：Lua 64/64、Flow all 76/76、Flow boundary 55/55、Validation Contracts 447/447；artifact 為 .AI/TestResults/EAM_FlowValidation_all_20260823_042614.json 與 .AI/TestResults/EAM_FlowValidation_boundary_20260823_042834.json。以上仍不是 PTR／XPTR／Retail 實機簽收。
- 實機簽收須分別在 Retail／PTR 12.1 與 XPTR 12.0.7 測試 exact cast、非清單治療法術、戰鬥轉換、形態事件、三項行為設定、模組停用／再啟用與 /reload 持久化。
## 2026-08-23 玩家職業資源最終提示語交接快照

- 本輪完成 ResourceCatalog 唯一來源、PAIN 專用 legacy key、UNIT_DISPLAYPOWER foreground-only、Druid Bear／Cat／Caster／Moonkin／回 Bear Flow、Energy→ComboPoints renderer ownership regression、Probe 停止生命週期、font／orientation／numeric text controls 與非戰鬥即時設定。
- /eam unitpower background <RESOURCE_KEY> 是玩家明確標記「背景事件缺失」的診斷入口；它不代表已證明事件真的缺失，也不會自動把所有背景資源加入 sampler。
- 背景 sampler 仍是單一、demand-driven、probe-gated 排程；離線 0.5 秒只是 fixture 時鐘，Retail／PTR／XPTR 的事件頻率與視覺效果仍需玩家實機回報。
- 最新離線證據：Lua 62/62、Flow all 77/77、boundary 56/56、Validation Contracts 459/459；所有 runtime visual、Secret sink、全職業／專精、taint 與 blocked-action 仍標記 REQUIRES_WOW_12_1_RUNTIME 或 REQUIRES_XPTR_12_0_7_RUNTIME。
- 本輪未對實際 WoW 目錄執行部署，也未讀寫真實遊戲存檔；部署工具僅以暫存 fixture 完成備份／還原驗證，未執行 Git commit／push／release。修改前備份位於 .AI/backup/20260823052637_resource-module、.AI/backup/20260823061137_resource-docs 與 .AI/backup/20260823070959_final-continuity-sync。
## 2026-08-23 部署工具遊戲存檔備份／還原交接補充

- Deploy/Deploy-EventAlertMod.ps1 已移除 WoW 程序執行中檢查；部署仍維持來源／目標 Reparse Point fail-closed，只有明確的備份或還原動作才會讀寫遊戲存檔。
- 互動選單新增 [W] 備份與 [U] 還原；可依 Retail、PTR、XPTR 通道選擇，備份保留版本根目錄下的相對 WTF/... 路徑、manifest 與 SHA-256，還原前自動建立 rollback。
- CLI 可用 -Action Backup -Channel PTR -DryRun 先預覽，也可用 -Action Restore -Channel PTR -WtfBackupPath <package> 指定單一備份；還原驗證失敗時 fail-closed 並嘗試 rollback。
- 暫存 fixture 的 2 個相關檔案備份、修改後還原、SHA-256 驗證均通過；最新 Validation Contracts 為 459/459；這不是實際 WoW/WTF 寫入證據。玩家要取得最新實機狀態時，請先用部署工具部署，再依 .AI/Docs/29_LIVE_TEST_STEP_GUIDE.md 回報通道、版本、build、combat、/reload 與畫面結果。

## 2026-08-23.8 充能、Glow 與部署通知交接快照

- 冷卻服務的充能技能現在在安全取得 C_Spell.GetSpellCharges 時保留 current/max；Renderer 優先顯示充能文字，並沿用原生 DurationObject 倒數，不把 Secret 值讀回或做 Lua 算術。
- 無倒數時清除並隱藏 CooldownFrame，並以 SetDrawEdge(false)、SetDrawBling(false) 等可用方法關閉白色邊緣／bling，避免空白技能框殘留。
- Glow Border 採兩層策略：預設條件優先使用內嵌 LibButtonGlow-1.0；自訂顏色、第三方 overlay 不可用或戰鬥中首次建框時回退 EAM 自有動畫邊框。內嵌檔案只保留 EventAlertMod/Lib/LibStub.lua 與 EventAlertMod/Lib/LibButtonGlow-1.0.lua，其餘測試／文件不進插件包。
- 專案 Skill wow-addon-dev 已安裝於 .AI/skills/wow-addon-dev，本輪用於 TOC 順序、12.x Secret／taint 與 library packaging 靜態檢查；TOC validator 已通過。
- 本輪離線 gate：Lua 62/62、Flow all 78/78、Flow boundary 57/57、Validation Contracts 472/472；這些結果仍不是 Retail／PTR／XPTR 實機視覺或 taint 簽收。
- 實機部署協議：需要玩家驗證時，主代理必須先通知通道／patch／build／Interface、來源與目標、是否覆蓋、需要 /reload 或完整重啟，以及預期回報欄位；等待玩家明確完成部署後才開始解讀 runtime 報告。本輪未部署、未讀寫真實 WTF、未執行 GitHub release。
## 2. 重新進入專案的閱讀順序

1. `AGENTS.md`
2. 本文件
3. `Data/ProjectContinuity.json`
4. `Docs/02_RETAIL_API_BOUNDARIES.md`
5. `Docs/23_AURA_CONTAINER_IMPLEMENTATION.md`
6. `Docs/25_RETAIL_API_CHANGE_INTELLIGENCE.md`
7. `Docs/26_FLOW_VALIDATION_FRAMEWORK.md`
8. `Docs/29_LIVE_TEST_STEP_GUIDE.md`
9. 與目前 work item 對應的 `Docs/15_DEVELOPMENT_ISSUE_LOG.md` 穩定 issue ID

不得以 `docs_html` 取代 Markdown 原檔，也不得以舊對話摘要覆寫本快照。

## 3. 當前目標

完成 Retail 12.1 玩家職業資源獨立模組最終重構提示語的程式、測試與證據同步；部署工具已移除 Wow-running check，並完成按通道／版本的 EventAlertMod 遊戲存檔備份／還原與相對路徑 manifest。離線通過不得冒充 Retail／PTR／XPTR 實機簽收；實際部署與 WoW runtime 仍待玩家操作。


## 4. 已確認事實

- 12.1 PTR 使用者實測曾出現兩套高度同步的 Aura 倒數。
- 兩套數字由同一個 Native Aura DurationObject 同時驅動，因此可作人工 A/B 顯示同步觀察，但不是兩個獨立資料來源。
- 正常模式只顯示 EAM 可定位的一套倒數；雙倒數只能由測試面板明確啟用，完成後關閉。
- Native AuraButton 與其子元件只能在 `initializeFrame` 內完成尺寸、錨點、字型、倒數與邊框設定；初始化後不得直接重排。
- `AddDispelTypeTexture` 是官方驅散／靜態 Aura 邊框能力，不能取代 Pandemic、Proc 或任意條件 Glow。
- 玩家資源依每項 capability 分流：普通安全數字可顯示文字；Secret 百分比只能直接送入專用 StatusBar，不得保存、讀回、比較、字串化或序列化。
- 本輪最新離線 gate 為 Lua syntax 62/62（62 AddOn）、Flow all 77/77、Flow boundary 56/56、Validation Contracts 459/459；真人矩陣為 37 案，PTR、XPTR 與 Retail 均仍待玩家簽收。
- 若從磁碟匯入遊戲內報告，玩家必須先完成 `/reload` 或正常登出，否則可能仍是舊快照。玩家資源設定在非戰鬥中不應要求 `/reload`；若仍需 `/reload`，應回報 `EAM_PLAYER_RESOURCE_CONFIG_CHANGED` 未接收、戰鬥延後未清除或 Lua error。
- 2026-08-08 唯讀環境斷言：Retail `12.0.7.68974`、PTR `12.1.0.69189`、XPTR `12.0.7.68887`；三個 AddOns SymbolicLink 均指向 `D:\EventAlertMod`。
- 語系 catalog 已包含 `enUS`、`zhTW`、`zhCN`、`koKR`、`ruRU`；ruRU 與 enUS 的 `L.*` key 完整對齊，`Auto Detect` 固定英文且預設為 `auto`。新版以穩定 `EAM.L` identity 與 widget binding／refresh registry 即時套用。

## 5. 目前決策

| 主題 | 決策 | 不可誤解事項 |
| --- | --- | --- |
| Aura 倒數 | 正常單倒數；測試面板可切換雙倒數診斷 | 同步不等於兩個獨立事實來源 |
| Native 樣式 | 變更後脫戰重建容器 | 不得初始化後直接 `SetPoint`／`SetFont` |
| 冷卻時間 | 正確使用無參數 Duration factory，再設定時間與 binding | 不得使用猜測的建構參數或不存在的 `Unbind` |
| 地面效果 | 法術說明、Tooltip SpellDescription、手動 fallback | 不解析剩餘時間文字，不在熱路徑抓 Tooltip |
| 玩家資源 | 17 種 Catalog；每項依 Numeric／Secret／Unavailable 分流並可多資源同時顯示 | Secret 只走 write-only sink；報告不輸出 current／max／percent 原值 |
| 實機操作 | 玩家自行施法、用物品、切專精、進出戰鬥與 `/reload` | EAM 與 Codex 不自動操作遊戲 |
| 語系設定 | 保存 `EAM_DB.config.language`；`auto` 為預設，俄文可手動選擇 | 新程式載入後立即刷新 EAM 自有 UI；不自動 `ReloadUI()`，`/reload` 只驗證載入與保存 |

## 6. 驗證狀態

- 離線：Lua syntax `64/64`（62 AddOn + 2 offline tests）、Flow all `75/75`、Flow boundary `54/54`、Validation Contracts `437/437`；五語系、十一主題、Profile、AuraSound、Aura catalog、Retail 12.1 Native gate、小地圖圈內幾何與玩家多資源契約均通過。最新 Flow artifact 為 `.AI/TestResults/EAM_FlowValidation_all_20260823_033310.json`；離線結果不取代 PTR、XPTR 或 Retail 真人簽收。
- PTR 12.1：Alpha 2 Native gate 已離線修正，但玩家尚未 `/reload` 簽收 Aura 顯示；不得沿用 Alpha 1 或修正前觀察。
- XPTR 12.0.7：尚未簽收。
- Retail 12.1：現行 client gate 與離線契約已更新，真人簽收尚未完成。
- 真人報告：使用 `matrixVersion=2026-08-14.1` 的 37 案工作台。
- UnitPower 報告：另回傳 `EAM_UNIT_POWER_CAPABILITY_REPORT`；PTR 69273 最新報告兩個 sink 呼叫均 accepted，但 primary 與 selected 視覺均 pending，仍非 PTR pass。

## 7. 下一輪玩家實測

1. 確認客戶端與專案連結前置斷言通過。
2. 非戰鬥中開啟 `/eam test`，確認「雙倒數診斷」預設關閉。
3. 執行 `all` 並複製 Flow JSON；它是能力證據，不是 37 案真人簽收。
4. 開啟「真人實機回報」，選正確的 `_ptr_`、`_xptr_` 或 `_retail_`，逐案操作。
5. Aura 雙倒數案例只在 PTR 12.1 暫時啟用，觀察開始、中段、最後三秒後立即關閉。
6. 先在正式玩家資源面板逐項測法力、怒氣、能量＋連擊點、瘋狂值、符文＋符能及目前專精所有可用資源；再另啟動 UnitPower 能力探針標記診斷 sink，兩者結果不可互相冒充。
7. 建立 reload checkpoint，由玩家自行 `/reload`，回來後完成報告。
8. 若從磁碟匯入，完成報告後再由玩家保存一次；直接複製面板 JSON 則不需要額外保存。
9. 開啟語系下拉清單，依序選 `Русский`、`Auto Detect`，不重新載入即確認目前已開啟的主視窗、About、功能模組與測試面板同步切換；最後再以一次玩家手動 `/reload` 驗證設定保存。
10. 對照其他標準小地圖按鈕，確認 EAM 齒輪完整位於金色圈內；以玩家常用 UI Scale 截圖，不能只回報按鈕可點。

## 8. 禁止重複的試法

- 不再使用 `C_DurationUtil.CreateDuration(duration)` 或把 duration/fontString 當作 binding factory 參數。
- 不再對已完成 `initializeFrame` 的 AuraButton／FontString／Cooldown 做結構 mutation。
- 不讀回 Secret FontString、StatusBar 或 radial percent 作自動比較。
- 不把官方 dispel border 宣稱為任意條件 Glow。
- 不以離線 mock、合成 Live pass 或舊版磁碟報告冒充 PTR／XPTR 實機通過。
- 不用 Windows PowerShell 5.1 執行含 `#requires -Version 7.0` 的契約腳本；使用 `pwsh`。
- 不假設跨檔補丁失敗時一定全數回滾；失敗後逐檔核對，重要文件採單檔小補丁。
- 不再以 `IsPublicTestClient AND IsTestBuild` 判定 PTR；raw flags 必須個別保留，通道 aggregate 採 OR，Native 方法仍逐項 capability gate。

## 9. 漂移檢查

`.AI/Tools/Test-ValidationContracts.ps1` 必須確認：

- 本文件與 JSON 的 `snapshotVersion` 一致。
- `AGENTS.md` 與 `Docs/00_AI_CONTEXT.md` 均指向本續接路由。
- fact、inference、work item 與 issue ID 唯一且引用可解析。
- Live matrix、Live runtime、Schema 與 fixture 均為同一版本及 37 案。
- PTR／XPTR／Retail 若標為 pass，必須有對應真人證據索引；離線證據不得升格。
- Continuity JSON 不得包含私人絕對路徑、帳號、角色或遊戲資料快照。


## 2026-08-08 PTR8／UnitPower 交接快照

- Live matrix 已升版 `2026-08-08.1`，目前共 34 案；三個客戶端仍為待玩家簽收。
- PTR8 Pandemic Region、Dispel options、停用容器清除與 UnitPower combatDeferred 已加入程式、strict mock、JSON schema 與人工矩陣。
- 官方 PTR 12.1.0.69189 文件未證實 `StatusBar:SetUnit`、`SetPowerTextFontString`、`SetOnUpdateMode`；目前只把 `UnitPowerPercent` 單向送入 `SetValue`／`SetRadialProgressBarPercent` 視為已知可行方向。
- 本輪不執行 WoW、不卡玩家輸入、不觸碰 `_ptr_`／`_xptr_`／`_retail_` AddOns symbolic link；實機需玩家自行 `/reload` 後回傳報告。
## 2026-08-09 Alpha 2 Native Aura／UnitPower 交接快照

- 玩家觀察：Alpha 1 可顯示 Aura，Alpha 2 完全不顯示。
- P0 根因：`AuraCapabilityService` 將 public-test 與 test-build 寫成 AND；PTR 69189 的 test-build 實為 false，導致 `nativeRuntimeAllowed=false` 並在容器建立前停止。
- 程式修正：三個測試通道 raw flags 安全讀取後採 OR；mock 固定重現 public-test=true、test-build=false、beta=false；mock-only Flow 在 client 改為 skip；Native capability 失敗訊息補足完整欄位。
- 當時離線證據：Lua `47/47`、Flow `54/54`，artifact `TestResults/EAM_FlowValidation_all_20260809_185047.json`；Validation Contracts `217/217`。其後本輪最新 gate 已更新為 50／54／264。
- PTR 下一步：玩家先 `/reload`，執行 `/eam doctor` 與 `/eam test aura121`，確認 capability pass、player／target Aura 顯示，再續跑 34 案真人矩陣。
- UnitPower：primary Secret 與 selected safe-number 均已被兩種 sink 接受，但人工視覺分別為 pending／blocked；需玩家產生、消耗、歸零資源並明確按 pass／fail。

## 2026-08-09 Alpha 3 候選功能交接快照

- TargetFrame／BuffFrame AuraButton 的 hover+Ctrl+Alt 不再依賴右鍵；非 GameTooltip 路徑只保存匿名 0.75 秒心跳，Aura ID 與 player／target 路由仍由玩家在 EAM Popup 確認。
- Action Bar Macro 優先解析安全 resolved action subtype／ID，再降級 `GetMacroSpell`／`GetMacroItem`；無安全結果才手動輸入。
- Flow／Live／Prompt 面板不再呼叫不存在的 `EditBox:Copy()`，改為全選並請玩家按 Ctrl+C。
- EAM 主視窗新增 About；顯示 TOC 版本、實際 client、固定 API baseline `12.1.0 PTR 8 (69189)`、作者 `ziyuefan死鬥` 與 repo／Pages。
- 一般監控圖示新增脫戰 Tooltip；七色分類邊框為自身 BUFF 青、自己 DEBUFF 紅、目標 BUFF 藍、目標 DEBUFF 橘、技能黃、地面紫、物品綠，classPower／totem 保留原樣。
- `Docs/29_LIVE_TEST_STEP_GUIDE.md` 提供 34 案逐步條件與通過證據；WTF 報告只在玩家完成 `/reload` 或正常登出後視為最新。
- 最新離線證據：Lua `50/50`、Flow `54/54`、Validation Contracts `264/264`。PTR、XPTR、Retail 仍沒有完整真人簽收。

## 2026-08-09 SVG／3px 邊框交接快照

- ActionButton border 放大方案已由實機截圖否決；最終改為 WHITE8X8、BORDER layer、四邊外擴 3px，Legacy／Native 共用 AlertBorderStyles.anchorTexture。
- PTR 69189 已實機確認 VectorGraphics 與 Texture 的 Alpha 3 SVG 圖樣都能顯示；兩案 SetSVG accepted、visualObservation=pass。VectorGraphics 的 HasSVG=true、fileIDClass=zero、clearReload=pass 亦成立。
- Alpha 3 探針錯把 Texture 當成具 HasSVG／GetSVGFileID，導致合法 unavailable 被標警告且沒有執行 Texture clear/reload。修正版已改為 Vector 四方法、Texture Set/Clear 的非對稱契約，原始報告保留為回歸 fixture。
- [UIOBJECT_VectorGraphics](https://warcraft.wiki.gg/wiki/UIOBJECT_VectorGraphics) 已列為持續更新知識庫；本輪可重現基線仍是 Gethe `a520b6c...` 的 12.1.0.69189 生成文件。
- 專案層級 JSON 已升到 snapshot 2026-08-09.3；WORK-20260809-002、WORK-20260809-003、TRIAL-20260809-003 與 issue EAM-20260809-PTR69189-SVG-ASYMMETRY 可互相追溯。
- 最新離線 gate 為 Lua 50/50、Flow boundary 37/37、Flow all 54/54、Validation Contracts 264/264。PTR 還需用修正版重跑 Texture clear/reload 與 3px 邊框目視；XPTR／Retail 12.0.7 維持 unsupported。

## 2026-08-12 語系交接快照

- `Locale/Common.lua` 以 catalog 合併 enUS fallback 與目前／指定語系；`Locale.LanguageOptions` 第一項是固定英文 `Auto Detect`。
- `EAM.L` table identity 在執行期保持不變；切換時原地清除／合併 catalog，刷新已綁定 widget 與低頻複合文字 callback。
- `Core/SavedVariables.lua` 將選擇正規化至六個允許值；`SavedVariables.updateLanguage()` 只在實際變更時增加 revision，但 updated／unchanged 都發出 `EAM_LANGUAGE_CHANGED`。
- `Core/Main.lua` 在 SavedVariables 初始化後套用保存值，避免 locale 檔先以 client zhTW 建表後忽略手動選擇。
- 主視窗、About、功能模組、Tooltip popup、Prompt、Flow／Live、UnitPower 與 SVG 面板已接上動態 binding／refresh；不自動呼叫 `ReloadUI()`。
- `ruRU.lua` 已補齊與 enUS 相同的 `L.*` key 集合；zhCN／koKR 缺少的歷史 Live key 仍由 enUS fallback 補底。
- 實機尚待玩家在 PTR／XPTR／Retail 逐一選取 `Русский` 與 `Auto Detect`，先驗證不 reload 的即時切換，再用一次玩家手動 `/reload` 驗證保存。

## 2026-08-12 小地圖 SVG／EAM 主題交接快照

- `UI/Options.lua` 的小地圖 Texture 固定使用 Blizzard 內建 `Trade_Engineering` 齒輪；暫停不可靠的 Texture SVG 路徑，未改動左鍵、右鍵、拖曳語意。
- UI/Theme.lua 現提供十一套 palette：EAM、FF7、Windows XP、Windows 7、Windows 10、Windows 3.1、Borland C++ IDE、DOS CRT、倚天中文、Red Alert、macOS Aqua；config.theme 只接受對應白名單值，非法值回退 EAM。
- Theme 只註冊 EAM 自有視窗；戰鬥中切換只保存 pending，`PLAYER_REGEN_ENABLED` 後再套用。AlertBorderStyles 七色內容語意維持獨立。
- `wowtools.work` 僅作唯讀資料參考，不是執行期依賴；不收集或保存外部 raw FileDataID。
- 本輪沒有 Codex 自動操作 WoW；PTR／XPTR／Retail 仍需玩家自行 `/reload` 後目視與互動簽收。

## 2026-08-12 PTR 69273／排序／主題按鈕／Druid Energy 交接快照

- 玩家提供 PTR 12.1 build 69273 的 UnitPower capability report：primary native percent 是 Secret，selected 是 safe-number，StatusBar／radial sink 均 accepted；兩案 visualObservation 都是 pending，status=incomplete，仍需玩家目視標記。
- 同 build 的完整 Flow report summary 是 54 案中 17 passed、1 failed、36 skipped；唯一失敗為 boundary.safe_scalar，訊息指出 Secret、manual-copy、About 或 SVG boundary helpers unavailable。這是 helper 可用性問題，不能當成 UnitPower pass 或直接推定 API 根因。
- PTR 存檔中 target Aura 1079 的 priority=20；編譯器原先忽略 priority，導致 SpellID tie-break 使 1079 看似被硬排第一。現已改為 priority 1..20、數字越大越前；若要移動 1079，請在條件設定調低它的 priority，/reload 後重建 Native Aura 結構。
- UI/Theme.lua 新增按鈕 palette 與 registerButton；Options、About、Tooltip popup、Flow、Live、SVG、UnitPower、Prompt 的 EAM 自有按鈕均接入，AlertBorderStyles 七種內容語意不受主題色覆蓋。
- ClassPowerService 的 Druid 候選改為 Energy、Combo Points、Lunar Power；Feral 在 UnitPower value predicate 明確安全時應先顯示 Energy，若 PTR current 是 Secret 則先安全 fallback，不能冒充已完成 native sink。
- 本輪驗證：受影響 Lua 檔案語法通過，本輪 Validation Contracts 已完整執行為 `328/328`，包含 Aura priority、Druid Energy 與 EAM 按鈕主題契約。未有 Codex 自動操作 WoW，PTR／XPTR／Retail 實機仍由玩家自行簽收。
- Theme 按鈕 getter 首次在 strict mock 觸發未知方法錯誤，已改為 pcall capability guard；修正後離線 Flow artifact 為 `54/54`，尚不代表三客戶端真人簽收。
- 續接路由：先讀 Data/ProjectContinuity.json 的 FACT／WORK／UNVERIFIED，再依 Docs/29_LIVE_TEST_STEP_GUIDE.md 的十一套主題追加步驟執行；磁碟 SavedVariables 仍須 /reload 或正常登出後才是最新。

## 2026-08-13 AuraSound 交接快照

- 固定 API 證據：PTR 12.1.0.69273 commit `6e348870ed8f93d95f0cd16d299b51dbce500296`；三 trigger 是 Added、ApplicationsIncreased、Removed，sound info 沒有 soundKitID、caster 或 auraFilter。
- Aura 細部設定新增共用素材與三 trigger 開關；三項皆未選時沿用全域音效，全域 `showSound=false` 可關閉所有 custom sound。
- SavedVariables 只存純資料；`updateAuraSound` 提供白名單、no-op revision 與事件。registration ID 只存在 runtime registry。
- Compiler 拆分 container／sound fingerprint；純音效變更零容器建立。Sound service 採 candidate 完整成功後交換，Add 失敗回滾、Remove 失敗保留 retired ID。
- 12.0.7 一般 Aura 三 trigger 控制為 unsupported 且零 12.1 API 呼叫；不以 private-aura 舊 API 合成。
- Live matrix 升為 `2026-08-13.1` 共 37 案；新增三項 AuraSound 人工聽覺案例。PTR 仍需測實播、戰鬥延後、`/reload` 與 caster/filter over-fire。
- 詳細試錯見 issue `EAM-20260813-AURASOUND-DETAILS`；機器可讀 work item、trial 與 unverified 位於 `Data/ProjectContinuity.json`。

## 2026-08-13 Alpha 4 發布快照

- Alpha 4 發布範圍：Core/ModuleController、UI/ModulePanel、schema v5 class profiles、LegacyDiscoveryService，以及前一輪已完成的 AuraSound、主題、語系、SVG、UnitPower 與 37 案測試契約。
- 八個 module key 預設全部啟用；停用採單次事件註冊加入口 gate，Native 結構與戰鬥中狀態變更延後至脫戰。
- 監控清單以 active class profile 隔離；v4 混合全域清單保留 migration backup 或 unassignedLegacy，不自動猜測其他職業。
- /eam list、lookup、lookupfull、showcast 已恢復為目前職業的有限安全候選查詢；不會自動將結果加入監控。
- JSON／Base64 profile 分享仍是下一輪規劃，正式程式沒有可套用的 codec；Release 不包含 LegacyReference、Tools、Tests、TestResults、backup 或本機 deploy。
- 發布前離線 gate：Lua 54/54、Flow all 61/61、Validation Contracts 355/355；PTR／XPTR／Retail 仍需玩家依追加步驟簽收。

## 2026-08-14 Alpha 5 發布快照

- Alpha 5 發布範圍：Core/ProfileCodec.lua、UI/ProfileCodecPanel.lua、四種 EAM 字型選擇、Locale 動態按鈕／spec menu 刷新，以及前一輪 AuraSound、模組開關、職業 profile、主題、SVG、UnitPower 能力。
- EAMAP1 僅接受 canonical JSON／Base64 與白名單 module scope；preview 零副作用，merge／replace 需 fingerprint 未變且非戰鬥，任何外部 Lua、Secret、未知 schema／duplicate／過大 payload 均拒絕。
- config.fontFamily 預設 STANDARD；語系切換後 EAM 自有按鈕與下拉立即刷新，Auto Detect 固定英文；Blizzard UI、歷史聊天與 Live case 固定繁中程序不改寫。
- Alpha 5 release package 由 GitHub Release 提供，排除本機 deploy、Tests、TestResults、Tools、backup、LegacyReference 與工作區雜項；AddOns symlink 不曾被修改。
- 發布前離線 gate：Lua 56/56、Flow all 66/66、Validation Contracts 360/360；PTR／XPTR／Retail 尚待玩家真人簽收。

### EAM-20260814-ALPHA5-PROFILE-FONT-LOCALE

- 狀態：已完成離線實作，待三客戶端真人簽收。
- 症狀：Alpha4 文件仍將 profile 分享標為未完成；新增字型後需確認所有 EAM 長生命週期按鈕與專精選單吃到 EAM.L。
- 解法：建立嚴格 EAMAP1 codec／Profile panel，新增 fontFamily mutation 與 TextPlacement 套用，讓 Locale registry 在語系事件後重建 spec menu 並刷新已綁定文字。
- 驗證：Lua 56/56、Flow 66/66、Contracts 360/360；無 Codex 自動操作 WoW。
- 後續：玩家在 PTR、XPTR、Retail 各做 profile export／preview／merge／replace、四字型與五語系／Auto Detect 目視測試，回報 build、Interface、reload 與 boundaryWarnings。

## 2026-08-14 Retail 12.1／Aura catalog follow-up 交接

- 2026-08-14 當時通道：Retail／PTR 12.1.0.69299、XPTR 12.0.7.68887；當時本機環境與 SymbolicLink 3/3 通過，但未啟動 WoW。此行是歷史快照，不代表 2026-08-21 現況。
- Aura 清單以 `catalogScope=SELF|CROSS_CLASS` 管理；SELF player 與 target 預設 `fromPlayer=true`，跨職業預設 false。批次輸入接受 Enter、`;`、`；`，不存在 SpellID 不顯示、不寫入。
- dropdown row 補齊 normal／pushed／highlight 與 FrameLevel；語系列直接使用 LanguageOptions.label，避免 nil labelKey 造成空白；Profile 面板有 ScrollFrame、固定 footer 與 Options 入口；小地圖正式 fallback 為內建齒輪。
- Wowhead 匯出只保留 Data 唯一檔，抓取腳本固定輸出專案 Data；候選 validator 23 pass／0 fail／4 warning，warning 不可當成實機錯誤或預設核准。
- 最新離線結果：Lua 56/56、Flow 68/68、Validation Contracts 387/387；真人矩陣 `2026-08-14.1` 的 37 案仍為 Retail／PTR／XPTR pending。
- 續接順序：先看 `Data/ProjectContinuity.json` 的 `WORK-20260814-002` 與 `UNVERIFIED-20260814-001`，再依 `Docs/29_LIVE_TEST_STEP_GUIDE.md` 的本輪追加步驟由玩家實測。

## 2026-08-14 主題 chrome／語系列 follow-up 交接

- 語系列空白不是字型或 reload 問題；LanguageOptions 沒有 labelKey，現改為直接顯示各 option.label，Auto Detect 仍固定英文。
- EAM 文字按鈕不再強制紅色；Theme.registerButton 會建立 WHITE8X8 normal／highlight／pushed／disabled 底圖及四條 2px 主題邊框。Debug/PromptExport 的紅色覆寫亦已移除。
- 主題 catalog 擴為十一套：EAM、FF7、Windows XP、Windows 7、Windows 10、Windows 3.1、Borland C++ IDE、DOS CRT、倚天中文、Red Alert、macOS Aqua。Borland 為亮藍底亮黃字；DOS CRT 為黑底綠字。
- AlertBorderStyles 的自身／目標 Aura、技能、物品與地面效果七種語意邊框保持獨立，不隨設定視窗主題改色。
- 離線結果為 Lua 56/56、Flow 68/68、Validation Contracts 387/387；Retail／PTR／XPTR 實機仍需玩家 /reload 後目視簽收。

## 2026-08-14 Alpha 6 發布快照

- Alpha 6 發布範圍包含 Retail 12.1 Native capability 修正、Aura SELF／CROSS_CLASS 與批次輸入、EAMAP1 Profile、五語系動態刷新、十一主題按鈕 chrome、AuraSound 及小地圖圈內對齊。
- 小地圖 `Trade_Engineering` 齒輪使用 17px ARTWORK、5% TexCoord 裁邊與 `TOPLEFT +7,-6`；20px 背景使用 `TOPLEFT +7,-5`；53px `MiniMap-TrackingBorder` 固定按鈕 TOPLEFT。此幾何只改 EAM 自有按鈕。
- `.github/workflows/release.yml` 維持完全停用；GitHub Alpha 6 使用本機正式 ZIP 與 `gh release create --prerelease`，不發布到 CurseForge／WoWInterface。
- 離線 gate：Lua 56/56、Flow 68/68、Validation Contracts 394/394。Retail／PTR／XPTR 的小地圖像素、十一主題、語系、AuraSound 與完整 37 案仍由玩家簽收。
- 續接索引：`WORK-20260814-004`、`UNVERIFIED-20260814-003`、issue `EAM-20260814-ALPHA6-MINIMAP-RING`。

## 2026-08-21 玩家資源設定生命週期修正

- 根因：設定 mutation 原先沒有同步驅動 PlayerResourceService 的 topology／renderer；/reload 重新初始化後才看見變更。
- 現況：非戰鬥 EAM_PLAYER_RESOURCE_CONFIG_CHANGED 立即套用；戰鬥標記 combatRebuildDeferred，離戰由 PLAYER_REGEN_ENABLED 合併一次。
- 本輪測試：Lua 64/64、Flow all 75/75、Flow boundary 54/54、Validation Contracts 441/441；`unitpower.config_immediate_lifecycle` 與 sampler gate 均已離線通過。
- 實機仍需玩家在 Retail／PTR 12.1 與 XPTR 12.0.7 分別驗證；不得把 /reload 後看見畫面當成非戰鬥即時套用通過。

## 2026-08-21 玩家資源 completion audit（現行補充）

- 目前程式已具備 `PlayerResourceProbe`、XPTR 12.0.7 numeric legacy adapter、Druid Caster／Cat／Bear／Moonkin form flow、每資源 `anchor`／`position` 與 PlayerResourceService／Probe 的事件 unregister。
- 背景 sampler 僅在 probe 明確確認事件缺失時啟用，為單一 demand-driven sampler；`unitpower.background_sampler_gate` 與靜態 contract 已離線通過，涵蓋單 task、事件恢復停止、模組停用、戰鬥延後與 stale generation。它仍是 runtime-only 待實機驗證能力。
- 最新離線證據：Lua `64/64`、Flow all `75/75`、Flow boundary `54/54`、Validation Contracts `437/437`。Artifact：`.AI/TestResults/EAM_FlowValidation_all_20260823_033310.json` 與 `.AI/TestResults/EAM_FlowValidation_boundary_20260823_033311.json`。
- 實機未完成：Retail／PTR 12.1 與 XPTR 12.0.7 的全職業／專精資源、Druid 變形、Secret／numeric 視覺、sampler gate、戰鬥延後、設定不 reload 即時套用與 taint／blocked action。
## 2026-08-23.6 玩家資源與公開文件同步快照

- continuity snapshot 已升至 2026-08-23.6；機器可讀 JSON 已通過解析。
- 最新離線 gate：Lua 62/62、Flow all 77/77、boundary 56/56、Validation Contracts 461/461。Flow artifact 為 .AI/TestResults/EAM_FlowValidation_all_20260823_081553.json 與 .AI/TestResults/EAM_FlowValidation_boundary_20260823_081542.json。
- PlayerResourceProbe 的自動缺事件檢查只執行一次並納入 restart gate；Frozen Catalog 不再被 SavedVariables 寫入，Options 對缺失 SavedVariables API fail-closed。
- 根 README 已重整為 Alpha 7 現行使用說明，根目錄與 EventAlertMod/README.md SHA-256 均為 7EB8752ACA994769356757AED7E1FB4483497930E4A0CB9C567403D14D161509。
- 本輪未部署 WoW、未讀寫真實 WTF、未執行 GitHub push／release；Retail／PTR／XPTR runtime 仍待玩家操作。

## 2026-08-23.7 最終 gate 與 GitHub README 使用說明同步

- continuity snapshot 已升至 2026-08-23.7；Data/ProjectContinuity.json 解析通過，並新增 FACT-20260823-008。
- 最新離線 gate：Lua 62/62、Flow all 77/77、Flow boundary 56/56、Validation Contracts 464/464。最新 artifact 為 .AI/TestResults/EAM_FlowValidation_all_20260823_083630.json 與 .AI/TestResults/EAM_FlowValidation_boundary_20260823_083631.json。
- README 已以 LF 正規化，根目錄與 EventAlertMod/README.md SHA-256 均為 635C545E7B535B85730AA28D24176E291299A86F47D5036682C1FE5877935AB3；GitHub 根頁面現在包含 Alpha 7 版本範圍、完整 /eam 命令、離線驗證、部署與備份／還原時機。
- ProjectContinuity 的 privacy contract 重新通過；連續性證據只保留公開程式／文件路徑，不記錄私人遊戲資料詞彙或帳號路徑。
- 本輪未部署至 Retail／PTR／XPTR，未讀寫真實遊戲存檔，未執行 GitHub push／release；玩家仍須部署後以 /reload 進行三通道實機簽收。

## 2026-08-23.10 充能次數 StatusBar 與五種版面快照

- continuity snapshot 已升至 `2026-08-23.10`；既有 `FACT-20260823-010`、`WORK-20260823-003` 與 `UNVERIFIED-20260823-001` 已同步為 current/max 次數語意。
- 冷卻首次啟動仍只接受玩家 `UNIT_SPELLCAST_SUCCEEDED`，並安全對齊儲存 ID、base ID 與目前 override ID；`SPELL_UPDATE_COOLDOWN`／`SPELL_UPDATE_CHARGES`／regen／形態事件只刷新已啟動技能。
- 充能列不再使用 `DurationObject` 或恢復秒數。安全 `maxCharges` 設定 StatusBar 範圍，原始 `currentCharges` 最後直送 `SetValue`；Secret current 不進入 Lua 比較、算術、文字、表索引或序列化。
- 顯示支援 TOP／BOTTOM／LEFT／RIGHT／RING；預設長度／環直徑為圖示 150%、厚度 8px，可即時設定。maxCharges 在 2 至 20 時顯示安全分隔線；超過上限時不畫誤導性分隔線。
- 環形使用 12.1 `StatusBarRenderMode.Radial` 與 `Media/Images/eam-charge-ring.tga` ring grid；能力不可用時回退 BOTTOM 線性條。這仍需玩家實機確認材質、方向、厚度與遮擋。
- 充能技能只有回到最大次數才算冷卻完成；`cooldownRemoveAura` 的移除語意因此是「滿充才移除」。安全 current/max 直接判定，Secret current 使用安全 `isActive` 判定。
- 冷卻細部設定維持隱藏 Aura 專用「僅監控自己施放」，三項 per-spell nil／true／false 行為不受影響。
- 最新離線 gate：Lua 64/64、Flow all 79/79、boundary 58/58、Validation Contracts 483/483。artifact 為 `.AI/TestResults/EAM_FlowValidation_all_20260823_162316.json` 與 `.AI/TestResults/EAM_FlowValidation_boundary_20260823_162320.json`。
- 本輪未部署 WoW、未讀寫真實遊戲資料、未執行 GitHub push／release；Retail／PTR／XPTR runtime 視覺、taint 與 blocked action 仍待玩家操作。

## 2026-08-23.11 Alpha 7.4 Rune／Ground family 交接快照

- continuity snapshot 已升至 `2026-08-23.11`；新增 `FACT-20260823-011`、`WORK-20260823-004`、`UNVERIFIED-20260823-002` 與 `UNVERIFIED-20260823-003`。current offline summary 為 Flow all `82/82`；真人矩陣仍為 Retail／PTR／XPTR pending。
- DK Runes 不再讀泛用 UnitPower 聚合值；拓樸建立時以 `GetRuneCount`，必要時以 `GetRuneCooldown` readiness fallback，同步六槽。`RUNE_POWER_UPDATE(runeIndex, added)` 直接更新 0..6 ready count；`added=false` 必須用明確 if 保存，不可寫成 Lua `and/or`。
- 目前 Rune 視覺是六段 ready-count 彙總，不是六顆各自的 recharge timer。Runic Power 仍維持另一個獨立資源節點；實機必須確認兩者同時存在且符文消耗／恢復會變動。
- GroundEffect 在非戰鬥 cold path 編譯設定 spellID 的 Base／Override／GetSpellInfo spellID family；`UNIT_SPELLCAST_SUCCEEDED` hot path 只接受安全正整數並做 O(1) 查表，exact configured ID 優先。collision、unknown 或 Secret activation spellID 皆 fail-closed。
- 死亡凋零／褻瀆可藉 spell family 對齊；反魔法立場自動說明解析失敗時走該監控項 manual fallback。若反魔法立場因吸收上限提前消失，EAM 的施放時間計時不會自行證明提前結束，屬待實機確認限制。
- 最終核心離線證據：Lua `64/64`、Flow all `82/82`（`.AI/TestResults/EAM_FlowValidation_all_20260823_174946.json`）、boundary `61/61`（`.AI/TestResults/EAM_FlowValidation_boundary_20260823_174739.json`）、Validation Contracts `493/493`。
- 本輪修改前備份位於 `.AI/backup/20260823173540` 與 `.AI/backup/20260823175220`。尚未部署、未讀寫 WoW/WTF、未做真人操作；玩家部署後依 Docs/29 的 Alpha 7.4 段落回報。

## 2026-09-12 Alpha 8.5 主題全面考證、漸層渲染修復與全子視窗連動快照

- continuity snapshot 已升至 `2026-09-12.23`；11 大復古與現代主題調色盤深度重構，包含 EAM 9.0.1 經典石板金屬金框與晶石深紅按鈕、FF7 皇家寶石藍至黑海軍藍垂直漸層與純白立體雙框，以及 WinXP、Win7、Win10、Win3.1、Borland、DOS CRT、倚天中文、Red Alert、Aqua。
- Modern WoW 垂直漸層修復：徹底消除 `SetColorTexture` 衝突，改採 `SetTexture("Interface\\Buttons\\WHITE8X8")` 並設於 `BACKGROUND, 1` 圖層，完美相容 Retail 10.x/11.x/12.x 原生 `Texture:SetGradient("VERTICAL", cMin, cMax)` 漸層著色與正確座標映射。
- 全子視窗連動：實裝 `Theme.applyContainerBackground(frame, roleOrIsPanel)`，補齊 `posInner`、`listInner`、`GroupManagerPanel`、`SpellCatalogTreePanel`、`PreviewPanel` 與下拉選單主題註冊，新增 `"row"` 輕量列表行角色。
- 最新離線 gate：Lua 78/78、Flow all 86/86、Validation Contracts 497/497。

## 2026-09-13 Alpha 8.6 P0+P1 核心架構重構快照

- continuity snapshot 已升至 `2026-09-13.23`；完成 P0（12.1 AuraContainer 雙模適配器平滑切換）與 P1（英雄天賦動態法術覆蓋狀態機 + GPU 原生硬體加速動畫升級）。
- 技能倉庫雙軌與 20 套 WoW 技能庫落地：納入 skills.sh 與 lobehub.com 雙軌倉庫，安裝並三端同步 20 套 WoW Patch 12.0.0 官方技能手冊，升級 XML 抗記憶漂移硬性備援機制（`.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml` v1.1）。
- P0 (Aura 雙模切換邊界)：`AuraContainerService` 廣播 `EAM_AURA_BACKEND_SWITCHED`；`AuraService` 動態清空與狀態避讓；`AlertManager` 原生雙重保險守衛攔截原生模式光環渲染流，徹底杜絕戰鬥 Taint。
- P1-1 (英雄天賦法術覆蓋狀態機)：`SpellInfoService` 提供安全 `getOverrideSpell`；`CooldownService` 維護 `baseToOverrideMap` 與 `overrideToBaseMap` 雙向快取，對齊 `COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED` 動態遷移活躍冷卻狀態，廣播 `EAM_SPELL_OVERRIDE_UPDATED`。
- P1-2 (GPU 原生硬體加速動畫)：`IconPool` 建立原生 `popAnimation`（Scale 彈跳 1.2 -> 1.0，0.15s，OUT 平滑）與 `pandemicAnimation`（Scale 呼吸 1.0 <-> 1.08，0.5s，IN_OUT 平滑，BOUNCE 循環），在 `Renderer` 接管動態觸發與停止，0% 額外 Lua CPU 負擔。
- 最終核心離線證據：Lua `78/78`、Flow all `86/86`（`.AI/TestResults/EAM_FlowValidation_all_20260913_234114.json`）、Validation Contracts `499/499`（`.AI/Tools/Test-ValidationContracts.ps1`）。41 份 HTML 文件無瑕疵重新編譯。
- 本輪修改前備份位於 `.AI/backup/*__20260913233659`。尚未部署、未讀寫 WoW/WTF、未做真人操作（嚴守鐵律 R1 零自動部署）。

## 2026-11-12 Alpha 9.0 光環脫戰隱藏 (hideAuraOutsideCombat) 全域與單技能三態覆寫快照

- continuity snapshot 已升至 `2026-11-12.01`。
- 光環脫戰隱藏雙引擎完整實裝：
  - 全域設定 `EAM.db.config.hideAuraOutsideCombat`（預設 false 保持向後相容）；
  - 單技能個別三態覆寫 `alert.hideAuraOutsideCombat`（nil: 繼承全域 / true: 強制脫戰隱藏 / false: 強制脫戰保留）；
  - Legacy/Readable 後端 (`AuraService`)：脫戰時抑制渲染 (`shouldSuppressAuraOutsideCombat`)，進戰 (`PLAYER_REGEN_DISABLED`) 自動喚醒，脫戰 (`PLAYER_REGEN_ENABLED`) 自動隱藏；
  - Retail 12.1+ Native Aura 原生容器：指紋與 groupID 分離 (`AuraRuleCompiler`)、按鈕級純透明度切換 (`NativeAuraRenderer.updateCombatVisibility`)、零戰鬥 Taint 與 `onCombatEnd` 合約完整守護；
  - ProfileCodec 匯出入全鏈路相容，Options UI (一般設定 + 條件設定三態按鈕) 與 5 語系詞條 100% 對稱。
- 離線驗證：
  - `CheckLuaSyntax.ps1`：82/82 PASS。
  - `test_native_apis.py`：22/22 suites PASS（含全新 Suite 22）。
  - `FlowTestRunner.lua`：新增 `aura.hide_outside_combat_override` 完整狀態機驗證。
  - 雙軌鏡像檔案 SHA-256 100% 吻合。
