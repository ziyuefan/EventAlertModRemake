--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail / Forever Dual-Flavor
Module: UI/ShowcaseStudio
檔案: UI\ShowcaseStudio.lua

理念:
- 提供一鍵全螢幕「展示截圖攝影棚 (Showcase Studio)」，將所有大小設定視窗、輔助工具與實戰 HUD 分場零重疊平鋪展示。
- 每個視窗外圍自動繪製外擴 8px 純洋紅 (#FF00FF) AI 裁切定位框與四角青色 (#00FFFF) 角標，標籤永遠置於框外上方，方便零溢色精準裁切。
- 支援深色攝影棚背板／半透明／純透明三段切換、框線三段切換、單頁截圖、一鍵全套連拍 (原生 Screenshot API)，以及手動 Ctrl+C 複製 JSON 座標清單。

邊界:
- 戰鬥中完全 fail-closed（InCombatLockdown 時拒絕開啟／切換／截圖，若進入戰鬥自動收合並完整還原所有框架）。
- 不修改任何 SavedVariables 監控規則；退出時 100% 還原所有被移動／縮放／開啟視窗與 HUD 錨點狀態。
- 不使用 OnUpdate、不使用已廢棄 API、採手動 Ctrl+C 複製。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local api = EAM.API or {}
local Theme = EAM.Theme
local Scheduler = EAM.Modules and EAM.Modules.Scheduler

local Studio = {
    active = false,
    initialized = false,
    suppressEscClose = false,
    sessionGen = 0,
    currentScene = "core",
    currentSettingsTab = 1,
    currentProfileTab = 1,
    guideMode = "BOX",       -- "BOX" | "CORNERS" | "OFF"
    backdropMode = "DARK",   -- "DARK" | "DIM" | "NONE"
    backdropFrame = nil,
    toolbarFrame = nil,
    manifestFrame = nil,
    manifestEdit = nil,
    guidePool = {},
    savedFrames = {},
    savedOrder = {},
    hudSnapshots = {},
    hudOrder = {},
    initialMainShown = false,
    lastManifest = {},
    lastLayoutMeta = nil,
    sceneButtons = {},
    tabButtons = {},
    captureRunning = false,
    captureQueue = {},
    captureIndex = 0,
    capturePhase = nil,
    captureCount = 0,
    singleCapturePending = false,
}
EAM.UI.ShowcaseStudio = Studio

local GUIDE_PAD = 8
local TAG_HEIGHT = 22
local TOP_MARGIN = 68
local BOTTOM_MARGIN = 22
local SIDE_MARGIN = 24
local GAP_X = 34
local GAP_Y = 48
local MIN_SCALE = 0.25
local MAX_GUIDES = 24
local WHITE_TEX = "Interface\\Buttons\\WHITE8X8"

local SCENE_ORDER = { "all", "core", "settings", "modules_a", "modules_b", "tools", "hud", "debug", "profile" }

local SCENE_META = {
    all = { code = "S0", key = "EAM_SHOWCASE_SCENE_ALL", fallback = "全景(0)" },
    core = { code = "S1", key = "EAM_SHOWCASE_SCENE_CORE", fallback = "S1核心" },
    settings = { code = "S2", key = "EAM_SHOWCASE_SCENE_SETTINGS", fallback = "S2設定" },
    modules_a = { code = "S3", key = "EAM_SHOWCASE_SCENE_MOD_A", fallback = "S3模組A" },
    modules_b = { code = "S4", key = "EAM_SHOWCASE_SCENE_MOD_B", fallback = "S4模組B" },
    tools = { code = "S5", key = "EAM_SHOWCASE_SCENE_TOOLS", fallback = "S5工具" },
    hud = { code = "S6", key = "EAM_SHOWCASE_SCENE_HUD", fallback = "S6全HUD" },
    debug = { code = "S7", key = "EAM_SHOWCASE_SCENE_DEBUG", fallback = "S7除錯" },
    profile = { code = "S8", key = "EAM_SHOWCASE_SCENE_PROFILE", fallback = "S8分享" },
}

local SCENE_ALIASES = {
    ["0"] = "all", all = "all", overview = "all",
    ["1"] = "core", core = "core", s1 = "core",
    ["2"] = "settings", settings = "settings", s2 = "settings",
    ["3"] = "modules_a", modules_a = "modules_a", moda = "modules_a", s3 = "modules_a",
    ["4"] = "modules_b", modules_b = "modules_b", modb = "modules_b", s4 = "modules_b",
    ["5"] = "tools", tools = "tools", s5 = "tools",
    ["6"] = "hud", hud = "hud", s6 = "hud",
    ["7"] = "debug", debug = "debug", s7 = "debug",
    ["8"] = "profile", profile = "profile", s8 = "profile",
}

local function localized(key, fallback)
    return (EAM.L and EAM.L[key]) or fallback
end

local function printMsg(text)
    print("|cff00ff96EAM|r " .. tostring(text))
end

local function inCombat()
    if api.InCombatLockdown and api.InCombatLockdown() then
        return true
    end
    if _G.InCombatLockdown and _G.InCombatLockdown() then
        return true
    end
    return false
end

local function safeCall(obj, methodName, ...)
    if not obj then return false, nil end
    local okGet, fn = pcall(function() return obj[methodName] end)
    if not okGet or type(fn) ~= "function" then
        return false, nil
    end
    return pcall(fn, obj, ...)
end

local function safeGet(obj, methodName, fallback)
    local ok, val = safeCall(obj, methodName)
    if ok and val ~= nil then
        return val
    end
    return fallback
end

local function getFrameByName(name, directRef)
    if directRef then return directRef end
    if not name or name == "" then return nil end
    return _G[name]
end

local function getScreenSize()
    local parent = _G.UIParent
    local w = safeGet(parent, "GetWidth", nil)
    local h = safeGet(parent, "GetHeight", nil)
    if type(w) ~= "number" or w <= 0 then w = 1920 end
    if type(h) ~= "number" or h <= 0 then h = 1080 end
    return w, h
end

local function jsonEscape(str)
    str = tostring(str or "")
    str = string.gsub(str, "\\", "\\\\")
    str = string.gsub(str, "\"", "\\\"")
    str = string.gsub(str, "\n", "\\n")
    str = string.gsub(str, "\r", "\\r")
    str = string.gsub(str, "\t", "\\t")
    return str
end

local function round1(v)
    return math.floor((tonumber(v) or 0) * 10 + 0.5) / 10
end

local function round4(v)
    return math.floor((tonumber(v) or 0) * 10000 + 0.5) / 10000
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- ============================================================================
-- Deterministic zero-overlap row-grid layout engine (pure math, unit-testable)
-- ============================================================================
function Studio.computeLayout(rows, screenW, screenH)
    local sw = (type(screenW) == "number" and screenW > 0) and screenW or 1920
    local sh = (type(screenH) == "number" and screenH > 0) and screenH or 1080
    local usableW = math.max(100, sw - SIDE_MARGIN * 2)
    local usableH = math.max(100, sh - TOP_MARGIN - BOTTOM_MARGIN)

    local rowCount = 0
    local activeRows = {}
    for r = 1, #(rows or {}) do
        local row = rows[r]
        if type(row) == "table" and #row > 0 then
            rowCount = rowCount + 1
            activeRows[rowCount] = row
        end
    end
    if rowCount == 0 then
        return { scale = 1.0, screenW = sw, screenH = sh, items = {} }
    end

    local padTotalPerItemW = GUIDE_PAD * 2
    local padTotalPerItemH = GUIDE_PAD * 2 + TAG_HEIGHT

    local maxScale = 1.0
    local rowRawHeights = {}
    local totalGapH = math.max(0, rowCount - 1) * GAP_Y
    local totalFixedH = rowCount * padTotalPerItemH + totalGapH

    for r = 1, rowCount do
        local row = activeRows[r]
        local sumW = 0
        local maxH = 0
        for c = 1, #row do
            local it = row[c]
            local w = (type(it.w) == "number" and it.w > 0) and it.w or 160
            local h = (type(it.h) == "number" and it.h > 0) and it.h or 120
            sumW = sumW + w
            if h > maxH then maxH = h end
        end
        local fixedW = #row * padTotalPerItemW + math.max(0, #row - 1) * GAP_X
        if sumW > 0 then
            local rowAvailW = math.max(10, usableW - fixedW)
            local sRow = rowAvailW / sumW
            if sRow < maxScale then maxScale = sRow end
        end
        rowRawHeights[r] = maxH
    end

    local sumRawH = 0
    for r = 1, rowCount do
        sumRawH = sumRawH + rowRawHeights[r]
    end
    if sumRawH > 0 then
        local colAvailH = math.max(10, usableH - totalFixedH)
        local sCol = colAvailH / sumRawH
        if sCol < maxScale then maxScale = sCol end
    end

    local scale = clamp(maxScale, MIN_SCALE, 1.0)

    local totalBlockH = 0
    local rowHeights = {}
    for r = 1, rowCount do
        local rh = rowRawHeights[r] * scale + padTotalPerItemH
        rowHeights[r] = rh
        totalBlockH = totalBlockH + rh
    end
    totalBlockH = totalBlockH + totalGapH

    local cursorY = TOP_MARGIN + math.max(0, (usableH - totalBlockH) * 0.5)
    local items = {}
    local idx = 0

    for r = 1, rowCount do
        local row = activeRows[r]
        local rowW = 0
        for c = 1, #row do
            local it = row[c]
            local nw = (type(it.w) == "number" and it.w > 0) and it.w or 160
            rowW = rowW + nw * scale + padTotalPerItemW
        end
        rowW = rowW + math.max(0, #row - 1) * GAP_X

        local cursorX = SIDE_MARGIN + math.max(0, (usableW - rowW) * 0.5)
        local rh = rowHeights[r]
        for c = 1, #row do
            idx = idx + 1
            local it = row[c]
            local nw = (type(it.w) == "number" and it.w > 0) and it.w or 160
            local nh = (type(it.h) == "number" and it.h > 0) and it.h or 120
            local swBox = nw * scale
            local shBox = nh * scale
            local boxLeft = cursorX + GUIDE_PAD
            local boxTop = cursorY + TAG_HEIGHT + GUIDE_PAD + math.max(0, (rowRawHeights[r] * scale - shBox) * 0.5)
            local boxRight = boxLeft + swBox
            local boxBottom = boxTop + shBox
            local padLeft = boxLeft - GUIDE_PAD
            local padTop = boxTop - GUIDE_PAD
            local padRight = boxRight + GUIDE_PAD
            local padBottom = boxBottom + GUIDE_PAD

            items[idx] = {
                index = idx,
                id = it.id or ("ITEM_" .. tostring(idx)),
                label = it.label or it.id or ("Item " .. tostring(idx)),
                frame = it.frame,
                nativeW = round1(nw),
                nativeH = round1(nh),
                scale = round4(scale),
                left = round1(boxLeft),
                top = round1(boxTop),
                right = round1(boxRight),
                bottom = round1(boxBottom),
                padLeft = round1(padLeft),
                padTop = round1(padTop),
                padRight = round1(padRight),
                padBottom = round1(padBottom),
                normLeft = round4(padLeft / sw),
                normTop = round4(padTop / sh),
                normRight = round4(padRight / sw),
                normBottom = round4(padBottom / sh),
            }
            cursorX = cursorX + swBox + padTotalPerItemW + GAP_X
        end
        cursorY = cursorY + rh + GAP_Y
    end

    return {
        scale = round4(scale),
        screenW = sw,
        screenH = sh,
        guidePad = GUIDE_PAD,
        tagHeight = TAG_HEIGHT,
        items = items,
    }
end

-- ============================================================================
-- Lossless Frame Snapshot & Restore
-- ============================================================================
local function isContextMenuFrame(frame)
    if not frame then return false end
    local name = safeGet(frame, "GetName", nil)
    return name == "EAM_ContextMenuRoot"
        or name == "EAM_ContextMenuBackdrop"
        or name == "EAM_ContextMenuSub"
end

local function snapshotFrame(frame, existedBeforeStudio)
    if not frame or isContextMenuFrame(frame) or Studio.savedFrames[frame] then
        return
    end
    local numPts = safeGet(frame, "GetNumPoints", 0) or 0
    local pts = {}
    for i = 1, numPts do
        local ok, p, rel, rp, x, y = safeCall(frame, "GetPoint", i)
        if ok and p then
            pts[#pts + 1] = { p = p, rel = rel, rp = rp, x = x or 0, y = y or 0 }
        end
    end
    local existed = (existedBeforeStudio ~= false)
    Studio.savedFrames[frame] = {
        frame = frame,
        parent = safeGet(frame, "GetParent", _G.UIParent),
        scale = safeGet(frame, "GetScale", 1) or 1,
        strata = safeGet(frame, "GetFrameStrata", nil),
        level = safeGet(frame, "GetFrameLevel", nil),
        clamped = safeGet(frame, "IsClampedToScreen", nil),
        existedBeforeStudio = existed,
        shown = existed and (safeGet(frame, "IsShown", false) == true) or false,
        alpha = safeGet(frame, "GetAlpha", 1) or 1,
        points = pts,
    }
    Studio.savedOrder[#Studio.savedOrder + 1] = frame
end

local function snapshotHudFrame(frame)
    if not frame or Studio.hudSnapshots[frame] then
        return
    end
    local numPts = safeGet(frame, "GetNumPoints", 0) or 0
    local pts = {}
    for i = 1, numPts do
        local ok, p, rel, rp, x, y = safeCall(frame, "GetPoint", i)
        if ok and p then
            pts[#pts + 1] = { p = p, rel = rel, rp = rp, x = x or 0, y = y or 0 }
        end
    end
    Studio.hudSnapshots[frame] = {
        frame = frame,
        scale = safeGet(frame, "GetScale", 1) or 1,
        clamped = safeGet(frame, "IsClampedToScreen", nil),
        points = pts,
    }
    Studio.hudOrder[#Studio.hudOrder + 1] = frame
end

local function restoreSingleUIFrame(frame, snap)
    if not frame or not snap then return end
    if snap.parent then
        safeCall(frame, "SetParent", snap.parent)
    end
    safeCall(frame, "SetScale", snap.scale or 1)
    if snap.strata then
        safeCall(frame, "SetFrameStrata", snap.strata)
    end
    if snap.level ~= nil then
        safeCall(frame, "SetFrameLevel", snap.level)
    end
    if snap.clamped ~= nil then
        safeCall(frame, "SetClampedToScreen", snap.clamped)
    end
    safeCall(frame, "SetAlpha", snap.alpha or 1)
    safeCall(frame, "ClearAllPoints")
    for pIdx = 1, #(snap.points or {}) do
        local pt = snap.points[pIdx]
        safeCall(frame, "SetPoint", pt.p, pt.rel or _G.UIParent, pt.rp or pt.p, pt.x or 0, pt.y or 0)
    end
    if snap.existedBeforeStudio and snap.shown and not isContextMenuFrame(frame) then
        safeCall(frame, "Show")
    else
        safeCall(frame, "Hide")
    end
end

local function restoreAllFrames()
    -- Pass 1: restore top-level / UIParent-owned frames first (e.g. EAM_MainOptionsFrame)
    for i = 1, #Studio.savedOrder do
        local frame = Studio.savedOrder[i]
        local snap = Studio.savedFrames[frame]
        if frame and snap and (snap.parent == nil or snap.parent == _G.UIParent) then
            restoreSingleUIFrame(frame, snap)
        end
    end
    -- Pass 2: restore child frames after their parents are back in original strata/level
    for i = 1, #Studio.savedOrder do
        local frame = Studio.savedOrder[i]
        local snap = Studio.savedFrames[frame]
        if frame and snap and snap.parent ~= nil and snap.parent ~= _G.UIParent then
            restoreSingleUIFrame(frame, snap)
        end
    end
    -- Pass 3: restore ONLY scale/clamped/points for HUD frames (services own strata/mouse/visibility)
    for i = 1, #Studio.hudOrder do
        local frame = Studio.hudOrder[i]
        local snap = Studio.hudSnapshots[frame]
        if frame and snap then
            safeCall(frame, "SetScale", snap.scale or 1)
            if snap.clamped ~= nil then
                safeCall(frame, "SetClampedToScreen", snap.clamped)
            end
            safeCall(frame, "ClearAllPoints")
            for pIdx = 1, #(snap.points or {}) do
                local pt = snap.points[pIdx]
                safeCall(frame, "SetPoint", pt.p, pt.rel or _G.UIParent, pt.rp or pt.p, pt.x or 0, pt.y or 0)
            end
        end
    end
    Studio.savedFrames = {}
    Studio.savedOrder = {}
    Studio.hudSnapshots = {}
    Studio.hudOrder = {}
end

local function disableAllHudModes()
    local r = EAM.UI and EAM.UI.Renderer
    local p = EAM.UI and EAM.UI.PowerRenderer
    local ps = EAM.Services and EAM.Services.PlayerStatService
    local we = EAM.Services and EAM.Services.WeaponEnchantService
    local ts = EAM.Services and EAM.Services.TotemService
    local sf = EAM.Services and EAM.Services.SynergyFocusService
    local ea = EAM.Services and EAM.Services.ExecuteAlertService
    local gc = EAM.Services and EAM.Services.GroupCapAuraService
    local stance = EAM.Services and EAM.Services.StanceService
    if r and r.setActiveAnchors then pcall(r.setActiveAnchors, nil) end
    if p and p.setActiveAnchors then pcall(p.setActiveAnchors, false) end
    if ps and ps.setActiveAnchors then pcall(ps.setActiveAnchors, false, "all") end
    if we and we.setActiveAnchors then pcall(we.setActiveAnchors, false) end
    if ts then
        if ts.setActiveAnchors then pcall(ts.setActiveAnchors, false) end
        ts.previewMode = false
        ts.previewExpireAt = 0
        if type(ts.previewStates) == "table" then
            for k in pairs(ts.previewStates) do ts.previewStates[k] = nil end
        end
        if ts.updateHUD then pcall(ts.updateHUD) end
    end
    if sf then
        if sf.setActiveAnchors then pcall(sf.setActiveAnchors, false) end
        sf.previewUntil = 0
        if sf.updateHUD then pcall(sf.updateHUD, "showcaseEnd") end
    end
    if ea then
        if ea.setActiveAnchors then pcall(ea.setActiveAnchors, false) end
        ea.previewUntil = 0
        if ea.evaluateTargetHealth then pcall(ea.evaluateTargetHealth) end
    end
    if gc then
        if gc.setActiveAnchors then pcall(gc.setActiveAnchors, false) end
        gc.previewUntil = 0
        if gc.updateHUD then pcall(gc.updateHUD, "showcaseEnd") end
    end
    local sfFrame = getFrameByName("EAM_StanceAuraFrame", stance and stance.parentFrame)
    if sfFrame then
        safeCall(sfFrame, "SetFrameStrata", "MEDIUM")
        safeCall(sfFrame, "EnableMouse", false)
        safeCall(sfFrame, "SetScale", 1)
    end
    if stance and stance.scanStance then pcall(stance.scanStance, "showcaseEnd") end

    -- Defense-in-depth: explicitly hide any lingering mover overlays
    local moverOwners = { "EAM_AlertFrame_playerStat", "EAM_AlertFrame_weaponEnchant", "EAM_TotemFrame", "EAM_AlertFrame_classPower" }
    for i = 1, #moverOwners do
        local mf = getFrameByName(moverOwners[i])
        if mf then
            local mh = rawget(mf, "moverHUD")
            if mh then safeCall(mh, "Hide") end
            local mfr = rawget(mf, "moverFrame")
            if mfr then safeCall(mfr, "Hide") end
        end
    end
end

local function hideAllGuides()
    for i = 1, #Studio.guidePool do
        local g = Studio.guidePool[i]
        if g then safeCall(g, "Hide") end
    end
end

local function applyBackdropVisual()
    local bf = Studio.backdropFrame
    if not bf then return end
    if Studio.backdropMode == "DARK" then
        safeCall(bf.bg, "SetColorTexture", 0.039, 0.051, 0.071, 0.94)
        safeCall(bf, "Show")
    elseif Studio.backdropMode == "DIM" then
        safeCall(bf.bg, "SetColorTexture", 0.039, 0.051, 0.071, 0.55)
        safeCall(bf, "Show")
    else
        safeCall(bf.bg, "SetColorTexture", 0.0, 0.0, 0.0, 0.0)
        safeCall(bf, "Show")
    end
end

local function refreshToolbarState()
    for key, btn in pairs(Studio.sceneButtons) do
        if btn and Theme and Theme.applyAccentToButton then
            Theme.applyAccentToButton(btn, key == Studio.currentScene)
        end
    end
    for idx, btn in pairs(Studio.tabButtons) do
        if btn then
            if Studio.currentScene == "settings" then
                safeCall(btn, "Show")
                if Theme and Theme.applyAccentToButton then
                    Theme.applyAccentToButton(btn, idx == Studio.currentSettingsTab)
                end
            else
                safeCall(btn, "Hide")
            end
        end
    end
    if Studio.backdropBtn then
        local bLabel
        if Studio.backdropMode == "DARK" then
            bLabel = localized("EAM_SHOWCASE_BG_DARK", "背板:深色")
        elseif Studio.backdropMode == "DIM" then
            bLabel = localized("EAM_SHOWCASE_BG_DIM", "背板:半透")
        else
            bLabel = localized("EAM_SHOWCASE_BG_NONE", "背板:實景")
        end
        safeCall(Studio.backdropBtn, "SetText", bLabel)
    end
    if Studio.guideBtn then
        local gLabel
        if Studio.guideMode == "BOX" then
            gLabel = localized("EAM_SHOWCASE_GUIDE_BOX", "框線:洋紅框")
        elseif Studio.guideMode == "CORNERS" then
            gLabel = localized("EAM_SHOWCASE_GUIDE_CORNERS", "框線:角標")
        else
            gLabel = localized("EAM_SHOWCASE_GUIDE_OFF", "框線:關")
        end
        safeCall(Studio.guideBtn, "SetText", gLabel)
    end
end

-- ============================================================================
-- Neon Magenta / Cyan Crop Guide Pool
-- ============================================================================
local function createTex(parent, layer, r, g, b, a)
    local ok, t = safeCall(parent, "CreateTexture", nil, layer or "OVERLAY")
    if not ok or not t then return nil end
    safeCall(t, "SetTexture", WHITE_TEX)
    safeCall(t, "SetColorTexture", r, g, b, a)
    return t
end

local function ensureGuideFrame(idx)
    if Studio.guidePool[idx] then
        return Studio.guidePool[idx]
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then
        return nil
    end
    local g = api.CreateFrame("Frame", "EAM_ShowcaseGuide_" .. tostring(idx), parent)
    safeCall(g, "SetFrameStrata", "TOOLTIP")
    safeCall(g, "SetFrameLevel", 10)
    safeCall(g, "EnableMouse", false)

    local t = 2
    g.edgeTop = createTex(g, "OVERLAY", 1, 0, 1, 1)
    if g.edgeTop then g.edgeTop:SetPoint("TOPLEFT", g, "TOPLEFT", 0, 0); g.edgeTop:SetPoint("TOPRIGHT", g, "TOPRIGHT", 0, 0); g.edgeTop:SetHeight(t) end
    g.edgeBot = createTex(g, "OVERLAY", 1, 0, 1, 1)
    if g.edgeBot then g.edgeBot:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, 0); g.edgeBot:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, 0); g.edgeBot:SetHeight(t) end
    g.edgeLeft = createTex(g, "OVERLAY", 1, 0, 1, 1)
    if g.edgeLeft then g.edgeLeft:SetPoint("TOPLEFT", g, "TOPLEFT", 0, 0); g.edgeLeft:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, 0); g.edgeLeft:SetWidth(t) end
    g.edgeRight = createTex(g, "OVERLAY", 1, 0, 1, 1)
    if g.edgeRight then g.edgeRight:SetPoint("TOPRIGHT", g, "TOPRIGHT", 0, 0); g.edgeRight:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, 0); g.edgeRight:SetWidth(t) end

    -- 8 outer Neon Cyan corner L-ticks (2px outside the magenta corners)
    local tickLen, tickW = 12, 2
    g.ticks = {}
    local function addTick(p1, rel, rp, x, y, w, h)
        local tk = createTex(g, "OVERLAY", 0, 1, 1, 1)
        if tk then
            tk:SetPoint(p1, rel, rp, x, y)
            tk:SetSize(w, h)
            g.ticks[#g.ticks + 1] = tk
        end
    end
    addTick("BOTTOMLEFT", g, "TOPLEFT", -2, 2, tickLen, tickW)
    addTick("TOPRIGHT", g, "TOPLEFT", -2, 2, tickW, tickLen)
    addTick("BOTTOMRIGHT", g, "TOPRIGHT", 2, 2, tickLen, tickW)
    addTick("TOPLEFT", g, "TOPRIGHT", 2, 2, tickW, tickLen)
    addTick("TOPLEFT", g, "BOTTOMLEFT", -2, -2, tickLen, tickW)
    addTick("BOTTOMRIGHT", g, "BOTTOMLEFT", -2, -2, tickW, tickLen)
    addTick("TOPRIGHT", g, "BOTTOMRIGHT", 2, -2, tickLen, tickW)
    addTick("BOTTOMLEFT", g, "BOTTOMRIGHT", 2, -2, tickW, tickLen)

    -- External tag pill above top edge (completely outside crop region)
    local tagBg = api.CreateFrame("Frame", nil, g)
    safeCall(tagBg, "SetPoint", "BOTTOMLEFT", g, "TOPLEFT", 0, 4)
    safeCall(tagBg, "SetSize", 180, 16)
    safeCall(tagBg, "EnableMouse", false)
    local tagFill = createTex(tagBg, "BACKGROUND", 0.08, 0.02, 0.10, 0.92)
    if tagFill then safeCall(tagFill, "SetAllPoints", tagBg) end
    local okFs, tagText = safeCall(tagBg, "CreateFontString", nil, "OVERLAY", "GameFontHighlightSmall")
    if okFs and tagText then
        safeCall(tagText, "SetPoint", "LEFT", tagBg, "LEFT", 5, 0)
        safeCall(tagText, "SetTextColor", 1.0, 0.85, 1.0, 1.0)
        g.tagText = tagText
    end
    g.tagBg = tagBg

    safeCall(g, "Hide")
    Studio.guidePool[idx] = g
    return g
end

local function renderGuides(items)
    hideAllGuides()
    if Studio.guideMode == "OFF" then
        return
    end
    local showEdges = (Studio.guideMode == "BOX")
    for i = 1, math.min(#items, MAX_GUIDES) do
        local rec = items[i]
        local g = ensureGuideFrame(i)
        if g then
            local gw = math.max(10, rec.padRight - rec.padLeft)
            local gh = math.max(10, rec.padBottom - rec.padTop)
            safeCall(g, "ClearAllPoints")
            safeCall(g, "SetPoint", "TOPLEFT", _G.UIParent, "TOPLEFT", rec.padLeft, -rec.padTop)
            safeCall(g, "SetSize", gw, gh)

            local edges = { g.edgeTop, g.edgeBot, g.edgeLeft, g.edgeRight }
            for e = 1, #edges do
                if edges[e] then
                    if showEdges then safeCall(edges[e], "Show") else safeCall(edges[e], "Hide") end
                end
            end
            for t = 1, #(g.ticks or {}) do
                safeCall(g.ticks[t], "Show")
            end
            if g.tagText then
                local label = string.format("[#%02d] %s (%dx%d)", rec.index, rec.id, math.floor(rec.nativeW + 0.5), math.floor(rec.nativeH + 0.5))
                safeCall(g.tagText, "SetText", label)
                local textW = safeGet(g.tagText, "GetStringWidth", 180) or 180
                if g.tagBg then
                    safeCall(g.tagBg, "SetSize", math.max(84, textW + 12), 16)
                end
            end
            safeCall(g, "Show")
        end
    end
end

-- ============================================================================
-- Scene Frame Resolution & Safe Opening
-- ============================================================================
local function safeMeasure(frame, fallbackW, fallbackH)
    local w = safeGet(frame, "GetWidth", 0) or 0
    local h = safeGet(frame, "GetHeight", 0) or 0
    if w <= 1 then w = fallbackW end
    if h <= 1 then h = fallbackH end
    return w, h
end

local function makeEntry(id, frame, fallbackW, fallbackH, label, minW, minH)
    if not frame then return nil end
    local w, h = safeMeasure(frame, fallbackW, fallbackH)
    if minW and w < minW then w = minW end
    if minH and h < minH then h = minH end
    return {
        id = id,
        label = label or id,
        frame = frame,
        w = w,
        h = h,
    }
end

local function findSamplePlayerAura()
    local sv = EAM.Modules and EAM.Modules.SavedVariables
    local alerts = sv and sv.getActiveAlerts and sv.getActiveAlerts(EAM.db) or (EAM.db and EAM.db.alerts)
    local list = alerts and alerts.playerAuras
    if type(list) == "table" then
        for _, rec in pairs(list) do
            if type(rec) == "table" and rec.spellID then
                return rec
            end
        end
    end
    return {
        id = "aura:player:2825",
        kind = "aura",
        unit = "player",
        spellID = 2825,
        enabled = true,
        priority = 10,
        unitScope = "PLAYER_AND_PET",
        showStacks = true,
        showName = true,
        showCountdown = true,
    }
end

local function ensurePanelOpened(fn)
    if type(fn) == "function" then
        pcall(fn)
    end
end

local function getManagedPanelEntries()
    local opts = EAM.UI and EAM.UI.Options
    local ui = EAM.UI or {}
    return {
        { "EAM_MainOptionsFrame", opts and opts.frame },
        { "EAM_SpellListOptionsFrame", opts and opts.listFrame },
        { "EAM_SpellConditionsFrame", opts and opts.condFrame },
        { "EAM_PreviewOptionsFrame", ui.PreviewPanel and ui.PreviewPanel.frame },
        { "EAM_PositionOptionsFrame", opts and opts.posFrame },
        { "EAM_ModuleOptionsFrame", ui.ModulePanel and ui.ModulePanel.frame },
        { "EAM_AboutPanel", ui.AboutPanel and ui.AboutPanel.frame },
        { "EAM_PlayerResourceOptionsFrame", ui.PlayerResourcePanel and ui.PlayerResourcePanel.frame },
        { "EAM_PlayerStatOptionsFrame", ui.PlayerStatPanel and ui.PlayerStatPanel.frame },
        { "EAM_SynergyFocusOptionsFrame", ui.SynergyFocusPanel and ui.SynergyFocusPanel.frame },
        { "EAM_GroupCapAuraOptionsFrame", ui.GroupCapAuraPanel and ui.GroupCapAuraPanel.frame },
        { "EAM_WeaponEnchantOptionsFrame", ui.WeaponEnchantPanel and ui.WeaponEnchantPanel.frame },
        { "EAM_TotemOptionsFrame", ui.TotemPanel and ui.TotemPanel.frame },
        { "EAM_SpellCatalogTreeFrame", ui.SpellCatalogTreePanel and ui.SpellCatalogTreePanel.frame },
        { "EAM_GroupManagerFrame", ui.GroupManagerPanel and ui.GroupManagerPanel.frame },
        { "EAM_ProfileCodecPanel", ui.ProfileCodecPanel and ui.ProfileCodecPanel.frame },
        { "EAM_InvalidSpellCleanupFrame", ui.InvalidAlertCleanup and ui.InvalidAlertCleanup.frame },
        { "EAM_DebugCenterFrame", ui.DebugCenterPanel and ui.DebugCenterPanel.frame },
        { "EAM_FlowTestFrame", EAM.Debug and EAM.Debug.FlowTestPanel and EAM.Debug.FlowTestPanel.frame },
        { "EAMTooltipMonitorMenu", ui.TooltipMonitorMenu and ui.TooltipMonitorMenu.frame },
    }
end

local function findFirstResourceHudFrame()
    local catalog = EAM.Data and EAM.Data.PlayerResourceCatalog
    if catalog and type(catalog.Definitions) == "table" then
        for i = 1, #catalog.Definitions do
            local def = catalog.Definitions[i]
            local f = def and getFrameByName("EAM_PlayerResource_" .. tostring(def.key))
            if f then return f end
        end
    end
    return getFrameByName("EAM_PlayerResource_MANA") or getFrameByName("EAM_AlertFrame_classPower")
end

local function snapshotExistingHudFrames()
    local ts = EAM.Services and EAM.Services.TotemService
    local sf = EAM.Services and EAM.Services.SynergyFocusService
    local ea = EAM.Services and EAM.Services.ExecuteAlertService
    local gc = EAM.Services and EAM.Services.GroupCapAuraService
    local stance = EAM.Services and EAM.Services.StanceService
    local hudRefs = {
        getFrameByName("EAM_AlertFrame_selfAura"),
        getFrameByName("EAM_AlertFrame_targetAura"),
        getFrameByName("EAM_AlertFrame_spellCooldown"),
        getFrameByName("EAM_AlertFrame_itemCooldown"),
        getFrameByName("EAM_AlertFrame_groundEffect"),
        getFrameByName("EAM_AlertFrame_petAlert"),
        getFrameByName("EAM_AlertFrame_classPower"),
        getFrameByName("EAM_AlertFrame_playerStat"),
        getFrameByName("EAM_AlertFrame_weaponEnchant"),
        getFrameByName("EAM_TotemFrame", ts and ts.parentFrame),
        getFrameByName("EAM_SynergyFocusFrame", sf and sf.parentFrame),
        getFrameByName("EAM_ExecuteAlertFrame", ea and ea.parentFrame),
        getFrameByName("EAM_GroupCapAuraFrame", gc and gc.parentFrame),
        getFrameByName("EAM_StanceAuraFrame", stance and stance.parentFrame),
        findFirstResourceHudFrame(),
    }
    for i = 1, #hudRefs do
        if hudRefs[i] then
            snapshotHudFrame(hudRefs[i])
        end
    end
end

local function captureInitialSnapshots()
    local opts = EAM.UI and EAM.UI.Options
    local mainF = getFrameByName("EAM_MainOptionsFrame", opts and opts.frame)
    Studio.initialMainShown = (mainF ~= nil and safeGet(mainF, "IsShown", false) == true)
    local entries = getManagedPanelEntries()
    for i = 1, #entries do
        local f = getFrameByName(entries[i][1], entries[i][2])
        if f then
            snapshotFrame(f, true)
        end
    end
    snapshotExistingHudFrames()
end

local function hideAllManagedFramesForScene()
    local ui = EAM.UI or {}
    local entries = getManagedPanelEntries()
    for i = 1, #entries do
        local f = getFrameByName(entries[i][1], entries[i][2])
        if f then
            snapshotFrame(f, false)
            safeCall(f, "Hide")
        end
    end
    if ui.ContextMenu and ui.ContextMenu.close then
        pcall(ui.ContextMenu.close, "showcaseSwitch")
    end
    disableAllHudModes()
end

local function buildSceneRows(sceneKey, tabIdx)
    local opts = EAM.UI and EAM.UI.Options
    local ui = EAM.UI or {}
    local rows = {}

    if sceneKey == "core" then
        if opts and opts.ensureCreated then ensurePanelOpened(opts.ensureCreated) end
        if opts and opts.frame then safeCall(opts.frame, "Show") end
        if opts and opts.listFrame then
            if opts.refreshList then pcall(opts.refreshList) end
            safeCall(opts.listFrame, "Show")
        end
        if opts and opts.openConditionsFrame then
            ensurePanelOpened(function() opts.openConditionsFrame(findSamplePlayerAura()) end)
        end
        if ui.PreviewPanel and ui.PreviewPanel.show then
            ensurePanelOpened(function() ui.PreviewPanel.show(1) end)
        end
        rows[1] = {
            makeEntry("MAIN_OPTIONS", getFrameByName("EAM_MainOptionsFrame", opts and opts.frame), 380, 528),
            makeEntry("SPELL_LIST", getFrameByName("EAM_SpellListOptionsFrame", opts and opts.listFrame), 400, 600),
            makeEntry("SPELL_CONDITIONS", getFrameByName("EAM_SpellConditionsFrame", opts and opts.condFrame), 360, 680),
            makeEntry("LIVE_PREVIEW", getFrameByName("EAM_PreviewOptionsFrame", ui.PreviewPanel and ui.PreviewPanel.frame), 330, 420),
        }
    elseif sceneKey == "settings" then
        local desiredTab = tonumber(tabIdx) or Studio.currentSettingsTab or 1
        Studio.currentSettingsTab = clamp(math.floor(desiredTab), 1, 5)
        if opts and opts.ensureCreated then ensurePanelOpened(opts.ensureCreated) end
        if opts and opts.posFrame then safeCall(opts.posFrame, "Show") end
        if opts and opts.selectSettingsTab then pcall(opts.selectSettingsTab, Studio.currentSettingsTab) end
        if ui.ModulePanel and ui.ModulePanel.open then ensurePanelOpened(ui.ModulePanel.open) end
        if ui.AboutPanel and ui.AboutPanel.open then ensurePanelOpened(ui.AboutPanel.open) end
        local builders = ui.ContextMenuBuilders
        if builders and builders.openMinimapMenu then
            ensurePanelOpened(function() builders.openMinimapMenu(_G.UIParent) end)
            local bd = getFrameByName("EAM_ContextMenuBackdrop")
            if bd then safeCall(bd, "Hide") end
        end
        rows[1] = {
            makeEntry("SETTINGS_T" .. tostring(Studio.currentSettingsTab), getFrameByName("EAM_PositionOptionsFrame", opts and opts.posFrame), 620, 668),
            makeEntry("MODULE_TOGGLES", getFrameByName("EAM_ModuleOptionsFrame", ui.ModulePanel and ui.ModulePanel.frame), 430, 320),
            makeEntry("ABOUT_PANEL", getFrameByName("EAM_AboutPanel", ui.AboutPanel and ui.AboutPanel.frame), 560, 310),
            makeEntry("CONTEXT_MENU", getFrameByName("EAM_ContextMenuRoot", ui.ContextMenu and ui.ContextMenu.rootFrame), 240, 360),
        }
    elseif sceneKey == "modules_a" then
        if ui.PlayerResourcePanel and ui.PlayerResourcePanel.open then ensurePanelOpened(ui.PlayerResourcePanel.open) end
        if ui.PlayerStatPanel and ui.PlayerStatPanel.open then ensurePanelOpened(ui.PlayerStatPanel.open) end
        if ui.SynergyFocusPanel and ui.SynergyFocusPanel.open then ensurePanelOpened(ui.SynergyFocusPanel.open) end
        rows[1] = {
            makeEntry("PLAYER_RESOURCE", getFrameByName("EAM_PlayerResourceOptionsFrame", ui.PlayerResourcePanel and ui.PlayerResourcePanel.frame), 720, 520),
            makeEntry("PLAYER_STAT", getFrameByName("EAM_PlayerStatOptionsFrame", ui.PlayerStatPanel and ui.PlayerStatPanel.frame), 720, 540),
            makeEntry("SYNERGY_FOCUS", getFrameByName("EAM_SynergyFocusOptionsFrame", ui.SynergyFocusPanel and ui.SynergyFocusPanel.frame), 720, 548),
        }
    elseif sceneKey == "modules_b" then
        if ui.GroupCapAuraPanel and ui.GroupCapAuraPanel.open then ensurePanelOpened(ui.GroupCapAuraPanel.open) end
        if ui.WeaponEnchantPanel and ui.WeaponEnchantPanel.open then ensurePanelOpened(ui.WeaponEnchantPanel.open) end
        if ui.TotemPanel and ui.TotemPanel.open then ensurePanelOpened(ui.TotemPanel.open) end
        rows[1] = {
            makeEntry("GROUP_CAP_AURA", getFrameByName("EAM_GroupCapAuraOptionsFrame", ui.GroupCapAuraPanel and ui.GroupCapAuraPanel.frame), 620, 440),
            makeEntry("WEAPON_ENCHANT", getFrameByName("EAM_WeaponEnchantOptionsFrame", ui.WeaponEnchantPanel and ui.WeaponEnchantPanel.frame), 620, 545),
            makeEntry("TOTEM_PANEL", getFrameByName("EAM_TotemOptionsFrame", ui.TotemPanel and ui.TotemPanel.frame), 620, 545),
        }
    elseif sceneKey == "tools" then
        if ui.SpellCatalogTreePanel and ui.SpellCatalogTreePanel.open then ensurePanelOpened(ui.SpellCatalogTreePanel.open) end
        if ui.GroupManagerPanel and ui.GroupManagerPanel.open then ensurePanelOpened(ui.GroupManagerPanel.open) end
        if ui.ProfileCodecPanel and ui.ProfileCodecPanel.openExport then
            ensurePanelOpened(ui.ProfileCodecPanel.openExport)
        elseif ui.ProfileCodecPanel and ui.ProfileCodecPanel.open then
            ensurePanelOpened(ui.ProfileCodecPanel.open)
        end
        if ui.InvalidAlertCleanup and ui.InvalidAlertCleanup.openAll then ensurePanelOpened(ui.InvalidAlertCleanup.openAll) end
        rows[1] = {
            makeEntry("SPELL_CATALOG", getFrameByName("EAM_SpellCatalogTreeFrame", ui.SpellCatalogTreePanel and ui.SpellCatalogTreePanel.frame), 650, 560),
            makeEntry("GROUP_MANAGER", getFrameByName("EAM_GroupManagerFrame", ui.GroupManagerPanel and ui.GroupManagerPanel.frame), 620, 520),
        }
        rows[2] = {
            makeEntry("PROFILE_CODEC", getFrameByName("EAM_ProfileCodecPanel", ui.ProfileCodecPanel and ui.ProfileCodecPanel.frame), 760, 600),
            makeEntry("INVALID_CLEANUP", getFrameByName("EAM_InvalidSpellCleanupFrame", ui.InvalidAlertCleanup and ui.InvalidAlertCleanup.frame), 520, 440),
        }
    elseif sceneKey == "profile" then
        local modeTab = tonumber(tabIdx) or 1
        if ui.ProfileCodecPanel then
            if modeTab == 2 then
                ensurePanelOpened(function()
                    if ui.ProfileCodecPanel.openExport then ui.ProfileCodecPanel.openExport() else ui.ProfileCodecPanel.open() end
                    if ui.ProfileCodecPanel.previewCurrent then ui.ProfileCodecPanel.previewCurrent("merge") end
                end)
                rows[1] = {
                    makeEntry("PROFILE_IMPORT_PREVIEW", getFrameByName("EAM_ProfileCodecPanel", ui.ProfileCodecPanel.frame), 760, 600),
                }
            else
                ensurePanelOpened(function()
                    if ui.ProfileCodecPanel.openExport then ui.ProfileCodecPanel.openExport() else ui.ProfileCodecPanel.open() end
                end)
                rows[1] = {
                    makeEntry("PROFILE_EXPORT", getFrameByName("EAM_ProfileCodecPanel", ui.ProfileCodecPanel.frame), 760, 600),
                }
            end
        end
    elseif sceneKey == "hud" then
        local r = ui.Renderer
        local p = ui.PowerRenderer
        local ps = EAM.Services and EAM.Services.PlayerStatService
        local we = EAM.Services and EAM.Services.WeaponEnchantService
        local ts = EAM.Services and EAM.Services.TotemService
        local sf = EAM.Services and EAM.Services.SynergyFocusService
        local ea = EAM.Services and EAM.Services.ExecuteAlertService
        local gc = EAM.Services and EAM.Services.GroupCapAuraService
        local stance = EAM.Services and EAM.Services.StanceService
        snapshotExistingHudFrames()
        if r and r.setActiveAnchors then pcall(r.setActiveAnchors, "all") end
        if p and p.setActiveAnchors then pcall(p.setActiveAnchors, true) end
        if ps and ps.setActiveAnchors then pcall(ps.setActiveAnchors, true, "all") end
        if we and we.setActiveAnchors then pcall(we.setActiveAnchors, true) end
        if ts and ts.setActiveAnchors then pcall(ts.setActiveAnchors, true) end
        if ts and ts.triggerTestPreview then pcall(ts.triggerTestPreview) end
        if sf and sf.setActiveAnchors then pcall(sf.setActiveAnchors, true) end
        if sf and sf.triggerTestPreview then pcall(sf.triggerTestPreview, 120) end
        if ea and ea.setActiveAnchors then pcall(ea.setActiveAnchors, true) end
        if ea and ea.triggerTestPreview then pcall(ea.triggerTestPreview, 120) end
        if gc and gc.setActiveAnchors then pcall(gc.setActiveAnchors, true) end
        if gc and gc.triggerTestPreview then pcall(gc.triggerTestPreview, 120) end

        local resFrame = findFirstResourceHudFrame()
        local cpFrame = getFrameByName("EAM_AlertFrame_classPower")
        if resFrame and cpFrame and resFrame ~= cpFrame then
            local cpMover = rawget(cpFrame, "moverFrame")
            if cpMover then safeCall(cpMover, "Hide") end
        end

        rows[1] = {
            makeEntry("HUD_SELF_AURA", getFrameByName("EAM_AlertFrame_selfAura"), 180, 64),
            makeEntry("HUD_TARGET_AURA", getFrameByName("EAM_AlertFrame_targetAura"), 180, 64),
            makeEntry("HUD_SPELL_CD", getFrameByName("EAM_AlertFrame_spellCooldown"), 180, 64),
            makeEntry("HUD_ITEM_CD", getFrameByName("EAM_AlertFrame_itemCooldown"), 180, 64),
            makeEntry("HUD_GROUND_EFFECT", getFrameByName("EAM_AlertFrame_groundEffect"), 180, 64),
            makeEntry("HUD_PET_ALERT", getFrameByName("EAM_AlertFrame_petAlert"), 180, 64),
        }
        rows[2] = {
            makeEntry("HUD_PLAYER_RESOURCE", resFrame, 220, 48),
            makeEntry("HUD_PLAYER_STAT", getFrameByName("EAM_AlertFrame_playerStat"), 260, 48, nil, 260),
            makeEntry("HUD_WEAPON_ENCHANT", getFrameByName("EAM_AlertFrame_weaponEnchant"), 240, 48, nil, 240),
            makeEntry("HUD_TOTEM", getFrameByName("EAM_TotemFrame", ts and ts.parentFrame), 240, 48, nil, 240),
        }
        rows[3] = {
            makeEntry("HUD_SYNERGY_FOCUS", getFrameByName("EAM_SynergyFocusFrame", sf and sf.parentFrame), 220, 64, nil, 220),
            makeEntry("HUD_EXECUTE_ALERT", getFrameByName("EAM_ExecuteAlertFrame", ea and ea.parentFrame), 160, 64),
            makeEntry("HUD_GROUP_CAP_AURA", getFrameByName("EAM_GroupCapAuraFrame", gc and gc.parentFrame), 200, 64),
            makeEntry("HUD_STANCE", getFrameByName("EAM_StanceAuraFrame", stance and stance.parentFrame), 120, 48),
        }
    elseif sceneKey == "debug" then
        if ui.DebugCenterPanel and ui.DebugCenterPanel.open then ensurePanelOpened(function() ui.DebugCenterPanel.open(1) end) end
        if EAM.Debug and EAM.Debug.FlowTestPanel and EAM.Debug.FlowTestPanel.open then ensurePanelOpened(function() EAM.Debug.FlowTestPanel.open(true) end) end
        if ui.TooltipMonitorMenu and ui.TooltipMonitorMenu.open then
            ensurePanelOpened(function() ui.TooltipMonitorMenu.open({ kind = "spell", spellID = 2825 }) end)
        end
        rows[1] = {
            makeEntry("DEBUG_CENTER", getFrameByName("EAM_DebugCenterFrame", ui.DebugCenterPanel and ui.DebugCenterPanel.frame), 620, 520),
            makeEntry("FLOW_TEST", getFrameByName("EAM_FlowTestFrame", EAM.Debug and EAM.Debug.FlowTestPanel and EAM.Debug.FlowTestPanel.frame), 830, 520),
            makeEntry("TOOLTIP_POPUP", ui.TooltipMonitorMenu and ui.TooltipMonitorMenu.frame or nil, 380, 316),
        }
    elseif sceneKey == "all" then
        if opts and opts.ensureCreated then ensurePanelOpened(opts.ensureCreated) end
        if opts and opts.frame then safeCall(opts.frame, "Show") end
        if opts and opts.listFrame then safeCall(opts.listFrame, "Show") end
        if opts and opts.openConditionsFrame then ensurePanelOpened(function() opts.openConditionsFrame(findSamplePlayerAura()) end) end
        if ui.PreviewPanel and ui.PreviewPanel.show then ensurePanelOpened(function() ui.PreviewPanel.show(1) end) end
        if opts and opts.posFrame then safeCall(opts.posFrame, "Show") end
        if ui.ModulePanel and ui.ModulePanel.open then ensurePanelOpened(ui.ModulePanel.open) end
        if ui.AboutPanel and ui.AboutPanel.open then ensurePanelOpened(ui.AboutPanel.open) end
        if ui.PlayerResourcePanel and ui.PlayerResourcePanel.open then ensurePanelOpened(ui.PlayerResourcePanel.open) end
        if ui.PlayerStatPanel and ui.PlayerStatPanel.open then ensurePanelOpened(ui.PlayerStatPanel.open) end
        if ui.SynergyFocusPanel and ui.SynergyFocusPanel.open then ensurePanelOpened(ui.SynergyFocusPanel.open) end
        if ui.GroupCapAuraPanel and ui.GroupCapAuraPanel.open then ensurePanelOpened(ui.GroupCapAuraPanel.open) end
        if ui.WeaponEnchantPanel and ui.WeaponEnchantPanel.open then ensurePanelOpened(ui.WeaponEnchantPanel.open) end
        if ui.TotemPanel and ui.TotemPanel.open then ensurePanelOpened(ui.TotemPanel.open) end
        if ui.SpellCatalogTreePanel and ui.SpellCatalogTreePanel.open then ensurePanelOpened(ui.SpellCatalogTreePanel.open) end
        if ui.GroupManagerPanel and ui.GroupManagerPanel.open then ensurePanelOpened(ui.GroupManagerPanel.open) end
        if ui.ProfileCodecPanel and ui.ProfileCodecPanel.openExport then
            ensurePanelOpened(ui.ProfileCodecPanel.openExport)
        elseif ui.ProfileCodecPanel and ui.ProfileCodecPanel.open then
            ensurePanelOpened(ui.ProfileCodecPanel.open)
        end
        if ui.InvalidAlertCleanup and ui.InvalidAlertCleanup.openAll then ensurePanelOpened(ui.InvalidAlertCleanup.openAll) end
        rows[1] = {
            makeEntry("MAIN_OPTIONS", getFrameByName("EAM_MainOptionsFrame", opts and opts.frame), 380, 528),
            makeEntry("SPELL_LIST", getFrameByName("EAM_SpellListOptionsFrame", opts and opts.listFrame), 400, 600),
            makeEntry("SPELL_CONDITIONS", getFrameByName("EAM_SpellConditionsFrame", opts and opts.condFrame), 360, 680),
            makeEntry("LIVE_PREVIEW", getFrameByName("EAM_PreviewOptionsFrame", ui.PreviewPanel and ui.PreviewPanel.frame), 330, 420),
            makeEntry("SETTINGS_TABS", getFrameByName("EAM_PositionOptionsFrame", opts and opts.posFrame), 620, 668),
            makeEntry("MODULE_TOGGLES", getFrameByName("EAM_ModuleOptionsFrame", ui.ModulePanel and ui.ModulePanel.frame), 430, 320),
        }
        rows[2] = {
            makeEntry("ABOUT_PANEL", getFrameByName("EAM_AboutPanel", ui.AboutPanel and ui.AboutPanel.frame), 560, 310),
            makeEntry("PLAYER_RESOURCE", getFrameByName("EAM_PlayerResourceOptionsFrame", ui.PlayerResourcePanel and ui.PlayerResourcePanel.frame), 720, 520),
            makeEntry("PLAYER_STAT", getFrameByName("EAM_PlayerStatOptionsFrame", ui.PlayerStatPanel and ui.PlayerStatPanel.frame), 720, 540),
            makeEntry("SYNERGY_FOCUS", getFrameByName("EAM_SynergyFocusOptionsFrame", ui.SynergyFocusPanel and ui.SynergyFocusPanel.frame), 720, 548),
            makeEntry("GROUP_CAP_AURA", getFrameByName("EAM_GroupCapAuraOptionsFrame", ui.GroupCapAuraPanel and ui.GroupCapAuraPanel.frame), 620, 440),
        }
        rows[3] = {
            makeEntry("WEAPON_ENCHANT", getFrameByName("EAM_WeaponEnchantOptionsFrame", ui.WeaponEnchantPanel and ui.WeaponEnchantPanel.frame), 620, 545),
            makeEntry("TOTEM_PANEL", getFrameByName("EAM_TotemOptionsFrame", ui.TotemPanel and ui.TotemPanel.frame), 620, 545),
            makeEntry("SPELL_CATALOG", getFrameByName("EAM_SpellCatalogTreeFrame", ui.SpellCatalogTreePanel and ui.SpellCatalogTreePanel.frame), 650, 560),
            makeEntry("GROUP_MANAGER", getFrameByName("EAM_GroupManagerFrame", ui.GroupManagerPanel and ui.GroupManagerPanel.frame), 620, 520),
            makeEntry("PROFILE_CODEC", getFrameByName("EAM_ProfileCodecPanel", ui.ProfileCodecPanel and ui.ProfileCodecPanel.frame), 760, 600),
            makeEntry("INVALID_CLEANUP", getFrameByName("EAM_InvalidSpellCleanupFrame", ui.InvalidAlertCleanup and ui.InvalidAlertCleanup.frame), 520, 440),
        }
    end

    -- Compact nil entries cleanly
    local cleanRows = {}
    for r = 1, #rows do
        local src = rows[r]
        local dst = {}
        for c = 1, 8 do
            local entry = src[c]
            if entry and entry.frame then
                dst[#dst + 1] = entry
            end
        end
        if #dst > 0 then
            cleanRows[#cleanRows + 1] = dst
        end
    end
    return cleanRows
end

-- ============================================================================
-- Manifest JSON Export (manual Ctrl+C dialog)
-- ============================================================================
function Studio.exportManifestJSON()
    local meta = Studio.lastLayoutMeta or { screenW = 1920, screenH = 1080, scale = 1, guidePad = GUIDE_PAD }
    local parts = {
        "{",
        '  "schema": "EAM_SHOWCASE_MANIFEST_V1",',
        string.format('  "scene": "%s",', jsonEscape(Studio.currentScene)),
        string.format('  "settingsTab": %d,', Studio.currentSettingsTab or 1),
        string.format('  "backdropMode": "%s",', jsonEscape(Studio.backdropMode)),
        string.format('  "guideMode": "%s",', jsonEscape(Studio.guideMode)),
        string.format('  "screenW": %.1f,', meta.screenW or 1920),
        string.format('  "screenH": %.1f,', meta.screenH or 1080),
        string.format('  "scale": %.4f,', meta.scale or 1),
        string.format('  "guidePad": %d,', meta.guidePad or GUIDE_PAD),
        '  "items": [',
    }
    for i = 1, #Studio.lastManifest do
        local rec = Studio.lastManifest[i]
        local comma = (i < #Studio.lastManifest) and "," or ""
        parts[#parts + 1] = string.format(
            '    {"index":%d,"id":"%s","nativeW":%.1f,"nativeH":%.1f,"scale":%.4f,"box":[%.1f,%.1f,%.1f,%.1f],"pad":[%.1f,%.1f,%.1f,%.1f],"norm":[%.4f,%.4f,%.4f,%.4f]}%s',
            rec.index, jsonEscape(rec.id), rec.nativeW, rec.nativeH, rec.scale,
            rec.left, rec.top, rec.right, rec.bottom,
            rec.padLeft, rec.padTop, rec.padRight, rec.padBottom,
            rec.normLeft, rec.normTop, rec.normRight, rec.normBottom,
            comma
        )
    end
    parts[#parts + 1] = "  ]"
    parts[#parts + 1] = "}"
    return table.concat(parts, "\n")
end

local function openManifestDialog()
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then return end
    if not Studio.manifestFrame then
        local f = api.CreateFrame("Frame", "EAM_ShowcaseManifestFrame", parent, "BackdropTemplate")
        safeCall(f, "SetSize", 620, 420)
        safeCall(f, "SetPoint", "CENTER", parent, "CENTER", 0, 0)
        safeCall(f, "SetFrameStrata", "TOOLTIP")
        safeCall(f, "SetFrameLevel", 120)
        safeCall(f, "SetBackdrop", {
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 6, right = 6, top = 6, bottom = 6 },
        })
        safeCall(f, "SetBackdropColor", 0.06, 0.06, 0.09, 0.98)
        if Theme and Theme.registerFrame then Theme.registerFrame(f, "window") end

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        safeCall(title, "SetPoint", "TOPLEFT", f, "TOPLEFT", 14, -12)
        safeCall(title, "SetText", localized("EAM_SHOWCASE_MANIFEST_TITLE", "Showcase 裁切座標清單 (Ctrl+C 複製)"))

        local closeBtn = api.CreateFrame("Button", nil, f, "UIPanelCloseButton")
        safeCall(closeBtn, "SetPoint", "TOPRIGHT", f, "TOPRIGHT", -4, -4)
        closeBtn:SetScript("OnClick", function() safeCall(f, "Hide") end)

        local eb = api.CreateFrame("EditBox", nil, f, "BackdropTemplate")
        safeCall(eb, "SetPoint", "TOPLEFT", f, "TOPLEFT", 14, -38)
        safeCall(eb, "SetPoint", "BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 44)
        safeCall(eb, "SetMultiLine", true)
        safeCall(eb, "SetAutoFocus", false)
        safeCall(eb, "SetFontObject", "ChatFontSmall")
        eb:SetScript("OnEscapePressed", function() safeCall(f, "Hide") end)
        Studio.manifestEdit = eb

        local selectBtn = api.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(selectBtn) end
        safeCall(selectBtn, "SetSize", 140, 24)
        safeCall(selectBtn, "SetPoint", "BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
        safeCall(selectBtn, "SetText", localized("EAM_PROMPT_COPY_SELECT", "全選診斷資訊"))
        selectBtn:SetScript("OnClick", function()
            safeCall(eb, "SetFocus")
            safeCall(eb, "HighlightText")
        end)
        Studio.manifestFrame = f
    end
    local json = Studio.exportManifestJSON()
    safeCall(Studio.manifestEdit, "SetText", json)
    safeCall(Studio.manifestFrame, "Show")
    safeCall(Studio.manifestFrame, "Raise")
    safeCall(Studio.manifestEdit, "SetFocus")
    safeCall(Studio.manifestEdit, "HighlightText")
end

-- ============================================================================
-- Native Screenshot Capture & Multi-Scene Auto-Batch (zero OnUpdate)
-- ============================================================================
local function takeNativeScreenshot()
    local fn = api.Screenshot or _G.Screenshot
    if type(fn) == "function" then
        pcall(fn)
        return true
    end
    return false
end

local function onSingleShotFire(gen)
    Studio.singleCapturePending = false
    if gen and gen ~= Studio.sessionGen then return end
    if not Studio.active then return end
    takeNativeScreenshot()
    Studio.captureCount = Studio.captureCount + 1
    local myGen = Studio.sessionGen
    if Scheduler and Scheduler.after then
        Scheduler.after(0.30, function()
            if myGen == Studio.sessionGen and Studio.active and Studio.toolbarFrame then
                safeCall(Studio.toolbarFrame, "Show")
            end
        end)
    elseif Studio.toolbarFrame then
        safeCall(Studio.toolbarFrame, "Show")
    end
end

local function stepCaptureQueue(gen)
    if gen and gen ~= Studio.sessionGen then
        return
    end
    if not Studio.active or not Studio.captureRunning then
        return
    end
    if inCombat() then
        Studio.close("combat")
        return
    end
    local myGen = Studio.sessionGen
    if Studio.capturePhase == "prepare" then
        Studio.captureIndex = Studio.captureIndex + 1
        local step = Studio.captureQueue[Studio.captureIndex]
        if not step then
            Studio.captureRunning = false
            Studio.capturePhase = nil
            if Studio.toolbarFrame then safeCall(Studio.toolbarFrame, "Show") end
            printMsg(string.format(localized("EAM_SHOWCASE_BATCH_DONE", "全套展示連拍完成，共拍攝 %d 張截圖。"), Studio.captureCount))
            return
        end
        Studio.showScene(step.scene, step.tab)
        if Studio.toolbarFrame then safeCall(Studio.toolbarFrame, "Hide") end
        Studio.capturePhase = "shoot"
        if Scheduler and Scheduler.after then
            Scheduler.after(0.40, function() stepCaptureQueue(myGen) end)
        else
            stepCaptureQueue(myGen)
        end
    elseif Studio.capturePhase == "shoot" then
        takeNativeScreenshot()
        Studio.captureCount = Studio.captureCount + 1
        Studio.capturePhase = "prepare"
        if Scheduler and Scheduler.after then
            Scheduler.after(0.90, function() stepCaptureQueue(myGen) end)
        else
            stepCaptureQueue(myGen)
        end
    end
end

function Studio.captureCurrentScene()
    if inCombat() then
        printMsg(localized("EAM_SHOWCASE_COMBAT_BLOCKED", "戰鬥中無法開啟或操作展示截圖攝影棚。"))
        return false, "combatDeferred"
    end
    if not Studio.active then
        Studio.open(Studio.currentScene)
    end
    if Studio.toolbarFrame then safeCall(Studio.toolbarFrame, "Hide") end
    Studio.singleCapturePending = true
    local myGen = Studio.sessionGen
    if Scheduler and Scheduler.after then
        Scheduler.after(0.15, function() onSingleShotFire(myGen) end)
    else
        onSingleShotFire(myGen)
    end
    return true, "scheduled"
end

function Studio.captureAllScenes()
    if inCombat() then
        printMsg(localized("EAM_SHOWCASE_COMBAT_BLOCKED", "戰鬥中無法開啟或操作展示截圖攝影棚。"))
        return false, "combatDeferred"
    end
    if not Studio.active then
        Studio.open("core")
    end
    Studio.captureQueue = {
        { scene = "core" },
        { scene = "settings", tab = 1 },
        { scene = "settings", tab = 2 },
        { scene = "settings", tab = 3 },
        { scene = "settings", tab = 4 },
        { scene = "settings", tab = 5 },
        { scene = "modules_a" },
        { scene = "modules_b" },
        { scene = "tools" },
        { scene = "profile", tab = 1 },
        { scene = "profile", tab = 2 },
        { scene = "hud" },
        { scene = "debug" },
    }
    Studio.captureIndex = 0
    Studio.captureCount = 0
    Studio.captureRunning = true
    Studio.capturePhase = "prepare"
    stepCaptureQueue(Studio.sessionGen)
    return true, "started"
end

-- ============================================================================
-- Studio Backdrop & Top Floating Toolbar
-- ============================================================================
local function onBackdropHide()
    if Studio.active and not Studio.suppressEscClose then
        Studio.close("esc")
    end
end

local function makeToolbarBtn(parent, label, x, w, onClick)
    local btn = api.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(btn) end
    safeCall(btn, "SetSize", w, 24)
    safeCall(btn, "SetPoint", "LEFT", parent, "LEFT", x, 0)
    safeCall(btn, "SetText", label)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function createStudioChrome()
    if Studio.backdropFrame and Studio.toolbarFrame then
        return true
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then
        return false
    end

    local bf = api.CreateFrame("Frame", "EAM_ShowcaseBackdropFrame", parent)
    safeCall(bf, "SetAllPoints", parent)
    safeCall(bf, "SetFrameStrata", "FULLSCREEN")
    safeCall(bf, "SetFrameLevel", 1)
    safeCall(bf, "EnableMouse", true)
    bf.bg = createTex(bf, "BACKGROUND", 0.039, 0.051, 0.071, 0.94)
    if bf.bg then safeCall(bf.bg, "SetAllPoints", bf) end
    bf:SetScript("OnHide", onBackdropHide)
    safeCall(bf, "Hide")
    Studio.backdropFrame = bf

    if type(_G.UISpecialFrames) == "table" then
        local exists = false
        for i = 1, #_G.UISpecialFrames do
            if _G.UISpecialFrames[i] == "EAM_ShowcaseBackdropFrame" then
                exists = true
                break
            end
        end
        if not exists then
            _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "EAM_ShowcaseBackdropFrame"
        end
    end

    local tb = api.CreateFrame("Frame", "EAM_ShowcaseToolbar", parent, "BackdropTemplate")
    safeCall(tb, "SetSize", 1180, 36)
    safeCall(tb, "SetPoint", "TOP", parent, "TOP", 0, -4)
    safeCall(tb, "SetFrameStrata", "TOOLTIP")
    safeCall(tb, "SetFrameLevel", 100)
    safeCall(tb, "SetBackdrop", {
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    safeCall(tb, "SetBackdropColor", 0.06, 0.07, 0.11, 0.96)
    if Theme and Theme.registerFrame then Theme.registerFrame(tb, "panel") end

    local cx = 8
    for i = 1, #SCENE_ORDER do
        local sk = SCENE_ORDER[i]
        local meta = SCENE_META[sk]
        local btn = makeToolbarBtn(tb, localized(meta.key, meta.fallback), cx, 66, function()
            Studio.showScene(sk)
        end)
        Studio.sceneButtons[sk] = btn
        cx = cx + 69
    end

    cx = cx + 6
    for t = 1, 5 do
        local tabBtn = makeToolbarBtn(tb, "T" .. tostring(t), cx, 26, function()
            Studio.showScene("settings", t)
        end)
        Studio.tabButtons[t] = tabBtn
        cx = cx + 28
    end

    cx = cx + 6
    Studio.backdropBtn = makeToolbarBtn(tb, localized("EAM_SHOWCASE_BG_DARK", "背板:深色"), cx, 82, function()
        if Studio.backdropMode == "DARK" then
            Studio.setBackdropMode("DIM")
        elseif Studio.backdropMode == "DIM" then
            Studio.setBackdropMode("NONE")
        else
            Studio.setBackdropMode("DARK")
        end
    end)
    cx = cx + 85

    Studio.guideBtn = makeToolbarBtn(tb, localized("EAM_SHOWCASE_GUIDE_BOX", "框線:洋紅框"), cx, 88, function()
        if Studio.guideMode == "BOX" then
            Studio.setGuideMode("CORNERS")
        elseif Studio.guideMode == "CORNERS" then
            Studio.setGuideMode("OFF")
        else
            Studio.setGuideMode("BOX")
        end
    end)
    cx = cx + 91

    makeToolbarBtn(tb, localized("EAM_SHOWCASE_SHOT_BTN", "截圖此頁"), cx, 68, function()
        Studio.captureCurrentScene()
    end)
    cx = cx + 71

    makeToolbarBtn(tb, localized("EAM_SHOWCASE_BATCH_BTN", "一鍵連拍全套"), cx, 92, function()
        Studio.captureAllScenes()
    end)
    cx = cx + 95

    makeToolbarBtn(tb, localized("EAM_SHOWCASE_JSON_BTN", "座標JSON"), cx, 72, function()
        openManifestDialog()
    end)
    cx = cx + 75

    local exitBtn = makeToolbarBtn(tb, localized("EAM_SHOWCASE_EXIT_BTN", "退出還原"), cx, 72, function()
        Studio.close("button")
    end)
    if exitBtn and exitBtn.GetFontString then
        local fs = safeGet(exitBtn, "GetFontString", nil)
        if fs then safeCall(fs, "SetTextColor", 1.0, 0.45, 0.45, 1.0) end
    end

    safeCall(tb, "SetSize", cx + 78, 36)
    safeCall(tb, "Hide")
    Studio.toolbarFrame = tb
    return true
end

-- ============================================================================
-- Public API
-- ============================================================================
local function onCombatStart()
    if Studio.active then
        Studio.close("combat")
    end
end

function Studio.initialize()
    if Studio.initialized then return end
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and router.register then
        router.register("PLAYER_REGEN_DISABLED", onCombatStart)
    end
    Studio.initialized = true
end

function Studio.setGuideMode(mode)
    if mode ~= "BOX" and mode ~= "CORNERS" and mode ~= "OFF" then
        mode = "BOX"
    end
    Studio.guideMode = mode
    renderGuides(Studio.lastManifest)
    refreshToolbarState()
    return true, mode
end

function Studio.setBackdropMode(mode)
    if mode ~= "DARK" and mode ~= "DIM" and mode ~= "NONE" then
        mode = "DARK"
    end
    Studio.backdropMode = mode
    if Studio.active then
        applyBackdropVisual()
    end
    refreshToolbarState()
    return true, mode
end

function Studio.showScene(sceneKey, tabIdx)
    if inCombat() then
        printMsg(localized("EAM_SHOWCASE_COMBAT_BLOCKED", "戰鬥中無法開啟或操作展示截圖攝影棚。"))
        return false, "combatDeferred"
    end
    local resolved = SCENE_ALIASES[string.lower(tostring(sceneKey or "core"))] or "core"
    Studio.currentScene = resolved
    if resolved == "settings" and tabIdx then
        Studio.currentSettingsTab = clamp(math.floor(tonumber(tabIdx) or 1), 1, 5)
    elseif resolved == "profile" and tabIdx then
        Studio.currentProfileTab = clamp(math.floor(tonumber(tabIdx) or 1), 1, 2)
    end
    if not Studio.active then
        return Studio.open(resolved)
    end

    hideAllManagedFramesForScene()
    local effectiveTab = (resolved == "settings") and Studio.currentSettingsTab
        or ((resolved == "profile") and Studio.currentProfileTab or tabIdx)
    local rows = buildSceneRows(resolved, effectiveTab)
    local sw, sh = getScreenSize()
    local layout = Studio.computeLayout(rows, sw, sh)
    Studio.lastLayoutMeta = layout
    Studio.lastManifest = layout.items

    for i = 1, #layout.items do
        local rec = layout.items[i]
        local f = rec.frame
        if f then
            if resolved == "hud" then
                snapshotHudFrame(f)
            elseif not isContextMenuFrame(f) then
                snapshotFrame(f, false)
            end
            local s = rec.scale or 1.0
            local baseSnap = Studio.savedFrames[f]
            local targetLevel = math.max(25 + i * 2, (baseSnap and baseSnap.level) or 1)
            if isContextMenuFrame(f) then
                targetLevel = math.max(targetLevel, 200)
            end
            safeCall(f, "SetParent", _G.UIParent)
            safeCall(f, "SetScale", s)
            safeCall(f, "SetClampedToScreen", false)
            safeCall(f, "SetFrameStrata", "FULLSCREEN_DIALOG")
            safeCall(f, "SetFrameLevel", targetLevel)
            safeCall(f, "ClearAllPoints")
            safeCall(f, "SetPoint", "TOPLEFT", _G.UIParent, "TOPLEFT", rec.left / s, -rec.top / s)
            safeCall(f, "Show")
        end
    end

    renderGuides(layout.items)
    refreshToolbarState()
    return true, #layout.items
end

function Studio.open(sceneKey)
    if inCombat() then
        printMsg(localized("EAM_SHOWCASE_COMBAT_BLOCKED", "戰鬥中無法開啟或操作展示截圖攝影棚。"))
        return false, "combatDeferred"
    end
    if not Studio.initialized then
        Studio.initialize()
    end
    if not createStudioChrome() then
        return false, "uiUnavailable"
    end

    Studio.sessionGen = Studio.sessionGen + 1
    local resolved = SCENE_ALIASES[string.lower(tostring(sceneKey or "core"))] or "core"
    Studio.active = true
    EAM.UI.showcaseActive = true
    Studio.currentScene = resolved

    captureInitialSnapshots()

    local cm = EAM.UI and EAM.UI.ContextMenu
    if cm and cm.close then pcall(cm.close, "showcase") end

    safeCall(Studio.backdropFrame, "EnableMouse", true)
    applyBackdropVisual()
    safeCall(Studio.toolbarFrame, "Show")
    return Studio.showScene(resolved)
end

function Studio.close(reason)
    Studio.sessionGen = Studio.sessionGen + 1
    Studio.captureRunning = false
    Studio.capturePhase = nil
    Studio.singleCapturePending = false
    Studio.suppressEscClose = true

    hideAllGuides()
    if Studio.manifestFrame then safeCall(Studio.manifestFrame, "Hide") end
    if Studio.toolbarFrame then safeCall(Studio.toolbarFrame, "Hide") end
    if Studio.backdropFrame then
        safeCall(Studio.backdropFrame, "EnableMouse", false)
        safeCall(Studio.backdropFrame, "Hide")
    end

    -- 1. Restore UI frame hierarchy (two-phase parent-first) & HUD points/scale FIRST
    restoreAllFrames()

    -- 2. Force-close ContextMenu & restore canonical strata/levels so nothing blocks clicks
    local cm = EAM.UI and EAM.UI.ContextMenu
    if cm and cm.close then pcall(cm.close, "showcaseClose") end
    local cmBackdrop = getFrameByName("EAM_ContextMenuBackdrop", cm and cm.backdrop)
    if cmBackdrop then
        safeCall(cmBackdrop, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(cmBackdrop, "SetFrameLevel", 190)
        safeCall(cmBackdrop, "Hide")
    end
    local cmRoot = getFrameByName("EAM_ContextMenuRoot", cm and cm.rootFrame)
    if cmRoot then
        safeCall(cmRoot, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(cmRoot, "SetFrameLevel", 200)
        safeCall(cmRoot, "Hide")
    end
    local cmSub = getFrameByName("EAM_ContextMenuSub", cm and cm.subFrame)
    if cmSub then
        safeCall(cmSub, "SetFrameStrata", "FULLSCREEN_DIALOG")
        safeCall(cmSub, "SetFrameLevel", 220)
        safeCall(cmSub, "Hide")
    end

    local tmm = EAM.UI and EAM.UI.TooltipMonitorMenu
    if tmm and tmm.hide then pcall(tmm.hide) end

    -- 3. Disable all HUD movers/previews AFTER restoreAllFrames so HUD services own final state
    disableAllHudModes()

    Studio.active = false
    EAM.UI.showcaseActive = false
    Studio.suppressEscClose = false

    -- 4. Refresh hit-testing on main options window or clean any orphaned side panels
    local opts = EAM.UI and EAM.UI.Options
    local mainFrame = getFrameByName("EAM_MainOptionsFrame", opts and opts.frame)
    if mainFrame and safeGet(mainFrame, "IsShown", false) == true then
        safeCall(mainFrame, "Raise")
    elseif opts and opts.closeAllSidePanels then
        pcall(opts.closeAllSidePanels)
    end

    if reason == "combat" then
        printMsg(localized("EAM_SHOWCASE_COMBAT_CLOSED", "已進入戰鬥，展示截圖攝影棚已自動收合並還原所有視窗。"))
    end
    return true, reason or "closed"
end

Studio.SCENE_ORDER = SCENE_ORDER
Studio.GUIDE_PAD = GUIDE_PAD
