# EventAlertMod Retail 12.1.7 & Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) (EAM)

[![GitHub](https://img.shields.io/badge/source-GitHub-181717)](https://github.com/ziyuefan/EventAlertModRemake)
[![Docs](https://img.shields.io/badge/docs-GitHub%20Pages-blueviolet)](https://ziyuefan.github.io/EventAlertModRemake/)
[![Release](https://img.shields.io/badge/release-Alpha%209.2-orange)](https://github.com/ziyuefan/EventAlertModRemake/releases)
[![Retail](https://img.shields.io/badge/WoW-Retail%2012.1.7%20%7C%20Forever%201.60.1-blue)](https://github.com/ziyuefan/EventAlertModRemake)
[![Interface](https://img.shields.io/badge/Interface-120007%20%7C%20120100%20%7C%20120105%20%7C%20120107%20%7C%2016001-brightgreen)](https://github.com/ziyuefan/EventAlertModRemake)

> 🚀 **Ultra-lightweight, zero-taint, pure event-driven spell monitoring and combat alert AddOn built specifically for World of Warcraft: Retail (12.1.7 / 12.1.5 / 12.1 / 12.0+) and Forever (1.60.1)!**
>
> 🌐 **Official Online Documentation & Navigation Hub**: [https://ziyuefan.github.io/EventAlertModRemake/](https://ziyuefan.github.io/EventAlertModRemake/)

---

## 🌟 Why Choose Modern EventAlertMod (EAM)? (Four Core Architectural Advantages)

| Traditional Spell Alerts / Heavy AddOns | Modern Remake EventAlertMod (EAM) |
| :--- | :--- |
| ⚠️ **Heavy resource drain**: Massive background OnUpdate polling, high memory consumption, combat frame drops. | ⚡ **Ultra-lightweight & zero burden**: Pure event-driven architecture with zero-allocation State Pools, eliminating GC memory spikes. |
| ❌ **Vulnerable to combat taint**: 12.0+ Secret Values frequently cause yellow Lua errors or broken frames in combat. | 🛡️ **Blizzard 12.0+ Secret Protection**: Direct native C-Level `StatusBar:SetValue` throughput, 100% immune to Lua taint. |
| 🔄 **Tedious setup & string imports**: Requires searching online for WeakAura strings or complex custom scripting. | 🎯 **Intuitive one-second monitor**: Hover over any spell, aura, or item and press **`Ctrl + Alt`** to instantly add to monitor. |
| 🐢 **Inaccurate flight speed**: Traditional addons fail to read 10.0+ / 11.0+ / 12.0+ Dragonriding dynamic gliding velocity. | 🏃 **Industry-first 4-in-1 Velocity**: Dedicated integration with `C_PlayerInfo.GetGlidingInfo()` supporting **830%~1400%** dynamic speed! |

---

## ✨ 13 Independent Alert Modules

EAM features 13 completely decoupled, independently positioned, and freely draggable alert modules:

1. 🔮 **Player Buff / Debuff**: Self buffs & debuffs with stack counts, remaining shield absorb amount, high-precision timers, and Global + Per-Spell tri-state "Hide Auras Outside Combat".
2. 🎯 **Target Buff / Debuff**: Precise tracking of target auras, CC, and debuff states with out-of-combat visibility control.
3. ⚔️ **Cross-Class / Target Cast**: Key enemy burst cooldowns and crucial friendly buffs with out-of-combat visibility control.
4. ⏳ **Spell Cooldown**: Zero-Alpha (Alpha=0) persistent pre-anchored mode with 0.00ms layout latency; supports Radial Ring Mode & outer linear bars (`TOP/BOTTOM/LEFT/RIGHT`), custom reordering (drag & drop, up/down), and desaturated placeholder masks.
5. 🎒 **Item Cooldown**: Trinkets, on-use equipment, and consumables monitoring; fully supports dual-track monitoring (19 equipment slots & item IDs), 3-tier robust cooldown fallback, and real-time gear swap synchronization.
6. 🌋 **Ground Effect**: Aura-less ground AoE spells (Death and Decay, Defile, Frozen Orb, Anti-Magic Zone) with Base/Override talent family matching.
7. ⚡ **Player Resource**: All 13 classes, 40 specs, and 17 resource types in Retail 12.1.5, plus filtered classic 60-level player resources in Forever 1.60.1 (zhTW: 永恆 / zhCN: 无限) (Mana, Rage, Energy, and 5 Combo Points; Pet Happiness handled in Player Stats).
8. 📊 **Player Stats & Absorbs**: Per-class customizable profiles with 18+ core stats in Retail, plus Forever 1.60.1 classic stat tracking (Five Magic Resistances, 11 calibrated stats with native GameTooltip knowledge formulas such as `14 AP = 1 DPS`, `440` Defense boss crit immunity, `75%` Armor mitigation cap, `+33%` sit/sleep regen; `mana` & Spirit 5SR three-state alerts + `EAM_SpiritActiveGlowFrame` continuous soft blue screen vignette; Pet Happiness/Loyalty, Ranged Ammo Status).
9. 🗡️ **Weapon Enchant**: Dedicated `WeaponEnchantService` and standalone `WeaponEnchantPanel` (`/eam enchant`), prioritizing `C_PaperDollInfo.GetTemporaryEnchantmentInfo` and Forever `C_Item.GetWeaponEnchantInfo` (with `GetWeaponEnchantInfo()` fallback) for Main Hand (`Slot 16`), Off Hand (`Slot 17`), and Ranged (`Slot 18`) enchants; features outer-frame sub-icon badge (`badgeOutside`, raised above `LibButtonGlow`), side-by-side Equipped Weapon & Enchant Spell Dual Tooltips, missing/expiring glow & audio alerts, and standalone HUD mover mode.
10. 🗿 **Totem Status Monitor**: Dedicated `TotemService` and standalone `TotemPanel` (`/eam totem`) with pre-warmed combat-safe slot frames (`Slot 1..4` Fire/Earth/Water/Air), full 12.x `DurationObject` & Forever `GetTotemInfo` support, per-element toggles, active/expiring glow, audio alerts, native `SetTotem` tooltips, and a 15s test preview (`/eam totem test`).
11. 🔗 **Synergy Focus**: Pairs up to 9 sources (self/target auras, spell/item CDs, weapon enchants, totems, resources, stats, stances, target health) with 0–4 editable linked items across 4 visual modes (Corner Badge, Side Wing, Outer Ring, Indicator Bar), supporting `/eam synergy [move|test]` and right-click enrollment.
12. 🛡️ **Group Cap Aura Tracker**: Tracks key friendly HoTs/shields capped at 1–4 targets (Lifebloom, Prayer of Mending, Beacon, Earth Shield) with dual-flavor class presets, missing-target highlights, and `/eam groupaura [move|test]`.
13. ⚔️ **Execute & Reverse Execute Alerts**: Secret-safe native Step Curve target health threshold detection with standalone icons, fullscreen flash warnings, Synergy Focus linking, and `/eam execute [move|test]`.

---

## 🎨 Modern Visuals & Streamlined Experience

- 📖 **Next-Gen Master Spell Catalog & Intelligent Presets**: Built-in 5-language offline database (4,463 core spells & 466 auras) with collapsible spec trees, one-click talent book auto-sync, target module redirection (cooldowns/auras/ground), and native GameTooltip hovering.
- 🏷️ **Multi-dimensional Tactical Groups & Tag Management**: Many-to-many tag associations, 4 built-in tactical groups (Burst, Mitigation, CC/Interrupt, Ground AoE) + custom groups, secondary docking manager panel, combat-only filters, and multi-select group dropdown in spell conditions.
- 🎵 **Full LibSharedMedia-3.0 (SharedMedia) Ecosystem Integration**: Dynamic runtime discovery of third-party sounds, fonts, and borders (`ensureLSM`), adaptive scrollable dropdowns with mouse wheel support, and zero-delay global font hot-swapping (no `/reload` needed).
- 🐮 **Classic Cow Head Anchor Preview**: Displays classic cow head icons (`Spell_Nature_Polymorph_Cow`) to preview all 8 core alert frame positions during layout configuration (plus standalone `/eam enchant` HUD positioning).
- 🖼️ **Custom Icon Override Across All Modules**: Enter any official FileDataID (e.g. `132307`) or texture path to override default icons, with live texture preview box and Wago.tools lookup reference.
- 💀 **Death Knight Runes Dashboard**: Dynamic spec-specific rune textures with 6 micro charge bars (0%..100% smooth animation) and `/eam rune` slot diagnostics.
- ⚡ **60fps Real-Time Live Preview**: Adjust sizes, spacing, opacity, cooldown swipes, text sizes, and positions with immediate 60fps dynamic UI response out of combat.
- 💬 **Comprehensive Hover Tooltips**: Intuitive, clear tooltips on all buttons, checkboxes, sliders, edit boxes, and menus.
- 🎨 **11 Themed Visual Styles**: Warcraft Classic (default), Borland Blue/Yellow, DOS CRT Retro Green, Obsidian Black, Cyberpunk, and more.
- 🚨 **In-Combat Fullscreen Red Edge Flash**: Fullscreen combat entry and low-health warning flash animations with instant preview button.
- 📦 **Cross-Character Profile Sharing**: Export and import settings across 8 selective categories using standard EAMAP1 Base64/JSON strings with strict whitelist validation.
- 🌐 **Comprehensive Multi-Language Support**: Traditional Chinese (`zhTW`), Simplified Chinese (`zhCN`), English (`enUS`), Korean (`koKR`), and Russian (`ruRU`).

---

## 📸 Feature & UI Showcase

<img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/27_hud_widgets_showcase.jpg" width="100%" alt="HUD Widgets 2x2 Showcase Card" />

### 1. Core UI & Live Preview

| Main Options Panel | Monitored Alert List |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/01_main_options.jpg" width="100%" alt="Main Options Panel" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/02_spell_list.jpg" width="100%" alt="Monitored Alert List" /> |
| 11 themes, sound/locale menus, aura backend switch & shortcuts to all 13 modules | Search, spec filter, right-click menus, batch entry & invalid alert cleanup |

| Spell Conditions | Live Preview Window |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/03_spell_conditions.jpg" width="100%" alt="Spell Conditions" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/04_live_preview.jpg" width="100%" alt="Live Preview Window" /> |
| Stack/glow/red-timer limits, short names, aura polarity & `unitScope` overrides | Test glows, cooldown swipes, resource bars & stats without entering combat |

---

### 2. Global Settings - 5 Tabs

| General | Layout | Fonts & Text |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/05_settings_t1_general.jpg" width="100%" alt="Settings - General" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/06_settings_t2_layout.jpg" width="100%" alt="Settings - Layout" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/07_settings_t3_text.jpg" width="100%" alt="Settings - Fonts & Text" /> |
| Global toggles, OOC hide & native performance | Icon sizing, border color, growth direction & charges | SharedMedia live font swap & caster name toggle |

| Cooldown & Charges | Visuals & Alerts |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/08_settings_t4_cooldown.jpg" width="100%" alt="Settings - Cooldown & Charges" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/09_settings_t5_fx.jpg" width="100%" alt="Settings - Visuals & Alerts" /> |
| Independent aura/CD swipe toggles, needle & color picker | Combat flash, low-HP pulse & execute/reverse-execute thresholds |

---

### 3. Themed Menus, Dropdowns & System

| Module Toggles | About EventAlertMod | Tooltip Quick-Add Popup |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/10_module_toggles.jpg" width="100%" alt="Module Toggles" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/11_about_panel.jpg" width="100%" alt="About EventAlertMod" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/30_tooltip_popup.jpg" width="100%" alt="Tooltip Quick-Add Popup" /> |
| Independent event listeners for each alert module | Live client patch version, API baseline & project links | Hover + `Ctrl + Alt` to add auras, CDs & cross-class alerts |

| Minimap Context Menu | Alert Row Right-Click Menu | Theme Dropdown (11 Themes) |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/12_minimap_context_menu.jpg" width="100%" alt="Minimap Context Menu" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/34_context_menu_spell_row.jpg" width="100%" alt="Alert Row Right-Click Menu" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/31_dropdown_theme.jpg" width="100%" alt="Theme Dropdown" /> |
| Theme-synced quick launcher & module toggles | One-click conditions, Synergy Focus link & management | Classic, FF7, WinXP, Win7, DOS CRT & more (11 themes) |

| Alert Sound Dropdown | Language Dropdown (5 Locales) |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/32_dropdown_sound.jpg" width="100%" alt="Alert Sound Dropdown" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/33_dropdown_locale.jpg" width="100%" alt="Language Dropdown" /> |
| Built-in classic sounds plus SharedMedia third-party packs | Auto-detect plus `zhTW`, `zhCN`, `enUS`, `koKR`, and `ruRU` |

---

### 4. Dedicated Monitoring Modules

| Player Resources | Player Stats & Absorbs | Synergy Focus |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/13_player_resource.jpg" width="100%" alt="Player Resources" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/14_player_stat.jpg" width="100%" alt="Player Stats & Absorbs" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/15_synergy_focus.jpg" width="100%" alt="Synergy Focus" /> |
| Dual-flavor resource topology, segments & gradient alerts | 18+ stats, resistances, 5SR regen & 4-in-1 skyriding speed | 9 source types, 4 visual modes & focused grouping |

| Group Cap Aura Tracking | Weapon Enchants | Totem Monitor |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/16_group_cap_aura.jpg" width="100%" alt="Group Cap Aura Tracking" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/17_weapon_enchant.jpg" width="100%" alt="Weapon Enchants" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/18_totem_panel.jpg" width="100%" alt="Totem Monitor" /> |
| Tracks Lifebloom, Prayer of Mending, Beacon & missing stacks | Main/Off/Ranged enchants, outer badge & dual tooltips | Fire/Earth/Water/Air combat-safe slots, glow & 15s preview |

---

### 5. Catalog, Groups, Profile & Cleanup

| Spell Catalog & Smart Presets | Group & Tag Manager |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/19_spell_catalog.jpg" width="100%" alt="Spell Catalog & Smart Presets" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/20_group_manager.jpg" width="100%" alt="Group & Tag Manager" /> |
| Dual-flavor spec trees, smart talent sync & hover tooltips | Many-to-many tactical groups (Burst/Mitigation/CC/Ground) & tags |

| Profile Export / Share | Invalid Alert Cleanup |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/21_profile_codec_export.jpg" width="100%" alt="Profile Export / Share" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/22_invalid_cleanup.jpg" width="100%" alt="Invalid Alert Cleanup" /> |
| 8 selective categories, `EAMAP2` compression & `EAMAP1` compat | Two-stage scanner removing empty-description or invalid IDs |

---

### 6. In-Game HUD & Diagnostics

| HUD Widgets 2x2 Showcase Card | Debug & Diagnostics Center | Flow Validation Runner |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/27_hud_widgets_showcase.jpg" width="100%" alt="HUD Widgets 2x2 Showcase Card" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/28_debug_center.jpg" width="100%" alt="Debug & Diagnostics Center" /> | <img src="https://raw.githubusercontent.com/ziyuefan/EventAlertModRemake/main/.AI/ScreenShot/29_flow_test.jpg" width="100%" alt="Flow Validation Runner" /> |
| Cooldowns, resource bar, execute alert & group cap auras | One-click AI debug export, runtime state & engine metrics | In-game automated flow validation & structured reports |

---

## ⌨️ Command Line Reference

EAM provides a rich suite of slash commands via `/eam` or `/eventalertmod` (case-insensitive):

| Command | Aliases | Description |
| :--- | :--- | :--- |
| `/eam` or `/eam opt` | `/eam option`, `/eam options` | Open EAM Main Options menu |
| `/eam reset` | `/eam resetpos`, `/eam center` | **Reset main window to the center of the screen** (fixes windows dragged offscreen) |
| `/eam list` | None | Print monitored alerts for current class (Self, Target, Cooldown, Item, Ground) |
| `/eam add <spellID>` | `/eam add player <spellID>` | Add specified Spell ID to "Player Buff/Debuff" monitor list |
| `/eam add target [spellID]` | None | Add to "Target Buff/Debuff" monitor; opens manual entry if ID omitted |
| `/eam add cd <spellID>` | `/eam add cooldown <spellID>` | Add specified Spell ID to "Spell Cooldown" monitor list |
| `/eam add item <itemID>` | `/eam add itemcooldown <itemID>` | Add specified Item ID to "Item Cooldown" monitor list |
| `/eam remove <spellID>` | `/eam remove <player\|target\|cd\|item> <ID>` | Remove spell or item ID from specified monitor category |
| `/eam lookup <name>` | `/eam l <name>` | Fuzzy search candidate spells and Spell IDs for current class |
| `/eam lookupfull <fullName>` | `/eam lf <fullName>` | Exact search candidate spells and Spell IDs for current class |
| `/eam showcast` | `/eam showc` | Start/stop logging spells cast successfully during current session |
| `/eam profile` | `/eam profile export`, `/eam profile import` | Open Profile Export/Import and string sharing panel |
| `/eam enchant` | `/eam weapon`, `/eam we` | Open Weapon Enchant panel (append `move` to toggle anchor) |
| `/eam totem` | `/eam totems [move/test]` | Open Totem Monitor panel (`move` anchor / `test` 15s preview) |
| `/eam synergy` | `/eam synergy [move/test]` | Open Synergy Focus panel (`move` anchor / `test` preview) |
| `/eam groupaura` | `/eam groupaura [move/test]` | Open Group Cap Aura panel (`move` anchor / `test` 15s preview) |
| `/eam execute` | `/eam execute [move/test]` | Open Execute / Reverse Execute settings (`move` anchor / `test` preview) |
| `/eam showcase` | `/eam showcase [scene]` | Launch fullscreen Showcase Studio (9 scenes + crop guides) |
| `/eam rune` | `/eam runes`, `/eam probe rune` | Open Death Knight 6-slot rune dashboard, charge status & diagnostic JSON |
| `/eam unitpower background <KEY>` | None | Mark background resource missing event, triggering 0.5s demand-driven sampler |
| `/eam doctor` | `/eam validate` | Run client API boundary and environment diagnostic report |
| `/eam test [suite]` | `/eam test live` | Open in-game flow test panel or run specified suite (`quick/core/boundary/aura121/all/live`) |
| `/eam debug` | `/eam export` | Open system status and compact AI debug report export window |
| `/eam debug ground <spellID>` | None | Test and debug ground effect tooltip duration parsing for a spell |
| `/eam show` / `/eam showtarget` | `/eam shows`, `/eam showt` | Display Retail 12.1 safe aura monitoring guide (hover + Ctrl+Alt) |
| `/eam help` | `/eam ?` | Print all available slash commands |

---

## 🖱️ Quick Add via Mouse Hover (`Ctrl + Alt`)

In-game, you never need to manually look up Spell IDs:
1. Hover your mouse over any aura icon on player/target unit frames, or action bar buttons/macros/items.
2. Press **`Ctrl + Alt`** simultaneously.
3. The EAM Quick Add dialog pops up immediately, letting you add it to Player Buff, Target Buff, Spell Cooldown, or Item Cooldown with a single click!

---

## 📦 Installation

1. Visit [GitHub Releases](https://github.com/ziyuefan/EventAlertModRemake/releases) and download the latest `EventAlertMod_MN_*.zip`.
2. Extract the archive and place the `EventAlertMod` folder into your World of Warcraft directory:
   - Retail Path: `World of Warcraft\_retail_\Interface\AddOns\EventAlertMod`
   - Forever Path: `World of Warcraft\_forever_\Interface\AddOns\EventAlertMod`
3. Launch World of Warcraft. On the Character Selection screen, verify that `EventAlertMod` is checked in the "AddOns" menu.

---

## 📜 Version History (CHANGELOG.TXT)

<details open markdown="1">
<summary><b>🔥 Retail 12.1.7 & Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Redux & Alpha Series Highlights (Click to Expand/Collapse)</b></summary>

### 🌟 [Retail 12.1.7 & Forever 1.60.1 Alpha 9.2] - 2026.12.28
- **Themed Right-Click Context Menus (`ContextMenu` & `ContextMenuBuilders`) [Shared]**:
  - Custom menus synced to all 11 UI themes across 8 targets (alert rows, minimap quick menu, stats/resources, group manager, main categories, spell catalog tree nodes, and Shift+Right-Click on movers), fully combat-safe with 5-gate cancelable item-name hydration.
- **Dedicated Synergy Focus Module (`SynergyFocusService` & `SynergyFocusPanel`) [Shared]**:
  - Pairs up to 9 sources (auras, spell/item CDs, weapon enchants, totems, resources, stats, stances, target health) with 0–4 editable linked entries across 4 visual modes (Corner Badge, Side Wing, Outer Ring, Indicator Bar), `/eam synergy [move|test]`, and right-click enrollment.
- **Group Cap Aura Tracker (`GroupCapAuraService` & `GroupCapAuraPanel`) [Shared]**:
  - Tracks key friendly HoTs/shields capped at 1–4 targets (Lifebloom, Prayer of Mending, Beacon, Earth Shield) with dual-flavor presets, missing-target highlights, 15s preview, and `/eam groupaura [move|test]`.
- **Execute & Reverse Execute Three-Track Alerts (`ExecuteAlertService`) [Shared]**:
  - Secret-safe native Step Curve threshold detection on Tab 5 and `/eam execute [move|test]` with standalone icons, fullscreen flash warnings, and Synergy Focus linking.
- **Dual-Track Stance Service (`StanceService`) & Player Aura `unitScope`**:
  - Works around Forever 1.60.1 stances without auras; adds 3-way Player Aura scope filtering (Player Only / Pet Only / Player & Pet [default]) across both backends and Profile sharing.
- **Invalid Alert Cleanup, Ctrl+Alt Cross-Class Add & Native Caster Name CVar**:
  - Two-stage "Cleanup Invalid" scanner removes obsolete or empty-description entries; Ctrl+Alt adds a cross-class aura route and newly added auras default "Player Only" to unchecked; integrates `/console tooltipShowAuraCasterNames 1` with safe combat deferral.
- **Dual-Flavor Spell Catalog Overhaul & Showcase Studio (`ShowcaseStudio`)**:
  - Retail 12.1.7 includes DH Devourer (1480) and drops invalid starter spec 1229376; Forever uses `ForeverCatalog` for its tree catalog and default alerts. Added one-click fullscreen Showcase Studio (`/eam showcase`, 9 scenes, +8px magenta crop guides, 1.30s batch capture, manifest JSON).
- **Bug Fixes & Stability**:
  - Repaired the entire Profile export/import pipeline (overhauled `ProfileCodecPanel` dark scrollbox/wheel/clear/button alignment, fixed `ProfileCodec` empty-string & dirty-field sanitization, `SavedVariables` `EAM.UI.Renderer` routing & resource replace schema/numeric spec keys, and `Util.compressString` optional args);
  - Fixed intermittent nil call in `Options.lua` `openConditionsFrame`;
  - Fixed post-exit unclickable buttons and duplicate `S8` tab in Showcase Studio (UI/HUD snapshot split, two-phase parent-first restore, disabling backdrop mouse, syncing `ContextMenu` row levels, cleaning `TotemService`/`StanceService` previews, and fixing `currentProfileTab`).
- **5-Locale Synchronization**: Synchronized 200+ new strings across `enUS`, `zhTW`, `zhCN`, `koKR`, and `ruRU`.

### 🌟 [Retail 12.1.7 & Forever 1.60.1 Alpha 9.1] - 2026.12.25
- **Retail 12.1.7 (Interface `120107`) Compatibility Support [Shared]**:
  - Updated TOC Interface support to include Retail 12.1.7 (`120107`, backward compatible with `120105` / `120100` / `120007`) while fully preserving Forever 1.60.1 (`16001`) dual-engine support; hardened shared weapon enchant native icon sampling against zero/protected return values and made Runtime Status report live client patch dynamically.
- **Pre-Rendered Native Self Debuff Group (`EAM_GROUP_PLAYER_DEBUFF_AUTO`) & Per-Alert Polarity (`auraFilter`) [Shared]**:
  - Because Retail 12.1+ and Forever 1.60.1 forbid SpellID filtering on player debuffs, pre-renders 8–10 native debuff slots out of combat (zero `includeSpellIDs`) so Blizzard's engine populates all combat/raid/boss debuffs with zero taint;
  - Adds a 5-mode filter cycle button in Self Aura options (All Debuffs [default], Magic/Curse/Disease/Poison, Player Dispellable Only, Boss/Priority Only, Off) and "Self Debuffs on New Line" toggle sharing the Self Aura anchor;
  - Adds per-alert Aura Polarity cycling (`Default` / `Buff HELPFUL` / `Debuff HARMFUL`), `/eam add <unit> <spellID> [buff|debuff]`, Fixed-Slot hijack guard, and `ProfileCodec` sharing support.
- **Independent Aura/Cooldown Swipe Toggles, Sweep Edge Needle & Color Picker [Shared]**:
  - Split cooldown swipe visibility on Tab 4 into "Show Aura Cooldown Swipe" and "Show Cooldown Swipe", cleanly suppressing swipe shading, edge needle, and completion bling when disabled;
  - Added "Show Cooldown Edge" (disabled by default) and an "Edge Color" swatch picker (default classic gold; pure white restores Blizzard's original glow), supporting 0% swipe opacity needle-only rendering across Native Auras, generic Renderer, standalone Totem HUD, Preview Panel, and `ProfileCodec`.
- **Target Aura Caster Name Toggle (`showCasterName`) [Shared]**:
  - Added "Show Target Aura Caster Name" checkbox (disabled by default) on Tab 3 so target debuff icons no longer show caster names above icons unless explicitly enabled, triggering a safe Native Aura container rebuild.
- **Main Options Frame Compiler Limit Fix**: Isolated 8 independent tab and popup sections inside `UI/Options.lua` `createFrame()` into explicit block scopes, fixing the Lua 5.1 200-local-variable limit load error.
- **Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Raid Debuff Rank Families Fix & Expansion [Forever Exclusive]**:
  - Fixed Warlock Curse of Recklessness containing Curse of Weakness IDs and added full rank families for Curse of Recklessness, Curse of Weakness, Curse of Tongues, Siphon Life, Demoralizing Roar, Judgement of Wisdom/Light/the Crusader, Scorpid Sting, and Expose Armor.
- **Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Hunter & Ranged Character Stats Calibration [Forever Exclusive]**:
  - Added Forever-exclusive Ranged Attack Power (`rangedAttackPower`) and Ranged Speed (`rangedSpeed`, 2 decimals + `"s"` suffix e.g. `2.55s`) with live weapon damage/DPS/skill tooltips, fixed dual-return `GetRangedHaste()` quiver speed summation & clean reset to `0.0%`, fixed `max(melee, ranged, spell)` crit & haste calculation with 3-school tooltip breakdowns (clarifying Hunter haste affects ranged attack speed only), and updated Melee AP & Agility tooltips.
- **5-Locale Synchronization**: Synchronized 27 new option and stat labels and tooltips across `enUS`, `zhTW`, `zhCN`, `koKR`, and `ruRU`.

### 🌟 [Retail 12.1.5 & Forever 1.60.1 Alpha 9.0] - 2026.11.16
- **Independent Totem Monitor Service & Standalone Panel (`TotemService` & `TotemPanel`) [Shared]**:
  - Pre-creates combat-safe HUD slot frames and bypasses generic Renderer `combatDeferred` / secret early exits so totems dropped in combat always display reliably across Forever 1.60.1 and Retail 12.1.5;
  - Adds a standalone theme-synced settings panel (`/eam totem`) with Fire/Earth/Water/Air slot toggles, active/expiring glow, threshold & 30s audio alert, custom coordinates, and 15s test preview (`/eam totem test`).
- **Independent Weapon Enchant Service, Standalone Panel & Dual Tooltip (`WeaponEnchantService` & `WeaponEnchantPanel`) [Shared]**:
  - Dedicated service prioritizing `C_PaperDollInfo.GetTemporaryEnchantmentInfo(slot)` alongside Forever `C_Item.GetWeaponEnchantInfo(slot - 16)` (with `GetWeaponEnchantInfo()` fallback), tracking Main Hand (`Slot 16`), Off Hand (`Slot 17`), and Ranged (`Slot 18`) temporary enchants (stones, oils, poisons, Shaman imbues, Paladin rites, lures).
  - Includes a standalone theme-synced settings panel (`EAM_WeaponEnchantOptionsFrame` / `/eam enchant`), outer-frame corner enchant sub-icon (`badgeOutside`, elevated above `LibButtonGlow`), side-by-side Equipped Weapon + Enchant Spell Dual Tooltips, active/expiring/missing glow toggles, throttled audio alerts, and custom X/Y HUD mover mode.
- **[Forever 1.60.1 Exclusive] 11-Stat Calibration & Native GameTooltip Knowledge Engine**:
  - Calibrated formulas (`14 AP = 1 DPS`, `440` Defense boss crit immunity & 150% crushing blow rule, `75.00%` Armor cap, `+33%` sit/sleep Spirit regen, frontal-only player Dodge & Parry Haste), expanded `attackPower`/`dodge`/`parry`/`block`, and wired native `GameTooltip` details on HUD icons & option rows.
- **[Forever 1.60.1 Exclusive] Mana Stat, 5-Second Rule (5SR) Three-State Alerts & Continuous Full-Screen Soft Blue Glow**:
  - Added `mana` monitoring integrated with the 5SR state machine (ice-blue vs dark-amber StatusBar contrast, icon glow, `1.32x` active text scaling / `%.1fs` penalty countdown) and `EAM_SpiritActiveGlowFrame` smooth screen vignette fade-in/out in `CombatFlash.lua`.
- **[Forever 1.60.1 Exclusive] Classic Resource Panel Filtering & Automatic SpellRankService Startup**:
  - Updated `PlayerResourcePanel` to consume `Catalog.GetFlavorCandidateKeys`, keeping Forever options strictly aligned with classic resources (Mana, Rage, Energy, 5 Combo Points), and wired `SpellRankService` into `Main.initialize()` with `getKnownSpellCount()`.
- **Hide Auras Outside Combat (Global + Per-Spell Tri-State Override) [Shared]**:
  - Global out-of-combat visibility toggle paired with per-spell tri-state overrides (`Global Default` / `Force Show` / `Force Hide`) across both Legacy `AuraService` and Retail 12.1+ Native Aura containers.
- **Default Cooldown Shadow Opacity Lowered to 50% (`cooldownSwipeAlpha = 0.5`)**: Adjusted default and reset cooldown swipe opacity across all renderers and standalone Totem frames for crisper icon visibility.
- **Forever Bilingual Naming & 5-Locale Sync**: Standardized `zhTW` to `永恆` and `zhCN` to `无限` across TOC, locale dictionaries, and documentation.

### 🌟 [Retail 12.1.5 & Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Alpha 8.9] - 2026.11.08
- **Multi-Flavor Unified Architecture**:
  - Single addon directory with inline TOC conditional loading directives (`[AllowLoadGameType camelot, forever]`), simultaneously supporting Retail (12.1.5) and Forever (1.60.1) clients.
  - Runtime environment detection (`EAM.detectGameFlavor`) providing zero-overhead isolation of flavor-specific data and business logic.
  - Zero-allocation memory architecture: Shared core engine, native C++ `TimedSignalMap` scheduler, and `StatePool` object pools.
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Full Pipeline Spell Rank Management**:
  - Added `SpellRankService` and `ForeverCatalog.FOREVER_SPELL_RANK_FAMILIES`, dynamically populating native AuraContainer `candidateFilters.includeSpellIDs` to seamlessly match all spell ranks in a single slot without duplicate icons (supporting downranking and group buffs).
  - GroundEffectService and Options.lua support spell rank subtext (e.g. `[Rank 4]`) display.
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Five Magic Resistances Monitoring**:
  - Supported Arcane, Fire, Frost, Nature, and Shadow resistances in PlayerStatPanel, integrating `UnitResistance("player", damageClass)` using `effectiveRes`, with custom threshold alerts and status bars.
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Spirit 5-Second Rule State Machine, MP5/HP5 Dual Metrics & Active Alert**:
  - Precision detection for 5-Second Rule (5SR) after mana-spending spellcasts, integrating `GetManaRegenFromSpirit` (x5 MP5) and `GetHealthRegenFromSpirit` (x0.75x5 HP5).
  - Supported `FULL` (Spirit + MP5/HP5), `REGEN_ONLY` (MP5/HP5), and `STAT_ONLY` display modes.
  - Supported Active alerts (glow overlay / text scaling 1.32x with 1.45x pop + ice-blue highlight) and optional full-screen blue flash (`CombatFlash.triggerSpiritActive()`).
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Classic 60-Level Player Resource Topology**:
  - Full support for 9 classic classes and their energy systems: Hunter Mana/Pet Focus, Warlock Mana/Soul Shards, Druid 4-form transformations, Rogue Energy/Combo Points, Warrior Rage, and pure Mana systems for Paladins, Priests, Shamans, and Mages.
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Classic Character Stats & State Monitor**:
  - Spirit Mana Regen & 5-Second Rule (`SPIRIT_MANA_REGEN`): Integrated `GetManaRegenFromSpirit` and `GetHealthRegen` for real-time mana regeneration tracking.
  - Defense Skill (`DEFENSE_SKILL`): Real-time monitoring of `UnitDefenseSkill` and crit immunity thresholds with safe arithmetic checks.
  - Pet Happiness & Loyalty (`PET_HAPPINESS`): Integrated `C_PetInfo` for live pet emotional state tracking (Unhappy/Content/Happy with 75%/100%/125% damage modifiers).
  - Ranged Ammo Status (`AMMO_STATUS`): Integrated `UnitUsesAmmo` and `C_PaperDollInfo` for visual alerts when ammunition runs low.
  - Armor Penetration & Glancing Blow: Accurate calculations of core physical offensive parameters.
- **[Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) Exclusive] Forever Default Alerts & Spell Heuristics**:
  - Built-in default alert configurations for 9 classic classes (Clearcasting, Arcane Power, Presence of Mind, Overpower, Execute, Enrage, Flurry, Riposte, Improved Aspect of the Hawk, etc.) and classic trinkets/enchants.
  - Heuristic evaluation support for Classic spell ranks and conditional combat triggers (Overpower after dodge, Riposte after parry, Execute at sub-20% health).
- **[Retail 12.1.5 Exclusive] Native Aura Application & Duration Bars**:
  - Native `CustomAuraButton:SetApplicationBar` and `SetDurationBar` progress bar pipelines.
  - Mutually exclusive layout (application bar at top, duration bar at bottom) preventing overlap.
  - Configurable application limits (1~20) with fallback text overlay and `ExponentialEaseOut` smooth bar interpolation.
- **[Retail 12.1.5 Exclusive] Native Aura 3-Stage Pandemic & Lifecycle Animations**:
  - `AddPandemicEnterAnimation` (pop 1.15), `AddPandemicActiveAnimation` (heartbeat loop), and `AddPandemicLeaveAnimation` (smooth fade).
  - `AddAuraShownAnimation` and `AddAuraAssignedAnimation` kinetic glow effects.
  - Strict Secret Aspect isolation preventing combat taint.
- **[Retail 12.1.5 Exclusive] 12.1.5 Native Pandemic Carry-Over Duration Precision**:
  - `C_UnitAuras.GetRefreshCarryOverDuration` precision check triggering refresh alerts at <=30% duration.
  - Older clients smoothly fall back to `C_UnitAuras.GetRefreshExtendedDuration`.
- **[Retail 12.1.5 Exclusive] Dynamic/Custom StatusBar Segments, Custom Gradient Colors & Conditional Alerts**:
  - Discrete point resources dynamically partition status bar segment markers based on live `UnitPowerMax`.
  - Custom solid and two-color gradient horizontal/vertical rendering.
  - Threshold conditional alerts with color shift and rising-edge sound alert latch.
- **[Retail 12.1.5 Exclusive] Evoker Essence 5-Locale Blizzard Terminology Calibration**:
  - Calibrated Evoker primary resource naming across 5 official client localizations (Traditional Chinese, Simplified Chinese, English, Korean, Russian).
- **[Shared] Zero-Alloc TimedSignalMap Scheduler Engine**:
  - Integrated 12.1.5 `C_Timer.NewTimedSignalMap`, `TimerUtil.CreateTimedSignalCallbackMap`, and `C_Timer.CreateTimedSignalCallbackMap` native key-value scheduling.
  - Zero-allocation key rescheduling significantly reducing Lua garbage collection overhead with graceful fallback proxy.
- **[Shared] Intelligent Audio Floodgate**:
  - Injected `audioThrottle` protection (default 0.3s, range 0.05s~5.0s) into `C_UnitAuras.AddAuraSound` and `MediaService.playSound`.
- **[Shared] Retina Pixel Snapping & Zero-Flicker Frame Initialization**:
  - `SetRoundLayoutToNearestPixel` applied across NativeAuraRenderer and PowerRenderer.
  - `CreateFrameWithOptions` hidden pre-creation mechanism eliminating frame flash upon first icon generation.
- **[Shared] Native C++ Math, String & Table Acceleration**:
  - Blizzard native C++ utility acceleration library support for math, string, and table functions with defensive polyfills in Lua.
- **[Shared] ProfileCodec EAMAP2: Native Encoding & Compression**:
  - Export strings with `EAMAP2:` format utilizing `C_EncodingUtil` Deflate compression (60%~75% length reduction) with backward compatibility for `EAMAP1:`.
- **[Shared] C_CurveUtil EvaluateColorFromBoolean Integration**:
  - Safe evaluation of Secret Booleans via `EvaluateColorValueFromBoolean`, eliminating Lua branch taint risks.
- **[Shared] C_AddOnProfiler Native Engine Profiling Telemetry**:
  - Integrated `C_AddOnProfiler` with `RecentAverageTime`, `PeakTime`, and `CountTimeOver1Ms` metrics viewable via `/eam metrics`.
- **[Shared] MediaService TTS Alerting**:
  - Dual-track voice synthesis via `C_CombatAudioAlert.SpeakText` and `C_VoiceChat` with speech queuing.
- **[Shared] Loss of Control Cooldown Duration Integration**:
  - `C_Spell.GetSpellLossOfControlCooldownDuration` and `LOSS_OF_CONTROL_UPDATE` integration for precise lockout timer tracking.
- **[Shared] Native Heal & Absorb Prediction Calculator Integration**:
  - `CreateUnitHealPredictionCalculator` and `UnitGetDetailedHealPrediction` for high-precision damage/heal absorb tracking.
- **Core Stability & Bug Fixes**:
  - Forever Loss of Control Secret Value Comparison Fix (`CooldownService.lua:963` Secret Number `locDur > 0` comparison fix).
  - Forever Aura isFullUpdate Secret Boolean Fix (`AuraService.lua:939` Secret Boolean `isFullUpdate` test fix).
  - CombatFlash & LibButtonGlow Secret Value Protection against Secret Numbers during combat.
  - Player Resource Scope Switch Forward Declaration Fix (`PlayerResourcePanel.lua:672` forward declaration nil call fix).
  - Native `TimedSignalMap` C++ Object Read-Only Protection Proxy Wrapper Fix.
  - Table Remove Value Boolean Return Consistency Fix.

### 🌟 [Retail 12.1.5 Alpha 8.8] - 2026.10.23
- **Retail 12.1.5 Patch Compatibility & Native C++ Acceleration**:
  - **TOC Interface Update**: Full compatibility for World of Warcraft Retail 12.1.5 (Interface: `120105`), maintaining seamless backward compatibility with `120100` and `120007` clients.
  - **Blizzard 12.1.5 Native C++ Low-Level Acceleration**: Integrated native C++ math library (`math.clamp`, `math.saturate`, `math.round`, `math.lerp`, etc.), string library (`string.contains`, `string.startswith`, etc.), and table library (`table.isempty`, `table.contains`, etc.) with defensive polyfills for older clients.
- **Zero-Alloc TimedSignalMap Scheduler Engine**:
  - Deep integration with 12.1.5 `C_Timer.NewTimedSignalMap` native key-value scheduler, hosted directly by Blizzard's C++ engine, smoothly switching to an autonomous state machine on older clients with zero repeated memory allocation (Zero-Alloc Key Rescheduling).
- **12.1.5 Native Pandemic Carry-Over Precision & Animations**:
  - Employs `C_UnitAuras.GetRefreshCarryOverDuration` for exact carry-over time evaluation, strictly alerting when carry-over is <= 30% of base duration to eliminate DoT clipping.
  - Deeply adapted to 12.1.5 Native Aura container animation APIs (`AddPandemicActiveAnimation`, `AddPandemicEnterAnimation`, `AddPandemicLeaveAnimation`) for smoother visual transitions.
- **Ground Effect Multi-Duration Candidate Selection**:
  - Intelligently parses all candidate durations in sequence from complex tooltips containing multiple durations (e.g., ground duration vs slow duration vs channel duration), providing a dedicated dropdown in the configuration UI.
- **Customizable Alert Border Colors & Borderless Mode**:
  - 8 alert modules support independent color swatches and opacity controls, plus a global and per-module "Borderless Mode" and "Reset Classic Defaults" button with instant live hot-apply.
- **Per-Resource Independent Dragging & 9-Point Frame Attachment**:
  - Each player resource supports "Enable Independent Position" to detach from group stacks and move freely via mouse drag/right-click commit; supports attaching to target frames with 9-point compass alignment.
- **Dynamic/Custom StatusBar Segments, Custom Gradient Colors & Conditional Alerts**:
  - Discrete point resources (Combo Points 5/6/7, Chi 5/6, Evoker Essence 5/6, Holy Power 5, Soul Shards 5, Arcane Charges 4, Runes 6) dynamically partition status bar segment markers based on live `UnitPowerMax`, with a new "Custom Segments (0=Auto, 1~20)" slider.
  - Added "Custom Solid" and "Custom Two-Color Gradient" horizontal/vertical rendering, plus `>=` or `<=` threshold conditional alerts with custom color override and rising-edge sound alert latch.
- **LibSharedMedia-3.0 Updated to r156 & 5-Locale Evoker Essence Calibration**:
  - Upgraded LibSharedMedia-3.0 to r156 (supporting 12.0.1+ / Interface 12000103), expanding font and texture asset libraries.
  - Fully calibrated Evoker primary resource naming across all 5 official Blizzard client localizations: Traditional Chinese (龍能), Simplified Chinese (精华), English (Essence), Korean (정수), and Russian (Сущность).
- **Critical Bug Fixes & Stability Enhancements**:
  - **Action Bar Taint Remediation**: Completely eliminated global environment pollution, eradicating `ADDON_ACTION_BLOCKED` errors on action bars.
  - **Talent Override Cooldown Detection & Live CDR Sync**: Overhauled cooldown cast-matching and spell family heuristics, introducing an adaptive burst sampler and projectile flight compensation to synchronize talent-based CDR (e.g. Ray of Frost, Comet Storm, Frozen Orb).
  - **Secret Value Protection**: Fortified `Util.isSafeTableKey` checks to isolate secret values from Lua tables, binding exclusively through native one-way sinks with 100% zero taint.

### 🌟 [Retail 12.1.0 Alpha 8.7] - 2026.09.27
- **Cooldown Event Coalescing & Zero-Allocation Alert Pipeline**:
  - **Zero-Allocation Pending Queue**: `AlertManager` uses persistent queue slots (`persistentSlots`) to eliminate thousands of temporary Lua table allocations during rapid alert updates, eradicating Lua garbage collection spikes. Live telemetry confirms ~12 MB memory reduction and +15.1% FPS boost (86 -> 99 FPS).
  - **Cooldown Dirty State Diffing & Render Suppression**: `CooldownService` and `ItemCooldownService` implement state diffing (visibility, charges, usable glow, placeholder, desaturation, timing) to suppress redundant state notifications and icon re-renders when cooldown state is unchanged, drastically dropping render calls by 96.9% (from 21/s down to 0.65/s).
  - **Frame-Level Cooldown Event Coalescing**: Implemented frame-level event coalescing for high-frequency untargeted cooldown events (`SPELL_UPDATE_COOLDOWN`, `ACTIONBAR_UPDATE_COOLDOWN`, `BAG_UPDATE_COOLDOWN`) to avoid redundant full-list scans within the same frame tick, smoothing framerates during heavy raid and dungeon combat.
  - **Blizzard Native Engine Profiler Integration**: Implemented `C_AddOnProfiler` telemetry probes in `/eam metrics` and diagnostic export, capturing engine-level CPU milliseconds (under 0.08ms per frame) and hitch ticks (>1ms/5ms).
- **Player Stat & Absorb Monitor Upgrade**:
  - **Module Live Lifecycle & Realtime Toggle**: Switching the module toggle immediately clears active frames and stops polling tickers; prominent `/reload` warning notice and one-click [Reload UI (/reload)] button displayed when underlying Native Aura containers require recreation.
  - **Group Synchronous Mover Drag**: Child frames parented to group anchor for lag-free GPU tree translation; dragging the master mover translates all grouped stats simultaneously with 0 delay.
  - **Multiple Attach Target Dropdowns**: Support attaching to EAM Stat Main Anchor, UIParent (Screen Center), PlayerFrame, TargetFrame, FocusFrame, PetFrame, and 9 compass anchor points.
  - **Two-Color Gradient Bar Rendering**: Native C-level `SetGradient` API integration supporting horizontal and vertical two-color blending with legacy fallbacks.
  - **Custom Stack Ordering**: Interactive list ordering controls (▲ Up, ▼ Down, ↺ Reset) to adjust display stacking order in real-time.
- **Custom Display Names Across All Modules**:
  - Added full support for custom icon text names (short names) to resolve overlapping text in compact icon layouts (e.g., customize "Divine Shield" to "Shield", "Execute" to "Exec").
  - Upgraded Condition Frame (`EAM_SpellConditionsFrame`): added dedicated "Custom Display Name (Short Name)" input box and expanded frame height to 680px for a clean, spacious layout.
  - Live List Marking: alerts with custom names configured are immediately marked in the list view as "Spell Name (|cff00ff96ShortName|r)" for easy identification.
  - Deep Multi-Service Integration: seamlessly covers Self Buff, Self Debuff, Target Debuff, Spell Cooldown, Item Cooldown (including equipment slots), and Ground Effects.
  - Native Aura Text Guard Hook: implemented a `SetText` guard hook for Retail 12.1.0 native aura buttons, preventing Blizzard C++ internal updates from overwriting custom short names.
- **Native Aura Font Size Live Hot-Apply & Zero Reload**:
  - Completely fixed the Retail 12.1.0 Native Aura issue where adjusting countdown timer font size, stack font size, or spell name font size failed to update in real-time and required a `/reload`.
  - Implemented a weak table button pool (`NativeAuraRenderer.buttons`) to safely retain FontString references without memory leaks.
  - Implemented `updateButtonFonts` in-place hot-apply mechanism, directly updating `FontString:SetFont` on active auras in real-time without consuming the 18-container rebuild quota.
- **Target Aura Target-Switching Live Refresh, Ghost Icon Purge & Countdown Ghost Elimination**:
  - Completely eliminated ghost icon retention or ticking countdowns upon switching targets via dual-backend Native 12.1 container lifecycle reset and synchronous legacy renderer frame clear.
- **Alert Layout Slot 1 Zero-Anchor Guard & Drag Coordinate Normalization Fix**:
  - Completely fixed Slot 1 physical disappearance on first render and normalized coordinates to center to eliminate dragging drift.
- **Slash Commands Localization & Expansion**:
  - Added `/eam preview`, `/eam rune`, `/eam add ground`, and `/eam lang` live language switching commands.

### 🌟 [Retail 12.1.0 Alpha 8.6] - 2026.09.19
- **Ground Effect Cooldown-Architecture Alignment & Zero In-Combat Interruption**:
  - Pre-allocated zero-alpha persistent frames for ground effect spells, enabling instant pop-in animation during combat with 0.00ms latency, zero GC, and zero taint.
- **Condition Panel Lifecycle & Item Control Isolation Fix**:
  - Resolved control leakage between item cooldowns and ground effects in custom conditions panel.
- **Cooldown ActionButton Glow Geometric Ratio Fix**:
  - Adjusted action button glow ratio to 1.778x (64/36) for pixel-perfect edge alignment and soft golden feathering.
- **Native Aura Container Direct Anchor to UIParent**:
  - Anchored Native Aura containers directly to UIParent, preventing coordinate collapse when parent frames hide.
- **Spell Charges Show Available Charges Only**:
  - Streamlined charge text display to only show current available charges without redundant denominator text.

### 🌟 [Retail 12.1.0 Alpha 8.5] - 2026.09.12
- **Independent Live Preview Panel (PreviewPanel)**:
  - Brand new free-floating, screen-clamped independent Live Preview window with 3 dedicated tabs: Alert Icons, Class Resources, and Player Stats.
  - Interactive countdown timer curve testing, Proc golden glow, Pandemic border, resource charging progress, and live stat previews.
  - Main options, general layout, resource panels, and stat panels feature instant "[Live Preview]" shortcuts and bidirectional hot-updates.
- **Player Stats 4-Tab Modular Layout & Overlap Protection**:
  - Expanded stat panel dimensions to 720x540, modularized into 4 independent tabs: Display & Icon, Fonts & Format, Thresholds, and Position & Anchor.
  - Generous 50~60px vertical slider spacing, eliminating Blizzard OptionsSliderTemplate Low/High tick overlap with lower elements.
- **Skyriding Speed Gliding-Only Display Option**:
  - Added a dedicated "Glide Only" option for Skyriding Speed (`skyridingSpeed`).
  - Only displays the icon and speed percentage while actively skyriding/gliding (`isGliding == true`), automatically hiding when grounded to keep the screen clean.
  - Drag & position mode protection: forces display when adjusting frames so position calibration is always available.
- **Cooldown Swipe Color & Alpha Customization**:
  - Full customization for cooldown swipe darkness and color, defaulting to classic black (`0, 0, 0, 0.8`), resolving harsh bright white swipe glare over spell icons.
  - Interactive color picker button in General Layout with immediate live preview and ProfileCodec synchronization.
- **Non-Class Spell Add Interactive Confirmation Dialog**:
  - Adding a non-current class spell ID to Self Aura triggers an interactive themed confirmation popup displaying spell icon, name, ID, and prompt.
  - Clicking "Confirm" forcibly registers the spell to the current module list (Self Aura) without silent reassignment to Cross-Class; "Cancel" or ESC safely dismisses.
- **Vertical Resource StatusBar Growth Fix**:
  - Fixed vertical orientation growth by transposing dimensions, rotating textures with `SetRotatesTexture(true)`, bottom-anchoring icons, and transposing segmented dividers.
- **11 Classic & Modern Themes Visual Overhaul**:
  - Meticulously restored 11 themes: EAM Classic (9.0.1 slate/gold/crimson), FF7 Battle Window (royal sapphire blue gradient, pure white border), Windows XP/7/10/3.1, Borland C++, DOS CRT, ETen, Red Alert, and macOS Aqua.
  - Resolved vertex shader gradient conflicts for modern WoW vertical gradients and added comprehensive subwindow container skinning.
- **Zero-Alpha Suppression on ESC Key**:
  - ESC key alert hiding uses non-destructive `SetAlpha(0)` without destroying frame objects or disrupting 2D matrix layouts.
  - Instant unsuppression on new alert triggers, combat start, or opening options, with strict in-combat taint guards.
- **Native Blizzard CurveObject / ColorCurveObject C-Level Architecture**:
  - Full adoption of Patch 12.0.0 / Midnight C-Level curve infrastructure, preventing combat lockouts and script taint.
  - Smooth three-color resource transitions, binary step-gate curves bypassing secret numbers, adaptive SecondsFormatter curves, non-linear cooldown sprint curves, and dynamic low-health pulse warnings.
- **Full 5-Locale Mirroring & Auto-Timestamping**:
  - 100% synchronized dictionaries across zhTW, zhCN, enUS, koKR, and ruRU.
  - SavedVariables automatic dual ISO 8601 and Unix epoch timestamping on save and migration.

### 🌟 [Retail 12.1.0 Alpha 8.4] - 2026.09.04
- **2D Grid Layout Engine & Columns per Row Configuration**:
  - **2D Grid Layout Engine**: Upgraded `selfAura`, `targetAura`, `spellCooldown`, `itemCooldown`, and `groundEffect` to a 2-dimensional grid layout. Excess icons automatically wrap to the next row when exceeding the configured column count, preventing infinite horizontal or vertical screen spillover.
  - **Header Columns Slider**: Added a dedicated Columns per Row slider (range 1~20, default 8) to the top of the monitor list frame right next to the specialization dropdown, supporting instant adjustments and per-category persistence.
  - **Zero-Latency Dynamic Relayout**: Immediate relayout upon slider drag with automatic container bounding box recalculation and combat-deferred safety.
  - **ProfileCodec & SavedVariables Backward Compatibility**: Automatic schema migration and profile export/import with safe integer normalization for `columns`.
- **Pre-rendered Cooldown Combat Visibility & Zero-Alpha Toggle**:
  - **Combat Visibility Respect**: Cooldown pre-render placeholder icons respect the `showSCDOutsideCombat` setting, automatically hiding via `SetAlpha(0)` outside of combat when configured.
  - **Smooth Combat State Transitions**: Instantly reveals desaturated placeholder icons (`SetAlpha(1)`) on entering combat, running normal color countdowns on trigger, and smoothly hiding on combat drop (`SetAlpha(0)`).
  - **Persistent Anchor Slots**: Maintains persistent frame instances and layout order slots without frame recreation or taint in combat.
- **Combat Speed Restriction Guard & True Cache Fallback**:
  - **Combat 14.3% Speed Fix**: Defends against Retail 12.x / Midnight returning a restricted fixed 1.0 from `GetUnitSpeed("player")` in combat which resulted in an erroneous 14.3% speed calculation.
  - **Safe Memory Cache Fallback**: Seamlessly falls back to the last valid out-of-combat memory cache (`lastKnownStats["runSpeed"]`) when values <= 1.05 are detected during combat.
- **Cooldown Location Order, Strict Inactive Guard & Per-Spell Pre-render Placeholders**:
  - **Location Order Input**: Each row features a dedicated numeric input box displaying its natural number slot (1..N). Supports `▲`/`▼` shifting, drag-and-drop reordering, and direct numeric jump with automatic normalization.
  - **Strict Guard for Disabled Spells**: Disabled spells (`enabled == false`) strictly never create pre-render frames or placeholders, taking zero layout slots or memory.
  - **Per-Spell Pre-render Toggle**: Replaced global toggle with independent per-spell condition toggles (desaturated placeholder when inactive, full color on cooldown), default false.
  - **Smooth Scroll Tracking & Selection Highlight**: Reordering or clicking items smoothly scrolls the ScrollBox to track the target spell with a distinct blue highlight.
- **Player Stats In-Combat Live Updates & C-Level Zero-GC Rendering**:
  - Full adoption of native `FontString:SetFormattedText` for all 18 stats, achieving 0.00ms C-level formatting with zero Lua GC string allocations in timer loops.
  - Implemented `getRawValue` routing across all 18 attributes, respecting Retail 12.x / Midnight `AllowedWhenTainted` and `Enum.SecretAspect.Text` contracts.
  - **Single Stat Icon Drag-and-Drop Fix**: Fixed a `bad argument #4 (format)` Lua error in `PlayerStatService` caused by argument mismatch with localized string templates upon releasing dragged stat icons.

### 🌟 [Retail 12.1.0 Alpha 8.3] - 2026.08.28
- **Next-Gen Master Spell Catalog & Intelligent Presets**:
  - **5-Language Offline Database**: 4,463 core spells & 466 auras covering 13 classes, 40 specs, and 39 Hero Talent trees, with real-time switching across zhTW, zhCN, enUS, koKR, and ruRU.
  - **Hierarchical Spell Catalog Tree Panel (`SpellCatalogTreePanel`)**: Spec tree expand/collapse, tri-state toggles, instant search by spell name or ID.
  - **Target Module Redirection**: Header dropdown assigns selected spells directly to Spell Cooldown, Player Buff, Target Buff, Special Aura, or Ground Effect.
  - **One-Click Talent Auto-Sync**: Integrated `SpellBookScannerService` scans current talent loadouts and spellbook, synchronizing active spells to target modules.
  - **Native Spell Tooltips (`GameTooltip:SetSpellByID`)**: Full spell description, cast time, range, and ID shown on hover.
- **Multidimensional Tactical Group Management Module**:
  - **Core Group Service (`GroupService`)**: 4 built-in system tactical groups (Major Burst, Critical Mitigation, CC/Interrupt, Ground AoE) + custom tag groups.
  - Many-to-many spell and group associations, independent global group toggles, and combat-only filters.
  - **Dedicated Group Manager Panel (`GroupManagerPanel`)**: Group name editing, independent save button, combat context filters, multi-select spell associations, and comprehensive hover tooltips.
  - **Spell Detail Window Group Multi-Select (`Options.lua`)**: Integrated multi-select dropdown button with live summaries in all spell condition windows.
- **Hardening & Bug Fixes**:
  - **Deprecated API Ban**: Replaced all `GetSpellInfo`, `GetItemInfo`, `GetSpellCooldown` with modern `C_Spell` / `C_Item` APIs, guarded by CI static AST assertions.
  - **Profile Codec Export/Import**: Added uniqueness deduplication in `buildPayload`, fixing duplicateAlertID errors from legacy imported data.
  - **Font Validation Fix**: Added LSM fallback checks, ensuring invalid or unmapped font names safely fall back to STANDARD.
  - Fixed condition window dropdown `SetText` type incompatibility.

### 🌟 [Retail 12.1.0 Alpha 8.2] - 2026.08.27
- **Full LibSharedMedia-3.0 (SharedMedia) Ecosystem Integration**:
  - Dynamic discovery (`MediaService.ensureLSM()`), `PLAYER_LOGIN` deferred sync, third-party sound/font package support, dual-channel safe playback (`MediaService.playSound`), and 12.1 Native Aura sound routing.
- **Zero-Delay Live Font Application (No `/reload` Needed)**:
  - SavedVariables whitelist unlock, live refresh of preview icons, general alert icons, player resources, and player stats text.
- **Scrollable Dropdown Menus**:
  - Adaptive `UIPanelScrollFrameTemplate` with smooth mouse wheel scrolling for long lists of media assets.

### 📌 [Retail 12.1.0 Alpha 8.1] - 2026.08.26
- **Persistent Pre-anchoring & Zero-Alpha Cooldown Mode**:
  - Pre-created frame structures and pre-calculated layout coordinates; `SetAlpha(0)` hiding on cooldown completion for 0.00ms latency and 100% combat lockdown immunity.
- **Combat Stat Memory Cache & Multi-Tier Fallback**:
  - Memory cache table (`lastKnownStats`) across 18 stats for seamless non-zero combat displays under restricted APIs.
- **Dual-Channel Shield & Heal Absorb Detection**:
  - Native Unit APIs + `C_UnitAuras.points` accumulation.
- **Aura Shield Absorb Amount Display**:
  - Overlay formatted shield amounts (e.g. `45.2k`, `1.2M`, `3(45k)`).

### 📌 [Retail 12.1.0 Alpha 8.0] - 2026.08.25
- **Per-Class Player Stat Profiles**:
  - Completely isolated stat monitoring profiles, thresholds, and positions per class.
- **Iconless Adaptive Layout**:
  - Perfect equal spacing and zero text overlapping when icons are hidden.

### 🌟 [Retail 12.1.0 Alpha 7.9] - 2026.08.24
- **10 Full UI Windows Comprehensive Hover Tooltips**.
- **ClampedToScreen & `/eam reset` Window Center Reset Command**.
- **Official Visual Showcase with 14 High-Res Screenshots**.

### 📌 [Retail 12.1.0 Alpha 7.8] - 2026.08.24
- **Player Stats & Absorbs Module**: 18 stats & 4-in-1 velocities (gliding 830%~1400%).
- **Custom Icon Override Across All Modules**.
</details>

---

## 📌 Compatibility

- **Supported Client Environments**:
  - World of Warcraft: Retail 12.1.5+ (Interface `120105` / `120100`)
  - Retail Compatibility Channel 12.0.7+ (Interface `120007`)
  - World of Warcraft: Forever 1.60.1 (zhTW: 永恆 / zhCN: 無限) (zhTW: 永恆 / zhCN: 無限)+ (zhTW: 永恆 / zhCN: 無限) (Interface `16001`)
- **Unsupported Environments**:
  - Classic Era, MoP Classic, TBC Classic, Wrath Classic (Traditional legacy classic realms out of scope for this modern engine project).

---

## 🌐 Documentation & Links

- 📖 **GitHub Pages Documentation Hub**: [https://ziyuefan.github.io/EventAlertModRemake/](https://ziyuefan.github.io/EventAlertModRemake/)
- 📦 **GitHub Repository & Releases**: [https://github.com/ziyuefan/EventAlertModRemake](https://github.com/ziyuefan/EventAlertModRemake)
- 📜 **CurseForge Addon Page**: [https://www.curseforge.com/wow/addons/eventalertmod](https://www.curseforge.com/wow/addons/eventalertmod)
- 💬 **WoWInterface Addon Page**: [https://www.wowinterface.com/downloads/info26550-EventAlertMod.html](https://www.wowinterface.com/downloads/info26550-EventAlertMod.html)
