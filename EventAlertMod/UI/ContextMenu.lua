--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/ContextMenu
檔案: UI\ContextMenu.lua

理念:
- 建立完全遵循 EAM 11 套主題色（UI/Theme.lua）的自有右鍵選單引擎，取代固定暗色之暴雪原生選單外觀。
- 全程零閉包靜態分派器、模組級池化列復用與批次 Hide/Show，兼顧低 GC 效能與 Retail 12.1.7／Forever 1.60.1／PTR 12.2.0 零 taint。

責任:
- 提供主選單（EAM_ContextMenuRoot）、子選單（EAM_ContextMenuSub）與透明點擊關閉遮罩（EAM_ContextMenuBackdrop）。
- 強制戰鬥中 fail-closed 禁用，並監聽 PLAYER_REGEN_DISABLED 自動精準關閉自身選單（絕不呼叫全域 Menu.GetManager():CloseMenus()）。
- 提供 5 道閘門安全物品名稱補載（ContinueWithCancelOnItemLoad），於關閉或世代過期時自動取消。
- 提供統一 ContextMenu.bindRightClick(frame, opts) 綁定器，保留既有左鍵行為。

邊界:
- 不觸碰任何 Blizzard secure/protected frame 或 Native CustomAuraContainer。
- 不讀取任何 Secret Value；僅消費安全 scalar 字串與正整數 ID。
- 不使用 UISpecialFrames，ESC 透過受戰鬥保護之 OnKeyDown 安全攔截關閉。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local api = EAM.API or {}
local Util = EAM.Util or {}
local Theme = EAM.UI.Theme

local ROW_HEIGHT = 22
local SEP_HEIGHT = 7
local TITLE_HEIGHT = 24
local MENU_PADDING = 6
local MIN_MENU_WIDTH = 168
local MAX_MENU_WIDTH = 340
local MAX_VISIBLE_ROWS = 18

local ContextMenu = {
    initialized = false,
    generation = 0,
    backdrop = nil,
    rootFrame = nil,
    subFrame = nil,
    openState = false,
    activeOwner = nil,
    activeBuilder = nil,
    activeOpts = nil,
    activeRootItems = nil,
    activeSubItems = nil,
    activeSubParentRow = nil,
    activeSubParentEntry = nil,
    pendingItemCancel = nil,
    pendingItemGeneration = nil,
    rootScrollOffset = 0,
    subScrollOffset = 0,
}
EAM.UI.ContextMenu = ContextMenu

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

local function isSafePositiveNumber(value)
    if Util.isSafePositiveNumber then
        return Util.isSafePositiveNumber(value)
    end
    return type(value) == "number" and value > 0 and value == value
end

local function canDoHeavyWork()
    local perf = EAM.Modules and EAM.Modules.Performance
    if perf and type(perf.canDoHeavyWork) == "function" then
        return perf.canDoHeavyWork() == true
    end
    return true
end

local function getPalette()
    if Theme and type(Theme.getPalette) == "function" then
        return Theme.getPalette()
    end
    return {
        menuBackground = { 0.05, 0.04, 0.03, 0.98 },
        menuBorder = { 0.65, 0.48, 0.25, 1 },
        titleText = { 1.00, 0.82, 0.00, 1 },
        bodyText = { 0.95, 0.95, 0.90, 1 },
        buttonHighlight = { 0.95, 0.22, 0.10, 1 },
        buttonHighlightBlend = "BLEND",
        buttonHighlightAlpha = 0.35,
        buttonDisabledText = { 0.55, 0.55, 0.55, 1 },
    }
end

local function setFontColor(fontString, color, alphaOverride)
    if not fontString or not color or type(fontString.SetTextColor) ~= "function" then
        return
    end
    pcall(fontString.SetTextColor, fontString, color[1] or 1, color[2] or 1, color[3] or 1, alphaOverride or color[4] or 1)
end

local function setTexColor(texture, color, alphaOverride)
    if not texture or not color or type(texture.SetColorTexture) ~= "function" then
        return
    end
    pcall(texture.SetColorTexture, texture, color[1] or 1, color[2] or 1, color[3] or 1, alphaOverride or color[4] or 1)
end

local function getScreenMetrics()
    local parent = _G.UIParent
    local okW, width = pcall(function() return parent and parent.GetWidth and parent:GetWidth() end)
    local okH, height = pcall(function() return parent and parent.GetHeight and parent:GetHeight() end)
    local okS, scale = pcall(function() return parent and parent.GetEffectiveScale and parent:GetEffectiveScale() end)
    width = (okW and isSafePositiveNumber(width)) and width or 1920
    height = (okH and isSafePositiveNumber(height)) and height or 1080
    scale = (okS and isSafePositiveNumber(scale)) and scale or 1
    return width, height, scale
end

local function getCursorUIPos()
    local getCursor = api.GetCursorPosition or _G.GetCursorPosition
    if type(getCursor) ~= "function" then
        return 400, 400
    end
    local ok, cx, cy = pcall(getCursor)
    if not ok or type(cx) ~= "number" or type(cy) ~= "number" then
        return 400, 400
    end
    local _, _, scale = getScreenMetrics()
    return cx / scale, cy / scale
end

local function cancelPendingItemLoad()
    local cancelFn = ContextMenu.pendingItemCancel
    ContextMenu.pendingItemCancel = nil
    ContextMenu.pendingItemGeneration = nil
    if type(cancelFn) == "function" then
        pcall(cancelFn)
    end
end

local function hideTooltipSafe()
    if not inCombat() and _G.GameTooltip and type(_G.GameTooltip.Hide) == "function" then
        pcall(_G.GameTooltip.Hide, _G.GameTooltip)
    end
end

local function estimateEntryWidth(entry)
    local text = isSafeString(entry.text) and entry.text or ""
    local chars = #text
    -- 估算 CJK 與 ASCII 混合文字寬度（避免單靠 GetStringWidth 在離線 Mock 失效）
    local width = chars * 7.5 + 48
    if entry.kind == "checkbox" or entry.kind == "radio" or entry.kind == "submenu" then
        width = width + 22
    end
    return width
end

local function clearPanelRows(panel)
    if not panel or not panel.rows then
        return
    end
    for i = 1, #panel.rows do
        local row = panel.rows[i]
        row.eamEntry = nil
        row.eamIndex = nil
        if row.hl then row.hl:Hide() end
        row:Hide()
    end
end

local function hideSubMenu()
    ContextMenu.activeSubItems = nil
    ContextMenu.activeSubParentRow = nil
    ContextMenu.activeSubParentEntry = nil
    ContextMenu.subScrollOffset = 0
    if ContextMenu.subFrame then
        clearPanelRows(ContextMenu.subFrame)
        ContextMenu.subFrame:Hide()
    end
end

local renderPanel

local function onRowLeave(self)
    if self.hl then
        self.hl:Hide()
    end
    hideTooltipSafe()
end

local function onRowEnter(self)
    local entry = self.eamEntry
    local panel = self.eamPanel
    if not entry or not panel then
        return
    end
    if entry.kind == "separator" or entry.kind == "title" then
        return
    end
    if not entry.disabled and self.hl then
        self.hl:Show()
    end
    if entry.kind == "submenu" and not entry.disabled and panel == ContextMenu.rootFrame then
        if ContextMenu.activeSubParentRow ~= self or not (ContextMenu.subFrame and ContextMenu.subFrame:IsShown()) then
            local subItems = type(entry.items) == "function" and entry.items() or entry.items
            if type(subItems) == "table" and #subItems > 0 then
                ContextMenu.activeSubParentRow = self
                ContextMenu.activeSubParentEntry = entry
                ContextMenu.activeSubItems = subItems
                ContextMenu.subScrollOffset = 0
                renderPanel(ContextMenu.subFrame, subItems, true, self)
            end
        end
    elseif panel == ContextMenu.rootFrame and ContextMenu.subFrame and ContextMenu.subFrame:IsShown() then
        hideSubMenu()
    end
    if not inCombat() and isSafeString(entry.tooltip) and entry.tooltip ~= "" and _G.GameTooltip then
        pcall(function()
            _G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            _G.GameTooltip:SetText(entry.text or "", 1, 0.82, 0)
            _G.GameTooltip:AddLine(entry.tooltip, 0.9, 0.9, 0.9, true)
            _G.GameTooltip:Show()
        end)
    end
end

local function onRowClick(self, button)
    if button ~= "LeftButton" and button ~= nil then
        return
    end
    local entry = self.eamEntry
    if not entry or entry.disabled or entry.kind == "separator" or entry.kind == "title" then
        return
    end
    if entry.kind == "submenu" then
        if self.eamPanel == ContextMenu.rootFrame then
            local subItems = type(entry.items) == "function" and entry.items() or entry.items
            if type(subItems) == "table" and #subItems > 0 then
                ContextMenu.activeSubParentRow = self
                ContextMenu.activeSubParentEntry = entry
                ContextMenu.activeSubItems = subItems
                ContextMenu.subScrollOffset = 0
                renderPanel(ContextMenu.subFrame, subItems, true, self)
            end
        end
        return
    end

    if inCombat() then
        ContextMenu.close("combat")
        return
    end

    local fn = entry.func
    local keepOpen = entry.keepOpen == true
    local activeGen = ContextMenu.generation
    if type(fn) == "function" then
        pcall(fn, entry)
    end
    if ContextMenu.generation ~= activeGen or not ContextMenu.openState then
        return
    end
    if keepOpen then
        ContextMenu.refresh()
    else
        ContextMenu.close("itemSelected")
    end
end

local function onPanelMouseWheel(self, delta)
    local isSub = (self == ContextMenu.subFrame)
    local items = isSub and ContextMenu.activeSubItems or ContextMenu.activeRootItems
    if type(items) ~= "table" or #items <= MAX_VISIBLE_ROWS then
        return
    end
    local maxOffset = math.max(0, #items - MAX_VISIBLE_ROWS)
    local curOffset = isSub and ContextMenu.subScrollOffset or ContextMenu.rootScrollOffset
    local step = (delta and delta < 0) and 2 or -2
    local nextOffset = math.max(0, math.min(maxOffset, curOffset + step))
    if nextOffset == curOffset then
        return
    end
    if isSub then
        ContextMenu.subScrollOffset = nextOffset
        renderPanel(self, items, true, ContextMenu.activeSubParentRow)
    else
        ContextMenu.rootScrollOffset = nextOffset
        hideSubMenu()
        renderPanel(self, items, false, nil)
    end
end

local function onBackdropMouseUp()
    ContextMenu.close("outsideClick")
end

local function onRootKeyDown(self, key)
    if inCombat() then
        pcall(safeCall, self, "SetPropagateKeyboardInput", true)
        ContextMenu.close("combat")
        return
    end
    if key == "ESCAPE" then
        safeCall(self, "SetPropagateKeyboardInput", false)
        ContextMenu.close("escape")
    else
        safeCall(self, "SetPropagateKeyboardInput", true)
    end
end

local function getOrCreateRow(panel, index)
    panel.rows = panel.rows or {}
    local row = panel.rows[index]
    if row then
        return row
    end
    row = api.CreateFrame("Button", nil, panel)
    row.eamPanel = panel
    safeCall(row, "RegisterForClicks", "LeftButtonUp")
    safeCall(row, "SetFrameLevel", (panel.GetFrameLevel and panel:GetFrameLevel() or 200) + 1)

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:Hide()
    row.hl = hl

    local divider = row:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("LEFT", row, "LEFT", 6, 0)
    divider:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    divider:Hide()
    row.divider = divider

    local prefix = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    prefix:SetPoint("LEFT", row, "LEFT", 6, 0)
    safeCall(prefix, "SetWidth", 20)
    safeCall(prefix, "SetJustifyH", "CENTER")
    row.prefix = prefix

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", row, "LEFT", 26, 0)
    label:SetPoint("RIGHT", row, "RIGHT", -18, 0)
    safeCall(label, "SetJustifyH", "LEFT")
    safeCall(label, "SetWordWrap", false)
    row.label = label

    local arrow = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    safeCall(arrow, "SetJustifyH", "RIGHT")
    row.arrow = arrow

    row:SetScript("OnClick", onRowClick)
    row:SetScript("OnEnter", onRowEnter)
    row:SetScript("OnLeave", onRowLeave)

    panel.rows[index] = row
    return row
end

local function styleRow(row, entry, palette)
    local hlColor = palette.buttonHighlight or { 0.4, 0.6, 0.9, 1 }
    local hlAlpha = palette.buttonHighlightAlpha
    if type(hlAlpha) ~= "number" or hlAlpha > 0.45 then
        hlAlpha = 0.30
    end
    if row.hl then
        setTexColor(row.hl, hlColor, hlAlpha)
        safeCall(row.hl, "SetBlendMode", palette.buttonHighlightBlend or "BLEND")
    end
    if row.divider then
        setTexColor(row.divider, palette.menuBorder or palette.border or { 0.5, 0.5, 0.5, 0.6 }, 0.65)
    end

    local kind = entry.kind or "action"
    if kind == "separator" then
        row.prefix:SetText("")
        row.label:SetText("")
        row.arrow:SetText("")
        if row.divider then
            row.divider:ClearAllPoints()
            row.divider:SetPoint("LEFT", row, "LEFT", 6, 0)
            row.divider:SetPoint("RIGHT", row, "RIGHT", -6, 0)
            row.divider:Show()
        end
        safeCall(row, "EnableMouse", false)
        return SEP_HEIGHT
    end

    safeCall(row, "EnableMouse", true)
    if kind == "title" then
        row.prefix:SetText("")
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", row, "LEFT", 8, 1)
        row.label:SetPoint("RIGHT", row, "RIGHT", -8, 1)
        row.label:SetText(isSafeString(entry.text) and entry.text or "")
        setFontColor(row.label, palette.titleText or { 1, 0.82, 0, 1 })
        row.arrow:SetText("")
        if row.divider then
            row.divider:ClearAllPoints()
            row.divider:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 6, 1)
            row.divider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 1)
            row.divider:Show()
        end
        return TITLE_HEIGHT
    end

    if row.divider then
        row.divider:Hide()
    end
    row.label:ClearAllPoints()
    if kind == "checkbox" or kind == "radio" then
        local checked = false
        if type(entry.checked) == "function" then
            local ok, v = pcall(entry.checked)
            checked = ok and v == true
        else
            checked = entry.checked == true
        end
        if kind == "checkbox" then
            row.prefix:SetText(checked and "[v]" or "[ ]")
        else
            row.prefix:SetText(checked and "(*)" or "( )")
        end
        setFontColor(row.prefix, checked and (palette.titleText or palette.bodyText) or (palette.buttonDisabledText or palette.bodyText))
        row.label:SetPoint("LEFT", row, "LEFT", 28, 0)
    else
        row.prefix:SetText("")
        row.label:SetPoint("LEFT", row, "LEFT", 10, 0)
    end
    row.label:SetPoint("RIGHT", row, "RIGHT", (kind == "submenu") and -20 or -8, 0)
    row.label:SetText(isSafeString(entry.text) and entry.text or "")

    if entry.disabled then
        setFontColor(row.label, palette.buttonDisabledText or { 0.55, 0.55, 0.55, 1 })
    elseif entry.danger then
        if row.label.SetTextColor then
            pcall(row.label.SetTextColor, row.label, 1.0, 0.35, 0.35, 1.0)
        end
    else
        setFontColor(row.label, palette.bodyText or { 0.95, 0.95, 0.90, 1 })
    end

    if kind == "submenu" then
        row.arrow:SetText(">")
        setFontColor(row.arrow, entry.disabled and (palette.buttonDisabledText or { 0.55, 0.55, 0.55, 1 }) or (palette.titleText or palette.bodyText))
    else
        row.arrow:SetText("")
    end
    return ROW_HEIGHT
end

local function ensureFrames()
    if ContextMenu.rootFrame then
        return true
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then
        return false
    end

    local backdrop = api.CreateFrame("Frame", "EAM_ContextMenuBackdrop", parent)
    backdrop:SetAllPoints(parent)
    safeCall(backdrop, "SetFrameStrata", "FULLSCREEN_DIALOG")
    safeCall(backdrop, "SetFrameLevel", 190)
    safeCall(backdrop, "EnableMouse", true)
    backdrop:SetScript("OnMouseUp", onBackdropMouseUp)
    backdrop:Hide()
    ContextMenu.backdrop = backdrop

    local root = api.CreateFrame("Frame", "EAM_ContextMenuRoot", parent, "BackdropTemplate")
    safeCall(root, "SetFrameStrata", "FULLSCREEN_DIALOG")
    safeCall(root, "SetFrameLevel", 200)
    safeCall(root, "SetClampedToScreen", true)
    safeCall(root, "EnableMouse", true)
    safeCall(root, "EnableMouseWheel", true)
    safeCall(root, "EnableKeyboard", true)
    safeCall(root, "SetPropagateKeyboardInput", true)
    root:SetScript("OnMouseWheel", onPanelMouseWheel)
    root:SetScript("OnKeyDown", onRootKeyDown)
    root:Hide()
    if Theme and Theme.registerFrame then
        Theme.registerFrame(root, "menu")
    end
    ContextMenu.rootFrame = root

    local sub = api.CreateFrame("Frame", "EAM_ContextMenuSub", parent, "BackdropTemplate")
    safeCall(sub, "SetFrameStrata", "FULLSCREEN_DIALOG")
    safeCall(sub, "SetFrameLevel", 220)
    safeCall(sub, "SetClampedToScreen", true)
    safeCall(sub, "EnableMouse", true)
    safeCall(sub, "EnableMouseWheel", true)
    sub:SetScript("OnMouseWheel", onPanelMouseWheel)
    sub:Hide()
    if Theme and Theme.registerFrame then
        Theme.registerFrame(sub, "menu")
    end
    ContextMenu.subFrame = sub

    return true
end

renderPanel = function(panel, items, isSub, anchorRow)
    if not panel or type(items) ~= "table" then
        return
    end
    local palette = getPalette()
    panel:Hide()
    if Theme and Theme.applyFrame then
        pcall(Theme.applyFrame, panel, "menu")
    end

    local total = #items
    local offset = isSub and ContextMenu.subScrollOffset or ContextMenu.rootScrollOffset
    local maxOffset = math.max(0, total - MAX_VISIBLE_ROWS)
    if offset > maxOffset then
        offset = maxOffset
        if isSub then
            ContextMenu.subScrollOffset = offset
        else
            ContextMenu.rootScrollOffset = offset
        end
    end

    local startIdx = offset + 1
    local endIdx = math.min(total, offset + MAX_VISIBLE_ROWS)
    local maxWidth = MIN_MENU_WIDTH
    for i = startIdx, endIdx do
        local est = estimateEntryWidth(items[i])
        if est > maxWidth then
            maxWidth = est
        end
    end
    if maxWidth > MAX_MENU_WIDTH then
        maxWidth = MAX_MENU_WIDTH
    end

    local yOffset = -MENU_PADDING
    local visibleSlot = 0
    for i = startIdx, endIdx do
        visibleSlot = visibleSlot + 1
        local entry = items[i]
        local row = getOrCreateRow(panel, visibleSlot)
        local baseLevel = (panel.GetFrameLevel and panel:GetFrameLevel()) or (isSub and 220 or 200)
        safeCall(row, "SetFrameLevel", baseLevel + 1)
        row.eamEntry = entry
        row.eamIndex = i
        local h = styleRow(row, entry, palette)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", MENU_PADDING, yOffset)
        row:SetSize(maxWidth - MENU_PADDING * 2, h)
        row:Show()
        if entry.kind == "title" and entry.itemHydrationID and not isSub then
            ContextMenu.scheduleItemTitleHydration(
                entry.itemHydrationID,
                row,
                ContextMenu.generation,
                entry.itemHydrationFormat
            )
        end
        yOffset = yOffset - h
    end

    if panel.rows then
        for i = visibleSlot + 1, #panel.rows do
            local r = panel.rows[i]
            r.eamEntry = nil
            r.eamIndex = nil
            if r.hl then r.hl:Hide() end
            r:Hide()
        end
    end

    local menuHeight = math.max(24, (-yOffset) + MENU_PADDING)
    panel:SetSize(maxWidth, menuHeight)

    local screenW, screenH = getScreenMetrics()
    panel:ClearAllPoints()
    if isSub and anchorRow then
        local okR, anchorRight = pcall(function() return anchorRow.GetRight and anchorRow:GetRight() end)
        anchorRight = (okR and isSafePositiveNumber(anchorRight)) and anchorRight or 0
        if isSafePositiveNumber(anchorRight) and (anchorRight + maxWidth + 6 > screenW) then
            panel:SetPoint("TOPRIGHT", anchorRow, "TOPLEFT", -2, MENU_PADDING)
        else
            panel:SetPoint("TOPLEFT", anchorRow, "TOPRIGHT", 2, MENU_PADDING)
        end
    else
        local cursorX, cursorY = getCursorUIPos()
        local x = cursorX + 4
        local y = cursorY - 4
        if x + maxWidth > screenW - 8 then
            x = math.max(8, cursorX - maxWidth - 4)
        end
        if y - menuHeight < 8 then
            y = math.min(screenH - 8, cursorY + menuHeight + 4)
        end
        panel:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", x, y)
    end

    panel:Show()
end

function ContextMenu.applyTheme()
    if not ContextMenu.rootFrame then
        return false
    end
    if inCombat() then
        return false, "combatDeferred"
    end
    if Theme and Theme.applyFrame then
        pcall(Theme.applyFrame, ContextMenu.rootFrame, "menu")
        if ContextMenu.subFrame then
            pcall(Theme.applyFrame, ContextMenu.subFrame, "menu")
        end
    end
    if ContextMenu.openState and ContextMenu.activeRootItems then
        local subEntry = ContextMenu.activeSubParentEntry
        local subItems = ContextMenu.activeSubItems
        renderPanel(ContextMenu.rootFrame, ContextMenu.activeRootItems, false, nil)
        if subEntry and subItems and ContextMenu.subFrame and ContextMenu.activeSubParentRow then
            renderPanel(ContextMenu.subFrame, subItems, true, ContextMenu.activeSubParentRow)
        end
    end
    return true
end

function ContextMenu.scheduleItemTitleHydration(itemID, titleRow, generation, formatFn)
    -- 閘門 1: 戰鬥禁用
    if inCombat() then
        return false, "combatBlocked"
    end
    -- 閘門 2: 低 FPS (FPS < 30) 禁用非同步載入
    if not canDoHeavyWork() then
        return false, "lowFpsDeferred"
    end
    -- 閘門 3: 安全正整數且 C_Item.DoesItemExistByID 驗證存在
    if not isSafePositiveNumber(itemID) then
        return false, "invalidItemID"
    end
    local cItem = (_G.C_Item and type(_G.C_Item.DoesItemExistByID) == "function" and _G.C_Item)
        or (api.C_Item and type(api.C_Item.DoesItemExistByID) == "function" and api.C_Item)
        or api.C_Item
        or _G.C_Item
    if not cItem or type(cItem.DoesItemExistByID) ~= "function" then
        return false, "doesItemExistUnavailable"
    end
    local existsOK, exists = pcall(cItem.DoesItemExistByID, itemID)
    if not existsOK or exists ~= true then
        return false, "itemDoesNotExist"
    end
    -- 閘門 4: Item.CreateFromItemID 存在
    local itemAPI = _G.Item
    if not itemAPI or type(itemAPI.CreateFromItemID) ~= "function" then
        return false, "itemMixinUnavailable"
    end
    -- 閘門 5: pcall 建立並檢查 not IsItemEmpty()，改用 ContinueWithCancelOnItemLoad 避免池幀污染
    local createOK, itemObj = pcall(itemAPI.CreateFromItemID, itemAPI, itemID)
    if not createOK or not itemObj then
        return false, "createFailed"
    end
    if type(itemObj.IsItemEmpty) == "function" then
        local emptyOK, isEmpty = pcall(itemObj.IsItemEmpty, itemObj)
        if not emptyOK or isEmpty == true then
            return false, "itemEmpty"
        end
    end

    cancelPendingItemLoad()
    local targetGen = generation or ContextMenu.generation

    local function onLoaded()
        if not ContextMenu.openState or ContextMenu.generation ~= targetGen then
            return
        end
        if inCombat() then
            return
        end
        ContextMenu.pendingItemCancel = nil
        ContextMenu.pendingItemGeneration = nil
        local name = cItem.GetItemNameByID and cItem.GetItemNameByID(itemID) or nil
        if not isSafeString(name) or name == "" then
            return
        end
        if titleRow and titleRow.label then
            local formatted = type(formatFn) == "function" and formatFn(name) or (name .. " [" .. tostring(itemID) .. "]")
            titleRow.label:SetText(formatted)
        end
    end

    if type(itemObj.ContinueWithCancelOnItemLoad) == "function" then
        local loadOK, cancelFn = pcall(itemObj.ContinueWithCancelOnItemLoad, itemObj, onLoaded)
        if loadOK and type(cancelFn) == "function" then
            ContextMenu.pendingItemCancel = cancelFn
            ContextMenu.pendingItemGeneration = targetGen
            return true, "scheduledCancelable"
        elseif loadOK then
            return true, "scheduledImmediate"
        end
        return false, "loadFailed"
    elseif type(itemObj.ContinueOnItemLoad) == "function" then
        local loadOK = pcall(itemObj.ContinueOnItemLoad, itemObj, onLoaded)
        return loadOK == true, loadOK and "scheduledFallback" or "loadFailed"
    end
    return false, "loadApiUnavailable"
end

function ContextMenu.close(reason)
    ContextMenu.generation = ContextMenu.generation + 1
    cancelPendingItemLoad()
    hideTooltipSafe()
    hideSubMenu()
    if ContextMenu.rootFrame then
        clearPanelRows(ContextMenu.rootFrame)
        ContextMenu.rootFrame:Hide()
    end
    if ContextMenu.backdrop then
        ContextMenu.backdrop:Hide()
    end
    ContextMenu.openState = false
    ContextMenu.activeOwner = nil
    ContextMenu.activeBuilder = nil
    ContextMenu.activeOpts = nil
    ContextMenu.activeRootItems = nil
    ContextMenu.rootScrollOffset = 0
    return true, reason or "closed"
end

function ContextMenu.isOpen()
    return ContextMenu.openState == true
end

function ContextMenu.refresh()
    if not ContextMenu.openState or inCombat() then
        if inCombat() and ContextMenu.openState then
            ContextMenu.close("combat")
        end
        return false, "notOpenOrCombat"
    end
    if type(ContextMenu.activeBuilder) ~= "function" then
        return false, "noBuilder"
    end
    local items = ContextMenu.activeBuilder()
    if type(items) ~= "table" or #items == 0 then
        ContextMenu.close("empty")
        return false, "empty"
    end
    ContextMenu.activeRootItems = items
    renderPanel(ContextMenu.rootFrame, items, false, nil)

    if ContextMenu.activeSubParentEntry and ContextMenu.subFrame and ContextMenu.subFrame:IsShown() then
        local targetText = ContextMenu.activeSubParentEntry.text
        local matchedRow = nil
        local matchedEntry = nil
        for i = 1, #(ContextMenu.rootFrame.rows or {}) do
            local r = ContextMenu.rootFrame.rows[i]
            if r and r:IsShown() and r.eamEntry and r.eamEntry.kind == "submenu" and r.eamEntry.text == targetText then
                matchedRow = r
                matchedEntry = r.eamEntry
                break
            end
        end
        if matchedRow and matchedEntry then
            local subItems = type(matchedEntry.items) == "function" and matchedEntry.items() or matchedEntry.items
            if type(subItems) == "table" and #subItems > 0 then
                ContextMenu.activeSubParentRow = matchedRow
                ContextMenu.activeSubParentEntry = matchedEntry
                ContextMenu.activeSubItems = subItems
                renderPanel(ContextMenu.subFrame, subItems, true, matchedRow)
            else
                hideSubMenu()
            end
        else
            hideSubMenu()
        end
    end
    return true, "refreshed"
end

function ContextMenu.open(owner, builderOrItems, opts)
    if inCombat() then
        return false, "combatBlocked"
    end
    if opts and opts.requireUnsuppressed then
        local renderer = EAM.UI and EAM.UI.Renderer
        if renderer and renderer.isAlertsSuppressed == true then
            return false, "alertsSuppressed"
        end
        if owner then
            if type(owner.IsShown) == "function" and not owner:IsShown() then
                return false, "ownerHidden"
            end
            if type(owner.GetAlpha) == "function" then
                local ok, a = pcall(owner.GetAlpha, owner)
                if ok and type(a) == "number" and a <= 0 then
                    return false, "ownerTransparent"
                end
            end
        end
    end
    if not ensureFrames() then
        return false, "frameUnavailable"
    end

    ContextMenu.close("reopen")

    local builder = nil
    local items = nil
    if type(builderOrItems) == "function" then
        builder = builderOrItems
        items = builder()
    elseif type(builderOrItems) == "table" then
        items = builderOrItems
    end
    if type(items) ~= "table" or #items == 0 then
        return false, "empty"
    end

    ContextMenu.openState = true
    ContextMenu.activeOwner = owner
    ContextMenu.activeBuilder = builder
    ContextMenu.activeOpts = opts
    ContextMenu.activeRootItems = items
    ContextMenu.rootScrollOffset = 0
    ContextMenu.subScrollOffset = 0

    if ContextMenu.backdrop then
        safeCall(ContextMenu.backdrop, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(ContextMenu.backdrop, "SetFrameLevel", 190)
    end
    if ContextMenu.rootFrame then
        safeCall(ContextMenu.rootFrame, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(ContextMenu.rootFrame, "SetFrameLevel", 200)
    end
    if ContextMenu.subFrame then
        safeCall(ContextMenu.subFrame, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(ContextMenu.subFrame, "SetFrameLevel", 220)
    end

    if ContextMenu.backdrop then
        ContextMenu.backdrop:Show()
    end
    renderPanel(ContextMenu.rootFrame, items, false, nil)
    return true, "opened"
end

local function isShiftPressed()
    local fn = api.IsShiftKeyDown or _G.IsShiftKeyDown
    return type(fn) == "function" and fn() == true
end

local function staticBoundOnClick(self, button, down)
    local cfg = self.eamBindOpts
    if not cfg then
        return
    end
    if button == "RightButton" then
        if cfg.requireShift and not isShiftPressed() then
            if type(cfg.onPlainRightClick) == "function" then
                cfg.onPlainRightClick(self, button, down)
            end
            return
        end
        if inCombat() then
            return
        end
        if type(cfg.onRightClick) == "function" then
            cfg.onRightClick(self, self.eamMenuContext)
        end
        return
    end
    if type(cfg.onLeftClick) == "function" then
        cfg.onLeftClick(self, button, down)
    end
end

local function staticBoundOnMouseUp(self, button)
    local cfg = self.eamBindOpts
    if not cfg then
        return
    end
    if button == "RightButton" then
        if cfg.requireShift and not isShiftPressed() then
            if type(cfg.onPlainRightClick) == "function" then
                cfg.onPlainRightClick(self, button)
            end
            return
        end
        if inCombat() then
            return
        end
        if type(cfg.onRightClick) == "function" then
            cfg.onRightClick(self, self.eamMenuContext)
        end
        return
    end
    if type(cfg.onOtherMouseUp) == "function" then
        cfg.onOtherMouseUp(self, button)
    end
end

function ContextMenu.bindRightClick(frame, opts)
    if not frame or type(opts) ~= "table" then
        return false
    end
    frame.eamBindOpts = opts
    local isButton = (opts.isButton == true)
        or (type(frame.GetObjectType) == "function" and frame:GetObjectType() == "Button")
    if isButton then
        safeCall(frame, "RegisterForClicks", "LeftButtonUp", "RightButtonUp")
        frame:SetScript("OnClick", staticBoundOnClick)
    else
        frame:SetScript("OnMouseUp", staticBoundOnMouseUp)
    end
    return true
end

function ContextMenu.getStatus()
    return {
        initialized = ContextMenu.initialized,
        open = ContextMenu.openState,
        generation = ContextMenu.generation,
        hasRootFrame = ContextMenu.rootFrame ~= nil,
        hasSubFrame = ContextMenu.subFrame ~= nil,
        hasPendingItemLoad = ContextMenu.pendingItemCancel ~= nil,
        theme = Theme and Theme.getSelection and Theme.getSelection() or "eam",
    }
end

local function onCombatStart()
    if ContextMenu.openState then
        ContextMenu.close("combatEntered")
    end
end

function ContextMenu.initialize()
    if ContextMenu.initialized then
        return true, "unchanged"
    end
    ContextMenu.initialized = true
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and type(router.register) == "function" then
        router.register("PLAYER_REGEN_DISABLED", onCombatStart)
    end
    return true, "initialized"
end

ContextMenu.initialize()
