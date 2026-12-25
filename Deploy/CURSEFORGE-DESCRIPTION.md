<h1>EventAlertMod Retail 12.1.7 &amp; Forever 1.60.1 (EAM)</h1>

<p>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/source-GitHub-181717" alt="GitHub"></a>
  <a href="https://ziyuefan.github.io/EventAlertModRemake/"><img src="https://img.shields.io/badge/docs-GitHub%20Pages-blueviolet" alt="Docs"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake/releases"><img src="https://img.shields.io/badge/release-Alpha%209.1-orange" alt="Release"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/WoW-Retail%2012.1.7%20%7C%20Forever%201.60.1-blue" alt="Retail"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%20120107%20%7C%2016001-brightgreen" alt="Interface"></a>
</p>

<blockquote>
  <p>
    🚀 <strong>專為《魔獸世界：正式服 (Retail 12.1.7 / 12.1.5 / 12.1 / 12.0+)》與《魔獸世界：永恆 / 無限 (Forever 1.60.1)》（繁中客戶端為「永恆」、簡中客戶端為「無限」）打造的超輕量、零污染、純事件驅動法術監控與戰鬥告警插件！</strong><br>
    <em>Ultra-lightweight, zero-taint, pure event-driven buff/debuff, cooldown (CD), and combat alert AddOn crafted for World of Warcraft: Retail (12.1.7 / 12.1.5 / 12.1 / 12.0+) and Forever (1.60.1, zhTW: 永恆 / zhCN: 無限)!</em><br><br>
    🌐 <strong>官方線上說明文件與導航中心 / Official Documentation Hub</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/">https://ziyuefan.github.io/EventAlertModRemake/</a>
  </p>
</blockquote>

<hr>

<h2>🌟 為什麼選擇現代版 EventAlertMod (EAM)？（四大差異化核心優勢 / Four Core Advantages）</h2>
<div class="spoiler">

<table>
  <thead>
    <tr>
      <th align="left">傳統法術監控 / 複雜大型插件 (Traditional AddOns)</th>
      <th align="left">現代重構版 EventAlertMod (EAM Modern Remake)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td>⚠️ <strong>沉重且佔用資源</strong>：大量背景 OnUpdate 輪詢、吃記憶體、引發戰鬥掉幀。<br><em><strong>Heavy resource drain</strong>: Frequent OnUpdate polling, high memory usage, and combat frame drops.</em></td>
      <td>⚡ <strong>極致輕量與零負擔</strong>：純事件驅動架構，全面引入物件池技術（State Pools），消滅 GC 記憶體垃圾。<br><em><strong>Ultra-lightweight &amp; zero overhead</strong>: Pure event-driven architecture with zero-allocation State Pools, eliminating GC stutter.</em></td>
    </tr>
    <tr>
      <td>❌ <strong>容易受污染報錯</strong>：12.0+ 暴雪引入 Secret Values 後，常常在戰鬥中報錯噴黃字或引發 UI 異常。<br><em><strong>Prone to combat taint</strong>: 12.0+ Secret Values frequently trigger Lua errors or "Action Blocked" combat taint errors.</em></td>
      <td>🛡️ <strong>暴雪 12.0+ 終極安全防護</strong>：獨家採用原生 C-Level <code>StatusBar:SetValue</code> 直通渲染技術，絕不觸發 Taint 污染。<br><em><strong>Blizzard 12.0+ Secret protection</strong>: Blizzard's native <code>StatusBar:SetValue</code> sinks with 100% immunity to Lua taint.</em></td>
    </tr>
    <tr>
      <td>🔄 <strong>設定繁瑣、需匯入字串</strong>：需手動到網站翻找 WA 字串或手寫 Lua 條件判斷。<br><em><strong>Tedious string imports</strong>: Requires hunting for external WeakAuras (WA) import strings or writing custom Lua snippets.</em></td>
      <td>🎯 <strong>直覺易用、秒加監控</strong>：滑鼠停在任何技能、光環或物品上按 <strong><code>Ctrl + Alt</code></strong> 一秒加入，無需查 ID。<br><em><strong>Intuitive one-second setup</strong>: Hover over any spell, aura, or item and press <strong><code>Ctrl + Alt</code></strong> to add immediately.</em></td>
    </tr>
    <tr>
      <td>🐢 <strong>速度顯示不準確</strong>：傳統插件無法偵測 10.0+ / 11.0+ / 12.0+ 飛龍騎術的真實衝刺速度。<br><em><strong>Inaccurate Skyriding speed</strong>: Legacy AddOns fail to read real 10.0+ / 11.0+ / 12.0+ Skyriding gliding speeds.</em></td>
      <td>🏃 <strong>業界唯一：四合一速度淬鍊</strong>：專屬對接 <code>C_PlayerInfo.GetGlidingInfo()</code>，完美支援 <strong>830%~1400%</strong> 動態極速！<br><em><strong>4-in-1 Movement &amp; Skyriding Speed</strong>: Dedicated <code>C_PlayerInfo.GetGlidingInfo()</code> integration supporting <strong>830%~1400%</strong> gliding speed!</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>✨ 十大獨立告警模組 (10 Independent Alert Modules)</h2>
<div class="spoiler">

<p>EAM 擁有 10 個完全解耦、獨立排版、自由拖曳的專業監控模組：<br><em>EAM features 10 completely decoupled, independently positioned, and freely draggable tracking &amp; alert modules:</em></p><br>
🔮 <strong>自身光環 (Player Buff / Debuff)</strong>：監控自身增益與減益，支援堆疊層數與高精度倒數。<br><em>Tracks player buffs and debuffs with stack counts, shield absorb amounts, high-precision timers, and out-of-combat (OOC) visibility controls.</em><br><br>
🎯 <strong>目標光環 (Target Buff / Debuff)</strong>：精確監控當前目標之光環、控制與 Debuff 狀態。<br><em>Precisely tracks target auras, crowd control (CC), and debuffs with anonymous probe support and safe OOC hiding.</em><br><br>
⚔️ <strong>跨職業光環 (Cross-Class / Target Cast)</strong>：監控敵方關鍵爆發或隊友重要增益。<br><em>Monitors critical enemy burst cooldowns and important friendly buffs with off-class spell confirmation prompts.</em><br><br>
⏳ <strong>技能冷卻 (Spell Cooldown)</strong>：精確監控技能冷卻與充能層數；支援圓形環狀進度條 (<code>Radial Mode</code>) 與框外線性條 (<code>TOP/BOTTOM/LEFT/RIGHT</code>)。<br><em>Tracks spell cooldowns (CDs) and charges with Radial Ring Mode, outer linear bars (<code>TOP/BOTTOM/LEFT/RIGHT</code>), and Zero-Alpha pre-anchoring.</em><br><br>
🎒 <strong>物品冷卻 (Item Cooldown)</strong>：飾品、主動使用裝備與消耗品冷卻監控。<br><em>Tracks trinkets, on-use gear slots (all 19 slots), and consumables with multi-tier cooldown fallbacks.</em><br><br>
🌋 <strong>地面效果 (Ground Effect)</strong>：監控玩家施放的無光環地面範圍技能（如死亡凋零、褻瀆、冰霜之球、反魔法立場），支援天賦法術族群智能對齊。<br><em>Monitors aura-less ground AoE effects (Death and Decay, Defile, Frozen Orb, Anti-Magic Zone (AMZ)) with automatic Base/Override talent family matching.</em><br><br>
⚡ <strong>玩家職業資源 (Player Resource)</strong>：支援全 13 職業、40 組專精、17 種資源獨立節點（正式服至暗之夜全職業現代專精資源；永恆服 60 級經典 9 職業純粹能量拓樸：法力、怒氣、能量與 5 星連擊點數；獵人寵物快樂度由屬性面板獨立追蹤）。<br><em>Covers all 13 classes, 40 specs, and 17 resources on Retail, plus Forever 1.60.1's classic Level-60 9-class resource topology (Mana, Rage, Energy, and 5 Combo Points (CP); Pet Happiness tracked in Player Stats).</em><br><br>
📊 <strong>角色屬性與吸收量 (Player Stats &amp; Absorbs)</strong>：全方位即時監控角色數值（正式服 18 種主副屬性、四合一速度、護甲值、總吸收盾量與治療吸收量；永恆服經典五大魔法抗性、11 大實機校準屬性公式與原生 Tooltip 知識引擎、法力屬性與精神 5 秒回魔規則 MP5/HP5 三態醒目提醒、全螢幕持續柔和暗角藍色泛光提醒、防禦技能 440 免暴、寵物快樂度與遠程彈藥等）。<br><em>Per-class character stat monitor tracking 18+ Retail stats, 4-in-1 movement &amp; Skyriding speeds, and absorb shields, plus Forever 1.60.1's 5 Magic Resistances, 11 calibrated classic formulas with native GameTooltips, Mana &amp; Spirit 5-Second Rule (5SR) three-state alerts with soft blue vignette glow, Defense cap (440 for raid boss crit immunity), Pet Happiness, and Ammo counter (Arrows/Bullets).</em><br><br>
🗡️ <strong>獨立武器臨時附魔 (Weapon Enchant)</strong>：獨立專屬設定視窗與 HUD（<code>/eam enchant</code>），支援主手 (16)、副手 (17) 與遠程 (18) 磨刀石、法力/巫術/暗影/冰霜之油、毒藥、薩滿全等級灌注與圖騰、聖騎士神聖儀式及魚餌；支援「框外附魔小圖示」防發光遮擋、並排武器介紹與附魔內容雙重 Tooltip、缺附魔/到期高亮警告與 30 秒節流音效。<br><em>Dedicated <code>WeaponEnchantService</code> and standalone panel (<code>/eam enchant</code>) tracking Main Hand (16), Off Hand (17), and Ranged (18) sharpening stones, oils, poisons, Shaman weapon imbues, Paladin Rites, and lures; includes outside-frame enchant badge (glow-safe), side-by-side Equipped Weapon &amp; Enchant Dual Tooltips, and throttled audio alerts.</em><br><br>
🗿 <strong>獨立圖騰狀態監控 (Totem)</strong>：獨立專屬設定面板與戰鬥安全 HUD（<code>/eam totem</code>），預先建立火 (1)／地 (2)／水 (3)／風 (4) 槽位框體解決戰鬥施放不顯示問題，支援 12.x DurationObject 與 Forever 字串圖示、作用中/到期高亮、倒數門檻、節流音效、原生 SetTotem Tooltip 與 15 秒一鍵模擬預覽。<br><em>Dedicated <code>TotemService</code> and combat-safe HUD (<code>/eam totem</code>) with pre-warmed Fire/Earth/Water/Air slot frames supporting Retail <code>DurationObject</code> and Forever <code>GetTotemInfo</code>, active/expiring glow, audio alerts, native <code>SetTotem</code> tooltips, and a 15-second test preview.</em><br><br>

</div>

<hr>

<h2>🎨 現代化視覺與極致操作體驗 (Modern Visuals &amp; Streamlined Experience)</h2>
<div class="spoiler">

📖 <strong>次世代全量法術庫與智慧預設 (Master Spell Catalog)</strong>：內建 5 語系先驗資料庫（收錄 4,463 個技能與 466 個光環），支援專精樹展開/收合、一鍵天賦技能智慧同步、目標模組清單自由指派（冷卻/光環/地面效果）與全法術 GameTooltip 懸停說明。<br><em>Built-in 5-language offline database (4,463 spells &amp; 466 auras) with collapsible spec trees, one-click Spellbook &amp; Talent auto-sync, flexible target module assignment, and full native GameTooltip previews.</em><br><br>
🏷️ <strong>多維戰術群組與標籤管理 (Group Management)</strong>：支援技能多對多標籤歸屬、內建 4 大系統戰術群組（爆發/減傷/控場/地面）與自訂群組、獨立二級管理側窗、戰鬥情境過濾與技能細節視窗下拉複選器。<br><em>Many-to-many spell tagging with 4 built-in tactical groups (Burst, Mitigation, CC/Interrupt, Ground AoE) plus custom groups, dockable Group Manager panel, combat filters, and multi-select condition dropdowns.</em><br><br>
🎵 <strong>LibSharedMedia-3.0 (SharedMedia) 素材生態全面整合</strong>：動態探測所有第三方 SharedMedia 音效、字型與材質包，支援自適應長清單滑鼠滾輪選單與字型全域 60fps 熱套用（免 /reload 即時生效）。<br><em>Dynamic runtime discovery of third-party SharedMedia sounds, fonts, and textures with mousewheel scrollable menus and zero-delay 60fps global font hot-swapping (no <code>/reload</code> needed).</em><br><br>
🐮 <strong>經典奶牛頭位置預覽 (Classic Polymorph: Cow Anchor Preview)</strong>：排版模式下以經典奶牛頭圖示 (<code>Spell_Nature_Polymorph_Cow</code>) 清楚標記 9 大告警框架定位。<br><em>Classic Polymorph: Cow icons (<code>Spell_Nature_Polymorph_Cow</code>) mark all core alert frame anchors clearly during layout positioning.</em><br><br>
🖼️ <strong>全模組自訂替代圖示 (Custom Icon Override)</strong>：所有模組均可輸入官方 FileID（例如 <code>132307</code>）或材質路徑，自訂取代預設圖示，並附即時動態預覽方塊與 Wago.tools 查詢指引。<br><em>Override any alert icon with an official numeric FileDataID (e.g. <code>132307</code>) or texture path, complete with a live preview thumbnail and Wago.tools lookup reference.</em><br><br>
💀 <strong>死亡騎士符文儀表板 (Death Knight Runes Dashboard)</strong>：依專精動態切換專屬圖示，內建 6 格微型充能冷卻條（0%..100% 平滑動畫）與 <code>/eam rune</code> 槽位診斷視窗。<br><em>Dynamic spec-specific Death Knight (DK) rune textures with 6 micro recharge bars (0%..100% smooth fill) and a <code>/eam rune</code> diagnostic panel.</em><br><br>
⚡ <strong>60fps 全方位即時熱預覽 (Live Real-time Config Preview)</strong>：調整尺寸、間距、透明度、轉圈動畫、文字大小等，畫面上即時動態響應，非戰鬥不需 <code>/reload</code>。<br><em>Changes to size, spacing, opacity, swipes, and typography reflect instantly at 60fps out of combat without reloading the UI.</em><br><br>
💬 <strong>全介面控制項懸停提示 (Hover Tooltips)</strong>：所有按鈕、核取方塊、滑桿、編輯框與選單均附帶直觀指引，使用門檻為零。<br><em>Every button, checkbox, slider, input box, and dropdown menu includes clear hover tooltips for zero-friction configuration.</em><br><br>
🎨 <strong>11 套精美主題風格 (11 Built-in Visual Themes)</strong>：EAM 原版經典（石板金框深紅按鈕）、FF7 戰鬥視窗（皇家藍漸層白框）、Windows XP（Luna 藍）、Windows 7（Aero 玻璃）、Windows 10、Windows 3.1（3D 凸面按鈕）、Borland C++ IDE、DOS CRT（P1 磷光綠）、倚天中文、Red Alert（紅色警戒裝甲）、macOS Aqua（果凍膠囊藍）等自由切換，全面支援 Modern WoW 垂直漸層與所有子視窗無縫連動。<br><em>11 selectable UI themes (Classic EAM, FF7 Battle Window, Windows XP/7/10/3.1, Borland C++ IDE, DOS CRT, ETen, Red Alert, macOS Aqua) synchronized across all windows with vertical gradients.</em><br><br>
📈 <strong>暴雪原生 CurveObject / ColorCurveObject 曲線架構全面接入 (Native C-Level Curve Architecture)</strong>：<br><br>
&bull;&nbsp;<strong>能量/資源條動態色彩曲線染色</strong>：消耗型與累積型資源自動以三色階動態染色（警戒深紅 ➜ 預警金黃 ➜ 專職代表色），完美相容 12.0+ <code>UnitPowerPercent</code> 原生硬體級渲染。<br><em>Three-stage dynamic color curves for resource bars (Critical Red &rarr; Warning Gold &rarr; Class Color), natively powered by 12.0+ <code>UnitPowerPercent</code>.</em><br><br>
&bull;&nbsp;<strong>階梯閥門曲線 (Step Gate Curve)</strong>：透過二元階梯函數安全穿透受保護秘密值，實現精確斬殺與警戒，零報錯零 Taint。<br><em>Binary step-gate curves safely evaluate protected secret values for Execute-range &amp; alert thresholds with zero Lua taint.</em><br><br>
&bull;&nbsp;<strong>SecondsFormatter 自適應精度曲線</strong>：時間倒數文字依剩餘秒數平滑切換精度（長時間整數，關鍵 &lt;= 5 秒小數點），零 GC 負擔。<br><em>Adaptive countdown precision switching seamlessly between integers and decimals (&lt;= 5s) with zero GC overhead.</em><br><br>
&bull;&nbsp;<strong>非線性冷卻進度曲線</strong>：支援線性均勻 (Linear)、三次加速衝刺 (Cubic) 與餘弦平滑 (Cosine)，營造大招即將就緒的戰鬥衝刺張力。<br><em>Supports Linear, Cubic, and Cosine cooldown progression curves to emphasize imminent cooldown readiness.</em><br><br>
&bull;&nbsp;<strong>全螢幕瀕死動態呼吸警示</strong>：血量危急時全螢幕邊緣動態呼吸脈動，血量越低紅框越濃烈，脫戰自動平滑隱藏。<br><em>Dynamic low-HP fullscreen edge pulse whose intensity scales inversely with remaining health and fades smoothly out of combat.</em><br><br>
🚨 <strong>進入戰鬥紅框閃爍 (In-Combat Red Edge Flash)</strong>：提供全螢幕戰鬥進入警示動畫與即時測試按鈕。<br><em>Fullscreen crimson edge flash animation on combat entry with an instant preview test button.</em><br><br>
📦 <strong>Profile 設定檔跨角色分享 (Cross-Character Profile Sharing)</strong>：支援 8 大分類自選項目匯出／匯入（EAMAP1 / EAMAP2 Deflate 壓縮編碼），附防禦性白名單校驗。<br><em>Export and import profiles selectively across 8 categories (EAMAP1 Base64 &amp; EAMAP2 Deflate compression) with strict schema whitelist validation.</em><br><br>
🌐 <strong>完整多國語系支援 (5-Locale Support)</strong>：繁體中文 (zhTW - 嚴格對齊台灣官方術語：致命、加速、臨機應變)、簡體中文 (zhCN)、英文 (enUS)、韓文 (koKR)、俄文 (ruRU)。<br><em>Full localization across <code>zhTW</code>, <code>zhCN</code>, <code>enUS</code>, <code>koKR</code>, and <code>ruRU</code>.</em><br><br>

</div>

<hr>

<h2>📸 介面圖文導覽與功能展示 (Feature &amp; UI Showcase)</h2>
<div class="spoiler">

<h3>1. 主設定與系統選單 (Main Options &amp; System Preferences)</h3>

<table>
  <thead>
    <tr>
      <th align="center">主設定面板 (Main Options)</th>
      <th align="center">功能模組開關 (Module Options)</th>
      <th align="center">關於插件資訊 (About Panel)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_04ac0707-5adb-4e9f-a51c-876fb3e1bc84.jpg" width="100%" alt="EAM 主設定面板 / Main Options Panel"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_e2998c73-1a7b-4cee-ada8-5a98d40888ac.jpg" width="100%" alt="功能模組開關 / Module Toggles"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_2b46c72f-8515-493e-a3a2-5d5271fd2b90.jpg" width="100%" alt="關於插件資訊 / About Panel"></td>
    </tr>
    <tr>
      <td>整合主題/音效/語系選單、光環後端切換與全域開關<br><em>Integrated theme/sound/locale menus, aura backend switcher, and global toggles.</em></td>
      <td>8 大功能模組獨立事件監聽與資源開關<br><em>Independent module event toggles across all alert subsystems.</em></td>
      <td>插件版本、作者資訊、API 基準與專案連結<br><em>Version metadata, author credits, API baseline, and project links.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">11 套主題樣式 (Theme Dropdown)</th>
      <th align="center">12 種經典音效 (Sound Dropdown)</th>
      <th align="center">6 大多國語系 (Locale Dropdown)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_8fb2f296-64fd-4fdd-9881-876e63a748d9.jpg" width="100%" alt="主題樣式下拉選單 / Theme Dropdown"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_4961ea26-688a-4c99-bc3c-404101ab6fe9.jpg" width="100%" alt="提示音效下拉選單 / Sound Dropdown"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/description/826042/description_1a8c7c49-0ce4-4c0d-ae21-1aa64dc7f25b.jpg" width="100%" alt="多國語系下拉選單 / Locale Dropdown"></td>
    </tr>
    <tr>
      <td>內建魔獸經典、FF7、WinXP、Borland 等 11 套風格<br><em>Built-in Warcraft Classic, FF7, WinXP, Borland, and 11 total visual themes.</em></td>
      <td>內建 ShayBell、Netherwind、PolyMorphCow 等音效<br><em>Built-in ShayBell, Netherwind, PolyMorphCow, and SharedMedia sounds.</em></td>
      <td>自動偵測、繁體中文 (台灣官方術語)、簡中、英文、韓文、俄文<br><em>Auto-detect plus zhTW, zhCN, enUS, koKR, and ruRU translations.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>2. 法術清單、細部條件與階層吸附 (Alert Lists, Conditions &amp; Docking)</h3>

<table>
  <thead>
    <tr>
      <th align="center">自身光環與奶牛頭預覽 (Self Aura &amp; Anchor Preview)</th>
      <th align="center">技能冷卻與行為覆寫 (Spell Cooldown Overrides)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/207/07_eaeoacae-aec-e-aeae-a_selfauraconditions-jpg.jpg" width="100%" alt="自身光環清單與細部條件設定 / Self Aura Conditions"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/208/08_aee12aacaeeecoea-e-a_spellcooldownoptions-jpg.jpg" width="100%" alt="技能冷卻監控與行為覆寫設定 / Spell Cooldown Overrides"></td>
    </tr>
    <tr>
      <td>自身法術清單、奶牛頭排版預覽、層數/高亮/紅字限制、12.1 光環事件音效與自訂圖示<br><em>Self-aura list, Polymorph: Cow anchor preview, stack/glow/threshold rules, 12.1 aura sounds, and custom icons.</em></td>
      <td>技能冷卻清單、完成後移除/非戰鬥顯示/可用時高亮三態覆寫與自訂替代圖示<br><em>Cooldown list, tri-state visibility/glow/removal overrides, and custom replacement icons.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">物品冷卻設定 (Item Cooldown)</th>
      <th align="center">三級階層吸附與地面效果 (Ground Effect Docking)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/209/09_c-c-aaacaee-a_itemcooldownoptions-jpg.jpg" width="100%" alt="物品冷卻監控設定 / Item Cooldown Options"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/210/10_aeaeaecaeea-c-eaa-e_groundeffectdocking-jpg.jpg" width="100%" alt="地面效果監控與三級階層吸附 / Ground Effect Docking"></td>
    </tr>
    <tr>
      <td>裝備與飾品冷卻清單、層數閾值、優先級與自訂圖示<br><em>Trinket, gear slot &amp; item CD list, stack thresholds, priorities, and custom icons.</em></td>
      <td>主選單 &rarr; 清單 &rarr; 細部條件無縫平滑貼合 (APPEND Docking) 與動態 Tooltip 擷取<br><em>Seamless 3-tier side-panel docking (Main &rarr; List &rarr; Conditions) with dynamic tooltip duration scraping.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>3. 職業資源、角色屬性與排版設定 (Resources, Stats &amp; Layout)</h3>

<table>
  <thead>
    <tr>
      <th align="center">玩家職業資源設定 (Player Resource Panel)</th>
      <th align="center">角色屬性與吸收量監控 (Player Stats &amp; Absorbs)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/211/11_c-c-aeaee3aeoe-aeae_playerresourcepanel-jpg.jpg" width="100%" alt="玩家職業資源設定面板 / Player Resource Panel"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/212/12_ee2aaeea-aeecaeeae_playerstatspanel-jpg.jpg" width="100%" alt="角色屬性與吸收量監控面板 / Player Stats Panel"></td>
    </tr>
    <tr>
      <td>符文/符能與各專精能量條、顯示模式、錨點定位、16 項細部滑桿與 Secret 原生保護<br><em>DK Runes &amp; class power bars, display modes, anchors, 16 sliders, and Secret-safe native sinks.</em></td>
      <td>18 項核心屬性取值、跑速/泳速/飛速/飛龍速度、圖示/進度條開關與警戒值設定<br><em>18+ character stats (Crit, Haste, Mastery, Vers, etc.), 4-in-1 movement &amp; Skyriding speeds, icon/bar toggles, and warning thresholds.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">告警框架排版與懸停提示 (Layout &amp; Tooltips)</th>
      <th align="center">職業 Profile 分享與匯入匯出 (Profile Codec)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/213/13_aeaeaea12c12aeceae-aaeco_layoutpositionoptions.jpg" width="100%" alt="告警框架位置排版與懸停提示 / Layout Options"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/1891/214/14_eaeprofileaaoea-aa-aoeae_profilecodecpanel-jpg.jpg" width="100%" alt="職業Profile分享與匯入匯出面板 / Profile Codec Panel"></td>
    </tr>
    <tr>
      <td>尺寸/間距/字型/透明度滑桿、7 大框架成長方向、充能列設定與控制項懸停 Tooltip 指引<br><em>Size/spacing/font/alpha sliders, multi-frame grow directions, charge bars, and UI hover tooltips.</em></td>
      <td>8 大自選項勾選、快捷按鈕與 EAMAP1 / EAMAP2 字串匯出/預覽/合併套用/取代套用<br><em>8 selectable categories, quick buttons, and EAMAP1/EAMAP2 export/preview/merge/replace.</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>⌨️ 命令列與斜線指令 (Command Line Reference)</h2>
<div class="spoiler">

<p>EAM 提供豐富完整的斜線命令，主入口為 <code>/eam</code> 或 <code>/eventalertmod</code>（不分大小寫）：<br><em>EAM provides full slash command support via <code>/eam</code> or <code>/eventalertmod</code> (case-insensitive):</em></p>

<table>
  <thead>
    <tr>
      <th align="left">指令 (Command)</th>
      <th align="left">縮寫 / 別名 (Alias)</th>
      <th align="left">說明 (Description)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>/eam</code> 或 <code>/eam opt</code></td>
      <td><code>/eam option</code>, <code>/eam options</code></td>
      <td>開啟 EAM 主設定選單<br><em>Open the main EAM configuration panel.</em></td>
    </tr>
    <tr>
      <td><code>/eam preview</code></td>
      <td>無 / None</td>
      <td>開啟獨立即時效果預覽小視窗（免進戰鬥測試變色、光效、扇形倒數與屬性）<br><em>Open the standalone live preview window to test colors, glows, swipes, and stats out of combat (OOC).</em></td>
    </tr>
    <tr>
      <td><code>/eam reset</code></td>
      <td><code>/eam resetpos</code>, <code>/eam center</code></td>
      <td><strong>將 EAM 主視窗重置回螢幕正中央</strong>（解決視窗被拖出畫面找不到的問題）<br><em><strong>Reset the main EAM window back to screen center</strong> if dragged off-screen.</em></td>
    </tr>
    <tr>
      <td><code>/eam list</code></td>
      <td>無 / None</td>
      <td>顯示目前職業已啟用的監控清單（自身、目標、冷卻、物品、地面效果）<br><em>Print active monitored lists (Self, Target, Cooldown, Item, Ground) for the current class.</em></td>
    </tr>
    <tr>
      <td><code>/eam add &lt;spellID&gt;</code></td>
      <td><code>/eam add player &lt;spellID&gt;</code></td>
      <td>新增指定法術 ID 至「自身光環」監控清單<br><em>Add the specified Spell ID to the Player Buff/Debuff list.</em></td>
    </tr>
    <tr>
      <td><code>/eam add target [spellID]</code></td>
      <td>無 / None</td>
      <td>新增「目標光環」監控；若不輸入 ID 則開啟手動輸入與候選視窗<br><em>Add a Target Aura alert, or open the manual ID &amp; candidate dialog when omitted.</em></td>
    </tr>
    <tr>
      <td><code>/eam add cd &lt;spellID&gt;</code></td>
      <td><code>/eam add cooldown &lt;spellID&gt;</code></td>
      <td>新增指定法術 ID 至「技能冷卻」監控清單<br><em>Add the specified Spell ID to the Spell Cooldown list.</em></td>
    </tr>
    <tr>
      <td><code>/eam add item &lt;itemID&gt;</code></td>
      <td><code>/eam add itemcooldown &lt;itemID&gt;</code></td>
      <td>新增指定物品 ID 至「物品冷卻」監控清單<br><em>Add the specified Item ID to the Item Cooldown list.</em></td>
    </tr>
    <tr>
      <td><code>/eam remove &lt;spellID&gt;</code></td>
      <td><code>/eam remove &lt;player|target|cd|item&gt; &lt;ID&gt;</code></td>
      <td>從指定監控類別中移除指定法術或物品 ID<br><em>Remove the specified Spell or Item ID from the target alert category.</em></td>
    </tr>
    <tr>
      <td><code>/eam lookup &lt;name&gt;</code></td>
      <td><code>/eam l &lt;name&gt;</code></td>
      <td>依關鍵字模糊查詢目前職業可用法術候選與 Spell ID<br><em>Fuzzy-search your class spells &amp; Spell IDs by keyword.</em></td>
    </tr>
    <tr>
      <td><code>/eam lookupfull &lt;name&gt;</code></td>
      <td><code>/eam lf &lt;name&gt;</code></td>
      <td>依完整名稱精確查詢目前職業可用法術候選與 Spell ID<br><em>Exact-match search for your class spells &amp; Spell IDs by full name.</em></td>
    </tr>
    <tr>
      <td><code>/eam showcast</code></td>
      <td><code>/eam showc</code></td>
      <td>開始或停止記錄本次登入成功施放的法術（方便查詢自己剛放的技能 ID）<br><em>Toggle cast logger (prints Spell IDs of abilities you cast for quick lookup).</em></td>
    </tr>
    <tr>
      <td><code>/eam profile</code></td>
      <td><code>/eam profile export</code>, <code>/eam profile import</code></td>
      <td>開啟 Profile 設定檔匯出／匯入與字串分享面板<br><em>Open the Profile Codec import/export and string sharing panel.</em></td>
    </tr>
    <tr>
      <td><code>/eam enchant</code></td>
      <td><code>/eam weapon</code>, <code>/eam we</code></td>
      <td>開啟武器臨時附魔設定視窗（加 <code>move</code> 切換移動模式）<br><em>Open the Temporary Weapon Enchant panel (append <code>move</code> to toggle anchor drag mode).</em></td>
    </tr>
    <tr>
      <td><code>/eam totem</code></td>
      <td><code>/eam totems [move/test]</code></td>
      <td>開啟圖騰狀態監控設定面板（支援 <code>move</code> 拖曳與 <code>test</code> 15 秒模擬預覽）<br><em>Open the Totem Tracker panel (supports <code>move</code> drag mode and <code>test</code> 15s preview).</em></td>
    </tr>
    <tr>
      <td><code>/eam rune</code></td>
      <td><code>/eam runes</code>, <code>/eam probe rune</code></td>
      <td>開啟死亡騎士 6 格符文槽位即時狀態、充能秒數與診斷 JSON 視窗<br><em>Open Death Knight 6-slot rune diagnostics, charge timers, and JSON report viewer.</em></td>
    </tr>
    <tr>
      <td><code>/eam unitpower background &lt;KEY&gt;</code></td>
      <td>無 / None</td>
      <td>標記指定背景資源缺少事件，啟動 0.5s demand-driven 共用取樣器<br><em>Enable 0.5s demand-driven polling for a background class resource (e.g., off-form Druid Energy/Mana).</em></td>
    </tr>
    <tr>
      <td><code>/eam doctor</code></td>
      <td><code>/eam validate</code></td>
      <td>執行客戶端 API 邊界與運行環境診斷報告<br><em>Run client compatibility &amp; runtime diagnostics.</em></td>
    </tr>
    <tr>
      <td><code>/eam test [suite]</code></td>
      <td><code>/eam test live</code></td>
      <td>開啟遊戲內流程測試面板，或執行指定測試套件 (<code>quick/core/boundary/aura121/all/live</code>)<br><em>Open the in-game self-test panel or run a diagnostic suite (<code>quick/core/boundary/aura121/all/live</code>).</em></td>
    </tr>
    <tr>
      <td><code>/eam debug</code></td>
      <td><code>/eam export</code></td>
      <td>開啟系統狀態與精簡 debug 報告輸出視窗<br><em>Open the System Diagnostics &amp; compact report export window.</em></td>
    </tr>
    <tr>
      <td><code>/eam debug ground &lt;spellID&gt;</code></td>
      <td>無 / None</td>
      <td>測試並除錯特定地面技能之 Tooltip 持續時間解析<br><em>Inspect and debug tooltip duration parsing for a ground effect spell ID.</em></td>
    </tr>
    <tr>
      <td><code>/eam show</code> / <code>/eam showtarget</code></td>
      <td><code>/eam shows</code>, <code>/eam showt</code></td>
      <td>顯示 Retail 12.1 安全加入光環之操作指引（滑鼠懸停按 Ctrl+Alt）<br><em>Show Retail 12.1+ safe aura quick-add guide (hover + Ctrl+Alt).</em></td>
    </tr>
    <tr>
      <td><code>/eam help</code></td>
      <td><code>/eam ?</code></td>
      <td>列出所有可用斜線命令說明<br><em>List all available slash commands and usage notes.</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>🖱️ 快速操作指引：滑鼠懸停加入監控 (Quick Add: Hover + Ctrl+Alt)</h2>
<div class="spoiler">

<p>在遊戲中，您可以完全不需手動查詢法術 ID：<br><em>No manual spell ID lookups required while playing:</em></p><br>
&bull;&nbsp;將滑鼠懸停於自身頭像、目標頭像的光環圖示，或快捷列上的技能/巨集/物品上。<br><em>Hover your cursor over any buff/debuff icon on Player/Target Unit Frames, or any spell, macro, or item on your Action Bars.</em><br><br>
&bull;&nbsp;同時按下鍵盤上的 <strong><code>Ctrl + Alt</code></strong> 組合鍵。<br><em>Hold <strong><code>Ctrl + Alt</code></strong> on your keyboard.</em><br><br>
&bull;&nbsp;畫面即刻彈出 EAM 專屬加入視窗，一鍵將其指派至自身光環、目標光環、技能冷卻、地面效果或物品冷卻監控清單中！<br><em>The EAM quick-add popup appears immediately so you can assign it to Player Auras, Target Auras, Spell Cooldowns, Ground Effects, or Item Cooldowns in one click!</em><br><br>

</div>

<hr>

<h2>📦 安裝說明 (Installation)</h2>
<div class="spoiler">

&bull;&nbsp;前往 <a href="https://github.com/ziyuefan/EventAlertModRemake/releases">GitHub Releases</a> 或 CurseForge 下載最新版本之 <code>EventAlertMod_MN_*.zip</code>。<br><em>Download the latest <code>EventAlertMod_MN_*.zip</code> package from CurseForge or <a href="https://github.com/ziyuefan/EventAlertModRemake/releases">GitHub Releases</a>.</em><br><br>
解壓縮後將 <code>EventAlertMod</code> 資料夾放置於魔獸世界安裝目錄：<br><em>Extract the archive and place the <code>EventAlertMod</code> folder inside your WoW AddOns directory:</em><br><br>
&bull;&nbsp;正式服路徑：<code>World of Warcraft\_retail_\Interface\AddOns\EventAlertMod</code><br><em>Retail client path: <code>World of Warcraft\_retail_\Interface\AddOns\EventAlertMod</code></em><br><br>
&bull;&nbsp;永恆 / 無限服路徑：<code>World of Warcraft\_forever_\Interface\AddOns\EventAlertMod</code>（繁中客戶端為「永恆」、簡中客戶端為「無限」）<br><em>Forever client path (1.60.1, zhTW: 永恆 / zhCN: 無限): <code>World of Warcraft\_forever_\Interface\AddOns\EventAlertMod</code></em><br><br>
&bull;&nbsp;啟動遊戲，在角色選擇畫面確認「插件」清單中已勾選啟用 <code>EventAlertMod</code>。<br><em>Launch the game and verify <code>EventAlertMod</code> is enabled in the AddOns list on the Character Select screen.</em><br><br>

</div>

<hr>

<h2>📜 版本更新歷史 (Changelog History)</h2>

<p>📖 <strong>完整逐版更新紀錄 / Full Unabridged Changelog</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/changelog.html">GitHub Pages Changelog</a> ｜ <a href="https://github.com/ziyuefan/EventAlertModRemake/blob/main/changelog.txt">GitHub changelog.txt</a></p>

<h3>🌟 Retail 12.1.7 &amp; Forever 1.60.1 Alpha 9 系列 (最新架構重構 / Latest Architecture Overhaul)</h3>

<h4>🌟 [Retail 12.1.7 &amp; Forever 1.60.1 Alpha 9.1] - 2026.12.25</h4>
<div class="spoiler">

<strong>正式服 12.1.7 (Interface 120107) 相容更新 (Retail 12.1.7 Compatibility Support)</strong>：<br><br>
&bull;&nbsp;<strong>正式服 12.1.7 完整支援</strong>：新增 TOC Interface <code>120107</code> 支援並完整保留 Forever 1.60.1 (<code>16001</code>) 雙引擎功能；強化共用武器附魔原生採樣之安全數值守衛，即時狀態面板改為動態讀取實際遊戲版本。<br><em>Added Retail 12.1.7 (<code>120107</code>) TOC compatibility while preserving Forever 1.60.1 (<code>16001</code>) dual-engine support; hardened shared weapon enchant icon sampling against zero/protected values and added live patch detection in Runtime Status.</em><br><br>

<strong>自身減益預渲染原生群組與單筆光環極性切換 (Pre-Rendered Self Debuff Group &amp; Per-Alert Polarity)</strong>：<br><br>
&bull;&nbsp;<strong>自身減益預渲染群組 (<code>EAM_GROUP_PLAYER_DEBUFF_AUTO</code>)</strong>：因應暴雪正式服 12.1+ 與永恆 1.60.1 原生安全政策禁止對玩家自身減益點名過濾，EAM 於脫戰預先建立 8~10 顆原生減益槽位由引擎於戰鬥／副本／首領戰中零污染自動填入；提供 5 種模式切換（全部減益 [預設]／魔法詛咒疾病中毒／僅自身可驅散／僅首領重要／關閉）與獨立換行顯示。<br><em>Pre-renders 8-10 native debuff slots out of combat so Blizzard automatically populates combat/raid/boss player debuffs with zero taint, complete with a 5-mode filter toggle and optional new-line layout below Self Buffs.</em><br><br>
&bull;&nbsp;<strong>單筆光環極性切換與防劫持守衛</strong>：條件視窗新增「光環極性」(預設／增益 <code>HELPFUL</code>／減益 <code>HARMFUL</code>) 切換與 <code>/eam add &lt;unit&gt; &lt;spellID&gt; [buff|debuff]</code>，並同步支援 Profile 設定檔匯出入。<br><em>Added per-alert Aura Polarity cycling (<code>Default / Buff / Debuff</code>), <code>/eam add</code> polarity syntax, Fixed-Slot hijack protection, and ProfileCodec sharing.</em><br><br>

<strong>光環與冷卻獨立倒數陰影、掃描指針開關與調色盤 (Independent Swipe Toggles, Sweep Edge &amp; Color Picker)</strong>：<br><br>
&bull;&nbsp;<strong>獨立倒數陰影開關</strong>：於「冷卻與充能 (Tab 4)」拆分為「顯示光環倒數陰影」與「顯示冷卻倒數陰影」，關閉時同步抑制扇形陰影、掃描指針與冷卻完成閃光。<br><em>Split cooldown swipe visibility on Tab 4 into separate Aura Swipe and Cooldown Swipe toggles, cleanly suppressing swipe shading, cooldown edge (sweep line), and completion bling when disabled.</em><br><br>
&bull;&nbsp;<strong>倒數掃描指針與調色盤</strong>：新增「顯示倒數掃描指針」（預設關閉）與「指針顏色」調色盤（預設經典金色，設為純白可還原暴雪原始亮光），支援陰影透明度 0% 純指針模式，全面同步原生光環、通用渲染器、圖騰模組、即時預覽與設定檔分享。<br><em>Added "Show Cooldown Edge" (disabled by default) and an Edge Color picker (default gold, pure white for Blizzard's default glow) supporting 0% swipe opacity edge-only sweep rendering across all renderers, Totem HUD, Preview Panel, and Profile sharing.</em><br><br>

<strong>目標光環施法者名稱開關 (Target Aura Caster Name Toggle: <code>showCasterName</code>)</strong>：<br><br>
&bull;&nbsp;<strong>預設關閉施法者名字顯示</strong>：於「字型與文字 (Tab 3)」新增「顯示目標光環施法者名稱」（預設關閉），消除目標 DEBUFF 圖示上方自動顯示玩家名字的干擾，開啟時即時觸發原生光環容器安全重建。<br><em>Added "Show Target Aura Caster Name" checkbox (disabled by default) on Tab 3 to keep target debuffs clutter-free unless enabled, triggering a safe Native Aura rebuild when toggled.</em><br><br>

<strong>設定面板與永恆 1.60.1 團本 DEBUFF 等級修復 (Options Compiler Limit Fix &amp; Forever Raid Debuff Ranks)</strong>：<br><br>
&bull;&nbsp;<strong>主設定面板載入錯誤修復</strong>：修正設定面板超過 Lua 5.1 200 區域變數上限導致無法載入的問題。<br><em>Isolated 8 sections inside <code>Options.lua</code> into explicit block scopes to eliminate the Lua 5.1 200-local-variable load error.</em><br><br>
&bull;&nbsp;<strong>永恆 1.60.1 團本跨職業 DEBUFF 等級家族補齊</strong>：修正術士魯莽詛咒誤混入虛弱詛咒 ID 的問題並拆分完整等級，同步補齊語言詛咒、生命虹吸、挫志咆哮、智慧／光明／十字軍審判、毒蠍釘刺與盜賊破甲全等級家族。<br><em>Fixed Warlock Curse of Recklessness mixing Curse of Weakness IDs and expanded full rank families for Curse of Tongues, Siphon Life, Demoralizing Roar, Judgements, Scorpid Sting, and Expose Armor on Forever 1.60.1.</em><br><br>
&bull;&nbsp;<strong>永恆 1.60.1 獵人／遠程角色屬性與箭袋加速校準</strong>：新增「遠程攻擊強度」與「遠程攻速（含傷害／DPS／弓槍弩熟練度 Tooltip）」，修復獵人箭袋雙回傳遠程加速遺失與三系最大致命一擊計算，並補齊加速／致命／攻強／敏捷 Tooltip 明細。<br><em>Added Forever-exclusive Ranged Attack Power and Ranged Speed (with live damage, DPS, and ranged weapon skill tooltips), fixed dual-return quiver haste summation and 3-school max Crit/Haste calculation, and added ranged-only Hunter haste tooltip details.</em><br><br>
&bull;&nbsp;<strong>5 語系完整同步</strong>：繁中、簡中、英文、韓文、俄文同步新增 27 組設定、屬性與提示詞條。<br><em>Synchronized 27 new option and stat labels and tooltips across <code>zhTW</code>, <code>zhCN</code>, <code>enUS</code>, <code>koKR</code>, and <code>ruRU</code>.</em><br><br>

</div>

<h4>🌟 [Retail 12.1.5 &amp; Forever 1.60.1 Alpha 9.0] - 2026.11.16</h4>
<div class="spoiler">

<strong>獨立圖騰狀態監控模組與專屬設定面板 (Independent Totem Monitor: <code>TotemService</code> &amp; <code>TotemPanel</code>)</strong>：<br><br>
&bull;&nbsp;<strong>戰鬥安全預建框與實機顯示修復</strong>：全面升級為獨立模組 <code>TotemService</code>（<code>EAM_TotemFrame</code>），預先建立 1~4 號圖騰框體並與通用 Renderer 解耦，徹底修復戰鬥中施放圖騰因 <code>combatDeferred</code> 或過嚴 Secret 檢查而不顯示的問題。<br><em>Decoupled totem tracking into <code>TotemService</code> with pre-warmed combat-safe slot frames (<code>Slot 1..4</code>), fixing totems dropped in combat failing to appear due to deferred allocation or strict secret guards.</em><br><br>
&bull;&nbsp;<strong>獨立主題連動設定面板</strong>：主選單新增 <code>★ 圖騰狀態監控設定</code> 與 <code>/eam totem</code> 指令，提供火／地／水／風四槽位開關、名稱／倒數／轉圈顯示、作用中與到期發光高亮、警戒門檻 (2~30s)、30 秒節流音效、自由 X/Y 座標調整、獨立拖曳與 15 秒一鍵模擬預覽。<br><em>Added a theme-synced Totem settings panel (<code>/eam totem</code>) with Fire/Earth/Water/Air toggles, active/expiring glow, threshold slider (2-30s), 30s audio throttle, draggable anchor mode, and a 15s test preview.</em><br><br>

<strong>獨立武器臨時附魔模組、專屬設定面板與雙重 Tooltip (Independent Weapon Enchant &amp; Dual Tooltips)</strong>：<br><br>
&bull;&nbsp;<strong>雙軌原生 API 與高精度倒數</strong>：優先採樣 <code>C_PaperDollInfo.GetTemporaryEnchantmentInfo(slot)</code> 與永恆服 <code>C_Item.GetWeaponEnchantInfo(slot - 16)</code>（保留 <code>GetWeaponEnchantInfo()</code> 備援），完整追蹤主手 (Slot 16)、副手 (Slot 17) 與遠程 (Slot 18) 臨時附魔；倒數跳秒與狀態採樣分離降低資源消耗。<br><em>Added <code>WeaponEnchantService</code> prioritizing native temporary enchant APIs with legacy fallback to track Main Hand (16), Off Hand (17), and Ranged (18) enchants with lightweight tick countdown separation.</em><br><br>
&bull;&nbsp;<strong>獨立設定面板與主題同步</strong>：新增主選單獨立入口與 <code>/eam enchant</code> 指令，提供各槽位開關、作用中/到期/缺附魔發光控制、30 秒節流音效、到期警戒閾值與自由座標 (X/Y/方向/大小/間距) 微調，並完整套用全 11 套主題配色。<br><em>Added standalone <code>/eam enchant</code> panel synced with all 11 UI themes, supporting per-slot toggles, missing/expiring/active glow, audio alerts, and custom coordinates.</em><br><br>
&bull;&nbsp;<strong>角落小圖示【置於框外】防遮擋模式</strong>：主圖示維持顯示裝備武器，角落疊加附魔專屬圖示（四角位置與 30%~65% 比例），並可勾選置於框外與提高層級，徹底避免被發光特效 (Glow) 擋住。<br><em>Added an outer-frame corner enchant badge (<code>badgeOutside</code>, 30%-65% scale) elevated above glow overlays so weapon icons stay clearly visible.</em><br><br>
&bull;&nbsp;<strong>並排武器介紹＋附魔內容雙重 Tooltip</strong>：滑鼠懸停於武器主框或框外附魔小圖示時，左側顯示已裝備武器介紹，右側並排顯示該附魔之完整法術效果說明與即時剩餘時間/次數。<br><em>Hovering the weapon icon or enchant badge shows side-by-side Dual Tooltips: equipped weapon details on the left and enchant spell effects/duration on the right.</em><br><br>

<strong>永恆服 11 大角色屬性機制校準與原生 Tooltip 知識引擎 (Forever 1.60.1 11-Stat Knowledge Engine)</strong>：<br><br>
&bull;&nbsp;<strong>精確換算公式</strong>：依據實機面板數據校準 11 大屬性公式（力量 1 Str = 2 AP，格擋值 = Str / 20；耐力 1 Sta = 10 HP；敏捷 1 Agi = 2 護甲、暴擊與閃躲；智力提升法力暴擊與武器熟練度提升機率；精神 HP5/MP5 與坐下/躺下回血加成 33%；AP 每 14 AP 增加 1 DPS；暴擊近戰 200%、法術治療 150%、週期性 DoT/HoT 可致命；防禦技能 440 點副本首領免暴、高 3 級生物 150% 碾壓傷害；閃躲正側面規則、招架提速、護甲 75.00% 免傷上限）。<br><em>Calibrated all 11 Forever attributes against live formulas (<code>14 AP = 1 DPS</code>, <code>440</code> Defense boss crit immunity &amp; 150% Crushing Blows on +3 lvl mobs, <code>75.00%</code> Armor cap, +33% sitting/lying-down HP regen, frontal-only player Dodge, Parry Haste).</em><br><br>
&bull;&nbsp;<strong>原生 GameTooltip 浮動提示與屬性擴充</strong>：新增 <code>attackPower</code>、<code>dodge</code>、<code>parry</code>、<code>block</code>，於 HUD 與設定面板實裝詳細提示。<br><em>Added <code>attackPower</code>, <code>dodge</code>, <code>parry</code>, and <code>block</code> stats plus detailed native GameTooltip explanations on HUD frames and panel rows.</em><br><br>

<strong>法力屬性、5 秒精神回魔 (5SR) 三態提醒與全螢幕持續藍色泛光 (Mana &amp; Spirit 5SR Alerts)</strong>：<br><br>
&bull;&nbsp;<strong>StatusBar 雙色反差與文字/圖示提醒</strong>：於人物屬性監控擴展法力 (Mana) 屬性，5SR 全速回魔作用中切換為冰晶藍色並放大文字 1.32x 與觸發圖示光環，5 秒懲罰期間切換為暗琥珀色並以 <code>%.1fs</code> 倒數。<br><em>Added <code>mana</code> monitoring integrated with the Spirit 5SR state machine (ice-blue active regen vs. dark-amber 5-Second Rule (5SR) lockout countdown, icon glow, and 1.32x text boost).</em><br><br>
&bull;&nbsp;<strong>全螢幕柔和暗角藍色泛光</strong>：於施法耗魔瞬間平滑淡出、脫離 5 秒懲罰瞬間淡入藍色邊緣暗角泛光，輔助控制回魔節奏。<br><em>Added continuous fullscreen soft blue vignette glow that fades out on mana cast and fades back in once full Spirit regeneration resumes.</em><br><br>

<strong>光環脫戰自動隱藏 (Hide Auras Outside Combat)</strong>：<br><br>
&bull;&nbsp;<strong>全域開關與單技能三態覆寫</strong>：一般設定新增全域開關，單技能條件設定支援「跟隨全域 / 強制開 / 強制關」三態覆寫，相容 Legacy 與 Retail 12.1+ 原生光環容器，進出戰鬥瞬時切換並支援 Profile 匯出入。<br><em>Added a global Hide Auras Out of Combat (OOC) toggle plus per-spell tri-state overrides across Legacy and Retail 12.1+ Native Aura backends and Profile sharing.</em><br><br>

<strong>體驗優化與問題修復 (Optimizations &amp; Fixes)</strong>：<br><br>
&bull;&nbsp;<strong>預設冷卻倒數陰影透明度調降至 50%</strong>：將轉圈遮罩透明度預設與重設值由 80% 調降至 50% (<code>cooldownSwipeAlpha = 0.5</code>)，並同步支援獨立圖騰框架轉圈遮罩。<br><em>Lowered default/reset cooldown swipe opacity from 80% to 50% (<code>cooldownSwipeAlpha = 0.5</code>) across all alert frames and standalone Totem frames.</em><br><br>
&bull;&nbsp;<strong>永恆服經典職業資源過濾純淨化</strong>：修正資源設定面板清單過濾，僅顯示永恆服 60 級真實經典能量（法力、怒氣、能量、5 星連擊點數），消除正式服專精資源與多餘選項。<br><em>Filtered PlayerResourcePanel to display only Forever's authentic Level-60 resources (Mana, Rage, Energy, 5 Combo Points) without Retail spec noise.</em><br><br>
&bull;&nbsp;<strong>永恆服法術全等級管理自動啟動</strong>：修正登入流程自動載入並索引法術書全部技能等級。<br><em>Wired automatic startup initialization and spellbook rank indexing for SpellRankService on login.</em><br><br>
&bull;&nbsp;<strong>在地化校準與同步</strong>：繁體中文 (zhTW) 統一為「永恆」、簡體中文 (zhCN) 統一為「无限」，5 語系完整同步。<br><em>Standardized Forever localized naming (zhTW: 永恆 / zhCN: 无限) and synchronized all new Alpha 9.0 strings across 5 locales.</em><br><br>

</div>

<hr>

<h3>🌟 Retail 12.1.5 &amp; Forever 1.60.1 Alpha 8 系列 (歷史架構重構 / Alpha 8 Architecture Series)</h3>

<h4>🌟 [Retail 12.1.5 &amp; Forever 1.60.1 Alpha 8.9] - 2026.11.08 (雙版本統一架構里程碑 / Multi-Flavor Milestone)</h4>
<div class="spoiler">

&bull;&nbsp;<strong>雙版本單目錄無縫統一</strong>：以單一 TOC 內聯條件載入同時支援 Retail 12.1.5 與 Forever 1.60.1，搭配 <code>EAM.detectGameFlavor</code> 執行期自動分流與跨版本共享 <code>StatePool</code>。<br><em>Unified single-TOC AddOn supporting both Retail 12.1.5 and Forever 1.60.1 with automatic <code>EAM.detectGameFlavor</code> isolation and shared zero-allocation <code>StatePool</code>s.</em><br><br>
&bull;&nbsp;<strong>[Forever 1.60.1 永恆服] 全鏈路法術等級、五大抗性與 5SR 監控</strong>：實裝多等級法術家族自動聚合（支援降階施法與 <code>[Rank N]</code> 顯示）、五大魔法抗性、精神 5 秒回魔規則 (5SR) MP5/HP5 與 Active 視覺提醒、經典 60 級 9 職業資源拓樸與人物屬性（440 防禦免暴、護甲穿透、偏斜、寵物快樂度、彈藥與經典預設警報）。<br><em>Forever 1.60.1 suite: Spell Rank family aggregation (downranking &amp; <code>[Rank N]</code> tags), Five Magic Resistances, Spirit 5-Second Rule (5SR) MP5/HP5 &amp; Active alerts, Classic Level-60 9-class resources &amp; stats (440 Defense boss crit immunity, ArP, Glancing Blows, Pet Happiness, Ammo), and Level-60 presets.</em><br><br>
&bull;&nbsp;<strong>[Retail 12.1.5] 原生光環雙條、Pandemic 動畫與動態職業資源</strong>：整合 12.1.5 <code>SetApplicationBar</code> / <code>SetDurationBar</code>、三態 Pandemic 生命週期動畫與 <code>GetRefreshCarryOverDuration</code>（&lt;= 30% 結餘窗口精準補 DoT）、職業資源動態/自訂分割格數與漸層變色警戒，以及喚能師「龍能 (Essence)」五語系官方術語校準。<br><em>Retail 12.1.5 suite: Native Aura stack/duration bars, 3-stage Pandemic animations &amp; <code>GetRefreshCarryOverDuration</code> (&lt;= 30% DoT refresh windows without clipping), dynamic/custom resource bar segments, dual gradients &amp; threshold alerts, and 5-locale Evoker Essence calibration.</em><br><br>
&bull;&nbsp;<strong>[雙版本共通] 原生 C++ 排程、壓縮分享、遙測與秘密值安全防護</strong>：整合 <code>TimedSignalMap</code> 零 GC 排程器、<code>audioThrottle</code> 音效防洗頻、視網膜像素對齊與 <code>CreateFrameWithOptions</code> 防閃爍、12.1.5 C++ 加速庫、<code>EAMAP2:</code> Deflate 壓縮設定檔、<code>C_CurveUtil</code> 秘密布林渲染、<code>C_AddOnProfiler</code> (<code>/eam metrics</code>)、TTS 語音播報、<code>GetSpellLossOfControlCooldownDuration</code> 斷法/失控偵測與吸收量預測計算機，並徹底加固 Forever 失控冷卻與 <code>UNIT_AURA</code> Secret 防崩潰。<br><em>Cross-client engine: Zero-alloc <code>TimedSignalMap</code> scheduler, bidirectional <code>audioThrottle</code>, Retina pixel snapping, <code>CreateFrameWithOptions</code> flicker prevention, 12.1.5 C++ math/string/table accelerators, <code>EAMAP2:</code> Deflate profiles, <code>C_CurveUtil</code> Secret Boolean shading, <code>C_AddOnProfiler</code> (<code>/eam metrics</code>), TTS alerts, <code>GetSpellLossOfControlCooldownDuration</code> (interrupt/LoC), and Heal/Absorb prediction calculators with hardened Secret guards.</em><br><br>

</div>

<h4>🌟 [Retail 12.1 Alpha 8.8 ~ Alpha 8.0] - 2026.08 ~ 2026.10 (核心架構與介面里程碑 / Core &amp; UI Milestones)</h4>
<div class="spoiler">

&bull;&nbsp;<strong>[Alpha 8.8] 12.1.5 原生加速、地面時長分組、資源獨立拖曳與防鎖定</strong>：升級 TOC <code>120105</code>，整合 C++ 數學/字串/表格加速庫、地面多組秒數自選、8 模組外框色彩與無邊框模式、職業資源獨立拖曳/九宮格依附、60ms 爆發減 CD 採樣器、<code>/eam trace</code> 追蹤器與徹底消除 <code>ADDON_ACTION_BLOCKED</code> 污染。<br><em>Retail 12.1.5 TOC (<code>120105</code>), Blizzard C++ math/string/table accelerators, Ground Effect multi-duration tooltip picker, per-module custom borders &amp; borderless mode, per-resource independent dragging &amp; 9-point anchors, 60ms burst CDR sampler, <code>/eam trace</code>, and full elimination of <code>ADDON_ACTION_BLOCKED</code> errors.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.7] 零分配排程器、同幀合併與全域熱套用</strong>：<code>AlertManager</code> 零分配佇列省下 ~12 MB 記憶體並提升 +15.1% FPS、副本與大秘境全域冷卻同幀合併調度、全模組自訂圖示簡稱、Native Aura 字型免重載 60fps 熱套用、切換目標鬼影清理及 <code>/eam preview</code> / <code>/eam rune</code> / <code>/eam lang</code> 指令。<br><em>Zero-allocation <code>AlertManager</code> queue (~12 MB RAM saved, +15.1% FPS), frame-level CD event coalescing for raids &amp; M+, custom short display labels across all modules, zero-reload Native Aura font hot-apply, target-switching ghost icon purge, and <code>/eam preview</code> / <code>/eam rune</code> / <code>/eam lang</code>.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.6] 地面預熱、發光邊框幾何對齊與 2x2 快捷加入</strong>：地面效果 Alpha=0 非戰鬥預熱、冷卻發光金框 1.778x 幾何對齊、Native Aura 直接錨定 <code>UIParent</code>、<code>Ctrl+Alt</code> 2x2 多向快捷加入彈窗，以及翡翠綠移動外框搭配滾輪即時微調大小與間距。<br><em>Alpha=0 combat-safe Ground Effect pre-warming, 1.778x ActionButton proc/usable glow geometric fix, Native Aura direct <code>UIParent</code> anchoring, Ctrl+Alt 2x2 quick-add popup, and emerald mover frame with mousewheel size/spacing adjustment.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.5] 即時預覽視窗、11 套主題與 Curve 曲線架構</strong>：推出 3 頁籤獨立預覽視窗 <code>PreviewPanel</code>、角色屬性 4 頁籤介面、飛龍滑翔僅空中顯示 (Glide Only)、冷卻扇形倒數色彩/透明度自訂、跨職業法術防誤加對話框、11 套經典復古主題、ESC 無損 <code>SetAlpha(0)</code> 抑制與 12.0+ 原生 <code>CurveObject</code> 曲線管線。<br><em>Standalone 3-tab <code>PreviewPanel</code>, 4-tab Player Stats panel, Skyriding speed Glide-Only mode, custom Cooldown Swipe color/opacity, off-class spell confirmation prompt, 11 classic/retro UI themes, lossless ESC <code>SetAlpha(0)</code> suppression, and native 12.0+ <code>CurveObject</code> / <code>ColorCurveObject</code> pipelines.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.4] 2D 矩陣折行、戰鬥速度防呆與 Slot Order 排序</strong>：5 大模組升級 2D 網格折行（每列欄數 1~20）、非戰鬥顯示預渲染冷卻管理、修復 Retail 12.x 戰鬥跑速 14.3% 異常、冷卻 Location Order 與單技能灰階預佔位，以及 <code>FontString:SetFormattedText</code> 0.00ms C 層屬性渲染。<br><em>2D grid layout (Icons per Row 1-20), OOC pre-rendered CD visibility, Retail 12.x 14.3% combat speed bug fix, Cooldown Location Order &amp; per-spell desaturated ready icons, and <code>FontString:SetFormattedText</code> 0.00ms C-level combat stat updates.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.3] 5 語系全量法術庫與多維戰術群組</strong>：內建 5 語系離線法術庫（4,463 技能、466 光環與 39 英雄天賦樹）搭配一鍵法術書與天賦同步、戰術群組管理面板（4 預設 + 自訂群組）與全面升級 <code>C_Spell</code> / <code>C_Item</code> 現代 API。<br><em>5-language offline Master Spell Catalog (4,463 spells &amp; 466 auras, 39 Hero Talent trees) with one-click Spellbook &amp; Talent auto-sync, Group Manager (4 default tactical groups + custom groups), and full migration to modern <code>C_Spell</code> / <code>C_Item</code> APIs.</em><br><br>
&bull;&nbsp;<strong>[Alpha 8.2 ~ 8.0] SharedMedia 整合、雙軌護盾吸收量與獨立拖曳</strong>：完整接入 <code>LibSharedMedia-3.0</code>（動態探測、滾輪下拉選單、全域字型免重載熱套用）、技能冷卻 <code>Alpha=0</code> 常駐預錨定、戰鬥屬性 <code>lastKnownStats</code> 防歸零快取、依職業獨立屬性設定檔、雙軌吸收盾累加與光環護盾值疊加顯示，以及單項屬性獨立拖曳排版。<br><em>Full <code>LibSharedMedia-3.0</code> dynamic discovery for sounds/fonts/textures, scrollable mousewheel dropdowns, zero-reload global font hot-swapping, persistent Zero-Alpha CDs, <code>lastKnownStats</code> combat anti-zero cache, per-class Player Stat profiles, dual-channel shield/heal absorb tracking &amp; aura shield overlays, and independent per-stat dragging.</em><br><br>

</div>

<h3>⚡ Retail 12.1.0 Alpha 7 ~ Alpha 1 (早期現代化重構歷程 / Early Rewrite Milestones)</h3>

<h4>⚡ [Retail 12.1 Alpha 7.9 ~ Alpha 1] - 2026.07 ~ 2026.08 (12.1 現代化重構歷程 / Early Modern Rewrite)</h4>
<div class="spoiler">

&bull;&nbsp;<strong>[Alpha 7.9 ~ 7.7] 屬性監控、滑鼠懸停提示與全螢幕閃爍</strong>：全介面 10 大視窗控制項加入 <code>EAM.UI.setTooltip</code> 懸停提示、主視窗螢幕鎖定與 <code>/eam reset</code>、精選 14 張展示截圖、18 大角色屬性與御空術速度監控模組、全模組自訂替代圖示、經典變羊小牛錨點預覽、進入戰鬥全螢幕紅框閃爍 <code>CombatFlash</code> 與側邊附屬視窗互斥開啟機制。<br><em>Added <code>EAM.UI.setTooltip</code> hover tooltips across 10 UI windows, <code>SetClampedToScreen</code> + <code>/eam reset</code>, 14 curated showcase screenshots, 18-stat Player Stats &amp; Skyriding speed monitor, Custom Icon Override, Polymorph: Cow anchor preview, fullscreen CombatFlash, and mutually exclusive side panels.</em><br><br>
&bull;&nbsp;<strong>[Alpha 7.5 ~ 7.0] 三級階層吸附、17 種職業資源拓樸與環形充能</strong>：實作主選單 &rarr; 清單 &rarr; 條件三級無縫側窗吸附、8 大分類 Profile 編解碼、13 職業 / 40 專精 / 17 資源拓樸（含德魯伊 5 形態與死亡騎士 6 格微型符文充能條）、Radial 環形充能與框外線性充能條，以及整合 <code>LibButtonGlow-1.0</code>（附戰鬥安全降級動畫邊框）。<br><em>Implemented seamless 3-tier side-panel docking, 8-category Profile Codec, 17-resource / 13-class / 40-spec topology (Druid shapeshifts &amp; DK 6-slot micro rune recharge bars), radial charge ring &amp; outer linear charge bars, and bundled <code>LibButtonGlow-1.0</code> with combat-safe fallback borders.</em><br><br>
&bull;&nbsp;<strong>[Alpha 6 ~ Alpha 1] 12.1 原生重構奠基</strong>：確立玩家精確施放後啟用冷卻監控、匿名目標光環診斷與 <code>/eam add target</code> 手動路由、<code>EAMAP1</code> JSON/Base64 設定檔編解碼（含 Adler-32 校驗）、Retail 12.1 原生 <code>AuraContainer</code> 與 <code>Ctrl+Alt</code> 快捷加入、五大事件驅動服務解耦、零分配 <code>StatePool</code> 物件池，以及 <code>AlertManager</code> / <code>Scheduler</code> 高頻事件節流。<br><em>Established confirmed-cast cooldown activation, anonymous Target Aura diagnostics, <code>EAMAP1</code> Base64 Profile Codec with Adler-32 checksum, Retail 12.1 native <code>AuraContainer</code> + <code>Ctrl+Alt</code> quick-add workflow, decoupled event-driven services, zero-allocation State Pools, and <code>AlertManager</code> / <code>Scheduler</code> coalescing.</em><br><br>

</div>

<h3>📜 歷史經典版本摘要 (Historical Release Summary: TWW / DF / SL / MoP Classic)</h3>

<h4>📜 歷史經典版本摘要 (Historical Release Summary: 2020 ~ 2026)</h4>
<div class="spoiler">

&bull;&nbsp;<strong>[Retail 12.0.7] 2026.06</strong>：專精名稱動態本地化重構、五大語系字典補齊；重構地面效果多國語言 Tooltip Scraping；拆分 7 大獨立告警框架。<br><em>Dynamic specialization localization across 5 locales, multi-language Ground Effect tooltip scraping, and 7 decoupled alert frames.</em><br><br>
&bull;&nbsp;<strong>[Classic MOP / Retail TWW] 2025.11</strong>：新增俄語支援；微調顯示秒數小數點進位方式；光環數值依語系支援萬/K/M簡寫。<br><em>Added Russian (<code>ruRU</code>) localization, refined decimal timer rounding, and localized compact number formatting (K/M/萬).</em><br><br>
&bull;&nbsp;<strong>[Retail TWW] 2025.07</strong>：定時更新改由 C_Timer 驅動；PositionFrame 更新頻率優化，大幅降低 CPU 佔用。<br><em>Migrated periodic updates to <code>C_Timer</code> and throttled PositionFrame updates for markedly lower CPU usage.</em><br><br>
&bull;&nbsp;<strong>[Retail DF] 2023.02</strong>：支援喚能師 (Evoker) 職業與龍能 (Essence) 顯示；支援飛龍騎術活力 (Vigor) 提示。<br><em>Added Evoker class, Essence tracking, and Dragonriding Vigor resource support.</em><br><br>
&bull;&nbsp;<strong>[Retail SL] 2020.10</strong>：支援全職業核心能量高亮（真氣、聖能、碎片、狂亂、暴怒怒氣）；支援 DK 符文列切換。<br><em>Added class power highlights (Chi, Holy Power, Soul Shards, Insanity, Rage) and Death Knight (DK) rune bar customization.</em><br><br>

</div>

<hr>

<h2>📌 相容性與支援邊界 (Compatibility &amp; Support Boundaries)</h2>
<div class="spoiler">

<strong>支援環境 (Supported Clients)</strong>：<br><br>
&bull;&nbsp;《魔獸世界：正式服》World of Warcraft: Retail 12.1.7+ (Interface <code>120107</code>)<br><em>Mainline Retail 12.1.7+ (<code>Interface: 120107</code>).</em><br><br>
&bull;&nbsp;相容通道 Retail 12.1.5+ (Interface <code>120105</code>) / Retail 12.1.0+ (Interface <code>120100</code>) / Retail 12.0.7+ (Interface <code>120007</code>)<br><em>Backward-compatible with Retail 12.1.5 (<code>120105</code>), 12.1.0 (<code>120100</code>), and 12.0.7 (<code>120007</code>).</em><br><br>
&bull;&nbsp;《魔獸世界：永恆 / 無限》World of Warcraft: Forever 1.60.1+ (Interface <code>16001</code>，繁中「永恆」／簡中「無限」)<br><em>World of Warcraft: Forever 1.60.1+ (<code>Interface: 16001</code>, zhTW: 永恆 / zhCN: 無限).</em><br><br>
<strong>不支援環境 (Unsupported Clients)</strong>：<br><br>
&bull;&nbsp;經典懷舊服全系列（Classic Era、MoP Classic、TBC Classic、Wrath 等傳統懷舊服不在本專案支援範圍）。<br><em>Legacy Classic realms (Classic Era 1.15.x, MoP Classic, Cataclysm Classic, WotLK Classic, TBC Classic) are not supported.</em><br><br>

</div>

<hr>

<h2>🌐 說明文件與相關連結 (Documentation &amp; Links)</h2>
<div class="spoiler">

📖 <strong>GitHub Pages 說明文件導航中心 / Documentation Hub</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/">https://ziyuefan.github.io/EventAlertModRemake/</a><br><em>Official bilingual user guides, command manuals, and architecture references.</em><br><br>
📦 <strong>GitHub 專案原始碼與 Release 發布 / Source &amp; Releases</strong>：<a href="https://github.com/ziyuefan/EventAlertModRemake">https://github.com/ziyuefan/EventAlertModRemake</a><br><em>Open-source repository, full issue tracker, and standalone release downloads.</em><br><br>
📜 <strong>CurseForge 專案發布頁面 / CurseForge Project Page</strong>：<a href="https://www.curseforge.com/wow/addons/eventalertmod">https://www.curseforge.com/wow/addons/eventalertmod</a><br><em>Official CurseForge AddOn listing and CurseForge App auto-update channel.</em><br><br>
💬 <strong>WoWInterface 專案發布頁面 / WoWInterface Download Page</strong>：<a href="https://www.wowinterface.com/downloads/info26550-EventAlertMod.html">https://www.wowinterface.com/downloads/info26550-EventAlertMod.html</a><br><em>WoWInterface mirror page and community download archive.</em><br><br>

</div>
