--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail / Forever Dual-Flavor
Module: Services/ExecuteAlertService
檔案: Services\ExecuteAlertService.lua

理念:
- 提供零 taint 的「斬殺（目標血量 <= X%）」與「反斬殺（目標血量 >= Y%）」提醒引擎。
- 以官方 C_CurveUtil.CreateCurve() (Enum.LuaCurveType.Step) 搭配 UnitHealthPercent("target", true, curve)，
  直接把回傳值（包含戰鬥中 Secret Float）單向送入 Frame:SetAlpha(val) 與 CombatFlash，絕不在 Lua 對 Secret 做比較。
- 支援三軌呈現：獨立可移動 HUD、全螢幕呼吸框（CombatFlash）、SynergyFocus 聯動來源 targetHealth。

邊界:
- 不直接註冊 EAM_MODULE_TOGGLE_CHANGED（統一由 ModuleController 透過 Service.onModuleToggle 派送）。
- 音效僅於非 Secret 數值環境下跨門檻播放一次；Secret 狀態自動靜默避免 taint。
]]
local _, EAM = ...

EAM.Services = EAM.Services or {}

local api = EAM.API or {}
local Util = EAM.Util or {}
local ModuleController = EAM.Modules and EAM.Modules.ModuleController

local EXEC_ICON = 135358   -- Ability_Warrior_Execute
local REV_ICON = 132333    -- Ability_CriticalStrike
local PREVIEW_SECONDS = 10

local ELITE_CLASSIFICATIONS = {
    worldboss = true,
    rareelite = true,
    elite = true,
}

local Service = {
    initialized = false,
    isMoving = false,
    previewUntil = 0,
    previewGeneration = 0,
    parentFrame = nil,
    execBox = nil,
    revBox = nil,
    healthBar = nil,
    prewarmPending = false,
    cachedExecTh = nil,
    cachedRevTh = nil,
    execCurve = nil,
    revCurve = nil,
    lastSafeExecActive = false,
    lastSafeRevActive = false,
    lastEvalValid = false,
    hasDedicatedHUD = true,
}
EAM.Services.ExecuteAlertService = Service

local function inCombat()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end

local function isSafeNumber(v)
    if Util.isSafeNumber then
        return Util.isSafeNumber(v)
    end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then
        return false
    end
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isSafeBoolean(v)
    if Util.isSafeBoolean then
        return Util.isSafeBoolean(v)
    end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then
        return false
    end
    return type(v) == "boolean"
end

local function clamp(num, lo, hi, fallback)
    num = tonumber(num)
    if not isSafeNumber(num) then return fallback end
    if num < lo then return lo end
    if num > hi then return hi end
    return num
end

local function safeCall(target, methodName, ...)
    if not target then return false end
    local ok, method = pcall(function() return target[methodName] end)
    if not ok or type(method) ~= "function" then return false end
    return pcall(method, target, ...)
end

local function getNow()
    local fn = api.GetTime or _G.GetTime
    if type(fn) == "function" then
        local ok, t = pcall(fn)
        if ok and isSafeNumber(t) then return t end
    end
    return 0
end

local function localized(key, fallback)
    return (EAM.L and key and EAM.L[key]) or fallback or key
end

local function isModuleEnabled()
    if ModuleController and ModuleController.isEnabled then
        local key = EAM.Constants and EAM.Constants.MODULE_KEYS and EAM.Constants.MODULE_KEYS.executeAlert
        if key and not ModuleController.isEnabled(key) then
            return false
        end
    end
    local cfg = EAM.db and EAM.db.config
    if type(cfg) == "table" and cfg.enableExecuteAlert == false then
        return false
    end
    return true
end

function Service.getConfig()
    EAM.db = EAM.db or {}
    local ea = EAM.db.executeAlert
    if type(ea) ~= "table" then
        ea = {
            enabled = true,
            iconSize = 48,
            showHealthBar = true,
            point = "CENTER",
            x = 0,
            y = -90,
            executeLabel = "斬殺",
            reverseLabel = "反斬殺",
        }
        EAM.db.executeAlert = ea
    end
    ea.iconSize = math.floor(clamp(ea.iconSize, 28, 88, 48))
    return ea
end

local function buildSingleStepCurve(points)
    local cCurve = api.C_CurveUtil or _G.C_CurveUtil
    if not cCurve or type(cCurve.CreateCurve) ~= "function" then
        return nil
    end
    local ok, curve = pcall(cCurve.CreateCurve)
    if not ok or not curve then
        return nil
    end
    local enumCurve = (api.Enum and api.Enum.LuaCurveType) or (_G.Enum and _G.Enum.LuaCurveType)
    if enumCurve and enumCurve.Step ~= nil and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, enumCurve.Step)
    end
    if type(curve.AddPoint) == "function" then
        for i = 1, #points do
            pcall(curve.AddPoint, curve, points[i][1], points[i][2])
        end
    end
    return curve
end

function Service.buildStepCurves(execTh, revTh)
    local eTh = clamp(execTh, 0.01, 0.99, 0.20)
    local rTh = clamp(revTh, 0.01, 0.99, 0.80)
    if Service.cachedExecTh == eTh and Service.cachedRevTh == rTh and Service.execCurve and Service.revCurve then
        return Service.execCurve, Service.revCurve
    end
    local execOff = math.min(1.0, eTh + 0.0001)
    Service.execCurve = buildSingleStepCurve({ { 0.0, 1.0 }, { execOff, 0.0 } })
    Service.revCurve = buildSingleStepCurve({ { 0.0, 0.0 }, { rTh, 1.0 } })
    Service.cachedExecTh = eTh
    Service.cachedRevTh = rTh
    return Service.execCurve, Service.revCurve
end

local function isValidAttackableTarget(onlyEliteOrBoss)
    local existsFn = api.UnitExists or _G.UnitExists
    local attackFn = api.UnitCanAttack or _G.UnitCanAttack
    local deadFn = api.UnitIsDeadOrGhost or _G.UnitIsDeadOrGhost
    if type(existsFn) ~= "function" then return false end
    local okE, exists = pcall(existsFn, "target")
    if not okE or not isSafeBoolean(exists) or exists ~= true then
        return false
    end
    if type(attackFn) == "function" then
        local okA, canAtk = pcall(attackFn, "player", "target")
        if okA and isSafeBoolean(canAtk) and canAtk ~= true then
            return false
        end
    end
    if type(deadFn) == "function" then
        local okD, isDead = pcall(deadFn, "target")
        if okD and isSafeBoolean(isDead) and isDead == true then
            return false
        end
    end
    if onlyEliteOrBoss then
        local clsFn = api.UnitClassification or _G.UnitClassification
        if type(clsFn) == "function" then
            local okC, cls = pcall(clsFn, "target")
            if okC and type(cls) == "string" and not ELITE_CLASSIFICATIONS[cls] then
                return false
            end
        end
    end
    return true
end

local function evalCurveOnTarget(curve, isReverse, threshold)
    local uhp = api.UnitHealthPercent or _G.UnitHealthPercent
    if type(uhp) == "function" and curve then
        local ok, val = pcall(uhp, "target", true, curve)
        if ok and val ~= nil then
            return val, not isSafeNumber(val)
        end
    end
    local uh = api.UnitHealth or _G.UnitHealth
    local uhm = api.UnitHealthMax or _G.UnitHealthMax
    if type(uh) == "function" and type(uhm) == "function" then
        local okC, cur = pcall(uh, "target")
        local okM, mx = pcall(uhm, "target")
        if okC and okM and isSafeNumber(cur) and isSafeNumber(mx) and mx > 0 then
            local pct = cur / mx
            if isReverse then
                return (pct >= threshold) and 1 or 0, false
            end
            return (pct <= threshold) and 1 or 0, false
        end
    end
    return 0, false
end

local function createAlertBox(parent, name, iconTex, labelText, r, g, b)
    local box = api.CreateFrame("Frame", name, parent)
    box:SetSize(48, 48)
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(box)
    icon:SetTexture(iconTex)
    box.icon = icon
    local border = box:CreateTexture(nil, "OVERLAY")
    border:SetPoint("TOPLEFT", box, "TOPLEFT", -2, 2)
    border:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 2, -2)
    if border.SetColorTexture then
        pcall(border.SetColorTexture, border, r, g, b, 0.55)
    end
    box.border = border
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", box, "BOTTOM", 0, -2)
    safeCall(label, "SetJustifyH", "CENTER")
    label:SetText(labelText)
    box.label = label
    safeCall(box, "SetAlpha", 0)
    return box
end

function Service.prewarmHUDFrames()
    if Service.parentFrame then
        return true
    end
    if inCombat() then
        Service.prewarmPending = true
        return false, "combatDeferred"
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then
        return false, "uiUnavailable"
    end
    local container = api.CreateFrame("Frame", "EAM_ExecuteAlertFrame", parent)
    container:SetSize(112, 64)
    container:SetPoint("CENTER", parent, "CENTER", 0, -90)
    safeCall(container, "SetFrameStrata", "HIGH")
    safeCall(container, "SetClampedToScreen", true)
    safeCall(container, "SetMovable", true)
    Service.parentFrame = container

    local execBox = createAlertBox(container, "EAM_ExecuteAlertBox", EXEC_ICON, localized("EAM_EXECUTE_LABEL", "斬殺"), 1.0, 0.18, 0.18)
    execBox:SetPoint("LEFT", container, "LEFT", 0, 6)
    Service.execBox = execBox

    local revBox = createAlertBox(container, "EAM_ReverseExecuteAlertBox", REV_ICON, localized("EAM_REVERSE_EXECUTE_LABEL", "反斬殺"), 0.20, 0.85, 1.0)
    revBox:SetPoint("RIGHT", container, "RIGHT", 0, 6)
    Service.revBox = revBox

    local bar = api.CreateFrame("StatusBar", nil, container)
    bar:SetHeight(6)
    bar:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
    safeCall(bar, "SetStatusBarTexture", "Interface\\Buttons\\WHITE8X8")
    safeCall(bar, "SetMinMaxValues", 0, 1)
    safeCall(bar, "SetValue", 0)
    safeCall(bar, "SetStatusBarColor", 1.0, 0.25, 0.20, 0.95)
    Service.healthBar = bar

    container:Hide()
    Service.prewarmPending = false
    return true
end

function Service.evaluateForSynergy(healthMode, customThreshold)
    local cfg = EAM.db and EAM.db.config or {}
    local isReverse = (healthMode == "REVERSE_EXECUTE")
    local th = clamp(customThreshold, 0.05, 0.95, isReverse and (cfg.reverseExecuteThreshold or 0.80) or (cfg.bossExecuteThreshold or 0.20))
    local out = {
        icon = isReverse and REV_ICON or EXEC_ICON,
        label = isReverse and localized("EAM_REVERSE_EXECUTE_LABEL", "反斬殺") or localized("EAM_EXECUTE_LABEL", "斬殺"),
        active = false,
        secretAlpha = nil,
        percentSafe = 0,
        barColor = isReverse and { 0.20, 0.85, 1.00, 0.95 } or { 1.00, 0.20, 0.18, 0.95 },
        isNumericGauge = true,
    }
    if not isValidAttackableTarget(cfg.executeOnlyEliteOrBoss == true) then
        return out
    end
    local execCurve, revCurve = Service.buildStepCurves(isReverse and 0.20 or th, isReverse and th or 0.80)
    local val, isSecret = evalCurveOnTarget(isReverse and revCurve or execCurve, isReverse, th)
    if isSecret then
        out.secretAlpha = val
        out.active = true
        out.percentSafe = 1
    else
        local active = isSafeNumber(val) and val > 0.5
        out.active = active
        out.percentSafe = active and 1 or 0
    end
    return out
end

function Service.evaluateTargetHealth()
    local cfg = EAM.db and EAM.db.config or {}
    local ea = Service.getConfig()
    local cf = EAM.UI and EAM.UI.CombatFlash
    local enabled = isModuleEnabled()
    local now = getNow()
    local isPreview = Service.previewUntil > now or Service.isMoving

    if not Service.parentFrame and not inCombat() then
        Service.prewarmHUDFrames()
    elseif not Service.parentFrame then
        Service.prewarmPending = true
    end

    if Service.parentFrame and not inCombat() then
        Service.parentFrame:ClearAllPoints()
        Service.parentFrame:SetPoint(ea.point or "CENTER", _G.UIParent, ea.point or "CENTER", ea.x or 0, ea.y or -90)
    end

    if isPreview and Service.parentFrame then
        safeCall(Service.execBox, "SetAlpha", 1)
        safeCall(Service.revBox, "SetAlpha", 1)
        if Service.healthBar then
            safeCall(Service.healthBar, "SetMinMaxValues", 0, 1)
            safeCall(Service.healthBar, "SetValue", 0.5)
            Service.healthBar:Show()
        end
        Service.parentFrame:Show()
        Service.lastEvalValid = true
        return true, "preview"
    end

    if not enabled then
        if Service.parentFrame then Service.parentFrame:Hide() end
        if cf and cf.updateExecuteFlash then cf.updateExecuteFlash(0, 0, false) end
        Service.lastEvalValid = false
        return false, "moduleDisabled"
    end

    local execOn = cfg.enableBossExecute == true
    local revOn = cfg.enableReverseExecute == true
    if not execOn and not revOn then
        if Service.parentFrame then Service.parentFrame:Hide() end
        if cf and cf.updateExecuteFlash then cf.updateExecuteFlash(0, 0, false) end
        Service.lastEvalValid = false
        return true, "inactive"
    end

    if not isValidAttackableTarget(cfg.executeOnlyEliteOrBoss == true) then
        if Service.execBox then safeCall(Service.execBox, "SetAlpha", 0) end
        if Service.revBox then safeCall(Service.revBox, "SetAlpha", 0) end
        if Service.parentFrame then Service.parentFrame:Hide() end
        if cf and cf.updateExecuteFlash then cf.updateExecuteFlash(0, 0, false) end
        Service.lastSafeExecActive = false
        Service.lastSafeRevActive = false
        Service.lastEvalValid = false
        return true, "noValidTarget"
    end

    local execTh = clamp(cfg.bossExecuteThreshold, 0.01, 0.99, 0.20)
    local revTh = clamp(cfg.reverseExecuteThreshold, 0.01, 0.99, 0.80)
    local execCurve, revCurve = Service.buildStepCurves(execTh, revTh)

    local execAlpha, execSecret = 0, false
    if execOn then
        execAlpha, execSecret = evalCurveOnTarget(execCurve, false, execTh)
    end
    local revAlpha, revSecret = 0, false
    if revOn then
        revAlpha, revSecret = evalCurveOnTarget(revCurve, true, revTh)
    end

    if Service.parentFrame then
        safeCall(Service.execBox, "SetAlpha", execAlpha)
        safeCall(Service.revBox, "SetAlpha", revAlpha)
        if Service.healthBar then
            if ea.showHealthBar ~= false then
                local uhp = api.UnitHealthPercent or _G.UnitHealthPercent
                local curves = api.CurveConstants or _G.CurveConstants
                local zeroToOne = curves and curves.ZeroToOne or nil
                safeCall(Service.healthBar, "SetMinMaxValues", 0, 1)
                if type(uhp) == "function" and zeroToOne ~= nil then
                    local okP, pct = pcall(uhp, "target", true, zeroToOne)
                    if okP and pct ~= nil then
                        safeCall(Service.healthBar, "SetValue", pct)
                    end
                    pct = nil
                end
                Service.healthBar:Show()
            else
                Service.healthBar:Hide()
            end
        end
        Service.parentFrame:Show()
    end

    -- Forward directly to CombatFlash (supports Secret alpha in C-space!)
    if cf and cf.updateExecuteFlash then
        cf.updateExecuteFlash(execOn and execAlpha or 0, revOn and revAlpha or 0, true)
    end

    -- One-shot sound ONLY when non-Secret numeric!
    if not execSecret and isSafeNumber(execAlpha) then
        local active = execAlpha > 0.5
        if active and not Service.lastSafeExecActive and cfg.showSound == true then
            local ms = EAM.Services and EAM.Services.MediaService
            if ms and ms.playSound then pcall(ms.playSound, cfg.soundName or "ShayBell") end
        end
        Service.lastSafeExecActive = active
    end
    if not revSecret and isSafeNumber(revAlpha) then
        Service.lastSafeRevActive = revAlpha > 0.5
    end

    Service.lastEvalValid = true
    return true, (execSecret or revSecret) and "secretPassThrough" or "numericEvaluated"
end

function Service.refreshConfig()
    Service.cachedExecTh = nil
    Service.cachedRevTh = nil
    return Service.evaluateTargetHealth()
end

function Service.onModuleToggle(_, reason)
    Service.evaluateTargetHealth(reason)
end

function Service.triggerTestPreview(seconds)
    if inCombat() then
        return false, "combatBlocked"
    end
    local dur = clamp(seconds, 3, 60, PREVIEW_SECONDS)
    Service.previewGeneration = Service.previewGeneration + 1
    local myGen = Service.previewGeneration
    Service.previewUntil = getNow() + dur
    Service.evaluateTargetHealth()
    local timer = api.C_Timer or _G.C_Timer
    if timer and type(timer.After) == "function" then
        timer.After(dur, function()
            if Service.previewGeneration == myGen then
                Service.previewUntil = 0
                Service.evaluateTargetHealth()
            end
        end)
    end
    return true, "previewStarted"
end

function Service.setActiveAnchors(enable)
    if inCombat() then
        return false, "combatDeferred"
    end
    if not Service.prewarmHUDFrames() then
        return false, "uiUnavailable"
    end
    local p = Service.parentFrame
    Service.isMoving = enable == true
    p:SetScript("OnDragStart", nil)
    p:SetScript("OnDragStop", nil)
    p:SetScript("OnMouseUp", nil)

    if enable then
        safeCall(p, "EnableMouse", true)
        safeCall(p, "RegisterForDrag", "LeftButton")
        p:SetScript("OnDragStart", function(self) safeCall(self, "StartMoving") end)
        p:SetScript("OnDragStop", function(self)
            safeCall(self, "StopMovingOrSizing")
            if type(self.GetPoint) == "function" then
                local pt, _, _, x, y = self:GetPoint()
                local ea = Service.getConfig()
                ea.point = pt or "CENTER"
                ea.x = math.floor((tonumber(x) or 0) + 0.5)
                ea.y = math.floor((tonumber(y) or 0) + 0.5)
                local sv = EAM.Modules and EAM.Modules.SavedVariables
                if sv and sv.markRevisionChanged then sv.markRevisionChanged() end
            end
        end)
        p:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" then
                local isShift = (_G.IsShiftKeyDown and _G.IsShiftKeyDown()) == true
                if isShift and EAM.UI.ContextMenuBuilders and EAM.UI.ContextMenuBuilders.openMoverMenu then
                    EAM.UI.ContextMenuBuilders.openMoverMenu(self, "executeAlert", "executeAlert")
                    return
                end
                Service.setActiveAnchors(false)
            end
        end)
        Service.evaluateTargetHealth()
        p:Show()
    else
        safeCall(p, "EnableMouse", false)
        Service.evaluateTargetHealth()
    end
    return true, Service.isMoving
end

local function onEvent(eventName, arg1)
    if eventName == "PLAYER_REGEN_ENABLED" then
        if Service.prewarmPending then
            Service.prewarmHUDFrames()
        end
        Service.evaluateTargetHealth()
        return
    end
    if (eventName == "UNIT_HEALTH" or eventName == "UNIT_MAXHEALTH") and arg1 ~= "target" then
        return
    end
    Service.evaluateTargetHealth()
end

function Service.initialize()
    if Service.initialized then
        return true, "unchanged"
    end
    Service.initialized = true
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and type(router.register) == "function" then
        router.register("UNIT_HEALTH", onEvent)
        router.register("UNIT_MAXHEALTH", onEvent)
        router.register("PLAYER_TARGET_CHANGED", onEvent)
        router.register("PLAYER_REGEN_ENABLED", onEvent)
    end
    Service.prewarmHUDFrames()
    return true, "initialized"
end
