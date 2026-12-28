--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/InvalidAlertCleanup
檔案: UI\InvalidAlertCleanup.lua

理念:
- 提供二階段「清理無效法術／物品」預覽確認視窗，避免未快取或特殊隱藏觸發光環造成盲目誤刪。
- 第一階段（Pass 1）檢查存在性與快取狀態；若存在未快取法術，透過 RequestLoadSpellData / ContinueOnSpellLoad 預熱（附單次超時護欄）。
- 第二階段（Pass 2）依嚴重度分級：紅標（missing：不存在）與黃標（emptyDesc：已載入但 GetSpellDescription 為空），兩者依玩家拍板皆預設勾選刪除，可隨時取消勾選或全選／全消。

責任:
- 分類 1/2/3/4/6：透過 C_Spell.DoesSpellExist / GetSpellInfo / IsSpellDataCached / GetSpellDescription 檢定。
- 分類 5：動態裝備欄位 1~19 永不視為無效；物品使用 C_Item.DoesItemExistByID 檢定。
- 靜態池化列表列渲染（零每輪閉包配置）、支援滾輪捲動、遵循 11 套主題色（Theme）。
- 戰鬥中全面禁止開啟、掃描與刪除，並於 PLAYER_REGEN_DISABLED 自動關閉與取消過期掃描世代。

邊界:
- 不觸碰 Blizzard secure/protected frame，不讀取任何 Secret Value。
- 不使用 EditBox:Copy()；不修改 TOC Interface 版本。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local api = EAM.API or {}
local Theme = EAM.Theme
local Locale = EAM.Locale
local Util = EAM.Util or {}

local Cleanup = {
    initialized = false,
    scanGeneration = 0,
    scopeMode = "category",
    activeCategory = 1,
    results = {},
    scrollOffset = 0,
    frame = nil,
    rows = {},
    controls = {},
}
EAM.UI.InvalidAlertCleanup = Cleanup

local VISIBLE_ROWS = 10
local ROW_HEIGHT = 28
local CACHE_TIMEOUT_SECONDS = 1.2

local CATEGORY_SHORT_LABELS = {
    [1] = "自身",
    [2] = "跨職",
    [3] = "目標",
    [4] = "技能CD",
    [5] = "物品CD",
    [6] = "地面",
}

local function localized(key, fallback)
    return (EAM.L and EAM.L[key]) or fallback or key
end

local function inCombat()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end

local function safeCall(target, methodName, ...)
    if not target then
        return false
    end
    local ok, method = pcall(function()
        return target[methodName]
    end)
    if not ok or type(method) ~= "function" then
        return false
    end
    return pcall(method, target, ...)
end

local function isSafeString(value)
    if Util.isSafeString then
        return Util.isSafeString(value)
    end
    return type(value) == "string"
end

local function isSafePositiveInteger(value)
    local num = tonumber(value)
    if type(num) ~= "number" or num ~= num or num <= 0 or math.floor(num) ~= num then
        return nil
    end
    return num
end

local function trimString(value)
    if not isSafeString(value) then
        return ""
    end
    local ok, trimmed = pcall(function()
        return value:match("^%s*(.-)%s*$")
    end)
    if ok and type(trimmed) == "string" then
        return trimmed
    end
    return ""
end

local function getCSpell()
    if _G.C_Spell and (type(_G.C_Spell.DoesSpellExist) == "function"
        or type(_G.C_Spell.GetSpellInfo) == "function"
        or type(_G.C_Spell.GetSpellDescription) == "function")
    then
        return _G.C_Spell
    end
    return api.C_Spell or _G.C_Spell
end

local function getCItem()
    if _G.C_Item and (type(_G.C_Item.DoesItemExistByID) == "function"
        or type(_G.C_Item.GetItemNameByID) == "function")
    then
        return _G.C_Item
    end
    return api.C_Item or _G.C_Item
end

local function getCategoryShortLabel(catIdx)
    return CATEGORY_SHORT_LABELS[catIdx] or ("#" .. tostring(catIdx))
end

local function getAlertsForCategory(catIdx)
    local raw = nil
    local options = EAM.UI and EAM.UI.Options
    if options and type(options.getCategoryList) == "function" then
        local ok, list = pcall(options.getCategoryList, catIdx)
        if ok and type(list) == "table" then
            raw = list
        end
    end
    if not raw then
        local sv = EAM.Modules and EAM.Modules.SavedVariables
        local active = sv and sv.getActiveAlerts and sv.getActiveAlerts()
        if type(active) ~= "table" then
            return {}
        end
        if catIdx == 1 or catIdx == 2 then
            raw = active.playerAuras or {}
        elseif catIdx == 3 then
            raw = active.targetAuras or {}
        elseif catIdx == 4 then
            raw = active.spellCooldowns or {}
        elseif catIdx == 5 then
            raw = active.itemCooldowns or {}
        elseif catIdx == 6 then
            raw = active.groundEffects or {}
        else
            return {}
        end
    end

    local result = {}
    for _, alert in pairs(raw) do
        if type(alert) == "table" then
            if catIdx == 1 then
                if alert.catalogScope ~= "CROSS_CLASS" then
                    result[#result + 1] = alert
                end
            elseif catIdx == 2 then
                if alert.catalogScope == "CROSS_CLASS" then
                    result[#result + 1] = alert
                end
            else
                result[#result + 1] = alert
            end
        end
    end
    return result
end

local function resolveEntryVisual(catIdx, alert)
    local isItem = (catIdx == 5)
    local idVal = isItem and isSafePositiveInteger(alert.itemID) or isSafePositiveInteger(alert.spellID)
    local name = nil
    local icon = nil
    if isItem and idVal then
        local cItem = getCItem()
        if cItem and type(cItem.GetItemNameByID) == "function" then
            local ok, n = pcall(cItem.GetItemNameByID, idVal)
            if ok and isSafeString(n) and n ~= "" then name = n end
        end
        if cItem and type(cItem.GetItemIconByID) == "function" then
            local ok, tex = pcall(cItem.GetItemIconByID, idVal)
            if ok and tex then icon = tex end
        end
        name = name or (localized("EAM_ITEM_PREFIX", "物品 ") .. tostring(idVal))
    elseif idVal then
        local cSpell = getCSpell()
        if cSpell and type(cSpell.GetSpellInfo) == "function" then
            local ok, info = pcall(cSpell.GetSpellInfo, idVal)
            if ok and type(info) == "table" then
                if isSafeString(info.name) and info.name ~= "" then name = info.name end
                if info.iconID then icon = info.iconID end
            end
        end
        name = name or (localized("EAM_OPT_COND_SPELL_NAME", "法術 ") .. tostring(idVal))
    else
        name = localized("EAM_OPT_UNKNOWN", "Unknown")
    end
    return idVal or 0, name, icon or 134400
end

function Cleanup.evaluateEntry(categoryIdx, alert, opts)
    if type(alert) ~= "table" then
        return "missing", "invalidEntry"
    end
    -- Category 5: Item Cooldowns & Inventory Slots
    if categoryIdx == 5 then
        if alert.slotID ~= nil or alert.itemType == "SLOT" then
            return "valid", "inventorySlot"
        end
        local itemID = isSafePositiveInteger(alert.itemID)
        if not itemID then
            return "missing", "invalidItemID"
        end
        local cItem = getCItem()
        if cItem and type(cItem.DoesItemExistByID) == "function" then
            local ok, exists = pcall(cItem.DoesItemExistByID, itemID)
            if ok and exists == false then
                return "missing", "itemNotFound"
            end
        end
        return "valid", "itemExists"
    end

    -- Categories 1, 2, 3, 4, 6: Spell-based Alerts
    local spellID = isSafePositiveInteger(alert.spellID)
    if not spellID then
        return "missing", "invalidSpellID"
    end

    local cSpell = getCSpell()
    if cSpell and type(cSpell.DoesSpellExist) == "function" then
        local ok, exists = pcall(cSpell.DoesSpellExist, spellID)
        if ok and exists == false then
            return "missing", "spellNotFound"
        end
    end

    if cSpell and type(cSpell.GetSpellInfo) == "function" then
        local ok, info = pcall(cSpell.GetSpellInfo, spellID)
        if not ok or type(info) ~= "table" or not isSafeString(info.name) or trimString(info.name) == "" then
            return "missing", "spellInfoMissing"
        end
    end

    if not (opts and opts.skipCacheCheck) and cSpell and type(cSpell.IsSpellDataCached) == "function" then
        local ok, cached = pcall(cSpell.IsSpellDataCached, spellID)
        if ok and cached == false then
            return "pendingCache", "needsSpellLoad"
        end
    end

    if cSpell and type(cSpell.GetSpellDescription) == "function" then
        local ok, desc = pcall(cSpell.GetSpellDescription, spellID)
        if not ok or trimString(desc) == "" then
            return "emptyDesc", "emptyDescription"
        end
    end

    return "valid", "ok"
end

local function buildFlaggedResults(collected)
    local results = {}
    for i = 1, #collected do
        local item = collected[i]
        local status, reason = Cleanup.evaluateEntry(item.category, item.alert, { skipCacheCheck = true })
        if status == "missing" or status == "emptyDesc" then
            local idVal, name, icon = resolveEntryVisual(item.category, item.alert)
            results[#results + 1] = {
                key = item.key,
                category = item.category,
                categoryLabel = getCategoryShortLabel(item.category),
                alert = item.alert,
                id = (item.category == 5) and (item.alert.itemID or idVal) or (item.alert.spellID or idVal),
                displayID = idVal,
                name = name,
                icon = icon,
                status = status,
                reason = reason,
                checked = true, -- 依玩家拍板：missing（紅標）與 emptyDesc（黃標）皆預設勾選
            }
        end
    end
    table.sort(results, function(a, b)
        if a.status ~= b.status then
            return a.status == "missing"
        end
        if a.category ~= b.category then
            return a.category < b.category
        end
        return (tonumber(a.displayID) or 0) < (tonumber(b.displayID) or 0)
    end)
    return results
end

function Cleanup.scan(scopeMode, categoryIdx, onComplete)
    if inCombat() then
        return false, "combatBlocked"
    end
    local categories = (scopeMode == "all") and { 1, 2, 3, 4, 5, 6 } or { tonumber(categoryIdx) or 1 }
    local collected = {}
    local seen = {}

    for cIdx = 1, #categories do
        local cat = categories[cIdx]
        local list = getAlertsForCategory(cat)
        for i = 1, #list do
            local alert = list[i]
            if type(alert) == "table" then
                local dedupKey = tostring(cat) .. ":" .. tostring(alert.id or alert.spellID or alert.itemID or i)
                if not seen[dedupKey] then
                    seen[dedupKey] = true
                    collected[#collected + 1] = {
                        key = dedupKey,
                        category = cat,
                        alert = alert,
                    }
                end
            end
        end
    end

    local pendingSpellIDs = {}
    local pendingSeen = {}
    for i = 1, #collected do
        local item = collected[i]
        local status = Cleanup.evaluateEntry(item.category, item.alert, { skipCacheCheck = false })
        if status == "pendingCache" then
            local sid = isSafePositiveInteger(item.alert.spellID)
            if sid and not pendingSeen[sid] then
                pendingSeen[sid] = true
                pendingSpellIDs[#pendingSpellIDs + 1] = sid
            end
        end
    end

    Cleanup.scanGeneration = Cleanup.scanGeneration + 1
    local myGen = Cleanup.scanGeneration

    local function finalize()
        if Cleanup.scanGeneration ~= myGen or inCombat() then
            return
        end
        local results = buildFlaggedResults(collected)
        if type(onComplete) == "function" then
            onComplete(results)
        end
    end

    if #pendingSpellIDs == 0 then
        finalize()
        return true, "completedImmediate"
    end

    local remaining = #pendingSpellIDs
    local finished = false
    local function markOneDone()
        if finished or Cleanup.scanGeneration ~= myGen then
            return
        end
        remaining = remaining - 1
        if remaining <= 0 then
            finished = true
            finalize()
        end
    end

    local cSpell = getCSpell()
    local spellAPI = _G.Spell
    for i = 1, #pendingSpellIDs do
        local sid = pendingSpellIDs[i]
        if cSpell and type(cSpell.RequestLoadSpellData) == "function" then
            pcall(cSpell.RequestLoadSpellData, sid)
        end
        if spellAPI and type(spellAPI.CreateFromSpellID) == "function" then
            local ok, spellObj = pcall(spellAPI.CreateFromSpellID, spellAPI, sid)
            if ok and spellObj and type(spellObj.ContinueOnSpellLoad) == "function" then
                local loadOK = pcall(spellObj.ContinueOnSpellLoad, spellObj, markOneDone)
                if not loadOK then
                    markOneDone()
                end
            end
        end
    end

    local timer = api.C_Timer or _G.C_Timer
    if timer and type(timer.After) == "function" then
        timer.After(CACHE_TIMEOUT_SECONDS, function()
            if not finished and Cleanup.scanGeneration == myGen then
                finished = true
                finalize()
            end
        end)
        return true, "pendingCache"
    end

    finished = true
    finalize()
    return true, "completedNoTimer"
end

local function countResults(results)
    local missingCount = 0
    local emptyCount = 0
    local checkedCount = 0
    for i = 1, #results do
        local r = results[i]
        if r.status == "missing" then
            missingCount = missingCount + 1
        elseif r.status == "emptyDesc" then
            emptyCount = emptyCount + 1
        end
        if r.checked == true then
            checkedCount = checkedCount + 1
        end
    end
    return #results, missingCount, emptyCount, checkedCount
end

local function refreshModal()
    local frame = Cleanup.frame
    if not frame then
        return
    end
    local ctrl = Cleanup.controls
    local results = Cleanup.results or {}
    local total, missingCount, emptyCount, checkedCount = countResults(results)

    if ctrl.scopeBtn then
        if Cleanup.scopeMode == "all" then
            ctrl.scopeBtn:SetText(localized("EAM_CLEANUP_SCOPE_ALL", "全部 6 分類"))
        else
            ctrl.scopeBtn:SetText(string.format("%s (%s)", localized("EAM_CLEANUP_SCOPE_CURRENT", "目前分類"), getCategoryShortLabel(Cleanup.activeCategory)))
        end
    end
    if ctrl.summaryText then
        local fmt = localized("EAM_CLEANUP_SUMMARY_FMT", "共 %d 項｜不存在 %d｜無說明 %d｜已勾選 %d")
        ctrl.summaryText:SetText(string.format(fmt, total, missingCount, emptyCount, checkedCount))
    end
    if ctrl.deleteBtn then
        local fmt = localized("EAM_CLEANUP_DELETE_BTN_FMT", "刪除已勾選 (%d)")
        ctrl.deleteBtn:SetText(string.format(fmt, checkedCount))
        if ctrl.deleteBtn.SetEnabled then
            pcall(ctrl.deleteBtn.SetEnabled, ctrl.deleteBtn, checkedCount > 0)
        end
    end

    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if Cleanup.scrollOffset > maxOffset then
        Cleanup.scrollOffset = maxOffset
    end
    if Cleanup.scrollOffset < 0 then
        Cleanup.scrollOffset = 0
    end

    if ctrl.scrollText then
        if total > VISIBLE_ROWS then
            ctrl.scrollText:SetText(string.format("%d-%d / %d", Cleanup.scrollOffset + 1, math.min(total, Cleanup.scrollOffset + VISIBLE_ROWS), total))
        else
            ctrl.scrollText:SetText(total > 0 and string.format("1-%d / %d", total, total) or "0 / 0")
        end
    end

    for slot = 1, VISIBLE_ROWS do
        local row = Cleanup.rows[slot]
        if row then
            local entry = results[Cleanup.scrollOffset + slot]
            row.eamCleanupEntry = entry
            if entry then
                if row.cb then
                    row.cb.eamCleanupEntry = entry
                    if row.cb.SetChecked then row.cb:SetChecked(entry.checked == true) end
                end
                if row.icon and row.icon.SetTexture then
                    row.icon:SetTexture(entry.icon or 134400)
                end
                if row.nameText then
                    row.nameText:SetText(string.format("%s [%s]", tostring(entry.name), tostring(entry.displayID)))
                end
                if row.catText then
                    row.catText:SetText(entry.categoryLabel or "")
                end
                if row.statusText then
                    if entry.status == "missing" then
                        row.statusText:SetText(localized("EAM_CLEANUP_STATUS_MISSING", "不存在"))
                        if row.statusText.SetTextColor then
                            pcall(row.statusText.SetTextColor, row.statusText, 1.0, 0.30, 0.30, 1.0)
                        end
                    else
                        row.statusText:SetText(localized("EAM_CLEANUP_STATUS_EMPTY_DESC", "無說明"))
                        if row.statusText.SetTextColor then
                            pcall(row.statusText.SetTextColor, row.statusText, 1.0, 0.80, 0.20, 1.0)
                        end
                    end
                end
                row:Show()
            else
                if row.cb then row.cb.eamCleanupEntry = nil end
                row:Hide()
            end
        end
    end
end

local function onRowCheckboxClick(self)
    local entry = self.eamCleanupEntry
    if not entry then
        return
    end
    entry.checked = (self.GetChecked and self:GetChecked() == true) or false
    refreshModal()
end

local function onRowEnter(self)
    local entry = self.eamCleanupEntry
    if not entry or inCombat() or not _G.GameTooltip then
        return
    end
    pcall(function()
        _G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        _G.GameTooltip:SetText(string.format("%s [%s]", tostring(entry.name), tostring(entry.displayID)), 1, 0.82, 0)
        local detail = (entry.status == "missing")
            and localized("EAM_CLEANUP_STATUS_MISSING", "不存在")
            or localized("EAM_CLEANUP_STATUS_EMPTY_DESC", "無說明")
        _G.GameTooltip:AddLine(string.format("%s | %s (%s)", tostring(entry.categoryLabel), detail, tostring(entry.reason)), 0.9, 0.9, 0.9, true)
        _G.GameTooltip:Show()
    end)
end

local function onRowLeave()
    if not inCombat() and _G.GameTooltip and type(_G.GameTooltip.Hide) == "function" then
        pcall(_G.GameTooltip.Hide, _G.GameTooltip)
    end
end

local function onListMouseWheel(_, delta)
    local total = #(Cleanup.results or {})
    if total <= VISIBLE_ROWS then
        return
    end
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    local step = (delta and delta < 0) and 2 or -2
    local nextOffset = math.max(0, math.min(maxOffset, Cleanup.scrollOffset + step))
    if nextOffset ~= Cleanup.scrollOffset then
        Cleanup.scrollOffset = nextOffset
        refreshModal()
    end
end

local function runScanAndRefresh()
    if inCombat() then
        return false, "combatBlocked"
    end
    local ctrl = Cleanup.controls
    if ctrl.summaryText then
        ctrl.summaryText:SetText(localized("EAM_CLEANUP_SCANNING", "正在掃描與預熱法術資料…"))
    end
    return Cleanup.scan(Cleanup.scopeMode, Cleanup.activeCategory, function(results)
        Cleanup.results = results
        Cleanup.scrollOffset = 0
        if #results == 0 then
            print("|cff00ff96EAM|r " .. localized("EAM_CLEANUP_NONE_FOUND", "未發現無效或空說明的法術／物品項目。"))
            Cleanup.close()
            return
        end
        if Cleanup.frame then
            refreshModal()
            Cleanup.frame:Show()
            safeCall(Cleanup.frame, "Raise")
        end
    end)
end

local function ensureFrame()
    if Cleanup.frame then
        return true
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then
        return false
    end

    local frame = api.CreateFrame("Frame", "EAM_InvalidSpellCleanupFrame", parent, "BackdropTemplate")
    frame:SetSize(520, 440)
    frame:SetPoint("CENTER", parent, "CENTER", 0, 20)
    safeCall(frame, "SetFrameStrata", "DIALOG")
    safeCall(frame, "SetMovable", true)
    safeCall(frame, "EnableMouse", true)
    safeCall(frame, "SetClampedToScreen", true)
    safeCall(frame, "RegisterForDrag", "LeftButton")
    frame:SetScript("OnDragStart", function(self) safeCall(self, "StartMoving") end)
    frame:SetScript("OnDragStop", function(self) safeCall(self, "StopMovingOrSizing") end)
    frame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetBackdropColor(0.10, 0.08, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(frame, "window") end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -14)
    Locale.bindText(title, "EAM_CLEANUP_TITLE", "清理無效法術／物品")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end

    local closeX = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeX:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    closeX:SetScript("OnClick", function() Cleanup.close() end)

    local scopeBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(scopeBtn) end
    scopeBtn:SetSize(136, 22)
    scopeBtn:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -42)
    scopeBtn:SetScript("OnClick", function()
        Cleanup.scopeMode = (Cleanup.scopeMode == "all") and "category" or "all"
        runScanAndRefresh()
    end)

    local selectAllBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(selectAllBtn) end
    selectAllBtn:SetSize(68, 22)
    selectAllBtn:SetPoint("LEFT", scopeBtn, "RIGHT", 6, 0)
    Locale.bindText(selectAllBtn, "EAM_CLEANUP_SELECT_ALL", "全選")
    selectAllBtn:SetScript("OnClick", function()
        for i = 1, #Cleanup.results do Cleanup.results[i].checked = true end
        refreshModal()
    end)

    local deselectAllBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(deselectAllBtn) end
    deselectAllBtn:SetSize(68, 22)
    deselectAllBtn:SetPoint("LEFT", selectAllBtn, "RIGHT", 4, 0)
    Locale.bindText(deselectAllBtn, "EAM_CLEANUP_DESELECT_ALL", "全消")
    deselectAllBtn:SetScript("OnClick", function()
        for i = 1, #Cleanup.results do Cleanup.results[i].checked = false end
        refreshModal()
    end)

    local scrollText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scrollText:SetPoint("RIGHT", frame, "TOPRIGHT", -18, -53)
    safeCall(scrollText, "SetJustifyH", "RIGHT")
    if Theme and Theme.registerText then Theme.registerText(scrollText, "body") end

    local summaryText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summaryText:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -70)
    summaryText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -70)
    safeCall(summaryText, "SetJustifyH", "LEFT")
    if Theme and Theme.registerText then Theme.registerText(summaryText, "body") end

    local listBox = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    listBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -90)
    listBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 52)
    listBox:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    listBox:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    listBox:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    safeCall(listBox, "EnableMouseWheel", true)
    listBox:SetScript("OnMouseWheel", onListMouseWheel)
    if Theme and Theme.registerFrame then Theme.registerFrame(listBox, "panel") end

    Cleanup.rows = {}
    for slot = 1, VISIBLE_ROWS do
        local row = api.CreateFrame("Frame", nil, listBox)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", listBox, "TOPLEFT", 6, -6 - (slot - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", listBox, "TOPRIGHT", -6, -6 - (slot - 1) * ROW_HEIGHT)
        safeCall(row, "EnableMouse", true)
        row:SetScript("OnEnter", onRowEnter)
        row:SetScript("OnLeave", onRowLeave)

        local cb = api.CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("LEFT", row, "LEFT", 2, 0)
        cb:SetScript("OnClick", onRowCheckboxClick)
        row.cb = cb

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        row.icon = icon

        local statusText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusText:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        safeCall(statusText, "SetWidth", 68)
        safeCall(statusText, "SetJustifyH", "RIGHT")
        row.statusText = statusText

        local catText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        catText:SetPoint("RIGHT", statusText, "LEFT", -6, 0)
        safeCall(catText, "SetWidth", 54)
        safeCall(catText, "SetJustifyH", "CENTER")
        if Theme and Theme.registerText then Theme.registerText(catText, "body") end
        row.catText = catText

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        nameText:SetPoint("RIGHT", catText, "LEFT", -6, 0)
        safeCall(nameText, "SetJustifyH", "LEFT")
        safeCall(nameText, "SetWordWrap", false)
        if Theme and Theme.registerText then Theme.registerText(nameText, "body") end
        row.nameText = nameText

        row:Hide()
        Cleanup.rows[slot] = row
    end

    local deleteBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(deleteBtn) end
    deleteBtn:SetSize(160, 26)
    deleteBtn:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
    deleteBtn:SetScript("OnClick", function()
        Cleanup.commitSelected(Cleanup.results)
    end)

    local cancelBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(cancelBtn) end
    cancelBtn:SetSize(100, 26)
    cancelBtn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 16)
    Locale.bindText(cancelBtn, "EAM_POPUP_CANCEL", "取消")
    cancelBtn:SetScript("OnClick", function() Cleanup.close() end)

    Cleanup.controls = {
        scopeBtn = scopeBtn,
        summaryText = summaryText,
        scrollText = scrollText,
        deleteBtn = deleteBtn,
    }

    if type(_G.UISpecialFrames) == "table" then
        _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "EAM_InvalidSpellCleanupFrame"
    end
    Cleanup.frame = frame
    return true
end

function Cleanup.openForCategory(categoryIdx)
    if inCombat() then
        print("|cff00ff96EAM|r " .. localized("EAM_CTX_COMBAT_BLOCKED", "戰鬥中無法開啟此視窗。"))
        return false, "combatBlocked"
    end
    Cleanup.scopeMode = "category"
    Cleanup.activeCategory = tonumber(categoryIdx) or 1
    if not ensureFrame() then
        return false, "frameUnavailable"
    end
    return runScanAndRefresh()
end

function Cleanup.openAll()
    if inCombat() then
        print("|cff00ff96EAM|r " .. localized("EAM_CTX_COMBAT_BLOCKED", "戰鬥中無法開啟此視窗。"))
        return false, "combatBlocked"
    end
    Cleanup.scopeMode = "all"
    if not ensureFrame() then
        return false, "frameUnavailable"
    end
    return runScanAndRefresh()
end

function Cleanup.commitSelected(entries)
    if inCombat() then
        print("|cff00ff96EAM|r " .. localized("EAM_CTX_COMBAT_BLOCKED", "戰鬥中無法執行清理。"))
        return false, "combatBlocked"
    end
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    if not saved then
        return false, "savedVariablesUnavailable"
    end
    local list = entries or Cleanup.results or {}
    local removedCount = 0
    local groundTouched = false
    local options = EAM.UI and EAM.UI.Options

    for i = 1, #list do
        local entry = list[i]
        if entry and entry.checked == true then
            local cat = entry.category
            local idVal = entry.id
            local ok = false
            if (cat == 1 or cat == 2) and saved.removeAuraAlert then
                ok = saved.removeAuraAlert("player", idVal)
            elseif cat == 3 and saved.removeAuraAlert then
                ok = saved.removeAuraAlert("target", idVal)
            elseif cat == 4 and saved.removeSpellCooldownAlert then
                ok = saved.removeSpellCooldownAlert(idVal)
            elseif cat == 5 and saved.removeItemCooldownAlert then
                ok = saved.removeItemCooldownAlert(idVal)
            elseif cat == 6 and saved.removeGroundEffectAlert then
                ok = saved.removeGroundEffectAlert(idVal)
                if ok then groundTouched = true end
            end
            if ok then
                removedCount = removedCount + 1
                if options and options.selectedAlert and entry.alert == options.selectedAlert then
                    options.selectedAlert = nil
                end
            end
        end
    end

    if removedCount > 0 then
        if options and options.notifyConfigChanged then
            options.notifyConfigChanged()
        end
        if groundTouched and EAM.Services and EAM.Services.GroundEffectService and EAM.Services.GroundEffectService.refresh then
            pcall(EAM.Services.GroundEffectService.refresh)
        end
        if options and options.refreshList then
            options.refreshList()
        end
        print("|cff00ff96EAM|r " .. string.format(localized("EAM_CLEANUP_DONE_FMT", "已移除 %d 項無效監控。"), removedCount))
    end
    Cleanup.close()
    return true, removedCount
end

function Cleanup.close()
    Cleanup.scanGeneration = Cleanup.scanGeneration + 1
    if Cleanup.frame then
        Cleanup.frame:Hide()
    end
end

local function onCombatStart()
    Cleanup.close()
end

function Cleanup.initialize()
    if Cleanup.initialized then
        return true, "unchanged"
    end
    Cleanup.initialized = true
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and type(router.register) == "function" then
        router.register("PLAYER_REGEN_DISABLED", onCombatStart)
    end
    return true, "initialized"
end

Cleanup.initialize()
