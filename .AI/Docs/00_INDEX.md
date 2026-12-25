<!-- EAM_DOCUMENTATION_SOURCE: zh-TW -->
# EventAlertMod Remake 說明文件導航中心 / Documentation Hub

[![GitHub](https://img.shields.io/badge/source-GitHub-181717)](https://github.com/ziyuefan/EventAlertModRemake)
[![Release](https://img.shields.io/badge/release-Alpha%209.1-orange)](https://github.com/ziyuefan/EventAlertModRemake/releases)
[![Retail](https://img.shields.io/badge/WoW-Retail%2012.1.7%20%7C%20Forever%201.60.1-blue)](https://github.com/ziyuefan/EventAlertModRemake)
[![Interface](https://img.shields.io/badge/Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%20120107%20%7C%2016001-brightgreen)](https://github.com/ziyuefan/EventAlertModRemake)

> 🚀 **專為《魔獸世界：正式服 (Retail 12.1.7 / 12.1.5 / 12.1 / 12.0+)》與《魔獸世界：永恆 / 無限 (Forever 1.60.1)》（繁中客戶端為「永恆」、簡中客戶端為「無限」）打造的超輕量、零污染、純事件驅動法術監控與戰鬥告警插件！**

歡迎使用 EventAlertMod (EAM) 正式服重構版本說明文件中心。本中心為**插件使用者 (Players & Users)** 以及**代理開發者 (AI & Human Developers)** 提供完整的資訊導覽與架構參考。

---

## 🌟 現代版 EventAlertMod (EAM) 四大核心優勢

| 傳統法術監控 / 複雜大型插件 | 現代重構版 EventAlertMod (EAM) |
| :--- | :--- |
| ⚠️ **沉重且佔用資源**：大量背景 OnUpdate 輪詢、吃記憶體、引發戰鬥掉幀。 | ⚡ **極致輕量與零負擔**：純事件驅動架構，全面引入物件池技術（State Pools）與常駐零分配佇列，消滅 GC 記憶體垃圾。 |
| ❌ **容易受污染報錯**：12.0+ 暴雪引入 Secret Values 後，常常在戰鬥中報錯噴黃字或引發 UI 異常。 | 🛡️ **暴雪 12.0+ 終極安全防護**：原生 C-Level `StatusBar:SetValue` 直通渲染與 C-Level 曲線系統（`CurveObject` / `ColorCurveObject`），配合二元階梯閥門突破受保護數值防線，絕不觸發 Taint 污染。 |
| 🔄 **設定繁瑣、需匯入字串**：需手動到網站翻找 WA 字串或手寫 Lua 條件判斷。 | 🎯 **直覺易用、秒加監控**：滑鼠停在任何技能、光環或物品上按 **`Ctrl + Alt`** 一秒加入，無需查 ID；內建 4,463 個核心法術的次世代全量法術庫與智慧預設系統。 |
| 🐢 **速度顯示不準確**：傳統插件無法偵測 10.0+ / 11.0+ / 12.0+ 飛龍騎術的真實衝刺速度。 | 🏃 **業界唯一：四合一速度淬鍊**：專屬對接 `C_PlayerInfo.GetGlidingInfo()`，完美支援 **830%~1400%** 動態極速，並支援「僅滑翔時顯示」智慧隱藏與戰鬥真實跑速快取回退！ |

---

## ✨ 十大獨立告警模組 (10 Independent Alert Modules)

EAM 擁有 10 個完全解耦、獨立排版、自由拖曳的專業監控模組：

1. 🔮 **自身光環 (Player Buff / Debuff)**：監控自身增益與減益，支援堆疊層數、剩餘吸收盾量即時顯示（如 `45.2k`、`1.2M`、`3(45k)`）、高精度倒數，以及全域＋單技能三態「脫戰後隱藏光環 (Hide Auras Outside Combat)」。
2. 🎯 **目標光環 (Target Buff / Debuff)**：精確監控當前目標之光環、控制與 Debuff 狀態，支援 Tooltip 匿名回呼與無污染安全採集，並支援脫戰自動隱藏設定。
3. ⚔️ **跨職業光環 (Cross-Class / Target Cast)**：監控敵方關鍵爆發或隊友重要增益，支援非本職業法術防誤加互動式確認對話框與脫戰隱藏控制。
4. ⏳ **技能冷卻 (Spell Cooldown)**：純透明度（Alpha=0）常駐預載模式，0.00ms 零排版延遲；支援 2D 矩陣折行 (2D Grid Layout)、每列欄數控制 (Columns per Row)、圓形環狀進度條 (`Radial Ring Mode`)、框外線性條 (`TOP/BOTTOM/LEFT/RIGHT`)、扇形倒數色彩與透明度自訂、以及非線性衝刺進度曲線。
5. 🎒 **物品冷卻 (Item Cooldown)**：飾品、主動使用裝備與消耗品冷卻監控，支援 2D 矩陣折行排版。
6. 🌋 **地面效果 (Ground Effect)**：監控玩家施放的無光環地面範圍技能（如死亡凋零、褻瀆、冰霜之球、反魔法立場），支援天賦法術族群智能對齊、多時間組別候選擷取（Duration Group Selector）與 2D 矩陣折行。
7. ⚡ **玩家職業資源 (Player Resource)**：支援 Retail 全 13 職業、40 組專精、17 種資源獨立節點（含喚能師五語系官方「龍能 / 精華 / Essence」正名），支援單一資源獨立拖曳與常見框架九宮格依附、動態最大點數（5/6/7 格）自動分割與自訂格數（0~20 格）、自訂單色與雙色漸層條、雙向條件告警（`>=` / `<=` 變色與邊緣觸發音效）、以及死亡騎士專屬 6 格動態符文儀表板（`/eam rune`）；同步支援《魔獸世界：永恆 / 無限》(Forever 1.60.1，繁中「永恆」、簡中「无限」) 經典 60 級 9 大職業資源拓撲（戰士怒氣、盜賊能量與 5 格連擊點、獵人法力與寵物集中值、術士法力與靈魂碎片、德魯伊四形態切換、聖騎/牧師/薩滿/法師法力），徹底隔離現代專精雜訊。
8. 📊 **角色屬性與吸收量 (Player Stats & Absorbs)**：依職業獨立配置，全方位即時監控角色數值（正式服 18+ 種核心屬性、四合一速度、護甲值、總吸收盾量與治療吸收量）；永恆服 (Forever 1.60.1) 專屬支援 11 大實機校準屬性換算與原生 `GameTooltip` 知識引擎（含攻擊強度 `14 AP = 1 DPS`、防禦 440 首領免暴、護甲 `75%` 免傷上限、精神坐臥回血 `+33%`）、五大魔法抗性、法力 (`mana`) 與精神 5 秒回魔規則 (5SR) 三態視覺提醒，以及全螢幕柔和暗角藍色泛光 (`EAM_SpiritActiveGlowFrame`)。
9. 🗡️ **武器臨時附魔 (Weapon Enchant)**：獨立專屬服務 (`WeaponEnchantService`) 與獨立設定視窗 (`WeaponEnchantPanel` / `/eam enchant`)，優先串接 `C_PaperDollInfo.GetTemporaryEnchantmentInfo` 與 `C_Item.GetWeaponEnchantInfo`（含 `GetWeaponEnchantInfo()` 備援），即時追蹤主手 (`Slot 16`)、副手 (`Slot 17`) 與遠程 (`Slot 18`) 磨刀石／毒藥／油類／薩滿灌注與聖騎士神聖儀式；支援「框外附魔小圖示」(`badgeOutside`) 防 Glow 遮擋、並排武器介紹＋附魔內容雙重 Tooltip、缺附魔／到期亮框＋節流音效與自由定位。
10. 🗿 **圖騰狀態監控 (Totem)**：獨立專屬服務 (`TotemService`) 與獨立設定面板 (`TotemPanel` / `/eam totem`)，預先建構戰鬥安全槽位框體 (`Slot 1..4` 火／地／水／風) 與 `AlertManager` 專用路由守衛，相容正式服 `DurationObject` 與永恆服 `GetTotemInfo`；支援四槽位獨立開關、作用中／到期發光高亮、倒數門檻、節流音效、原生 `SetTotem` Tooltip 與 15 秒一鍵模擬預覽 (`/eam totem test`)。

---

## 🔥 近期版本重大里程碑 (Recent Release Milestones)

- 🌟 **[Retail 12.1.7 & Forever 1.60.1 Alpha 9.1] - 2026.12.25**
    - **正式服 12.1.7 (`120107`) 相容更新與雙引擎保護**：完成 Wiki（`revid=6919765`）、`Gethe/wow-ui-source`（Build `71263`）與 `Ketho/BlizzardInterfaceResources`（Build `71087`）全量比對；TOC 納入 `120107` 並完整保留 `16001`，`Constants.lua` 推進至 `TARGET_INTERFACE = 120107`，`WeaponEnchantService` 增設 `enchantIconID > 0` 防禦守衛，`DebugCenterPanel` 動態顯示實際客戶端版號。
    - **自身減益預渲染原生群組 (`EAM_GROUP_PLAYER_DEBUFF_AUTO`) 與單筆光環極性切換 (`auraFilter`) [雙版本共通]**：於脫戰預先建立 8~10 顆原生自身減益槽位由暴雪引擎在戰鬥／副本／首領戰中零污染自動填入，提供 5 種模式循環與獨立換行顯示，並於單筆條件新增光環極性切換、`/eam add <unit> <spellID> [buff|debuff]`、固定槽位防劫持守衛與 `ProfileCodec` 支援。
    - **光環與冷卻獨立倒數陰影、掃描指針開關與調色盤 (`showAuraCooldownSwipe` / `showCooldownSwipe` / `showCooldownEdge`) [雙版本共通]**：於 Tab 4 拆分為光環與冷卻獨立倒數陰影開關，並新增「顯示倒數掃描指針」（預設關閉）與「指針顏色」調色盤（預設經典金色 `#FFD100`）；支援 `0%` 陰影透明度純指針模式，完整貫穿原生光環、通用渲染器、圖騰模組、即時預覽與 `ProfileCodec`。
    - **目標光環施法者名稱開關 (`showCasterName`) [雙版本共通]**：於 Tab 3 新增「顯示目標光環施法者名稱」（預設關閉），僅於開啟時綁定 `SetCasterName` 並觸發原生光環容器安全重建。
    - **主設定面板編譯期上限修復 (`Options.lua:1979`)、永恆團本 DEBUFF 與獵人遠程屬性校準**：以 8 組 `do ... end` 隔離將 `createFrame()` 區域變數峰值由 `203` 降至 `84`，於 `test_native_apis.py` 補齊 `MAXVARS <= 200` 靜態門禁；修復 `ForeverCatalog` 魯莽／虛弱詛咒與 8 組團本 DEBUFF（443 個唯一 ID）；新增 Forever 遠程攻強／遠程攻速並修復箭袋加速與三系最大致命一擊；5 語系同步 27 組詞條。
    - **AI 治理憲章升級 v1.6**：撤除 Argon / Flash 模型治理，確立 AGY 內建 `Orchestrator (Neon)` 優先與 `Neon (Extra High)` ＋ `Hydrogen` 動態雙模型架構。
- 🌟 **[Retail 12.1.5 & Forever 1.60.1 Alpha 9.0] - 2026.11.16**
    - **獨立圖騰狀態監控模組與專屬設定面板 (`TotemService` & `TotemPanel`) [雙版本共通]**：預先建立非戰鬥安全 HUD 槽位框體並與通用 Renderer 解耦，徹底修復戰鬥中施放圖騰因 `combatDeferred` 或過嚴 Secret 檢查而不顯示的問題；提供主題連動設定面板 (`/eam totem`) 與 15 秒模擬預覽 (`/eam totem test`)。
    - **獨立武器臨時附魔模組、專屬面板與雙 Tooltip (`WeaponEnchantService`) [雙版本共通]**：雙軌採樣 `C_PaperDollInfo.GetTemporaryEnchantmentInfo` 與 `C_Item.GetWeaponEnchantInfo`，提供主題連動獨立面板 (`/eam enchant`)、框外角落小圖示 (`badgeOutside`) 防 Glow 遮擋、並排武器介紹＋附魔內容雙重 Tooltip 與節流音效警示。
    - **預設冷卻倒數陰影透明度調降至 50% (`cooldownSwipeAlpha = 0.5`) [雙版本共通]**：全面調整轉圈遮罩透明度預設與重設值，提升倒數期間圖示清晰度（含獨立圖騰框架轉圈遮罩）。
    - **永恆服 11 大角色屬性機制校準、法力 5SR 與資源面板過濾 [Forever 1.60.1 專屬]**：依實機面板數據校準 11 大屬性換算 (`14 AP = 1 DPS`、`440` 防禦首領免暴、護甲 `75%` 上限、精神坐臥回血 `+33%`、招架提速)、擴展 `mana` / 5SR 藍光 (`EAM_SpiritActiveGlowFrame`)、精簡 Forever 經典資源清單與自動啟動 `SpellRankService`。
    - **光環脫戰自動隱藏全域與單技能三態覆寫 [雙版本共通]**：於一般設定與單技能條件提供全域開關與「跟隨全域／強制開／強制關」三態覆寫，全面貫通 Legacy `AuraService` 與 Retail 12.1+ 原生容器。
    - **Forever 名稱校準與 AI 雙軌治理升級 (Track B 啟用)**：統一繁中「永恆」／簡中「无限」，明確區隔非 `Classic Era`；升級 `AI_GOVERNANCE_DIRECTIVE.xml` 至 **v1.4**（補完 Level 3 閉合 `<argon_ticket>` XML 契約並切換至 **Track B：`Gemini 4 Hydrogen (XHigh)` 仲裁 ＋ `Hydrogen` 四階動態強度**，新增 `eam-dual-track-orchestration` 技能）。
- 🌟 **[Retail 12.1.5 & Forever 1.60.1 Alpha 8.9] - 2026.11.08**
    - **雙版本跨時代統一架構 (Multi-Flavor Unified Architecture)**：全面適配魔獸世界正式服 12.1.5（Interface: `120105`，向下相容 `120100` / `120007`）與《魔獸世界：永恆 / 無限》1.60.1（繁中「永恆」、簡中「無限」）（Interface: `16001`，專案代號 Camelot），單一程式碼庫自動偵測環境，實現零程式碼分岔。
    - **暴雪 12.1.5 & 1.60.1 秘密值 (Secret Values) 終極安全防護熱修復**：徹底修復失去控制冷卻 `locDur`（Secret Number 比較）與光環全量更新 `isFullUpdate`（Secret Boolean 判斷）在戰鬥中引發的運算中斷；採用 `issecretvalue()` 與 `canaccessvalue()` 雙重防禦檢驗，受保護數值直接單向傳遞至原生 `Cooldown:SetCooldown`、`DurationObject` 與 `StatusBar:SetValue`，戰鬥中零黃字噴錯、零 UI 污染。
    - **永恆服法術技能全等級管理 (Forever Spell Rank Multi-Tier Lifecycle) [Forever 1.60.1 專屬]**：整合永恆服 `C_SpellBook` 與 `C_Spell.GetSpellSubtext`，自動展開並匹配同一法術之所有歷史與當前等級，原生光環容器支援全等級雜湊集合過濾（`includeSpellIDs = { [r1]=true, [r2]=true, ... }`），單一槽位無重複圖示精確匹配降階施法 (Downranking) 與隊友增益。
    - **永恆服經典 60 級 9 大職業資源拓撲 [Forever 1.60.1 專屬]**：專屬打造經典 9 大職業（戰士怒氣、盜賊能量與連擊點、獵人法力與寵物集中值、術士法力與靈魂碎片、德魯伊四形態切換、聖騎/牧師/薩滿/法師法力）資源拓撲，徹底隔離現代專精與多餘資源型態（真氣、龍能、狂亂、符文、聖能、秘法充能等）。
    - **五大魔法抗性即時戰鬥監控 [Forever 1.60.1 專屬]**：角色屬性面板新增秘法 (`resistArcane`)、火焰 (`resistFire`)、冰霜 (`resistFrost`)、自然 (`resistNature`) 與暗影 (`resistShadow`) 五大抗性監控，直通取值 `UnitResistance("player", damageClass)` 之有效抗性 (`effectiveRes`)，支援警戒值紅框與自訂進度條。
    - **精神 5 秒回魔規則 (5SR) 狀態機、MP5/HP5 雙恢復提醒與動態藍光閃爍 [Forever 1.60.1 專屬]**：監控精神主屬性 (`spirit`) 與施法後 5 秒回魔狀態機；提供 `FULL`（精神 + MP5/HP5）、`REGEN_ONLY`（僅顯示回魔/回血）與 `STAT_ONLY`（僅顯示精神）三種呈現模式；脫離 5 秒規則進入全速回魔時觸發 Active 圖示發光邊框、無圖示文字 1.32x 放大與 1.45x 脈衝彈跳、以及可選全螢幕寶石藍邊框呼吸閃爍警示（附 `[測試藍框]` 按鈕）；同步納入經典防禦技能、獵人寵物快樂度/忠誠度、遠程彈藥警報、護甲穿透與十字軍等經典飾品觸發監控。
    - **原生光環雙條渲染、Pandemic 三態呼吸動畫與進場光暈 [Retail 12.1.5 專屬]**：實裝 `CustomAuraButton:SetApplicationBar(bar)` 與 `SetDurationBar(bar)` 原生雙條計量管線；深度適配 12.1.5 原生 Pandemic 三態呼吸微動動畫 (`AddPandemicEnter/Active/LeaveAnimation`)、大招/Proc 進場光暈 (`AddAuraShown/AssignedAnimation`) 與 `C_UnitAuras.GetRefreshCarryOverDuration` 30% 精準結餘計算。
    - **零 GC TimedSignalMap 原生排程器引擎 [雙版本共通]**：深度整合 12.1.5 `C_Timer.NewTimedSignalMap` 與 `TimerUtil.CreateTimedSignalCallbackMap` 原生鍵值排程機制，搭配防禦性 Proxy Table 保護，實現重複定時重設零記憶體配置 (Zero-Alloc Key Rescheduling)。
    - **4K 視網膜級物理像素對齊 [雙版本共通]**：全面套用 `PixelUtil.SetRoundLayoutToNearestPixelRecursively` / `Util.snapToPixels` 至資源條、分割線與光環外框雙條，消除高解析度下 1px 發虛。
    - **Profile 設定檔 EAMAP2 原生 Deflate 壓縮 [雙版本共通]**：整合原生 `C_EncodingUtil` 實裝 `EAMAP2:` 壓縮協定，縮減 60%~75% 分享字串長度，並完整向下相容 `EAMAP1:` 解碼；實裝 `EvaluateColorFromBoolean` 秘密布林安全染色與 `C_CombatAudioAlert` 戰鬥語音 TTS。
    - **視窗位置一鍵重設命令 [雙版本共通]**：新增 `/eam reset`（別名：`/eam resetpos`、`/eam center`），可隨時將主設定面板一鍵重置回螢幕正中央。
- 🌟 **[Retail 12.1.5 Alpha 8.8] - 2026.10.23**
    - **職業資源獨立自由拖曳與常見框架九宮格依附 (Independent Resource Positioning & 9-Point Frame Attachment)**：支援將每個職業資源獨立設為「自由移動 (FREE)」或「依附框架 (ATTACH)」，內建玩家、目標、專注目標、個人資源條與 EAM 主錨點依附，並提供九宮格精確方位與 X/Y 偏移微調。
    - **職業資源動態點數自動分割與自訂格數 (Dynamic & Custom StatusBar Segments)**：連擊點數、聖能、真氣、秘法充能、靈魂裂片與龍能自動對齊天賦加成後之實際上限（5/6/7 格），並提供「自訂分割格數 (0~20 格)」滑桿供任意資源條繪製百分比刻度線。
    - **職業資源自訂雙色漸層與條件告警系統 (Custom Gradient & Conditional Alerts)**：支援「預設職業動態色」、「自訂單色」、「自訂雙色漸層 (Custom Gradient)」三種色彩模式（透過 `Texture:SetGradient` 與 `C_CurveUtil.CreateColorCurve` 雙軌兼容 Secret Value），以及 `>=` / `<=` 條件告警變色與一次性邊緣觸發音效。
    - **喚能師 (Evoker) 職業資源正名與五語系官方對齊**：全面修正喚能師核心職業資源為官方「龍能 (`zhTW`) / 精華 (`zhCN`) / Essence (`enUS`) / 정수 (`koKR`) / Сущность (`ruRU`)」，並將 LibSharedMedia-3.0 升級至最新官方版本 `r159` (`8020003`)。
    - **全模組圖示外框自訂顏色與無框模式 (Customizable Module Border Colors & Borderless Mode)**：為自身光環、目標光環、跨職業、技能冷卻、物品冷卻與地面效果新增獨立外框色彩選擇器與「無外框」開關，並將預設圖示外框線寬加粗至 `2px` 搭配雙層發光強化。
    - **地面效果多時間組別候選擷取 (Multi-Duration Candidate Selector)**：自動解析法術說明中所有持續秒數（如「持續 5 秒… 持續 12 秒」），透過下拉選單一鍵切換並雙向連動手動秒數框。
    - **引導技能先驗冷卻即刻初始化與 60ms 零污染突發 CDR 取樣器**：完美支援冰霜射線 (205021) 引導瞬間 60s 倒數與彗星風暴零 CD 覆蓋保護，搭配 60ms 突發取樣器精確捕捉冰槍術 + 白化天賦減 CD 與冰霜之球地面效果延長 0.1s。
    - **Retail 12.1.5 原生 API 現代化對齊**：整合 `C_Timer.NewTimedSignalMap` C++ 零分配排程、`AuraContainerUtil.GetPandemicWindow`、`AddAuraShown/AssignedAnimation`、`PixelUtil` 像素對齊與 `C_Intl` 語系折疊搜尋。
- 🌟 **[Retail 12.1.0 Alpha 8.7] - 2026.09.27**
    - **零分配佇列與冷卻事件合併節流 (Zero-Allocation Queue & Cooldown Event Coalescing)**：重構 `AlertManager.pendingUpdates` 為常駐槽位快取，消除戰鬥高頻 GC；`CooldownService` 實作同幀事件合併與 9 維度髒值比對，無視覺變化時 100% 抑制無效重繪。
    - **冷卻飛行記錄器 (`/eam trace`) 與引擎效能遙測儀表板 (`/eam metrics`)**：內建 Ring Buffer 飛行黑盒子（捕捉施法、天賦覆蓋、秘密值降級與狀態跳變）與微秒級熱路徑耗時剖析儀表板，支援一鍵匯出結構化報告。
    - **天賦動態減 CD 即時重繪與目標切換光環精準刷新**：針對非秘密冷卻新增到期時間平移偵測（> 0.05s 即時重繪扇形遮罩），並修復切換目標時目標光環殘留問題。
- 🌟 **[Retail 12.1.0 Alpha 8.6] - 2026.09.19**
    - **修復戰鬥中光環消失延遲與天賦變身法術冷卻誤觸發**：新增光環實例反向索引表 (`auraInstanceIndex`) 達成 0.00ms 即時移除；重構 `UNIT_SPELLCAST_SUCCEEDED` 為精確 ID 與主動覆蓋表雙向檢驗，杜絕被動天賦連帶污染。
    - **修復開戰瞬間冷卻圖示不倒數與隱藏父框架計時停擺**：將核心計時驅動器 (`EAM_SchedulerFrame`) 與事件路由升格為獨立頂層常駐框架，並以預熱快取突破開戰瞬間 Secret Value 封鎖。
    - **新增自動戰術群組與五語系鍵盤快捷鍵提示**：全自動依玩家天賦配置生成 4 大戰術群組，並在設定面板全面顯示對應鍵盤快捷鍵（`Delete`、`Ctrl+F`、`Ctrl+S`、`ESC`）。
- 🌟 **[Retail 12.1.0 Alpha 8.5] - 2026.09.08 ~ 2026.09.12**
    - **飛龍模式飛速專屬：僅滑翔時顯示圖示 (Skyriding Speed Gliding-Only Display Option)**：為角色屬性「飛龍模式飛速 (skyridingSpeed)」新增專屬選項，僅在空中滑翔飛行時顯示數值百分比，未滑翔時自動隱藏，避免 0% 佔用畫面。
    - **扇形倒數色彩與透明度自訂 (Cooldown Swipe Color & Alpha Customization)**：告警圖示與預覽面板之冷卻扇形倒數支援透明度與色彩自訂，預設經典黑 (0, 0, 0, 0.8)，徹底解決純白扇形刺眼與遮擋圖示問題。
    - **非本職業專屬法術新增防誤加確認對話框 (Non-Class Spell Add Interactive Confirmation)**：輸入非當前職業法術時彈出主題確認對話框，保留玩家自選強制加入或取消，絕不擅自竄改至跨職業清單。
    - **11 大經典復古與現代主題調色盤深度重構與考證**：精確還原 EAM 經典復刻、FF7 戰鬥視窗、Windows XP/7/10、DOS CRT 綠屏、倚天中文、Red Alert 等 11 種主題，修復 Modern WoW 垂直漸層管線與子視窗主題註冊。
    - **ESC 鍵無損純透明度抑制與冷卻預渲染保護 (Zero-Alpha Suppression on ESC Key)**：遊戲中按 ESC 隱藏提醒圖示全面改採純透明度抑制 (`SetAlpha(0)`)，絕不銷毀 Frame 物件，保留 2D 排版矩陣與背景冷卻動畫。
    - **角色屬性面板 4-Tab 模組化與防遮擋排版 (Player Stats 4-Tab Modular Layout)**：擴大至 720x540，重構為「顯示與圖示」、「字型與格式」、「警戒門檻」、「位置與錨點」4 大獨立頁籤，消除滑桿重疊。
    - **職業資源狀態條垂直生長修復 (Vertical Resource StatusBar Growth Fix)**：修復資源條 VERTICAL 模式無法向上生長問題，正確轉置寬高與點數分隔線。
    - **獨立即時效果預覽小視窗 (Independent Live Preview Panel)**：自由拖曳、螢幕鎖定之獨立效果預覽視窗，支援「告警圖示」、「職業資源」、「角色屬性」3 大頁籤，免進戰鬥即可測試倒數變色、Proc 金光與 Pandemic 綠框。
    - **暴雪原生 CurveObject / ColorCurveObject 曲線架構全面接入**：對齊 Patch 12.0.0 底層 C-Level 曲線系統，能量條平滑動態變色，階梯閥門曲線突破受保護秘密值防線，精確支援 20%/35% 斬殺線。
    - **SecondsFormatter 自適應精度曲線與非線性冷卻衝刺張力**：高精度自適應階梯切換小數點，冷卻最後 15% 衝刺加速。
    - **全螢幕瀕死低血量動態呼吸警示 (Dynamic Low Health Warning Pulse)**：依血量比例觸發全螢幕邊緣深紅動態呼吸脈動。
- 🌟 **[Retail 12.1.0 Alpha 8.4] - 2026.09.04**
    - **光環與冷卻模組 2D 矩陣折行排版與每列欄數自訂 (2D Grid Layout Engine)**：自身光環、目標光環、技能冷卻、物品冷卻與地面效果全面升級為二維矩陣排版，圖示超額自動向下一列折行，並提供 1~20 欄數滑桿。
    - **預渲染冷卻隨戰鬥隱藏與純透明度切換 (Pre-rendered Cooldown Combat Visibility)**：非戰鬥狀態預渲染圖示透過 `SetAlpha(0)` 平滑隱藏，進入戰鬥瞬間待命顯現，槽位完全常駐杜絕跳動與 Taint。
    - **戰鬥中移動速度防護與真實快取回退 (Combat Speed Restriction Guard)**：徹底解決 Retail 12.x 戰鬥中 `GetUnitSpeed` 限制回傳 1.0 導致顯示 14.3% 跑速的暴雪缺陷，自動回退真實脫戰快取。
    - **技能冷卻清單 Location Order 排序與單一法術獨立預佔位**：新增 Location Order 數字框與 ▲/▼ 上下調換，支援單一技能獨立開啟未冷卻灰階待命。
    - **角色屬性戰鬥即時更新與 C-Level 零 GC 渲染**：全面採用 `FontString:SetFormattedText` 格式化，修復戰鬥中屬性數值凍結未更新問題。
- 🌟 **[Retail 12.1.0 Alpha 8.3] - 2026.08.28**
    - **次世代全量法術庫與智慧預設系統 (Next-Gen Master Spell Catalog)**：5 語系離線先驗資料庫，收錄全 13 職業、40 專精與 39 英雄天賦樹共 4,463 個核心法術與 466 個光環，支援樹狀展開與一鍵天賦動態同步。
    - **多維戰術群組與標籤管理模組 (Multidimensional Group Management Module)**：內建 4 大系統戰術群組（主要爆發、關鍵減傷、控場打斷、地面效果），支援獨立全域開關、僅戰鬥中顯示與多選複選器。
    - **穩定性與相容性強化**：全面替換過時 API 為現代 `C_Spell` / `C_Item`，Profile Codec 匯出解碼唯一性過濾修復。
- 🌟 **[Retail 12.1.0 Alpha 8.2] - 2026.08.27**
    - **LibSharedMedia-3.0 (SharedMedia) 素材生態全面整合**：實作 `ensureLSM` 動態探測與 `PLAYER_LOGIN` 延遲同步，完整支援第三方音效/字型包，安全雙軌播放 (`MediaService.playSound`) 與 12.1 Native Aura 音效接入。
    - **全域字型熱套用（免 `/reload` 即時生效）**：解鎖存檔白名單，預覽圖示、一般圖示、職業資源與人物屬性文字即時重繪。
    - **UI 下拉選單長清單自適應捲動容器**：支援數十至數百項素材之捲軸與滑鼠滾輪平滑捲動。
- 🌟 **[Retail 12.1.0 Alpha 8.1] - 2026.08.26**
    - **技能冷卻純透明度（Alpha=0）隱藏模式與全監控冷卻預先錨定**：非戰鬥狀態預先建立 Frame 與計算座標，冷卻完成透過 `SetAlpha(0)` 隱藏，實現 0.00ms 零 GC 零排版延遲且 100% 免疫戰鬥鎖定。
    - **角色屬性與副屬性戰鬥中防歸零快取備援**：建立 18 項屬性 `lastKnownStats` 記憶體快取，戰鬥受限自動無縫回退真實數值。
- 🌟 **[Retail 12.1.0 Alpha 8.0] - 2026.08.25**
    - **角色屬性依職業獨立設定 (Per-Class Player Stat Profiles)**：每種職業擁有 100% 獨立的屬性監控配置、閾值與獨立位置座標。
    - **吸收盾與治療吸收量雙軌偵測強化**：原生 Unit API + `C_UnitAuras` 點數雙軌即時累加運算。
    - **取消圖示純文字自適應排版與指定位置 (Iconless Adaptive Layout)**：純文字與圖示項目均能完美等距貼齊、零文字重疊。
    - **光環模組支援護盾吸收量即時顯示 (Aura Shield Absorb Amount Display)**：光環圖示右下角疊加層精確格式化顯示剩餘吸收盾量（如 `45.2k`、`1.2M`、`3(45k)`）。
- 🌟 **[Retail 12.1.0 Alpha 7.8 ~ 7.9] - 2026.08.24**
    - **「★ 角色屬性與吸收量監控」全新模組**：18 種核心屬性取值監控，四合一速度（地面、水下、懸浮飛行、飛龍滑翔 830%~1400%）。
    - **全介面 10 大視窗控制項懸停提示 (Comprehensive UI Hover Tooltips)** 與主視窗螢幕邊界鎖定 (`/eam reset`)。
    - **全模組自訂替代圖示支援 (Custom Icon Override)** 與經典奶牛頭位置預覽。
- 🌟 **[Retail 12.1.0 Alpha 7.1 ~ 7.7] - 2026.08.23**
    - **階層式無縫吸附 (APPEND Docking)**、子視窗聯動移動錨點與全二級側窗互斥機制。
    - **Profile 設定檔跨角色分享 (EAMAP1 JSON / Base64)**。
    - **死亡騎士符文儀表板**：依專精動態切換圖示，內建 6 格微型充能冷卻條與 `/eam rune` 診斷視窗。
    - **充能技能 Secret 邊界防護與環形進度條 (`Radial Ring Mode`)**。
    - **地面效果 Base / Override 法術族群智能對齊**。
- 🌟 **[Retail 12.1.0 Alpha 5 ~ 7.0] - 2026.08.14 ~ 2026.08.23**
    - **17 種玩家職業資源獨立監控節點**。
    - **11 套精美主題風格與 5 大語言本地化 (zhTW, zhCN, enUS, koKR, ruRU)**。
- 🌟 **[Retail 12.1.0 Alpha 1 ~ 4] - 2026.07 ~ 2026.08**
    - **Retail 12.1 Native Aura (`CustomAuraContainer`) 重構首發**。
    - **零分配狀態緩衝池 (Zero-Allocation State Pools)**。
    - **Tooltip `Ctrl + Alt` 一秒快捷加入監控通道**。

---

## 🎮 插件使用者 / 玩家專區 (Players & Users)

如果您是使用此插件的玩家，請造訪以下檔案了解如何安裝、使用插件以及查看完整的更新歷史：

*   📖 **[快速使用指南 (README)](README.md.html)**
    *   插件安裝指引、命令列指令大全、圖文介面導覽、自訂圖示與 9 大獨立監控模組特色功能詳解。
*   📜 **[版本更新日誌 (Changelog)](changelog.txt.html)**
    *   查看自重構以來所有 Alpha 版本的完整更新條目與修正細節。

---

## 🤖 代理開發與技術文檔專區 (AI & Human Developers)

如果您是參與本專案的 AI 編碼助理或是人類協作者，請詳細閱讀以下專案架構、開發規範與技術報告：

### 🛠️ 開發核心指導與規範 (Core Guidelines)
*   🔑 **[AI 開發入口與硬性限制 (AGENTS)](AGENTS.md.html)**
    *   **開發 Fact-of-Truth 最核心導引**。包含戰鬥中 Secret 檢查機制、Taint 防禦規則、OnUpdate 控制、以及開發版打包快捷指令。
*   🔄 **[子代理派工與協作工作流 (Subagent Workflow)](17_SUBAGENT_WORKFLOW.md.html)**
    *   多 AI 專家（子代理）協作開發流程、RACI 矩陣（權責劃分）及 QC 根因分析的工程實施準則。
*   🧭 **[專家角色 RACI 矩陣 (Expert RACI)](21_RACI_EXPERTS_MATRIX.md.html)**
    *   24 位 canonical 專家名冊、唯一問責者、證據分級與派工簽收規則。
*   🔎 **[2026-06-21 專家會審報告](24_EXPERT_COUNCIL_REVIEW_20260621.md.html)**
    *   Retail 12.1 Aura readiness、Secret／Taint、效能與文件治理的分級檢討結果。
*   🚀 **[Antigravity 接手理解基準檔 (Baseline Assessment)](31_TAKEOVER_UNDERSTANDING_BASELINE_20260823_200615.md.html)**
    *   AI 治理、WoW Retail 12.x API 邊界、零 GC 效能架構、多職業資源與發布體系之權威理解基準點。
*   🧠 **[EAM 核心技能體系與 Agentic AI 治理哲學 (Skill Ecosystem & Philosophy)](32_EAM_SKILL_ECOSYSTEM_AND_PHILOSOPHY.md.html)**
    *   **全面技能化（Everything as a Skill）核心手冊**。涵蓋 5 大領域 28 項 `eam-*` 專用技能、漸進式揭露（Progressive Disclosure）、確定性交付與永續維護哲學。
*   📜 **[AI 代理人專用結構化 XML 治理指引 (AI Governance Directive)](33_AI_GOVERNANCE_DIRECTIVE.md.html)**
    *   **大語言模型與子代理人專用結構化 XML 指導檔 (v1.6)**。定義何時增設/加載 XML 準則、不可逾越鐵律、`Gemini 4 Neon (Extra High)` 規劃派工審核 ＋ `Gemini 4 Hydrogen` 動態思考強度執行（選用 AGY `Orchestrator (Neon)` 時以內建雙模型為主）、Retail 12.x Secret 哨兵防線、主動故障預測協議，以及 Level 3 閉合 `<eam_ticket>` XML 派工契約。實體 XML 儲存於 `AI_GOVERNANCE_DIRECTIVE.xml`。
*   📝 **[CurseForge 專案說明與更新日誌 Markdown 語法權威規範](34_CURSEFORGE_MARKDOWN_AUTHORING_GUIDE.md.html)**
    *   **CurseForge 與 GitHub 雙平台發布排版標準**。涵蓋 HTML Sanitizer 白名單、禁用表格轉嵌套清單規範、安全警報框與自動化審計契約。
*   🧭 **[WoW AddOn 開發之 MCP 與工具路由權威政策 (WoW MCP Tool Routing Policy)](35_WOW_MCP_TOOL_ROUTING_POLICY.md.html)**
    *   **6 大 WoW MCP 伺服器權責分工與查證階梯**。定義本機 CASC 實證優先、Nighthawk 主幹檢索、Hated 工具箱驗證與最小修改原則。

### 🏗️ 系統架構與 API 邊界 (Architecture & API)
*   📐 **[整體重構系統架構 (Architecture)](01_ARCHITECTURE.md.html)**
    *   數據層與渲染層（Renderer）完全解耦、EventRouter 事件驅動模型、以及 AlertManager 批次節流的系統級設計。
*   🛡️ **[正式服 12.x API 安全防線 (Retail API Boundaries)](02_RETAIL_API_BOUNDARIES.md.html)**
    *   四大核心 Secret 檢查 API、Table 索引安全防禦、與 C++ DurationObject 渲染通道。
*   📡 **[Retail API Change Intelligence：12.0.0 起始基線](25_RETAIL_API_CHANGE_INTELLIGENCE.md.html)**
    *   APICHG 版本情報、TOC／revision 矩陣、12.0.0～12.1.5 演進與 EAM 遷移窗口。
*   🧩 **[Retail 12.1 AuraContainer Native Backend](23_AURA_CONTAINER_IMPLEMENTATION.md.html)**
    *   68914 API 契約、Native/Legacy 分流、Slot/Group、Aura Sound、SavedVariables v2 與 PTR RQA 清單。
*   ⚡ **[玩家職業資源重構報告 (Player Resource Refactor)](30_PLAYER_RESOURCE_REFACTOR_REPORT.md.html)**
    *   17 種資源、13 職業／40 專精候選拓撲、德魯伊形態切換、DK 六槽符文與 Secret 資源寫入槽架構。
*   📚 **[全 13 職業 40 專精與英雄天賦資料庫 (Class & Spec Database)](18_RETAIL_12X_CLASS_SPECIALIZATION_HERO_TALENT_DATABASE.md.html)**
    *   涵蓋全職業專精核心技能、爆發光環與英雄天賦之完整離線先驗資料庫。
*   💾 **[數據狀態 Schema 規範 (State Schema)](03_STATE_SCHEMA.md.html)**
    *   零配置池（AuraStatePool）的數據格式定義、計時器狀態、以及回收邏輯。
*   📜 **[模組內部契約規範 (Module Contracts)](04_MODULE_CONTRACTS.md.html)**
    *   五大數據服務與 Renderer/AlertManager 之間的接口契約定義。

### ⚡ 效能優化與質量控管 (Performance & QA)
*   🏎️ **[極限效能與 JIT 編譯優化指南 (Performance Guide)](05_PERFORMANCE_GUIDE.md.html)**
    *   戰鬥熱路徑中 anonymous closures 產生的垃圾避讓、`pcall` 故障隔離、及 0-AllocationStatePool 的 JIT 優化實作。
*   🔍 **[極限效能與 Taint 零污染稽核報告 (Performance & Taint Audit)](23_PERFORMANCE_TAINT_AUDIT_REPORT.md.html)**
    *   深度靜態分析與實機壓測檢驗報告，驗證零記憶體洩漏與完全免於戰鬥污染。
*   📋 **[正式服實機測試計畫 (Test Plan)](06_TEST_PLAN_RETAIL.md.html)**
    *   冒煙測試案例、實機戰鬥 taint 檢驗、以及開發版打包安裝驗證方案。
*   🧪 **[流程驗證與開發回灌框架 (Flow Validation)](26_FLOW_VALIDATION_FRAMEWORK.md.html)**
    *   共用離線／實機案例、遊戲內測試按鈕、JSON／Markdown 報告與 WTF 回灌流程。
*   🔬 **[QC 品質工程與根因分析指南 (QC Root Cause Analysis)](22_QC_ROOT_CAUSE_ANALYSIS_GUIDE.md.html)**
    *   針對缺陷進行多維度歸因、防禦邊界檢驗與回歸測試之標準方法論。
*   🖥️ **[本機 WoW 開發環境基準 (Local WoW Environment)](27_LOCAL_WOW_ENVIRONMENT.md.html)**
    *   `D:\World of Warcraft` 的 12.0.7／12.1.0 版本映射、WTF 路徑推導，以及針對客戶端目錄之 SymbolicLink / Junction / Reparse Point 實施 fail-closed 防禦保護。
*   📓 **[開發瓶頸與避坑日誌 (Development Issue Log)](15_DEVELOPMENT_ISSUE_LOG.md.html)**
    *   記錄所有已解決的 JIT Abort、Blizzard protected frames 限制、與 frame clipsChildren 等邊界問題。
*   🔄 **[專案續接與試錯索引 (Project Continuity)](28_PROJECT_CONTINUITY.md.html)**
    *   上下文壓縮、代理交接或長時間中斷後的第一個人類可讀續接點。
*   🎮 **[真人實機驗證操作指南 (Live Test Step Guide)](29_LIVE_TEST_STEP_GUIDE.md.html)**
    *   37 個真實遊戲客戶端操作案例的執行步驟與簽收手冊。
