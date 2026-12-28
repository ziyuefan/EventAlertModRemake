---
name: eam-curseforge-publisher
description: >-
  CurseForge 安全發布與版本管理技能。涵蓋 Deploy/Upload-CurseForge.ps1、Markdown 版本日誌上傳、Cloudflare WAF 穿透、MIME 規範、Game Version ID 對齊、DPAPI 記憶體防護與 DryRun 模擬。
---

# EAM CurseForge Publisher (CurseForge 安全發布技能)

本技能封裝 EventAlertMod 發布至 CurseForge 官方 AddOn 平台的標準化全流程。

## 1. 核心發布指令

```powershell
# 1. 詢問模式 (對話式逐步確認發布)
pwsh -NoProfile -File .\Deploy\Upload-CurseForge.ps1

# 2. Dry-Run 模擬驗證 (全真負載檢驗但不實際發送請求)
pwsh -NoProfile -File .\Deploy\Upload-CurseForge.ps1 -DryRun -NonInteractive -ReleaseType alpha -DisplayName "EventAlertMod Retail 12.1.7 & Forever 1.60.1 Alpha 9.2" -ZipPath "Dist\EventAlertMod_MN_Forever_*.zip" -ReleaseNotesPath "Dist\RELEASE_NOTES_Alpha_9.2.md"

# 3. 非互動式自動化發布 (適用於 CI/CD 與腳本調用)
pwsh -NoProfile -File .\Deploy\Upload-CurseForge.ps1 -NonInteractive -ReleaseType alpha -DisplayName "EventAlertMod Retail 12.1.7 & Forever 1.60.1 Alpha 9.2" -ZipPath "Dist\EventAlertMod_MN_Forever_*.zip" -ReleaseNotesPath "Dist\RELEASE_NOTES_Alpha_9.2.md"
```

## 2. 核心規範與安全防護

- **Markdown 版本說明支援 (`changelogType = "markdown"`)**：
  - API Payload 之 `changelogType` 必須為 `markdown`。
  - 版本說明內容由 `eam-release-changelog-curator` 策展，**嚴格 100% 排除任何 AI 治理描述**，專注於玩家實機功能與修復。
- **Cloudflare WAF 穿透**：
  - 強制帶上 `User-Agent: BigWigs/Packager` 標頭，並優先調用 Windows 原生 `curl.exe`。
- **MIME 規範**：
  - `metadata` 宣告為 `application/json`，`file` 宣告為 `application/zip`。
- **版本代碼對齊 (Game Version ID)**：
  - Retail 12.1.0 對應官方 ID `16519`。
- **Windows DPAPI 機密雙重防護**：
  - API Token 100% 保存在本地 `API_TOKEN.SEC` 二進位加密檔中，透過 Windows DPAPI 瞬時解密。
  - 終端機日誌自動遮蔽 Token 長度與字元，絕對禁止輸出至控制台、提交至 Git 或納入 ZIP 發布包。

## 3. CurseForge 專案首頁描述檔 (CURSEFORGE-DESCRIPTION.md) 規範

- **無首頁更新 API 之邊界**：CurseForge 官方 Upload API 僅支援發布檔案與 Release Notes Changelog 更新，不提供更新專案首頁 Description 的公開 REST API。
- **來源基準與排版標準**：
  - **嚴格以專案根目錄 `README.md` 為基準**：專案首頁描述必須是「全專案完整說明 (Full Addon Description)」，涵蓋頂部徽章、四大優勢對比表、八大模組介紹、現代化功能特性、14 張展示截圖、常用命令對照表（含 `/eam preview`）、Ctrl+Alt 操作指引、完整歷史更新日誌（含最新版折疊區塊）、系統支援邊界與外部連結；**嚴禁簡化為單一版本的 Changelog**。
  - **圖片路徑全面對齊 CurseForge CDN**：將 `README.md` 中所有指向 GitHub 的截圖網址（`raw.githubusercontent.com/...`），精準替換為 CurseForge 官方專用 CDN 附件空間網址（`https://media.forgecdn.net/attachments/...`），確保在 CurseForge 網頁呈現時不破圖、不觸發外連防盜鏈警告。
- **每次發布必產出與回報**：
  - 每次執行版本發布或版本整理時，必須同步產出或更新 `Deploy/CURSEFORGE-DESCRIPTION.md`。
  - 發布完成後，在對話中**必須第一時間主動提供該檔案的完整絕對路徑**（包含可點擊之 Markdown 檔案連結：[`Deploy/CURSEFORGE-DESCRIPTION.md`](file:///d:/Project/AGY/EventAlertMod/Deploy/CURSEFORGE-DESCRIPTION.md)），方便少年欸直接開啟複製並貼上至 CurseForge 專案首頁。
- **34 大展示圖片 CDN 映射表 (CurseForge Attachments CDN — 2026-12-28 驗證更新)**：
  - `01_main_options`: `https://media.forgecdn.net/attachments/2520/316/01_main_options-jpg.jpg`
  - `02_spell_list`: `https://media.forgecdn.net/attachments/2520/278/02_spell_list-jpg.jpg`
  - `03_spell_conditions`: `https://media.forgecdn.net/attachments/2520/279/03_spell_conditions-jpg.jpg`
  - `04_live_preview`: `https://media.forgecdn.net/attachments/2520/280/04_live_preview-jpg.jpg`
  - `05_settings_t1_general`: `https://media.forgecdn.net/attachments/2520/281/05_settings_t1_general-jpg.jpg`
  - `06_settings_t2_layout`: `https://media.forgecdn.net/attachments/2520/282/06_settings_t2_layout-jpg.jpg`
  - `07_settings_t3_text`: `https://media.forgecdn.net/attachments/2520/283/07_settings_t3_text-jpg.jpg`
  - `08_settings_t4_cooldown`: `https://media.forgecdn.net/attachments/2520/284/08_settings_t4_cooldown-jpg.jpg`
  - `09_settings_t5_fx`: `https://media.forgecdn.net/attachments/2520/285/09_settings_t5_fx-jpg.jpg`
  - `10_module_toggles`: `https://media.forgecdn.net/attachments/2520/286/10_module_toggles-jpg.jpg`
  - `11_about_panel`: `https://media.forgecdn.net/attachments/2520/287/11_about_panel-jpg.jpg`
  - `12_minimap_context_menu`: `https://media.forgecdn.net/attachments/2520/288/12_minimap_context_menu-jpg.jpg`
  - `13_player_resource`: `https://media.forgecdn.net/attachments/2520/289/13_player_resource-jpg.jpg`
  - `14_player_stat`: `https://media.forgecdn.net/attachments/2520/290/14_player_stat-jpg.jpg`
  - `15_synergy_focus`: `https://media.forgecdn.net/attachments/2520/291/15_synergy_focus-jpg.jpg`
  - `16_group_cap_aura`: `https://media.forgecdn.net/attachments/2520/292/16_group_cap_aura-jpg.jpg`
  - `17_weapon_enchant`: `https://media.forgecdn.net/attachments/2520/293/17_weapon_enchant-jpg.jpg`
  - `18_totem_panel`: `https://media.forgecdn.net/attachments/2520/294/18_totem_panel-jpg.jpg`
  - `19_spell_catalog`: `https://media.forgecdn.net/attachments/2520/295/19_spell_catalog-jpg.jpg`
  - `20_group_manager`: `https://media.forgecdn.net/attachments/2520/296/20_group_manager-jpg.jpg`
  - `21_profile_codec_export`: `https://media.forgecdn.net/attachments/2520/300/21_profile_codec_export-jpg.jpg`
  - `22_invalid_cleanup`: `https://media.forgecdn.net/attachments/2520/301/22_invalid_cleanup-jpg.jpg`
  - `23_hud_spell_cd`: `https://media.forgecdn.net/attachments/2520/302/23_hud_spell_cd-jpg.jpg`
  - `24_hud_player_resource`: `https://media.forgecdn.net/attachments/2520/303/24_hud_player_resource-jpg.jpg`
  - `25_hud_execute_alert`: `https://media.forgecdn.net/attachments/2520/304/25_hud_execute_alert-jpg.jpg`
  - `26_hud_group_cap_aura`: `https://media.forgecdn.net/attachments/2520/305/26_hud_group_cap_aura-jpg.jpg`
  - `27_hud_widgets_showcase`: `https://media.forgecdn.net/attachments/2520/306/27_hud_widgets_showcase-jpg.jpg`
  - `28_debug_center`: `https://media.forgecdn.net/attachments/2520/307/28_debug_center-jpg.jpg`
  - `29_flow_test`: `https://media.forgecdn.net/attachments/2520/308/29_flow_test-jpg.jpg`
  - `30_tooltip_popup`: `https://media.forgecdn.net/attachments/2520/309/30_tooltip_popup-jpg.jpg`
  - `31_dropdown_theme`: `https://media.forgecdn.net/attachments/2520/310/31_dropdown_theme-jpg.jpg`
  - `32_dropdown_sound`: `https://media.forgecdn.net/attachments/2520/311/32_dropdown_sound-jpg.jpg`
  - `33_dropdown_locale`: `https://media.forgecdn.net/attachments/2520/312/33_dropdown_locale-jpg.jpg`
  - `34_context_menu_spell_row`: `https://media.forgecdn.net/attachments/2520/313/34_context_menu_spell_row-jpg.jpg`

## 4. CurseForge 描述檔 HTML 語意化排版規範 (HTML-First Architecture)

- **全量採用語意化 HTML 標籤 (HTML-First)**：
  - `CURSEFORGE-DESCRIPTION.md` 一律採用標準 HTML 標籤結構，嚴禁使用易受解析器破壞之 Markdown 表格（`|---|`）或標題符號（`#`, `##`, `***`, `---`）。
  - 大標題採用 `<h1>`，各章節收合主標題採用 `<h2>`，小節採用 `<h3>`，歷史版次採用 `<h4>`。
  - 分隔線一律採用 `<hr>`，嚴禁使用 Markdown `--` 或 `---`。
- **現代 HTML5 空標籤規範 (Void Elements Standard)**：
  - 嚴格遵循現代 HTML5 規範，空元素一律採用標準單標籤 `<br>`、`<hr>`、`<img>`，**絕不再使用帶有斜線之 XHTML 自閉合簡寫**（如 `<br />`、`<hr />`、`<img ... />`）。
- **表格全面 HTML 化**：
  - 所有展示表格採用標準 `<table>`、`<thead>`、`<tbody>`、`<tr>`、`<th>`、`<td>`。
  - 圖片欄位採用 `<img src="..." width="100%" alt="...">` 自適應寬度，必要時使用 `<td align="center">` 置中。
- **收合與斷行規範 (`<div class="spoiler">`)**：
  - 收合容器統一使用 `<div class="spoiler"> ... </div>`，**嚴禁使用巢狀收合 (Avoid Nested Spoilers)**，一律採單層一級收合架構，以避免 CurseForge WYSIWYG 解析器折疊衝突或樣式崩塌。
  - 外層主章節（如「📜 版本更新歷史」）常駐顯示為 `<h2>`，其下各歷史版次獨立一級收合。
  - 收合標題置於容器外側（如 `<h2>標題</h2>` 或 `<h4>版次</h4>`）。
  - **嚴禁在收合區內使用 `<ul>`、`<ol>`、`<li>` 清單標籤**：CurseForge 的 HTML Sanitizer 會全面剝離 `<li>`，導致清單文字全部黏在同一行；且未閉合的巢狀 `<ul>` 會在解析器中引發嚴重的跨版本標籤吞噬骨牌效應（Cascading Unclosed Tags）。
  - **全面採用文字實體符號與 `<br><br>` 斷行**：
    - 一級條目直接以專屬 Emoji 或數字配合 `<br><br>` 斷行。
    - 二級條目（子項目）一律使用 `&bull;&nbsp;`（實體圓點）配合 `<br><br>` 斷行。
    - 大段落與換行直接使用 `<br><br>`，**不需要刻意包裹 `<p>` 標籤**。
- **行內樣式實體化**：
  - 粗體使用 `<strong>`，代碼使用 `<code>`，箭頭與符號使用實體字符（如 `&rarr;`、`&lt;`、`&gt;`、`&amp;`）。

## 5. CurseForge 後端 Sanitizer 預覽陷阱與標籤剝離生命週期 (The Preview Trap & Server Sanitizer)

- **雙軌生命週期差異（Client Preview vs Server Sanitizer）**：
  - **編輯與即時預覽（Edit Mode & Preview Tab）**：由瀏覽器端純 JavaScript 富文本引擎渲染，未經伺服器端清洗過濾，因此包含 `<li>` 列表或巢狀結構在預覽時看起來「完全正常」，具有高度欺騙性（**預覽陷阱 Preview Trap**）。
  - **儲存與前台公開渲染（Save & Public View Pipeline）**：點擊 Save 儲存後，後端伺服器在持久化或前台公開渲染前，會強制通過一套嚴格但殘缺的 **Server-side HTML Sanitizer（安全過濾清洗器）**。
- **後端 Sanitizer 的兩大破壞行為**：
  1. **無差別剝離 `<li>` 標籤**：Sanitizer 白名單放行 `<ul>`、`<ol>`，但會全面洗掉 `<li>` 與 `</li>`。導致清單內容失去區塊特性，所有條目被瀏覽器直接拼在同一行，排版瞬間擠壓成一大坨文字。
  2. **巢狀 `<ul>` 引發跨版本標籤吞噬骨牌效應（Cascading Unclosed Tags）**：當多層 `<ul>` 缺乏合法的 `<li>` 包裹時，後端解析器與瀏覽器容錯機制在處理 closing tag 時會丟失外層 `</ul>` 與 `</div>`。導致該版本的未閉合容器一路「吞噬」後續所有版次與章節，在公開頁面前台形成深度達 15 層以上的俄羅斯套娃收合，造成底部排版嚴重崩塌！
- **治理鐵則 (Golden Rules)**：
  - **鐵則一：絕不信任 Preview 預覽**：所有 CurseForge 描述檔驗收，必須以「實際儲存後前台公開頁面的真實 DOM」為唯一事實基準。
  - **鐵則二：零 `<ul><ol><li>` 策略**：描述檔收合區徹底杜絕使用 `<ul>`、`<ol>`、`<li>`，一律改用 `&bull;&nbsp;`（實體圓點）配合 `<br /><br />` 實體斷行，保證 100% 穿透後端 Sanitizer，零排版破壞、零跨版本吞噬！



