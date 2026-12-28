#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Build-MiliUIDoc.py
------------------
自動建置奇樂 (MiliUI / WoWbox) 專屬純 HTML 說明頁面 addons_miliui_eventalertmod.html。

奇樂 (MiliUI) 平台特性與防禦性規範：
1. 奇樂後端富文字清道夫（Sanitizer）會將 <table>、<tr>、<td>、<th> 全數過濾清洗為 <p>，
   導致表格排版嚴重走位碎裂。本工具將全表格徹底重構成專屬純 HTML5 卡片與列表排版，
   全篇 0 個 <table> 標籤，永久杜絕被網站後端洗成碎片。
2. 奇樂完整原生支援 <code>、<ul>、<ol>、<li> 標籤：
   - 斜線指令採用四大功能分組，搭配 <code> 高亮與 <ul><li> 結構化清單。
   - 快速操作與安裝指引採用 <ol><li> 步驟有序列表。
   - 歷史更新日誌與特性全面採用語意化 <ul><li>，徹底消除人工 &bull;&nbsp; 模擬符號。
3. 100% 純 HTML5 語法，零 Markdown 語法（網站不支援 Markdown 解析）。
4. 收合語法嚴格遵循奇樂標準：
   <details>
     <summary>點擊展開</summary>
     <div class="details-content">
       <p>
         內容...
       </p>
     </div>
   </details>
5. Void elements 嚴格遵循 HTML5 標準，杜絕 XHTML 自閉合斜線（使用 <br>、<hr>、<img ...>，禁止 <br />、<hr />、<img ... />）。
6. 杜絕非法巢狀 <p><p> 標籤，保證排版完全合規。
"""

import os
import re
import sys

def build_comparison_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>EAM 專為 12.0+ / 12.1+ Retail 正式服與 1.60+ 永恆 / 無限服深度重構，徹底解決傳統法術監控插件沉重、掉幀與報錯污染問題：</p>\n'
        '    <ol>\n'
        '      <li>\n'
        '        <strong>資源佔用與運行效能</strong>\n'
        '        <ul>\n'
        '          <li>⚠️ <strong>傳統法術監控 / 複雜大型插件</strong>：大量背景 OnUpdate 輪詢、吃記憶體、引發戰鬥掉幀。</li>\n'
        '          <li>⚡ <strong>現代重構版 EventAlertMod (EAM)</strong>：純事件驅動架構，全面引入物件池技術（State Pools），消滅 GC 記憶體垃圾。</li>\n'
        '        </ul>\n'
        '      </li>\n'
        '      <li>\n'
        '        <strong>暴雪 12.0+ / 1.60+ 終極安全防護</strong>\n'
        '        <ul>\n'
        '          <li>❌ <strong>傳統法術監控 / 複雜大型插件</strong>：12.0+ / 1.60+ 暴雪引入 Secret Values 後，常常在戰鬥中報錯噴黃字或引發 UI 異常。</li>\n'
        '          <li>🛡️ <strong>現代重構版 EventAlertMod (EAM)</strong>：獨家採用原生 C-Level <code>StatusBar:SetValue</code> 直通渲染技術，絕不觸發 Taint 污染。</li>\n'
        '        </ul>\n'
        '      </li>\n'
        '      <li>\n'
        '        <strong>操作門檻與法術設定</strong>\n'
        '        <ul>\n'
        '          <li>🔄 <strong>傳統法術監控 / 複雜大型插件</strong>：設定繁瑣、需匯入字串：需手動到網站翻找 WA 字串或手寫 Lua 條件判斷。</li>\n'
        '          <li>🎯 <strong>現代重構版 EventAlertMod (EAM)</strong>：直覺易用、秒加監控：滑鼠停在任何技能、光環或物品上按 <strong><code>Ctrl + Alt</code></strong> 一秒加入，無需查 ID。</li>\n'
        '        </ul>\n'
        '      </li>\n'
        '      <li>\n'
        '        <strong>四合一移動速度與飛龍騎術支援</strong>\n'
        '        <ul>\n'
        '          <li>🐢 <strong>傳統法術監控 / 複雜大型插件</strong>：速度顯示不準確：傳統插件無法偵測 10.0+ / 11.0+ / 12.0+ 飛龍騎術的真實衝刺速度。</li>\n'
        '          <li>🏃 <strong>現代重構版 EventAlertMod (EAM)</strong>：業界唯一四合一速度淬鍊：專屬對接 <code>C_PlayerInfo.GetGlidingInfo()</code>，完美支援 <strong>830%~1400%</strong> 動態極速！</li>\n'
        '        </ul>\n'
        '      </li>\n'
        '    </ol>\n'
        '  </div>\n'
        '</details>'
    )

def build_alert_modules_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>EAM 擁有 13 個完全解耦、獨立排版、自由拖曳的專業監控模組：</p>\n'
        '    <ol>\n'
        '      <li>🔮 <strong>自身光環 (Player Buff / Debuff)</strong>：監控自身增益與減益，支援堆疊、吸收盾、脫戰隱藏 (OOC)、自身減益預渲染原生群組 (8~10 槽) 與單位對象篩選 (僅玩家／僅寵物／玩家及寵物)。</li>\n'
        '      <li>🎯 <strong>目標光環 (Target Buff / Debuff)</strong>：精確監控當前目標之光環、控制與 Debuff 狀態，支援匿名探針、施法者名稱 CVar 與單筆極性切換。</li>\n'
        '      <li>⚔️ <strong>跨職業光環 (Cross-Class Auras)</strong>：監控敵方關鍵爆發或隊友重要增益，支援 <code>Ctrl+Alt</code> 快速加入與確認防護。</li>\n'
        '      <li>⏳ <strong>技能冷卻 (Spell Cooldown)</strong>：精確監控技能冷卻與充能層數；支援圓形環狀進度條 (<code>Radial Mode</code>)、框外線性條 (<code>TOP/BOTTOM/LEFT/RIGHT</code>) 與獨立陰影／掃描指針調色盤。</li>\n'
        '      <li>🎒 <strong>物品冷卻 (Item Cooldown)</strong>：飾品、全部 19 個裝備欄位與消耗品冷卻監控，支援多層備援偵測。</li>\n'
        '      <li>🌋 <strong>地面效果 (Ground Effect)</strong>：監控玩家施放的無光環地面範圍技能（如死亡凋零、褻瀆、冰霜之球、反魔法力場），支援天賦法術族群智能對齊。</li>\n'
        '      <li>⚡ <strong>玩家職業資源 (Player Resource)</strong>：支援全 13 職業、40 組專精、17 種資源獨立節點（正式服全職業現代資源；永恆服 60 級經典 9 職業純粹能量：法力、怒氣、能量、5 星連擊點數；獵人寵物快樂度於屬性面板獨立追蹤）。</li>\n'
        '      <li>📊 <strong>角色屬性與吸收量 (Player Stats &amp; Absorbs)</strong>：全方位即時監控角色數值（正式服 18+ 種主副屬性、四合一速度、護甲值與吸收盾；永恆服經典五大魔法抗性、11 大校準公式、精神與法力 5 秒回魔規則 MP5/HP5、全螢幕藍色泛光、防禦 440 免暴、寵物快樂度與獵人遠程屬性等）。</li>\n'
        '      <li>🗡️ <strong>獨立武器臨時附魔 (Weapon Enchant)</strong>：獨立專屬設定面板 (<code>/eam enchant</code>)，監控主手 (16)、副手 (17) 與遠程 (18) 臨時附魔；支援「框外附魔小圖示」防發光遮擋、並排武器介紹＋附魔說明雙重 Tooltip 與獨立拖曳排版。</li>\n'
        '      <li>🗿 <strong>獨立圖騰狀態監控 (Totem)</strong>：獨立專屬設定面板 (<code>/eam totem</code>) 與戰鬥安全預建 HUD，完整相容正式服 <code>DurationObject</code> 與永恆服 <code>GetTotemInfo</code>，支援火／地／水／風四槽位開關、發光、節流音效與 15 秒模擬預覽。</li>\n'
        '      <li>🔗 <strong>聯動焦點監控 (Synergy Focus)</strong>：獨立模組 (<code>/eam synergy</code>)，可將光環、技能 CD、物品 CD、武器附魔、圖騰、資源、屬性、姿態與目標血量等 9 大來源自由配對（每組 0~4 項），支援角落／側邊／外環／燈號細條 4 種顯示模式。</li>\n'
        '      <li>💀 <strong>斬殺與反斬殺警示 (Execute &amp; Reverse Execute)</strong>：透過原生 Step Curve 安全偵測目標高低血量區間 (<code>/eam execute</code>)，支援獨立圖示與全螢幕閃爍。</li>\n'
        '      <li>💚 <strong>隊友定額光環追蹤 (Group Cap Aura)</strong>：鎖定全隊僅限 1~4 個的關鍵友善光環 (<code>/eam groupaura</code>)，如生命之花、癒合禱言、聖光信標、大地之盾，缺額即時高亮提醒。</li>\n'
        '    </ol>\n'
        '  </div>\n'
        '</details>'
    )

def build_visual_experience_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <ul>\n'
        '      <li>📖 <strong>次世代全量法術庫與智慧預設 (Master Spell Catalog)</strong>：內建 5 語系雙版本（Retail 12.1.7 含 DH 噬滅者 1480 / Forever 1.60.1 <code>ForeverCatalog</code>）離線資料庫，支援專精樹展開/收合、一鍵天賦同步與全法術 GameTooltip 說明。</li>\n'
        '      <li>🖱️ <strong>主題連動右鍵選單 (Themed Context Menus)</strong>：全面覆蓋清單列、小地圖、屬性／資源列、群組管理、主設定分類、法術庫樹節點與移動錨點 <code>Shift+右鍵</code>，同步 11 套主題配色並採戰鬥中安全停用防護。</li>\n'
        '      <li>🧹 <strong>兩階段無效法術清理 (Invalid Alert Cleanup)</strong>：各清單新增「清理無效」按鈕，一鍵掃描空白說明或失效 ID 並批次安全移除。</li>\n'
        '      <li>📸 <strong>全螢幕展示截圖攝影棚 (Showcase Studio)</strong>：內建 <code>/eam showcase</code> 9 大零重疊展示場景、8px 洋紅裁切框與 1.30s 自動連拍。</li>\n'
        '      <li>🏷️ <strong>多維戰術群組與標籤管理 (Group Management)</strong>：支援技能多對多標籤歸屬、內建 4 大系統戰術群組（爆發/減傷/控場/地面）與自訂群組、獨立二級管理側窗、戰鬥情境過濾與技能細節視窗下拉複選器。</li>\n'
        '      <li>🎵 <strong>LibSharedMedia-3.0 (SharedMedia) 素材生態全面整合</strong>：動態探測所有第三方 SharedMedia 音效、字型與材質包，支援自適應長清單滑鼠滾輪選單與字型全域 60fps 熱套用（免 /reload 即時生效）。</li>\n'
        '      <li>🐮 <strong>經典奶牛頭位置預覽</strong>：排版模式下以經典奶牛頭圖示 (<code>Spell_Nature_Polymorph_Cow</code>) 清楚標記 8 大告警框架定位。</li>\n'
        '      <li>🖼️ <strong>全模組自訂替代圖示 (Custom Icon Override)</strong>：所有模組均可輸入官方 FileID（例如 <code>132307</code>）或材質路徑，自訂取代預設圖示，並附即時動態預覽方塊與 Wago.tools 查詢指引。</li>\n'
        '      <li>💀 <strong>死亡騎士符文儀表板</strong>：依專精動態切換專屬圖示，內建 6 格微型充能冷卻條（0%..100% 平滑動畫）與 <code>/eam rune</code> 槽位診斷視窗。</li>\n'
        '      <li>⚡ <strong>60fps 全方位即時熱預覽</strong>：調整尺寸、間距、透明度、轉圈動畫、文字大小等，畫面上即時動態響應，非戰鬥不需 <code>/reload</code>。</li>\n'
        '      <li>💬 <strong>全介面控制項懸停提示 (Hover Tooltips)</strong>：所有按鈕、核取方塊、滑桿、編輯框與選單均附帶直觀指引，使用門檻為零。</li>\n'
        '      <li>🎨 <strong>11 套精美主題風格</strong>：EAM 原版經典（石板金框深紅按鈕）、FF7 戰鬥視窗（皇家藍漸層白框）、Windows XP（Luna 藍）、Windows 7（Aero 玻璃）、Windows 10、Windows 3.1（3D 凸面按鈕）、Borland C++ IDE、DOS CRT（P1 磷光綠）、倚天中文、Red Alert（紅色警戒裝甲）、macOS Aqua（果凍膠囊藍）等自由切換，全面支援 Modern WoW 垂直漸層與所有子視窗無縫連動。</li>\n'
        '      <li>\n'
        '        📈 <strong>暴雪原生 CurveObject / ColorCurveObject 曲線架構全面接入</strong>：\n'
        '        <ul>\n'
        '          <li><strong>能量/資源條動態色彩曲線染色</strong>：消耗型與累積型資源自動以三色階動態染色（警戒深紅 ➜ 預警金黃 ➜ 專職代表色），完美相容 12.0+ <code>UnitPowerPercent</code> 原生硬體級渲染。</li>\n'
        '          <li><strong>階梯閥門曲線 (Step Gate Curve)</strong>：透過二元階梯函數安全穿透受保護秘密值，實現精確斬殺與警戒，零報錯零 Taint。</li>\n'
        '          <li><strong>SecondsFormatter 自適應精度曲線</strong>：時間倒數文字依剩餘秒數平滑切換精度（長時間整數，關鍵 &lt;= 5 秒小數點），零 GC 負擔。</li>\n'
        '          <li><strong>非線性冷卻進度曲線</strong>：支援線性均勻 (Linear)、三次加速衝刺 (Cubic) 與餘弦平滑 (Cosine)，營造大招即將就緒的戰鬥衝刺張力。</li>\n'
        '          <li><strong>全螢幕瀕死動態呼吸警示</strong>：血量危急時全螢幕邊緣動態呼吸脈動，血量越低紅框越濃烈，脫戰自動平滑隱藏。</li>\n'
        '        </ul>\n'
        '      </li>\n'
        '      <li>🚨 <strong>進入戰鬥紅框閃爍</strong>：提供全螢幕戰鬥進入警示動畫與即時測試按鈕。</li>\n'
        '      <li>📦 <strong>Profile 設定檔跨角色分享</strong>：支援 8 大分類自選項目匯出／匯入（EAMAP1 / EAMAP2 JSON 與 Base64 編碼，支援跨版本向後相容與 EAMAP2 原生壓縮），附防禦性白名單校驗。</li>\n'
        '      <li>🌐 <strong>完整多國語系支援</strong>：繁體中文 (zhTW - 嚴格對齊台灣官方術語：致命、加速、臨機應變)、簡體中文 (zhCN)、英文 (enUS)、韓文 (koKR)、俄文 (ruRU)。</li>\n'
        '    </ul>\n'
        '  </div>\n'
        '</details>'
    )

def build_showcase_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>以下為 EAM 各項介面截圖與功能詳細導覽（共 30 張官方 CDN 截圖，全部統一 50% 寬度排版）：</p>\n'
        '    <h3>1. 核心介面與即時預覽 (Core UI &amp; Live Preview)</h3>\n'
        '    <p>\n'
        '      <strong>【主設定面板 (Main Options)】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/316/01_main_options-jpg.jpg" width="50%" alt="主設定面板"><br>\n'
        '      ↳ 15 大功能分類入口、Profile 分享、診斷與展示截圖。<br><br>\n'
        '      <strong>【監控法術清單 (Alert List)】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/278/02_spell_list-jpg.jpg" width="50%" alt="監控法術清單"><br>\n'
        '      ↳ 啟停開關、批次管理、無效法術清理與專精篩選。<br><br>\n'
        '      <strong>【法術進階條件 (Spell Conditions)】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/279/03_spell_conditions-jpg.jpg" width="50%" alt="法術進階條件"><br>\n'
        '      ↳ 層數、紅字門檻、極性切換、脫戰顯示、音效與自訂圖示。<br><br>\n'
        '      <strong>【即時效果預覽 (Live Preview)】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/280/04_live_preview-jpg.jpg" width="50%" alt="即時效果預覽"><br>\n'
        '      ↳ 免進戰鬥 60fps 預覽告警圖示、職業資源與角色屬性。<br><br>\n'
        '    </p>\n'
        '    <hr>\n'
        '    <h3>2. 全域設定五大分頁 (Global Settings: 5 Tabs)</h3>\n'
        '    <p>\n'
        '      <strong>【Tab 1：一般設定】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/281/05_settings_t1_general-jpg.jpg" width="50%" alt="一般設定"><br>\n'
        '      ↳ 主題、音效、語系、脫戰隱藏與光環後端切換。<br><br>\n'
        '      <strong>【Tab 2：框架排版】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/282/06_settings_t2_layout-jpg.jpg" width="50%" alt="框架排版"><br>\n'
        '      ↳ 圖示尺寸、間距、透明度與多框架成長方向。<br><br>\n'
        '      <strong>【Tab 3：字型與文字】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/283/07_settings_t3_text-jpg.jpg" width="50%" alt="字型與文字"><br>\n'
        '      ↳ SharedMedia 字型熱套用、時間／層數九宮格與施法者名稱。<br><br>\n'
        '      <strong>【Tab 4：冷卻與充能】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/284/08_settings_t4_cooldown-jpg.jpg" width="50%" alt="冷卻與充能"><br>\n'
        '      ↳ 獨立光環／冷卻陰影、掃描指針開關與調色盤、環形／線性充能條。<br><br>\n'
        '      <strong>【Tab 5：視覺與警示】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/285/09_settings_t5_fx-jpg.jpg" width="50%" alt="視覺與警示"><br>\n'
        '      ↳ 進戰紅框閃爍、瀕死呼吸脈動、外框樣式與斬殺／反斬殺門檻。<br><br>\n'
        '    </p>\n'
        '    <hr>\n'
        '    <h3>3. 主題選單、下拉風格與系統開關 (Themed Menus, Dropdowns &amp; System)</h3>\n'
        '    <p>\n'
        '      <strong>【功能模組開關】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/286/10_module_toggles-jpg.jpg" width="50%" alt="功能模組開關"><br>\n'
        '      ↳ 獨立啟停 14 項模組事件監聽。<br><br>\n'
        '      <strong>【關於 EventAlertMod】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/287/11_about_panel-jpg.jpg" width="50%" alt="關於插件資訊"><br>\n'
        '      ↳ 版本資訊、API 基準與專案連結。<br><br>\n'
        '      <strong>【Tooltip 快速加入彈窗】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/309/30_tooltip_popup-jpg.jpg" width="50%" alt="Tooltip 快速加入"><br>\n'
        '      ↳ <code>Ctrl+Alt</code> 一秒指派監控類型。<br><br>\n'
        '      <strong>【小地圖右鍵快捷選單】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/288/12_minimap_context_menu-jpg.jpg" width="50%" alt="小地圖右鍵選單"><br>\n'
        '      ↳ 主題連動快捷入口：移動模式、主題切換、聯動與診斷。<br><br>\n'
        '      <strong>【法術清單右鍵選單】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/313/34_context_menu_spell_row-jpg.jpg" width="50%" alt="法術清單右鍵選單"><br>\n'
        '      ↳ 極性、單位範圍、順位、群組歸屬與一鍵加入聯動焦點。<br><br>\n'
        '      <strong>【11 套主題樣式下拉選單】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/310/31_dropdown_theme-jpg.jpg" width="50%" alt="主題樣式下拉選單"><br>\n'
        '      ↳ 經典、FF7、WinXP/7/10、Borland 等 11 套視覺主題。<br><br>\n'
        '      <strong>【提示音效下拉選單】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/311/32_dropdown_sound-jpg.jpg" width="50%" alt="提示音效下拉選單"><br>\n'
        '      ↳ 內建經典提示音＋SharedMedia 擴充。<br><br>\n'
        '      <strong>【多國語系下拉選單】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/312/33_dropdown_locale-jpg.jpg" width="50%" alt="多國語系下拉選單"><br>\n'
        '      ↳ 自動偵測與繁／簡／英／韓／俄 5 語系。<br><br>\n'
        '    </p>\n'
        '    <hr>\n'
        '    <h3>4. 獨立進階監控模組 (Dedicated Monitoring Modules)</h3>\n'
        '    <p>\n'
        '      <strong>【職業資源設定】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/289/13_player_resource-jpg.jpg" width="50%" alt="職業資源設定"><br>\n'
        '      ↳ 獨立節點、顯示模式、色彩曲線與閾值警戒。<br><br>\n'
        '      <strong>【角色屬性與吸收量監控】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/290/14_player_stat-jpg.jpg" width="50%" alt="角色屬性與吸收量監控"><br>\n'
        '      ↳ 18+ 屬性／Forever 11 校準公式、速度與 5SR 提醒。<br><br>\n'
        '      <strong>【聯動焦點監控】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/291/15_synergy_focus-jpg.jpg" width="50%" alt="聯動焦點監控"><br>\n'
        '      ↳ 多源配對聚光（角落／側邊／外環／燈號細條）。<br><br>\n'
        '      <strong>【隊友定額光環追蹤】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/292/16_group_cap_aura-jpg.jpg" width="50%" alt="隊友定額光環追蹤"><br>\n'
        '      ↳ 追蹤生命之花／癒合禱言／信標等 1~4 定額缺額。<br><br>\n'
        '      <strong>【武器臨時附魔】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/293/17_weapon_enchant-jpg.jpg" width="50%" alt="武器臨時附魔"><br>\n'
        '      ↳ 主副手與遠程附魔、框外小圖示與雙重 Tooltip。<br><br>\n'
        '      <strong>【圖騰狀態監控】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/294/18_totem_panel-jpg.jpg" width="50%" alt="圖騰狀態監控"><br>\n'
        '      ↳ 火／地／水／風四槽戰鬥安全 HUD 與 15 秒預覽。<br><br>\n'
        '    </p>\n'
        '    <hr>\n'
        '    <h3>5. 智慧法術庫、群組、Profile 分享與清理工具</h3>\n'
        '    <p>\n'
        '      <strong>【全量法術庫與智慧預設】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/295/19_spell_catalog-jpg.jpg" width="50%" alt="全量法術庫與智慧預設"><br>\n'
        '      ↳ 專精樹展開、天賦智慧同步與目標模組指派。<br><br>\n'
        '      <strong>【群組分類與標籤管理】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/296/20_group_manager-jpg.jpg" width="50%" alt="群組分類與標籤管理"><br>\n'
        '      ↳ 多對多戰術標籤歸屬與戰鬥情境篩選。<br><br>\n'
        '      <strong>【職業 Profile 分享 (1.0x 原生)】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/300/21_profile_codec_export-jpg.jpg" width="50%" alt="職業 Profile 分享"><br>\n'
        '      ↳ <code>EAMAP2:</code> / <code>EAMAP1:</code> 8 分類自選匯出、預覽、合併與取代。<br><br>\n'
        '      <strong>【清理無效法術/物品】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/301/22_invalid_cleanup-jpg.jpg" width="50%" alt="清理無效法術"><br>\n'
        '      ↳ 兩階段掃描失效／空說明法術並批次安全清除。<br><br>\n'
        '    </p>\n'
        '    <hr>\n'
        '    <h3>6. 實戰 HUD 與系統除錯診斷</h3>\n'
        '    <p>\n'
        '      <strong>【HUD 實戰模組 2x2 總覽卡】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/306/27_hud_widgets_showcase-jpg.jpg" width="50%" alt="HUD 實戰模組總覽"><br>\n'
        '      ↳ 技能冷卻、職業資源條、斬殺／反斬殺提醒與隊友定額光環。<br><br>\n'
        '      <strong>【除錯與測試診斷中心】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/307/28_debug_center-jpg.jpg" width="50%" alt="除錯與測試診斷中心"><br>\n'
        '      ↳ 即時後端狀態、DK 符文診斷與報告匯出。<br><br>\n'
        '      <strong>【流程驗證與開發回灌】</strong><br>\n'
        '      <img src="https://media.forgecdn.net/attachments/2520/308/29_flow_test-jpg.jpg" width="50%" alt="流程驗證與開發回灌"><br>\n'
        '      ↳ 遊戲內自檢測試套件與結構化 JSON 回報。<br><br>\n'
        '    </p>\n'
        '  </div>\n'
        '</details>'
    )

def build_slash_commands_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>EAM 提供豐富完整的斜線命令，主入口為 <code>/eam</code> 或 <code>/eventalertmod</code>（不分大小寫）：</p>\n'
        '    <p><strong>【常用核心指令】</strong></p>\n'
        '    <ul>\n'
        '      <li><code>/eam</code> 或 <code>/eam opt</code>（別名：<code>/eam option</code>、<code>/eam options</code>）— 開啟 EAM 主設定選單。</li>\n'
        '      <li><code>/eam preview</code> — 開啟獨立即時效果預覽小視窗（免進戰鬥測試變色、光效、扇形倒數與屬性）。</li>\n'
        '      <li><code>/eam reset</code>（別名：<code>/eam resetpos</code>、<code>/eam center</code>）— <strong>將 EAM 主視窗重置回螢幕正中央</strong>（解決視窗被拖出畫面找不到的問題）。</li>\n'
        '      <li><code>/eam list</code> — 顯示目前職業已啟用的監控清單（自身、目標、冷卻、物品、地面效果）。</li>\n'
        '      <li><code>/eam help</code>（別名：<code>/eam ?</code>）— 列出所有可用斜線命令說明。</li>\n'
        '    </ul>\n'
        '    <p><strong>【快速新增與管理監控】</strong></p>\n'
        '    <ul>\n'
        '      <li><code>/eam add &lt;spellID&gt;</code>（別名：<code>/eam add player &lt;spellID&gt;</code>）— 新增指定法術 ID 至「自身光環」監控清單。</li>\n'
        '      <li><code>/eam add target [spellID]</code> — 新增「目標光環」監控；若不輸入 ID 則開啟手動輸入與候選視窗。</li>\n'
        '      <li><code>/eam add cd &lt;spellID&gt;</code>（別名：<code>/eam add cooldown &lt;spellID&gt;</code>）— 新增指定法術 ID 至「技能冷卻」監控清單。</li>\n'
        '      <li><code>/eam add item &lt;itemID&gt;</code>（別名：<code>/eam add itemcooldown &lt;itemID&gt;</code>）— 新增指定物品 ID 至「物品冷卻」監控清單。</li>\n'
        '      <li><code>/eam remove &lt;spellID&gt;</code>（別名：<code>/eam remove &lt;player|target|cd|item&gt; &lt;ID&gt;</code>）— 從指定監控類別中移除指定法術或物品 ID。</li>\n'
        '      <li><code>/eam show</code> 或 <code>/eam showtarget</code>（別名：<code>/eam shows</code>、<code>/eam showt</code>）— 顯示 Retail 12.1 安全加入光環之操作指引（滑鼠懸停按 Ctrl+Alt）。</li>\n'
        '    </ul>\n'
        '    <p><strong>【法術查詢與施法紀錄】</strong></p>\n'
        '    <ul>\n'
        '      <li><code>/eam lookup &lt;名稱&gt;</code>（別名：<code>/eam l &lt;名稱&gt;</code>）— 依關鍵字模糊查詢目前職業可用法術候選與 Spell ID。</li>\n'
        '      <li><code>/eam lookupfull &lt;全名&gt;</code>（別名：<code>/eam lf &lt;全名&gt;</code>）— 依完整名稱精確查詢目前職業可用法術候選與 Spell ID。</li>\n'
        '      <li><code>/eam showcast</code>（別名：<code>/eam showc</code>）— 開始或停止記錄本次登入成功施放的法術（方便查詢自己剛放的技能 ID）。</li>\n'
        '    </ul>\n'
        '    <p><strong>【進階診斷、測試與設定檔】</strong></p>\n'
        '    <ul>\n'
        '      <li><code>/eam profile</code>（別名：<code>/eam profile export</code>、<code>/eam profile import</code>）— 開啟 Profile 設定檔匯出／匯入與字串分享面板。</li>\n'
        '      <li><code>/eam enchant</code>（別名：<code>/eam weapon</code>、<code>/eam we</code>）— 開啟武器臨時附魔設定面板（加 <code>move</code> 切換移動模式）。</li>\n'
        '      <li><code>/eam totem</code>（別名：<code>/eam totems [move/test]</code>）— 開啟圖騰狀態監控設定面板（支援 <code>move</code> 拖曳錨點與 <code>test</code> 15 秒模擬預覽）。</li>\n'
        '      <li><code>/eam synergy</code>（別名：<code>/eam focus [move/test]</code>）— 開啟聯動焦點監控設定面板／移動模式／15 秒預覽。</li>\n'
        '      <li><code>/eam execute [move/test]</code> — 切換斬殺／反斬殺獨立警示錨點或 10 秒預覽。</li>\n'
        '      <li><code>/eam groupaura</code>（別名：<code>/eam cap [move/test]</code>）— 開啟隊友定額光環追蹤設定／移動模式／15 秒預覽。</li>\n'
        '      <li><code>/eam showcase [0-8/profile/shoot/close]</code> — 開啟全螢幕展示截圖攝影棚（含洋紅裁切框與一鍵連拍）。</li>\n'
        '      <li><code>/eam lang &lt;auto/zhTW/zhCN/enUS/koKR/ruRU&gt;</code> — 即時切換外掛介面語系。</li>\n'
        '      <li><code>/eam rune</code>（別名：<code>/eam runes</code>、<code>/eam probe rune</code>）— 開啟死亡騎士 6 格符文槽位即時狀態、充能秒數與診斷 JSON 視窗。</li>\n'
        '      <li><code>/eam unitpower background &lt;KEY&gt;</code> — 標記指定背景資源缺少事件，啟動 0.5s demand-driven 共用取樣器。</li>\n'
        '      <li><code>/eam doctor</code>（別名：<code>/eam validate</code>）— 執行客戶端 API 邊界與運行環境診斷報告。</li>\n'
        '      <li><code>/eam test [suite]</code>（別名：<code>/eam test live</code>）— 開啟遊戲內流程測試面板，或執行指定測試套件 (<code>quick/core/boundary/aura121/all/live</code>)。</li>\n'
        '      <li><code>/eam debug</code>（別名：<code>/eam export</code>）— 開啟系統狀態與精簡 AI 除錯報告輸出視窗。</li>\n'
        '      <li><code>/eam debug ground &lt;spellID&gt;</code> — 測試並除錯特定地面技能之 Tooltip 持續時間解析。</li>\n'
        '    </ul>\n'
        '  </div>\n'
        '</details>'
    )

def build_quick_add_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>在遊戲中，您可以完全不需手動查詢法術 ID：</p>\n'
        '    <ol>\n'
        '      <li>將滑鼠懸停於自身頭像、目標頭像的光環圖示，或快捷列上的技能/巨集/物品上。</li>\n'
        '      <li>同時按下鍵盤上的 <strong><code>Ctrl + Alt</code></strong> 組合鍵。</li>\n'
        '      <li>畫面即刻彈出 EAM 專屬加入視窗，一鍵將其指派至自身光環、目標光環、技能冷卻或物品冷卻監控清單中！</li>\n'
        '    </ol>\n'
        '  </div>\n'
        '</details>'
    )

def build_installation_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p>請依下列步驟完成插件安裝：</p>\n'
        '    <ol>\n'
        '      <li>前往 <a href="https://github.com/ziyuefan/EventAlertModRemake/releases">GitHub Releases</a> 下載最新版本之 <code>EventAlertMod_MN_*.zip</code>。</li>\n'
        '      <li>解壓縮後將 <code>EventAlertMod</code> 資料夾放置於魔獸世界安裝目錄：\n'
        '        <ul>\n'
        r'          <li>正式服路徑：<code>World of Warcraft\_retail_\Interface\AddOns\EventAlertMod</code></li>' + '\n'
        r'          <li>永恆 / 無限服路徑：<code>World of Warcraft\_forever_\Interface\AddOns\EventAlertMod</code>（繁中「永恆」、簡中「無限」）</li>' + '\n'
        '        </ul>\n'
        '      </li>\n'

        '      <li>啟動遊戲，在角色選擇畫面確認「插件」清單中已勾選啟用 <code>EventAlertMod</code>。</li>\n'
        '    </ol>\n'
        '  </div>\n'
        '</details>'
    )

def build_compatibility_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <p><strong>支援環境</strong>：</p>\n'
        '    <ul>\n'
        '      <li>《魔獸世界：正式服》World of Warcraft: Retail 12.1.7+ (Interface 120107)</li>\n'
        '      <li>相容通道 Retail 12.1.5+ (Interface 120105) / 12.1.0+ (Interface 120100) / 12.0.7+ (Interface 120007)</li>\n'
        '      <li>《魔獸世界：永恆 / 無限》World of Warcraft: Forever 1.60.1+ (Interface 16001)</li>\n'
        '    </ul>\n'
        '    <p><strong>不支援環境</strong>：</p>\n'
        '    <ul>\n'
        '      <li>經典懷舊服全系列（Classic Era、MoP Classic、TBC Classic、Wrath 等不在本專案支援範圍）。</li>\n'
        '    </ul>\n'
        '  </div>\n'
        '</details>'
    )

def build_docs_links_html():
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        '    <ul>\n'
        '      <li>📖 <strong>GitHub Pages 說明文件導航中心</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/">https://ziyuefan.github.io/EventAlertModRemake/</a></li>\n'
        '      <li>📦 <strong>GitHub 專案原始碼與 Release 發布</strong>：<a href="https://github.com/ziyuefan/EventAlertModRemake">https://github.com/ziyuefan/EventAlertModRemake</a></li>\n'
        '      <li>📜 <strong>CurseForge 專案發布頁面</strong>：<a href="https://www.curseforge.com/wow/addons/eventalertmod">https://www.curseforge.com/wow/addons/eventalertmod</a></li>\n'
        '      <li>💬 <strong>WoWInterface 專案發布頁面</strong>：<a href="https://www.wowinterface.com/downloads/info26550-EventAlertMod.html">https://www.wowinterface.com/downloads/info26550-EventAlertMod.html</a></li>\n'
        '      <li>🌸 <strong>魔獸世界繁體中文插件站 (奇樂 / MiliUI)</strong>：<a href="https://addons.miliui.com/">https://addons.miliui.com/</a></li>\n'
        '    </ul>\n'
        '  </div>\n'
        '</details>'
    )

def convert_changelog_spoiler(inner):
    parts = re.split(r'<br\s*/?>\s*<br\s*/?>', inner.strip())
    lines_out = []
    in_ul = False
    for p in parts:
        p = p.strip()
        if not p:
            continue
        if p.startswith('&bull;&nbsp;'):
            item = p[len('&bull;&nbsp;'):].strip()
            if not in_ul:
                lines_out.append('    <ul>')
                in_ul = True
            lines_out.append(f'      <li>{item}</li>')
        else:
            if in_ul:
                lines_out.append('    </ul>')
                in_ul = False
            lines_out.append(f'    <p>{p}</p>')
    if in_ul:
        lines_out.append('    </ul>')
    content_str = '\n'.join(lines_out)
    return (
        '<details>\n'
        '  <summary>點擊展開</summary>\n'
        '  <div class="details-content">\n'
        f'{content_str}\n'
        '  </div>\n'
        '</details>'
    )

def main():
    sys.stdout.reconfigure(encoding='utf-8')
    root_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
    cf_desc_path = os.path.join(root_dir, 'Deploy', 'CURSEFORGE-DESCRIPTION.md')
    out_deploy_path = os.path.join(root_dir, 'Deploy', 'addons_miliui_eventalertmod.html')
    out_root_path = os.path.join(root_dir, 'addons_miliui_eventalertmod.html')

    if not os.path.isfile(cf_desc_path):
        print(f"Error: {cf_desc_path} not found!", file=sys.stderr)
        sys.exit(1)

    with open(cf_desc_path, 'r', encoding='utf-8') as f:
        raw_content = f.read()

    # 1. 清理 HTML5 void elements (杜絕自閉合斜線 />)
    content = re.sub(r'<br\s*/?>', '<br>', raw_content)
    content = re.sub(r'<hr\s*/?>', '<hr>', content)
    content = re.sub(r'<img\s+([^>]*?)\s*/?>', r'<img \1>', content)

    # 2. 轉換收合區塊為奇樂標準 <details><summary>點擊展開</summary><div class="details-content">...</div></details>
    # 全面利用 <ul>, <ol>, <li>, <code> 標籤重構
    pattern = re.compile(r'<div class="spoiler">\s*(.*?)\s*</div>', re.DOTALL)
    total_spoilers = len(pattern.findall(content))
    spoiler_idx = 0

    def repl(m):
        nonlocal spoiler_idx
        spoiler_idx += 1
        inner = m.group(1).strip()

        # 區塊 1: 四大差異化核心優勢
        if spoiler_idx == 1:
            return build_comparison_html()
        # 區塊 2: 獨立告警模組
        elif spoiler_idx == 2:
            return build_alert_modules_html()
        # 區塊 3: 現代化視覺與極致操作體驗
        elif spoiler_idx == 3:
            return build_visual_experience_html()
        # 區塊 4: 介面圖文導覽
        elif spoiler_idx == 4:
            return build_showcase_html()
        # 區塊 5: 命令列與斜線指令
        elif spoiler_idx == 5:
            return build_slash_commands_html()
        # 區塊 6: 快速操作指引 (Ctrl+Alt Quick Add)
        elif spoiler_idx == 6:
            return build_quick_add_html()
        # 區塊 7: 安裝說明 (Installation)
        elif spoiler_idx == 7:
            return build_installation_html()
        # 倒數第 2 個區塊: 相容性與支援邊界
        elif spoiler_idx == total_spoilers - 1:
            return build_compatibility_html()
        # 最後一個區塊: 說明文件與相關連結
        elif spoiler_idx == total_spoilers:
            return build_docs_links_html()
        # 其餘區塊: 版本更新歷史 Changelog
        else:
            return convert_changelog_spoiler(inner)

    converted = pattern.sub(repl, content)

    # 3. 加入奇樂專屬頂部資訊註解
    header_comment = (
        '<!-- EventAlertMod (EAM) - 魔獸世界繁體中文插件站 (奇樂 / MiliUI) 專屬說明 HTML -->\n'
        '<!-- 本檔為純 HTML5 規範格式，100% 無 Markdown 語法，全篇 0 個 table 表格標籤（徹底免疫網站富文字過濾清洗），全面採用 <code>、<ul>、<ol>、<li> 語意化結構，void elements 嚴格遵循無結尾斜線規範，收合區塊嚴格採用 details/summary/details-content -->\n\n'
    )
    final_html = header_comment + converted

    # 4. 嚴格契約驗證
    details_count = len(re.findall(r'<details>', final_html))
    details_end_count = len(re.findall(r'</details>', final_html))
    summary_count = len(re.findall(r'<summary>點擊展開</summary>', final_html))
    details_content_count = len(re.findall(r'<div class="details-content">', final_html))
    remaining_tables = re.findall(r'<table[\s>]', final_html)
    remaining_spoilers = len(re.findall(r'<div class="spoiler">', final_html))
    remaining_slashes = len(re.findall(r'<[^>]+/>', final_html))
    nested_p = len(re.findall(r'<p[^>]*>[^<]*<p', final_html))
    md_bolds = len(re.findall(r'\*\*[^*]+\*\*', final_html))
    md_code = len(re.findall(r'`[^`]+`', final_html))
    md_headers = len(re.findall(r'^#{1,6}\s+.*$', final_html, flags=re.MULTILINE))
    remaining_bulls = len(re.findall(r'&bull;', final_html))
    li_count = len(re.findall(r'<li[\s>]', final_html))
    ul_count = len(re.findall(r'<ul[\s>]', final_html))
    ol_count = len(re.findall(r'<ol[\s>]', final_html))
    code_count = len(re.findall(r'<code[\s>]', final_html))

    assert details_count == total_spoilers, f"Expected {total_spoilers} details, got {details_count}"
    assert details_end_count == details_count, f"Expected {details_count} closing details, got {details_end_count}"
    assert summary_count == details_count, f"Expected {details_count} summaries, got {summary_count}"
    assert details_content_count == details_count, f"Expected {details_count} details-content, got {details_content_count}"
    assert len(remaining_tables) == 0, f"Expected 0 tables, got {len(remaining_tables)}"
    assert remaining_spoilers == 0, f"Expected 0 spoilers, got {remaining_spoilers}"
    assert remaining_slashes == 0, f"Expected 0 self-closing slashes, got {remaining_slashes}"
    assert nested_p == 0, f"Expected 0 nested p tags, got {nested_p}"
    assert md_bolds == 0, f"Expected 0 md bolds, got {md_bolds}"
    assert md_code == 0, f"Expected 0 md code, got {md_code}"
    assert md_headers == 0, f"Expected 0 md headers, got {md_headers}"
    assert remaining_bulls == 0, f"Expected 0 manual bullets (&bull;), got {remaining_bulls}"
    assert li_count >= 50, f"Expected at least 50 li items, got {li_count}"
    assert ul_count >= 10, f"Expected at least 10 ul tags, got {ul_count}"
    assert ol_count >= 3, f"Expected at least 3 ol tags, got {ol_count}"
    assert code_count >= 40, f"Expected at least 40 code tags, got {code_count}"

    # 5. 輸出檔案
    with open(out_deploy_path, 'w', encoding='utf-8') as f:
        f.write(final_html)
    print(f"[OK] Generated: {out_deploy_path} ({len(final_html):,} bytes)")

    with open(out_root_path, 'w', encoding='utf-8') as f:
        f.write(final_html)
    print(f"[OK] Generated: {out_root_path} ({len(final_html):,} bytes)")

    print(f"[SUCCESS] All 15 verification assertions passed successfully!")
    print(f"  - Total tables: {len(remaining_tables)}")
    print(f"  - Total <li> items: {li_count}")
    print(f"  - Total <ul> lists: {ul_count}")
    print(f"  - Total <ol> lists: {ol_count}")
    print(f"  - Total <code> tags: {code_count}")
    print(f"  - Total &bull; entities: {remaining_bulls}")

if __name__ == '__main__':
    main()
