<h1>EventAlertMod Retail 12.1.7 &amp; Forever 1.60.1 (EAM)</h1>

<p>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/source-GitHub-181717" alt="GitHub"></a>
  <a href="https://ziyuefan.github.io/EventAlertModRemake/"><img src="https://img.shields.io/badge/docs-GitHub%20Pages-blueviolet" alt="Docs"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake/releases"><img src="https://img.shields.io/badge/release-Alpha%209.2-orange" alt="Release"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/WoW-Retail%2012.1.7%20%7C%20Forever%201.60.1-blue" alt="Retail"></a>
  <a href="https://github.com/ziyuefan/EventAlertModRemake"><img src="https://img.shields.io/badge/Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%20120107%20%7C%2016001-brightgreen" alt="Interface"></a>
</p>

<blockquote>
  <p>
    🚀 <strong>專為《魔獸世界：正式服 (Retail 12.1.7 / 12.1.5 / 12.1 / 12.0+)》與《魔獸世界：永恆 / 無限 (Forever 1.60.1)》（繁中「永恆」／簡中「無限」）打造的超輕量、零污染、純事件驅動法術監控與戰鬥告警插件！</strong><br>
    <em>Ultra-lightweight, zero-taint, pure event-driven buff/debuff, cooldown (CD), and combat alert AddOn built for World of Warcraft: Retail (12.1.7 / 12.1.5 / 12.1 / 12.0+) and Forever (1.60.1, zhTW: 永恆 / zhCN: 無限).</em><br><br>
    🌐 <strong>官方線上說明文件 / Official Docs</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/">https://ziyuefan.github.io/EventAlertModRemake/</a>
  </p>
</blockquote>

<p align="center"><img src="https://media.forgecdn.net/attachments/2520/306/27_hud_widgets_showcase-jpg.jpg" width="100%" alt="EventAlertMod HUD Widgets Showcase / 實戰模組總覽"></p>

<hr>

<h2>🌟 為什麼選擇現代版 EventAlertMod (EAM)？（四大核心優勢 / Four Core Advantages）</h2>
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
      <td>⚠️ <strong>沉重吃資源</strong>：頻繁 OnUpdate 輪詢、高記憶體佔用、戰鬥掉幀。<br><em><strong>Heavy overhead</strong>: Frequent OnUpdate polling, high RAM usage, and combat FPS drops.</em></td>
      <td>⚡ <strong>極致輕量零負擔</strong>：純事件驅動＋零分配 State Pools 物件池，消滅 GC 垃圾。<br><em><strong>Ultra-lightweight</strong>: Pure event-driven engine with zero-allocation State Pools.</em></td>
    </tr>
    <tr>
      <td>❌ <strong>容易受污染報錯</strong>：12.0+ Secret Values 易觸發 Lua 錯誤與動作封鎖。<br><em><strong>Prone to combat taint</strong>: 12.0+ Secret Values trigger Lua errors or "Action Blocked".</em></td>
      <td>🛡️ <strong>暴雪 12.0+ 安全防護</strong>：原生 C 層 <code>StatusBar:SetValue</code> 直通渲染，零 Taint 污染。<br><em><strong>Blizzard 12.0+ Secret-safe</strong>: Native <code>StatusBar:SetValue</code> sinks with zero Lua taint.</em></td>
    </tr>
    <tr>
      <td>🔄 <strong>設定繁瑣</strong>：需外部找 WA 字串或手寫 Lua 條件判斷。<br><em><strong>Tedious setup</strong>: Requires hunting external WeakAuras (WA) strings or custom Lua.</em></td>
      <td>🎯 <strong>一秒直覺加入</strong>：懸停任何法術、光環或物品按 <strong><code>Ctrl + Alt</code></strong> 立即加入。<br><em><strong>1-second quick-add</strong>: Hover any spell, aura, or item and press <strong><code>Ctrl + Alt</code></strong>.</em></td>
    </tr>
    <tr>
      <td>🐢 <strong>飛龍速度失真</strong>：無法讀取真實御空術俯衝／衝刺極速。<br><em><strong>Inaccurate Skyriding speed</strong>: Legacy AddOns miss real gliding speeds.</em></td>
      <td>🏃 <strong>四合一速度監控</strong>：直連 <code>C_PlayerInfo.GetGlidingInfo()</code>，支援 <strong>830%~1400%</strong> 極速。<br><em><strong>4-in-1 Speed &amp; Skyriding</strong>: Live <code>GetGlidingInfo()</code> reading <strong>830%~1400%</strong> speeds.</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>✨ 獨立告警與監控模組 (Independent Tracking Modules)</h2>
<div class="spoiler">

🔮 <strong>自身光環 (Player Buff / Debuff)</strong>：支援堆疊、吸收盾、高精度倒數與脫戰隱藏 (OOC)；內建「自身減益預渲染原生群組 (8~10 槽)」繞過 12.1+ 戰鬥保護限制，並提供單位範圍勾選（僅玩家／僅寵物／玩家及寵物）。<br><em>Tracks player buffs/debuffs with stacks, absorbs, timers, and OOC hiding; includes a pre-rendered 8-10 slot native Self Debuff group and UnitScope (Player / Pet / Both).</em><br><br>

🎯 <strong>目標光環 (Target Buff / Debuff)</strong>：精準監控目標 Buff/Debuff 與控場狀態，支援匿名探針、施法者名稱顯示開關 (<code>tooltipShowAuraCasterNames</code>) 與單筆光環極性切換。<br><em>Tracks target auras and CC with anonymous probe support, caster name toggle (<code>tooltipShowAuraCasterNames</code>), and per-alert polarity cycling (<code>HELPFUL</code> / <code>HARMFUL</code>).</em><br><br>

⚔️ <strong>跨職業光環 (Cross-Class Auras)</strong>：監控敵方爆發與隊友關鍵增益，新增非本職業法術時提供確認防護。<br><em>Monitors cross-class buffs/debuffs and enemy cooldowns with off-class confirmation prompts.</em><br><br>

⏳ <strong>技能冷卻 (Spell Cooldown)</strong>：追蹤冷卻與充能層數，支援環形進度條 (<code>Radial Mode</code>)、框外線性充能條 (<code>TOP/BOTTOM/LEFT/RIGHT</code>) 及獨立倒數陰影／掃描指針調色盤。<br><em>Tracks spell CDs and charges with Radial Ring Mode, outer linear bars, and independent swipe/edge color controls.</em><br><br>

🎒 <strong>物品冷卻 (Item Cooldown)</strong>：涵蓋飾品、全部 19 個裝備欄與主動使用消耗品，支援多層冷卻備援偵測。<br><em>Tracks trinkets, all 19 on-use gear slots, and consumables with multi-tier fallbacks.</em><br><br>

🌋 <strong>地面效果 (Ground Effect)</strong>：追蹤無光環地面範圍法術（死亡凋零、褻瀆、冰霜之球、反魔法力場等），支援天賦 Base/Override 法術族群自動對齊。<br><em>Tracks aura-less ground AoE effects (Death and Decay, Defile, Frozen Orb, AMZ) with automatic talent family matching.</em><br><br>

⚡ <strong>玩家職業資源 (Player Resource)</strong>：Retail 支援 13 職業、40 專精、17 種資源獨立節點；Forever 1.60.1 提供 60 級經典 9 職業純粹拓樸（法力、怒氣、能量與 5 星連擊點數）。<br><em>Retail covers 13 classes, 40 specs, and 17 resources; Forever 1.60.1 delivers classic Level-60 Mana, Rage, Energy, and 5 Combo Points (CP).</em><br><br>

📊 <strong>角色屬性與吸收量 (Player Stats &amp; Absorbs)</strong>：Retail 監控 18+ 主副屬性、四合一速度與總／治療吸收盾；Forever 涵蓋五大魔法抗性、11 大校準公式、精神 5 秒回魔 (5SR) MP5/HP5 與藍色泛光提醒、440 防禦免暴、寵物快樂度及獵人遠程屬性／彈藥加速。<br><em>Tracks 18+ Retail stats, Skyriding speeds, and absorb shields, plus Forever's 5 Magic Resistances, 11 calibrated formulas, Spirit 5SR alerts with blue vignette, 440 Defense cap, Pet Happiness, and Hunter ranged stats.</em><br><br>

🗡️ <strong>武器臨時附魔 (Weapon Enchant)</strong>：獨立視窗與 HUD (<code>/eam enchant</code>)，追蹤主手 (16)、副手 (17) 與遠程 (18) 附魔，支援框外附魔小圖示防發光遮擋與並排武器＋附魔雙重 Tooltip。<br><em>Standalone panel &amp; HUD (<code>/eam enchant</code>) for Main/Off/Ranged temporary enchants with an outer glow-safe badge and side-by-side Dual Tooltips.</em><br><br>

🗿 <strong>圖騰狀態監控 (Totem)</strong>：獨立戰鬥安全預建框 HUD (<code>/eam totem</code>)，涵蓋火／地／水／風四槽位、到期高亮、30 秒節流音效、原生 SetTotem Tooltip 與 15 秒模擬預覽。<br><em>Pre-warmed combat-safe Fire/Earth/Water/Air tracker (<code>/eam totem</code>) with expiring glow, audio throttle, native tooltips, and 15s test preview.</em><br><br>

🔗 <strong>聯動焦點監控 (Synergy Focus)</strong>：將光環、技能 CD、物品 CD、武器附魔、圖騰、資源、屬性與姿態／目標血量自由聚光配對，提供角落／側邊／外環／燈號細條 4 種顯示模式。<br><em>Groups related auras, CDs, enchants, totems, resources, and stats into compact focus clusters across 4 visual modes (Corner, Side, Ring, Indicator Bar).</em><br><br>

💀 <strong>斬殺與反斬殺警示 (Execute &amp; Reverse Execute)</strong>：透過原生 Step Curve 安全偵測目標高低血量斬殺區間，支援獨立圖示警示與全螢幕閃爍。<br><em>Secret-safe Step Curve detection for high/low target HP thresholds with standalone alerts and screen flash.</em><br><br>

💚 <strong>隊友定額光環追蹤 (Group Cap Aura)</strong>：鎖定全隊僅限 1~4 個的關鍵友善光環（如生命之花、癒合禱言、聖光信標、大地之盾），缺額即時高亮提醒。<br><em>Tracks capped friendly HoTs/shields (Lifebloom, Prayer of Mending, Beacon, Earth Shield) with missing-target highlights.</em><br><br>

</div>

<hr>

<h2>🎨 現代化視覺與極致操作體驗 (Modern Visuals &amp; Streamlined UX)</h2>
<div class="spoiler">

📖 <strong>全量法術庫與智慧預設 (Master Spell Catalog)</strong>：內建 5 語系雙版本（Retail 12.1.7 / Forever 1.60.1）離線資料庫，支援專精樹展開收合、一鍵天賦同步與原生 GameTooltip 說明。<br><em>Offline 5-locale dual-flavor spell/aura catalog with collapsible spec trees, one-click talent sync, and live GameTooltips.</em><br><br>

🏷️ <strong>多維戰術群組管理 (Group Management)</strong>：多對多標籤歸屬、4 大內建戰術群組（爆發／減傷／控場／地面）與自訂群組，支援戰鬥情境過濾。<br><em>Many-to-many spell tagging with 4 tactical groups plus custom groups and combat filters.</em><br><br>

🖱️ <strong>主題連動右鍵選單 (Themed Right-Click Context Menus)</strong>：全面覆蓋清單列、小地圖、屬性／資源列與法術庫，100% 同步 11 套主題配色並採戰鬥中安全停用防護。<br><em>Unified right-click menus across rows, minimap, stats/resources, and catalog synced to all 11 UI themes with combat-safe guards.</em><br><br>

🧹 <strong>兩階段無效法術清理 (Invalid Alert Cleanup)</strong>：一鍵掃描失效／空白說明法術並分類勾選移除，維持設定檔輕盈乾淨。<br><em>Two-stage scanner detects obsolete or empty-description alerts for selective batch removal.</em><br><br>

🎵 <strong>LibSharedMedia-3.0 整合</strong>：動態探測第三方音效、字型與材質，支援滑鼠滾輪選單與 60fps 全域字型熱套用（免 <code>/reload</code>）。<br><em>Dynamic discovery of SharedMedia assets with scrollable dropdowns and zero-reload global font swapping.</em><br><br>

🖼️ <strong>自訂替代圖示與 DK 符文儀表板</strong>：全模組可填 FileDataID 替換圖示；死亡騎士具備專精動態符文與 6 格充能冷卻條（含 <code>/eam rune</code> 診斷）。<br><em>Custom icon FileDataID overrides on every module, plus Death Knight 6-slot micro rune recharge bars and <code>/eam rune</code> diagnostics.</em><br><br>

⚡ <strong>60fps 即時效果預覽與全控制項 Tooltip</strong>：獨立預覽視窗免進戰鬥測試尺寸／顏色／轉圈／屬性；全介面按鈕與滑桿皆附詳細懸停指引。<br><em>Standalone Live Preview window for OOC testing at 60fps, plus hover tooltips on every UI control.</em><br><br>

🎨 <strong>11 套內建視覺主題 (11 UI Themes)</strong>：EAM 經典、FF7、Windows XP / 7 / 10 / 3.1、Borland C++ IDE、DOS CRT、倚天中文、Red Alert 與 macOS Aqua。<br><em>11 selectable themes synchronized across windows, buttons, dropdowns, and right-click menus.</em><br><br>

📈 <strong>暴雪原生 CurveObject / ColorCurveObject 曲線架構</strong>：支援資源三色動態染色、階梯閥門曲線 (Step Gate)、SecondsFormatter 自適應小數精度、非線性冷卻曲線與全螢幕瀕死呼吸／進戰紅框閃爍。<br><em>Native C-level curves for dynamic resource colors, Step Gate thresholds, adaptive timer decimals, non-linear CD curves, and CombatFlash.</em><br><br>

📦 <strong>Profile 跨角色分享與 5 語系支援</strong>：支援 <code>EAMAP2:</code> (Deflate) 與 <code>EAMAP1:</code> (Base64) 八大分類自選匯出入；完整內建繁中 (<code>zhTW</code>)、簡中 (<code>zhCN</code>)、英文 (<code>enUS</code>)、韓文 (<code>koKR</code>)、俄文 (<code>ruRU</code>)。<br><em>Selective 8-category profile sharing via <code>EAMAP2:</code> / <code>EAMAP1:</code> strings and full 5-locale translations.</em><br><br>

</div>

<hr>

<h2>📸 介面圖文導覽與功能展示 (Feature &amp; UI Showcase)</h2>
<div class="spoiler">

<h3>1. 核心介面與即時預覽 (Core UI &amp; Live Preview)</h3>

<table>
  <thead>
    <tr>
      <th align="center">主設定面板 (Main Options)</th>
      <th align="center">監控法術清單 (Alert List)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/316/01_main_options-jpg.jpg" width="100%" alt="主設定面板 / Main Options Panel"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/278/02_spell_list-jpg.jpg" width="100%" alt="監控法術清單 / Monitored Alert List"></td>
    </tr>
    <tr>
      <td>15 大功能分類入口、Profile 分享、診斷與展示截圖<br><em>Unified hub for all modules, Profile sharing, diagnostics, and Showcase.</em></td>
      <td>啟停開關、批次管理、無效法術清理與專精篩選<br><em>Per-alert toggles, batch tools, cleanup, and spec filtering.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">法術進階條件 (Spell Conditions)</th>
      <th align="center">即時效果預覽 (Live Preview)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/279/03_spell_conditions-jpg.jpg" width="100%" alt="法術進階條件 / Spell Conditions"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/280/04_live_preview-jpg.jpg" width="100%" alt="即時效果預覽 / Live Preview Window"></td>
    </tr>
    <tr>
      <td>層數、紅字門檻、極性切換、脫戰顯示、音效與自訂圖示<br><em>Stacks, thresholds, polarity, OOC overrides, sounds, and custom icons.</em></td>
      <td>免進戰鬥 60fps 預覽告警圖示、職業資源與角色屬性<br><em>Test alerts, resources, and stats live out of combat.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>2. 全域設定五大分頁 (Global Settings: 5 Tabs)</h3>

<table>
  <thead>
    <tr>
      <th align="center">Tab 1：一般設定 (General)</th>
      <th align="center">Tab 2：框架排版 (Layout)</th>
      <th align="center">Tab 3：字型與文字 (Fonts &amp; Text)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/281/05_settings_t1_general-jpg.jpg" width="100%" alt="設定 - 一般設定 / Settings General"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/282/06_settings_t2_layout-jpg.jpg" width="100%" alt="設定 - 框架排版 / Settings Layout"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/283/07_settings_t3_text-jpg.jpg" width="100%" alt="設定 - 字型與文字 / Settings Fonts &amp; Text"></td>
    </tr>
    <tr>
      <td>主題、音效、語系、脫戰隱藏與光環後端切換<br><em>Themes, sounds, locales, OOC hiding, and backend mode.</em></td>
      <td>圖示尺寸、間距、透明度與多框架成長方向<br><em>Icon size, spacing, alpha, and frame grow directions.</em></td>
      <td>SharedMedia 字型熱套用、時間／層數九宮格與施法者名稱<br><em>Hot-swap fonts, text anchors, and caster name toggle.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">Tab 4：冷卻與充能 (Cooldown &amp; Charges)</th>
      <th align="center">Tab 5：視覺與警示 (Visuals &amp; Alerts)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/284/08_settings_t4_cooldown-jpg.jpg" width="100%" alt="設定 - 冷卻與充能 / Settings Cooldown &amp; Charges"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/285/09_settings_t5_fx-jpg.jpg" width="100%" alt="設定 - 視覺與警示 / Settings Visuals &amp; Alerts"></td>
    </tr>
    <tr>
      <td>獨立光環／冷卻陰影、掃描指針開關與調色盤、環形／線性充能條<br><em>Split aura/CD swipes, edge color picker, and radial/linear charge bars.</em></td>
      <td>進戰紅框閃爍、瀕死呼吸脈動、外框樣式與斬殺／反斬殺門檻<br><em>CombatFlash, low-HP pulse, borders, and Execute/Reverse Execute rules.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>3. 主題選單、下拉風格與系統開關 (Themed Menus, Dropdowns &amp; System)</h3>

<table>
  <thead>
    <tr>
      <th align="center">功能模組開關 (Module Toggles)</th>
      <th align="center">關於插件 (About Panel)</th>
      <th align="center">Tooltip 快速加入 (Quick-Add)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/286/10_module_toggles-jpg.jpg" width="100%" alt="功能模組開關 / Module Toggles"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/287/11_about_panel-jpg.jpg" width="100%" alt="關於 EventAlertMod / About Panel"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/309/30_tooltip_popup-jpg.jpg" width="100%" alt="Tooltip 加入監控彈窗 / Tooltip Quick-Add Popup"></td>
    </tr>
    <tr>
      <td>獨立啟停 14 項模組事件監聽<br><em>Toggle individual subsystems cleanly.</em></td>
      <td>版本資訊、API 基準與專案連結<br><em>Version, client API baseline, and links.</em></td>
      <td><code>Ctrl+Alt</code> 一秒指派監控類型<br><em>One-click assignment via <code>Ctrl+Alt</code>.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">小地圖右鍵選單 (Minimap Menu)</th>
      <th align="center">法術清單右鍵選單 (Row Context Menu)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/288/12_minimap_context_menu-jpg.jpg" width="100%" alt="小地圖右鍵快捷選單 / Minimap Context Menu"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/313/34_context_menu_spell_row-jpg.jpg" width="100%" alt="法術清單右鍵選單 / Alert Row Right-Click Menu"></td>
    </tr>
    <tr>
      <td>主題連動快捷入口：移動模式、主題切換、聯動與診斷<br><em>Quick access to move mode, themes, modules, and diagnostics.</em></td>
      <td>極性、單位範圍、順位、群組歸屬與一鍵加入聯動焦點<br><em>Polarity, unit scope, ordering, groups, and Synergy enrollment.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">11 套主題樣式 (Themes)</th>
      <th align="center">提示音效選單 (Sounds)</th>
      <th align="center">5 國語系選單 (Locales)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/310/31_dropdown_theme-jpg.jpg" width="100%" alt="主題樣式下拉選單 / Theme Dropdown"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/311/32_dropdown_sound-jpg.jpg" width="100%" alt="提示音效下拉選單 / Alert Sound Dropdown"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/312/33_dropdown_locale-jpg.jpg" width="100%" alt="多國語系下拉選單 / Language Dropdown"></td>
    </tr>
    <tr>
      <td>經典、FF7、WinXP/7/10、Borland 等<br><em>11 retro &amp; modern UI palettes.</em></td>
      <td>內建經典提示音＋SharedMedia 擴充<br><em>Built-in alerts plus SharedMedia.</em></td>
      <td>自動偵測與繁／簡／英／韓／俄<br><em>Auto-detect &amp; 5 full locales.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>4. 獨立進階監控模組 (Dedicated Monitoring Modules)</h3>

<table>
  <thead>
    <tr>
      <th align="center">職業資源 (Player Resources)</th>
      <th align="center">角色屬性與吸收量 (Player Stats)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/289/13_player_resource-jpg.jpg" width="100%" alt="職業資源設定 / Player Resources"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/290/14_player_stat-jpg.jpg" width="100%" alt="角色屬性與吸收量 / Player Stats &amp; Absorbs"></td>
    </tr>
    <tr>
      <td>獨立節點、顯示模式、色彩曲線與閾值警戒<br><em>Per-resource bars, color curves, and threshold alerts.</em></td>
      <td>18+ 屬性／Forever 11 校準公式、速度與 5SR 提醒<br><em>Stats, 4-in-1 speeds, absorbs, and Forever 5SR alerts.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">聯動焦點監控 (Synergy Focus)</th>
      <th align="center">隊友定額光環追蹤 (Group Cap Aura)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/291/15_synergy_focus-jpg.jpg" width="100%" alt="聯動焦點監控 / Synergy Focus"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/292/16_group_cap_aura-jpg.jpg" width="100%" alt="隊友定額光環追蹤 / Group Cap Aura Tracking"></td>
    </tr>
    <tr>
      <td>多源配對聚光（角落／側邊／外環／燈號細條）<br><em>Multi-linked focus clusters in 4 visual styles.</em></td>
      <td>追蹤生命之花／癒合禱言／信標等 1~4 定額缺額<br><em>Monitors capped friendly HoTs/shields &amp; missing slots.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">武器臨時附魔 (Weapon Enchants)</th>
      <th align="center">圖騰狀態監控 (Totem Monitor)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/293/17_weapon_enchant-jpg.jpg" width="100%" alt="武器臨時附魔 / Weapon Enchants"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/294/18_totem_panel-jpg.jpg" width="100%" alt="圖騰狀態監控 / Totem Monitor"></td>
    </tr>
    <tr>
      <td>主副手與遠程附魔、框外小圖示與雙重 Tooltip<br><em>Main/Off/Ranged enchants, outer badge &amp; dual tooltips.</em></td>
      <td>火／地／水／風四槽戰鬥安全 HUD 與 15 秒預覽<br><em>Combat-safe Fire/Earth/Water/Air tracker &amp; 15s preview.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>5. 智慧法術庫、群組、Profile 分享與清理工具 (Catalog, Groups, Profile &amp; Cleanup)</h3>

<table>
  <thead>
    <tr>
      <th align="center">全量法術庫與智慧預設 (Spell Catalog)</th>
      <th align="center">群組分類與標籤管理 (Group Manager)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/295/19_spell_catalog-jpg.jpg" width="100%" alt="全量法術庫與智慧預設 / Spell Catalog &amp; Smart Presets"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/296/20_group_manager-jpg.jpg" width="100%" alt="群組分類與標籤管理 / Group &amp; Tag Manager"></td>
    </tr>
    <tr>
      <td>專精樹展開、天賦智慧同步與目標模組指派<br><em>Spec trees, one-click talent sync, and routing.</em></td>
      <td>多對多戰術標籤歸屬與戰鬥情境篩選<br><em>Many-to-many tactical tags and combat filtering.</em></td>
    </tr>
  </tbody>
</table>

<br>

<table>
  <thead>
    <tr>
      <th align="center">職業 Profile 分享 (Profile Export / Share)</th>
      <th align="center">清理無效法術/物品 (Invalid Cleanup)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/300/21_profile_codec_export-jpg.jpg" width="100%" alt="職業 Profile 匯出/分享 / Profile Export"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/301/22_invalid_cleanup-jpg.jpg" width="100%" alt="清理無效法術/物品 / Invalid Alert Cleanup"></td>
    </tr>
    <tr>
      <td><code>EAMAP2:</code> / <code>EAMAP1:</code> 8 分類自選匯出、預覽、合併與取代<br><em>Selective 8-category export, preview, merge, and replace.</em></td>
      <td>兩階段掃描失效／空說明法術並批次安全清除<br><em>Two-stage scanner to safely purge obsolete alerts.</em></td>
    </tr>
  </tbody>
</table>

<hr>

<h3>6. 實戰 HUD 與系統除錯診斷 (In-Game HUD &amp; Diagnostics)</h3>

<p align="center"><img src="https://media.forgecdn.net/attachments/2520/306/27_hud_widgets_showcase-jpg.jpg" width="100%" alt="HUD 實戰模組 2x2 總覽卡 / HUD Widgets 2x2 Showcase Card"></p>
<p align="center"><em>實戰 HUD 模組 2x2 總覽（技能冷卻、職業資源條、斬殺／反斬殺提醒、隊友定額光環） / In-game HUD overview card.</em></p>

<br>

<table>
  <thead>
    <tr>
      <th align="center">除錯與測試診斷中心 (Debug Center)</th>
      <th align="center">流程驗證與開發回灌 (Flow Validation)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/307/28_debug_center-jpg.jpg" width="100%" alt="除錯與測試診斷中心 / Debug &amp; Diagnostics Center"></td>
      <td align="center"><img src="https://media.forgecdn.net/attachments/2520/308/29_flow_test-jpg.jpg" width="100%" alt="流程驗證與開發回灌 / Flow Validation Runner"></td>
    </tr>
    <tr>
      <td>即時後端狀態、DK 符文診斷與報告匯出<br><em>Runtime status, DK rune probe, and report export.</em></td>
      <td>遊戲內自檢測試套件與結構化 JSON 回報<br><em>In-game validation suites and JSON diagnostics.</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>⌨️ 命令列與斜線指令 (Command Line Reference)</h2>
<div class="spoiler">

<p>主入口為 <code>/eam</code> 或 <code>/eventalertmod</code>（不分大小寫）：<br><em>Primary entry is <code>/eam</code> or <code>/eventalertmod</code> (case-insensitive):</em></p>

<table>
  <thead>
    <tr>
      <th align="left">指令 (Command)</th>
      <th align="left">別名 (Alias)</th>
      <th align="left">說明 (Description)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>/eam</code> / <code>/eam opt</code></td>
      <td><code>option</code>, <code>options</code></td>
      <td>開啟 EAM 主設定選單 / <em>Open the main configuration panel.</em></td>
    </tr>
    <tr>
      <td><code>/eam preview</code></td>
      <td>—</td>
      <td>開啟獨立即時效果預覽視窗 / <em>Open standalone OOC live preview.</em></td>
    </tr>
    <tr>
      <td><code>/eam reset</code></td>
      <td><code>resetpos</code>, <code>center</code></td>
      <td>重置主視窗回螢幕中央 / <em>Reset main window to screen center.</em></td>
    </tr>
    <tr>
      <td><code>/eam list</code></td>
      <td>—</td>
      <td>列出目前職業已啟用的監控清單 / <em>Print active monitored lists.</em></td>
    </tr>
    <tr>
      <td><code>/eam add &lt;spellID&gt;</code></td>
      <td><code>add player</code></td>
      <td>新增至自身光環清單 / <em>Add Spell ID to Player Auras.</em></td>
    </tr>
    <tr>
      <td><code>/eam add target [ID]</code></td>
      <td>—</td>
      <td>新增目標光環（省略 ID 開啟手動視窗） / <em>Add Target Aura or open dialog.</em></td>
    </tr>
    <tr>
      <td><code>/eam add cd &lt;spellID&gt;</code></td>
      <td><code>add cooldown</code></td>
      <td>新增至技能冷卻清單 / <em>Add Spell ID to Spell Cooldowns.</em></td>
    </tr>
    <tr>
      <td><code>/eam add item &lt;itemID&gt;</code></td>
      <td><code>add itemcooldown</code></td>
      <td>新增至物品冷卻清單 / <em>Add Item ID to Item Cooldowns.</em></td>
    </tr>
    <tr>
      <td><code>/eam remove &lt;cat&gt; &lt;ID&gt;</code></td>
      <td>—</td>
      <td>移除指定分類之法術或物品 ID / <em>Remove Spell/Item ID from category.</em></td>
    </tr>
    <tr>
      <td><code>/eam lookup &lt;name&gt;</code></td>
      <td><code>/eam l</code>, <code>/eam lf</code></td>
      <td>模糊／精確搜尋法術與 Spell ID / <em>Fuzzy/exact spell ID search.</em></td>
    </tr>
    <tr>
      <td><code>/eam showcast</code></td>
      <td><code>showc</code></td>
      <td>記錄本次登入成功施放的法術 ID / <em>Toggle cast logger for Spell IDs.</em></td>
    </tr>
    <tr>
      <td><code>/eam profile [export|import]</code></td>
      <td>—</td>
      <td>開啟 Profile 匯出／匯入分享面板 / <em>Open Profile Codec sharing panel.</em></td>
    </tr>
    <tr>
      <td><code>/eam enchant [move]</code></td>
      <td><code>weapon</code>, <code>we</code></td>
      <td>武器臨時附魔面板／移動模式 / <em>Weapon Enchant panel / anchor move.</em></td>
    </tr>
    <tr>
      <td><code>/eam totem [move|test]</code></td>
      <td><code>totems</code></td>
      <td>圖騰狀態面板／移動／15 秒預覽 / <em>Totem panel / move / 15s preview.</em></td>
    </tr>
    <tr>
      <td><code>/eam synergy [move|test]</code></td>
      <td><code>focus</code></td>
      <td>聯動焦點面板／移動／15 秒預覽 / <em>Synergy Focus panel / move / preview.</em></td>
    </tr>
    <tr>
      <td><code>/eam execute [move|test]</code></td>
      <td>—</td>
      <td>斬殺／反斬殺錨點或 10 秒預覽 / <em>Execute alert anchor / 10s preview.</em></td>
    </tr>
    <tr>
      <td><code>/eam groupaura [move|test]</code></td>
      <td><code>cap</code></td>
      <td>隊友定額光環面板／移動／15 秒預覽 / <em>Group Cap Aura panel / move / preview.</em></td>
    </tr>
    <tr>
      <td><code>/eam rune</code></td>
      <td><code>runes</code></td>
      <td>DK 6 格符文即時狀態與診斷 / <em>DK 6-slot rune diagnostics.</em></td>
    </tr>
    <tr>
      <td><code>/eam lang &lt;code&gt;</code></td>
      <td>—</td>
      <td>即時切換語系 (<code>auto/zhTW/zhCN/enUS/koKR/ruRU</code>) / <em>Switch locale live.</em></td>
    </tr>
    <tr>
      <td><code>/eam doctor</code> / <code>/eam test</code></td>
      <td><code>validate</code>, <code>debug</code></td>
      <td>執行相容性診斷與遊戲內測試套件 / <em>Run diagnostics and self-tests.</em></td>
    </tr>
    <tr>
      <td><code>/eam help</code></td>
      <td><code>/eam ?</code></td>
      <td>顯示所有斜線指令說明 / <em>List all available slash commands.</em></td>
    </tr>
  </tbody>
</table>

</div>

<hr>

<h2>🖱️ 快速操作指引：滑鼠懸停加入監控 (Quick Add: Hover + Ctrl+Alt)</h2>
<div class="spoiler">

&bull;&nbsp;將滑鼠懸停於自身／目標頭像光環，或快捷列上的技能／巨集／物品。<br><em>Hover over any aura on Player/Target frames, or any spell, macro, or item on your Action Bars.</em><br><br>
&bull;&nbsp;同時按下 <strong><code>Ctrl + Alt</code></strong> 鍵。<br><em>Press <strong><code>Ctrl + Alt</code></strong> on your keyboard.</em><br><br>
&bull;&nbsp;在彈出視窗中一鍵指派至自身光環、目標光環、跨職業光環、技能冷卻、地面效果或物品冷卻清單。<br><em>Assign it to Player, Target, Cross-Class, Spell CD, Ground Effect, or Item CD in one click.</em><br><br>

</div>

<hr>

<h2>📦 安裝說明 (Installation)</h2>
<div class="spoiler">

&bull;&nbsp;自 CurseForge 或 <a href="https://github.com/ziyuefan/EventAlertModRemake/releases">GitHub Releases</a> 下載最新 <code>EventAlertMod_MN_*.zip</code>。<br><em>Download the latest <code>EventAlertMod_MN_*.zip</code> from CurseForge or GitHub Releases.</em><br><br>
&bull;&nbsp;正式服路徑：<code>World of Warcraft\_retail_\Interface\AddOns\EventAlertMod</code><br><em>Retail path: <code>World of Warcraft\_retail_\Interface\AddOns\EventAlertMod</code></em><br><br>
&bull;&nbsp;永恆／無限服路徑：<code>World of Warcraft\_forever_\Interface\AddOns\EventAlertMod</code>（繁中「永恆」／簡中「無限」）<br><em>Forever path (1.60.1): <code>World of Warcraft\_forever_\Interface\AddOns\EventAlertMod</code></em><br><br>
&bull;&nbsp;於角色選擇畫面「插件」清單確認已勾選啟用 <code>EventAlertMod</code>。<br><em>Enable <code>EventAlertMod</code> in the AddOns list on the Character Select screen.</em><br><br>

</div>

<hr>

<h2>📜 版本更新歷史 (Changelog History)</h2>

<p>📖 <strong>完整逐版更新紀錄 / Full Changelog</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/changelog.html">GitHub Pages Changelog</a> ｜ <a href="https://github.com/ziyuefan/EventAlertModRemake/blob/main/changelog.txt">GitHub changelog.txt</a></p>

<h4>🌟 [Retail 12.1.7 &amp; Forever 1.60.1 Alpha 9.2] - 2026.12.28</h4>
<div class="spoiler">

&bull;&nbsp;<strong>主題連動右鍵選單系統</strong>：自建 <code>ContextMenu</code> 引擎同步 11 套主題配色，覆蓋清單列、小地圖、屬性／資源列、群組管理、主設定分類、法術庫樹節點與移動錨點 <code>Shift+右鍵</code>；全程戰鬥安全停用並具 5 閘門物品名稱補載。<br><em>Themed right-click menus synced to all 11 UI themes across 8 major targets with combat safety and 5-gate cancelable item-name hydration.</em><br><br>
&bull;&nbsp;<strong>聯動焦點監控 (<code>SynergyFocus</code>)</strong>：支援 9 大來源（光環、技能 CD、物品 CD、武器附魔、圖騰、資源、屬性、姿態、目標血量）、每組 0~4 項自由增刪與角落／側邊／外環／燈號細條 4 種顯示模式（<code>/eam synergy</code>）。<br><em>Clusters up to 9 sources with 0-4 editable linked entries across 4 visual modes (<code>/eam synergy</code>).</em><br><br>
&bull;&nbsp;<strong>隊友定額光環追蹤 (<code>GroupCapAura</code>)</strong>：鎖定生命之花、癒合禱言、信標、大地之盾等 1~4 定額光環缺額提醒（<code>/eam groupaura</code>），內建雙版本職業預設與 15 秒預覽。<br><em>Tracks capped friendly HoTs/shields (1-4 slots) with missing-target highlights and 15s preview (<code>/eam groupaura</code>).</em><br><br>
&bull;&nbsp;<strong>斬殺／反斬殺提醒與雙軌姿態服務</strong>：Tab 5 與 <code>/eam execute</code> 採用原生 Step Curve 安全偵測高低血量區間（圖示＋全螢幕閃爍＋聯動來源）；新增 <code>StanceService</code> 解決 Forever 1.60.1 部分姿態無光環限制。<br><em>Secret-safe Step Curve Execute/Reverse Execute alerts (<code>/eam execute</code>) plus dual-track <code>StanceService</code> for Forever stances without auras.</em><br><br>
&bull;&nbsp;<strong>單位對象篩選 (<code>unitScope</code>)、無效清理與 <code>Ctrl+Alt</code> 強化</strong>：自身光環支援「僅玩家／僅寵物／玩家及寵物 [預設]」；清單新增「清理無效」工具；<code>Ctrl+Alt</code> 支援跨職業光環且新加入光環預設取消「僅顯示玩家施放」；整合原生 <code>/console tooltipShowAuraCasterNames 1</code>（戰鬥遞延安全切換）。<br><em>Adds <code>unitScope</code>, two-stage Invalid Alert Cleanup, cross-class quick-add with unchecked caster-only default, and native <code>tooltipShowAuraCasterNames</code> CVar integration.</em><br><br>
&bull;&nbsp;<strong>雙版本法術庫更新與 Showcase 展示截圖攝影棚</strong>：Retail 12.1.7 納入 DH 噬滅者 (<code>1480</code>) 並排除 <code>1229376</code>，Forever 改由 <code>ForeverCatalog</code> 獨立供應；新增 <code>/eam showcase</code> 9 場景無重疊攝影棚、8px 洋紅裁切框與 1.30s 自動連拍。<br><em>Adds DH Devourer (1480) on Retail and dedicated Forever catalogs, plus the 9-scene Showcase Studio (<code>/eam showcase</code>) with +8px crop guides.</em><br><br>
&bull;&nbsp;<strong>Profile 分享修復與穩定性加固</strong>：全面翻新 <code>ProfileCodecPanel</code>（深色捲動框、滾輪、清空鈕與底部對齊），修復空字串／髒欄位匯出、<code>EAM.UI.Renderer</code> 路由、資源取代保留 <code>schema</code>/數值 <code>specs</code>、<code>Util.compressString</code> 參數相容、<code>openConditionsFrame</code> 偶發 nil 錯誤與 Showcase 退出按鈕失效／<code>S8</code> 分頁重複問題；5 語系同步新增逾 200 組詞條。<br><em>Overhauled <code>ProfileCodecPanel</code> and repaired the full export/import pipeline, fixed <code>openConditionsFrame</code> nil call, fixed post-exit unclickable buttons in Showcase Studio, and synced 200+ strings across 5 locales.</em><br><br>

</div>

<h4>🌟 [Retail 12.1.7 &amp; Forever 1.60.1 Alpha 9.1] - 2026.12.25</h4>
<div class="spoiler">

&bull;&nbsp;<strong>正式服 12.1.7 (<code>120107</code>) 支援</strong>：保留 Forever 1.60.1 (<code>16001</code>) 雙引擎；強化武器附魔原生採樣安全守衛與即時版本偵測。<br><em>Added Retail 12.1.7 (<code>120107</code>) TOC compatibility while preserving Forever 1.60.1 (<code>16001</code>); hardened shared weapon enchant sampling.</em><br><br>
&bull;&nbsp;<strong>自身減益預渲染原生群組與極性切換</strong>：脫戰預建 8~10 顆原生減益槽位，提供 5 種篩選模式與獨立換行；條件視窗新增光環極性切換（預設／<code>HELPFUL</code>／<code>HARMFUL</code>）與 Profile 同步。<br><em>Pre-rendered 8-10 native Self Debuff slots with 5-mode filtering, plus per-alert polarity cycling and ProfileCodec support.</em><br><br>
&bull;&nbsp;<strong>獨立光環／冷卻陰影、掃描指針開關與調色盤</strong>：Tab 4 拆分兩組獨立倒數陰影開關，新增掃描指針開關與顏色調色盤（支援 0% 陰影純指針模式）。<br><em>Split Aura/Cooldown Swipe toggles on Tab 4 and added Cooldown Edge toggle + color picker (supports 0% swipe edge-only mode).</em><br><br>
&bull;&nbsp;<strong>目標光環施法者名稱開關 (<code>showCasterName</code>)</strong>：Tab 3 新增預設關閉之顯示開關，減少目標 Debuff 圖示干擾。<br><em>Added "Show Target Aura Caster Name" toggle (off by default) on Tab 3.</em><br><br>
&bull;&nbsp;<strong>主設定載入修復與 Forever 校準</strong>：修正 Lua 5.1 200 區域變數上限錯誤；補齊永恆 1.60.1 團本 Debuff 等級家族、獵人遠程攻強／攻速／箭袋加速／三系最大致命計算與 5 語系 27 組新詞條。<br><em>Fixed Lua 5.1 200-local limit in <code>Options.lua</code>; expanded Forever raid debuff rank families, Hunter ranged stats/quiver haste/crit formulas, and 27 localized keys across 5 locales.</em><br><br>

</div>

<h4>🌟 [Retail 12.1.5 &amp; Forever 1.60.1 Alpha 9.0] - 2026.11.16</h4>
<div class="spoiler">

&bull;&nbsp;<strong>獨立圖騰狀態監控 (<code>TotemService</code>)</strong>：預建火／地／水／風 4 槽位戰鬥安全 HUD、到期高亮、30 秒節流音效與 15 秒模擬預覽。<br><em>Decoupled combat-safe Fire/Earth/Water/Air tracker with expiring glow, audio throttle, and 15s preview.</em><br><br>
&bull;&nbsp;<strong>獨立武器臨時附魔 (<code>WeaponEnchantService</code>)</strong>：追蹤主副手與遠程 (16/17/18) 附魔，支援框外小圖示防遮擋與並排雙重 Tooltip。<br><em>Tracks slots 16/17/18 with outer glow-safe corner badge and side-by-side Dual Tooltips.</em><br><br>
&bull;&nbsp;<strong>Forever 11 大屬性知識引擎與 5SR 提醒</strong>：校準力量／敏捷／耐力／智力／精神／AP／暴擊／440 防禦免暴／護甲 75% 上限與原生 Tooltip；擴充法力屬性、精神 5 秒回魔 (5SR) 三態警示與全螢幕藍色泛光。<br><em>Calibrated 11 Forever attribute formulas with GameTooltips, plus Mana &amp; Spirit 5SR three-state alerts and soft blue vignette glow.</em><br><br>
&bull;&nbsp;<strong>光環脫戰自動隱藏與體驗優化</strong>：全域開關與單技能三態覆寫；冷卻陰影預設透明度降為 50%；永恆服資源面板純淨化並自動索引法術等級。<br><em>Added global/tri-state OOC aura hiding, 50% default swipe alpha, clean Forever resource filtering, and automatic spell-rank indexing.</em><br><br>

</div>

<h4>🌟 [Alpha 8.9 ~ Alpha 8.0] - 2026.08 ~ 2026.11 (雙版本與核心架構里程碑)</h4>
<div class="spoiler">

&bull;&nbsp;<strong>Alpha 8.9</strong>：單一 TOC 統一 Retail 12.1.5 與 Forever 1.60.1；Forever 法術等級、五大抗性與 5SR 監控；Retail 12.1.5 原生光環雙條、Pandemic 動畫、動態資源格數、<code>TimedSignalMap</code> 與 <code>EAMAP2:</code> Deflate 壓縮。<br><em>Unified dual-flavor TOC, Forever ranks/resistances/5SR, Retail 12.1.5 dual bars/Pandemic/segments, <code>TimedSignalMap</code>, and <code>EAMAP2:</code> compression.</em><br><br>
&bull;&nbsp;<strong>Alpha 8.8 ~ 8.5</strong>：12.1.5 C++ 加速、地面多組秒數、資源獨立拖曳、零分配佇列 (+15.1% FPS)、<code>PreviewPanel</code>、11 套主題與原生 <code>CurveObject</code> 曲線架構。<br><em>C++ accelerators, ground duration groups, zero-alloc queue (+15.1% FPS), <code>PreviewPanel</code>, 11 themes, and native <code>CurveObject</code> pipelines.</em><br><br>
&bull;&nbsp;<strong>Alpha 8.4 ~ 8.0</strong>：2D 矩陣折行、5 語系全量法術庫與戰術群組、<code>LibSharedMedia-3.0</code> 熱套用、雙軌護盾吸收量與單項屬性獨立拖曳。<br><em>2D grids, 5-locale spell catalog &amp; groups, <code>LibSharedMedia-3.0</code>, dual absorb tracking, and independent per-stat dragging.</em><br><br>

</div>

<h4>⚡ [Alpha 7.9 ~ Alpha 1.0 &amp; 經典版摘要] - 2020 ~ 2026</h4>
<div class="spoiler">

&bull;&nbsp;<strong>Alpha 7.9 ~ 7.0</strong>：全控制項 Tooltip、18 項角色屬性與御空術速度、自訂圖示、奶牛頭預覽、進戰紅框閃爍、三級側窗吸附與 17 資源／DK 6 格符文條。<br><em>Full UI tooltips, 18 stats &amp; Skyriding, custom icons, Polymorph: Cow anchors, CombatFlash, 3-tier docking, and 17 resources/DK runes.</em><br><br>
&bull;&nbsp;<strong>Alpha 6 ~ 1</strong>：確認施放冷卻啟用、匿名目標光環診斷、<code>EAMAP1:</code> Base64 編解碼、<code>Ctrl+Alt</code> 快捷加入與事件驅動 State Pools。<br><em>Confirmed-cast CDs, anonymous target aura probes, <code>EAMAP1:</code>, <code>Ctrl+Alt</code> quick-add, and event-driven State Pools.</em><br><br>
&bull;&nbsp;<strong>2020 ~ 2026 歷史版本</strong>：Retail 12.0.7 多語專精、<code>ruRU</code> 俄語、<code>C_Timer</code> 重構、喚能師龍能與 SL 職業能量高亮。<br><em>12.0.7 localization, <code>ruRU</code>, <code>C_Timer</code> migration, Evoker Essence, and SL class power highlights.</em><br><br>

</div>

<hr>

<h2>📌 相容性與支援邊界 (Compatibility &amp; Support Boundaries)</h2>
<div class="spoiler">

<strong>支援環境 (Supported Clients)</strong>：<br><br>
&bull;&nbsp;World of Warcraft: Retail 12.1.7+ (<code>120107</code>) / 12.1.5 (<code>120105</code>) / 12.1.0 (<code>120100</code>) / 12.0.7 (<code>120007</code>)<br><br>
&bull;&nbsp;World of Warcraft: Forever 1.60.1+ (<code>16001</code>，繁中「永恆」／簡中「無限」)<br><br>
<strong>不支援環境 (Unsupported Clients)</strong>：<br><br>
&bull;&nbsp;傳統懷舊服全系列（Classic Era、MoP Classic、TBC Classic、Wrath Classic 等）不在本專案支援範圍。<br><em>Legacy Classic realms (Classic Era, MoP, Cataclysm, WotLK, TBC) are not supported.</em><br><br>

</div>

<hr>

<h2>🌐 說明文件與相關連結 (Documentation &amp; Links)</h2>
<div class="spoiler">

📖 <strong>GitHub Pages 說明文件 / Documentation Hub</strong>：<a href="https://ziyuefan.github.io/EventAlertModRemake/">https://ziyuefan.github.io/EventAlertModRemake/</a><br><br>
📦 <strong>GitHub 原始碼與 Release / Source &amp; Releases</strong>：<a href="https://github.com/ziyuefan/EventAlertModRemake">https://github.com/ziyuefan/EventAlertModRemake</a><br><br>
📜 <strong>CurseForge 專案頁面 / CurseForge Page</strong>：<a href="https://www.curseforge.com/wow/addons/eventalertmod">https://www.curseforge.com/wow/addons/eventalertmod</a><br><br>
💬 <strong>WoWInterface 鏡像頁面 / WoWInterface Mirror</strong>：<a href="https://www.wowinterface.com/downloads/info26550-EventAlertMod.html">https://www.wowinterface.com/downloads/info26550-EventAlertMod.html</a><br><br>

</div>
