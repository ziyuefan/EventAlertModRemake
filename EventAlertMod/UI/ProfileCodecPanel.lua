--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/ProfileCodecPanel
檔案: UI\ProfileCodecPanel.lua

理念:
- 以清晰可視、可點擊與滾輪捲動的 EditBox 提供 EAMAP2 / EAMAP1 profile 分享，不依賴聊天框或系統剪貼簿 API。

責任:
- 開啟、匯出、預覽、合併套用與取代套用目前職業 profile。
- 將套用交易交給 Core/ProfileCodec 與 Core/SavedVariables。

邊界:
- 不在戰鬥中建立或修改 UI 結構。
- 不執行外部字串、不直接修改 EAM_DB。
]]
local _, EAM = ...

local api = EAM.API or {}
local Theme = EAM.Theme
local Locale = EAM.Locale
local Codec = EAM.Modules and EAM.Modules.ProfileCodec

local Panel = {
    frame = nil,
    scrollBG = nil,
    scrollFrame = nil,
    editBox = nil,
    placeholderText = nil,
    statusText = nil,
    pendingPlan = nil,
    checkboxes = {},
}
EAM.UI.ProfileCodecPanel = Panel

local MODULE_KEYS = {
    "playerAura",
    "targetAura",
    "spellCooldown",
    "itemCooldown",
    "groundEffect",
}

local SECTION_KEYS = {
    "layout",
    "playerResources",
    "generalConfig",
}

local function inCombat()
    return type(api.InCombatLockdown) == "function" and api.InCombatLockdown() == true
end

local function bindText(target, key, fallback)
    if Locale and type(Locale.bindText) == "function" then
        return Locale.bindText(target, key, fallback)
    end
    if target and type(target.SetText) == "function" then
        target:SetText((EAM.L and EAM.L[key]) or fallback or key)
        return true
    end
    return false
end

local function setStatus(key, fallback, ...)
    if not Panel.statusText then
        return
    end
    local text = (EAM.L and EAM.L[key]) or fallback or key
    if select("#", ...) > 0 then
        text = string.format(text, ...)
    end
    Panel.statusText:SetText(text)
end

local function updatePlaceholder()
    if not Panel.placeholderText or not Panel.editBox then
        return
    end
    local text = Panel.editBox:GetText() or ""
    if #text > 0 then
        Panel.placeholderText:Hide()
    else
        Panel.placeholderText:Show()
    end
end

local function selectAllForCopy()
    if not Panel.editBox then
        return
    end
    local ok = EAM.Util and EAM.Util.prepareEditBoxManualCopy
        and EAM.Util.prepareEditBoxManualCopy(Panel.editBox)
    if ok then
        setStatus("EAM_PROFILE_CODEC_STATUS_SELECTED", "已全選 payload；請按 Ctrl+C 複製。")
    else
        setStatus("EAM_PROFILE_CODEC_STATUS_SELECT_FAILED", "無法自動全選，請在文字欄位按 Ctrl+A、Ctrl+C。")
    end
end

local function clearText()
    if not Panel.editBox then
        return false
    end
    Panel.pendingPlan = nil
    Panel.editBox:SetText("")
    if Panel.scrollFrame and Panel.scrollFrame.SetVerticalScroll then
        Panel.scrollFrame:SetVerticalScroll(0)
    end
    updatePlaceholder()
    setStatus("EAM_PROFILE_CODEC_STATUS_READY", "就緒：請點擊「匯出目前職業」產生分享碼，或貼上 EAMAP2:/EAMAP1: 字串後點「預覽匯入」。")
    return true
end

local function getSelectedModulesAndSections()
    local modules = {}
    for i = 1, #MODULE_KEYS do
        local key = MODULE_KEYS[i]
        local cb = Panel.checkboxes[key]
        if cb and cb:GetChecked() then
            modules[#modules + 1] = key
        end
    end

    local sections = {
        modules = #modules > 0,
        layout = Panel.checkboxes.layout and Panel.checkboxes.layout:GetChecked() == true,
        playerResources = Panel.checkboxes.playerResources and Panel.checkboxes.playerResources:GetChecked() == true,
        generalConfig = Panel.checkboxes.generalConfig and Panel.checkboxes.generalConfig:GetChecked() == true,
    }
    return modules, sections
end

local function setAllCheckboxes(state)
    for _, cb in pairs(Panel.checkboxes) do
        if cb and cb.SetChecked then
            cb:SetChecked(state)
        end
    end
end

local function exportCurrent()
    if not Codec then
        setStatus("EAM_PROFILE_CODEC_STATUS_UNAVAILABLE", "Profile codec 尚未載入。")
        return false
    end
    local modules, sections = getSelectedModulesAndSections()
    local payload, report = Codec.exportProfile(modules, sections)
    if not payload then
        Panel.pendingPlan = nil
        setStatus("EAM_PROFILE_CODEC_STATUS_FAILED", "Profile 操作失敗：%s", tostring(report))
        return false
    end
    Panel.pendingPlan = nil
    if Panel.editBox then
        Panel.editBox:SetText(payload)
    end
    if Panel.scrollFrame and Panel.scrollFrame.SetVerticalScroll then
        Panel.scrollFrame:SetVerticalScroll(0)
    end
    updatePlaceholder()
    setStatus(
        "EAM_PROFILE_CODEC_STATUS_EXPORTED",
        "已匯出 %s 個監控；編碼後端：%s。請全選並複製 payload。",
        tostring(report.alertCount or 0),
        tostring(report.encodingBackend or "unknown")
    )
    return true
end

local function preview(mode)
    if not Codec or not Panel.editBox then
        return false
    end
    mode = (mode == "replace") and "replace" or "merge"
    local text = Panel.editBox:GetText()
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    local activeClass = saved and saved.getActiveClassToken and saved.getActiveClassToken() or nil
    local plan, reason = Codec.previewImport(text, { mode = mode, targetClassToken = activeClass })
    if not plan then
        Panel.pendingPlan = nil
        setStatus("EAM_PROFILE_CODEC_STATUS_FAILED", "Profile 操作失敗：%s", tostring(reason))
        return false
    end
    Panel.pendingPlan = plan
    local counts = plan.counts or {}
    local sec = plan.sections or {}

    if sec.layout ~= nil and Panel.checkboxes.layout then
        Panel.checkboxes.layout:SetChecked(sec.layout == true)
    end
    if sec.playerResources ~= nil and Panel.checkboxes.playerResources then
        Panel.checkboxes.playerResources:SetChecked(sec.playerResources == true)
    end
    if sec.generalConfig ~= nil and Panel.checkboxes.generalConfig then
        Panel.checkboxes.generalConfig:SetChecked(sec.generalConfig == true)
    end

    local secSummary = {}
    if sec.layout then secSummary[#secSummary + 1] = (EAM.L and EAM.L.EAM_PROFILE_SEC_LAYOUT) or "框架排版位置" end
    if sec.playerResources then secSummary[#secSummary + 1] = (EAM.L and EAM.L.EAM_PROFILE_SEC_RESOURCE) or "職業資源設定" end
    if sec.generalConfig then secSummary[#secSummary + 1] = (EAM.L and EAM.L.EAM_PROFILE_SEC_CONFIG) or "一般偏好設定" end
    local secText = #secSummary > 0 and ("；包含設定: " .. table.concat(secSummary, ", ")) or ""
    if plan.sourceClassToken and plan.targetClassToken and plan.sourceClassToken ~= plan.targetClassToken then
        secText = secText .. string.format(" (%s -> %s)", plan.sourceClassToken, plan.targetClassToken)
    end

    setStatus(
        "EAM_PROFILE_CODEC_STATUS_PREVIEW",
        "預覽 %s：告警新增 %d、更新 %d、未變更 %d、移除 %d%s。",
        mode,
        counts.add or 0,
        counts.update or 0,
        counts.unchanged or 0,
        counts.remove or 0,
        secText
    )
    return true
end

local function apply(mode)
    mode = (mode == "replace") and "replace" or "merge"
    if not Panel.pendingPlan or Panel.pendingPlan.mode ~= mode then
        if not preview(mode) then
            return false
        end
    end
    if not Codec then
        return false
    end
    local _, sections = getSelectedModulesAndSections()
    local report, reason = Codec.applyImport(Panel.pendingPlan, mode, nil, sections)
    if not report then
        setStatus("EAM_PROFILE_CODEC_STATUS_FAILED", "Profile 操作失敗：%s", tostring(reason))
        return false
    end
    Panel.pendingPlan = nil
    if EAM.UI.Options and EAM.UI.Options.notifyConfigChanged then
        EAM.UI.Options.notifyConfigChanged(false)
    end
    setStatus(
        "EAM_PROFILE_CODEC_STATUS_APPLIED",
        "已套用：新增 %d、更新 %d、未變更 %d、移除 %d。",
        report.added or 0,
        report.updated or 0,
        report.unchanged or 0,
        report.removed or 0
    )
    return true
end

local function createFrame()
    if Panel.frame then
        return Panel.frame
    end
    if inCombat() or type(api.CreateFrame) ~= "function" then
        return nil, "combatBlocked"
    end

    local frame = api.CreateFrame("Frame", "EAM_ProfileCodecPanel", UIParent, "BackdropTemplate")
    frame:SetSize(760, 600)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        local mainFrame = _G.EAM_MainOptionsFrame
        if mainFrame and mainFrame:IsShown() then
            mainFrame:StartMoving()
        else
            frame:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function()
        local mainFrame = _G.EAM_MainOptionsFrame
        if mainFrame and mainFrame:IsShown() then
            mainFrame:StopMovingOrSizing()
        else
            frame:StopMovingOrSizing()
        end
    end)
    local titleClose = api.CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    titleClose:SetSize(28, 28)
    titleClose:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
    titleClose:SetScript("OnClick", function()
        frame:Hide()
    end)
    frame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetBackdropColor(0.08, 0.06, 0.05, 0.98)
    frame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(frame, "window") end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -16)
    bindText(title, "EAM_PROFILE_CODEC_TITLE", "EAM 職業 Profile 分享")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end

    local description = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -40)
    description:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -40)
    description:SetJustifyH("LEFT")
    bindText(description, "EAM_PROFILE_CODEC_DESC", "貼上 EAMAP2: / EAMAP1: 分享字串，先預覽，再選擇合併或取代。Base64 不是加密。")
    if Theme and Theme.registerText then Theme.registerText(description, "body") end

    -- Checkboxes Row 1 (告警模組)
    local function makeCheckbox(name, textKey, fallbackText, x, y, tipText)
        local cb = api.CreateFrame("CheckButton", "EAM_ProfileCB_" .. name, frame, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
        cb:SetChecked(true)
        local label = cb.text or _G[cb:GetName() .. "Text"]
        if label then
            bindText(label, textKey, fallbackText)
            if Theme and Theme.registerText then Theme.registerText(label, "body") end
        end
        if tipText and EAM.UI.setTooltip then
            EAM.UI.setTooltip(cb, tipText, fallbackText)
        end
        Panel.checkboxes[name] = cb
        return cb
    end

    makeCheckbox("playerAura", "EAM_PROFILE_SEC_SELF", "自身光環", 18, -62, "匯出/匯入自身光環之法術清單與條件")
    makeCheckbox("targetAura", "EAM_PROFILE_SEC_TARGET", "目標光環", 140, -62, "匯出/匯入目標光環之法術清單與條件")
    makeCheckbox("spellCooldown", "EAM_PROFILE_SEC_SPELL_CD", "技能冷卻", 262, -62, "匯出/匯入技能冷卻之法術清單與覆寫行為")
    makeCheckbox("itemCooldown", "EAM_PROFILE_SEC_ITEM_CD", "物品冷卻", 384, -62, "匯出/匯入物品冷卻之監控清單")
    makeCheckbox("groundEffect", "EAM_PROFILE_SEC_GROUND", "地面效果", 506, -62, "匯出/匯入地面效果之法術清單與秒數設定")

    -- Checkboxes Row 2 (排版與設定)
    makeCheckbox("layout", "EAM_PROFILE_SEC_LAYOUT", "框架排版位置", 18, -92, "匯出/匯入所有告警框架之螢幕座標與成長方向排版")
    makeCheckbox("playerResources", "EAM_PROFILE_SEC_RESOURCE", "職業資源設定", 160, -92, "匯出/匯入玩家職業能量條之細部樣式與門檻設定")
    makeCheckbox("generalConfig", "EAM_PROFILE_SEC_CONFIG", "一般偏好設定", 302, -92, "匯出/匯入音效、字型、倒數位置等全域偏好設定")

    -- Quick selection buttons
    local function makeQuickBtn(textKey, fallbackText, width, x, y, handler, tipText)
        local btn = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(width, 22)
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
        bindText(btn, textKey, fallbackText)
        btn:SetScript("OnClick", handler)
        if tipText and EAM.UI.setTooltip then
            EAM.UI.setTooltip(btn, tipText, fallbackText)
        end
        if Theme and Theme.registerButton then Theme.registerButton(btn) end
        return btn
    end

    makeQuickBtn("EAM_PROFILE_BTN_CLEAR", "清空", 52, 420, -94, clearText, "清空文字方塊與待套用預覽狀態")
    makeQuickBtn("EAM_PROFILE_BTN_SELECT_ALL", "全選", 55, 478, -94, function()
        setAllCheckboxes(true)
    end, "一鍵勾選所有告警清單、排版與偏好設定")
    makeQuickBtn("EAM_PROFILE_BTN_ALERTS_ONLY", "僅告警清單", 96, 538, -94, function()
        setAllCheckboxes(false)
        for i = 1, #MODULE_KEYS do
            if Panel.checkboxes[MODULE_KEYS[i]] then Panel.checkboxes[MODULE_KEYS[i]]:SetChecked(true) end
        end
    end, "僅勾選 5 大告警法術清單項目")
    makeQuickBtn("EAM_PROFILE_BTN_LAYOUT_ONLY", "僅排版設定", 96, 640, -94, function()
        setAllCheckboxes(false)
        for i = 1, #SECTION_KEYS do
            if Panel.checkboxes[SECTION_KEYS[i]] then Panel.checkboxes[SECTION_KEYS[i]]:SetChecked(true) end
        end
    end, "僅勾選框架排版、職業資源與一般設定")

    -- Visible dark text container (ScrollBG -> ScrollFrame -> EditBox)
    local scrollBG = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    scrollBG:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -126)
    scrollBG:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 84)
    scrollBG:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    scrollBG:SetBackdropColor(0.04, 0.04, 0.07, 0.94)
    scrollBG:SetBackdropBorderColor(0.45, 0.45, 0.55, 0.9)
    scrollBG:EnableMouse(true)
    if Theme and Theme.registerFrame then Theme.registerFrame(scrollBG, "panel") end
    Panel.scrollBG = scrollBG

    local scrollFrame = api.CreateFrame(
        "ScrollFrame",
        "EAM_ProfileCodecScrollFrame",
        scrollBG,
        "UIPanelScrollFrameTemplate"
    )
    scrollFrame:SetPoint("TOPLEFT", scrollBG, "TOPLEFT", 8, -8)
    scrollFrame:SetPoint("BOTTOMRIGHT", scrollBG, "BOTTOMRIGHT", -28, 8)
    scrollFrame:EnableMouse(true)
    scrollFrame:EnableMouseWheel(true)
    local scrollBar = scrollFrame.ScrollBar or _G.EAM_ProfileCodecScrollFrameScrollBar
    if scrollBar then
        scrollBar.scrollStep = 44
    end
    Panel.scrollFrame = scrollFrame

    local editBox = api.CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetMaxLetters(262144)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
    editBox:SetWidth(676)
    editBox:SetHeight(360)
    scrollFrame:SetScrollChild(editBox)
    Panel.editBox = editBox

    local placeholderText = scrollBG:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholderText:SetPoint("TOPLEFT", scrollBG, "TOPLEFT", 14, -14)
    placeholderText:SetPoint("TOPRIGHT", scrollBG, "TOPRIGHT", -36, -14)
    placeholderText:SetJustifyH("LEFT")
    bindText(placeholderText, "EAM_PROFILE_CODEC_PLACEHOLDER", "點此貼上 EAMAP2: / EAMAP1: 分享字串，或點擊「匯出目前職業」產生設定碼…")
    Panel.placeholderText = placeholderText

    scrollBG:SetScript("OnMouseDown", function()
        if editBox and editBox.SetFocus then editBox:SetFocus() end
    end)
    scrollFrame:SetScript("OnMouseDown", function()
        if editBox and editBox.SetFocus then editBox:SetFocus() end
    end)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local cur = (type(self.GetVerticalScroll) == "function" and self:GetVerticalScroll()) or 0
        local maxScroll = (type(self.GetVerticalScrollRange) == "function" and self:GetVerticalScrollRange()) or 0
        local step = 44
        local nextPos = cur - (delta or 0) * step
        if nextPos < 0 then nextPos = 0 end
        if nextPos > maxScroll then nextPos = maxScroll end
        if type(self.SetVerticalScroll) == "function" then
            self:SetVerticalScroll(nextPos)
        end
    end)

    editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        frame:Hide()
    end)
    editBox:SetScript("OnTextChanged", function(self)
        Panel.pendingPlan = nil
        local text = self:GetText() or ""
        local vpH = (type(scrollFrame.GetHeight) == "function" and scrollFrame:GetHeight()) or 360
        if vpH < 360 then vpH = 360 end
        local _, lineBreaks = string.gsub(text, "\n", "\n")
        local estLines = math.max(lineBreaks + 1, math.ceil(#text / 68))
        self:SetHeight(math.max(vpH, estLines * 16 + 24))
        if type(scrollFrame.UpdateScrollChildRect) == "function" then
            scrollFrame:UpdateScrollChildRect()
        end
        updatePlaceholder()
    end)
    editBox:SetScript("OnCursorChanged", function(_, _, y, _, height)
        if type(y) ~= "number" or type(height) ~= "number" then
            return
        end
        local current = (type(scrollFrame.GetVerticalScroll) == "function" and scrollFrame:GetVerticalScroll()) or 0
        local viewportHeight = (type(scrollFrame.GetHeight) == "function" and scrollFrame:GetHeight()) or 360
        local cursorTop = -y
        local cursorBottom = cursorTop + height
        local target = current
        if cursorTop < current then
            target = cursorTop
        elseif cursorBottom > current + viewportHeight then
            target = cursorBottom - viewportHeight
        end
        local maximum = (type(scrollFrame.GetVerticalScrollRange) == "function" and scrollFrame:GetVerticalScrollRange()) or 0
        target = math.max(0, math.min(maximum, target))
        if target ~= current and type(scrollFrame.SetVerticalScroll) == "function" then
            scrollFrame:SetVerticalScroll(target)
        end
    end)

    local statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 56)
    statusText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 56)
    statusText:SetJustifyH("LEFT")
    if Theme and Theme.registerText then Theme.registerText(statusText, "body") end
    Panel.statusText = statusText

    local function makeButton(key, fallback, width, point, handler, tipText)
        local button = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(width, 26)
        button:SetPoint(unpack(point))
        bindText(button, key, fallback)
        button:SetScript("OnClick", handler)
        if tipText and EAM.UI.setTooltip then
            EAM.UI.setTooltip(button, tipText, fallback)
        end
        if Theme and Theme.registerButton then Theme.registerButton(button) end
        return button
    end

    makeButton("EAM_PROFILE_CODEC_EXPORT", "匯出目前職業", 120, { "BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 18 }, exportCurrent, "將勾選的模組設定序列化編碼為分享字串並填入文字方塊")
    makeButton("EAM_PROFILE_CODEC_SELECT", "全選複製", 90, { "BOTTOMLEFT", frame, "BOTTOMLEFT", 146, 18 }, selectAllForCopy, "全選文字方塊中的所有文字以便按 Ctrl+C 複製分享")
    makeButton("EAM_PROFILE_CODEC_PREVIEW", "預覽匯入", 95, { "BOTTOMLEFT", frame, "BOTTOMLEFT", 244, 18 }, function() preview("merge") end, "解析文字方塊中的字串並預覽即將變更的項目數量")
    makeButton("EAM_PROFILE_CODEC_MERGE", "合併套用", 95, { "BOTTOMLEFT", frame, "BOTTOMLEFT", 347, 18 }, function() apply("merge") end, "將匯入字串與目前設定合併（保留現有項目並追加/更新）")
    makeButton("EAM_PROFILE_CODEC_REPLACE", "取代套用", 95, { "BOTTOMLEFT", frame, "BOTTOMLEFT", 450, 18 }, function() apply("replace") end, "以匯入字串完全覆蓋取代目前的法術與設定")
    makeButton("EAM_PROFILE_CODEC_CLOSE", "關閉", 80, { "BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 18 }, function() frame:Hide() end, "關閉 Profile 分享面板")

    if type(UISpecialFrames) == "table" then
        UISpecialFrames[#UISpecialFrames + 1] = "EAM_ProfileCodecPanel"
    end
    frame:Hide()
    Panel.frame = frame
    return frame
end

function Panel.open()
    if inCombat() then
        print("|cff00ff96EAM|r " .. ((EAM.L and EAM.L.EAM_PROFILE_CODEC_COMBAT) or "戰鬥中無法開啟 profile 分享。"))
        return false, "combatBlocked"
    end
    if EAM.UI and type(EAM.UI.closeAllSidePanels) == "function" then
        EAM.UI.closeAllSidePanels("profile")
    end
    local frame, reason = createFrame()
    if not frame then return false, reason or "frameUnavailable" end
    local mainFrame = _G.EAM_MainOptionsFrame
    if mainFrame and mainFrame:IsShown() then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", mainFrame, "TOPRIGHT", 2, 0)
    else
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
    frame:Show()
    frame:Raise()
    updatePlaceholder()
    if Panel.editBox and #(Panel.editBox:GetText() or "") == 0 then
        setStatus("EAM_PROFILE_CODEC_STATUS_READY", "就緒：請點擊「匯出目前職業」產生分享碼，或貼上 EAMAP2:/EAMAP1: 字串後點「預覽匯入」。")
    end
    return true
end

function Panel.openExport()
    local ok, reason = Panel.open()
    if not ok then return false, reason end
    exportCurrent()
    return true
end

function Panel.hide()
    if Panel.frame then Panel.frame:Hide() end
end

Panel.exportCurrent = exportCurrent
Panel.previewCurrent = preview
Panel.clearText = clearText
Panel.close = Panel.hide
