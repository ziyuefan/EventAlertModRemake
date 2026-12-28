--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/ContextMenuBuilders
檔案: UI\ContextMenuBuilders.lua

理念:
- 集中管理 8 大候選 UI 元件之右鍵選單項目建構器、5 路移動錨點派發器與角色屬性外觀樣式剪貼簿。
- 與 UI/ContextMenu.lua 渲染層解耦，確保各面板／服務只需呼叫單一入口即可獲得一致的主題色選單體驗。

責任:
- 候選 #1：6 大監控清單列（itemFrame）
- 候選 #2：小地圖按鈕（方案 A 快捷選單，內含除錯中心與 PromptExport）
- 候選 #3：角色屬性左側動態列（Retail 23 / Forever 28 項，含外觀複製／貼上）
- 候選 #4：群組管理左右清單列（群組與法術）
- 候選 #5：主設定面板 13 大分類按鈕（Cat 1/2 共用 playerAura，5 路錨點派發）
- 候選 #6：職業資源左側資源列（1~5）
- 候選 #7：全量法術庫樹狀節點（專精父節點與法術子節點）
- 候選 #8：非原生 HUD 圖示與 5 大 Mover 之 Shift+右鍵選單

邊界:
- 所有模組開關一律走 SavedVariables.updateModuleToggle（嚴禁直呼不寫 DB 的 ModuleController.applyToggle）。
- 嚴禁使用 EditBox:Copy()；複製操作採聚焦全選供手動 Ctrl+C。
- 不觸碰 Native CustomAuraContainer / CustomAuraButton 或任何 Secret Value。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local ContextMenu = EAM.UI.ContextMenu
local Util = EAM.Util or {}

local Builders = {}
EAM.UI.ContextMenuBuilders = Builders

local statStyleClipboard = nil

local function localized(key, fallback)
    return (EAM.L and EAM.L[key]) or fallback or key
end

local function isSafeString(v)
    if Util.isSafeString then
        return Util.isSafeString(v)
    end
    return type(v) == "string"
end

local function isSafePositiveNumber(v)
    if Util.isSafePositiveNumber then
        return Util.isSafePositiveNumber(v)
    end
    return type(v) == "number" and v > 0 and v == v
end

local function getSV()
    return EAM.Modules and EAM.Modules.SavedVariables
end

local function getCategoryFrameKey(catIdx)
    if catIdx == 1 or catIdx == 2 then return "selfAura" end
    if catIdx == 3 then return "targetAura" end
    if catIdx == 4 then return "spellCooldown" end
    if catIdx == 5 then return "itemCooldown" end
    if catIdx == 6 then return "groundEffect" end
    if catIdx == 7 then return "classPower" end
    if catIdx == 8 then return "playerStat" end
    if catIdx == 9 then return "weaponEnchant" end
    if catIdx == 10 then return "totem" end
    if catIdx == 11 then return "synergyFocus" end
    if catIdx == 12 then return "groupCapAura" end
    return nil
end

local function getCategoryModuleKey(catIdx)
    local keys = EAM.Constants and EAM.Constants.MODULE_KEYS
    if not keys then return nil end
    if catIdx == 1 or catIdx == 2 then return keys.playerAura end
    if catIdx == 3 then return keys.targetAura end
    if catIdx == 4 then return keys.spellCooldown end
    if catIdx == 5 then return keys.itemCooldown end
    if catIdx == 6 then return keys.groundEffect end
    if catIdx == 7 then return keys.classPower end
    if catIdx == 8 then return keys.playerStat end
    if catIdx == 9 then return keys.weaponEnchant end
    if catIdx == 10 then return keys.totem end
    if catIdx == 11 then return keys.synergyFocus end
    if catIdx == 12 then return keys.groupCapAura end
    return nil
end

local function getCategoryPreviewTab(catIdx)
    if catIdx >= 1 and catIdx <= 6 then return 1 end
    if catIdx == 7 then return 2 end
    if catIdx == 8 then return 3 end
    return nil
end

local function isAnyMoveModeActive()
    local r = EAM.UI and EAM.UI.Renderer
    local p = EAM.UI and EAM.UI.PowerRenderer
    local ps = EAM.Services and EAM.Services.PlayerStatService
    local we = EAM.Services and EAM.Services.WeaponEnchantService
    local ts = EAM.Services and EAM.Services.TotemService
    local sf = EAM.Services and EAM.Services.SynergyFocusService
    local ea = EAM.Services and EAM.Services.ExecuteAlertService
    local gc = EAM.Services and EAM.Services.GroupCapAuraService
    return (r and r.isMoving == true)
        or (p and p.isMoving == true)
        or (ps and ps.isMoving == true)
        or (we and we.isMoving == true)
        or (ts and ts.isMoving == true)
        or (sf and sf.isMoving == true)
        or (ea and ea.isMoving == true)
        or (gc and gc.isMoving == true)
        or false
end

function Builders.toggleAllMoveMode()
    local target = not isAnyMoveModeActive()
    local r = EAM.UI and EAM.UI.Renderer
    local p = EAM.UI and EAM.UI.PowerRenderer
    local ps = EAM.Services and EAM.Services.PlayerStatService
    local we = EAM.Services and EAM.Services.WeaponEnchantService
    local ts = EAM.Services and EAM.Services.TotemService
    local sf = EAM.Services and EAM.Services.SynergyFocusService
    local ea = EAM.Services and EAM.Services.ExecuteAlertService
    local gc = EAM.Services and EAM.Services.GroupCapAuraService
    if r and r.setActiveAnchors then r.setActiveAnchors(target and "all" or nil) end
    if p and p.setActiveAnchors then p.setActiveAnchors(target) end
    if ps and ps.setActiveAnchors then ps.setActiveAnchors(target, "all") end
    if we and we.setActiveAnchors then we.setActiveAnchors(target) end
    if ts and ts.setActiveAnchors then ts.setActiveAnchors(target) end
    if sf and sf.setActiveAnchors then sf.setActiveAnchors(target) end
    if ea and ea.setActiveAnchors then ea.setActiveAnchors(target) end
    if gc and gc.setActiveAnchors then gc.setActiveAnchors(target) end
end

function Builders.toggleCategoryMoveMode(catIdx)
    if catIdx >= 1 and catIdx <= 6 then
        local r = EAM.UI and EAM.UI.Renderer
        local fKey = getCategoryFrameKey(catIdx)
        if r and r.setActiveAnchors and fKey then
            if r.isMoving and r.activeAnchorMap and r.activeAnchorMap[fKey] then
                r.setActiveAnchors(nil)
            else
                r.setActiveAnchors(fKey)
            end
        end
    elseif catIdx == 7 then
        local p = EAM.UI and EAM.UI.PowerRenderer
        if p and p.setActiveAnchors then
            p.setActiveAnchors(not (p.isMoving == true))
        end
    elseif catIdx == 8 then
        local ps = EAM.Services and EAM.Services.PlayerStatService
        if ps and ps.setActiveAnchors then
            ps.setActiveAnchors(not (ps.isMoving == true), "all")
        end
    elseif catIdx == 9 then
        local we = EAM.Services and EAM.Services.WeaponEnchantService
        if we and we.setActiveAnchors then
            we.setActiveAnchors(not (we.isMoving == true))
        end
    elseif catIdx == 10 then
        local ts = EAM.Services and EAM.Services.TotemService
        if ts and ts.setActiveAnchors then
            ts.setActiveAnchors(not (ts.isMoving == true))
        end
    elseif catIdx == 11 then
        local sf = EAM.Services and EAM.Services.SynergyFocusService
        if sf and sf.setActiveAnchors then
            sf.setActiveAnchors(not (sf.isMoving == true))
        end
    elseif catIdx == 12 then
        local gc = EAM.Services and EAM.Services.GroupCapAuraService
        if gc and gc.setActiveAnchors then
            gc.setActiveAnchors(not (gc.isMoving == true))
        end
    end
end

function Builders.resetCategoryPosition(catIdx)
    local sv = getSV()
    if catIdx >= 1 and catIdx <= 6 then
        local fKey = getCategoryFrameKey(catIdx)
        local defaults = {
            selfAura = { point = "CENTER", x = 0, y = 120 },
            targetAura = { point = "CENTER", x = 0, y = 200 },
            spellCooldown = { point = "CENTER", x = 0, y = -120 },
            itemCooldown = { point = "CENTER", x = 0, y = -170 },
            groundEffect = { point = "CENTER", x = 0, y = -220 },
        }
        local def = fKey and defaults[fKey]
        if def and EAM.db and EAM.db.layout and EAM.db.layout.frames then
            EAM.db.layout.frames[fKey] = EAM.db.layout.frames[fKey] or {}
            EAM.db.layout.frames[fKey].point = def.point
            EAM.db.layout.frames[fKey].x = def.x
            EAM.db.layout.frames[fKey].y = def.y
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            local r = EAM.UI and EAM.UI.Renderer
            if r and r.applyFramePositions then r.applyFramePositions() end
            if r and r.refreshPreviewLayout then r.refreshPreviewLayout() end
        end
    elseif catIdx == 7 then
        if EAM.db and EAM.db.layout and EAM.db.layout.frames then
            EAM.db.layout.frames.classPower = { point = "CENTER", x = 0, y = -60 }
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            local r = EAM.UI and EAM.UI.Renderer
            if r and r.applyFramePositions then r.applyFramePositions() end
            local prs = EAM.Services and EAM.Services.PlayerResourceService
            if prs and prs.refreshVisualState then prs.refreshVisualState("resetPosition") end
        end
    elseif catIdx == 8 then
        local ps = EAM.Services and EAM.Services.PlayerStatService
        if EAM.db and EAM.db.layout and EAM.db.layout.frames then
            EAM.db.layout.frames.playerStat = { point = "CENTER", x = 0, y = -220 }
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if ps and ps.update then ps.update() end
        end
    elseif catIdx == 9 then
        local we = EAM.Services and EAM.Services.WeaponEnchantService
        if we and we.getConfig then
            local cfg = we.getConfig()
            cfg.point, cfg.x, cfg.y = "CENTER", 120, -120
            if EAM.db and EAM.db.layout and EAM.db.layout.frames then
                EAM.db.layout.frames.weaponEnchant = { point = "CENTER", x = 120, y = -120 }
            end
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if we.update then we.update() end
            if EAM.UI.WeaponEnchantPanel and EAM.UI.WeaponEnchantPanel.refresh then
                EAM.UI.WeaponEnchantPanel.refresh()
            end
        end
    elseif catIdx == 10 then
        local ts = EAM.Services and EAM.Services.TotemService
        if ts and ts.getConfig then
            local cfg = ts.getConfig()
            cfg.point, cfg.x, cfg.y = "CENTER", 0, -240
            if EAM.db and EAM.db.layout and EAM.db.layout.frames then
                EAM.db.layout.frames.totem = { point = "CENTER", x = 0, y = -240 }
            end
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if ts.updateHUD then ts.updateHUD() end
            if EAM.UI.TotemPanel and EAM.UI.TotemPanel.refresh then
                EAM.UI.TotemPanel.refresh()
            end
        end
    elseif catIdx == 11 then
        local sf = EAM.Services and EAM.Services.SynergyFocusService
        if sf and sf.getConfig then
            local cfg = sf.getConfig()
            cfg.point, cfg.x, cfg.y = "CENTER", 0, -180
            if EAM.db and EAM.db.layout and EAM.db.layout.frames then
                EAM.db.layout.frames.synergyFocus = { point = "CENTER", x = 0, y = -180 }
            end
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if sf.updateHUD then sf.updateHUD("resetPosition") end
            if EAM.UI.SynergyFocusPanel and EAM.UI.SynergyFocusPanel.refresh then
                EAM.UI.SynergyFocusPanel.refresh()
            end
        end
    elseif catIdx == 12 then
        local gc = EAM.Services and EAM.Services.GroupCapAuraService
        if gc and gc.getConfig then
            local cfg = gc.getConfig()
            cfg.point, cfg.x, cfg.y = "CENTER", 0, 160
            if EAM.db and EAM.db.layout and EAM.db.layout.frames then
                EAM.db.layout.frames.groupCapAura = { point = "CENTER", x = 0, y = 160 }
            end
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if gc.updateHUD then gc.updateHUD("resetPosition") end
            if EAM.UI.GroupCapAuraPanel and EAM.UI.GroupCapAuraPanel.refresh then
                EAM.UI.GroupCapAuraPanel.refresh()
            end
        end
    end
end

local STAT_STYLE_KEYS = {
    "fontSize", "textColor", "barColor", "barGradientStart", "barGradientEnd",
    "useBarGradient", "showIcon", "showBar", "barHeight", "barWidth", "decimals", "shortNumber",
}

local function copyValue(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, val in pairs(v) do
        t[k] = copyValue(val)
    end
    return t
end

local function getStatCfg(statKey)
    local ps = EAM.Services and EAM.Services.PlayerStatService
    if not ps or not ps.getPlayerStatsConfig then return nil end
    local statsCfg = ps.getPlayerStatsConfig()
    if not statsCfg then return nil end
    statsCfg[statKey] = statsCfg[statKey] or {}
    return statsCfg[statKey]
end

local function copyStatStyle(statKey)
    local cfg = getStatCfg(statKey)
    if not cfg then return end
    statStyleClipboard = {}
    for i = 1, #STAT_STYLE_KEYS do
        local k = STAT_STYLE_KEYS[i]
        if cfg[k] ~= nil then
            statStyleClipboard[k] = copyValue(cfg[k])
        end
    end
end

local function pasteStatStyle(statKey)
    if not statStyleClipboard then return end
    local cfg = getStatCfg(statKey)
    if not cfg then return end
    for i = 1, #STAT_STYLE_KEYS do
        local k = STAT_STYLE_KEYS[i]
        if statStyleClipboard[k] ~= nil then
            cfg[k] = copyValue(statStyleClipboard[k])
        end
    end
    local sv = getSV()
    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
    local ps = EAM.Services and EAM.Services.PlayerStatService
    if ps and ps.update then ps.update() end
    local panel = EAM.UI and EAM.UI.PlayerStatPanel
    if panel and panel.refreshListAndDetail then
        panel.refreshListAndDetail(statKey)
    elseif panel and panel.refreshList then
        panel.refreshList()
    end
end

local function resolveAlertTitle(data)
    if not data then return "Unknown", nil end
    local isSlot = (data.slotID ~= nil) or (data.itemType == "SLOT")
    if isSlot then
        return string.format("%s [%s %s]", localized("EAM_SLOT_LABEL_SHORT", "裝備:"), tostring(data.slotID), ""), nil
    end
    if data.kind == "itemCooldown" or (data.itemID and not data.spellID) then
        local cItem = _G.C_Item
        local name = cItem and cItem.GetItemNameByID and cItem.GetItemNameByID(data.itemID)
        if isSafeString(name) and name ~= "" then
            return string.format("%s [%d]", name, data.itemID), nil
        end
        return string.format("%s%d [%d]", localized("EAM_ITEM_PREFIX", "物品 "), data.itemID or 0, data.itemID or 0), data.itemID
    end
    if data.spellID then
        local cSpell = _G.C_Spell
        local info = cSpell and cSpell.GetSpellInfo and cSpell.GetSpellInfo(data.spellID)
        local name = info and info.name
        if isSafeString(name) and name ~= "" then
            return string.format("%s [%d]", name, data.spellID), nil
        end
        return string.format("%s%d [%d]", localized("EAM_OPT_COND_SPELL_NAME", "法術 "), data.spellID, data.spellID), nil
    end
    return localized("EAM_OPT_UNKNOWN", "Unknown"), nil
end

local function buildSynergySubmenuItems(newActions, appendCallback)
    local sfs = EAM.Services and EAM.Services.SynergyFocusService
    local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
    local sub = {}
    if type(newActions) == "table" then
        for i = 1, #newActions do
            sub[#sub + 1] = newActions[i]
        end
    end
    if sfs and type(sfs.getActiveEntries) == "function" and type(appendCallback) == "function" then
        local entries = sfs.getActiveEntries()
        local maxLinked = sfs.MAX_LINKED_PER_GROUP or 4
        local addedSep = false
        for i = 1, #entries do
            local entry = entries[i]
            if entry and entry.id then
                local count = (type(entry.linkedItems) == "table") and #entry.linkedItems or 0
                if count < maxLinked then
                    if not addedSep and #sub > 0 then
                        sub[#sub + 1] = { kind = "separator" }
                        addedSep = true
                    end
                    local label = (isSafeString(entry.label) and entry.label ~= "") and entry.label or entry.id
                    local targetId = entry.id
                    sub[#sub + 1] = {
                        kind = "action",
                        text = string.format("%s%s (%d/%d)", localized("EAM_CTX_ADD_SYNERGY_APPEND", "加入至聯動組："), label, count, maxLinked),
                        func = function()
                            local ok = appendCallback(targetId)
                            if ok and sfp and sfp.open then sfp.open(targetId) end
                        end,
                    }
                end
            end
        end
    end
    return sub
end

-- ============================================================================
-- 候選 #1：6 大監控清單列（itemFrame）
-- ============================================================================
function Builders.openAlertRowMenu(owner, data, categoryIdx)
    if not data then return false, "noData" end
    local catIdx = categoryIdx or (EAM.UI.Options and EAM.UI.Options.currentCategory) or 1
    return ContextMenu.open(owner, function()
        local options = EAM.UI and EAM.UI.Options
        local sv = getSV()
        local gs = EAM.Services and EAM.Services.GroupService
        local title, missingItemID = resolveAlertTitle(data)
        local items = {
            {
                kind = "title",
                text = title,
                itemHydrationID = missingItemID,
                itemHydrationFormat = function(loadedName)
                    return string.format("%s [%d]", loadedName, missingItemID or 0)
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_OPEN_CONDITIONS", "開啟細部條件設定"),
                func = function()
                    if options then
                        if options.ensureCreated then options.ensureCreated() end
                        if options.openConditionsFrame then options.openConditionsFrame(data) end
                    end
                end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_ENABLE_ALERT", "啟用此監控"),
                keepOpen = true,
                checked = function() return data.enabled ~= false end,
                func = function()
                    data.enabled = not (data.enabled ~= false)
                    if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                    if options and options.refreshList then options.refreshList() end
                end,
            },
            { kind = "separator" },
        }

        if catIdx >= 1 and catIdx <= 3 then
            local unit = (catIdx == 3) and "target" or "player"
            if catIdx <= 2 then
                items[#items + 1] = {
                    kind = "submenu",
                    text = localized("EAM_CTX_UNIT_SCOPE", "自身光環單位對象"),
                    items = function()
                        local scopes = {
                            { value = "PLAYER_ONLY", label = localized("EAM_UNIT_SCOPE_PLAYER", "僅玩家") },
                            { value = "PET_ONLY", label = localized("EAM_UNIT_SCOPE_PET", "僅寵物") },
                            { value = "PLAYER_AND_PET", label = localized("EAM_UNIT_SCOPE_BOTH", "僅玩家及寵物") },
                        }
                        local sub = {}
                        for i = 1, #scopes do
                            local s = scopes[i]
                            sub[#sub + 1] = {
                                kind = "radio",
                                text = s.label,
                                keepOpen = true,
                                checked = function() return (data.unitScope or "PLAYER_AND_PET") == s.value end,
                                func = function()
                                    data.unitScope = s.value
                                    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                                    local router = EAM.Modules and EAM.Modules.EventRouter
                                    if router and router.fire then router.fire("EAM_AURA_CONFIG_CHANGED", EAM.db and EAM.db.revision or 0) end
                                    if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                                end,
                            }
                        end
                        return sub
                    end,
                }
            end
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_AURA_POLARITY", "光環極性"),
                items = function()
                    return {
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_AUTO", "自動（依單位預設）"),
                            keepOpen = true,
                            checked = function() return data.auraFilter == nil end,
                            func = function()
                                data.auraFilter = nil
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "auraFilter", nil) end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                        {
                            kind = "radio",
                            text = "HELPFUL (Buff)",
                            keepOpen = true,
                            checked = function() return data.auraFilter == "HELPFUL" end,
                            func = function()
                                data.auraFilter = "HELPFUL"
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "auraFilter", "HELPFUL") end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                        {
                            kind = "radio",
                            text = "HARMFUL (Debuff)",
                            tooltip = (catIdx <= 2) and localized("EAM_CTX_PLAYER_HARMFUL_TIP", "Native 模式下玩家單法術 HARMFUL 僅 NeverSecret 生效") or nil,
                            keepOpen = true,
                            checked = function() return data.auraFilter == "HARMFUL" end,
                            func = function()
                                data.auraFilter = "HARMFUL"
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "auraFilter", "HARMFUL") end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                    }
                end,
            }
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_HIDE_OOC", "脫戰隱藏"),
                items = function()
                    return {
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_FOLLOW_GLOBAL", "跟隨全域設定"),
                            keepOpen = true,
                            checked = function() return data.hideAuraOutsideCombat == nil end,
                            func = function()
                                data.hideAuraOutsideCombat = nil
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "hideAuraOutsideCombat", nil) end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_SHOW_OOC", "脫戰仍顯示"),
                            keepOpen = true,
                            checked = function() return data.hideAuraOutsideCombat == false end,
                            func = function()
                                data.hideAuraOutsideCombat = false
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "hideAuraOutsideCombat", false) end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_HIDE_OOC_ON", "僅戰鬥中顯示"),
                            keepOpen = true,
                            checked = function() return data.hideAuraOutsideCombat == true end,
                            func = function()
                                data.hideAuraOutsideCombat = true
                                if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "hideAuraOutsideCombat", true) end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        },
                    }
                end,
            }
            items[#items + 1] = {
                kind = "checkbox",
                text = localized("EAM_CTX_FROM_PLAYER", "僅顯示玩家施放"),
                keepOpen = true,
                checked = function() return data.fromPlayer == true end,
                func = function()
                    data.fromPlayer = not (data.fromPlayer == true)
                    if sv and sv.updateAuraBehavior then sv.updateAuraBehavior(unit, data.spellID, "fromPlayer", data.fromPlayer) end
                    if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                end,
            }
        else
            local isGround = (catIdx == 6 or data.kind == "groundEffect")
            local field = isGround and "groundEffectPreRender" or "cooldownPreRender"
            local function updateCdField(key, val)
                data[key] = val
                if isGround then
                    if sv and sv.updateGroundEffectBehavior then sv.updateGroundEffectBehavior(data.spellID, key, val) end
                elseif catIdx == 4 or data.kind == "spellCooldown" then
                    if sv and sv.updateCooldownBehavior then sv.updateCooldownBehavior(data.spellID, key, val) end
                elseif catIdx == 5 or data.kind == "itemCooldown" then
                    if sv and sv.updateItemCooldownBehavior then sv.updateItemCooldownBehavior(data.slotID or data.itemID or data.id, key, val) end
                end
                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                if options and options.refreshList then options.refreshList() end
            end
            items[#items + 1] = {
                kind = "checkbox",
                text = localized("EAM_CTX_PRERENDER", "預渲染佔位"),
                keepOpen = true,
                checked = function()
                    if type(data[field]) == "boolean" then return data[field] end
                    local cfg = EAM.db and EAM.db.config
                    if cfg and type(cfg[field]) == "boolean" then return cfg[field] end
                    return true
                end,
                func = function()
                    local cur = true
                    if type(data[field]) == "boolean" then
                        cur = data[field]
                    elseif EAM.db and EAM.db.config and type(EAM.db.config[field]) == "boolean" then
                        cur = EAM.db.config[field]
                    end
                    updateCdField(field, not cur)
                end,
            }
            if catIdx == 4 or catIdx == 5 then
                local triFields = {
                    { key = "showSCDOutsideCombat", label = localized("EAM_CTX_SHOW_SCD_OOC", "非戰鬥顯示") },
                    { key = "glowSCDWhenUsable", label = localized("EAM_CTX_GLOW_USABLE", "可用時發光") },
                    { key = "cooldownRemoveAura", label = localized("EAM_CTX_REMOVE_ON_CD", "冷卻完成移除") },
                }
                for i = 1, #triFields do
                    local tf = triFields[i]
                    items[#items + 1] = {
                        kind = "submenu",
                        text = tf.label,
                        items = function()
                            return {
                                {
                                    kind = "radio",
                                    text = localized("EAM_CTX_FOLLOW_GLOBAL", "跟隨全域設定"),
                                    keepOpen = true,
                                    checked = function() return data[tf.key] == nil end,
                                    func = function() updateCdField(tf.key, nil) end,
                                },
                                {
                                    kind = "radio",
                                    text = localized("EAM_CTX_FORCE_ON", "強制開啟"),
                                    keepOpen = true,
                                    checked = function() return data[tf.key] == true end,
                                    func = function() updateCdField(tf.key, true) end,
                                },
                                {
                                    kind = "radio",
                                    text = localized("EAM_CTX_FORCE_OFF", "強制關閉"),
                                    keepOpen = true,
                                    checked = function() return data[tf.key] == false end,
                                    func = function() updateCdField(tf.key, false) end,
                                },
                            }
                        end,
                    }
                end
            end
        end

        items[#items + 1] = { kind = "separator" }
        items[#items + 1] = {
            kind = "submenu",
            text = localized("EAM_CTX_ORDER", "調整順位"),
            items = function()
                return {
                    { kind = "action", text = localized("EAM_CTX_MOVE_TOP", "移至最頂"), func = function() if options and options.moveAlertOrder then options.moveAlertOrder(data, "top") end end },
                    { kind = "action", text = localized("EAM_CTX_MOVE_UP", "上移一位"), func = function() if options and options.moveAlertOrder then options.moveAlertOrder(data, -1) end end },
                    { kind = "action", text = localized("EAM_CTX_MOVE_DOWN", "下移一位"), func = function() if options and options.moveAlertOrder then options.moveAlertOrder(data, 1) end end },
                    { kind = "action", text = localized("EAM_CTX_MOVE_BOTTOM", "移至最底"), func = function() if options and options.moveAlertOrder then options.moveAlertOrder(data, "bottom") end end },
                }
            end,
        }

        if gs and type(gs.getGroups) == "function" then
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_GROUPS", "群組歸屬"),
                items = function()
                    local groups = gs.getGroups() or {}
                    local sub = {}
                    for i = 1, #groups do
                        local g = groups[i]
                        local gName = (g.nameKey and EAM.L and EAM.L[g.nameKey]) or g.name or g.id
                        sub[#sub + 1] = {
                            kind = "checkbox",
                            text = tostring(gName),
                            keepOpen = true,
                            checked = function()
                                if type(data.groups) ~= "table" then return false end
                                for j = 1, #data.groups do
                                    if data.groups[j] == g.id then return true end
                                end
                                return false
                            end,
                            func = function()
                                gs.toggleSpellGroup(data, g.id)
                                if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                                if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                            end,
                        }
                    end
                    return sub
                end,
            }
        end

        items[#items + 1] = {
            kind = "submenu",
            text = localized("EAM_CTX_ADD_SYNERGY", "★ 加入聯動焦點模組…"),
            items = function()
                local sfs = EAM.Services and EAM.Services.SynergyFocusService
                local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                local mode = (catIdx == 5 or data.itemID or data.slotID) and "item" or "dualState"
                local actions = {}
                if data.spellID and (catIdx <= 4) then
                    actions[#actions + 1] = {
                        kind = "action",
                        text = localized("EAM_CTX_ADD_SYNERGY_DUAL", "建立同技能雙態焦點（光環＋冷卻）"),
                        func = function()
                            if sfs and sfs.addFromAlert then
                                local ok, entry = sfs.addFromAlert(data, "dualState")
                                if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                            end
                        end,
                    }
                end
                actions[#actions + 1] = {
                    kind = "action",
                    text = localized("EAM_CTX_ADD_SYNERGY_EDIT", "以此項目建立焦點並開啟編輯器"),
                    func = function()
                        if sfs and sfs.addFromAlert then
                            local ok, entry = sfs.addFromAlert(data, mode)
                            if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                        end
                    end,
                }
                return buildSynergySubmenuItems(actions, function(targetId)
                    if sfs and sfs.appendAlertToEntry then
                        return sfs.appendAlertToEntry(targetId, data, mode)
                    end
                    return false
                end)
            end,
        }
        if data.spellID and catIdx <= 3 then
            items[#items + 1] = {
                kind = "action",
                text = localized("EAM_CTX_ADD_GROUP_CAP", "★ 加入隊友定額光環追蹤"),
                func = function()
                    local gcs = EAM.Services and EAM.Services.GroupCapAuraService
                    local gcp = EAM.UI and EAM.UI.GroupCapAuraPanel
                    if gcs and gcs.addFromAlert then
                        local ok = gcs.addFromAlert(data)
                        if ok and gcp and gcp.open then gcp.open() end
                    end
                end,
            }
        end
        items[#items + 1] = {
            kind = "action",
            text = localized("EAM_CTX_COPY_ID", "填入輸入框並全選 ID (Ctrl+C)"),
            func = function()
                local idVal = data.slotID or data.spellID or data.itemID
                if idVal and options and options.focusAddEditBox then
                    options.focusAddEditBox(idVal)
                end
            end,
        }
        items[#items + 1] = { kind = "separator" }
        items[#items + 1] = {
            kind = "action",
            danger = true,
            text = localized("EAM_CTX_REMOVE_ALERT", "移除此監控"),
            func = function()
                local idVal = data.slotID or data.spellID or data.itemID
                if idVal and options and options.removeAlertFromCurrentCategory then
                    options.removeAlertFromCurrentCategory(idVal)
                end
            end,
        }
        return items
    end)
end

-- ============================================================================
-- 候選 #2：小地圖按鈕（方案 A 快捷選單）
-- ============================================================================
function Builders.openMinimapMenu(owner)
    return ContextMenu.open(owner, function()
        local options = EAM.UI and EAM.UI.Options
        local sv = getSV()
        local mc = EAM.Modules and EAM.Modules.ModuleController
        local theme = EAM.UI and EAM.UI.Theme
        local verLabel = EAM.isForever and "Forever 1.60.1" or "Retail 12.1.7"

        return {
            { kind = "title", text = "EventAlertMod (" .. verLabel .. ")" },
            {
                kind = "action",
                text = localized("EAM_CTX_TOGGLE_OPTIONS", "開啟／關閉主設定面板"),
                func = function()
                    if options and options.open then options.open() end
                end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_MOVE_ALL", "全部移動模式"),
                keepOpen = true,
                checked = isAnyMoveModeActive,
                func = Builders.toggleAllMoveMode,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_PREVIEW", "效果預覽視窗"),
                keepOpen = true,
                checked = function()
                    local p = EAM.UI and EAM.UI.PreviewPanel
                    return p and p.frame and p.frame:IsShown() == true
                end,
                func = function()
                    local p = EAM.UI and EAM.UI.PreviewPanel
                    if not p then return end
                    if p.frame and p.frame:IsShown() then
                        if p.hide then p.hide() end
                    else
                        if p.show then p.show() elseif p.open then p.open() end
                    end
                end,
            },
            { kind = "separator" },
            {
                kind = "submenu",
                text = localized("EAM_CTX_MODULES", "核心模組開關"),
                items = function()
                    local sub = {}
                    local opts = mc and mc.ModuleOptions or {}
                    for i = 1, #opts do
                        local m = opts[i]
                        sub[#sub + 1] = {
                            kind = "checkbox",
                            text = localized(m.labelKey, m.key),
                            keepOpen = true,
                            checked = function() return mc.isEnabled(m.key) end,
                            func = function()
                                if sv and sv.updateModuleToggle then
                                    sv.updateModuleToggle(m.key, not mc.isEnabled(m.key))
                                end
                            end,
                        }
                    end
                    return sub
                end,
            },
            {
                kind = "submenu",
                text = localized("EAM_CTX_THEME", "介面主題 (11 套)"),
                items = function()
                    local sub = {}
                    local tOpts = theme and theme.ThemeOptions or {}
                    for i = 1, #tOpts do
                        local t = tOpts[i]
                        sub[#sub + 1] = {
                            kind = "radio",
                            text = localized(t.labelKey, t.label),
                            keepOpen = true,
                            checked = function() return theme.getSelection() == t.value end,
                            func = function()
                                if sv and sv.updateTheme then
                                    sv.updateTheme(t.value)
                                end
                                if options and options.refreshThemeDropdown then
                                    options.refreshThemeDropdown()
                                end
                            end,
                        }
                    end
                    return sub
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                text = localized("EAM_SYNERGY_OPEN", "★ 聯動焦點監控 (Focus Synergy)"),
                func = function()
                    if EAM.UI.closeAllSidePanels then EAM.UI.closeAllSidePanels("synergyFocus") end
                    local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                    if sfp and sfp.open then sfp.open() end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_GROUP_CAP_OPEN", "★ 隊友定額光環追蹤 (Group Cap)"),
                func = function()
                    if EAM.UI.closeAllSidePanels then EAM.UI.closeAllSidePanels("groupCapAura") end
                    local gcp = EAM.UI and EAM.UI.GroupCapAuraPanel
                    if gcp and gcp.open then gcp.open() end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_OPT_PROFILE_BTN", "Profile 匯入／匯出"),
                func = function()
                    if EAM.UI.closeAllSidePanels then EAM.UI.closeAllSidePanels("profile") end
                    local p = EAM.UI and EAM.UI.ProfileCodecPanel
                    if p and p.open then p.open() end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_OPT_DEBUG_CENTER_BTN", "除錯與測試診斷中心"),
                func = function()
                    if EAM.UI.closeAllSidePanels then EAM.UI.closeAllSidePanels("debug") end
                    local d = EAM.UI and EAM.UI.DebugCenterPanel
                    if d and d.open then d.open() end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_PROMPT_EXPORT", "系統診斷匯出 (PromptExport)"),
                func = function()
                    local pe = EAM.Debug and EAM.Debug.PromptExport
                    if pe and pe.openWindow then pe.openWindow() end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_SHOWCASE_MENU_ENTRY", "展示截圖攝影棚 (Showcase)"),
                func = function()
                    local studio = EAM.UI and EAM.UI.ShowcaseStudio
                    if studio and studio.open then studio.open("core") end
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                text = localized("EAM_CTX_RESET_WINDOW", "重置主視窗位置"),
                func = function()
                    if options and options.resetPosition then options.resetPosition() end
                end,
            },
            {
                kind = "action",
                danger = true,
                text = localized("EAM_CTX_HIDE_MINIMAP", "隱藏小地圖按鈕"),
                func = function()
                    if EAM.db and EAM.db.config then
                        EAM.db.config.showMinimapButton = false
                    end
                    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                    if EAM.UI.MinimapButton and EAM.UI.MinimapButton.Hide then
                        EAM.UI.MinimapButton:Hide()
                    end
                end,
            },
        }
    end)
end

-- ============================================================================
-- 候選 #3：角色屬性左側動態列（Retail 23 / Forever 28）
-- ============================================================================
function Builders.openStatRowMenu(owner, statKey)
    if not statKey then return false, "noStatKey" end
    return ContextMenu.open(owner, function()
        local ps = EAM.Services and EAM.Services.PlayerStatService
        local panel = EAM.UI and EAM.UI.PlayerStatPanel
        local def = ps and ps.DEFINITIONS and ps.DEFINITIONS[statKey]
        local cfg = getStatCfg(statKey)
        if not def or not cfg then return {} end

        local labelStr = (EAM.L and def.labelKey and EAM.L[def.labelKey]) or def.defaultLabel or statKey
        local val = ps.getStatValue and ps.getStatValue(statKey) or 0
        local valStr = ps.formatStatNumber and ps.formatStatNumber(val, def.format, cfg.decimals, cfg.shortNumber, def.suffix) or tostring(val)
        local sv = getSV()

        local function commitStat()
            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            if ps.update then ps.update() end
            if panel and panel.refreshListAndDetail then
                panel.refreshListAndDetail(statKey)
            elseif panel and panel.refreshList then
                panel.refreshList()
            end
        end

        return {
            { kind = "title", text = string.format("%s (%s)", tostring(labelStr), tostring(valStr)) },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_ENABLE_STAT", "啟用此屬性"),
                keepOpen = true,
                checked = function() return cfg.enabled == true end,
                func = function() cfg.enabled = not (cfg.enabled == true); commitStat() end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_SHOW_ICON", "顯示圖示"),
                keepOpen = true,
                checked = function() return cfg.showIcon ~= false end,
                func = function() cfg.showIcon = (cfg.showIcon == false); commitStat() end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_SHOW_BAR", "顯示進度條"),
                keepOpen = true,
                checked = function() return cfg.showBar == true end,
                func = function() cfg.showBar = not (cfg.showBar == true); commitStat() end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_CUSTOM_POS", "使用獨立位置"),
                keepOpen = true,
                checked = function() return cfg.useCustomPos == true end,
                func = function() cfg.useCustomPos = not (cfg.useCustomPos == true); commitStat() end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_MOVE_THIS", "單獨移動此屬性錨點"),
                func = function()
                    cfg.useCustomPos = true
                    cfg.enabled = true
                    if ps.setActiveAnchors then ps.setActiveAnchors(true, statKey) end
                end,
            },
            { kind = "separator" },
            {
                kind = "submenu",
                text = localized("EAM_CTX_ORDER", "調整順位"),
                items = function()
                    return {
                        { kind = "action", text = localized("EAM_CTX_MOVE_TOP", "移至最頂"), func = function() if panel and panel.moveStatOrder then panel.moveStatOrder(statKey, "top") end end },
                        { kind = "action", text = localized("EAM_CTX_MOVE_UP", "上移一位"), func = function() if panel and panel.moveStatOrder then panel.moveStatOrder(statKey, -1) end end },
                        { kind = "action", text = localized("EAM_CTX_MOVE_DOWN", "下移一位"), func = function() if panel and panel.moveStatOrder then panel.moveStatOrder(statKey, 1) end end },
                        { kind = "separator" },
                        { kind = "action", text = localized("EAM_CTX_RESET_ORDER", "重置全部順序"), func = function() if panel and panel.resetStatOrder then panel.resetStatOrder() end end },
                    }
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_COPY_STYLE", "複製此屬性外觀樣式"),
                func = function() copyStatStyle(statKey) end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_PASTE_STYLE", "貼上外觀樣式"),
                disabled = (statStyleClipboard == nil),
                func = function() pasteStatStyle(statKey) end,
            },
            {
                kind = "submenu",
                text = localized("EAM_CTX_ADD_SYNERGY", "★ 加入聯動焦點模組…"),
                items = function()
                    local sfs = EAM.Services and EAM.Services.SynergyFocusService
                    local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                    return buildSynergySubmenuItems({
                        {
                            kind = "action",
                            text = localized("EAM_CTX_ADD_SYNERGY_NEW_STAT", "以此屬性建立新聯動組"),
                            func = function()
                                if sfs and sfs.addFromStat then
                                    local ok, entry = sfs.addFromStat(statKey)
                                    if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                                end
                            end,
                        },
                    }, function(targetId)
                        if sfs and sfs.addFromStat then
                            return sfs.addFromStat(statKey, targetId)
                        end
                        return false
                    end)
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                danger = true,
                text = localized("EAM_CTX_RESET_DEFAULT", "還原單項預設值"),
                func = function()
                    if panel and panel.resetSingleStatDefault then
                        panel.resetSingleStatDefault(statKey)
                    end
                end,
            },
        }
    end)
end

-- ============================================================================
-- 候選 #4：群組管理左右清單列
-- ============================================================================
function Builders.openGroupRowMenu(owner, groupData)
    if not groupData then return false, "noGroup" end
    return ContextMenu.open(owner, function()
        local gs = EAM.Services and EAM.Services.GroupService
        local sv = getSV()
        local panel = EAM.UI and EAM.UI.GroupManagerPanel
        local displayName = (groupData.nameKey and EAM.L and EAM.L[groupData.nameKey]) or groupData.name or groupData.id
        return {
            { kind = "title", text = tostring(displayName) },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_ENABLE_GROUP", "啟用此群組"),
                keepOpen = true,
                checked = function() return groupData.enabled ~= false end,
                func = function()
                    if gs and gs.setGroupEnabled then gs.setGroupEnabled(groupData.id, not (groupData.enabled ~= false)) end
                    if panel and panel.refresh then panel.refresh() end
                end,
            },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_COMBAT_ONLY", "僅戰鬥中顯示"),
                keepOpen = true,
                checked = function() return groupData.inCombatOnly == true end,
                func = function()
                    local nextVal = not (groupData.inCombatOnly == true)
                    if sv and sv.setGroupProperty then
                        sv.setGroupProperty(groupData.id, "inCombatOnly", nextVal)
                    else
                        groupData.inCombatOnly = nextVal
                    end
                    if panel and panel.refresh then panel.refresh() end
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                text = localized("EAM_CTX_CLEAR_GROUP", "清空群組成員"),
                func = function()
                    local alerts = sv and sv.getActiveAlerts and sv.getActiveAlerts()
                    if type(alerts) == "table" then
                        for _, list in pairs(alerts) do
                            if type(list) == "table" then
                                for _, alert in pairs(list) do
                                    if type(alert) == "table" and type(alert.groups) == "table" then
                                        for idx = #alert.groups, 1, -1 do
                                            if alert.groups[idx] == groupData.id then
                                                table.remove(alert.groups, idx)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                    if panel and panel.refresh then panel.refresh() end
                end,
            },
            {
                kind = "action",
                danger = true,
                disabled = (groupData.isSystem == true),
                text = localized("EAM_CTX_DELETE_GROUP", "刪除此自訂群組"),
                func = function()
                    if gs and gs.deleteCustomGroup then
                        gs.deleteCustomGroup(groupData.id)
                    end
                    if panel and panel.refresh then panel.refresh() end
                end,
            },
        }
    end)
end

function Builders.openGroupSpellRowMenu(owner, item)
    if not item or not item.alert then return false, "noSpell" end
    return ContextMenu.open(owner, function()
        local gs = EAM.Services and EAM.Services.GroupService
        local sv = getSV()
        local panel = EAM.UI and EAM.UI.GroupManagerPanel
        local options = EAM.UI and EAM.UI.Options
        local gid = panel and panel.selectedGroupId
        return {
            { kind = "title", text = string.format("%s [%s]", tostring(item.name or item.spellId), tostring(item.spellId)) },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_MEMBER_OF_GROUP", "歸屬目前選定群組"),
                keepOpen = true,
                checked = function()
                    if not gid or type(item.alert.groups) ~= "table" then return false end
                    for i = 1, #item.alert.groups do
                        if item.alert.groups[i] == gid then return true end
                    end
                    return false
                end,
                func = function()
                    if gid and gs and gs.toggleSpellGroup then
                        gs.toggleSpellGroup(item.alert, gid)
                        if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                        if panel and panel.refresh then panel.refresh() end
                    end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_OPEN_CONDITIONS", "開啟細部條件設定"),
                func = function()
                    if options then
                        if options.ensureCreated then options.ensureCreated() end
                        if options.openConditionsFrame then options.openConditionsFrame(item.alert) end
                    end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_JUMP_CATEGORY", "跳轉至所屬分類"),
                func = function()
                    local catMap = {
                        playerAuras = 1,
                        targetAuras = 3,
                        spellCooldowns = 4,
                        itemCooldowns = 5,
                        groundEffects = 6,
                    }
                    local catIdx = catMap[item.kind] or 1
                    if options and options.openCategory then
                        options.openCategory(catIdx)
                    elseif options and options.open then
                        options.open()
                    end
                end,
            },
        }
    end)
end

-- ============================================================================
-- 候選 #5：主設定面板 13 大分類按鈕
-- ============================================================================
function Builders.openCategoryMenu(owner, catIdx)
    return ContextMenu.open(owner, function()
        local options = EAM.UI and EAM.UI.Options
        local defs = options and options.categoryDefinitions
        local def = defs and defs[catIdx]
        local title = (def and localized(def.key, def.fallback)) or ("Category " .. tostring(catIdx))
        local modKey = getCategoryModuleKey(catIdx)
        local mc = EAM.Modules and EAM.Modules.ModuleController
        local sv = getSV()
        local previewTab = getCategoryPreviewTab(catIdx)

        local items = {
            { kind = "title", text = title },
            {
                kind = "action",
                text = localized("EAM_CTX_OPEN_CATEGORY", "開啟此分類設定"),
                func = function()
                    if owner and owner.GetScript then
                        local fn = owner.eamBindOpts and owner.eamBindOpts.onLeftClick
                        if type(fn) == "function" then fn(owner, "LeftButton") end
                    end
                end,
            },
        }

        if modKey and mc then
            local sharedNote = (catIdx == 1 or catIdx == 2) and localized("EAM_CTX_SHARED_PLAYER_AURA", "（共用自身光環）") or ""
            items[#items + 1] = {
                kind = "checkbox",
                text = localized("EAM_CTX_ENABLE_MODULE", "啟用對應模組") .. sharedNote,
                keepOpen = true,
                checked = function() return mc.isEnabled(modKey) end,
                func = function()
                    if sv and sv.updateModuleToggle then
                        sv.updateModuleToggle(modKey, not mc.isEnabled(modKey))
                    end
                end,
            }
        end

        if catIdx >= 1 and catIdx <= 12 then
            items[#items + 1] = {
                kind = "action",
                text = localized("EAM_CTX_TOGGLE_MOVE", "切換此分類移動錨點"),
                func = function() Builders.toggleCategoryMoveMode(catIdx) end,
            }
        end

        if previewTab then
            items[#items + 1] = {
                kind = "action",
                text = localized("EAM_CTX_OPEN_PREVIEW_TAB", "開啟效果預覽對應分頁"),
                func = function()
                    local p = EAM.UI and EAM.UI.PreviewPanel
                    if p then
                        if p.show then p.show() elseif p.open then p.open() end
                        if p.selectTab then p.selectTab(previewTab) end
                    end
                end,
            }
        end

        if catIdx >= 1 and catIdx <= 6 then
            items[#items + 1] = {
                kind = "action",
                text = localized("EAM_CTX_CLEANUP_CATEGORY", "清理此分類無效項目"),
                func = function()
                    local cleanup = EAM.UI and EAM.UI.InvalidAlertCleanup
                    if cleanup and type(cleanup.openForCategory) == "function" then
                        cleanup.openForCategory(catIdx)
                    end
                end,
            }
        end

        if catIdx >= 1 and catIdx <= 12 then
            items[#items + 1] = { kind = "separator" }
            items[#items + 1] = {
                kind = "action",
                danger = true,
                text = localized("EAM_CTX_RESET_POS", "重置此分類座標"),
                func = function() Builders.resetCategoryPosition(catIdx) end,
            }
        end
        return items
    end)
end

-- ============================================================================
-- 候選 #6：職業資源左側資源列（1~5）
-- ============================================================================
function Builders.openResourceRowMenu(owner, resourceKey)
    if not resourceKey then return false, "noResourceKey" end
    return ContextMenu.open(owner, function()
        local panel = EAM.UI and EAM.UI.PlayerResourcePanel
        local pr = EAM.UI and EAM.UI.PowerRenderer
        local prs = EAM.Services and EAM.Services.PlayerResourceService
        local sv = getSV()
        local specID = (panel and panel.scope == "spec" and panel.getCurrentSpecID and panel.getCurrentSpecID()) or nil
        local cfg = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or {}
        local cap = (EAM.Services.PlayerResourceCapability and EAM.Services.PlayerResourceCapability.get and EAM.Services.PlayerResourceCapability.get(resourceKey)) or nil
        local capTag = cap and cap.mode or "NUMERIC"

        local function patch(p)
            if sv and sv.updatePlayerResourceConfig then
                sv.updatePlayerResourceConfig(resourceKey, p, specID)
            end
            if prs and prs.refreshVisualState then prs.refreshVisualState("contextMenu") end
            if panel and panel.refresh then panel.refresh() end
        end

        return {
            { kind = "title", text = string.format("%s [%s]", tostring(resourceKey), tostring(capTag)) },
            {
                kind = "checkbox",
                text = localized("EAM_CTX_ENABLE_RESOURCE", "啟用此資源"),
                keepOpen = true,
                checked = function()
                    local cur = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or cfg
                    return cur.enabled ~= false
                end,
                func = function()
                    local cur = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or cfg
                    patch({ enabled = not (cur.enabled ~= false) })
                end,
            },
            {
                kind = "submenu",
                text = localized("EAM_CTX_DISPLAY_MODE", "顯示模式"),
                items = function()
                    local modes = {
                        { value = "AUTO", label = localized("EAM_CTX_MODE_AUTO", "自動") },
                        { value = "BAR", label = localized("EAM_CTX_MODE_BAR", "條形") },
                        { value = "POINTS", label = localized("EAM_CTX_MODE_POINTS", "點數") },
                    }
                    local sub = {}
                    for i = 1, #modes do
                        local m = modes[i]
                        sub[#sub + 1] = {
                            kind = "radio",
                            text = m.label,
                            keepOpen = true,
                            checked = function()
                                local cur = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or cfg
                                return (cur.displayMode or "AUTO") == m.value
                            end,
                            func = function() patch({ displayMode = m.value }) end,
                        }
                    end
                    return sub
                end,
            },
            {
                kind = "submenu",
                text = localized("EAM_CTX_ORIENTATION", "排列方向"),
                items = function()
                    return {
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_HORIZONTAL", "水平"),
                            keepOpen = true,
                            checked = function()
                                local cur = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or cfg
                                return (cur.orientation or "HORIZONTAL") == "HORIZONTAL"
                            end,
                            func = function() patch({ orientation = "HORIZONTAL" }) end,
                        },
                        {
                            kind = "radio",
                            text = localized("EAM_CTX_VERTICAL", "垂直"),
                            keepOpen = true,
                            checked = function()
                                local cur = (prs and prs.getEffectiveConfig and prs.getEffectiveConfig(resourceKey)) or cfg
                                return cur.orientation == "VERTICAL"
                            end,
                            func = function() patch({ orientation = "VERTICAL" }) end,
                        },
                    }
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_MOVE_RESOURCE", "單獨移動此資源錨點"),
                func = function()
                    if pr and pr.setActiveAnchors then pr.setActiveAnchors(true, resourceKey) end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_TOGGLE_SCOPE", "切換設定範圍（專精／全職業）"),
                func = function()
                    if panel and panel.toggleScope then
                        panel.toggleScope()
                    elseif panel then
                        panel.scope = (panel.scope == "spec") and "class" or "spec"
                        if panel.refresh then panel.refresh() end
                    end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_ZERO_OFFSET", "歸零偏移 (0, 0)"),
                func = function() patch({ offsetX = 0, offsetY = 0 }) end,
            },
            {
                kind = "submenu",
                text = localized("EAM_CTX_ADD_SYNERGY", "★ 加入聯動焦點模組…"),
                items = function()
                    local sfs = EAM.Services and EAM.Services.SynergyFocusService
                    local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                    return buildSynergySubmenuItems({
                        {
                            kind = "action",
                            text = localized("EAM_CTX_ADD_SYNERGY_NEW_RES", "以此資源建立新聯動組"),
                            func = function()
                                if sfs and sfs.addFromResource then
                                    local ok, entry = sfs.addFromResource(resourceKey)
                                    if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                                end
                            end,
                        },
                    }, function(targetId)
                        if sfs and sfs.addFromResource then
                            return sfs.addFromResource(resourceKey, targetId)
                        end
                        return false
                    end)
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                danger = true,
                text = localized("EAM_CTX_RESET_DEFAULT", "還原此資源預設值"),
                func = function()
                    patch({ enabled = true, displayMode = "AUTO", orientation = "HORIZONTAL", useCustomPos = false, offsetX = 0, offsetY = 0 })
                end,
            },
        }
    end)
end

-- ============================================================================
-- 候選 #7：全量法術庫樹狀節點
-- ============================================================================
function Builders.openCatalogSpecMenu(owner, specId, spellList)
    return ContextMenu.open(owner, function()
        local panel = EAM.UI and EAM.UI.SpellCatalogTreePanel
        local nodeKey = "spec_" .. tostring(specId)
        local isExpanded = panel and (panel.allExpanded or (panel.expandedNodes[nodeKey] ~= false))
        return {
            { kind = "title", text = string.format("%s %s", localized("EAM_CTX_SPEC_PREFIX", "專精"), tostring(specId)) },
            {
                kind = "action",
                text = isExpanded and localized("EAM_CTX_COLLAPSE", "收合此專精") or localized("EAM_CTX_EXPAND", "展開此專精"),
                func = function()
                    if panel and panel.setSpecExpanded then panel.setSpecExpanded(specId, not isExpanded) end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_EXPAND_ALL", "全部展開"),
                func = function()
                    if panel and panel.setAllExpanded then panel.setAllExpanded(true) end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_COLLAPSE_ALL", "全部收合"),
                func = function()
                    if panel and panel.setAllExpanded then panel.setAllExpanded(false) end
                end,
            },
            { kind = "separator" },
            {
                kind = "action",
                text = localized("EAM_CTX_CHECK_ALL_SPEC", "全選此專精法術"),
                func = function()
                    if panel and panel.setSpecSpellsChecked then panel.setSpecSpellsChecked(spellList, true) end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_UNCHECK_ALL_SPEC", "取消全選此專精法術"),
                func = function()
                    if panel and panel.setSpecSpellsChecked then panel.setSpecSpellsChecked(spellList, false) end
                end,
            },
        }
    end)
end

function Builders.openCatalogSpellMenu(owner, sid)
    return ContextMenu.open(owner, function()
        local panel = EAM.UI and EAM.UI.SpellCatalogTreePanel
        local cSpell = _G.C_Spell
        local info = cSpell and cSpell.GetSpellInfo and cSpell.GetSpellInfo(sid)
        local name = (info and isSafeString(info.name) and info.name) or ("Spell " .. tostring(sid))
        return {
            { kind = "title", text = string.format("%s [%s]", name, tostring(sid)) },
            {
                kind = "submenu",
                text = localized("EAM_CTX_QUICK_ADD_TO", "快速加入至模組…"),
                items = function()
                    local mods = {
                        { key = "playerAuras", label = localized("EAM_OPT_CAT_SELF", "自身增益/減益") },
                        { key = "specialAuras", label = localized("EAM_OPT_CAT_CLASS", "跨職業光環") },
                        { key = "targetAuras", label = localized("EAM_OPT_CAT_TARGET", "目標增益/減益") },
                        { key = "spellCooldowns", label = localized("EAM_OPT_CAT_SPELL_CD", "技能冷卻") },
                        { key = "groundEffects", label = localized("EAM_OPT_CAT_GROUND", "地面技能") },
                    }
                    local sub = {}
                    for i = 1, #mods do
                        local m = mods[i]
                        sub[#sub + 1] = {
                            kind = "action",
                            text = m.label,
                            func = function()
                                if panel and panel.addSpellToModule then panel.addSpellToModule(m.key, sid) end
                            end,
                        }
                    end
                    return sub
                end,
            },
            {
                kind = "action",
                danger = true,
                text = localized("EAM_CTX_REMOVE_FROM_MOD", "自目前目標模組移除"),
                func = function()
                    if panel and panel.removeSpellFromCurrentModule then panel.removeSpellFromCurrentModule(sid) end
                end,
            },
            {
                kind = "action",
                text = localized("EAM_CTX_FILL_SEARCH_ID", "填入搜尋框並全選 ID (Ctrl+C)"),
                func = function()
                    if panel and panel.setSearchTextAndSelect then panel.setSearchTextAndSelect(tostring(sid)) end
                end,
            },
        }
    end)
end

-- ============================================================================
-- 候選 #8：非原生 HUD 圖示與 5 大 Mover 之 Shift+右鍵選單（Phase 2）
-- ============================================================================
function Builders.openHudIconMenu(owner, hudKind, payload)
    return ContextMenu.open(owner, function()
        local options = EAM.UI and EAM.UI.Options
        local sv = getSV()
        if hudKind == "stat" and payload then
            local statKey = payload
            local ps = EAM.Services and EAM.Services.PlayerStatService
            local def = ps and ps.DEFINITIONS and ps.DEFINITIONS[statKey]
            local labelStr = (def and EAM.L and def.labelKey and EAM.L[def.labelKey]) or (def and def.defaultLabel) or tostring(statKey)
            return {
                { kind = "title", text = tostring(labelStr) },
                {
                    kind = "action",
                    text = localized("EAM_CTX_FOCUS_PANEL", "開啟角色屬性設定"),
                    func = function()
                        local p = EAM.UI and EAM.UI.PlayerStatPanel
                        if p and p.open then p.open() end
                        if p and p.loadStatToDetail then p.loadStatToDetail(statKey) end
                    end,
                },
                {
                    kind = "action",
                    text = localized("EAM_CTX_MOVE_THIS", "啟動屬性移動模式"),
                    func = function()
                        if ps and ps.setActiveAnchors then ps.setActiveAnchors(true, statKey) end
                    end,
                },
                {
                    kind = "submenu",
                    text = localized("EAM_CTX_ADD_SYNERGY", "★ 加入聯動焦點模組…"),
                    items = function()
                        local sfs = EAM.Services and EAM.Services.SynergyFocusService
                        local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                        return buildSynergySubmenuItems({
                            {
                                kind = "action",
                                text = localized("EAM_CTX_ADD_SYNERGY_NEW_STAT", "以此屬性建立新聯動組"),
                                func = function()
                                    if sfs and sfs.addFromStat then
                                        local ok, entry = sfs.addFromStat(statKey)
                                        if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                                    end
                                end,
                            },
                        }, function(targetId)
                            if sfs and sfs.addFromStat then
                                return sfs.addFromStat(statKey, targetId)
                            end
                            return false
                        end)
                    end,
                },
                {
                    kind = "action",
                    danger = true,
                    text = localized("EAM_CTX_PAUSE_MONITOR", "停用此屬性監控"),
                    func = function()
                        local cfg = getStatCfg(statKey)
                        if cfg then
                            cfg.enabled = false
                            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                            if ps and ps.update then ps.update() end
                        end
                    end,
                },
            }
        elseif hudKind == "weaponEnchant" then
            local we = EAM.Services and EAM.Services.WeaponEnchantService
            return {
                { kind = "title", text = localized("EAM_WEAPON_ENCHANT_TITLE", "武器臨時附魔") },
                {
                    kind = "action",
                    text = localized("EAM_CTX_FOCUS_PANEL", "開啟武器附魔設定"),
                    func = function()
                        local p = EAM.UI and EAM.UI.WeaponEnchantPanel
                        if p and p.open then p.open() end
                    end,
                },
                {
                    kind = "action",
                    text = localized("EAM_CTX_MOVE_THIS", "啟動武器附魔移動模式"),
                    func = function()
                        if we and we.setActiveAnchors then we.setActiveAnchors(true) end
                    end,
                },
                {
                    kind = "checkbox",
                    text = localized("EAM_CTX_TOGGLE_CORNER_BADGE", "顯示角落附魔小圖示"),
                    keepOpen = true,
                    checked = function()
                        local cfg = we and we.getConfig and we.getConfig()
                        return cfg and cfg.showEnchantBadge ~= false
                    end,
                    func = function()
                        local cfg = we and we.getConfig and we.getConfig()
                        if cfg then
                            cfg.showEnchantBadge = not (cfg.showEnchantBadge ~= false)
                            if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                            if we.update then we.update() end
                        end
                    end,
                },
                {
                    kind = "submenu",
                    text = localized("EAM_CTX_ADD_SYNERGY", "★ 加入聯動焦點模組…"),
                    items = function()
                        local sfs = EAM.Services and EAM.Services.SynergyFocusService
                        local sfp = EAM.UI and EAM.UI.SynergyFocusPanel
                        return buildSynergySubmenuItems({
                            {
                                kind = "action",
                                text = localized("EAM_CTX_ADD_SYNERGY_EDIT", "以此項目建立焦點並開啟編輯器"),
                                func = function()
                                    if sfs and sfs.addFromAlert then
                                        local ok, entry = sfs.addFromAlert({ slot = payload }, "weaponEnchant")
                                        if ok and entry and sfp and sfp.open then sfp.open(entry.id) end
                                    end
                                end,
                            },
                        }, function(targetId)
                            if sfs and sfs.appendAlertToEntry then
                                return sfs.appendAlertToEntry(targetId, { slot = payload }, "weaponEnchant")
                            end
                            return false
                        end)
                    end,
                },
            }
        elseif hudKind == "alert" and type(payload) == "table" then
            local raw = payload.rawAlert or payload
            local title, missingItemID = resolveAlertTitle(raw)
            return {
                {
                    kind = "title",
                    text = title,
                    itemHydrationID = missingItemID,
                },
                {
                    kind = "action",
                    text = localized("EAM_CTX_OPEN_CONDITIONS", "開啟細部條件設定"),
                    func = function()
                        if options then
                            if options.ensureCreated then options.ensureCreated() end
                            if options.openConditionsFrame then options.openConditionsFrame(raw) end
                        end
                    end,
                },
                {
                    kind = "action",
                    text = localized("EAM_CTX_MOVE_ALL", "啟動畫面移動模式"),
                    func = function()
                        local r = EAM.UI and EAM.UI.Renderer
                        if r and r.setActiveAnchors then r.setActiveAnchors("all") end
                    end,
                },
                {
                    kind = "action",
                    danger = true,
                    text = localized("EAM_CTX_PAUSE_MONITOR", "暫停此監控"),
                    func = function()
                        raw.enabled = false
                        if options and options.notifyConfigChanged then options.notifyConfigChanged() end
                    end,
                },
            }
        end
        return {}
    end, { requireUnsuppressed = true })
end

function Builders.openMoverMenu(owner, moverKind, frameKey)
    return ContextMenu.open(owner, function()
        local sv = getSV()
        local items = {
            { kind = "title", text = string.format("%s [%s]", localized("EAM_CTX_MOVER_TITLE", "框架排版快捷"), tostring(frameKey or moverKind)) },
        }

        if moverKind == "renderer" then
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_GROW_DIR", "成長方向"),
                items = function()
                    local dirs = {
                        { value = "RIGHT", label = localized("EAM_CTX_DIR_RIGHT", "向右 (→)") },
                        { value = "LEFT", label = localized("EAM_CTX_DIR_LEFT", "向左 (←)") },
                        { value = "UP", label = localized("EAM_CTX_DIR_UP", "向上 (↑)") },
                        { value = "DOWN", label = localized("EAM_CTX_DIR_DOWN", "向下 (↓)") },
                    }
                    local sub = {}
                    for i = 1, #dirs do
                        local d = dirs[i]
                        sub[#sub + 1] = {
                            kind = "radio",
                            text = d.label,
                            keepOpen = true,
                            checked = function()
                                local fCfg = EAM.db and EAM.db.layout and EAM.db.layout.frames and frameKey and EAM.db.layout.frames[frameKey]
                                return (fCfg and fCfg.growDirection or "RIGHT") == d.value
                            end,
                            func = function()
                                if EAM.db and EAM.db.layout and EAM.db.layout.frames and frameKey then
                                    EAM.db.layout.frames[frameKey] = EAM.db.layout.frames[frameKey] or {}
                                    EAM.db.layout.frames[frameKey].growDirection = d.value
                                    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                                    if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then EAM.UI.Renderer.refreshPreviewLayout() end
                                end
                            end,
                        }
                    end
                    return sub
                end,
            }
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_COLUMNS", "每行欄數"),
                items = function()
                    local cols = { 1, 4, 6, 8, 10 }
                    local sub = {}
                    for i = 1, #cols do
                        local c = cols[i]
                        sub[#sub + 1] = {
                            kind = "radio",
                            text = tostring(c),
                            keepOpen = true,
                            checked = function()
                                return (EAM.db and EAM.db.config and tonumber(EAM.db.config.columns)) == c
                            end,
                            func = function()
                                if sv and sv.updateConfigNumber then
                                    sv.updateConfigNumber("columns", c)
                                elseif EAM.db and EAM.db.config then
                                    EAM.db.config.columns = c
                                end
                                if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then EAM.UI.Renderer.refreshPreviewLayout() end
                            end,
                        }
                    end
                    return sub
                end,
            }
            items[#items + 1] = {
                kind = "submenu",
                text = localized("EAM_CTX_ICON_SIZE", "圖示尺寸預設"),
                items = function()
                    local sizes = { 32, 40, 48, 56 }
                    local sub = {}
                    for i = 1, #sizes do
                        local s = sizes[i]
                        sub[#sub + 1] = {
                            kind = "radio",
                            text = tostring(s) .. " px",
                            keepOpen = true,
                            checked = function()
                                return (EAM.db and EAM.db.config and tonumber(EAM.db.config.iconSize)) == s
                            end,
                            func = function()
                                if EAM.db and EAM.db.config then EAM.db.config.iconSize = s end
                                if EAM.db and EAM.db.layout then EAM.db.layout.iconSize = s end
                                if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                                if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then EAM.UI.Renderer.refreshPreviewLayout() end
                            end,
                        }
                    end
                    return sub
                end,
            }
        end

        items[#items + 1] = { kind = "separator" }
        items[#items + 1] = {
            kind = "action",
            text = localized("EAM_CTX_RESET_POS", "重置此框架座標"),
            func = function()
                local catMap = { selfAura = 1, targetAura = 3, spellCooldown = 4, itemCooldown = 5, groundEffect = 6 }
                if moverKind == "renderer" and catMap[frameKey] then
                    Builders.resetCategoryPosition(catMap[frameKey])
                elseif moverKind == "power" then
                    Builders.resetCategoryPosition(7)
                elseif moverKind == "stat" then
                    Builders.resetCategoryPosition(8)
                elseif moverKind == "weaponEnchant" then
                    Builders.resetCategoryPosition(9)
                elseif moverKind == "totem" then
                    Builders.resetCategoryPosition(10)
                elseif moverKind == "synergyFocus" then
                    Builders.resetCategoryPosition(11)
                elseif moverKind == "groupCapAura" then
                    Builders.resetCategoryPosition(12)
                elseif moverKind == "executeAlert" and EAM.Services.ExecuteAlertService then
                    local eaCfg = EAM.Services.ExecuteAlertService.getConfig()
                    eaCfg.point, eaCfg.x, eaCfg.y = "CENTER", 0, -90
                    if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
                    EAM.Services.ExecuteAlertService.evaluateTargetHealth()
                end
            end,
        }
        items[#items + 1] = {
            kind = "action",
            text = localized("EAM_CTX_EXIT_MOVE", "結束移動模式"),
            func = function()
                if moverKind == "renderer" and EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
                    EAM.UI.Renderer.setActiveAnchors(nil)
                elseif moverKind == "power" and EAM.UI.PowerRenderer and EAM.UI.PowerRenderer.setActiveAnchors then
                    EAM.UI.PowerRenderer.setActiveAnchors(false)
                elseif moverKind == "stat" and EAM.Services.PlayerStatService and EAM.Services.PlayerStatService.setActiveAnchors then
                    EAM.Services.PlayerStatService.setActiveAnchors(false)
                elseif moverKind == "weaponEnchant" and EAM.Services.WeaponEnchantService and EAM.Services.WeaponEnchantService.setActiveAnchors then
                    EAM.Services.WeaponEnchantService.setActiveAnchors(false)
                elseif moverKind == "totem" and EAM.Services.TotemService and EAM.Services.TotemService.setActiveAnchors then
                    EAM.Services.TotemService.setActiveAnchors(false)
                elseif moverKind == "synergyFocus" and EAM.Services.SynergyFocusService and EAM.Services.SynergyFocusService.setActiveAnchors then
                    EAM.Services.SynergyFocusService.setActiveAnchors(false)
                elseif moverKind == "groupCapAura" and EAM.Services.GroupCapAuraService and EAM.Services.GroupCapAuraService.setActiveAnchors then
                    EAM.Services.GroupCapAuraService.setActiveAnchors(false)
                elseif moverKind == "executeAlert" and EAM.Services.ExecuteAlertService and EAM.Services.ExecuteAlertService.setActiveAnchors then
                    EAM.Services.ExecuteAlertService.setActiveAnchors(false)
                end
            end,
        }
        return items
    end)
end
