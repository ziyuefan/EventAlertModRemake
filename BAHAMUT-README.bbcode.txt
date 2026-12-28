[div align=center][size=6][b][color=#f8b700]EventAlertMod Retail 12.1.7 & Forever 1.60.1 (EAM)[/color][/b][/size][/div]

[div align=center][url=https://www.curseforge.com/wow/addons/eventalertmod][bgcolor=#f16436][color=#ffffff][b]  CurseForge: EventAlertMod  [/b][/color][/bgcolor][/url]  [url=https://addons.miliui.com/wow/28][bgcolor=#00897b][color=#ffffff][b]  MiliUI 奇樂: EventAlertMod  [/b][/color][/bgcolor][/url]  [url=https://github.com/ziyuefan/EventAlertModRemake][bgcolor=#24292f][color=#ffffff][b]  source: GitHub  [/b][/color][/bgcolor][/url]  [url=https://ziyuefan.github.io/EventAlertModRemake/][bgcolor=#6f42c1][color=#ffffff][b]  docs: GitHub Pages  [/b][/color][/bgcolor][/url]  [url=https://github.com/ziyuefan/EventAlertModRemake/releases][bgcolor=#d97706][color=#ffffff][b]  release: Alpha 9.2  [/b][/color][/bgcolor][/url]  [url=https://github.com/ziyuefan/EventAlertModRemake][bgcolor=#0969da][color=#ffffff][b]  WoW: Retail 12.1.7 | Forever 1.60.1  [/b][/color][/bgcolor][/url]  [url=https://github.com/ziyuefan/EventAlertModRemake][bgcolor=#1a7f37][color=#ffffff][b]  Interface: 120007 | 120100 | 120105 | 120107 | 16001  [/b][/color][/bgcolor][/url][/div]

[quote]
🚀 [b]專為《魔獸世界：正式服 (Retail 12.1.7 / 12.1.5 / 12.1 / 12.0+)》與《永恆 / 無限 (Forever 1.60.1)》打造的超輕量、零污染、純事件驅動法術監控與戰鬥告警插件！[/b]

• 🔥 [b]CurseForge 專案頁面[/b]：[url=https://www.curseforge.com/wow/addons/eventalertmod]https://www.curseforge.com/wow/addons/eventalertmod[/url]
• 🌸 [b]奇樂 (MiliUI) 專案頁面[/b]：[url=https://addons.miliui.com/wow/28]https://addons.miliui.com/wow/28[/url]
• 📦 [b]GitHub Releases 下載頁面[/b]：[url=https://github.com/ziyuefan/EventAlertModRemake/releases]https://github.com/ziyuefan/EventAlertModRemake/releases[/url]
• 🌐 [b]官方線上說明文件與導航中心[/b]：[url=https://ziyuefan.github.io/EventAlertModRemake/]https://ziyuefan.github.io/EventAlertModRemake/[/url]
[/quote]

[hr]

[size=5][b][color=#f8b700]🌟 為什麼選擇現代版 EventAlertMod (EAM)？（四大差異化核心優勢）[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td align=center bgcolor=#2b4c7e][color=#ffffff][b]傳統法術監控 / 複雜大型插件[/b][/color][/td][td align=center bgcolor=#2b4c7e][color=#ffffff][b]現代重構版 EventAlertMod (EAM)[/b][/color][/td][/tr][tr][td]⚠️ [b]沉重且佔用資源[/b]：大量背景 OnUpdate 輪詢、吃記憶體、引發戰鬥掉幀。[/td][td]⚡ [b]極致輕量與零負擔[/b]：純事件驅動架構，全面引入物件池技術（State Pools），消滅 GC 記憶體垃圾。[/td][/tr][tr][td]❌ [b]容易受污染報錯[/b]：12.0+ 暴雪引入 Secret Values 後，常常在戰鬥中報錯噴黃字或引發 UI 異常。[/td][td]🛡️ [b]暴雪 12.0+ 終極安全防護[/b]：獨家採用原生 C-Level [color=#d97706][b]StatusBar:SetValue[/b][/color] 直通渲染技術，絕不觸發 Taint 污染。[/td][/tr][tr][td]🔄 [b]設定繁瑣、需匯入字串[/b]：需手動到網站翻找 WA 字串或手寫 Lua 條件判斷。[/td][td]🎯 [b]直覺易用、秒加監控[/b]：滑鼠停在任何技能、光環或物品上按 [b][color=#d97706][b]Ctrl + Alt[/b][/color][/b] 一秒加入，無需查 ID。[/td][/tr][tr][td]🐢 [b]速度顯示不準確[/b]：傳統插件無法偵測 10.0+ / 11.0+ / 12.0+ 飛龍騎術的真實衝刺速度。[/td][td]🏃 [b]業界唯一：四合一速度淬鍊[/b]：專屬對接 [color=#d97706][b]C_PlayerInfo.GetGlidingInfo()[/b][/color]，完美支援 [b]830%~1400%[/b] 動態極速！[/td][/tr][/table]

[hr]

[size=5][b][color=#f8b700]✨ 十三大獨立告警模組 (13 Independent Alert Modules)[/color][/b][/size]

EAM 擁有 13 個完全解耦、獨立排版、自由拖曳的專業監控模組：

[b]1.[/b] 🔮 [b]自身光環 (Player Buff / Debuff)[/b]：監控自身增益與減益，支援堆疊層數、高精度倒數，以及全域＋單技能三態「脫戰後隱藏光環」控制。
[b]2.[/b] 🎯 [b]目標光環 (Target Buff / Debuff)[/b]：精確監控當前目標之光環、控制與 Debuff 狀態，支援脫戰自動隱藏設定。
[b]3.[/b] ⚔️ [b]跨職業光環 (Cross-Class / Target Cast)[/b]：監控敵方關鍵爆發或隊友重要增益，支援脫戰自動隱藏設定。
[b]4.[/b] ⏳ [b]技能冷卻 (Spell Cooldown)[/b]：精確監控技能冷卻與充能層數；支援圓形環狀進度條 ([color=#d97706][b]Radial Mode[/b][/color]) 與框外線性條 ([color=#d97706][b]TOP/BOTTOM/LEFT/RIGHT[/b][/color])。
[b]5.[/b] 🎒 [b]物品冷卻 (Item Cooldown)[/b]：飾品、主動使用裝備與消耗品冷卻監控；全面支援 19 部位裝備欄位代號與具體物品 ID 雙軌監控、穿戴裝備三軌冷卻備援機制與即時換裝響應。
[b]6.[/b] 🌋 [b]地面效果 (Ground Effect)[/b]：監控玩家施放的無光環地面範圍技能（如死亡凋零、褻瀆、冰霜之球、反魔法立場），支援天賦法術族群智能對齊。
[b]7.[/b] ⚡ [b]玩家職業資源 (Player Resource)[/b]：支援全 13 職業、40 組專精、17 種資源獨立節點（正式服至暗之夜全職業現代專精資源；永恆服 60 級經典 9 職業純粹能量拓樸：法力、怒氣、能量與 5 星連擊點數；獵人寵物快樂度由屬性面板獨立追蹤）。
[b]8.[/b] 📊 [b]角色屬性與吸收量 (Player Stats & Absorbs)[/b]：全方位即時監控角色數值（正式服 18+ 種核心屬性、四合一速度、護甲值、總吸收盾量與治療吸收量；永恆服經典五大魔法抗性、11 大實機校準屬性公式與原生 Tooltip 知識引擎、法力屬性與精神 5 秒回魔規則 MP5/HP5 三態醒目提醒、全螢幕持續柔和暗角藍色泛光 [color=#d97706][b]EAM_SpiritActiveGlowFrame[/b][/color]、防禦技能 440 免暴、寵物快樂度與遠程彈藥等）。
[b]9.[/b] 🗡️ [b]武器臨時附魔 (Weapon Enchant)[/b]：獨立專屬服務 ([color=#d97706][b]WeaponEnchantService[/b][/color]) 與獨立設定視窗 ([color=#d97706][b]WeaponEnchantPanel[/b][/color] / [color=#d97706][b]/eam enchant[/b][/color])，優先串接 [color=#d97706][b]C_PaperDollInfo.GetTemporaryEnchantmentInfo[/b][/color] 與 [color=#d97706][b]C_Item.GetWeaponEnchantInfo[/b][/color]（含 [color=#d97706][b]GetWeaponEnchantInfo()[/b][/color] 備援），即時追蹤主手 ([color=#d97706][b]Slot 16[/b][/color])、副手 ([color=#d97706][b]Slot 17[/b][/color]) 與遠程 ([color=#d97706][b]Slot 18[/b][/color]) 磨刀石／毒藥／油類／薩滿灌注與聖騎士神聖儀式；支援「框外附魔小圖示」防 Glow 遮擋、並排武器介紹＋附魔內容雙重 Tooltip、缺附魔／到期亮框＋節流音效與自由定位。
[b]10.[/b] 🗿 [b]圖騰狀態監控 (Totem)[/b]：獨立專屬服務 ([color=#d97706][b]TotemService[/b][/color]) 與獨立設定面板 ([color=#d97706][b]TotemPanel[/b][/color] / [color=#d97706][b]/eam totem[/b][/color])，預先建構戰鬥安全槽位框體 ([color=#d97706][b]Slot 1..4[/b][/color] 火／地／水／風)，相容正式服 [color=#d97706][b]DurationObject[/b][/color] 與永恆服 [color=#d97706][b]GetTotemInfo[/b][/color]；支援四槽位獨立開關、作用中／到期發光高亮、倒數門檻、節流音效、原生 [color=#d97706][b]SetTotem[/b][/color] Tooltip 與 15 秒一鍵模擬預覽。
[b]11.[/b] 🔗 [b]聯動焦點監控 (Synergy Focus)[/b]：支援 9 大來源（自身／目標光環、技能 CD、物品 CD、武器附魔、圖騰、職業資源、角色屬性、姿態、目標血量）、每組 0~4 項自由增刪與 4 種視覺模式（角落／側邊／外環／燈號細條），支援 [color=#d97706][b]/eam synergy [move|test][/b][/color] 與清單右鍵一鍵加入。
[b]12.[/b] 🛡️ [b]隊友定額光環追蹤 (Group Cap Aura)[/b]：追蹤全隊僅限 1~4 個的關鍵友善光環（如生命之花、癒合禱言、信標、大地之盾），內建雙版本職業預設、缺額即時高亮提醒與 [color=#d97706][b]/eam groupaura [move|test][/b][/color]。
[b]13.[/b] ⚔️ [b]斬殺與反斬殺提醒 (Execute & Reverse Execute)[/b]：透過原生 Step Curve 安全偵測目標高低血量區間，支援獨立圖示、全螢幕閃爍、聯動焦點來源與 [color=#d97706][b]/eam execute [move|test][/b][/color]。

[hr]

[size=5][b][color=#f8b700]🎨 現代化視覺與極致操作體驗[/color][/b][/size]

• 📖 [b]次世代全量法術庫與智慧預設 (Master Spell Catalog)[/b]：內建 5 語系先驗資料庫（收錄 4,463 個技能與 466 個光環），支援專精樹展開/收合、一鍵天賦技能智慧同步、目標模組清單自由指派（冷卻/光環/地面效果）與全法術 GameTooltip 懸停說明。
• 🏷️ [b]多維戰術群組與標籤管理 (Group Management)[/b]：支援技能多對多標籤歸屬、內建 4 大系統戰術群組（爆發/減傷/控場/地面）與自訂群組、獨立二級管理側窗、戰鬥情境過濾與技能細節視窗下拉複選器。
• 🎵 [b]LibSharedMedia-3.0 (SharedMedia) 素材生態全面整合[/b]：動態探測所有第三方 SharedMedia 音效、字型與材質包，支援自適應長清單滑鼠滾輪選單與字型全域 60fps 熱套用（免 /reload 即時生效）。
• 🐮 [b]經典奶牛頭位置預覽[/b]：排版模式下以經典奶牛頭圖示 ([color=#d97706][b]Spell_Nature_Polymorph_Cow[/b][/color]) 清楚標記 8 大核心告警框架定位（另含 [color=#d97706][b]/eam enchant[/b][/color] 武器附魔獨立 HUD 定位）。
• 🖼️ [b]全模組自訂替代圖示 (Custom Icon Override)[/b]：所有模組均可輸入官方 FileID（例如 [color=#d97706][b]132307[/b][/color]）或材質路徑，自訂取代預設圖示，並附即時動態預覽方塊與 Wago.tools 查詢指引。
• 💀 [b]死亡騎士符文儀表板[/b]：依專精動態切換專屬圖示，內建 6 格微型充能冷卻條（0%..100% 平滑動畫）與 [color=#d97706][b]/eam rune[/b][/color] 槽位診斷視窗。
• ⚡ [b]60fps 全方位即時熱預覽[/b]：調整尺寸、間距、透明度、轉圈動畫、文字大小等，畫面上即時動態響應，非戰鬥不需 [color=#d97706][b]/reload[/b][/color]。
• 💬 [b]全介面控制項懸停提示 (Hover Tooltips)[/b]：所有按鈕、核取方塊、滑桿、編輯框與選單均附帶直觀指引，使用門檻為零。
• 🎨 [b]11 套精美主題風格[/b]：EAM 原版經典（石板金框深紅按鈕）、FF7 戰鬥視窗（皇家藍漸層白框）、Windows XP（Luna 藍）、Windows 7（Aero 玻璃）、Windows 10、Windows 3.1（3D 凸面按鈕）、Borland C++ IDE、DOS CRT（P1 磷光綠）、倚天中文、Red Alert（紅色警戒裝甲）、macOS Aqua（果凍膠囊藍）等自由切換，全面支援 Modern WoW 垂直漸層與所有子視窗無縫連動。
• 📈 [b]暴雪原生 CurveObject / ColorCurveObject 曲線架構全面接入[/b]：
　• [b]能量/資源條動態色彩曲線染色[/b]：消耗型與累積型資源自動以三色階動態染色（警戒深紅 ➜ 預警金黃 ➜ 專職代表色），完美相容 12.0+ [color=#d97706][b]UnitPowerPercent[/b][/color] 原生硬體級渲染。
　• [b]階梯閥門曲線 (Step Gate Curve)[/b]：透過二元階梯函數安全穿透受保護秘密值，實現精確斬殺與警戒，零報錯零 Taint。
　• [b]SecondsFormatter 自適應精度曲線[/b]：時間倒數文字依剩餘秒數平滑切換精度（長時間整數，關鍵 <= 5 秒小數點），零 GC 負擔。
　• [b]非線性冷卻進度曲線[/b]：支援線性均勻 (Linear)、三次加速衝刺 (Cubic) 與餘弦平滑 (Cosine)，營造大招即將就緒的戰鬥衝刺張力。
　• [b]全螢幕瀕死動態呼吸警示[/b]：血量危急時全螢幕邊緣動態呼吸脈動，血量越低紅框越濃烈，脫戰自動平滑隱藏。
• 🚨 [b]進入戰鬥紅框閃爍[/b]：提供全螢幕戰鬥進入警示動畫與即時測試按鈕。
• 📦 [b]Profile 設定檔跨角色分享[/b]：支援 8 大分類自選項目匯出／匯入（EAMAP1 JSON / Base64 編碼），附防禦性白名單校驗。
• 🌐 [b]完整多國語系支援[/b]：繁體中文 (zhTW - 嚴格對齊台灣官方術語：致命、加速、臨機應變)、簡體中文 (zhCN)、英文 (enUS)、韓文 (koKR)、俄文 (ruRU)。

[hr]

[size=5][b][color=#f8b700]📸 介面圖文導覽與功能展示 (Feature & UI Showcase)[/color][/b][/size]

[div align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/27_hud_widgets_showcase.jpg width=680][/div]

[size=4][b][color=#0969da]1. 核心介面與即時預覽 (Core UI & Live Preview)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]主設定面板 (Main Options)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]監控法術清單 (Monitored Alert List)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/01_main_options.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/02_spell_list.jpg width=340][/td][/tr][tr][td align=center]整合 11 套主題、音效、語系選單、光環後端切換與 13 大模組快速入口[/td][td align=center]支援搜尋、專精篩選、右鍵選單、批次輸入與無效項目清理[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]法術進階條件 (Spell Conditions)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]即時效果預覽 (Live Preview Window)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/03_spell_conditions.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/04_live_preview.jpg width=340][/td][/tr][tr][td align=center]層數／高亮／紅字限制、自訂簡稱、極性與單位範圍 ([color=#d97706][b]unitScope[/b][/color]) 覆寫[/td][td align=center]免進戰鬥即時測試光效、扇形倒數、資源充能與屬性變化[/td][/tr][/table]

[hr]

[size=4][b][color=#0969da]2. 全域設定 5 大分頁 (Global Settings - 5 Tabs)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]一般設定 (General)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]框架排版 (Layout)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]字型與文字 (Fonts & Text)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/05_settings_t1_general.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/06_settings_t2_layout.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/07_settings_t3_text.jpg width=225][/td][/tr][tr][td align=center]全域開關、脫戰隱藏與原生效能設定[/td][td align=center]尺寸、間距、邊框色、成長方向與充能列[/td][td align=center]SharedMedia 字型熱套用與施法者名稱開關[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]冷卻與充能 (Cooldown & Charges)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]視覺與警示 (Visuals & Alerts)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/08_settings_t4_cooldown.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/09_settings_t5_fx.jpg width=340][/td][/tr][tr][td align=center]獨立光環／冷卻陰影開關、掃描指針與調色盤[/td][td align=center]戰鬥紅框閃爍、瀕死呼吸脈動與斬殺／反斬殺門檻[/td][/tr][/table]

[hr]

[size=4][b][color=#0969da]3. 主題選單、下拉與系統介面 (Themed Menus, Dropdowns & System)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]功能模組開關 (Module Toggles)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]關於插件資訊 (About Panel)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]Tooltip 加入監控彈窗 (Quick-Add Popup)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/10_module_toggles.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/11_about_panel.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/30_tooltip_popup.jpg width=225][/td][/tr][tr][td align=center]獨立切換各監控模組之事件監聽與資源[/td][td align=center]動態客戶端版號、API 基準與專案連結[/td][td align=center]滑鼠懸停 [color=#d97706][b]Ctrl + Alt[/b][/color] 秒加光環／冷卻／跨職業清單[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]小地圖右鍵快捷選單 (Minimap Menu)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]法術清單右鍵選單 (Alert Row Menu)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]主題樣式下拉選單 (11 Themes)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/12_minimap_context_menu.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/34_context_menu_spell_row.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/31_dropdown_theme.jpg width=225][/td][/tr][tr][td align=center]同步主題色之快捷入口與模組切換選單[/td][td align=center]一鍵編輯條件、加入聯動焦點與快速管理[/td][td align=center]經典石板金、FF7、WinXP、Win7、DOS 等 11 套[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]提示音效下拉選單 (Alert Sound Dropdown)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]多國語系下拉選單 (5 Locales)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/32_dropdown_sound.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/33_dropdown_locale.jpg width=340][/td][/tr][tr][td align=center]內建經典音效與 SharedMedia 第三方音效庫[/td][td align=center]自動偵測、繁中、簡中、英文、韓文、俄文即時切換[/td][/tr][/table]

[hr]

[size=4][b][color=#0969da]4. 獨立專業監控模組 (Dedicated Monitoring Modules)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]職業資源設定 (Player Resources)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]角色屬性與吸收量 (Player Stats)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]聯動焦點監控 (Synergy Focus)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/13_player_resource.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/14_player_stat.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/15_synergy_focus.jpg width=225][/td][/tr][tr][td align=center]雙版本職業資源拓樸、動態格數與漸層警戒[/td][td align=center]18+ 屬性／抗性／5SR 回魔與四合一飛龍速度[/td][td align=center]9 大來源自由組合、4 種視覺模式與集中監控[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]隊友定額光環追蹤 (Group Cap Aura)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]武器臨時附魔 (Weapon Enchants)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]圖騰狀態監控 (Totem Monitor)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/16_group_cap_aura.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/17_weapon_enchant.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/18_totem_panel.jpg width=225][/td][/tr][tr][td align=center]追蹤生命之花／癒合禱言／信標等缺額高亮提醒[/td][td align=center]主／副／遠程臨時附魔、框外小圖示與雙 Tooltip[/td][td align=center]火／地／水／風戰鬥安全槽位、發光與 15s 預覽[/td][/tr][/table]

[hr]

[size=4][b][color=#0969da]5. 法術庫、群組、Profile 與清理工具 (Catalog, Groups, Profile & Cleanup)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]全量法術庫與智慧預設 (Spell Catalog)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]群組分類與標籤管理 (Group Manager)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/19_spell_catalog.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/20_group_manager.jpg width=340][/td][/tr][tr][td align=center]雙版本專精樹狀目錄、天賦智慧同步與懸停說明[/td][td align=center]多對多戰術群組（爆發／減傷／控場／地面）與自訂標籤[/td][/tr][/table]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]職業 Profile 匯出／分享 (Profile Export)[/b][/color][/td][td width=50% align=center bgcolor=#2b4c7e][color=#ffffff][b]清理無效法術／物品 (Invalid Cleanup)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/21_profile_codec_export.jpg width=340][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/22_invalid_cleanup.jpg width=340][/td][/tr][tr][td align=center]8 大分類自選匯出／匯入、[color=#d97706][b]EAMAP2[/b][/color] 壓縮與向下相容 [color=#d97706][b]EAMAP1[/b][/color][/td][td align=center]兩階段掃描並批次移除空白說明或失效 ID 監控項目[/td][/tr][/table]

[hr]

[size=4][b][color=#0969da]6. 遊戲內實戰 HUD 與診斷驗證 (In-Game HUD & Diagnostics)[/color][/b][/size]

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]HUD 實戰模組 2x2 總覽卡 (HUD Showcase)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]除錯與測試診斷中心 (Debug Center)[/b][/color][/td][td width=33% align=center bgcolor=#2b4c7e][color=#ffffff][b]流程驗證與開發回灌 (Flow Test Runner)[/b][/color][/td][/tr][tr][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/27_hud_widgets_showcase.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/28_debug_center.jpg width=225][/td][td align=center][img=https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/29_flow_test.jpg width=225][/td][/tr][tr][td align=center]技能冷卻、職業資源條、斬殺提醒與定額光環[/td][td align=center]一鍵匯出精簡 AI 除錯報告、環境狀態與效能指標[/td][td align=center]遊戲內自動化流程驗證套件與結構化回報輸出[/td][/tr][/table]

[hr]

[size=5][b][color=#f8b700]⌨️ 命令列與斜線指令 (Command Line Reference)[/color][/b][/size]

EAM 提供豐富完整的斜線命令，主入口為 [color=#d97706][b]/eam[/b][/color] 或 [color=#d97706][b]/eventalertmod[/b][/color]（不分大小寫）：

[table width=98% cellspacing=1 cellpadding=6 border=1][tr][td align=center bgcolor=#2b4c7e][color=#ffffff][b]指令[/b][/color][/td][td align=center bgcolor=#2b4c7e][color=#ffffff][b]縮寫 / 別名[/b][/color][/td][td align=center bgcolor=#2b4c7e][color=#ffffff][b]說明[/b][/color][/td][/tr][tr][td][color=#d97706][b]/eam[/b][/color] 或 [color=#d97706][b]/eam opt[/b][/color][/td][td][color=#d97706][b]/eam option[/b][/color], [color=#d97706][b]/eam options[/b][/color][/td][td]開啟 EAM 主設定選單[/td][/tr][tr][td][color=#d97706][b]/eam preview[/b][/color][/td][td]無[/td][td]開啟獨立即時效果預覽小視窗（免進戰鬥測試變色、光效、扇形倒數與屬性）[/td][/tr][tr][td][color=#d97706][b]/eam reset[/b][/color][/td][td][color=#d97706][b]/eam resetpos[/b][/color], [color=#d97706][b]/eam center[/b][/color][/td][td][b]將 EAM 主視窗重置回螢幕正中央[/b]（解決視窗被拖出畫面找不到的問題）[/td][/tr][tr][td][color=#d97706][b]/eam list[/b][/color][/td][td]無[/td][td]顯示目前職業已啟用的監控清單（自身、目標、冷卻、物品、地面效果）[/td][/tr][tr][td][color=#d97706][b]/eam add <spellID>[/b][/color][/td][td][color=#d97706][b]/eam add player <spellID>[/b][/color][/td][td]新增指定法術 ID 至「自身光環」監控清單[/td][/tr][tr][td][color=#d97706][b]/eam add target [spellID][/b][/color][/td][td]無[/td][td]新增「目標光環」監控；若不輸入 ID 則開啟手動輸入與候選視窗[/td][/tr][tr][td][color=#d97706][b]/eam add cd <spellID>[/b][/color][/td][td][color=#d97706][b]/eam add cooldown <spellID>[/b][/color][/td][td]新增指定法術 ID 至「技能冷卻」監控清單[/td][/tr][tr][td][color=#d97706][b]/eam add item <itemID>[/b][/color][/td][td][color=#d97706][b]/eam add itemcooldown <itemID>[/b][/color][/td][td]新增指定物品 ID 至「物品冷卻」監控清單[/td][/tr][tr][td][color=#d97706][b]/eam remove <spellID>[/b][/color][/td][td][color=#d97706][b]/eam remove <player|target|cd|item> <ID>[/b][/color][/td][td]從指定監控類別中移除指定法術或物品 ID[/td][/tr][tr][td][color=#d97706][b]/eam lookup <名稱>[/b][/color][/td][td][color=#d97706][b]/eam l <名稱>[/b][/color][/td][td]依關鍵字模糊查詢目前職業可用法術候選與 Spell ID[/td][/tr][tr][td][color=#d97706][b]/eam lookupfull <全名>[/b][/color][/td][td][color=#d97706][b]/eam lf <全名>[/b][/color][/td][td]依完整名稱精確查詢目前職業可用法術候選與 Spell ID[/td][/tr][tr][td][color=#d97706][b]/eam showcast[/b][/color][/td][td][color=#d97706][b]/eam showc[/b][/color][/td][td]開始或停止記錄本次登入成功施放的法術（方便查詢自己剛放的技能 ID）[/td][/tr][tr][td][color=#d97706][b]/eam profile[/b][/color][/td][td][color=#d97706][b]/eam profile export[/b][/color], [color=#d97706][b]/eam profile import[/b][/color][/td][td]開啟 Profile 設定檔匯出／匯入與字串分享面板[/td][/tr][tr][td][color=#d97706][b]/eam enchant[/b][/color][/td][td][color=#d97706][b]/eam weapon[/b][/color], [color=#d97706][b]/eam we[/b][/color][/td][td]開啟武器臨時附魔設定面板（加 [color=#d97706][b]move[/b][/color] 切換移動模式）[/td][/tr][tr][td][color=#d97706][b]/eam totem[/b][/color][/td][td][color=#d97706][b]/eam totems [move/test][/b][/color][/td][td]開啟圖騰狀態監控設定面板（支援 [color=#d97706][b]move[/b][/color] 拖曳與 [color=#d97706][b]test[/b][/color] 15 秒預覽）[/td][/tr][tr][td][color=#d97706][b]/eam synergy[/b][/color][/td][td][color=#d97706][b]/eam synergy [move/test][/b][/color][/td][td]開啟聯動焦點監控設定面板（支援 [color=#d97706][b]move[/b][/color] 拖曳與 [color=#d97706][b]test[/b][/color] 模擬預覽）[/td][/tr][tr][td][color=#d97706][b]/eam groupaura[/b][/color][/td][td][color=#d97706][b]/eam groupaura [move/test][/b][/color][/td][td]開啟隊友定額光環追蹤設定面板（支援 [color=#d97706][b]move[/b][/color] 拖曳與 [color=#d97706][b]test[/b][/color] 15 秒預覽）[/td][/tr][tr][td][color=#d97706][b]/eam execute[/b][/color][/td][td][color=#d97706][b]/eam execute [move/test][/b][/color][/td][td]開啟斬殺與反斬殺提醒設定（支援 [color=#d97706][b]move[/b][/color] 拖曳與 [color=#d97706][b]test[/b][/color] 模擬預覽）[/td][/tr][tr][td][color=#d97706][b]/eam showcase[/b][/color][/td][td][color=#d97706][b]/eam showcase [scene][/b][/color][/td][td]開啟一鍵全螢幕展示截圖攝影棚（9 大場景與裁切參考線）[/td][/tr][tr][td][color=#d97706][b]/eam rune[/b][/color][/td][td][color=#d97706][b]/eam runes[/b][/color], [color=#d97706][b]/eam probe rune[/b][/color][/td][td]開啟死亡騎士 6 格符文槽位即時狀態、充能秒數與診斷 JSON 視窗[/td][/tr][tr][td][color=#d97706][b]/eam unitpower background <KEY>[/b][/color][/td][td]無[/td][td]標記指定背景資源缺少事件，啟動 0.5s demand-driven 共用取樣器[/td][/tr][tr][td][color=#d97706][b]/eam doctor[/b][/color][/td][td][color=#d97706][b]/eam validate[/b][/color][/td][td]執行客戶端 API 邊界與運行環境診斷報告[/td][/tr][tr][td][color=#d97706][b]/eam test [suite][/b][/color][/td][td][color=#d97706][b]/eam test live[/b][/color][/td][td]開啟遊戲內流程測試面板，或執行指定測試套件 ([color=#d97706][b]quick/core/boundary/aura121/all/live[/b][/color])[/td][/tr][tr][td][color=#d97706][b]/eam debug[/b][/color][/td][td][color=#d97706][b]/eam export[/b][/color][/td][td]開啟系統狀態與精簡 AI 除錯報告輸出視窗[/td][/tr][tr][td][color=#d97706][b]/eam debug ground <spellID>[/b][/color][/td][td]無[/td][td]測試並除錯特定地面技能之 Tooltip 持續時間解析[/td][/tr][tr][td][color=#d97706][b]/eam show[/b][/color] / [color=#d97706][b]/eam showtarget[/b][/color][/td][td][color=#d97706][b]/eam shows[/b][/color], [color=#d97706][b]/eam showt[/b][/color][/td][td]顯示 Retail 12.1 安全加入光環之操作指引（滑鼠懸停按 Ctrl+Alt）[/td][/tr][tr][td][color=#d97706][b]/eam help[/b][/color][/td][td][color=#d97706][b]/eam ?[/b][/color][/td][td]列出所有可用斜線命令說明[/td][/tr][/table]

[hr]

[size=5][b][color=#f8b700]🖱️ 快速操作指引：滑鼠懸停加入監控 (Ctrl+Alt Quick Add)[/color][/b][/size]

在遊戲中，您可以完全不需手動查詢法術 ID：
[b]1.[/b] 將滑鼠懸停於自身頭像、目標頭像的光環圖示，或快捷列上的技能/巨集/物品上。
[b]2.[/b] 同時按下鍵盤上的 [b][color=#d97706][b]Ctrl + Alt[/b][/color][/b] 組合鍵。
[b]3.[/b] 畫面即刻彈出 EAM 專屬加入視窗，一鍵將其指派至自身光環、目標光環、技能冷卻或物品冷卻監控清單中！

[hr]

[size=5][b][color=#f8b700]📦 安裝說明 (Installation)[/color][/b][/size]

[b]1.[/b] 前往 [url=https://github.com/ziyuefan/EventAlertModRemake/releases]GitHub Releases[/url] 下載最新版本之 [color=#d97706][b]EventAlertMod_MN_*.zip[/b][/color]。
[b]2.[/b] 解壓縮後將 [color=#d97706][b]EventAlertMod[/b][/color] 資料夾放置於魔獸世界安裝目錄：
　• 正式服路徑：[color=#d97706][b]World of Warcraft\_retail_\Interface\AddOns\EventAlertMod[/b][/color]
　• 永恆服路徑：[color=#d97706][b]World of Warcraft\_forever_\Interface\AddOns\EventAlertMod[/b][/color]
[b]3.[/b] 啟動遊戲，在角色選擇畫面確認「插件」清單中已勾選啟用 [color=#d97706][b]EventAlertMod[/b][/color]。

[hr]

[size=5][b][color=#f8b700]📜 版本更新歷史 (Beautified CHANGELOG.TXT)[/color][/b][/size]

[size=4][b][color=#f8b700]🔥 Retail 12.1.7 & Forever 1.60.1 重構與 Alpha 系列更新紀錄 (點擊展開/收合)[/color][/b][/size]
[quote]
[size=4][b][color=#0969da]🌟 [Retail 12.1.7 & Forever 1.60.1 Alpha 9.2] - 2026.12.28[/color][/b][/size]
• [b]主題連動右鍵選單系統 ([color=#d97706][b]ContextMenu[/b][/color] & [color=#d97706][b]ContextMenuBuilders[/b][/color]) [雙版本共通][/b]：
　• 建立完全同步 11 套主題色之右鍵選單，覆蓋 8 大介面元件（監控清單列、小地圖快捷選單、角色屬性列、職業資源列、群組管理列、主設定分類鈕、全量法術庫樹節點與移動錨點 Shift+右鍵）；全程戰鬥安全停用並具 5 閘門物品名稱補載。
• [b]獨立聯動焦點監控模組 ([color=#d97706][b]SynergyFocusService[/b][/color] & [color=#d97706][b]SynergyFocusPanel[/b][/color]) [雙版本共通][/b]：
　• 支援 9 大來源（自身／目標光環、技能 CD、物品 CD、武器附魔、圖騰、職業資源、角色屬性、姿態、目標血量）、每組 0~4 項自由增刪與 4 種視覺模式（角落／側邊／外環／燈號細條），主選單與 [color=#d97706][b]/eam synergy [move|test][/b][/color] 可獨立操作並支援清單右鍵一鍵加入。
• [b]隊友定額光環追蹤模組 ([color=#d97706][b]GroupCapAuraService[/b][/color] & [color=#d97706][b]GroupCapAuraPanel[/b][/color]) [雙版本共通][/b]：
　• 追蹤全隊僅限 1~4 個的關鍵友善光環（如生命之花、癒合禱言、信標、大地之盾），內建雙版本職業預設、缺額即時高亮提醒、15 秒預覽與 [color=#d97706][b]/eam groupaura [move|test][/b][/color]。
• [b]斬殺與反斬殺三軌提醒模組 ([color=#d97706][b]ExecuteAlertService[/b][/color]) [雙版本共通][/b]：
　• 於 Tab 5（視覺與警示）新增門檻設定與 [color=#d97706][b]/eam execute [move|test][/b][/color]，透過原生 Step Curve 安全偵測目標高低血量區間，支援獨立圖示、全螢幕閃爍與聯動焦點來源。
• [b]雙軌姿態服務 ([color=#d97706][b]StanceService[/b][/color]) 與自身光環單位範圍 ([color=#d97706][b]unitScope[/b][/color])[/b]：
　• 解決 Forever 1.60.1 部分姿態無光環限制；自身光環新增「僅玩家／僅寵物／僅玩家及寵物（預設）」三段範圍篩選並貫穿雙後端與 Profile 分享。
• [b]無效法術清理工具、Ctrl+Alt 跨職業加入與原生 CVar 整合[/b]：
　• 清單新增「清理無效」按鈕批次移除空白說明或失效 ID；Ctrl+Alt 彈窗新增「加入跨職業增減益清單」且新加入光環預設取消「僅顯示玩家施放」；整合原生 [color=#d97706][b]/console tooltipShowAuraCasterNames 1[/b][/color]（戰鬥遞延安全切換）。
• [b]雙版本全量法術庫更新與全螢幕展示截圖攝影棚 ([color=#d97706][b]ShowcaseStudio[/b][/color])[/b]：
　• Retail 12.1.7 納入惡魔獵人噬滅者 (1480) 並排除無效專精 1229376，Forever 改由 [color=#d97706][b]ForeverCatalog[/b][/color] 提供專屬樹狀目錄與預設監控；新增一鍵全螢幕展示截圖攝影棚（[color=#d97706][b]/eam showcase[/b][/color]，9 大場景、8px 洋紅裁切框、1.30s 防覆蓋連拍與座標 JSON）。
• [b]缺陷修復與穩定性加固[/b]：
　• 徹底修復 Profile 匯出／匯入全管線（翻新 [color=#d97706][b]ProfileCodecPanel[/b][/color] 深色捲動框／滾輪／清空鈕／底部對齊，修補 [color=#d97706][b]ProfileCodec[/b][/color] 空字串與髒欄位清洗、[color=#d97706][b]SavedVariables[/b][/color] [color=#d97706][b]EAM.UI.Renderer[/b][/color] 路由與資源取代保留 [color=#d97706][b]schema[/b][/color]/數值 [color=#d97706][b]specs[/b][/color]、[color=#d97706][b]Util.compressString[/b][/color] 參數相容）；
　• 修復 [color=#d97706][b]Options.lua[/b][/color] [color=#d97706][b]openConditionsFrame[/b][/color] 偶發 nil 呼叫錯誤；
　• 修復 Showcase 攝影棚退出後按鈕失效需 [color=#d97706][b]/reload[/b][/color] 與 [color=#d97706][b]S8[/b][/color] 分頁重複問題（UI/HUD 快照分離、兩階段父優先還原、停用遮罩滑鼠、同步右鍵選單列層級與 [color=#d97706][b]TotemService[/b][/color]/[color=#d97706][b]StanceService[/b][/color] 預覽清理）。
• [b]5 語系完整同步[/b]：繁中、簡中、英文、韓文、俄文同步新增逾 200 組詞條。

[size=4][b][color=#0969da]🌟 [Retail 12.1.7 & Forever 1.60.1 Alpha 9.1] - 2026.12.25[/color][/b][/size]
• [b]正式服 12.1.7 (Interface [color=#d97706][b]120107[/b][/color]) 支援與跨版本相容更新 [雙版本共通][/b]：
　• 補齊正式服 12.1.7（[color=#d97706][b]120107[/b][/color]，向下相容 [color=#d97706][b]120105[/b][/color] / [color=#d97706][b]120100[/b][/color] / [color=#d97706][b]120007[/b][/color]）TOC 介面支援並完整保留 Forever 1.60.1 ([color=#d97706][b]16001[/b][/color]) 雙引擎功能；強化共用武器附魔原生採樣之安全數值守衛，即時狀態面板改為動態讀取實際客戶端版號。
• [b]自身減益預渲染原生群組 ([color=#d97706][b]EAM_GROUP_PLAYER_DEBUFF_AUTO[/b][/color]) 與單筆光環極性切換 ([color=#d97706][b]auraFilter[/b][/color]) [雙版本共通][/b]：
　• 因應正式服 12.1+ 與永恆 1.60.1 原生光環政策禁止對玩家自身減益依 SpellID 點名過濾，EAM 於脫戰時預先渲染 8~10 顆原生減益槽位並交由暴雪引擎在戰鬥／副本／首領戰中零污染自動填入；
　• 於「自身光環」介面提供 5 種模式切換（全部減益 [預設] / 魔法・詛咒・疾病・中毒 / 僅自身可驅散 / 僅首領・重要減益 / 關閉）與「自身減益獨立換行顯示」開關（共用自身光環錨點）；
　• 單筆條件視窗新增「光環極性」（預設 / 增益 [color=#d97706][b]HELPFUL[/b][/color] / 減益 [color=#d97706][b]HARMFUL[/b][/color]）循環按鈕、支援 [color=#d97706][b]/eam add <unit> <spellID> [buff|debuff][/b][/color]、固定槽位防劫持守衛與 [color=#d97706][b]ProfileCodec[/b][/color] 分享。
• [b]光環與冷卻獨立倒數陰影、掃描指針開關與調色盤 [雙版本共通][/b]：
　• 於「冷卻與充能 (Tab 4)」拆分為「顯示光環倒數陰影」與「顯示冷卻倒數陰影」，關閉時同步抑制扇形陰影、掃描指針與冷卻完成閃光；
　• 新增「顯示倒數掃描指針」（預設關閉）與「指針顏色」調色盤（預設經典金色，設純白可還原暴雪原始亮光），支援 0% 透明度純指針模式，貫穿原生光環、通用渲染器、圖騰模組、即時預覽與 [color=#d97706][b]ProfileCodec[/b][/color]。
• [b]目標光環施法者名稱開關 ([color=#d97706][b]showCasterName[/b][/color]) [雙版本共通][/b]：
　• 於「字型與文字 (Tab 3)」新增「顯示目標光環施法者名稱」（預設關閉），消除預設狀態下目標 DEBUFF 圖示上方自動顯示施法者玩家名字的干擾，開啟時即時觸發原生容器安全重建。
• [b]主設定面板編譯期限制修復[/b]：對 [color=#d97706][b]UI/Options.lua[/b][/color] 內 8 個獨立分頁與彈窗區段實作作用域隔離，徹底解決超過 Lua 5.1 200 區域變數上限導致設定介面無法載入的問題。
• [b]永恆 1.60.1 (繁中: 永恆 / 簡中: 无限) 團本跨職業 DEBUFF 等級家族修復與補齊 [Forever 1.60.1 專屬][/b]：
　• 修正魯莽詛咒誤混入虛弱詛咒 ID 的問題並拆出完整魯莽／虛弱詛咒家族，同時補齊語言詛咒、生命虹吸、挫志咆哮、智慧／光明／十字軍審判、毒蠍釘刺與盜賊破甲全等級家族，提升監控隊友各等級 DEBUFF 之命中率。
• [b]永恆 1.60.1 (繁中: 永恆 / 簡中: 无限) 獵人／遠程角色屬性監控與知識校準 [Forever 1.60.1 專屬][/b]：
　• 新增 Forever 專屬「遠程攻擊強度 ([color=#d97706][b]rangedAttackPower[/b][/color])」與「遠程攻速 ([color=#d97706][b]rangedSpeed[/b][/color], 預設 2 位小數與秒數後綴 e.g. [color=#d97706][b]2.55s[/b][/color])」，懸停 Tooltip 即時顯示攻速、傷害區間、DPS 與弓／槍／弩／投擲／魔杖熟練度；
　• 修復 [color=#d97706][b]GetRangedHaste()[/b][/color] 雙回傳箭袋加速（如 [color=#d97706][b]10.0%[/b][/color]）遺失與卸下箭袋未歸零問題，修正 [color=#d97706][b]crit[/b][/color] 改取近戰／遠程／法術三系最大值，並於 [color=#d97706][b]haste[/b][/color]／[color=#d97706][b]crit[/b][/color]／[color=#d97706][b]attackPower[/b][/color]／[color=#d97706][b]agility[/b][/color] Tooltip 補齊明細與獵人加速僅影響遠程說明。
• [b]5 語系完整同步[/b]：繁中、簡中、英文、韓文、俄文同步新增 27 組設定、屬性與懸停提示詞條。

[size=4][b][color=#0969da]🌟 [Retail 12.1.5 & Forever 1.60.1 Alpha 9.0] - 2026.11.16[/color][/b][/size]
• [b]獨立圖騰狀態監控模組與專屬設定面板 ([color=#d97706][b]TotemService[/b][/color] & [color=#d97706][b]TotemPanel[/b][/color]) [雙版本共通][/b]：
　• 預先建立非戰鬥安全 HUD 槽位框體並與通用 Renderer 解耦，徹底修復戰鬥中施放圖騰因 [color=#d97706][b]combatDeferred[/b][/color] 或過嚴 Secret 檢查而無法顯示的問題；
　• 提供獨立主題連動設定面板（[color=#d97706][b]/eam totem[/b][/color]），涵蓋火/地/水/風槽位開關、作用中與到期發光高亮、警戒門檻、節流音效、自由座標調整與 15 秒模擬預覽 ([color=#d97706][b]/eam totem test[/b][/color])。
• [b]獨立武器臨時附魔模組、專屬面板與雙 Tooltip ([color=#d97706][b]WeaponEnchantService[/b][/color] & [color=#d97706][b]WeaponEnchantPanel[/b][/color]) [雙版本共通][/b]：
　• 雙軌原生 API 優先採樣 [color=#d97706][b]C_PaperDollInfo.GetTemporaryEnchantmentInfo(slot)[/b][/color] 與 Forever [color=#d97706][b]C_Item.GetWeaponEnchantInfo(slot - 16)[/b][/color]（保留 [color=#d97706][b]GetWeaponEnchantInfo()[/b][/color] 備援），追蹤主手 ([color=#d97706][b]Slot 16[/b][/color])、副手 ([color=#d97706][b]Slot 17[/b][/color]) 與遠程 ([color=#d97706][b]Slot 18[/b][/color]) 臨時附魔（磨刀石、油類、毒藥、薩滿灌注、聖騎士神聖儀式與魚餌）。
　• 提供獨立設定面板（主選單獨立入口「★ 武器臨時附魔監控」／[color=#d97706][b]/eam enchant[/b][/color]／動態連動 11 套主題配色），支援「角落／框外附魔小圖示」（[color=#d97706][b]badgeOutside[/b][/color] 提權防 Glow 遮擋）、武器介紹＋附魔說明並排雙重 Tooltip、缺附魔與到期發光及節流音效、自由座標調整與移動 HUD。
• [b][Forever 1.60.1 永恆服專屬] 11 大角色屬性實機校準與原生 Tooltip 知識引擎[/b]：
　• 依實機面板數據精確校準 11 大屬性換算公式與規則（[color=#d97706][b]14 AP = 1 DPS[/b][/color]、防禦 [color=#d97706][b]440[/b][/color] 點首領免暴、護甲 [color=#d97706][b]75.00%[/b][/color] 免傷上限、智力提高武器技能提升機率、精神坐下或躺下生命力恢復提高 [color=#d97706][b]33%[/b][/color]、閃躲正側面規則與招架提速 Parry Haste），新增 [color=#d97706][b]attackPower[/b][/color]、[color=#d97706][b]dodge[/b][/color]、[color=#d97706][b]parry[/b][/color]、[color=#d97706][b]block[/b][/color] 並實裝 HUD/面板原生 [color=#d97706][b]GameTooltip[/b][/color]。
• [b][Forever 1.60.1 永恆服專屬] 法力屬性、5 秒精神回魔三態提醒與全螢幕持續藍色泛光[/b]：
　• 擴展 [color=#d97706][b]mana[/b][/color] 屬性監控，深度整合 5SR 狀態機：StatusBar 冰晶藍／暗琥珀雙色反差、圖示 [color=#d97706][b]LibButtonGlow[/b][/color]、文字 [color=#d97706][b]1.32x[/b][/color] 放大／[color=#d97706][b]%.1fs[/b][/color] 懲罰倒數，並於 [color=#d97706][b]CombatFlash.lua[/b][/color] 新增常駐柔和暗角藍色泛光圖層 [color=#d97706][b]EAM_SpiritActiveGlowFrame[/b][/color]。
• [b][Forever 1.60.1 永恆服專屬] 職業資源清單過濾與法術全等級自動啟動[/b]：
　• 修正資源設定面板過濾邏輯，自動對齊永恆服經典資源拓樸（法力、怒氣、能量與 5 星連擊點數）排除正式服雜訊；登入自動啟動 [color=#d97706][b]SpellRankService[/b][/color] 索引法術書全部等級。
• [b]光環脫戰自動隱藏 (Hide Auras Outside Combat) [雙版本共通][/b]：
　• 於一般設定提供全域開關，並於單技能條件提供「跟隨全域／強制開／強制關」三態覆寫，全面打通 Legacy [color=#d97706][b]AuraService[/b][/color] 與 Retail 12.1+ 原生光環容器。
• [b]預設冷卻倒數陰影透明度調降至 50% ([color=#d97706][b]cooldownSwipeAlpha = 0.5[/b][/color])[/b]：全面調降轉圈遮罩透明度預設值與重設值，讓技能與光環圖示在倒數期間更清晰易辨。
• [b]Forever 名稱校準與雙語同步[/b]：繁體中文 ([color=#d97706][b]zhTW[/b][/color]) 統一為「永恆」、簡體中文 ([color=#d97706][b]zhCN[/b][/color]) 統一為「无限」，5 語系字典檔 100% 對齊。

[size=4][b][color=#0969da]🌟 [Retail 12.1.5 & Forever 1.60.1 Alpha 8.9] - 2026.11.08[/color][/b][/size]
• [b]雙版本無縫統一架構 (Multi-Flavor Unified Architecture)[/b]：
　• 採用單一插件目錄與單一 TOC 內聯條件載入技術 ([color=#d97706][b][AllowLoadGameType camelot, forever][/b][/color])，同時支援《至暗之夜》正式服 (Retail 12.1.5) 與《魔獸世界：永恆 / 無限》經典永恆服 (Forever 1.60.1)。
　• 執行期自動偵測遊戲環境 ([color=#d97706][b]EAM.detectGameFlavor[/b][/color])，零效能耗損隔離各版本專屬資料層與業務邏輯。
　• 零分配記憶體架構：跨版本核心引擎、原生 C++ 倒數排程器 ([color=#d97706][b]TimedSignalMap[/b][/color]) 與狀態物件池 ([color=#d97706][b]StatePool[/b][/color]) 100% 共通共享。
• [b][Forever 1.60.1 永恆服專屬] 全鏈路法術技能等級 (Spell Rank) 整合與暴雪原生容器相容[/b]：
　• 新增 [color=#d97706][b]SpellRankService[/b][/color] 與靜態多等級法術家族目錄 [color=#d97706][b]ForeverCatalog.FOREVER_SPELL_RANK_FAMILIES[/b][/color]，動態展開原生光環容器 [color=#d97706][b]candidateFilters.includeSpellIDs[/b][/color]，實現單一槽位無重複圖示無縫匹配全部等級（支援降階施法 Downranking 與隊友 Buff）。
　• 地面效果 [color=#d97706][b]GroundEffectService[/b][/color] 與選項介面 [color=#d97706][b]Options.lua[/b][/color] 支援法術等級 subtext (如 [color=#d97706][b][等級 4][/b][/color]) 顯示。
• [b][Forever 1.60.1 永恆服專屬] 經典五大魔法抗性 (Five Magic Resistances) 監控[/b]：
　• 於人物屬性面板支援秘法、火焰、冰霜、自然、暗影五大抗性，整合 [color=#d97706][b]UnitResistance("player", damageClass)[/b][/color] 以 [color=#d97706][b]effectiveRes[/b][/color] 為核心顯示，支援自訂達標警戒紅框與進度條。
• [b][Forever 1.60.1 永恆服專屬] 精神 (Spirit) 5 秒回魔規則偵測、MP5/HP5 雙恢復數值提醒與 Active 視覺動畫[/b]：
　• 精準偵測施放法力消耗技能後的 5 秒不回魔規則 (5-Second Rule: 5SR)，整合 [color=#d97706][b]GetManaRegenFromSpirit[/b][/color] (x5 MP5) 與 [color=#d97706][b]GetHealthRegenFromSpirit[/b][/color] (x0.75x5 HP5)；
　• 支援 [color=#d97706][b]FULL[/b][/color] (精神+5秒回魔/回血)、[color=#d97706][b]REGEN_ONLY[/b][/color] (僅回魔/回血) 與 [color=#d97706][b]STAT_ONLY[/b][/color] 三種數值顯示模式；
　• 提供 Active 醒目提醒（圖示發光邊框 / 無圖示文字 1.32x 放大與 1.45x 脈衝彈跳 + 冰晶藍亮色），並可選啟用全螢幕藍色邊框閃爍 ([color=#d97706][b]CombatFlash.triggerSpiritActive()[/b][/color])。
• [b][Forever 1.60.1 永恆服專屬] 經典 60 級職業資源拓樸 (Classic 60-Level Player Resource Topology)[/b]：
　• 完美支援經典 60 級 9 大職業經典能量機制：獵人法力與寵物集中值 (Mana / Focus)、術士法力與靈魂碎片 (Mana / Soul Shards)、德魯伊四形態切換 (法力 / 怒氣 / 能量 / 連擊點數)、盜賊能量與連擊點數、戰士怒氣、聖騎士/牧師/薩滿/法師純法力體系。
• [b][Forever 1.60.1 永恆服專屬] 經典人物屬性與狀態即時監控 (Classic Character Stats & State Monitor)[/b]：
　• 精神回魔五秒規則 ([color=#d97706][b]SPIRIT_MANA_REGEN[/b][/color])：整合 [color=#d97706][b]GetManaRegenFromSpirit[/b][/color] 與 [color=#d97706][b]GetHealthRegen[/b][/color]，精準提供施法中與脫離 5 秒規則後的高低回魔數值監控。
　• 防禦技能監控 ([color=#d97706][b]DEFENSE_SKILL[/b][/color])：整合 [color=#d97706][b]UnitDefenseSkill[/b][/color]，防禦性判定回傳數值安全性，即時反映當前防禦技能與免爆門檻。
　• 獵人寵物快樂度與忠誠度 ([color=#d97706][b]PET_HAPPINESS[/b][/color])：整合 [color=#d97706][b]C_PetInfo[/b][/color]，即時監控寵物心情狀態 (不快 / 高興 / 快樂) 與忠誠度階段。
　• 遠程彈藥剩餘需求 ([color=#d97706][b]AMMO_STATUS[/b][/color])：整合 [color=#d97706][b]UnitUsesAmmo[/b][/color] 與 [color=#d97706][b]C_PaperDollInfo[/b][/color]，於箭矢或子彈存量不足時即時提供視覺警報。
　• 護甲穿透與偏斜打擊率 ([color=#d97706][b]ARMOR_PENETRATION[/b][/color] & [color=#d97706][b]GLANCING_BLOW[/b][/color])：精確計算經典 60 級物理輸出核心參數。
• [b][Forever 1.60.1 永恆服專屬] 經典核心法術預設警報與啟發規則 (Forever Default Alerts & Spell Heuristics)[/b]：
　• 內建 9 大職業經典 60 核心觸發預設監控（法師節能施法/秘法強化、戰士壓制/斬殺/狂怒/亂擊、盜賊還擊/無情打擊、獵人強化雄鷹守護等）與熱門飾品附魔。
　• 啟發式規則深度支援法術等級 ([color=#d97706][b]SpellInfoService.isSpellBookItemLowRank[/b][/color]) 與經典觸發條件（閃躲後壓制、招架後還擊、目標 20% 血量斬殺）。
• [b][Retail 12.1.5 專屬] 原生光環層數與持續時間雙條支援 (Native Aura Application & Duration Bars)[/b]：
　• 深度實裝 12.1.5 [color=#d97706][b]CustomAuraButton:SetApplicationBar[/b][/color] 與 [color=#d97706][b]SetDurationBar[/b][/color] 原生條狀計量管線。
　• 採用頂底互斥排版（層數條錨定於頂部、持續時間條錨定於底部），文字倒數與計量圖形互不干擾。
　• 支援層數自訂上限 ([color=#d97706][b]applicationBarMax: 1~20[/b][/color]) 與原生門檻過濾 ([color=#d97706][b]applicationBarMin / minApplications[/b][/color])，並具備舊版文字疊層自動降級。
　• 原生平滑緩動：精確支援 [color=#d97706][b]Enum.StatusBarInterpolation.ExponentialEaseOut[/b][/color]，疊層增減絲滑無比。
• [b][Retail 12.1.5 專屬] 原生光環 Pandemic 三態呼吸微動動畫與進場光暈 (Native Aura 3-Stage Pandemic & Lifecycle Animations)[/b]：
　• 深度適配 12.1.5 Native Aura 容器之 [color=#d97706][b]AddPandemicEnterAnimation[/b][/color] (One-shot Pop 放大)、[color=#d97706][b]AddPandemicActiveAnimation[/b][/color] (窗口期循環心跳呼吸 Breathing Loop) 與 [color=#d97706][b]AddPandemicLeaveAnimation[/b][/color] (平滑淡出還原) 原生動畫 API。
　• 導入 [color=#d97706][b]AddAuraShownAnimation[/b][/color] 與 [color=#d97706][b]AddAuraAssignedAnimation[/b][/color] 大招與重要 Proc 進場動感光暈，帶來視網膜級流暢視覺。
　• 嚴格 Secret Aspect 隔離：封印 [color=#d97706][b]GetProgress[/b][/color] 查詢與戰鬥中換親，徹底防範 Taint 污染。
• [b][Retail 12.1.5 專屬] 12.1.5 原生 Pandemic 結餘窗口精確判斷 (12.1.5 Native Pandemic Carry-Over Duration Precision)[/b]：
　• 採用 [color=#d97706][b]C_UnitAuras.GetRefreshCarryOverDuration[/b][/color] 精準結餘時間計算，嚴格於結餘小於等於 30% 基礎持續時間時觸發 Pandemic 傳染補 Dot 提醒，避免提前補 Dot 浪費剩餘時間。
　• 舊版客戶端平滑降級至 [color=#d97706][b]C_UnitAuras.GetRefreshExtendedDuration[/b][/color] 擴展時長評估，確保全版本 DoT 補法時機精準無誤。
• [b][Retail 12.1.5 專屬] 玩家職業資源動態格數分割、雙色漸層與條件式警戒系統 (Dynamic/Custom StatusBar Segments, Custom Gradient Colors & Conditional Alerts)[/b]：
　• 點數型資源自動對齊角色上限與自訂分割格數：連擊點數 (5/6/7)、真氣 (5/6)、喚能師龍能/精華 (5/6)、聖能 (5)、靈魂裂片 (5)、秘法充能 (4)、符文 (6) 現已自動依據角色實際上限 ([color=#d97706][b]UnitPowerMax[/b][/color]) 即時分割 StatusBar 格線與底部子格，並於「條形與尺寸」新增「自訂分割格數 (0=自動, 1~20)」滑桿。
　• 自訂條形單色與雙色漸層：於「條形與尺寸」新增「條形色彩模式」（預設職業動態色、自訂單色、自訂雙色漸層）及起點／終點調色盤，支援水平與垂直漸層渲染。
　• StatusBar 條件式警戒擴充：於「顯示與模式」新增「條件判定」（[color=#d97706][b]>=[/b][/color] 高於或等於門檻 / [color=#d97706][b]<=[/b][/color] 低於或等於門檻）、「條件達成時變色」（含警戒顏色調色盤）及「條件達成時播放音效」（邊緣觸發防洗頻提示音）。
• [b][Retail 12.1.5 專屬] 喚能師專用資源「龍能」五語系官方術語校準 (Evoker Essence 5-Locale Blizzard Terminology Calibration)[/b]：
　• 全面校準喚能師專用資源於全語系之暴雪官方術語命名（繁體中文「龍能」、簡體中文「精华」、英文「Essence」、韓文「정수」、俄文「Сущность」），確保介面選單、狀態條標籤與提示訊息 100% 精準對齊各語系官方客戶端。
• [b][雙版本共通] 零 GC 原生排程器深度擴展 (Zero-Alloc TimedSignalMap Scheduler Engine)[/b]：
　• 深度整合 12.1.5 [color=#d97706][b]C_Timer.NewTimedSignalMap[/b][/color]、[color=#d97706][b]TimerUtil.CreateTimedSignalCallbackMap[/b][/color] 與 [color=#d97706][b]C_Timer.CreateTimedSignalCallbackMap[/b][/color] 原生鍵值排程機制，在支援的客戶端上由暴雪 C++ 引擎直接託管圖示倒數與定時信號。
　• 實現重複定時重設零記憶體配置 (Zero-Alloc Key Rescheduling)，大幅降低垃圾回收 (GC) 開銷。
　• 內建優雅降級代理，非 12.1.5 環境平滑 fallback 至自主維護狀態機。
• [b][雙版本共通] 智慧音訊防洪閘門 (Intelligent Audio Floodgate)[/b]：
　• 於 [color=#d97706][b]C_UnitAuras.AddAuraSound[/b][/color] 與 [color=#d97706][b]MediaService.playSound[/b][/color] 雙向注入 [color=#d97706][b]audioThrottle[/b][/color] 節流防護（預設 0.3s，範圍 0.05s~5.0s），杜絕多目標 DoT 頻繁刷新或層數暴漲時引發連續音效轟炸的現象。
• [b][雙版本共通] 4K 視網膜級物理像素對齊 (Retina Pixel Snapping & Zero-Flicker Frame Initialization)[/b]：
　• 於 NativeAuraRenderer 與 PowerRenderer（資源條與 20 格分割點）全面實裝 [color=#d97706][b]SetRoundLayoutToNearestPixel[/b][/color] 原生像素捨入，消除 1px 線條發虛或粗細不均。
　• 引入 [color=#d97706][b]CreateFrameWithOptions[/b][/color] 隱藏預建立機制，徹底消除圖示首次生成時的瞬間畫面閃爍。
• [b][雙版本共通] 暴雪 12.1.5 原生 C++ 數學、字串與表格加速庫整合 (Native C++ Math, String & Table Acceleration)[/b]：
　• 實裝針對 Retail 12.1.5 暴雪原生底層 C++ 最佳化工具函數庫：
　• 數學加速：[color=#d97706][b]math.clamp[/b][/color]、[color=#d97706][b]math.saturate[/b][/color]、[color=#d97706][b]math.round[/b][/color]、[color=#d97706][b]math.lerp[/b][/color]、[color=#d97706][b]math.normalize[/b][/color]、[color=#d97706][b]math.sign[/b][/color]、[color=#d97706][b]math.remap[/b][/color]、[color=#d97706][b]math.wrap[/b][/color]、[color=#d97706][b]math.isfinite[/b][/color]、[color=#d97706][b]math.isnan[/b][/color]、[color=#d97706][b]math.isinf[/b][/color]。
　• 字串加速：[color=#d97706][b]string.contains[/b][/color]、[color=#d97706][b]string.ltrim[/b][/color]、[color=#d97706][b]string.rtrim[/b][/color]、[color=#d97706][b]string.startswith[/b][/color]、[color=#d97706][b]string.endswith[/b][/color]。
　• 表格加速：[color=#d97706][b]table.isempty[/b][/color]、[color=#d97706][b]table.contains[/b][/color]、[color=#d97706][b]table.indexof[/b][/color]、[color=#d97706][b]table.removeunordered[/b][/color]、[color=#d97706][b]table.removevalue[/b][/color]、[color=#d97706][b]table.keys[/b][/color]、[color=#d97706][b]table.values[/b][/color]。
　• 防禦性向下相容 (Defensive Polyfills)：在舊版客戶端中自動啟用高效率 Lua 降級實作，兼具極致效能與跨版本無損相容性。
• [b][雙版本共通] 暴雪 12.1+ 原生 C_EncodingUtil 與 Deflate 壓縮設定檔字串整合 (ProfileCodec EAMAP2: Native Encoding & Compression)[/b]：
　• 支援以全新「EAMAP2:」格式匯出分享字串，全面整合暴雪 12.1+ 原生 [color=#d97706][b]C_EncodingUtil[/b][/color] 序列化與 Deflate 壓縮，大幅縮減字串長度達 60%~75%，並完美向下相容舊版「EAMAP1:」純文字 Base64 字串匯入。
• [b][雙版本共通] 原生布林色彩安全轉換與無污染渲染 (C_CurveUtil EvaluateColorFromBoolean Integration)[/b]：
　• 採用 [color=#d97706][b]C_CurveUtil.EvaluateColorValueFromBoolean[/b][/color] 與 [color=#d97706][b]EvaluateColorFromBoolean[/b][/color] 處理秘密布林值 (Secret Booleans)，消除 Lua 分支比對造成的潛在 Taint 污染，確保技能可用性與超出射程透明度/灰階平滑渲染。
• [b][雙版本共通] 原生引擎效能遙測模組 (C_AddOnProfiler Native Engine Profiling Telemetry)[/b]：
　• 整合暴雪 12.1+ [color=#d97706][b]C_AddOnProfiler[/b][/color] 原生分析器，提供即時近期平均耗時 ([color=#d97706][b]RecentAverageTime[/b][/color])、峰值耗時 ([color=#d97706][b]PeakTime[/b][/color]) 與超限統計 ([color=#d97706][b]CountTimeOver1Ms[/b][/color])，可透過 [color=#d97706][b]/eam metrics[/b][/color] 檢視插件健康度。
• [b][雙版本共通] 暴雪 12.1+ C_CombatAudioAlert 戰鬥語音 TTS 整合 (MediaService TTS Alerting)[/b]：
　• 整合 [color=#d97706][b]C_CombatAudioAlert.SpeakText[/b][/color] 與 [color=#d97706][b]C_VoiceChat[/b][/color] 雙軌語音合成 (TTS)，支援自訂提醒文字之語音朗讀與防重疊機制。
• [b][雙版本共通] 原生斷法鎖系與失控冷卻偵測 (Loss of Control Cooldown Duration Integration)[/b]：
　• 整合 [color=#d97706][b]C_Spell.GetSpellLossOfControlCooldownDuration[/b][/color] 與 [color=#d97706][b]LOSS_OF_CONTROL_UPDATE[/b][/color] 事件，精確偵測被斷法或特定系別受控時的原生冷卻時長與 DurationObject 倒數。
• [b][雙版本共通] 原生治療與吸收量預測計算機整合 (Native Heal & Absorb Prediction Calculator Integration)[/b]：
　• 整合 [color=#d97706][b]CreateUnitHealPredictionCalculator[/b][/color] 與 [color=#d97706][b]UnitGetDetailedHealPrediction[/b][/color] 原生預測計算機，提供高精度傷害吸收盾量 ([color=#d97706][b]GetDamageAbsorbs[/b][/color]) 與治療吸收量 ([color=#d97706][b]GetHealAbsorbs[/b][/color]) 即時統計。
• [b]核心穩定性修復 (Core Stability & Bug Fixes)[/b]：
　• 永恆服失控冷卻秘密數值比較崩潰修復 ([color=#d97706][b]CooldownService.lua:963[/b][/color] Secret Number [color=#d97706][b]locDur > 0[/b][/color] comparison fix)。
　• 永恆服光環全量更新秘密布林值崩潰修復 ([color=#d97706][b]AuraService.lua:939[/b][/color] Secret Boolean [color=#d97706][b]isFullUpdate[/b][/color] test fix)。
　• 戰鬥紅框與發光外框秘密數值比較加固 ([color=#d97706][b]CombatFlash.lua[/b][/color] & [color=#d97706][b]LibButtonGlow-1.0.lua[/b][/color] Secret Number protection)。
　• 玩家職業資源設定範圍切換錯誤修復 ([color=#d97706][b]PlayerResourcePanel.lua:672[/b][/color] forward declaration nil call fix)。
　• 原生 [color=#d97706][b]TimedSignalMap[/b][/color] C++ 物件唯讀保護與代理封裝 ([color=#d97706][b]TimedSignalMap Proxy Wrapper Fix[/b][/color])。
　• 表格工具值刪除傳回一致性修復 ([color=#d97706][b]tableRemoveValue[/b][/color] boolean return consistency)。

[size=4][b][color=#0969da]🌟 [Retail 12.1.5 Alpha 8.8] - 2026.10.23[/color][/b][/size]
• [b]魔獸世界 12.1.5 正式服全面適配與原生 C++ 加速庫 (Retail 12.1.5 Compatibility & Native Acceleration)[/b]：
　• [b]TOC 介面升級[/b]：全面適配魔獸世界正式服 12.1.5 版本號（Interface: [color=#d97706][b]120105[/b][/color]），持續無縫向下相容 [color=#d97706][b]120100[/b][/color] 與 [color=#d97706][b]120007[/b][/color] 客戶端。
　• [b]暴雪 12.1.5 原生底層 C++ 加速[/b]：整合暴雪底層數學庫 ([color=#d97706][b]math.clamp[/b][/color], [color=#d97706][b]math.saturate[/b][/color], [color=#d97706][b]math.round[/b][/color], [color=#d97706][b]math.lerp[/b][/color] 等)、字串庫 ([color=#d97706][b]string.contains[/b][/color], [color=#d97706][b]string.startswith[/b][/color] 等) 與表格庫 ([color=#d97706][b]table.isempty[/b][/color], [color=#d97706][b]table.contains[/b][/color] 等)，並具備防禦性向下相容 (Polyfills)。
• [b]原生 TimedSignalMap 零分配排程器升級 (Zero-Alloc TimedSignalMap Scheduler)[/b]：
　• 深度整合 12.1.5 [color=#d97706][b]C_Timer.NewTimedSignalMap[/b][/color] 原生鍵值排程機制，由暴雪 C++ 引擎直接託管倒數計時與定時信號，舊版客戶端自動平滑切換至自主狀態機，達成定時器重設零記憶體配置 (Zero-Alloc Key Rescheduling)。
• [b]12.1.5 原生 Pandemic 結餘窗口精確判斷與動畫支援 (12.1.5 Native Pandemic Carry-Over Precision & Animations)[/b]：
　• 採用 [color=#d97706][b]C_UnitAuras.GetRefreshCarryOverDuration[/b][/color] 精準結餘時間計算，嚴格於結餘小於等於 30% 基礎時長時觸發補 DoT 提示，杜絕提早補 DoT 損失秒數。
　• 深度對接 12.1.5 Native Aura 原生動畫 API ([color=#d97706][b]AddPandemicActiveAnimation[/b][/color], [color=#d97706][b]AddPandemicEnterAnimation[/b][/color], [color=#d97706][b]AddPandemicLeaveAnimation[/b][/color])，補 DoT 進入與退出動畫更細緻流暢。
• [b]地面效果多組時間解析與自選組別 (Ground Effect Multi-Duration Candidate Selection)[/b]：
　• 針對技能說明中包含多組秒數（如地面持續時間 vs 減速持續時間 vs 引導時間）的複雜技能，智慧解析所有時間候選，於設定介面提供下拉選單自由選取並聯動手動時間輸入框。
• [b]模組圖示外框色彩自訂與無邊框模式 (Customizable Alert Border Colors & Borderless Mode)[/b]：
　• 8 大模組支援獨立調色盤與透明度調節，並提供全域與單項「無邊框模式」開關與「重設經典預設」按鈕，畫面當前圖示支援即時動態熱套用。
• [b]玩家職業資源獨立拖曳定位與九宮格依附 (Per-Resource Independent Dragging & 9-Point Attachment)[/b]：
　• 每項資源支援「啟用獨立位置」，可脫離群組堆疊並直接以滑鼠左鍵拖曳、右鍵完成定位；新增依附目標框架與 9 大方位精準對齊。
• [b]玩家職業資源動態格數分割、雙色漸層與條件式警戒系統 (Dynamic Segments, Gradient Colors & Conditional Alerts)[/b]：
　• 點數型資源（連擊點數 5/6/7、真氣 5/6、喚能師龍能 5/6、聖能 5、靈魂裂片 5、秘法充能 4、符文 6）自動依據角色實際上限 ([color=#d97706][b]UnitPowerMax[/b][/color]) 即時分割 StatusBar 格線與底部子格，並支援「自訂分割格數 (0=自動, 1~20)」滑桿。
　• 支援「自訂單色」與「自訂雙色漸層」水平/垂直漸層渲染，擴充 [color=#d97706][b]>=[/b][/color] 或 [color=#d97706][b]<=[/b][/color] 門檻變色與邊緣觸發防洗頻音效提示。
• [b]第三方素材庫 LibSharedMedia-3.0 升級與語系術語校準 (LibSharedMedia r156 & Evoker Essence Calibration)[/b]：
　• LibSharedMedia-3.0 升級至 r156 (支援 12.0.1+ / Interface 12000103)，擴充字型與材質素材庫。
　• 全面校準喚能師專用資源「龍能」五語系暴雪官方術語命名（繁中「龍能」、簡中「精华」、英文「Essence」、韓文「정수」、俄文「Сущность」）。
• [b]關鍵問題修復與戰鬥穩定性加固 (Critical Bug Fixes & Stability)[/b]：
　• [b]戰鬥中動作條污染報錯徹底排除[/b]：消除對暴雪全域環境庫外部賦值，杜絕 [color=#d97706][b]ADDON_ACTION_BLOCKED[/b][/color] 錯誤。
　• [b]天賦覆蓋技能冷卻倒數與天賦減 CD 即時同步[/b]：重構冷卻施法比對與法術家族識別，新增 60ms 高頻自適應突發採樣器與彈道飛行延遲補償，精準同步冰霜射線、彗星風暴、冰霜之球等天賦減 CD。
　• [b]秘密值安全防護加固[/b]：加固 [color=#d97706][b]Util.isSafeTableKey[/b][/color] 檢定，秘密值嚴格走底層原生元件單向綁定，零 Taint 零崩潰。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.7] - 2026.09.27[/color][/b][/size]
• [b]高頻冷卻事件合併排程與警示更新零分配流水線 (Cooldown Event Coalescing & Zero-Allocation Alert Pipeline)[/b]：
　• [b]警示排隊佇列零記憶體分配 (Zero-Allocation Queue)[/b]：[color=#d97706][b]AlertManager[/b][/color] 採用持久化槽位（[color=#d97706][b]persistentSlots[/b][/color]），消除高頻警示更新時每秒數千次的臨時 Table 堆疊分配，根除 Lua GC 垃圾回收卡頓隱患，實機實測記憶體佔用顯著降低約 12 MB，FPS 飆升 +15.1%（86 -> 99 FPS）。
　• [b]冷卻狀態髒檢查與無效重繪阻斷 (Cooldown Dirty State Diffing & Render Suppression)[/b]：[color=#d97706][b]CooldownService[/b][/color] 與 [color=#d97706][b]ItemCooldownService[/b][/color] 於狀態刷新前嚴格快照並比對 12 項關鍵屬性（顯示、啟用、佔位、灰階、發光、充能、時間），在資料未實質變更時全面抑制狀態廣播與後續繪製，渲染繪製次數暴降 96.9%（從每秒 21 次驟降至 0.65 次）。
　• [b]全域冷卻事件同幀合併排程 (Frame-Level Cooldown Event Coalescing)[/b]：針對 [color=#d97706][b]SPELL_UPDATE_COOLDOWN[/b][/color]、[color=#d97706][b]ACTIONBAR_UPDATE_COOLDOWN[/b][/color] 與 [color=#d97706][b]BAG_UPDATE_COOLDOWN[/b][/color] 等無特定法術 ID 負載之高頻全域事件實裝同幀合併調度，杜絕同一幀/Tick 內多次重複的全清單遍歷，極大平滑團隊副本與大秘境高負載環境下的幀率。
　• [b]暴雪官方 AddOn Profiler 深度整合[/b]：實裝 [color=#d97706][b]C_AddOnProfiler[/b][/color] 遙測探針，支援 [color=#d97706][b]/eam metrics[/b][/color] 即時查看暴雪 C++ 遊戲引擎量測之外掛 CPU 耗時（每幀 CPU 耗時小於 0.08ms）與幀掉落刺波。
• [b]角色屬性與吸收量監控全面升級 (Player Stat & Absorb Monitor Upgrade)[/b]：
　• [b]模組即時開關與生命週期修復[/b]：切換開關即時隱藏框架並停止輪詢；底層 Native Aura 結構變更時提供醒目 [color=#d97706][b]/reload[/b][/color] 警示與一鍵重載按鈕。
　• [b]移動所有屬性與主錨點 GPU 樹狀零延遲同步聯動[/b]：拖曳主錨點時，全組屬性框架即時同步跟隨移動。
　• [b]依附目標框架多選[/b]：支援 EAM 主錨點、UIParent、玩家頭像、目標頭像、焦點頭像、寵物頭像與 9 大方位錨點。
　• [b]進度條雙色漸層渲染 ([color=#d97706][b]SetGradient[/b][/color] API)[/b]：支援水平與垂直雙色漸層混色渲染，並相容經典降級。
　• [b]全項自選色彩[/b]：進度條主色、次色、數值文字、名稱標籤均提供自選調色盤。
　• [b]屬性堆疊自選排序[/b]：清單新增上移、下移、重設控制，即時更新畫面堆疊順序。
• [b]全模組自訂技能與法術名稱功能實裝 (Custom Display Names Across All Modules)[/b]：
　• [b]全新支援自訂圖示顯示名稱 (簡稱)[/b]：滿足在圖示間距密集、緊湊排版時避免名稱過長互相遮擋的需求（例如可將「聖盾術」簡稱為「盾」、「斬殺」簡稱為「斬」）。
　• [b]條件設定視窗佈局全面升級[/b]：新增「自訂顯示名稱 (簡稱)」專屬輸入框，並將視窗高度擴展至 680px。
　• [b]清單列表即時標記[/b]：若該項目有設定自訂簡稱，設定清單將即時以「法術名稱 (|cff00ff96簡稱|r)」醒目標註。
　• [b]全模組服務層深度整合[/b]：涵蓋自身 Buff、自身 Debuff、目標 Debuff、技能冷卻、物品冷卻（含裝備欄位）與地面效果全流程。
　• [b]原生光環防覆蓋機制[/b]：針對 Retail 12.1.0 原生光環容器 (Native Aura) 實裝文字守護鉤子 (Text Guard Hook)，防止暴雪底層預設光環名稱回寫覆蓋。
• [b]原生光環字型大小即時熱套用修復 (Native Aura Font Size Live Hot-Apply & Zero Reload)[/b]：
　• 徹底修復原生光環在設定介面調整「秒數倒數字型大小」、「堆疊層數字型大小」或「法術名稱字型大小」後無法即時反應、必須 [color=#d97706][b]/reload[/b][/color] 才能生效的重大缺陷。
　• 實裝 [color=#d97706][b]NativeAuraRenderer[/b][/color] 弱引用按鈕註冊池與 [color=#d97706][b]updateButtonFonts[/b][/color] 零配額熱套用機制，拉動滑桿直接原位更新，零延遲、無需銷毀容器、不消耗 18 次配額。
• [b]目標光環切換目標即時刷新、殘留圖示清理與倒數鬼影根治 (Target Aura Target-Switching Live Refresh, Ghost Icon Purge & Countdown Ghost Elimination)[/b]：
　• 徹底根除切換目標時原目標光環圖示殘留或秒數仍持續倒數的頑疾，實裝 Native 12.1 容器生命週期重置與 Legacy 渲染器即時同步清空與計時器解綁。
• [b]技能冷卻與地面效果第一格消失及移動模式坐標漂移根治 (Alert Layout Slot 1 Zero-Anchor Guard & Drag Coordinate Normalization Fix)[/b]：
　• 徹底修復 Slot 1 首次渲染時物理消失的重大缺陷，根治 [color=#d97706][b]StopMovingOrSizing[/b][/color] 強制改寫 [color=#d97706][b]BOTTOMLEFT[/b][/color] 導致的幾何漂移。
• [b]全語系 CLI 命令列擴充 (Slash Commands Expansion)[/b]：
　• 補齊 [color=#d97706][b]/eam preview[/b][/color]、[color=#d97706][b]/eam rune[/b][/color]、[color=#d97706][b]/eam add ground[/b][/color] 與 [color=#d97706][b]/eam lang[/b][/color] 即時語系切換指令。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.6] - 2026.09.19[/color][/b][/size]
• [b]地面效果全面對齊冷卻架構與非戰鬥預熱 (Ground Effect Cooldown-Architecture Alignment & Zero In-Combat Interruption)[/b]：
　• 徹底解決地面效果在戰鬥中施放不顯示的痛點：校正預熱機制從當前職業專精 Profile 取得地面技能，非戰鬥期間預先建立 Frame、完成定位排版並將透明度設為 0 常駐於記憶體中。
　• 移除服務層戰鬥中阻斷施法的延遲拒絕邏輯，改為純記憶體即時編譯法術快取（耗時 < 0.05ms）。戰鬥中施放暴風雪、寒冰寶珠等地面技能時直接瞬間以 [color=#d97706][b]SetAlpha(1.0)[/b][/color] 點亮並觸發 Pop 動畫，零 Taint、零 GC、零延遲！
　• 持續時間結束後以 [color=#d97706][b]Alpha = 0[/b][/color] 常駐保留槽位，不再銷毀，下次施法即時再次點亮。
• [b]自訂警示條件視窗元件洩漏隔離修復 (Condition Panel Lifecycle & Item Control Isolation Fix)[/b]：
　• 徹底修復自訂條件視窗開啟時，物品裝備欄位輸入框與說明文字殘留於地面效果面板上的缺陷。
　• 實裝條件視窗建立預設隱藏 ([color=#d97706][b]:Hide()[/b][/color])、分類專屬隔離與 [color=#d97706][b]OnHide[/b][/color] 生命週期清理，確保各類技能面板乾淨俐落。
• [b]冷卻可用發光金框比例幾何修復 (Cooldown ActionButton Glow Geometric Ratio Fix)[/b]：
　• 徹底根除冷卻可用或 Proc 時「低於圖示大小的小金框」視覺缺陷。
　• 拋棄舊版 [color=#d97706][b]SetAllPoints[/b][/color] 強制壓縮做法，改為動態置中並依原廠材質有效邊框比例放大 1.778 倍 ([color=#d97706][b]64/36[/b][/color])，金屬邊框 100.0% 精確貼齊按鈕邊緣，四周透明羽化柔和溢出為標準金色流光！預覽視窗 ([color=#d97706][b]PreviewPanel[/b][/color]) 同步支援置中縮放。
• [b]Retail 12.1 原生光環容器幾何錨點解耦 (Native Aura Container Direct Anchor to UIParent)[/b]：
　• 解決 Retail 12.1 原生光環容器因依賴框架被 [color=#d97706][b]Hide()[/b][/color] 導致世界幾何坐標失效、致使目標 DoT 光環在實機中徹底消失的暴雪 FrameXML 幾何陷阱。
　• 原生容器直接物理錨定至 [color=#d97706][b]UIParent[/b][/color]，坐標直讀設定檔；排版移動拖曳放開即時更新物理位置，重載介面 ([color=#d97706][b]/reload[/b][/color]) 100% 準確記憶自訂位置。
• [b]技能充能次數僅顯示當前可用次數 (Spell Charges Show Available Charges Only)[/b]：
　• 充能次數文字顯示精準優化，僅顯示當前可用充能數（例如 2），不再冗餘顯示最大次數（如 2/2），介面更加清新簡潔。
• [b]Native Aura 光環後端設定變更醒目提醒與一鍵重載 (Native Aura Prominent /reload Reminder & One-Click UI Reload)[/b]：
　• 針對 12.1 底層 Native Aura 安全容器沙盒機制，於一般設定頁提供醒目金黃色警告提示與快捷 [color=#d97706][b][/reload][/b][/color] 重新載入按鈕。
　• 自身增益/減益、目標減益光環清單底部操作欄位即時提示光環變更若未即時生效，請執行 [color=#d97706][b]/reload[/b][/color] 重新載入介面；手動套用時於聊天視窗輸出明確引導。
• [b]地面效果動態反向法術家族解析 (Ground Effect Reverse Spell Family Resolution)[/b]：
　• 支援天賦替換技能、巨集施放與子法術觸發時透過 [color=#d97706][b]C_Spell.GetBaseSpell[/b][/color] 與 [color=#d97706][b]GetOverrideSpell[/b][/color] 雙向反查並動態建立快取，覆蓋技能 100% 穩定捕獲。
　• 外部新增或快捷加入地面效果時即時廣播更新，免 [color=#d97706][b]/reload[/b][/color] 即時生效。
• [b]快捷加入彈窗 (CTRL+ALT) 支援地面效果模組與多向自選 (Ctrl+Alt Quick-Add Ground Effect & Multi-Route Support)[/b]：
　• 游標懸停技能、物品或巨集時按下 Ctrl+Alt，彈窗升級為 2x2 現代化四按鈕佈局。
　• 法術支援四分流（技能冷卻、地面效果、自身光環、目標光環）；物品自動解析關聯法術一鍵加入地面效果。
　• 繁中 (zhTW)、簡中 (zhCN)、英文 (enUS)、韓文 (koKR)、俄文 (ruRU) 5 大語系詞條全數對齊。
• [b]多框架移動模式綠色高亮外框與滾輪即時微調 (Green Mover Frame & Realtime Wheel Spacing Adjustment)[/b]：
　• 移動模式以半透明翡翠綠外框包覆整個警示群組，點擊外框任意區域即可平滑拖曳。
　• 支援滑鼠滾輪即時微調圖示大小與間距，附帶半透明浮動 HUD 即時呈現當前數值反饋。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.5] - 2026.09.12[/color][/b][/size]
• [b]獨立即時效果預覽視窗 (Independent Live Preview Panel - PreviewPanel)[/b]：
　• 全新開發可自由拖曳、螢幕鎖定之獨立效果預覽視窗，提供「告警圖示」、「職業資源條」、「角色屬性」3 大頁籤。
　• 支援倒數變色曲線滑桿、Proc 金光、Pandemic 綠框、充能百分比與屬性項目即時動態測試。
　• 主設定視窗、常規排版、職業資源與屬性面板全面增設「效果預覽」按鈕與雙向熱更新連動。
• [b]角色屬性設定面板 4-Tab 模組化與防遮擋排版 (Player Stats 4-Tab Modular Layout)[/b]：
　• 屬性面板尺寸擴大至 720x540，重構成「顯示與圖示」、「字型與格式」、「警戒門檻」、「位置與錨點」4 大獨立頁籤。
　• 滑桿垂直留白擴充至 50~60px，徹底消除暴雪原生滑桿 Low/High 刻度標籤與下方元件嚴重重疊遮擋問題。
• [b]飛龍模式飛速專屬：僅滑翔時顯示圖示 (Skyriding Speed Gliding-Only Display)[/b]：
　• 為「飛龍模式飛速 ([color=#d97706][b]skyridingSpeed[/b][/color])」新增專屬特殊選項「僅滑翔顯示 (Glide Only)」。
　• 角色處於空中御空術/飛龍滑翔飛行 ([color=#d97706][b]isGliding == true[/b][/color]) 時才於畫面呈現圖示與速度百分比；未滑翔（站立/步行）時自動隱藏，避免 0% 佔用畫面。
　• 支援排版移動模式保護：開啟「移動屬性框架」時強制顯示以便玩家拖曳定位。
• [b]冷卻扇形倒數色彩與透明度自訂 (Cooldown Swipe Color & Alpha Customization)[/b]：
　• 告警圖示與預覽面板之冷卻扇形倒數 (Cooldown Swipe) 支援透明度與色彩自訂，預設經典黑 ([color=#d97706][b]0, 0, 0, 0.8[/b][/color])，徹底解決純白扇形刺眼與遮擋圖示問題。
　• 於常規排版設置中提供自訂色塊按鈕與原生調色盤即時熱套用，支援 ProfileCodec 編解碼與佈局指紋同步。
• [b]自身光環非本職業專屬法術防誤加確認對話框 (Non-Class Spell Interactive Confirmation)[/b]：
　• 在自身光環提醒中輸入不屬於當前職業的 Spell ID 時，取消靜默自動轉移至跨職業清單行為，改為彈出互動式主題確認對話框。
　• 顯示法術圖示、法術名稱、ID 與詢問提示；點擊「確定」強制於當前所在模組清單（自身光環提醒）中正式加入，絕不擅自竄改至跨職業；「取消」按鈕（及 ESC 鍵）安全關閉不變更任何設定。
• [b]職業資源狀態條垂直生長修復 (Vertical Resource StatusBar Growth Fix)[/b]：
　• 修復資源條切換為垂直 (VERTICAL) 模式時無法向上生長問題。
　• 正確轉置寬高、旋轉暴雪原生 StatusBar 材質 ([color=#d97706][b]SetRotatesTexture(true)[/b][/color])、將圖示錨定置底向上生長，並轉置點數分隔線與槽位條。
• [b]11 大經典復古與現代主題調色盤深度重構 (11 Classic & Modern Themes Visual Overhaul)[/b]：
　• 深度考證並精確還原 11 款主題：EAM 經典復刻（9.0.1 石板黑金深紅）、FF7 經典戰鬥視窗（皇家寶石藍漸層純白框）、Windows XP (Luna)、Windows 7 (Aero)、Windows 10 (Metro)、Windows 3.1、Borland C++ IDE、DOS CRT、倚天中文、Red Alert、macOS Aqua。
　• 修復 Modern WoW 垂直漸層著色管線，解決頂點著色器衝突；全子視窗與面板背景無縫主題連動覆蓋。
• [b]ESC 鍵無損純透明度抑制與自動喚醒 (Zero-Alpha Suppression on ESC Key)[/b]：
　• 在遊戲中按 ESC 鍵隱藏畫面圖示全面改採純透明度抑制 ([color=#d97706][b]SetAlpha(0)[/b][/color])，絕不銷毀 Frame 物件，完整保留 2D 排版矩陣與背景冷卻動畫。
　• 觸發新提示、進入戰鬥或打開設定面板時自動無損還原顯示；具備戰鬥中防 Taint 安全守衛。
• [b]暴雪原生 CurveObject / ColorCurveObject 曲線架構全面接入 (Native C-Level Curve Architecture)[/b]：
　• 全面接入暴雪 Patch 12.0.0 / Midnight 底層 C-Level 曲線系統，杜絕戰鬥鎖定與 Taint 污染。
　• 支援資源條動態色彩三色平滑過渡、二元階梯閥門曲線突破受保護秘密值防線、SecondsFormatter 自適應精度曲線、非線性冷卻進度衝刺曲線與全螢幕瀕死低血量動態呼吸警示。
• [b]五國語言完整對齊與存檔時間戳蓋章[/b]：
　• 5 國語言（繁中/簡中/英文/韓文/俄文）字典 100% 同步新增 20+ 個新功能與專屬選項詞條。
　• 存檔資料庫新增本地時間與 Unix 秒數雙重時間戳自動標記。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.4] - 2026.09.04[/color][/b][/size]
• [b]光環與冷卻模組 2D 矩陣折行排版與自訂換行欄數 (2D Grid Layout Engine & Columns per Row Configuration)[/b]：
　• [b]2D 網格折行排版引擎 (2D Grid Layout Engine)[/b]：自身光環 ([color=#d97706][b]selfAura[/b][/color])、目標光環 ([color=#d97706][b]targetAura[/b][/color])、技能冷卻 ([color=#d97706][b]spellCooldown[/b][/color])、物品冷卻 ([color=#d97706][b]itemCooldown[/b][/color]) 與地面效果 ([color=#d97706][b]groundEffect[/b][/color]) 等模組全面升級為二維矩陣排版。圖示數量超過指定欄數 (Columns) 時，依成長方向自動向下一列 (Row) 折行，杜絕圖示單向無限延伸遮擋或超出螢幕。
　• [b]清單視窗頂部每列欄數控制滑桿 (Columns per Row Slider)[/b]：於監控清單視窗 ([color=#d97706][b]listFrame[/b][/color]) 頂部專精下拉選單右側增設「每列欄數 (Columns)」滑桿 (範圍 1~20，預設 8)，支援即時調整與多分類獨立設定保存。
　• [b]零延遲即時重新排版[/b]：滑桿拖曳或切換時，畫面圖示與父容器尺寸零延遲即時重新折行計算，且完全相容非戰鬥/戰鬥中延遲套用防護。
　• [b]設定檔匯出匯入與存檔向後相容[/b]：[color=#d97706][b]ProfileCodec[/b][/color] 匯出/匯入與 [color=#d97706][b]SavedVariables[/b][/color] 自動遷移補齊各框架 [color=#d97706][b]columns[/b][/color] 欄位，升級無痛無縫相容。
• [b]預渲染冷卻隨戰鬥隱藏與純透明度切換 (Pre-rendered Cooldown Combat Visibility & Zero-Alpha Toggle)[/b]：
　• [b]尊重「非戰鬥顯示技能冷卻」設定[/b]：開啟預渲染 ([color=#d97706][b]cooldownPreRender[/b][/color]) 佔位的技能冷卻圖示，若設定為隨戰鬥關閉 ([color=#d97706][b]showSCDOutsideCombat == false[/b][/color])，在戰鬥外 ([color=#d97706][b]not inCombat[/b][/color]) 自動透過 [color=#d97706][b]SetAlpha(0)[/b][/color] 隱藏。
　• [b]戰鬥狀態自動切換[/b]：進入戰鬥時圖示瞬間以灰階待命顯現 ([color=#d97706][b]SetAlpha(1)[/b][/color])，施法進入冷卻正常彩色計時；脫離戰鬥時再次平滑隱藏 ([color=#d97706][b]SetAlpha(0)[/b][/color])。
　• [b]槽位完全常駐[/b]：隱藏過程僅變更透明度，絕不釋放 Frame 物件或更動排版 order 槽位，杜絕戰鬥中 Frame 創建限制、Taint 污染與 2D 矩陣跳動。
• [b]戰鬥中移動速度防護與回退機制 (Combat Speed Restriction Guard & True Cache Fallback)[/b]：
　• [b]解決 14.3% 戰鬥跑速異常[/b]：解決 Retail 12.x / Midnight 進入戰鬥後，暴雪將 [color=#d97706][b]GetUnitSpeed("player")[/b][/color] 限制並固定回傳 1.0 導致插件依照傳統公式除以 7.0 計算出荒謬的 14.3% (1.0 / 7.0 * 100) 跑速問題。
　• [b]安全快取回退機制[/b]：當檢測到數值 [color=#d97706][b]<= 1.05[/b][/color] 且處於戰鬥狀態時，自動回退至脫戰真實有效記憶快取 ([color=#d97706][b]lastKnownStats[/b][/color])，確保在戰鬥中依然穩定顯示 100% 或 130% 等真實移動速度。
• [b]技能冷卻清單 Location Order 排序與單一法術獨立預佔位 (Cooldown Location Order & Per-Spell Pre-render Placeholders)[/b]：
　• [b]技能冷卻排序位置 (Location Order)[/b]：清單每一列新增 Location Order 數字輸入框，顯示在畫面排版中的唯一自然數槽位 (1..N)。支援點擊 [color=#d97706][b]▲[/b][/color]/[color=#d97706][b]▼[/b][/color] 上下調換、拖曳排序或直接輸入數字快速跳轉，順位自動連續校正。
　• [b]嚴格禁止未啟用項目預先佔位[/b]：未啟用 ([color=#d97706][b]enabled == false[/b][/color]) 的技能冷卻項目徹底杜絕建立預渲染圖示或佔位顯示，完全不佔用畫面槽位與系統資源。
　• [b]單一法術獨立預先佔位開關[/b]：取消全域 Global 級開關，改由各技能在細部條件設定中獨立開啟/關閉預先佔位 (未冷卻時灰階待命，施法冷卻即亮起)，預設為關閉。
　• [b]清單視窗滾動緊密跟隨與選定高亮 (Scroll Tracking & Selection Highlight)[/b]：調換順位或點擊項目時，卷軸視窗平滑滾動並緊密跟隨目標技能，並呈現湛藍選定背景高亮，徹底避免操作時視窗重置至頂部或失焦。
• [b]角色屬性戰鬥即時更新與 C-Level 零 GC 渲染 (FontString:SetFormattedText & In-Combat Stat Updates)[/b]：
　• 全面採用暴雪原生 [color=#d97706][b]FontString:SetFormattedText[/b][/color] 進行屬性數值文字渲染，達成 0.00ms C-Level 格式化與零 Lua GC 暫態字串記憶體分配。
　• 補齊全 18 大屬性之 [color=#d97706][b]getRawValue[/b][/color] 戰鬥即時取值路由，配合 Retail 12.x / Midnight 的 [color=#d97706][b]AllowedWhenTainted[/b][/color] 與 [color=#d97706][b]Enum.SecretAspect.Text[/b][/color] 規範，徹底修復過去因安全過濾導致戰鬥中屬性數值凍結未更新或文字被清空的缺陷。
　• [b]單一屬性圖示自訂拖曳報錯修復[/b]：修復 [color=#d97706][b]PlayerStatService[/b][/color] 於拖曳移動單一屬性圖示放開後，在地化格式字串參數個數不足導致的 [color=#d97706][b]bad argument #4 (format)[/b][/color] Lua 報錯。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.3] - 2026.08.28[/color][/b][/size]
• [b]次世代全量法術庫與智慧預設系統 (Next-Gen Master Spell Catalog & Intelligent Presets)[/b]：
　• [b]5 語系離線先驗資料庫[/b]：收錄全 13 職業、40 專精與 39 英雄天賦樹共 4,463 個核心法術與 466 個光環，支援繁中/簡中/英文/韓文/俄文即時切換。
　• [b]階層式樹狀法術庫面板 ([color=#d97706][b]SpellCatalogTreePanel[/b][/color])[/b]：支援專精展開/收合、三態勾選、名稱與 ID 即時搜尋。
　• [b]目標模組自由切換[/b]：頂部下拉選單可自選將勾選技能指派至技能冷卻、自身光環、目標光環、特殊光環或地面效果模組清單。
　• [b]一鍵天賦智慧同步[/b]：整合 [color=#d97706][b]SpellBookScannerService[/b][/color] 動態探測玩家當前天賦樹與法術書，一鍵自動同步核心技能至所選模組。
　• [b]全法術懸停原生技能說明提示 ([color=#d97706][b]GameTooltip:SetSpellByID[/b][/color])[/b]：滑鼠懸停於法術項目時完整顯示原生法術說明、射程、施法時間與 ID。
• [b]多維戰術群組與標籤管理模組 (Multidimensional Group Management Module)[/b]：
　• [b]群組管理核心服務 ([color=#d97706][b]GroupService[/b][/color])[/b]：內建 4 大系統戰術群組（主要爆發、關鍵減傷、控場打斷、地面效果）並支援玩家自訂標籤群組。
　• 支援法術與群組多對多歸屬、群組獨立全域開關與「僅戰鬥中顯示」情境過濾。
　• [b]獨立群組管理側窗 ([color=#d97706][b]GroupManagerPanel[/b][/color])[/b]：支援群組名稱編輯、獨立儲存按鈕、戰鬥情境切換、所屬法術多選與全介面 [color=#d97706][b]GameTooltip[/b][/color] 懸停說明。
　• [b]技能細節視窗整合群組下拉複選器 ([color=#d97706][b]Options.lua[/b][/color])[/b]：所有技能條件設定視窗頂部增設「所屬群組 (可複選)」下拉按鈕與即時摘要。
• [b]穩定性與相容性強化 (Hardening & Bug Fixes)[/b]：
　• [b]嚴格禁止過時 API[/b]：全面替換 [color=#d97706][b]GetSpellInfo[/b][/color], [color=#d97706][b]GetItemInfo[/b][/color], [color=#d97706][b]GetSpellCooldown[/b][/color] 為現代 [color=#d97706][b]C_Spell[/b][/color] / [color=#d97706][b]C_Item[/b][/color] API，並於 CI 加入靜態 AST 審查。
　• [b]Profile Codec 匯出/解碼修復[/b]：在 [color=#d97706][b]buildPayload[/b][/color] 加入唯一性過濾，徹底修復實機歷史重複 ID 導致的 [color=#d97706][b]duplicateAlertID[/b][/color] 報錯。
　• [b]字型驗證修復[/b]：修正 LSM 載入時的旁路判斷，確保非法字型一律安全回退為 STANDARD。
　• 修正條件設定視窗下拉文字 [color=#d97706][b]SetText[/b][/color] 型別不相容問題。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.2] - 2026.08.27[/color][/b][/size]
• [b]LibSharedMedia-3.0 (SharedMedia) 素材庫全面整合與動態探測 (Full LSM Integration & Dynamic Discovery)[/b]：
　• 全面接入社群廣泛使用的 LibSharedMedia-3.0 素材生態，完整支援所有第三方 SharedMedia 音效包、字型包與材質包。
　• 實作 [color=#d97706][b]MediaService.ensureLSM()[/b][/color] 動態探測機制與 [color=#d97706][b]PLAYER_LOGIN[/b][/color] 延遲同步刷新，徹底解決 EAM 早於其他 SharedMedia 擴充插件載入時音效清單被凍結在初始 12 種內建音效的問題。
　• 同時查詢 [color=#d97706][b]lsm:List("sound")[/b][/color] 與 [color=#d97706][b]lsm:HashTable("sound")[/b][/color] 雙軌資料來源並自動去重，保證 100% 完整抓取所有第三方 SharedMedia 註冊音效。
　• 支援安全雙軌音效播放 ([color=#d97706][b]MediaService.playSound[/b][/color])：無縫相容數字 [color=#d97706][b]FileDataID[/b][/color]、原生 [color=#d97706][b]SoundKitID[/b][/color] 與自訂字串 [color=#d97706][b]FilePath[/b][/color] (.ogg / .mp3) 檔案。
　• 12.1 Native Aura 原生光環規則編譯器 ([color=#d97706][b]AuraRuleCompiler[/b][/color]) 接入 [color=#d97706][b]MediaService[/b][/color]，光環觸發時亦可播放 LSM 自訂音效。
• [b]全域字型熱套用與存檔修復（免 /reload 即時生效）(Zero-Delay Font Application & SavedVariables Whitelist)[/b]：
　• 解除字型存檔白名單限制：[color=#d97706][b]SavedVariables.lua[/b][/color] 放行所有通過 LSM 註冊的自訂字型名稱，防止重登、重載或切換專精後被強制還原為預設字型。
　• 畫面預覽圖示即時聯動：更換字型時，畫面上的奶牛頭與位置預覽圖示 (Preview Icons) 立即同步重繪新字型。
　• 12.1 Native Aura 規則指紋補齊：將 [color=#d97706][b]fontFamily[/b][/color] 納入 Native 佈局指紋 ([color=#d97706][b]buildLayoutFingerprint[/b][/color])，修復過去因指紋相同而略過原生容器重建的問題。
　• 全子系統文字廣播聯動：透過 [color=#d97706][b]EAM_FONT_FAMILY_CHANGED[/b][/color] 事件，同步即時刷新一般告警圖示 ([color=#d97706][b]Renderer[/b][/color])、能量條文字 ([color=#d97706][b]PowerRenderer[/b][/color] / [color=#d97706][b]PlayerResourceService[/b][/color]) 與人物屬性文字 ([color=#d97706][b]PlayerStatService[/b][/color])，選取字型後畫面上所有文字零延遲即時套用。
　• 職業資源文字面板 ([color=#d97706][b]PlayerResourcePanel[/b][/color]) 之字型切換按鈕全面支援循環切換所有 SharedMedia 字型。
• [b]UI 下拉選單長清單自適應捲動容器 (Scrollable Dropdown Menus with MouseWheel)[/b]：
　• 實作通用自適應捲動選單 [color=#d97706][b]buildScrollableDropdownMenu[/b][/color]：當 SharedMedia 包含數十或數百種字型／音效時，選單自動限制高度為 10 筆並啟用 [color=#d97706][b]UIPanelScrollFrameTemplate[/b][/color] 捲軸與滑鼠滾輪支援，版面整潔不破圖。
　• 展開音效與字型選單時自動以 [color=#d97706][b]forceRefresh[/b][/color] 模式向 LSM 抓取最新註冊素材清單。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 8.1] - 2026.08.26[/color][/b][/size]
• [b]技能冷卻純透明度（Alpha=0）隱藏模式與全監控冷卻預先錨定 (Persistent Pre-anchoring & Zero-Alpha Cooldown Mode)[/b]：
　• 徹底解決技能冷卻在戰鬥中首次施放無法建立框架或延遲至脫戰後才出現的架構問題。
　• 進入世界、切換天賦或載入設定時，非戰鬥狀態下自動預先建立所有已監控之技能冷卻與物品冷卻 Frame，並完成精確座標計算。
　• 冷卻完成時透過 [color=#d97706][b]SetAlpha(0)[/b][/color] 隱藏圖示，保留 Frame 結構與座標常駐，避免戰鬥中動態釋放與排版重算；冷卻觸發時瞬間恢復 [color=#d97706][b]SetAlpha(targetAlpha)[/b][/color]，實現 0.00ms 零 GC 零排版延遲且 100% 免疫戰鬥鎖定。
• [b]角色屬性與副屬性戰鬥中防歸零修復 (Combat Stat Cache & Multi-Tier API Fallback)[/b]：
　• 解決 Retail 12.0+/12.1+ 進入戰鬥後呼叫原生 Unit / Stat API 受限回傳 Secret Number 導致力量、敏捷、智力、耐力、致命、加速、精通、臨機應變等數值歸零問題。
　• 建立全 18 項屬性 [color=#d97706][b]lastKnownStats[/b][/color] 記憶體快取表，並在登入、切換專精、更換裝備及脫離戰鬥時自動執行預熱 ([color=#d97706][b]prewarmStats[/b][/color])，戰鬥中若遇受限環境自動無縫回退至最後有效真實數值。
　• 副屬性全面補齊系別 API ([color=#d97706][b]GetCritChance[/b][/color] / [color=#d97706][b]GetSpellCritChance[/b][/color] 等) 與等級評級轉換公式容錯。
• [b]角色屬性依職業獨立設定 (Per-Class Player Stat Profiles)[/b]：
　• 角色屬性監控全面升級為「依職業獨立配置設定」：每種職業（例如聖騎士、法師、戰士、牧師等）擁有專屬獨立的屬性監控項目開關、圖示大小、字型、閾值與獨立位置座標。
　• 切換不同職業角色時自動無縫載入該職業設定，設定面板標題即時標註當前職業名稱（例如「★ 角色屬性與吸收量監控 [聖騎士]」）。
• [b]吸收盾與治療吸收量雙軌偵測強化 (Dual-Channel Shield & Heal Absorb Detection)[/b]：
　• 強化總吸收盾量 ([color=#d97706][b]totalAbsorb[/b][/color]) 與治療吸收量 ([color=#d97706][b]healAbsorb[/b][/color]) 取值核心：支援原生 Unit API 與 [color=#d97706][b]C_UnitAuras[/b][/color] 增益/減益點數 ([color=#d97706][b]aura.points[/b][/color]) 雙軌即時累加運算，徹底解決吸收盾無法顯示問題。
　• 補齊 [color=#d97706][b]UNIT_HEAL_ABSORB_AMOUNT_CHANGED[/b][/color]、[color=#d97706][b]UNIT_HEALTH[/b][/color]、[color=#d97706][b]UNIT_MAXHEALTH[/b][/color] 與 [color=#d97706][b]PLAYER_SPECIALIZATION_CHANGED[/b][/color] 事件監聽。
• [b]光環模組支援護盾吸收量即時顯示 (Aura Shield Absorb Amount Display)[/b]：
　• 光環監控核心 ([color=#d97706][b]AuraService[/b][/color]) 自動從 [color=#d97706][b]C_UnitAuras[/b][/color] 提取護盾類光環（如真言術:盾、冰甲護盾、靈魂汲取等）的即時剩餘吸收盾數值 ([color=#d97706][b]state.absorbAmount[/b][/color])。
　• 渲染器 ([color=#d97706][b]Renderer[/b][/color]) 於光環圖示右下角疊加層精確格式化顯示剩餘吸收盾量（如 45.2k、1.2M），若同時具備多層數則自動並列顯示（如 3(45k)）。
• [b]圖示物件池 (IconPool) 擴容與安全放行[/b]：
　• 預熱池容量由 16 擴增至 64，並在池耗盡時直接安全呼叫 [color=#d97706][b]createIcon[/b][/color] 建立，杜絕戰鬥中回傳 nil。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 8.0] - 2026.08.25[/color][/b][/size]
• [b]角色屬性與吸收量監控升級 (Independent Positioning & Grow Direction)[/b]：
　• 新增「整體排列方向」下拉選單（向右、向左、向上、向下），支援整組屬性即時方向重構。
　• 支援各單項「獨立自訂位置與獨立拖曳」：每項屬性可勾選啟用獨立位置，具備專屬 X/Y 軸像素滑桿，並提供「移動此單項」與「移動所有屬性」按鈕，在畫面上直接以滑鼠拖曳定位並即時雙向同步座標。
　• 取消圖示純文字自適應排版與指定位置 (Iconless Adaptive Layout & Positioning)：即使取消顯示圖示，純文字標籤與數值依然完整支援指定「獨立自訂位置」或依設定「整體方向」自動延伸排版。
　• 支援無圖示排版方位自訂：在關閉圖示時可選擇數值相對於名稱之「上方/下方/左側/右側」佈局。
　• 移動模式保護機制：開啟拖曳錨點時自動顯示高亮外框與拖曳提示，防止高頻計時器重設位置。
　• 修復飛龍模式飛速圖示黑框問題：改用數值型 FileDataID 4667307 與動態 API 獲取原生圖示。
　• 重構左右列表與細部表單雙向同步，增加選中條目金框高亮，新增「全選監控」與「全部停用」批次按鈕。
[size=4][b][color=#0969da]🚀 [Retail 12.1.0 Alpha 8.6] - 2026.09.14[/color][/b][/size]
• [b]獨立效果預覽深度修復與智慧分頁連動 (Live Preview Deep Fix & Smart Tab Auto-Switch)[/b]：
　• 徹底解決預覽視窗焦點錯位問題：從職業資源或角色屬性面板點擊「效果預覽」時，預覽視窗自動精確切換至對應分頁（職業資源/角色屬性/告警圖示），不再停留在技能圖示造成「未即時更新」錯覺。
　• 加固預覽視窗之資料庫讀取鏈路：優先讀取即時 Draft，若無 Draft 則平滑降級至 SavedVariables 權威設定並提供大小寫容錯，徹底告別空表回退預設問題。
　• 解除 autoApplyDraft 的刷新阻斷：無論配置是否判定為 unchanged，滑桿拖曳、勾選框切換或下拉選單變更時 100% 即時熱刷新預覽畫面。
• [b]全面改建單擊循環選項為現代化下拉選單 (Comprehensive Click-to-Cycle to Dropdown Overhaul)[/b]：
　• 職業資源面板：顯示模式（自動/長條條形/離散點數）、排列方向（水平/垂直）、父框架錨點（9 點）、自身定位點（9 點）、設定範圍（專精覆寫/全職業預設）全面改建為直觀且具備綠色核取勾號提示的現代化下拉選單 (Dropdown Menu)，徹底告別盲按循環。
　• 角色屬性面板：位置與錨點 (Tab 4) 新增「基準錨點 (Anchor Point)」9 點下拉選單，讓玩家精確自訂螢幕定位原點。
　• 內部契約無損相容：保留所有內部循環函式（cyclePoint, cycleOrientation 等）與按鈕定義，支援右鍵快速循環且 100% 通過靜態合約檢查。
• [b]內建系統即時診斷報告與一鍵全選複製 (Built-in System Diagnostics & One-Click Copy Report)[/b]：
　• 實裝全新系統即時診斷系統：新增斜線指令 [color=#d97706][b]/eam diag[/b][/color]、[color=#d97706][b]/eam report[/b][/color] 與 [color=#d97706][b]/eam debug[/b][/color]。
　• 在即時效果預覽視窗標題列右上角與主設定面板底部新增「系統診斷」按鈕，彈出 680x520 獨立滾動文字對話框。
　• 即時自動採集：插件版本、WoW 客戶端版本與 TOC、當前語系、角色職業專精與戰鬥狀態、AlertManager/Resource/Stat 核心模組活躍數、CDM 影子載體狀態、SharedMedia 字型數、Lua 記憶體用量 (MB/KB)、即時 FPS 與網路延遲、當前選定資源/屬性之 Draft 完整參數。
　• 提供「一鍵全選複製」按鈕：點擊自動反白選取整段診斷內容並給予複製提示，方便玩家一鍵貼給開發團隊進行秒級精確排查。
• [b]法術名稱位置自訂與下方預設排版 (Spell Name Text Placement)[/b]：
　• 技能/光環名稱預設全面改為置於圖示下方 (OUTSIDE_BOTTOM)，排版更加和諧美觀。
　• 在設定面板「字型與文字」新增「法術名稱位置」21 種排版下拉選單，與秒數倒數、堆疊層數一樣享有完整 21 種錨點自訂能力，所調即所見。

[size=4][b][color=#0969da]🌟 [Retail 12.1.0 Alpha 8.0 ~ Alpha 8.5] - 2026.09.12[/color][/b][/size]
• [b]全介面控制項懸停提示 (Comprehensive UI Hover Tooltips)[/b]：
　• 在全部按鈕、核取方塊、滑桿、下拉選單、輸入編輯框與清單操作列加入直觀的懸停說明提示 (Hover Tooltips)，清晰標註控制項用途、設定範圍與操作指引。
　• 實作通用工具函式 [color=#d97706][b]EAM.UI.setTooltip[/b][/color]，支援純文字、多語系字串與表格綁定，徹底消除介面操作門檻。
　• 覆蓋主設定面板、告警框架排版、法術清單、細部條件、批次輸入、角色屬性、職業資源、功能模組、Profile 分享與除錯中心共 10 大視窗。
• [b]主視窗螢幕邊界鎖定與一鍵居中重置 (ClampedToScreen & Center Reset Command)[/b]：
　• 主視窗增加 [color=#d97706][b]SetClampedToScreen[/b][/color] 螢幕邊界鎖定，防止拖出畫面無法找回。
　• 新增 [color=#d97706][b]/eam reset[/b][/color] (或 [color=#d97706][b]/eam center[/b][/color] / [color=#d97706][b]resetpos[/b][/color]) 斜線命令、小地圖按鈕中鍵點擊與 Shift+點擊，一鍵將主視窗拉回螢幕正中央。
　• 修正關閉主視窗時在 [color=#d97706][b]closeAllSidePanels[/b][/color] 缺少 [color=#d97706][b]close()[/b][/color] 引發的 nil call 錯誤，實作防禦性 [color=#d97706][b]safeClosePanel[/b][/color] 機制。
• [b]官方 README 圖文導覽與 GitHub 直連展示 (Visual Showcase)[/b]：
　• 整理 14 張全功能高畫質介面截圖，分類涵蓋系統選單、法術條件與階層吸附、職業資源與屬性排版。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.8] - 2026.08.24[/color][/b][/size]
• [b]「★ 角色屬性與吸收量監控」全新模組[/b]：
　• 支援 18 種核心屬性取值監控（主屬性：力量、敏捷、耐力、智力；副屬性：致命、加速、精通、臨機應變；輔助與生存：閃避、汲取、速度屬性評級、跑速、泳速、飛速、飛龍模式飛速、總吸收盾量、治療吸收量、護甲值）。
　• 速度類別全面淬鍊：跑速 ([color=#d97706][b]GetUnitSpeed[/b][/color] 地面即時與上限跑速)、泳速 (水下速度)、飛速 (穩定飛行 310%~420%)、飛龍模式飛速 (調用 [color=#d97706][b]C_PlayerInfo.GetGlidingInfo[/b][/color] 專屬 API 取得 830%~1400% 動能滑翔速度)，並以 0.1s 高頻計時器平滑刷新。
　• 繁體中文術語嚴格對齊台灣官方用語（致命、加速、臨機應變）。
　• 獨立二級設定面板：無縫依附主視窗右側並支援同步平滑拖曳；支援個別自訂開關、是否顯示圖示、替代圖示路徑/代碼、圖示大小、數值字型大小、代表名稱字型大小、名稱替代文字、小數位數 (0~2)、大數值簡寫 (k/M)、警戒值上下限紅框警示、進度條開關與獨立框架定位排版。
• [b]Secret Value 防護與原生 StatusBar Sink 整合[/b]：
　• 針對 Retail 12.0+ / 12.1+ 部分 Unit API 在戰鬥/受污染環境下回傳受保護之 Secret Number，全面加入安全數值檢查，防止 Lua 層運算或格式化報錯。
　• 為屬性框架預建原生 C-Level [color=#d97706][b]StatusBar[/b][/color]，遭遇 Secret 數值時直接將原始數值單向傳入 [color=#d97706][b]StatusBar:SetValue[/b][/color] 展現視覺進度比例。
　• 支援依屬性類別專屬著色（吸收盾天藍、治療吸收紫紅、移速青綠、副屬性金黃、主屬性橙紅、護甲鋼藍）。
• [b]全模組自訂替代圖示支援 (Custom Icon Override)[/b]：
　• 在自身光環、目標光環、技能冷卻、物品冷卻、地面效果等所有模組細部設定中，新增「自訂替代圖示（代碼或材質路徑）」輸入框、即時動態預覽方塊與 Wago.tools 查詢網址框。
　• 服務層發布告警狀態時優先採用自訂圖示覆蓋原生預設圖示。
• [b]經典奶牛頭位置預覽 (Classic Cow Head Anchor Preview)[/b]：
　• 拖曳排版位置時改用經典奶牛頭圖示 ([color=#d97706][b]Spell_Nature_Polymorph_Cow[/b][/color]) 作為畫面預覽，並支援 8 大告警框架即時標籤名稱與紅/綠框高亮區分。
• [b]全方位即時熱預覽 (Live Real-time Config Preview)[/b]：
　• 調整圖示尺寸、水平/垂直間距、透明度、扇形倒數轉圈動畫、轉圈透明度、自身/目標減益色度、法術/倒數/堆疊字型大小、成長方向時，畫面上告警框架與圖示即時 60fps 熱更新響應，無需重啟。
• [b]進入戰鬥全螢幕紅框閃爍 (In-Combat Fullscreen Red Edge Flash)[/b]：
　• 實作 [color=#d97706][b]UI/CombatFlash.lua[/b][/color] 全螢幕低血/戰鬥紅框閃爍動畫，監聽 [color=#d97706][b]PLAYER_REGEN_DISABLED[/b][/color] 事件觸發戰鬥進入警示，並在主選單提供即時測試按鈕。
• [b]主題樣式與預設回歸[/b]：
　• EAM 預設主題改回經典魔獸紅色選單按鈕與仿石框邊緣。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.7] - 2026.08.24[/color][/b][/size]
• [b]子視窗聯動移動錨點[/b]：點擊各類別監控子視窗時，自動在畫面上亮起該模組專屬半透明移動錨點框（標記按住左鍵拖曳），方便玩家直觀拖曳調整在畫面上的定位。
• [b]排版位置全開模式[/b]：開啟「告警框架位置與排版」視窗時自動亮起全部 7 大框架移動錨點，關閉子視窗或主選單時自動隱藏所有錨點並套用最新座標排版。
• [b]全二級附屬側窗互斥[/b]：開啟職業資源、除錯中心、Profile 匯入/匯出、功能模組、關於或清單子視窗時，自動關閉其他側邊面板，徹底消除多個側窗堆疊重疊問題。
• [b]除錯中心與診斷匯出修復[/b]：修正流程測試分頁運行非同步回傳布林值導致的 index error，補全格式化輸出；修正系統診斷報告匯出按鈕調用。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.5] - 2026.08.23[/color][/b][/size]
• [b]介面佈局重構[/b]：主選單第 7 項目提升為「★ 玩家職業資源設定」，排版位置微調為第 8 項目，除錯類功能統整至 4-Tab「除錯與測試診斷中心」。
• [b]全視窗快速關閉[/b]：所有視窗右上角加入原生 [color=#d97706][b][X][/b][/color] 快速關閉按鈕。
• [b]階層式無縫吸附 (APPEND Docking)[/b]：主選單 ➔ 清單/排版/資源 ➔ 細部條件/批次輸入 視窗依序向右緊密貼合，並支援多視窗同步平滑拖曳。
• [b]Profile 分享功能升級[/b]：支援 8 大自選項目匯出／匯入（自身/目標光環、技能/物品冷卻、地面效果、框架排版位置、職業資源設定、一般偏好設定），並提供快捷選取按鈕與預覽區塊分析。
• [b]職業資源設定即時生效[/b]：設定滑桿與下拉選單數值變更時即時驅動原生渲染器更新，非戰鬥不需 [color=#d97706][b]/reload[/b][/color]。
• [b]死亡騎士符文強化[/b]：圖示依血魄 (250)、冰霜 (251)、穢邪 (252) 專精動態切換專屬圖示；下方增設 6 格微型充能冷卻條，由排程器平滑驅動；提供 [color=#d97706][b]/eam rune[/b][/color] 槽位診斷與複製視窗。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.4] - 2026.08.23[/color][/b][/size]
• 充能環形版面改用封裝的透明 TGA ring grid；冷卻完成必須先觀測到已消耗充能，再於 [color=#d97706][b]currentCharges[/b][/color] 回到 [color=#d97706][b]maxCharges[/b][/color] 時成立。
• 死亡騎士符文改由 [color=#d97706][b]GetRuneCount[/b][/color]／[color=#d97706][b]GetRuneCooldown[/b][/color] 六槽初始化與 [color=#d97706][b]RUNE_POWER_UPDATE(index, added)[/b][/color] 即時驅動；消耗／恢復更新 0..6 分段，符能仍為獨立資源。
• 地面效果設定會在非戰鬥中編譯 Base／Override／目前 SpellInfo 法術族群；死亡凋零／褻瀆等替換 ID 可命中同一監控項，設定 ID 完全相符時優先。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.3] - 2026.08.23[/color][/b][/size]
• 充能 StatusBar 改以目前可用次數／最大次數顯示，不再讓段數跟著單層恢復時間前進；Secret [color=#d97706][b]currentCharges[/b][/color] 只直送 Blizzard C-level [color=#d97706][b]SetValue[/b][/color] sink。
• 新增框外 TOP／BOTTOM／LEFT／RIGHT 與環形 RING 版面；預設長度／環直徑為圖示 150%、厚度 8px，並依安全 [color=#d97706][b]maxCharges[/b][/color] 顯示分隔線。
• 12.1 環形使用 StatusBar Radial render mode；能力或材質不可用時回退 BOTTOM 線性條。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.2] - 2026.08.23[/color][/b][/size]
• 充能技能仍只在玩家首次成功施放後進入監控，並可對齊儲存 base ID 與目前 override ID。
• [color=#d97706][b]SpellChargeInfo[/b][/color] 改採欄位級 Secret 判讀；安全 current/max 顯示文字，Secret [color=#d97706][b]currentCharges[/b][/color] 則以圖示同寬 StatusBar 接收官方 DurationObject。
• 冷卻技能細部設定隱藏 Aura 專用「僅監控自己施放」，三項冷卻行為按鈕不再重疊。

[size=4][b][color=#0969da]📌 [Retail 12.1.0 Alpha 7.1] - 2026.08.23[/color][/b][/size]
• 充能型技能在安全取得充能資料時顯示 current/max，並保留原生 DurationObject 冷卻倒數。
• 無計時時清除並隱藏 CooldownFrame 的 edge／bling，避免技能圖示留下白色空框。
• Glow Border 支援內嵌 [color=#d97706][b]LibButtonGlow-1.0[/b][/color]；自訂顏色、戰鬥首次建框或 library 不可用時回退 EAM 動畫邊框。
• 玩家資源設定面板開關後即時重套用視覺狀態，非戰鬥不需 [color=#d97706][b]/reload[/b][/color]。

[size=4][b][color=#0969da]📌 [Retail 12.1 Alpha 7] - 2026.08.23[/color][/b][/size]
• 玩家職業資源改為 17 資源、13 職業／40 組專精候選拓撲；[color=#d97706][b]UNIT_DISPLAYPOWER[/b][/color] 只更新前景，不再因形態切換拆除背景追蹤。
• 補強德魯伊 Bear／Cat／Caster／Moonkin／回 Bear、Energy→ComboPoints renderer ownership、PAIN 專用 legacy key 與模組停用清理。
• 每項資源新增／補齊字型、數字文字大小與位置、方向、尺寸、透明度、排序、前景／背景與數值能力設定；非戰鬥變更即時套用。

[size=4][b][color=#0969da]📌 [Retail 12.1 Alpha 6] - 2026.08.23[/color][/b][/size]
• 技能冷卻監控改為只在玩家精確成功施放清單技能後首次 render；新增 [color=#d97706][b]cooldownRemoveAura[/b][/color]、[color=#d97706][b]showSCDOutsideCombat[/b][/color]、[color=#d97706][b]glowSCDWhenUsable[/b][/color] 三項 per-spell 覆寫。
• Target Aura 提供匿名 diagnostics 與明確 [color=#d97706][b]/eam add target[/b][/color] 手動 popup route；不保存 Secret、AuraData、Frame 或猜測 ID。

[size=4][b][color=#0969da]📌 [Retail 12.1 Alpha 5] - 2026.08.14[/color][/b][/size]
• 新增 EAMAP1 JSON／Base64 profile codec，含白名單欄位、大小／深度／節點限制、Adler-32 checksum、preview、merge／replace 與 combat guard。
• 新增 STANDARD、ARIALN、MORPHEUS、SKURRI 字型選擇；十一套主題統一控制按鈕底色與邊框。

[size=4][b][color=#0969da]📌 [Retail 12.1 Alpha 4 ~ Alpha 1] - 2026.07 ~ 2026.08[/color][/b][/size]
• 12.1 現代化重構首版發布，全面接入原生 AuraContainer 與 Tooltip Ctrl+Alt 快捷監控通道。
• 引入 VectorGraphics / Texture SVG A/B 能力探針與完整流程測試。
• 徹底重構解耦 AuraService、CooldownService、ItemCooldownService、GroundEffectService 五大數據服務。
• 數據服務引入零分配狀態緩衝池（如 AuraStatePool 等），完全消滅運行期 GC 記憶體垃圾。
• 引入 AlertManager 中介控制器與 Scheduler 節流，消除 Layout Churn 與高頻重複計算。
[/quote]

[size=4][b][color=#f8b700]📜 歷史經典版本摘要 (TWW / DF / SL / Classic) (點擊展開/收合)[/color][/b][/size]
[quote]
• [b][Retail 12.0.7] 2026.06[/b]：專精名稱動態本地化重構、五大語系字典補齊；重構地面效果多國語言 Tooltip Scraping；拆分 7 大獨立告警框架。
• [b][Classic MOP / Retail TWW] 2025.11[/b]：新增俄語支援；微調顯示秒數小數點進位方式；光環數值依語系支援萬/K/M簡寫。
• [b][Retail TWW] 2025.07[/b]：定時更新改由 C_Timer 驅動；PositionFrame 更新頻率優化，大幅降低 CPU 佔用。
• [b][Retail DF] 2023.02[/b]：支援喚能師 (Evoker) 職業與龍能 (Essence) 顯示；支援飛龍騎術活力 (Vigor) 提示。
• [b][Retail SL] 2020.10[/b]：支援全職業核心能量高亮（真氣、聖能、碎片、狂亂、暴怒怒氣）；支援 DK 符文列切換。
[/quote]

[hr]

[size=5][b][color=#f8b700]📌 相容性與支援邊界 (Compatibility)[/color][/b][/size]

• [b]支援環境[/b]：
　• 《魔獸世界：正式服》World of Warcraft: Retail 12.1.5+ (Interface 120105 / 120100)
　• 相容通道 Retail 12.0.7+ (Interface 120007)
　• 《魔獸世界：永恆 / 無限》World of Warcraft: Forever 1.60.1+ (Interface 16001，繁中「永恆」、簡中「無限」)
• [b]不支援環境[/b]：
　• 經典懷舊服全系列（Classic Era、MoP Classic、TBC Classic、Wrath 等傳統懷舊服不在本專案支援範圍）。

[hr]

[size=5][b][color=#f8b700]🌐 說明文件與相關連結 (Documentation & Links)[/color][/b][/size]

• 📖 [b]GitHub Pages 說明文件導航中心[/b]：[url=https://ziyuefan.github.io/EventAlertModRemake/]https://ziyuefan.github.io/EventAlertModRemake/[/url]
• 📦 [b]GitHub 專案原始碼與 Release 發布[/b]：[url=https://github.com/ziyuefan/EventAlertModRemake]https://github.com/ziyuefan/EventAlertModRemake[/url]
• 📜 [b]CurseForge 專案發布頁面[/b]：[url=https://www.curseforge.com/wow/addons/eventalertmod]https://www.curseforge.com/wow/addons/eventalertmod[/url]
• 🌸 [b]奇樂 (MiliUI) 專案發布頁面[/b]：[url=https://addons.miliui.com/wow/28]https://addons.miliui.com/wow/28[/url]
• 💬 [b]WoWInterface 專案發布頁面[/b]：[url=https://www.wowinterface.com/downloads/info26550-EventAlertMod.html]https://www.wowinterface.com/downloads/info26550-EventAlertMod.html[/url]
