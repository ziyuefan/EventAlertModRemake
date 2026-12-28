--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/SynergyFocusPanel
檔案: UI\SynergyFocusPanel.lua

理念:
- 為獨立「聯動焦點模組（SynergyFocusService）」提供 11 套主題色一致的設定面板（Phase 3.1）。
- 左欄管理目前職業所有聯動組清單（池化靜態列＋啟用勾選＋上下排序＋顯示聯動數量徽章）。
- 右欄分為三大區塊：主監控設定（7 大來源）、單組多項聯動清單（0..4 項，可自由增刪與排序）、所選聯動項目細部視覺編輯（4 大形態＋縮放／外環粗細／全域主圖示大小）。
- 戰鬥中禁止開啟或建立 UI 框架，零 taint。

邊界:
- 所有設定變更統一交由 SynergyFocusService CRUD API 提交並同步 SavedVariables。
- 不使用 EditBox:Copy()；不觸碰 Native Aura 或 Secret Value。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local api = EAM.API or {}
local Theme = EAM.Theme
local Locale = EAM.Locale

local Panel = {
    frame = nil,
    controls = {},
    rows = {},
    linkedRows = {},
    selectedId = nil,
    selectedLinkedIndex = 1,
    scrollOffset = 0,
}
EAM.UI.SynergyFocusPanel = Panel

local VISIBLE_ROWS = 13
local ROW_HEIGHT = 30
local MAX_LINKED_ROWS = 4
local LINKED_ROW_HEIGHT = 24

local SOURCE_LABELS = {
    aura = { key = "EAM_SYNERGY_SRC_AURA", fallback = "光環" },
    spellCooldown = { key = "EAM_SYNERGY_SRC_SPELL_CD", fallback = "技能冷卻" },
    itemCooldown = { key = "EAM_SYNERGY_SRC_ITEM_CD", fallback = "物品冷卻" },
    weaponEnchant = { key = "EAM_SYNERGY_SRC_WEAPON_ENCHANT", fallback = "武器附魔" },
    totem = { key = "EAM_SYNERGY_SRC_TOTEM", fallback = "圖騰" },
    playerResource = { key = "EAM_SYNERGY_SRC_RESOURCE", fallback = "職業資源" },
    playerStat = { key = "EAM_SYNERGY_SRC_STAT", fallback = "角色屬性" },
    stance = { key = "EAM_SYNERGY_SRC_STANCE", fallback = "姿態／形態" },
    targetHealth = { key = "EAM_SYNERGY_SRC_TARGET_HEALTH", fallback = "目標血量 (斬殺)" },
}

local MODE_LABELS = {
    CORNER_BADGE = { key = "EAM_SYNERGY_MODE_CORNER", fallback = "角落徽章" },
    SIDE_WING = { key = "EAM_SYNERGY_MODE_SIDE", fallback = "側邊副圖示" },
    OUTER_RING = { key = "EAM_SYNERGY_MODE_RING", fallback = "外環 Ring" },
    LED_BAR = { key = "EAM_SYNERGY_MODE_LED", fallback = "燈號細條" },
}

local function localized(key, fallback)
    return (EAM.L and key and EAM.L[key]) or fallback or key
end

local function inCombat()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end

local function safeCall(target, methodName, ...)
    if not target then return false end
    local ok, method = pcall(function() return target[methodName] end)
    if not ok or type(method) ~= "function" then return false end
    return pcall(method, target, ...)
end

local function getService()
    return EAM.Services and EAM.Services.SynergyFocusService
end

local function sourceLabel(kind)
    local def = SOURCE_LABELS[kind] or SOURCE_LABELS.spellCooldown
    return localized(def.key, def.fallback)
end

local function modeLabel(mode)
    local def = MODE_LABELS[mode] or MODE_LABELS.CORNER_BADGE
    return localized(def.key, def.fallback)
end

local function getResourceDisplayName(resKey)
    local cat = EAM.Data and EAM.Data.PlayerResourceCatalog
    local def = cat and cat.ByKey and cat.ByKey[resKey]
    if def then
        return localized(def.nameKey, def.fallbackName or resKey)
    end
    return tostring(resKey or "MANA")
end

local function getStatDisplayName(statKey)
    local ps = EAM.Services and EAM.Services.PlayerStatService
    local def = ps and ps.DEFINITIONS and ps.DEFINITIONS[statKey]
    if def then
        return localized(def.labelKey, def.defaultLabel or statKey)
    end
    return tostring(statKey or "crit")
end

local function cycleList(list, current)
    if type(list) ~= "table" or #list == 0 then return current end
    for i = 1, #list do
        if list[i] == current then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

local function isKeyPickerSource(kind)
    return kind == "playerResource" or kind == "playerStat" or kind == "targetHealth"
end

local function sourceIdToText(src)
    if type(src) ~= "table" then return "" end
    if src.kind == "itemCooldown" then
        return tostring(src.slotID or src.itemID or "")
    elseif src.kind == "weaponEnchant" then
        return tostring(src.slot or 16)
    elseif src.kind == "totem" then
        return tostring(src.totemSlot or 1)
    end
    return tostring(src.spellID or "")
end

local function applyTextToSource(src, rawText)
    if isKeyPickerSource(src.kind) then return end
    local num = math.floor(tonumber(rawText) or 0)
    if src.kind == "itemCooldown" then
        if num >= 1 and num <= 19 then
            src.slotID = num
            src.itemID = nil
        elseif num > 0 then
            src.itemID = num
            src.slotID = nil
        end
    elseif src.kind == "weaponEnchant" then
        src.slot = (num == 17 or num == 18) and num or 16
    elseif src.kind == "totem" then
        src.totemSlot = (num >= 1 and num <= 4) and num or 1
    else
        src.spellID = (num > 0) and num or 0
    end
end

local function openResourcePicker(anchorBtn, currentKey, onPick)
    local svc = getService()
    local keys = svc and svc.getAvailableResourceKeys and svc.getAvailableResourceKeys() or { "MANA" }
    local cm = EAM.UI and EAM.UI.ContextMenu
    if cm and type(cm.open) == "function" then
        cm.open(anchorBtn, function()
            local items = { { kind = "title", text = localized("EAM_SYNERGY_PICK_RESOURCE", "選擇職業資源") } }
            for i = 1, #keys do
                local k = keys[i]
                items[#items + 1] = {
                    kind = "radio",
                    text = getResourceDisplayName(k),
                    checked = function() return k == currentKey end,
                    func = function() onPick(k) end,
                }
            end
            return items
        end)
    else
        onPick(cycleList(keys, currentKey))
    end
end

local function openStatPicker(anchorBtn, currentKey, onPick)
    local svc = getService()
    local keys = svc and svc.getAvailableStatKeys and svc.getAvailableStatKeys() or { "crit" }
    local cm = EAM.UI and EAM.UI.ContextMenu
    if cm and type(cm.open) == "function" then
        cm.open(anchorBtn, function()
            local items = { { kind = "title", text = localized("EAM_SYNERGY_PICK_STAT", "選擇角色屬性") } }
            for i = 1, #keys do
                local k = keys[i]
                items[#items + 1] = {
                    kind = "radio",
                    text = getStatDisplayName(k),
                    checked = function() return k == currentKey end,
                    func = function() onPick(k) end,
                }
            end
            return items
        end)
    else
        onPick(cycleList(keys, currentKey))
    end
end

local function onRowCheckboxClick(self)
    local entry = self.eamEntry
    local svc = getService()
    if entry and svc then
        svc.updateEntry(entry.id, { enabled = (self.GetChecked and self:GetChecked() == true) })
        Panel.refresh()
    end
end

local function onRowClick(self)
    local entry = self.eamEntry
    if entry then
        Panel.selectedId = entry.id
        Panel.selectedLinkedIndex = 1
        Panel.refresh()
    end
end

local function onRowMoveUp(self)
    local entry = self.eamEntry
    local svc = getService()
    if entry and svc then
        svc.moveEntry(entry.id, -1)
        Panel.refresh()
    end
end

local function onRowMoveDown(self)
    local entry = self.eamEntry
    local svc = getService()
    if entry and svc then
        svc.moveEntry(entry.id, 1)
        Panel.refresh()
    end
end

local function onLinkedRowClick(self)
    if self.eamLinkedIndex then
        Panel.selectedLinkedIndex = self.eamLinkedIndex
        Panel.refresh()
    end
end

local function onLinkedRowCheckbox(self)
    local svc = getService()
    local idx = self.eamLinkedIndex
    if svc and Panel.selectedId and idx then
        svc.updateLinkedItem(Panel.selectedId, idx, { enabled = (self.GetChecked and self:GetChecked() == true) })
        Panel.refresh()
    end
end

local function refreshSourceControls(src, srcBtn, idEdit, unitBtn, keyBtn, prefixText)
    local kind = src and src.kind or "spellCooldown"
    srcBtn:SetText(prefixText .. sourceLabel(kind))
    if isKeyPickerSource(kind) then
        idEdit:Hide()
        unitBtn:Hide()
        if kind == "playerResource" then
            keyBtn:SetText(getResourceDisplayName(src.resourceKey))
        elseif kind == "targetHealth" then
            local modeStr = (src.healthMode == "REVERSE_EXECUTE")
                and string.format("反斬殺 >=%d%%", math.floor((src.threshold or 0.80) * 100 + 0.5))
                or string.format("斬殺 <=%d%%", math.floor((src.threshold or 0.20) * 100 + 0.5))
            keyBtn:SetText(modeStr)
        else
            keyBtn:SetText(getStatDisplayName(src.statKey))
        end
        keyBtn:Show()
    else
        keyBtn:Hide()
        idEdit:SetText(sourceIdToText(src))
        idEdit:Show()
        if kind == "aura" then
            unitBtn:SetText((src.unit == "target") and "目標" or "自身")
            unitBtn:Show()
        else
            unitBtn:Hide()
        end
    end
end

local function refreshLinkedEditor(selected, svc, ctrl)
    local items = selected and (selected.linkedItems or {}) or {}
    local maxLinked = (svc and svc.MAX_LINKED_PER_GROUP) or MAX_LINKED_ROWS
    if ctrl.linkedHeader then
        ctrl.linkedHeader:SetText(string.format("%s (%d/%d)", localized("EAM_SYNERGY_LINKED_LIST", "聯動項目"), #items, maxLinked))
    end

    if #items == 0 then
        Panel.selectedLinkedIndex = 0
    elseif Panel.selectedLinkedIndex < 1 or Panel.selectedLinkedIndex > #items then
        Panel.selectedLinkedIndex = 1
    end

    for k = 1, MAX_LINKED_ROWS do
        local row = Panel.linkedRows[k]
        local item = items[k]
        row.eamLinkedIndex = item and k or nil
        row.cb.eamLinkedIndex = item and k or nil
        if item then
            if row.cb.SetChecked then row.cb:SetChecked(item.enabled ~= false) end
            local st = svc.resolveSourceState(item)
            row.icon:SetTexture(st.icon or 134400)
            local lbl = (st.label and st.label ~= "") and st.label or sourceLabel(item.kind)
            row.text:SetText(string.format("#%d [%s] %s — %s", k, sourceLabel(item.kind), tostring(lbl), modeLabel(item.visualMode)))
            if row.selBg then
                if k == Panel.selectedLinkedIndex then row.selBg:Show() else row.selBg:Hide() end
            end
            row:Show()
        else
            row:Hide()
        end
    end

    local activeItem = (Panel.selectedLinkedIndex >= 1) and items[Panel.selectedLinkedIndex] or nil
    if activeItem then
        refreshSourceControls(activeItem, ctrl.linkedSrcBtn, ctrl.linkedIdEdit, ctrl.linkedUnitBtn, ctrl.linkedKeyBtn, "聯動: ")
        safeCall(ctrl.linkedSrcBtn, "Enable")
        safeCall(ctrl.modeBtn, "Enable")
        safeCall(ctrl.anchorBtn, "Enable")
        ctrl.modeBtn:SetText("形態: " .. modeLabel(activeItem.visualMode))
        ctrl.anchorBtn:SetText("方位: " .. tostring(activeItem.anchorPos or "BOTTOMRIGHT"))
        ctrl.scaleText:SetText(string.format("%d%%", math.floor((activeItem.linkedScale or 0.48) * 100 + 0.5)))
        ctrl.scaleSlider.eamSilent = true
        ctrl.scaleSlider:SetValue((activeItem.linkedScale or 0.48) * 100)
        ctrl.scaleSlider.eamSilent = false
        ctrl.ringText:SetText(string.format("%d px", activeItem.ringThickness or 6))
        ctrl.ringSlider.eamSilent = true
        ctrl.ringSlider:SetValue(activeItem.ringThickness or 6)
        ctrl.ringSlider.eamSilent = false
    else
        ctrl.linkedSrcBtn:SetText("聯動: (無)")
        ctrl.linkedIdEdit:Hide()
        ctrl.linkedUnitBtn:Hide()
        ctrl.linkedKeyBtn:Hide()
        ctrl.modeBtn:SetText("形態: -")
        ctrl.anchorBtn:SetText("方位: -")
        ctrl.scaleText:SetText("-")
        ctrl.ringText:SetText("-")
        safeCall(ctrl.linkedSrcBtn, "Disable")
        safeCall(ctrl.modeBtn, "Disable")
        safeCall(ctrl.anchorBtn, "Disable")
    end
end

function Panel.refresh()
    if not Panel.frame then return end
    local svc = getService()
    if not svc then return end
    local cfg = svc.getConfig()
    local entries = svc.getActiveEntries()
    local ctrl = Panel.controls

    if ctrl.enableCb and ctrl.enableCb.SetChecked then
        ctrl.enableCb:SetChecked(cfg.enabled ~= false)
    end
    if ctrl.iconSizeText then
        ctrl.iconSizeText:SetText(string.format("%d px", cfg.iconSize or 48))
    end
    if ctrl.iconSizeSlider and ctrl.iconSizeSlider.SetValue then
        ctrl.iconSizeSlider.eamSilent = true
        ctrl.iconSizeSlider:SetValue(cfg.iconSize or 48)
        ctrl.iconSizeSlider.eamSilent = false
    end

    if not Panel.selectedId and #entries > 0 then
        Panel.selectedId = entries[1].id
    end
    local selected = Panel.selectedId and svc.findEntryById(Panel.selectedId) or nil
    if not selected and #entries > 0 then
        Panel.selectedId = entries[1].id
        selected = entries[1]
    end

    local maxOff = math.max(0, #entries - VISIBLE_ROWS)
    if Panel.scrollOffset > maxOff then Panel.scrollOffset = maxOff end
    if Panel.scrollOffset < 0 then Panel.scrollOffset = 0 end

    for slot = 1, VISIBLE_ROWS do
        local row = Panel.rows[slot]
        local entry = entries[Panel.scrollOffset + slot]
        row.eamEntry = entry
        if entry then
            row.cb.eamEntry = entry
            if row.cb.SetChecked then row.cb:SetChecked(entry.enabled ~= false) end
            row.upBtn.eamEntry = entry
            row.downBtn.eamEntry = entry
            local pState = svc.resolveSourceState(entry.primary)
            row.icon:SetTexture(pState.icon or 134400)
            local display = (entry.label and entry.label ~= "") and entry.label or (pState.label ~= "" and pState.label or entry.id)
            local lCount = (type(entry.linkedItems) == "table") and #entry.linkedItems or 0
            row.labelText:SetText(string.format("%s [%d]", tostring(display), lCount))
            if row.selBg then
                if entry.id == Panel.selectedId then row.selBg:Show() else row.selBg:Hide() end
            end
            row:Show()
        else
            row.cb.eamEntry = nil
            row.upBtn.eamEntry = nil
            row.downBtn.eamEntry = nil
            row:Hide()
        end
    end

    if ctrl.editorTitle then
        ctrl.editorTitle:SetText(selected and ("編輯聯動組：" .. tostring(selected.id)) or "尚未選擇聯動組")
    end
    if selected then
        ctrl.labelEdit:SetText(selected.label or "")
        refreshSourceControls(selected.primary, ctrl.primarySrcBtn, ctrl.primaryIdEdit, ctrl.primaryUnitBtn, ctrl.primaryKeyBtn, "主來源: ")
    else
        ctrl.labelEdit:SetText("")
        ctrl.primaryIdEdit:SetText("")
        ctrl.primaryUnitBtn:Hide()
        ctrl.primaryKeyBtn:Hide()
    end
    refreshLinkedEditor(selected, svc, ctrl)
end

local function commitEditorToSelected()
    local svc = getService()
    if not svc or not Panel.selectedId then return end
    local entry = svc.findEntryById(Panel.selectedId)
    if not entry then return end
    local ctrl = Panel.controls
    local pCopy = {}
    for k, v in pairs(entry.primary or {}) do pCopy[k] = v end
    applyTextToSource(pCopy, ctrl.primaryIdEdit:GetText())
    svc.updateEntry(entry.id, {
        label = ctrl.labelEdit:GetText() or "",
        primary = pCopy,
    })
    local items = entry.linkedItems or {}
    local idx = Panel.selectedLinkedIndex
    if idx >= 1 and items[idx] then
        local patch = {
            linkedScale = (ctrl.scaleSlider:GetValue() or 48) / 100,
            ringThickness = math.floor(ctrl.ringSlider:GetValue() or 6),
        }
        if not isKeyPickerSource(items[idx].kind) then
            local srcCopy = {}
            for k, v in pairs(items[idx]) do srcCopy[k] = v end
            applyTextToSource(srcCopy, ctrl.linkedIdEdit:GetText())
            for k, v in pairs(srcCopy) do
                if k ~= "id" and k ~= "enabled" and k ~= "visualMode" and k ~= "anchorPos" and k ~= "linkedScale" and k ~= "ringThickness" then
                    patch[k] = v
                end
            end
        end
        svc.updateLinkedItem(entry.id, idx, patch)
    end
    Panel.refresh()
end

local function buildLeftColumn(frame)
    local listBox = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    listBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -46)
    listBox:SetSize(248, 452)
    listBox:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    listBox:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    listBox:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    safeCall(listBox, "EnableMouseWheel", true)
    listBox:SetScript("OnMouseWheel", function(_, delta)
        Panel.scrollOffset = Panel.scrollOffset + ((delta and delta < 0) and 2 or -2)
        Panel.refresh()
    end)
    if Theme and Theme.registerFrame then Theme.registerFrame(listBox, "panel") end

    Panel.rows = {}
    for slot = 1, VISIBLE_ROWS do
        local row = api.CreateFrame("Button", nil, listBox)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", listBox, "TOPLEFT", 6, -6 - (slot - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", listBox, "TOPRIGHT", -6, -6 - (slot - 1) * ROW_HEIGHT)
        row:SetScript("OnClick", onRowClick)

        local selBg = row:CreateTexture(nil, "BACKGROUND")
        selBg:SetAllPoints(row)
        if selBg.SetColorTexture then pcall(selBg.SetColorTexture, selBg, 0.9, 0.7, 0.2, 0.18) end
        selBg:Hide()
        row.selBg = selBg

        local cb = api.CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("LEFT", row, "LEFT", 2, 0)
        cb:SetScript("OnClick", onRowCheckboxClick)
        row.cb = cb

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        row.icon = icon

        local downBtn = api.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(downBtn) end
        downBtn:SetSize(20, 20)
        downBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        downBtn:SetText("↓")
        downBtn:SetScript("OnClick", onRowMoveDown)
        row.downBtn = downBtn

        local upBtn = api.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(upBtn) end
        upBtn:SetSize(20, 20)
        upBtn:SetPoint("RIGHT", downBtn, "LEFT", -2, 0)
        upBtn:SetText("↑")
        upBtn:SetScript("OnClick", onRowMoveUp)
        row.upBtn = upBtn

        local labelText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        labelText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        labelText:SetPoint("RIGHT", upBtn, "LEFT", -4, 0)
        safeCall(labelText, "SetJustifyH", "LEFT")
        safeCall(labelText, "SetWordWrap", false)
        if Theme and Theme.registerText then Theme.registerText(labelText, "body") end
        row.labelText = labelText

        row:Hide()
        Panel.rows[slot] = row
    end

    local addBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(addBtn) end
    addBtn:SetSize(120, 24)
    addBtn:SetPoint("TOPLEFT", listBox, "BOTTOMLEFT", 0, -8)
    Locale.bindText(addBtn, "EAM_SYNERGY_ADD_PAIR", "+ 新增配對")
    addBtn:SetScript("OnClick", function()
        local svc = getService()
        if not svc then return end
        local ok, entry = svc.addEntry({
            label = "新聯動組",
            visualMode = "CORNER_BADGE",
            anchorPos = "BOTTOMRIGHT",
            primary = { kind = "aura", unit = "player", spellID = 0 },
            linkedItems = { { kind = "spellCooldown", spellID = 0, visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT" } },
        })
        if ok and entry then
            Panel.selectedId = entry.id
            Panel.selectedLinkedIndex = 1
        end
        Panel.refresh()
    end)

    local delBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(delBtn) end
    delBtn:SetSize(120, 24)
    delBtn:SetPoint("LEFT", addBtn, "RIGHT", 8, 0)
    Locale.bindText(delBtn, "EAM_OPT_DEL_BTN", "刪除")
    delBtn:SetScript("OnClick", function()
        local svc = getService()
        if svc and Panel.selectedId then
            svc.removeEntry(Panel.selectedId)
            Panel.selectedId = nil
            Panel.selectedLinkedIndex = 1
            Panel.refresh()
        end
    end)
end

local function buildPrimarySection(editor, ctrl)
    local enableCb = api.CreateFrame("CheckButton", nil, editor, "UICheckButtonTemplate")
    enableCb:SetSize(22, 22)
    enableCb:SetPoint("TOPLEFT", editor, "TOPLEFT", 12, -8)
    enableCb:SetScript("OnClick", function(self)
        local sv = EAM.Modules and EAM.Modules.SavedVariables
        local checked = self.GetChecked and self:GetChecked() == true
        if sv and sv.updateModuleToggle then
            sv.updateModuleToggle("synergyFocus", checked)
        end
        local svc = getService()
        if svc then svc.updateHUD("panelToggle") end
    end)
    ctrl.enableCb = enableCb

    local enableLabel = editor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enableLabel:SetPoint("LEFT", enableCb, "RIGHT", 4, 0)
    Locale.bindText(enableLabel, "EAM_MODULE_SYNERGY_FOCUS", "聯動焦點監控")
    if Theme and Theme.registerText then Theme.registerText(enableLabel, "body") end

    local editorTitle = editor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    editorTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, -34)
    if Theme and Theme.registerText then Theme.registerText(editorTitle, "title") end
    ctrl.editorTitle = editorTitle

    local labelEdit = api.CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
    labelEdit:SetSize(296, 22)
    labelEdit:SetPoint("TOPLEFT", editor, "TOPLEFT", 16, -56)
    labelEdit:SetAutoFocus(false)
    ctrl.labelEdit = labelEdit

    local dualBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(dualBtn) end
    dualBtn:SetSize(102, 22)
    dualBtn:SetPoint("LEFT", labelEdit, "RIGHT", 8, 0)
    Locale.bindText(dualBtn, "EAM_SYNERGY_DUAL_STATE", "同技能雙態")
    dualBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        if not entry then return end
        local sid = math.floor(tonumber(ctrl.primaryIdEdit:GetText()) or entry.primary.spellID or 0)
        if sid > 0 then
            svc.updateEntry(entry.id, {
                primary = { kind = "aura", unit = entry.primary.unit or "player", spellID = sid },
            })
            if entry.linkedItems and entry.linkedItems[1] then
                svc.updateLinkedItem(entry.id, 1, { kind = "spellCooldown", spellID = sid })
            else
                svc.addLinkedItem(entry.id, { kind = "spellCooldown", spellID = sid, visualMode = "CORNER_BADGE" })
            end
            Panel.selectedLinkedIndex = 1
            Panel.refresh()
        end
    end)

    local primarySrcBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(primarySrcBtn) end
    primarySrcBtn:SetSize(156, 22)
    primarySrcBtn:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, -86)
    primarySrcBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        if not entry then return end
        local nextKind = cycleList(svc.SOURCE_ORDER, entry.primary.kind)
        svc.updateEntry(entry.id, { primary = { kind = nextKind, spellID = entry.primary.spellID, unit = entry.primary.unit, resourceKey = entry.primary.resourceKey, statKey = entry.primary.statKey } })
        Panel.refresh()
    end)
    ctrl.primarySrcBtn = primarySrcBtn

    local primaryIdEdit = api.CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
    primaryIdEdit:SetSize(128, 22)
    primaryIdEdit:SetPoint("LEFT", primarySrcBtn, "RIGHT", 8, 0)
    primaryIdEdit:SetAutoFocus(false)
    primaryIdEdit:SetNumeric(true)
    ctrl.primaryIdEdit = primaryIdEdit

    local primaryUnitBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(primaryUnitBtn) end
    primaryUnitBtn:SetSize(72, 22)
    primaryUnitBtn:SetPoint("LEFT", primaryIdEdit, "RIGHT", 6, 0)
    primaryUnitBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        if not entry then return end
        svc.updateEntry(entry.id, { primary = { kind = "aura", spellID = entry.primary.spellID, unit = (entry.primary.unit == "target") and "player" or "target" } })
        Panel.refresh()
    end)
    ctrl.primaryUnitBtn = primaryUnitBtn

    local primaryKeyBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(primaryKeyBtn) end
    primaryKeyBtn:SetSize(242, 22)
    primaryKeyBtn:SetPoint("LEFT", primarySrcBtn, "RIGHT", 8, 0)
    primaryKeyBtn:SetScript("OnClick", function(self)
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        if not entry then return end
        if entry.primary.kind == "playerResource" then
            openResourcePicker(self, entry.primary.resourceKey, function(k)
                svc.updateEntry(entry.id, { primary = { kind = "playerResource", resourceKey = k } })
                Panel.refresh()
            end)
        elseif entry.primary.kind == "playerStat" then
            openStatPicker(self, entry.primary.statKey, function(k)
                svc.updateEntry(entry.id, { primary = { kind = "playerStat", statKey = k } })
                Panel.refresh()
            end)
        elseif entry.primary.kind == "targetHealth" then
            local nextMode = (entry.primary.healthMode == "REVERSE_EXECUTE") and "EXECUTE" or "REVERSE_EXECUTE"
            local nextTh = (nextMode == "REVERSE_EXECUTE") and 0.80 or 0.20
            svc.updateEntry(entry.id, { primary = { kind = "targetHealth", healthMode = nextMode, threshold = nextTh } })
            Panel.refresh()
        end
    end)
    primaryKeyBtn:Hide()
    ctrl.primaryKeyBtn = primaryKeyBtn
end

local function buildLinkedListSection(editor, ctrl)
    local linkedHeader = editor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    linkedHeader:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, -120)
    if Theme and Theme.registerText then Theme.registerText(linkedHeader, "title") end
    ctrl.linkedHeader = linkedHeader

    local addLinkedBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(addLinkedBtn) end
    addLinkedBtn:SetSize(92, 20)
    addLinkedBtn:SetPoint("TOPRIGHT", editor, "TOPRIGHT", -148, -116)
    Locale.bindText(addLinkedBtn, "EAM_SYNERGY_ADD_LINKED", "+ 新增聯動")
    addLinkedBtn:SetScript("OnClick", function()
        local svc = getService()
        if not svc or not Panel.selectedId then return end
        local ok, _, idx = svc.addLinkedItem(Panel.selectedId, { kind = "spellCooldown", spellID = 0 })
        if ok and idx then Panel.selectedLinkedIndex = idx end
        Panel.refresh()
    end)

    local delLinkedBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(delLinkedBtn) end
    delLinkedBtn:SetSize(82, 20)
    delLinkedBtn:SetPoint("LEFT", addLinkedBtn, "RIGHT", 4, 0)
    Locale.bindText(delLinkedBtn, "EAM_SYNERGY_DEL_LINKED", "移除聯動")
    delLinkedBtn:SetScript("OnClick", function()
        local svc = getService()
        if not svc or not Panel.selectedId or Panel.selectedLinkedIndex < 1 then return end
        svc.removeLinkedItem(Panel.selectedId, Panel.selectedLinkedIndex)
        Panel.refresh()
    end)

    local lUpBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(lUpBtn) end
    lUpBtn:SetSize(22, 20)
    lUpBtn:SetPoint("LEFT", delLinkedBtn, "RIGHT", 4, 0)
    lUpBtn:SetText("↑")
    lUpBtn:SetScript("OnClick", function()
        local svc = getService()
        if not svc or not Panel.selectedId or Panel.selectedLinkedIndex < 2 then return end
        local ok, st = svc.moveLinkedItem(Panel.selectedId, Panel.selectedLinkedIndex, -1)
        if ok and st == "moved" then Panel.selectedLinkedIndex = Panel.selectedLinkedIndex - 1 end
        Panel.refresh()
    end)

    local lDownBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(lDownBtn) end
    lDownBtn:SetSize(22, 20)
    lDownBtn:SetPoint("LEFT", lUpBtn, "RIGHT", 2, 0)
    lDownBtn:SetText("↓")
    lDownBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        if not entry or Panel.selectedLinkedIndex < 1 then return end
        local count = entry.linkedItems and #entry.linkedItems or 0
        if Panel.selectedLinkedIndex >= count then return end
        local ok, st = svc.moveLinkedItem(Panel.selectedId, Panel.selectedLinkedIndex, 1)
        if ok and st == "moved" then Panel.selectedLinkedIndex = Panel.selectedLinkedIndex + 1 end
        Panel.refresh()
    end)

    local subBox = api.CreateFrame("Frame", nil, editor, "BackdropTemplate")
    subBox:SetPoint("TOPLEFT", editor, "TOPLEFT", 12, -140)
    subBox:SetSize(412, 106)
    subBox:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    subBox:SetBackdropColor(0.03, 0.03, 0.03, 0.72)
    subBox:SetBackdropBorderColor(0.45, 0.35, 0.22, 0.65)
    if Theme and Theme.registerFrame then Theme.registerFrame(subBox, "panel") end

    Panel.linkedRows = {}
    for k = 1, MAX_LINKED_ROWS do
        local row = api.CreateFrame("Button", nil, subBox)
        row:SetHeight(LINKED_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", subBox, "TOPLEFT", 4, -5 - (k - 1) * LINKED_ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", subBox, "TOPRIGHT", -4, -5 - (k - 1) * LINKED_ROW_HEIGHT)
        row:SetScript("OnClick", onLinkedRowClick)

        local selBg = row:CreateTexture(nil, "BACKGROUND")
        selBg:SetAllPoints(row)
        if selBg.SetColorTexture then pcall(selBg.SetColorTexture, selBg, 0.20, 0.70, 1.00, 0.20) end
        selBg:Hide()
        row.selBg = selBg

        local cb = api.CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(18, 18)
        cb:SetPoint("LEFT", row, "LEFT", 2, 0)
        cb:SetScript("OnClick", onLinkedRowCheckbox)
        row.cb = cb

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        row.icon = icon

        local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        text:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        safeCall(text, "SetJustifyH", "LEFT")
        safeCall(text, "SetWordWrap", false)
        if Theme and Theme.registerText then Theme.registerText(text, "body") end
        row.text = text

        row:Hide()
        Panel.linkedRows[k] = row
    end
end

local function createCompactSlider(parent, yTop, labelStr, minV, maxV, stepV, onChange)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, yTop)
    lbl:SetText(labelStr)
    local valText = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valText:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, yTop)
    local slider = api.CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetSize(404, 14)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, yTop - 16)
    slider:SetMinMaxValues(minV, maxV)
    slider:SetValueStep(stepV)
    safeCall(slider, "SetObeyStepOnDrag", true)
    if slider.Low then slider.Low:SetText(tostring(minV)) end
    if slider.High then slider.High:SetText(tostring(maxV)) end
    if slider.Text then slider.Text:SetText("") end
    slider:SetScript("OnValueChanged", onChange)
    return slider, valText
end

local function buildLinkedEditorSection(editor, ctrl)
    local linkedSrcBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(linkedSrcBtn) end
    linkedSrcBtn:SetSize(156, 22)
    linkedSrcBtn:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, -256)
    linkedSrcBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        local item = entry and entry.linkedItems and entry.linkedItems[Panel.selectedLinkedIndex]
        if not item then return end
        local nextKind = cycleList(svc.SOURCE_ORDER, item.kind)
        svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { kind = nextKind })
        Panel.refresh()
    end)
    ctrl.linkedSrcBtn = linkedSrcBtn

    local linkedIdEdit = api.CreateFrame("EditBox", nil, editor, "InputBoxTemplate")
    linkedIdEdit:SetSize(128, 22)
    linkedIdEdit:SetPoint("LEFT", linkedSrcBtn, "RIGHT", 8, 0)
    linkedIdEdit:SetAutoFocus(false)
    linkedIdEdit:SetNumeric(true)
    ctrl.linkedIdEdit = linkedIdEdit

    local linkedUnitBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(linkedUnitBtn) end
    linkedUnitBtn:SetSize(72, 22)
    linkedUnitBtn:SetPoint("LEFT", linkedIdEdit, "RIGHT", 6, 0)
    linkedUnitBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        local item = entry and entry.linkedItems and entry.linkedItems[Panel.selectedLinkedIndex]
        if not item then return end
        svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { kind = "aura", unit = (item.unit == "target") and "player" or "target" })
        Panel.refresh()
    end)
    ctrl.linkedUnitBtn = linkedUnitBtn

    local linkedKeyBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(linkedKeyBtn) end
    linkedKeyBtn:SetSize(242, 22)
    linkedKeyBtn:SetPoint("LEFT", linkedSrcBtn, "RIGHT", 8, 0)
    linkedKeyBtn:SetScript("OnClick", function(self)
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        local item = entry and entry.linkedItems and entry.linkedItems[Panel.selectedLinkedIndex]
        if not item then return end
        if item.kind == "playerResource" then
            openResourcePicker(self, item.resourceKey, function(k)
                svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { kind = "playerResource", resourceKey = k })
                Panel.refresh()
            end)
        elseif item.kind == "playerStat" then
            openStatPicker(self, item.statKey, function(k)
                svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { kind = "playerStat", statKey = k })
                Panel.refresh()
            end)
        elseif item.kind == "targetHealth" then
            local nextMode = (item.healthMode == "REVERSE_EXECUTE") and "EXECUTE" or "REVERSE_EXECUTE"
            local nextTh = (nextMode == "REVERSE_EXECUTE") and 0.80 or 0.20
            svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { kind = "targetHealth", healthMode = nextMode, threshold = nextTh })
            Panel.refresh()
        end
    end)
    linkedKeyBtn:Hide()
    ctrl.linkedKeyBtn = linkedKeyBtn

    local modeBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(modeBtn) end
    modeBtn:SetSize(200, 22)
    modeBtn:SetPoint("TOPLEFT", editor, "TOPLEFT", 14, -286)
    modeBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        local item = entry and entry.linkedItems and entry.linkedItems[Panel.selectedLinkedIndex]
        if not item then return end
        svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { visualMode = cycleList(svc.VISUAL_MODE_ORDER, item.visualMode) })
        Panel.refresh()
    end)
    ctrl.modeBtn = modeBtn

    local anchorBtn = api.CreateFrame("Button", nil, editor, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(anchorBtn) end
    anchorBtn:SetSize(200, 22)
    anchorBtn:SetPoint("LEFT", modeBtn, "RIGHT", 8, 0)
    anchorBtn:SetScript("OnClick", function()
        local svc = getService()
        local entry = svc and Panel.selectedId and svc.findEntryById(Panel.selectedId)
        local item = entry and entry.linkedItems and entry.linkedItems[Panel.selectedLinkedIndex]
        if not item then return end
        local list = (item.visualMode == "SIDE_WING") and svc.SIDE_ANCHORS or svc.CORNER_ANCHORS
        svc.updateLinkedItem(entry.id, Panel.selectedLinkedIndex, { anchorPos = cycleList(list, item.anchorPos) })
        Panel.refresh()
    end)
    ctrl.anchorBtn = anchorBtn

    ctrl.scaleSlider, ctrl.scaleText = createCompactSlider(editor, -318, "副圖示縮放 (%)", 30, 100, 5, function(self, val)
        if self.eamSilent then return end
        local svc = getService()
        if svc and Panel.selectedId and Panel.selectedLinkedIndex >= 1 then
            svc.updateLinkedItem(Panel.selectedId, Panel.selectedLinkedIndex, { linkedScale = val / 100 })
            ctrl.scaleText:SetText(string.format("%d%%", math.floor(val + 0.5)))
        end
    end)

    ctrl.ringSlider, ctrl.ringText = createCompactSlider(editor, -360, "外環粗細 (Ring px)", 4, 14, 1, function(self, val)
        if self.eamSilent then return end
        local svc = getService()
        if svc and Panel.selectedId and Panel.selectedLinkedIndex >= 1 then
            svc.updateLinkedItem(Panel.selectedId, Panel.selectedLinkedIndex, { ringThickness = math.floor(val + 0.5) })
            ctrl.ringText:SetText(string.format("%d px", math.floor(val + 0.5)))
        end
    end)

    ctrl.iconSizeSlider, ctrl.iconSizeText = createCompactSlider(editor, -402, "全域主圖示大小 (px)", 32, 80, 2, function(self, val)
        if self.eamSilent then return end
        local svc = getService()
        if svc then
            local cfg = svc.getConfig()
            cfg.iconSize = math.floor(val + 0.5)
            ctrl.iconSizeText:SetText(string.format("%d px", cfg.iconSize))
            svc.updateHUD("iconSize")
        end
    end)
end

local function buildRightColumn(frame)
    local editor = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    editor:SetPoint("TOPLEFT", frame, "TOPLEFT", 270, -46)
    editor:SetSize(436, 452)
    editor:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    editor:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    editor:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(editor, "panel") end

    local ctrl = Panel.controls
    buildPrimarySection(editor, ctrl)
    buildLinkedListSection(editor, ctrl)
    buildLinkedEditorSection(editor, ctrl)

    local saveBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(saveBtn) end
    saveBtn:SetSize(140, 24)
    saveBtn:SetPoint("TOPLEFT", editor, "BOTTOMLEFT", 0, -8)
    saveBtn:SetText("儲存套用")
    saveBtn:SetScript("OnClick", commitEditorToSelected)

    local moveBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(moveBtn) end
    moveBtn:SetSize(140, 24)
    moveBtn:SetPoint("LEFT", saveBtn, "RIGHT", 8, 0)
    Locale.bindText(moveBtn, "EAM_SYNERGY_MOVE_BTN", "移動位置")
    moveBtn:SetScript("OnClick", function()
        local svc = getService()
        if svc then svc.setActiveAnchors(not svc.isMoving) end
    end)

    local previewBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(previewBtn) end
    previewBtn:SetSize(140, 24)
    previewBtn:SetPoint("LEFT", moveBtn, "RIGHT", 8, 0)
    Locale.bindText(previewBtn, "EAM_SYNERGY_PREVIEW_BTN", "15 秒預覽")
    previewBtn:SetScript("OnClick", function()
        local svc = getService()
        if svc then svc.triggerTestPreview(15) end
    end)
end

local function ensureFrame()
    if Panel.frame then return true end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then return false end

    local frame = api.CreateFrame("Frame", "EAM_SynergyFocusOptionsFrame", parent, "BackdropTemplate")
    frame:SetSize(720, 548)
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
    Locale.bindText(title, "EAM_SYNERGY_PANEL_TITLE", "聯動焦點監控設定 (Focus Synergy)")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end

    local closeBtn = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function() Panel.close() end)

    buildLeftColumn(frame)
    buildRightColumn(frame)

    if type(_G.UISpecialFrames) == "table" then
        _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "EAM_SynergyFocusOptionsFrame"
    end
    Panel.frame = frame
    return true
end

function Panel.open(prefillEntryId)
    if inCombat() then
        print("|cff00ff96EAM|r " .. localized("EAM_CTX_COMBAT_BLOCKED", "戰鬥中無法開啟此視窗。"))
        return false, "combatBlocked"
    end
    if EAM.UI and type(EAM.UI.closeAllSidePanels) == "function" then
        EAM.UI.closeAllSidePanels("synergyFocus")
    end
    if not ensureFrame() then
        return false, "frameUnavailable"
    end
    if prefillEntryId then
        Panel.selectedId = prefillEntryId
        Panel.selectedLinkedIndex = 1
    end
    local mainFrame = _G.EAM_MainOptionsFrame
    if mainFrame and mainFrame.IsShown and mainFrame:IsShown() then
        Panel.frame:ClearAllPoints()
        Panel.frame:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 2, 0)
    end
    Panel.refresh()
    Panel.frame:Show()
    safeCall(Panel.frame, "Raise")
    return true, "opened"
end

function Panel.close()
    if Panel.frame then
        Panel.frame:Hide()
    end
end

function Panel.toggle()
    if Panel.frame and Panel.frame:IsShown() then
        Panel.close()
        return false, "closed"
    end
    return Panel.open()
end
