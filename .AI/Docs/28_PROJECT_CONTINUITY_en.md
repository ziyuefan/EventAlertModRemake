<!-- EAM_DOCUMENTATION_SOURCE: enUS -->
# Project Continuity & Knowledge Handoff Snapshot

## 1. Purpose & Authority

This document serves as the authoritative primary human-readable continuity point following context compression, subagent handover, or extended development interruptions.
- Machine-readable status is maintained in `Data/ProjectContinuity.json`.
- Chronological engineering trial details are logged in `Docs/15_DEVELOPMENT_ISSUE_LOG.md`.
- Live client verification matrices are maintained in `Data/LiveValidationMatrix.json`.

---

## 2. Current State Snapshot: Retail 12.1.7 & Forever 1.60.1 Alpha 9.2 Release (Active Baseline, 2026-12-28)

- **Retail 12.1.7 (`120107`) & Forever 1.60.1 (`16001`) Alpha 9.2 Release (`2026-12-28.01`)**:
  - Shipped themed right-click menus (`ContextMenu` / `ContextMenuBuilders`), `SynergyFocusService`/`Panel` (9 sources, 0–4 linked entries, 4 modes), `GroupCapAuraService`/`Panel` (1–4 capped HoTs/shields), `ExecuteAlertService` (Step Curve Execute/Reverse Execute), dual-track `StanceService`, player aura `unitScope`, two-stage `InvalidAlertCleanup`, `Ctrl+Alt` cross-class quick-add with unchecked caster-only default, native `tooltipShowAuraCasterNames` CVar, dual-flavor catalog overhaul (DH Devourer `1480` + `ForeverCatalog`), and fullscreen `ShowcaseStudio`.
  - Repaired the full `ProfileCodec` / `ProfileCodecPanel` / `SavedVariables` / `Util` export-import pipeline, fixed intermittent `openConditionsFrame` nil call, and fixed post-exit unclickable buttons & duplicate `S8` tab in `ShowcaseStudio`.
  - Built 34-asset zero-bleed screenshot pack, updated all 34 CurseForge `attachments/2520/...` CDN mappings across `Deploy/CURSEFORGE-DESCRIPTION.md`, `addons_miliui_eventalertmod.html`, and `BAHAMUT-README.bbcode.txt`, regenerated `.AI/docs_html/`, and verified all 4 offline gates (37/37 Deep Suites, 90/90 Lua Syntax, 125/125 Flow, 538/538 Contracts).

## 2.1 Previous Snapshot: Retail 12.1.7 & Forever 1.60.1 Alpha 9.1 Compatibility & Dual-Track SVG Governance (2026-12-03)

- **Retail 12.1.7 (`120107`) Compatibility Update (Forever 1.60.1 / `16001` Preserved)**:
  - Audited `Patch 12.1.7/API changes` (`revid=6919765`), `Patch 1.60.1/API changes` (`revid=6919762`), `Gethe/wow-ui-source` (`ab5cb85...7e99107`, Build `71263`), and `Ketho/BlizzardInterfaceResources` (`12.1.5...12.1.7`, Build `71087`): **zero P0 blockers** across all 84 active Lua files.
  - Updated `EventAlertMod.toc` (`## Interface: 120007, 120100, 120105, 120107, 16001`, Version & Notes, preserving `16001` and `[AllowLoadGameType camelot, forever]`), `Core/Env.lua` (`EAM.version = "Retail_12.1.7_Forever_1.60.1_Alpha_9.1"`), and `Core/Constants.lua` (`TARGET_INTERFACE = 120107`, `INTERFACE_120107 = 120107`, keeping `INTERFACE_120105` & `FOREVER_INTERFACE = 16001`).
  - Added `isSafeNumber(itemBest.enchantIconID) and itemBest.enchantIconID > 0` guard in `Services/WeaponEnchantService.lua` and dynamic `GetBuildInfo()` patch reporting in `UI/DebugCenterPanel.lua`.
  - Extended `Test-ValidationContracts.ps1` (506 → 508 contracts for `120107` & `16001`), `.AI/Tests/test_native_apis.py` Suite 17, `.AI/Docs/25_RETAIL_API_CHANGE_INTELLIGENCE.md`, Dual-Track SVG blueprints (`.AI/Diagrams/`), and Alpha 9.1 multi-platform release docs.
- **Retail 12.1.5 & Forever 1.60.1 Alpha 9.1 AddOn Features & Release Preparation**:
  - Added independent cooldown swipe & edge controls (`showAuraCooldownSwipe`, `showCooldownSwipe`, `showCooldownEdge`, `cooldownEdgeColor`) across `SavedVariables`, `Options`, `ProfileCodec`, `AuraRuleCompiler`, `NativeAuraRenderer`, and all 5 locale files.
  - Added `showCasterName` (default `false`) on `Options.lua` Tab 3 ("Position & Style") to allow toggling caster name labels above target debuffs without cluttering by default.
  - Refactored `Options.lua` `createFrame` into 8 scoped `do...end` blocks, reducing function locals from `203` to `84` (safely below Lua 5.1's `200` local variable limit) and added automated `MAXVARS <= 200` + Suite 28/29 checks in `.AI/Tests/test_native_apis.py`.
  - Expanded `Data/Forever/ForeverCatalog.lua` (`443` unique rank SpellIDs) to fix missing Curse of Recklessness/Weakness and 8 raid debuff multi-rank families.
  - Synchronized Alpha 9.1 release notes and documentation across TOC, `Env.lua`, root & addon `README*`/`changelog*`, CurseForge, MiliUI HTML5, Bahamut BBCode, `Dist/RELEASE_NOTES_Alpha_9.1.md`, `Dist/GITHUB_RELEASE_NOTES_alpha-9.1.md`, `.AI/Docs/00_INDEX*.md`, and `.AI/Schemas/EAM_ProjectContinuity.schema.json`.
- **Dual-Model Governance & Level 3 Closed XML (AI Governance v1.6)**:
  - Removed legacy Argon and Flash model governance (as Flash has been removed from AGY and Argon is being removed without a separate quota pool).
  - Established **AGY Built-in Orchestrator Precedence**: when **`Orchestrator (Neon)`** is selected in AGY, AGY's built-in dual-model orchestration takes precedence.
  - Established **Manual Dual-Model Roles**: **`Gemini 4 Neon (Extra High)`** for planning, dispatch, and Cold-Context Drift Audit review, paired with **`Gemini 4 Hydrogen`** dynamic thinking intensity (`LOW / MEDIUM / HIGH / XHIGH`) for execution workers.
  - Upgraded `.AI/Docs/AI_GOVERNANCE_DIRECTIVE.xml` to **v1.6** (`<dual_model_governance architecture="NEON_XHIGH_AND_HYDROGEN_DYNAMIC">` and `<eam_ticket>`), retired `eam-dual-track-orchestration`, and synchronized all governance/index docs.
- **Retail 12.1.5 & Forever 1.60.1 Alpha 9.0 AddOn Features**:
  - **10th Module (`TotemService` & `TotemPanel`)**: Upgraded totem monitoring into an independent pre-warmed HUD (`EAM_TotemFrame` / `EAM_TotemSlotFrame1..4`) with `AlertManager` route guard (`totemDedicatedHUDHandled`), fixing combat `combatDeferred` and strict secret non-display issues; includes a theme-synced panel (`/eam totem`), per-element toggles, active/expiring glow, threshold audio alerts, native `SetTotem` tooltips, and 15s test preview (`/eam totem test`).
  - **9th Module (`WeaponEnchantService` & `WeaponEnchantPanel`)**: Dual-track native API sampling (`C_PaperDollInfo.GetTemporaryEnchantmentInfo` + `C_Item.GetWeaponEnchantInfo`), standalone theme-synced panel (`/eam enchant`), outer-frame corner enchant badge (`badgeOutside`), side-by-side Equipped Weapon + Enchant Spell Dual Tooltips, and custom HUD positioning.
  - **Default Cooldown Shadow Opacity (`cooldownSwipeAlpha = 0.5`)**: Adjusted default and reset cooldown swipe opacity from 80% to 50% across all renderers and standalone Totem frames.
  - **Forever 1.60.1 (zhTW: 永恆 / zhCN: 无限) Live Fixes & 11-Stat Calibration**: Calibrated all 11 stats (`14 AP = 1 DPS`, `440` Defense boss crit immunity, `75%` Armor cap, `+33%` sit/sleep regen) with native `GameTooltip`; added `mana` / 5SR alerts and `EAM_SpiritActiveGlowFrame`; filtered `PlayerResourcePanel` via `GetFlavorCandidateKeys`; wired `SpellRankService` auto-startup.
  - **Hide Auras Outside Combat**: Global out-of-combat visibility toggle + per-spell tri-state override across Legacy `AuraService` and Retail 12.1+ Native Aura containers.

### Historical Baseline Snapshot (Alpha 8.3 Reference)

- **Current Status**: Project is in active Alpha 8.3 release development.
- **Cooldown Reordering & Pre-render Placeholders**:
  - Full Drag-and-Drop and Up/Down (`▲`/`▼`) slot reordering in cooldown options.
  - Pre-render Placeholder Mode (`cooldownPreRender`) displays a desaturated grayscale mask out of combat, dynamically transitioning to full color upon spell cast with zero combat `CreateFrame` overhead.
- **Player Stats In-Combat Live Updates**:
  - Direct adoption of native `FontString:SetFormattedText` for all 18 attributes, achieving zero Lua GC string allocations in OnUpdate timer loops.
  - Implemented `getRawValue` routing across all 18 attributes, respecting Retail 12.x / Midnight `AllowedWhenTainted` and `Enum.SecretAspect.Text` contracts.
- **LibSharedMedia-3.0 (SharedMedia) Ecosystem Integration**:
  - Dynamic discovery (`MediaService.ensureLSM()`), `PLAYER_LOGIN` deferred synchronization, third-party sound/font package support, dual-channel safe playback (`MediaService.playSound`), and 12.1 Native Aura sound routing.
- **Zero-Delay Live Font Application (No `/reload` Needed)**:
  - SavedVariables whitelist unlock, live refresh of preview icons, general alert icons, player resources, and player stats text.
- **Scrollable Dropdown Menus**:
  - Adaptive `UIPanelScrollFrameTemplate` with smooth mouse wheel scrolling for long lists of media assets.
- **Validation Baseline**:
  - Lua Syntax Check: **76/76 PASSED**.
  - Flow Validation Harness: **84/84 PASSED**.
  - Validation Contracts: **496/496 PASSED**.

---

## 3. Fixed Project Boundaries

- **Git Project Root**: `D:\Project_EventAlertMod`
- **AddOn Runtime Tree**: `D:\Project_EventAlertMod\EventAlertMod`
- **AI Governance & Tools**: `D:\Project_EventAlertMod\.AI`
- **Packaging & Deployment**: `D:\Project_EventAlertMod\Deploy`
- **Build Output**: `D:\Project_EventAlertMod\Dist` (Git ignored)
- **Deprecated Directory**: `D:\EventAlertMod` is obsolete; agents must never read, write, or fall back to it.
- **Symbolic Link Protection**: Any Reparse Point, Junction, or Symlink targeting AddOns must fail-closed.

---

## 4. Subsystem Responsibilities

1. **`Core/`**: Environment initialization, central event bus, frame-budgeted scheduler, and SavedVariables schema migration.
2. **`Services/`**: Runtime facts extraction (Auras, Cooldowns, Resources, Stats, Ground Spells) with strict Secret Value gating.
3. **`UI/`**: Pooled visual widgets, 60fps live configuration preview, 3-level APPEND docking, hover tooltips, and 11 visual themes.
4. **`Debug/`**: Flow test runners, runtime probes, live test session checkpoints, and compact AI diagnostic reporting.
