--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail / Forever Dual-Flavor
Module: UI/GroupCapAuraPanel
檔案: UI\GroupCapAuraPanel.lua

理念:
- 為獨立「隊友定額光環追蹤器（GroupCapAuraService）」提供 11 主題色一致的設定面板（620x440）。
- 左欄列出最多 10 列池化規則清單＋新增法術 ID＋一鍵載入職業預設；右欄編輯全域開關、尺寸與單規則上限 (1..4)。
- 戰鬥中禁止開啟或建立 UI 框架，零 taint。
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
    selectedRuleId = nil,
}
EAM.UI.GroupCapAuraPanel = Panel

local VISIBLE_ROWS = 10
local ROW_HEIGHT = 28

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
    return EAM.Services and EAM.Services.GroupCapAuraService
end

local function onRowClick(self)
    if self.eamRule then
        Panel.selectedRuleId = self.eamRule.id
        Panel.refresh()
    end
end

local function onRowCheckbox(self)
    local svc = getService()
    if svc and self.eamRule then
        svc.updateRule(self.eamRule.id, { enabled = (self.GetChecked and self:GetChecked() == true) })
        Panel.refresh()
    end
end

local function onRowDelete(self)
    local svc = getService()
    if svc and self.eamRule then
        svc.removeRule(self.eamRule.id)
        if Panel.selectedRuleId == self.eamRule.id then
            Panel.selectedRuleId = nil
        end
        Panel.refresh()
    end
end

function Panel.refresh()
    if not Panel.frame then return end
    local svc = getService()
    if not svc then return end
    local cfg = svc.getConfig()
    local rules = svc.getRules()
    local ctrl = Panel.controls

    if ctrl.enableCb and ctrl.enableCb.SetChecked then ctrl.enableCb:SetChecked(cfg.enabled ~= false) end
    if ctrl.showNameCb and ctrl.showNameCb.SetChecked then ctrl.showNameCb:SetChecked(cfg.showTargetName ~= false) end
    if ctrl.globalMissCb and ctrl.globalMissCb.SetChecked then ctrl.globalMissCb:SetChecked(cfg.alertWhenMissing ~= false) end
    if ctrl.sizeSlider then
        ctrl.sizeSlider.eamSilent = true
        ctrl.sizeSlider:SetValue(cfg.iconSize or 44)
        ctrl.sizeSlider.eamSilent = false
    end
    if ctrl.sizeText then ctrl.sizeText:SetText(string.format("%d px", cfg.iconSize or 44)) end

    if not Panel.selectedRuleId and #rules > 0 then
        Panel.selectedRuleId = rules[1].id
    end
    local selected = nil
    for i = 1, #rules do
        if rules[i].id == Panel.selectedRuleId then selected = rules[i]; break end
    end
    if not selected and #rules > 0 then
        Panel.selectedRuleId = rules[1].id
        selected = rules[1]
    end

    for slot = 1, VISIBLE_ROWS do
        local row = Panel.rows[slot]
        local rule = rules[slot]
        row.eamRule = rule
        row.cb.eamRule = rule
        row.delBtn.eamRule = rule
        if rule then
            if row.cb.SetChecked then row.cb:SetChecked(rule.enabled ~= false) end
            local icon = 134400
            local cSpell = _G.C_Spell or api.C_Spell
            if cSpell and cSpell.GetSpellTexture then
                local ok, tex = pcall(cSpell.GetSpellTexture, rule.spellID)
                if ok and tex then icon = tex end
            end
            row.icon:SetTexture(icon)
            row.text:SetText(string.format("%s [%d]", tostring(rule.label or rule.spellID), rule.maxTargets or 1))
            if row.selBg then
                if rule.id == Panel.selectedRuleId then row.selBg:Show() else row.selBg:Hide() end
            end
            row:Show()
        else
            row:Hide()
        end
    end

    if selected then
        ctrl.selTitle:SetText(string.format("%s (ID %d)", tostring(selected.label or selected.spellID), selected.spellID or 0))
        ctrl.maxSlider.eamSilent = true
        ctrl.maxSlider:SetValue(selected.maxTargets or 1)
        ctrl.maxSlider.eamSilent = false
        ctrl.maxText:SetText(tostring(selected.maxTargets or 1))
        ctrl.onlyPlayerCb:SetChecked(selected.onlyFromPlayer ~= false)
        ctrl.ruleMissCb:SetChecked(selected.alertWhenMissing ~= false)
    else
        ctrl.selTitle:SetText("尚未選擇規則")
        ctrl.maxText:SetText("-")
    end
end

local function buildLeftColumn(frame, ctrl)
    local box = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -46)
    box:SetSize(280, 294)
    box:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    box:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    box:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(box, "panel") end

    Panel.rows = {}
    for slot = 1, VISIBLE_ROWS do
        local row = api.CreateFrame("Button", nil, box)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -6 - (slot - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", box, "TOPRIGHT", -6, -6 - (slot - 1) * ROW_HEIGHT)
        row:SetScript("OnClick", onRowClick)

        local selBg = row:CreateTexture(nil, "BACKGROUND")
        selBg:SetAllPoints(row)
        if selBg.SetColorTexture then pcall(selBg.SetColorTexture, selBg, 0.20, 0.72, 1.00, 0.20) end
        selBg:Hide()
        row.selBg = selBg

        local cb = api.CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(18, 18)
        cb:SetPoint("LEFT", row, "LEFT", 2, 0)
        cb:SetScript("OnClick", onRowCheckbox)
        row.cb = cb

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        row.icon = icon

        local delBtn = api.CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(delBtn) end
        delBtn:SetSize(22, 18)
        delBtn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        delBtn:SetText("×")
        delBtn:SetScript("OnClick", onRowDelete)
        row.delBtn = delBtn

        local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        text:SetPoint("RIGHT", delBtn, "LEFT", -4, 0)
        safeCall(text, "SetJustifyH", "LEFT")
        safeCall(text, "SetWordWrap", false)
        if Theme and Theme.registerText then Theme.registerText(text, "body") end
        row.text = text

        row:Hide()
        Panel.rows[slot] = row
    end

    local addEdit = api.CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    addEdit:SetSize(140, 22)
    addEdit:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 4, -10)
    addEdit:SetAutoFocus(false)
    addEdit:SetNumeric(true)
    ctrl.addEdit = addEdit

    local addBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(addBtn) end
    addBtn:SetSize(130, 22)
    addBtn:SetPoint("LEFT", addEdit, "RIGHT", 6, 0)
    Locale.bindText(addBtn, "EAM_GROUP_CAP_ADD_SPELL", "+ 新增法術 ID")
    addBtn:SetScript("OnClick", function()
        local svc = getService()
        local sid = math.floor(tonumber(ctrl.addEdit:GetText()) or 0)
        if svc and sid > 0 then
            local ok, rule = svc.addRule({ spellID = sid, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true })
            if ok and rule then
                Panel.selectedRuleId = rule.id
                ctrl.addEdit:SetText("")
            end
            Panel.refresh()
        end
    end)

    local presetBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(presetBtn) end
    presetBtn:SetSize(280, 24)
    presetBtn:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -40)
    Locale.bindText(presetBtn, "EAM_GROUP_CAP_LOAD_PRESETS", "一鍵載入本職業預設")
    presetBtn:SetScript("OnClick", function()
        local svc = getService()
        if svc then svc.loadClassPresets() end
        Panel.refresh()
    end)
end

local function buildRightColumn(frame, ctrl)
    local ed = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    ed:SetPoint("TOPLEFT", frame, "TOPLEFT", 304, -46)
    ed:SetSize(302, 330)
    ed:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    ed:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    ed:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(ed, "panel") end

    local enableCb = api.CreateFrame("CheckButton", nil, ed, "UICheckButtonTemplate")
    enableCb:SetSize(22, 22)
    enableCb:SetPoint("TOPLEFT", ed, "TOPLEFT", 12, -10)
    enableCb:SetScript("OnClick", function(self)
        local sv = EAM.Modules and EAM.Modules.SavedVariables
        if sv and sv.updateModuleToggle then
            sv.updateModuleToggle("groupCapAura", self.GetChecked and self:GetChecked() == true)
        end
    end)
    ctrl.enableCb = enableCb
    local enableLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enableLbl:SetPoint("LEFT", enableCb, "RIGHT", 4, 0)
    Locale.bindText(enableLbl, "EAM_MODULE_GROUP_CAP_AURA", "隊友定額光環追蹤")

    local showNameCb = api.CreateFrame("CheckButton", nil, ed, "UICheckButtonTemplate")
    showNameCb:SetSize(20, 20)
    showNameCb:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -38)
    showNameCb:SetScript("OnClick", function(self)
        local svc = getService()
        if svc then
            svc.getConfig().showTargetName = (self.GetChecked and self:GetChecked() == true)
            svc.updateHUD("showTargetName")
        end
    end)
    ctrl.showNameCb = showNameCb
    local showNameLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    showNameLbl:SetPoint("LEFT", showNameCb, "RIGHT", 4, 0)
    Locale.bindText(showNameLbl, "EAM_GROUP_CAP_SHOW_TARGET", "顯示目標名字")

    local globalMissCb = api.CreateFrame("CheckButton", nil, ed, "UICheckButtonTemplate")
    globalMissCb:SetSize(20, 20)
    globalMissCb:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -62)
    globalMissCb:SetScript("OnClick", function(self)
        local svc = getService()
        if svc then
            svc.getConfig().alertWhenMissing = (self.GetChecked and self:GetChecked() == true)
            svc.updateHUD("alertWhenMissing")
        end
    end)
    ctrl.globalMissCb = globalMissCb
    local globalMissLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    globalMissLbl:SetPoint("LEFT", globalMissCb, "RIGHT", 4, 0)
    Locale.bindText(globalMissLbl, "EAM_GROUP_CAP_MISSING_ALERT", "缺額時高亮提醒 (缺 N)")

    local sizeLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sizeLbl:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -92)
    sizeLbl:SetText("全域圖示大小")
    local sizeText = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sizeText:SetPoint("TOPRIGHT", ed, "TOPRIGHT", -14, -92)
    ctrl.sizeText = sizeText
    local sizeSlider = api.CreateFrame("Slider", nil, ed, "OptionsSliderTemplate")
    sizeSlider:SetSize(272, 14)
    sizeSlider:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -108)
    sizeSlider:SetMinMaxValues(28, 72)
    sizeSlider:SetValueStep(2)
    safeCall(sizeSlider, "SetObeyStepOnDrag", true)
    if sizeSlider.Low then sizeSlider.Low:SetText("28") end
    if sizeSlider.High then sizeSlider.High:SetText("72") end
    if sizeSlider.Text then sizeSlider.Text:SetText("") end
    sizeSlider:SetScript("OnValueChanged", function(self, val)
        if self.eamSilent then return end
        local svc = getService()
        if svc then
            svc.getConfig().iconSize = math.floor(val + 0.5)
            ctrl.sizeText:SetText(string.format("%d px", svc.getConfig().iconSize))
            svc.updateHUD("iconSize")
        end
    end)
    ctrl.sizeSlider = sizeSlider

    local selTitle = ed:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selTitle:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -144)
    if Theme and Theme.registerText then Theme.registerText(selTitle, "title") end
    ctrl.selTitle = selTitle

    local maxLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    maxLbl:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -172)
    Locale.bindText(maxLbl, "EAM_GROUP_CAP_MAX_TARGETS", "最大同時存在目標數 (1-4)")
    local maxText = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    maxText:SetPoint("TOPRIGHT", ed, "TOPRIGHT", -14, -172)
    ctrl.maxText = maxText
    local maxSlider = api.CreateFrame("Slider", nil, ed, "OptionsSliderTemplate")
    maxSlider:SetSize(272, 14)
    maxSlider:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -188)
    maxSlider:SetMinMaxValues(1, 4)
    maxSlider:SetValueStep(1)
    safeCall(maxSlider, "SetObeyStepOnDrag", true)
    if maxSlider.Low then maxSlider.Low:SetText("1") end
    if maxSlider.High then maxSlider.High:SetText("4") end
    if maxSlider.Text then maxSlider.Text:SetText("") end
    maxSlider:SetScript("OnValueChanged", function(self, val)
        if self.eamSilent then return end
        local svc = getService()
        if svc and Panel.selectedRuleId then
            svc.updateRule(Panel.selectedRuleId, { maxTargets = math.floor(val + 0.5) })
            Panel.refresh()
        end
    end)
    ctrl.maxSlider = maxSlider

    local onlyPlayerCb = api.CreateFrame("CheckButton", nil, ed, "UICheckButtonTemplate")
    onlyPlayerCb:SetSize(20, 20)
    onlyPlayerCb:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -220)
    onlyPlayerCb:SetScript("OnClick", function(self)
        local svc = getService()
        if svc and Panel.selectedRuleId then
            svc.updateRule(Panel.selectedRuleId, { onlyFromPlayer = (self.GetChecked and self:GetChecked() == true) })
        end
    end)
    ctrl.onlyPlayerCb = onlyPlayerCb
    local onlyPlayerLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    onlyPlayerLbl:SetPoint("LEFT", onlyPlayerCb, "RIGHT", 4, 0)
    onlyPlayerLbl:SetText("僅計算自己／寵物施放")

    local ruleMissCb = api.CreateFrame("CheckButton", nil, ed, "UICheckButtonTemplate")
    ruleMissCb:SetSize(20, 20)
    ruleMissCb:SetPoint("TOPLEFT", ed, "TOPLEFT", 14, -246)
    ruleMissCb:SetScript("OnClick", function(self)
        local svc = getService()
        if svc and Panel.selectedRuleId then
            svc.updateRule(Panel.selectedRuleId, { alertWhenMissing = (self.GetChecked and self:GetChecked() == true) })
        end
    end)
    ctrl.ruleMissCb = ruleMissCb
    local ruleMissLbl = ed:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ruleMissLbl:SetPoint("LEFT", ruleMissCb, "RIGHT", 4, 0)
    ruleMissLbl:SetText("此法術未掛滿時提示缺額")

    local moveBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(moveBtn) end
    moveBtn:SetSize(146, 24)
    moveBtn:SetPoint("TOPLEFT", ed, "BOTTOMLEFT", 0, -8)
    Locale.bindText(moveBtn, "EAM_SYNERGY_MOVE_BTN", "移動位置")
    moveBtn:SetScript("OnClick", function()
        local svc = getService()
        if svc then svc.setActiveAnchors(not svc.isMoving) end
    end)

    local previewBtn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(previewBtn) end
    previewBtn:SetSize(148, 24)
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
    local frame = api.CreateFrame("Frame", "EAM_GroupCapAuraOptionsFrame", parent, "BackdropTemplate")
    frame:SetSize(620, 440)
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
    Locale.bindText(title, "EAM_GROUP_CAP_PANEL_TITLE", "隊友定額光環追蹤 (Group Cap Aura)")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end

    local closeBtn = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    closeBtn:SetScript("OnClick", function() Panel.close() end)

    buildLeftColumn(frame, Panel.controls)
    buildRightColumn(frame, Panel.controls)

    if type(_G.UISpecialFrames) == "table" then
        _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "EAM_GroupCapAuraOptionsFrame"
    end
    Panel.frame = frame
    return true
end

function Panel.open()
    if inCombat() then
        print("|cff00ff96EAM|r " .. localized("EAM_CTX_COMBAT_BLOCKED", "戰鬥中無法開啟此視窗。"))
        return false, "combatBlocked"
    end
    if EAM.UI and type(EAM.UI.closeAllSidePanels) == "function" then
        EAM.UI.closeAllSidePanels("groupCapAura")
    end
    if not ensureFrame() then return false, "frameUnavailable" end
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
    if Panel.frame then Panel.frame:Hide() end
end

function Panel.toggle()
    if Panel.frame and Panel.frame:IsShown() then
        Panel.close()
        return false, "closed"
    end
    return Panel.open()
end
