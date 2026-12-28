--[[
檔案: UI\CombatFlash.lua

理念:
- 實作經典進入戰鬥全螢幕紅框閃爍 (Full Screen Red Flash on Combat Enter)。
- 當玩家進入戰鬥 (PLAYER_REGEN_DISABLED) 且 showFlash 開啟時，以低血/紅光脈衝閃爍提醒。

責任:
- 監聽 PLAYER_REGEN_DISABLED 事件。
- 檢查 SavedVariables 的 showFlash 設定。
- 驅動原生 LowHealthFrame 或自建安全全螢幕漸層動畫 (EAM_CombatFlashFrame)。

邊界:
- 不干涉戰鬥中的按鈕點擊與技能施放。
- 不阻擋玩家視野（採用低延時平滑淡出與 ADD 混色）。
]]
local _, EAM = ...

EAM.UI = EAM.UI or {}

local api = EAM.API or {}
local Util = EAM.Util
local function isSafeNumber(v)
    if Util and Util.isSafeNumber then
        return Util.isSafeNumber(v)
    end
    return type(v) == "number" and not (Util and Util.isSecretValue and Util.isSecretValue(v))
end

local CombatFlash = {
    frame = nil,
    animGroup = nil,
    spiritFrame = nil,
    spiritAnimGroup = nil,
    spiritGlowFrame = nil,
    isGlowActive = false,
}
EAM.UI.CombatFlash = CombatFlash

local function createSpiritFlashFrame()
    if CombatFlash.spiritFrame then
        return CombatFlash.spiritFrame
    end

    local parent = _G.UIParent
    if not parent then return nil end

    local frame = api.CreateFrame and api.CreateFrame("Frame", "EAM_SpiritActiveFlashFrame", parent)
    if not frame then return nil end

    frame:SetAllPoints(parent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(false)
    frame:Hide()

    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    local texPath = "Interface\\FullScreenTextures\\LowHealth"
    texture:SetTexture(texPath)
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(0.15, 0.65, 1.00, 0.80)
    frame.texture = texture

    if frame.CreateAnimationGroup then
        local ag = frame:CreateAnimationGroup()
        local a1 = ag:CreateAnimation("Alpha")
        a1:SetFromAlpha(0)
        a1:SetToAlpha(0.80)
        a1:SetDuration(0.15)
        a1:SetOrder(1)

        local a2 = ag:CreateAnimation("Alpha")
        a2:SetFromAlpha(0.80)
        a2:SetToAlpha(0)
        a2:SetDuration(0.70)
        a2:SetOrder(2)

        ag:SetScript("OnFinished", function()
            frame:Hide()
        end)
        CombatFlash.spiritAnimGroup = ag
    end

    CombatFlash.spiritFrame = frame
    return frame
end

function CombatFlash.triggerSpiritActive()
    local frame = createSpiritFlashFrame()
    if frame then
        frame:Show()
        if CombatFlash.spiritAnimGroup then
            CombatFlash.spiritAnimGroup:Stop()
            CombatFlash.spiritAnimGroup:Play()
        else
            frame:SetAlpha(0.80)
            if _G.C_Timer and _G.C_Timer.After then
                _G.C_Timer.After(0.7, function()
                    if frame then frame:Hide() end
                end)
            else
                frame:Hide()
            end
        end
        return true, "spiritCustom"
    end
    return false, "unavailable"
end

local function createSpiritActiveGlowFrame()
    if CombatFlash.spiritGlowFrame then
        return CombatFlash.spiritGlowFrame
    end

    local parent = _G.UIParent
    if not parent then return nil end

    local frame = api.CreateFrame and api.CreateFrame("Frame", "EAM_SpiritActiveGlowFrame", parent)
    if not frame then return nil end

    frame:SetAllPoints(parent)
    frame:SetFrameStrata("BACKGROUND")
    frame:EnableMouse(false)
    frame:Hide()

    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    local texPath = "Interface\\FullScreenTextures\\LowHealth"
    texture:SetTexture(texPath)
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(0.15, 0.65, 1.00, 0.35)
    frame.texture = texture

    if frame.CreateAnimationGroup then
        local inAg = frame:CreateAnimationGroup()
        local inA = inAg:CreateAnimation("Alpha")
        inA:SetFromAlpha(0)
        inA:SetToAlpha(0.35)
        inA:SetDuration(0.40)
        inAg:SetScript("OnFinished", function()
            frame:SetAlpha(0.35)
        end)
        frame.fadeInGroup = inAg

        local outAg = frame:CreateAnimationGroup()
        local outA = outAg:CreateAnimation("Alpha")
        outA:SetFromAlpha(0.35)
        outA:SetToAlpha(0)
        outA:SetDuration(0.30)
        outAg:SetScript("OnFinished", function()
            frame:SetAlpha(0)
            frame:Hide()
        end)
        frame.fadeOutGroup = outAg
    end

    CombatFlash.spiritGlowFrame = frame
    return frame
end

function CombatFlash.setSpiritActiveGlow(active)
    local isAct = (active == true)
    if CombatFlash.isGlowActive == isAct and CombatFlash.spiritGlowFrame and CombatFlash.spiritGlowFrame:IsShown() == isAct then
        return true, isAct and "active" or "inactive"
    end
    CombatFlash.isGlowActive = isAct

    local frame = createSpiritActiveGlowFrame()
    if not frame then return false, "unavailable" end

    if isAct then
        frame:Show()
        if frame.fadeOutGroup then frame.fadeOutGroup:Stop() end
        if frame.fadeInGroup then
            frame.fadeInGroup:Stop()
            frame.fadeInGroup:Play()
        else
            frame:SetAlpha(0.35)
        end
        return true, "glowActive"
    else
        if frame:IsShown() then
            if frame.fadeInGroup then frame.fadeInGroup:Stop() end
            if frame.fadeOutGroup then
                frame.fadeOutGroup:Stop()
                frame.fadeOutGroup:Play()
            else
                frame:SetAlpha(0)
                frame:Hide()
            end
        end
        return true, "glowInactive"
    end
end

local function createFlashFrame()
    if CombatFlash.frame then
        return CombatFlash.frame
    end

    local parent = _G.UIParent
    if not parent then return nil end

    local frame = api.CreateFrame and api.CreateFrame("Frame", "EAM_CombatFlashFrame", parent)
    if not frame then return nil end

    frame:SetAllPoints(parent)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(false)
    frame:Hide()

    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    local texPath = "Interface\\FullScreenTextures\\LowHealth"
    texture:SetTexture(texPath)
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(1, 0.1, 0.1, 0.85)
    frame.texture = texture

    if frame.CreateAnimationGroup then
        local ag = frame:CreateAnimationGroup()
        local a1 = ag:CreateAnimation("Alpha")
        a1:SetFromAlpha(0)
        a1:SetToAlpha(0.85)
        a1:SetDuration(0.15)
        a1:SetOrder(1)

        local a2 = ag:CreateAnimation("Alpha")
        a2:SetFromAlpha(0.85)
        a2:SetToAlpha(0)
        a2:SetDuration(0.65)
        a2:SetOrder(2)

        ag:SetScript("OnFinished", function()
            frame:Hide()
        end)
        CombatFlash.animGroup = ag
    end

    CombatFlash.frame = frame
    return frame
end

function CombatFlash.trigger()
    local lhf = _G.LowHealthFrame
    local uiFadeIn = _G.UIFrameFadeIn
    local uiFadeOut = _G.UIFrameFadeOut
    if lhf and type(uiFadeIn) == "function" and type(uiFadeOut) == "function" then
        local ok = pcall(function()
            uiFadeIn(lhf, 0.15, 0, 1)
            uiFadeOut(lhf, 0.65, 1, 0)
        end)
        if ok then
            return true, "blizzard"
        end
    end

    local frame = createFlashFrame()
    if frame then
        frame:Show()
        if CombatFlash.animGroup then
            CombatFlash.animGroup:Stop()
            CombatFlash.animGroup:Play()
        elseif type(uiFadeIn) == "function" and type(uiFadeOut) == "function" then
            uiFadeIn(frame, 0.15, 0, 0.85)
            uiFadeOut(frame, 0.65, 0.85, 0)
        else
            frame:SetAlpha(0.85)
            if C_Timer and C_Timer.After then
                C_Timer.After(0.6, function()
                    if frame then frame:Hide() end
                end)
            else
                frame:Hide()
            end
        end
        return true, "custom"
    end
    return false, "unavailable"
end

local function onCombatEnter()
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    local config = saved and type(saved.get) == "function" and saved.get()
    local showFlash = config and config.general and config.general.showFlash
    if showFlash == nil and config and config.config then
        showFlash = config.config.showFlash
    end
    if showFlash == nil then
        showFlash = true
    end

    if showFlash then
        CombatFlash.trigger()
    end
end

local function buildLowHealthCurve(threshold)
    local th = threshold or 0.35
    local cCurveUtil = api.C_CurveUtil or _G.C_CurveUtil
    if not cCurveUtil or type(cCurveUtil.CreateCurve) ~= "function" then
        return nil
    end
    local ok, curve = pcall(cCurveUtil.CreateCurve)
    if not ok or not curve or type(curve.AddPoint) ~= "function" then
        return nil
    end
    local curveType = api.LuaCurveType or (_G.Enum and _G.Enum.LuaCurveType)
    if curveType and curveType.Linear and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, curveType.Linear)
    end
    pcall(curve.AddPoint, curve, 0.0, 0.95)
    pcall(curve.AddPoint, curve, th * 0.5, 0.65)
    pcall(curve.AddPoint, curve, th, 0.20)
    pcall(curve.AddPoint, curve, th + 0.001, 0.0)
    pcall(curve.AddPoint, curve, 1.0, 0.0)
    return curve
end

function CombatFlash.getLowHealthFrame()
    if CombatFlash.lowHealthFrame then
        return CombatFlash.lowHealthFrame
    end
    local parent = _G.UIParent
    if not parent then return nil end

    local frame = api.CreateFrame and api.CreateFrame("Frame", "EAM_LowHealthWarningFrame", parent)
    if not frame then return nil end

    frame:SetAllPoints(parent)
    frame:SetFrameStrata("BACKGROUND")
    frame:EnableMouse(false)
    frame:Hide()

    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    texture:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(1, 0.05, 0.05, 1)
    frame.texture = texture

    CombatFlash.lowHealthFrame = frame
    return frame
end

local function onHealthUpdate(unit)
    if unit and unit ~= "player" then return end
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    local cfg = saved and type(saved.get) == "function" and saved.get()
    local config = cfg and (cfg.config or cfg)
    if not config or config.lowHealthFlash == false then
        if CombatFlash.lowHealthFrame and CombatFlash.lowHealthFrame:IsShown() then
            CombatFlash.lowHealthFrame:Hide()
        end
        return
    end

    local th = config.lowHealthThreshold or 0.35
    if not CombatFlash.healthCurve or CombatFlash.cachedThreshold ~= th then
        CombatFlash.healthCurve = buildLowHealthCurve(th)
        CombatFlash.cachedThreshold = th
    end

    local alpha = 0
    local isSecretAlpha = false
    if _G.UnitHealthPercent and CombatFlash.healthCurve then
        local ok, val = pcall(_G.UnitHealthPercent, "player", true, CombatFlash.healthCurve)
        if ok and val ~= nil then
            alpha = val
            isSecretAlpha = not isSafeNumber(val)
        end
    elseif _G.UnitHealth and _G.UnitHealthMax then
        local cur = _G.UnitHealth("player")
        local maxH = _G.UnitHealthMax("player")
        if isSafeNumber(cur) and isSafeNumber(maxH) and maxH > 0 then
            local pct = cur / maxH
            if CombatFlash.healthCurve then
                alpha = CombatFlash.healthCurve:Evaluate(pct)
            elseif pct <= th then
                alpha = (1 - (pct / th)) * 0.8 + 0.15
            end
        end
    end

    local frame = CombatFlash.getLowHealthFrame()
    if not frame then return end

    if isSecretAlpha then
        -- Secret float: pass straight to C-level SetAlpha (AllowedWhenTainted), never branch in Lua!
        frame:Show()
        pcall(frame.SetAlpha, frame, alpha)
    elseif isSafeNumber(alpha) and alpha > 0.05 then
        frame:Show()
        frame:SetAlpha(math.min(alpha, 0.95))
    else
        frame:Hide()
    end
end

local function createTargetFlashFrame(name, r, g, b)
    local parent = _G.UIParent
    if not parent or not api.CreateFrame then return nil end
    local frame = api.CreateFrame("Frame", name, parent)
    if not frame then return nil end
    frame:SetAllPoints(parent)
    frame:SetFrameStrata("BACKGROUND")
    frame:EnableMouse(false)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    texture:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    texture:SetBlendMode("ADD")
    texture:SetVertexColor(r, g, b, 0.85)
    frame.texture = texture
    frame:SetAlpha(0)
    frame:Hide()
    return frame
end

function CombatFlash.updateExecuteFlash(execAlpha, revAlpha, hasValidTarget)
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    local cfg = saved and type(saved.get) == "function" and saved.get()
    local config = (cfg and (cfg.config or cfg)) or (EAM.db and EAM.db.config) or {}

    local wantExec = hasValidTarget == true and config.executeFlash == true
    if wantExec then
        CombatFlash.executeFlashFrame = CombatFlash.executeFlashFrame or createTargetFlashFrame("EAM_ExecuteFlashFrame", 1.00, 0.22, 0.10)
        if CombatFlash.executeFlashFrame then
            CombatFlash.executeFlashFrame:Show()
            pcall(CombatFlash.executeFlashFrame.SetAlpha, CombatFlash.executeFlashFrame, execAlpha or 0)
        end
    elseif CombatFlash.executeFlashFrame then
        CombatFlash.executeFlashFrame:SetAlpha(0)
        CombatFlash.executeFlashFrame:Hide()
    end

    local wantRev = hasValidTarget == true and config.reverseExecuteFlash == true
    if wantRev then
        CombatFlash.reverseExecuteFlashFrame = CombatFlash.reverseExecuteFlashFrame or createTargetFlashFrame("EAM_ReverseExecuteFlashFrame", 0.20, 0.82, 1.00)
        if CombatFlash.reverseExecuteFlashFrame then
            CombatFlash.reverseExecuteFlashFrame:Show()
            pcall(CombatFlash.reverseExecuteFlashFrame.SetAlpha, CombatFlash.reverseExecuteFlashFrame, revAlpha or 0)
        end
    elseif CombatFlash.reverseExecuteFlashFrame then
        CombatFlash.reverseExecuteFlashFrame:SetAlpha(0)
        CombatFlash.reverseExecuteFlashFrame:Hide()
    end
end

local function onCombatLeave()
    if CombatFlash.lowHealthFrame and CombatFlash.lowHealthFrame:IsShown() then
        CombatFlash.lowHealthFrame:Hide()
    end
end

CombatFlash.onCombatEnter = onCombatEnter
CombatFlash.onCombatLeave = onCombatLeave
CombatFlash.onHealthUpdate = onHealthUpdate

local router = EAM.Modules and EAM.Modules.EventRouter
if router and type(router.register) == "function" then
    router.register("PLAYER_REGEN_DISABLED", onCombatEnter)
    router.register("PLAYER_REGEN_ENABLED", onCombatLeave)
    router.register("UNIT_HEALTH", onHealthUpdate)
    router.register("UNIT_MAXHEALTH", onHealthUpdate)
end
