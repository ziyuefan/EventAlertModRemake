--[[ EAM_FILE_COMMENTARY
Module: UI/NativeAuraRenderer

責任:
- 為每條 Native Aura rule 建立 initializeFrame callback。
- 僅在 Blizzard 允許的初始化窗口建立、定位並綁定 AuraButton 子元件。

禁止事項:
- AuraButton 註冊完成後不得再改其子元件、錨點、大小或綁定。
- 不讀 AuraData、不讀 FontString 文字、不以 OnShow/OnHide 推導事實、不建立 OnUpdate。
]]

local _, EAM = ...
local api = EAM.API
local Util = EAM.Util
local TextPlacement = EAM.UI.TextPlacement
local AlertBorderStyles = EAM.UI.AlertBorderStyles

local NativeAuraRenderer = {
    initializedButtonCount = 0,
    textLayoutApplyCount = 0,
    nativeBorderCapabilityCount = 0,
    dualCountdownButtonCount = 0,
    nativePandemicRegionCapabilityCount = 0,
    pandemicRegionBoundCount = 0,
    nativePandemicAnimationCapabilityCount = 0,
    pandemicAnimationBoundCount = 0,
    nativeDispelTextureBoundCount = 0,
    nativeApplicationBarCapabilityCount = 0,
    applicationBarBoundCount = 0,
    nativeDurationBarCapabilityCount = 0,
    durationBarBoundCount = 0,
    buttons = setmetatable({}, { __mode = "k" }),
}

local buttonCustomNames = setmetatable({}, { __mode = "k" })
local buttonHooked = setmetatable({}, { __mode = "k" })

EAM.UI = EAM.UI or {}
EAM.UI.NativeAuraRenderer = NativeAuraRenderer

local function hasButtonMethod(button, methodName)
    if not button then return false end
    local ok, method = pcall(function() return button[methodName] end)
    return ok and type(method) == "function"
end

local function safePositive(value, fallback)
    if EAM.Util.isSafePositiveNumber(value) then
        return value
    end
    return fallback
end

local function safeAlpha(value)
    if not EAM.Util.isSafeNumber(value) then
        return 0.5
    end
    if value < 0 then
        return 0
    elseif value > 1 then
        return 1
    end
    return value
end

local function safeColorRGB(color, defR, defG, defB)
    local fallbackR = defR or 0
    local fallbackG = defG or 0
    local fallbackB = defB or 0
    if type(color) ~= "table" then
        return fallbackR, fallbackG, fallbackB
    end
    local r = tonumber(color.r)
    local g = tonumber(color.g)
    local b = tonumber(color.b)
    if not EAM.Util.isSafeNumber(r) or not EAM.Util.isSafeNumber(g) or not EAM.Util.isSafeNumber(b) then
        return fallbackR, fallbackG, fallbackB
    end
    r = math.min(1, math.max(0, r))
    g = math.min(1, math.max(0, g))
    b = math.min(1, math.max(0, b))
    return r, g, b
end

local function snapshotStyle(rule)
    local config = EAM.db and EAM.db.config or nil
    local ruleStyle = rule and rule.style or nil
    local globalShowName = not config or config.showSpellName ~= false
    local globalShowCasterName = config and config.showCasterName == true or false
    local globalShowCountdown = not config or config.showTimeVal ~= false
    local showCountdown = globalShowCountdown
    if ruleStyle and ruleStyle.showCountdown ~= nil then
        showCountdown = ruleStyle.showCountdown == true
    end
    local showName = globalShowName
    if ruleStyle and ruleStyle.showName ~= nil then
        showName = ruleStyle.showName == true
    end
    local showCasterName = globalShowCasterName
    if ruleStyle and ruleStyle.showCasterName ~= nil then
        showCasterName = ruleStyle.showCasterName == true
    end
    local showStacks = true
    if ruleStyle and ruleStyle.showStacks ~= nil then
        showStacks = ruleStyle.showStacks == true
    end
    local showApplicationBar = false
    if config and config.showApplicationBar ~= nil then
        showApplicationBar = config.showApplicationBar == true
    elseif config and config.auraStackBar ~= nil then
        showApplicationBar = config.auraStackBar == true
    end
    if ruleStyle and ruleStyle.showApplicationBar ~= nil then
        showApplicationBar = ruleStyle.showApplicationBar == true
    end
    local applicationBarMax = (ruleStyle and ruleStyle.applicationBarMax)
        or (config and config.applicationBarMax)
        or 5
    local applicationBarMin = (ruleStyle and ruleStyle.applicationBarMin)
        or (config and config.applicationBarMin)
        or (config and config.minApplications)
        or 1
    local showDurationBar = false
    if config and config.showDurationBar ~= nil then
        showDurationBar = config.showDurationBar == true
    end
    if ruleStyle and ruleStyle.showDurationBar ~= nil then
        showDurationBar = ruleStyle.showDurationBar == true
    end
    local hideOutsideCombat = false
    if config and config.hideAuraOutsideCombat ~= nil then
        hideOutsideCombat = config.hideAuraOutsideCombat == true
    end
    if ruleStyle and ruleStyle.hideOutsideCombat ~= nil then
        hideOutsideCombat = ruleStyle.hideOutsideCombat == true
    end
    local showAuraSwipe = (not config or config.showAuraCooldownSwipe ~= false)
        and (not config or config.cooldownShadow ~= false)
    local swipeR, swipeG, swipeB = safeColorRGB(config and config.cooldownSwipeColor)
    local edgeR, edgeG, edgeB = safeColorRGB(config and config.cooldownEdgeColor, 1.0, 0.82, 0.0)
    return {
        iconSize = safePositive(config and config.iconSize, 40),
        nameFontSize = TextPlacement.getFontSize(config, "spellName"),
        fontFamily = TextPlacement.getFontFamily(config),
        timerFontSize = TextPlacement.getFontSize(config, "timer"),
        applicationsFontSize = TextPlacement.getFontSize(config, "applications"),
        timerPlacement = TextPlacement.getPlacement(config, "timer"),
        applicationsPlacement = TextPlacement.getPlacement(config, "applications"),
        namePlacement = TextPlacement.getPlacement(config, "spellName") or "OUTSIDE_BOTTOM",
        timerColor = TextPlacement.getColor(config, "timer"),
        applicationsColor = TextPlacement.getColor(config, "applications"),
        nameColor = TextPlacement.getColor(config, "spellName"),
        showAuraSwipe = showAuraSwipe,
        swipeAlpha = safeAlpha(config and config.cooldownSwipeAlpha),
        swipeColor = { r = swipeR, g = swipeG, b = swipeB },
        showCooldownEdge = (config and config.showCooldownEdge == true) or false,
        edgeColor = { r = edgeR, g = edgeG, b = edgeB },
        borderStyleKey = AlertBorderStyles.resolveAura(rule and rule.unit or nil, rule and rule.filterString or nil),
        showBorder = not config or config.showBorder ~= false,
        dualCountdownProbe = config and config.nativeAuraDualCountdownProbe == true or false,
        showCountdown = showCountdown,
        showStacks = showStacks,
        showName = showName,
        showCasterName = showCasterName,
        showApplicationBar = showApplicationBar,
        applicationBarMax = applicationBarMax,
        applicationBarMin = applicationBarMin,
        showDurationBar = showDurationBar,
        hideOutsideCombat = hideOutsideCombat,
        showPandemic = ruleStyle and ruleStyle.showPandemic == true or false,
        dispelMode = ruleStyle and ruleStyle.dispelMode or nil,
        dispelShowAlways = ruleStyle and ruleStyle.dispelShowAlways == true or false,
        dispelStealableFilter = ruleStyle and ruleStyle.dispelStealableFilter or nil,
        dispelStyle = ruleStyle and ruleStyle.dispelStyle or nil,
        customName = ruleStyle and ruleStyle.customName or nil,
        customIcon = ruleStyle and ruleStyle.customIcon or nil,
    }
end

local function getDispelOptions(style)
    local options = {
        showAlways = style.dispelShowAlways == true or style.dispelMode == "ALWAYS",
        showWhenHarmful = false,
        showWhenHelpful = false,
        showWithoutDispelType = false,
    }
    local mode = style.dispelMode
    if not options.showAlways then
        if mode == "HARMFUL" then
            options.showWhenHarmful = true
        elseif mode == "HELPFUL" then
            options.showWhenHelpful = true
        elseif mode == "ANY_DISPEL" then
            options.showWhenHarmful = true
            options.showWhenHelpful = true
        elseif mode == "NO_DISPEL" then
            options.showWithoutDispelType = true
        elseif mode == "STEALABLE" or mode == "NOT_STEALABLE" then
            options.showWhenHelpful = true
        else
            return nil
        end
    end

    local filterEnum = api.CustomAuraButtonDispelTypeStealableFilter or (_G.Enum and _G.Enum.CustomAuraButtonDispelTypeStealableFilter) or nil
    if filterEnum then
        if mode == "STEALABLE" then
            options.stealableFilter = filterEnum.Stealable
        elseif mode == "NOT_STEALABLE" then
            options.stealableFilter = filterEnum.NotStealable
        elseif style.dispelStealableFilter == "STEALABLE" then
            options.stealableFilter = filterEnum.Stealable
        elseif style.dispelStealableFilter == "NOT_STEALABLE" then
            options.stealableFilter = filterEnum.NotStealable
        end
    end

    local styleEnum = api.CustomAuraButtonDispelTypeTextureStyle or (_G.Enum and _G.Enum.CustomAuraButtonDispelTypeTextureStyle) or nil
    if styleEnum then
        local styleKey = style.dispelStyle
        if styleKey == "BORDER" then
            options.style = styleEnum.Border
        elseif styleKey == "ICON" then
            options.style = styleEnum.Icon
        elseif styleKey == "PRESERVE_ASSET" then
            options.style = styleEnum.PreserveAsset
        elseif styleKey == "CUSTOM_ASSET" then
            options.style = styleEnum.CustomAsset
        else
            options.style = styleEnum.BorderWithIcon
        end
    end
    return options
end

local function bindPandemicRegion(auraButton, style)
    local hasAPI = type(auraButton.AddPandemicRegion) == "function"
        and type(auraButton.RemovePandemicRegion) == "function"
        and type(auraButton.ClearPandemicRegions) == "function"
    if hasAPI then
        NativeAuraRenderer.nativePandemicRegionCapabilityCount =
            NativeAuraRenderer.nativePandemicRegionCapabilityCount + 1
    end
    if not style.showPandemic or not hasAPI then
        return false
    end

    -- 12.1.5 Guard: AddPandemicRegion throws if the same region is added multiple times
    if rawget(auraButton, "eamPandemicRegion") then
        return true
    end

    local region = auraButton:CreateTexture(nil, "OVERLAY")
    region:SetAllPoints(auraButton)
    if type(region.SetColorTexture) == "function" then
        region:SetColorTexture(1, 0.72, 0.12, 0.85)
    end
    local ok = pcall(auraButton.AddPandemicRegion, auraButton, region)
    if ok then
        auraButton.eamPandemicRegion = region
        NativeAuraRenderer.pandemicRegionBoundCount =
            NativeAuraRenderer.pandemicRegionBoundCount + 1
        return true
    end
    return false
end

local function bindDispelTypeTexture(auraButton, style)
    local hasAPI = type(auraButton.AddDispelTypeTexture) == "function"
        and type(auraButton.RemoveDispelTypeTexture) == "function"
        and type(auraButton.ClearDispelTypeTextures) == "function"
    if hasAPI then
        NativeAuraRenderer.nativeBorderCapabilityCount =
            NativeAuraRenderer.nativeBorderCapabilityCount + 1
    end
    local options = getDispelOptions(style)
    if not hasAPI or not options then
        return false
    end
    -- 全域「取消圖示類型外框」或該分類關閉時，Blizzard 原生驅散類型外框也一併停用。
    if style.showBorder == false or not AlertBorderStyles.getColor(style.borderStyleKey) then
        return false
    end

    -- 12.1.5 Guard: AddDispelTypeTexture throws if the same region/texture is added multiple times
    if rawget(auraButton, "eamDispelTexture") then
        return true
    end

    local texture = auraButton:CreateTexture(nil, "OVERLAY")
    texture:SetAllPoints(auraButton)
    local ok = pcall(auraButton.AddDispelTypeTexture, auraButton, texture, options)
    if ok then
        auraButton.eamDispelTexture = texture
        NativeAuraRenderer.nativeDispelTextureBoundCount =
            NativeAuraRenderer.nativeDispelTextureBoundCount + 1
        return true
    end
    return false
end

local function bindPandemicAnimations(auraButton, style)
    local hasActive = type(auraButton.AddPandemicActiveAnimation) == "function"
    local hasEnter = type(auraButton.AddPandemicEnterAnimation) == "function"
    local hasLeave = type(auraButton.AddPandemicLeaveAnimation) == "function"

    if hasActive or hasEnter or hasLeave then
        NativeAuraRenderer.nativePandemicAnimationCapabilityCount =
            NativeAuraRenderer.nativePandemicAnimationCapabilityCount + 1
    end

    if not style.showPandemic or (not hasActive and not hasEnter and not hasLeave) then
        return false
    end

    if rawget(auraButton, "eamPandemicAnimBound") then
        return true
    end

    if type(auraButton.CreateAnimationGroup) == "function" then
        if hasActive and not rawget(auraButton, "eamPandemicActiveAnim") then
            local activeAnim = auraButton:CreateAnimationGroup()
            if type(activeAnim.SetLooping) == "function" then
                activeAnim:SetLooping("BOUNCE")
            end
            local alpha = activeAnim:CreateAnimation("Alpha")
            if alpha then
                if type(alpha.SetFromAlpha) == "function" then alpha:SetFromAlpha(1.0) end
                if type(alpha.SetToAlpha) == "function" then alpha:SetToAlpha(0.65) end
                if type(alpha.SetDuration) == "function" then alpha:SetDuration(0.6) end
                if type(alpha.SetSmoothing) == "function" then alpha:SetSmoothing("IN_OUT") end
            end
            local scale = activeAnim:CreateAnimation("Scale")
            if scale then
                if type(scale.SetScale) == "function" then scale:SetScale(1.04, 1.04) end
                if type(scale.SetDuration) == "function" then scale:SetDuration(0.6) end
                if type(scale.SetSmoothing) == "function" then scale:SetSmoothing("IN_OUT") end
            end
            local ok = pcall(auraButton.AddPandemicActiveAnimation, auraButton, activeAnim)
            if ok then
                auraButton.eamPandemicActiveAnim = activeAnim
            end
        end

        if hasEnter and not rawget(auraButton, "eamPandemicEnterAnim") then
            local enterAnim = auraButton:CreateAnimationGroup()
            local scale = enterAnim:CreateAnimation("Scale")
            if scale then
                if type(scale.SetScale) == "function" then scale:SetScale(1.15, 1.15) end
                if type(scale.SetDuration) == "function" then scale:SetDuration(0.15) end
                if type(scale.SetSmoothing) == "function" then scale:SetSmoothing("OUT") end
            end
            local ok = pcall(auraButton.AddPandemicEnterAnimation, auraButton, enterAnim)
            if ok then
                auraButton.eamPandemicEnterAnim = enterAnim
            end
        end

        if hasLeave and not rawget(auraButton, "eamPandemicLeaveAnim") then
            local leaveAnim = auraButton:CreateAnimationGroup()
            local scale = leaveAnim:CreateAnimation("Scale")
            if scale then
                if type(scale.SetScale) == "function" then scale:SetScale(1.0, 1.0) end
                if type(scale.SetDuration) == "function" then scale:SetDuration(0.15) end
                if type(scale.SetSmoothing) == "function" then scale:SetSmoothing("IN") end
            end
            local ok = pcall(auraButton.AddPandemicLeaveAnimation, auraButton, leaveAnim)
            if ok then
                auraButton.eamPandemicLeaveAnim = leaveAnim
            end
        end

        auraButton.eamPandemicAnimBound = true
        NativeAuraRenderer.pandemicAnimationBoundCount =
            NativeAuraRenderer.pandemicAnimationBoundCount + 1
        return true
    end
    return false
end

local function bindLifecycleAnimations(auraButton, style)
    local hasShown = hasButtonMethod(auraButton, "AddAuraShownAnimation")
    local hasAssigned = hasButtonMethod(auraButton, "AddAuraAssignedAnimation")
    if not hasShown and not hasAssigned then
        return false
    end

    if rawget(auraButton, "eamLifecycleAnimBound") then
        return true
    end

    if type(auraButton.CreateAnimationGroup) == "function" then
        if hasShown and not rawget(auraButton, "eamAuraShownAnim") then
            local shownAnim = auraButton:CreateAnimationGroup()
            local alpha = shownAnim:CreateAnimation("Alpha")
            if alpha then
                if type(alpha.SetFromAlpha) == "function" then alpha:SetFromAlpha(0.2) end
                if type(alpha.SetToAlpha) == "function" then alpha:SetToAlpha(1.0) end
                if type(alpha.SetDuration) == "function" then alpha:SetDuration(0.12) end
                if type(alpha.SetSmoothing) == "function" then alpha:SetSmoothing("OUT") end
            end
            local ok = pcall(auraButton.AddAuraShownAnimation, auraButton, shownAnim)
            if ok then
                auraButton.eamAuraShownAnim = shownAnim
            end
        end

        if hasAssigned and not rawget(auraButton, "eamAuraAssignedAnim") then
            local assignAnim = auraButton:CreateAnimationGroup()
            local scale = assignAnim:CreateAnimation("Scale")
            if scale then
                if type(scale.SetScale) == "function" then scale:SetScale(1.08, 1.08) end
                if type(scale.SetDuration) == "function" then scale:SetDuration(0.1) end
                if type(scale.SetSmoothing) == "function" then scale:SetSmoothing("OUT") end
            end
            local ok = pcall(auraButton.AddAuraAssignedAnimation, auraButton, assignAnim)
            if ok then
                auraButton.eamAuraAssignedAnim = assignAnim
            end
        end

        auraButton.eamLifecycleAnimBound = true
        return true
    end
    return false
end

local function bindApplicationBar(auraButton, style)
    local hasAPI = hasButtonMethod(auraButton, "SetApplicationBar")
    if hasAPI then
        NativeAuraRenderer.nativeApplicationBarCapabilityCount =
            NativeAuraRenderer.nativeApplicationBarCapabilityCount + 1
    end
    if not style.showApplicationBar or not hasAPI then
        return false
    end
    if rawget(auraButton, "eamApplicationBar") then
        return true
    end

    local bar = api.CreateFrame("StatusBar", nil, auraButton)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", auraButton, "TOPLEFT", 0, 1)
    bar:SetPoint("BOTTOMRIGHT", auraButton, "TOPRIGHT", 0, 1)
    bar:SetHeight(4)
    if Util.snapToPixels then
        Util.snapToPixels(bar)
    end
    if type(bar.SetStatusBarTexture) == "function" then
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    end
    local maxVal = tonumber(style.applicationBarMax) or 5
    local minVal = tonumber(style.applicationBarMin) or 1
    if type(bar.SetMinMaxValues) == "function" then
        bar:SetMinMaxValues(0, maxVal)
    end

    local interpEnum = (_G.Enum and _G.Enum.StatusBarInterpolation and _G.Enum.StatusBarInterpolation.ExponentialEaseOut)
        or (api and api.StatusBarInterpolation and api.StatusBarInterpolation.ExponentialEaseOut)
        or nil
    if interpEnum and type(bar.SetInterpolation) == "function" then
        pcall(bar.SetInterpolation, bar, interpEnum)
    end

    local options = {
        maxApplications = maxVal,
        minApplications = minVal,
        interpolation = interpEnum,
    }
    local ok = pcall(auraButton.SetApplicationBar, auraButton, bar, options)
    if not ok then
        ok = pcall(auraButton.SetApplicationBar, auraButton, bar)
    end
    if ok then
        auraButton.eamApplicationBar = bar
        NativeAuraRenderer.applicationBarBoundCount =
            NativeAuraRenderer.applicationBarBoundCount + 1
        return true
    end
    return false
end

local function bindDurationBar(auraButton, style)
    local hasAPI = hasButtonMethod(auraButton, "SetDurationBar")
    if hasAPI then
        NativeAuraRenderer.nativeDurationBarCapabilityCount =
            NativeAuraRenderer.nativeDurationBarCapabilityCount + 1
    end
    if not style.showDurationBar or not hasAPI then
        return false
    end
    if rawget(auraButton, "eamDurationBar") then
        return true
    end

    local bar = api.CreateFrame("StatusBar", nil, auraButton)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", auraButton, "BOTTOMLEFT", 0, -1)
    bar:SetPoint("TOPRIGHT", auraButton, "BOTTOMRIGHT", 0, -1)
    bar:SetHeight(4)
    if Util.snapToPixels then
        Util.snapToPixels(bar)
    end
    if type(bar.SetStatusBarTexture) == "function" then
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    end

    local ok = pcall(auraButton.SetDurationBar, auraButton, bar)
    if ok then
        auraButton.eamDurationBar = bar
        NativeAuraRenderer.durationBarBoundCount =
            NativeAuraRenderer.durationBarBoundCount + 1
        return true
    end
    return false
end

local function safeRemovePandemicRegion(auraButton)
    local region = rawget(auraButton, "eamPandemicRegion")
    if not region then return false end
    local ok = false
    if type(auraButton.RemovePandemicRegion) == "function" then
        -- 12.1.5 accepts region object reference
        ok = pcall(auraButton.RemovePandemicRegion, auraButton, region)
    end
    if not ok and type(auraButton.ClearPandemicRegions) == "function" then
        pcall(auraButton.ClearPandemicRegions, auraButton)
    end
    auraButton.eamPandemicRegion = nil
    return true
end

local function safeRemoveDispelTypeTexture(auraButton)
    local texture = rawget(auraButton, "eamDispelTexture")
    if not texture then return false end
    local ok = false
    if type(auraButton.RemoveDispelTypeTexture) == "function" then
        -- 12.1.5 accepts texture object reference
        ok = pcall(auraButton.RemoveDispelTypeTexture, auraButton, texture)
    end
    if not ok and type(auraButton.ClearDispelTypeTextures) == "function" then
        pcall(auraButton.ClearDispelTypeTextures, auraButton)
    end
    auraButton.eamDispelTexture = nil
    return true
end

NativeAuraRenderer.removePandemicRegion = safeRemovePandemicRegion
NativeAuraRenderer.removeDispelTypeTexture = safeRemoveDispelTypeTexture

local function applySlotAnchor(auraButton, container, slotIndex, layout)
    if not slotIndex then
        return
    end
    local width = layout and layout.elementWidth or 40
    local spacing = layout and layout.elementSpacing or 6
    auraButton:ClearAllPoints()
    auraButton:SetPoint("TOPLEFT", container, "TOPLEFT", (slotIndex - 1) * (width + spacing), 0)
end

local function initializeButton(auraButton, rule, container, slotIndex, style)
    if not auraButton or auraButton.eamNativeInitialized then
        return
    end

    auraButton:SetSize(style.iconSize, style.iconSize)
    applySlotAnchor(auraButton, container, slotIndex, rule and rule.layout)

    local icon = auraButton:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(auraButton)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local legacyBorderTex = auraButton:CreateTexture(nil, "BORDER")
    legacyBorderTex:SetTexture("Interface\\Buttons\\WHITE8X8")
    legacyBorderTex:Hide()

    local typeBorder = (AlertBorderStyles and AlertBorderStyles.createBorder and AlertBorderStyles.createBorder(auraButton, "OVERLAY", 2, 0)) or legacyBorderTex
    typeBorder:SetTexture("Interface\\Buttons\\WHITE8X8")
    typeBorder:SetBlendMode("BLEND")
    AlertBorderStyles.anchorTexture(typeBorder, auraButton)
    AlertBorderStyles.apply(typeBorder, style.borderStyleKey)
    auraButton.eamTypeBorder = typeBorder
    auraButton.eamBorderStyleKey = style.borderStyleKey
    local cooldown = api.CreateFrame("Cooldown", nil, auraButton, "CooldownFrameTemplate")
    cooldown:SetAllPoints(auraButton)
    local moduleEnabled = (style.showAuraSwipe ~= false)
    local effectiveSwipeEnabled = moduleEnabled and ((style.swipeAlpha or 0) > 0)
    local effectiveEdgeEnabled = moduleEnabled and (style.showCooldownEdge == true)
    if type(cooldown.SetHideCountdownNumbers) == "function" then
        cooldown:SetHideCountdownNumbers(not style.dualCountdownProbe)
    end
    if type(cooldown.SetDrawEdge) == "function" then
        pcall(cooldown.SetDrawEdge, cooldown, effectiveEdgeEnabled)
    end
    if effectiveEdgeEnabled and type(cooldown.SetEdgeColor) == "function" then
        local ec = style.edgeColor or { r = 1.0, g = 0.82, b = 0.0 }
        pcall(cooldown.SetEdgeColor, cooldown, ec.r, ec.g, ec.b, 1.0)
    end
    if type(cooldown.SetDrawBling) == "function" then
        pcall(cooldown.SetDrawBling, cooldown, false)
    end
    if type(cooldown.SetDrawSwipe) == "function" then
        pcall(cooldown.SetDrawSwipe, cooldown, effectiveSwipeEnabled)
    end
    if type(cooldown.SetSwipeColor) == "function" then
        local sc = style.swipeColor or { r = 0, g = 0, b = 0 }
        cooldown:SetSwipeColor(sc.r, sc.g, sc.b, effectiveSwipeEnabled and style.swipeAlpha or 0)
    end

    local timerText = auraButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
    local stackText = auraButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
    local nameText = auraButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    TextPlacement.apply(nameText, auraButton, style.namePlacement or "OUTSIDE_BOTTOM")

    TextPlacement.apply(timerText, auraButton, style.timerPlacement)
    TextPlacement.applyFont(timerText, style.timerFontSize, style.fontFamily)
    TextPlacement.applyColor(timerText, style.timerColor)
    TextPlacement.apply(stackText, auraButton, style.applicationsPlacement)
    TextPlacement.applyFont(stackText, style.applicationsFontSize, style.fontFamily)
    TextPlacement.applyColor(stackText, style.applicationsColor)
    TextPlacement.applyFont(nameText, style.nameFontSize, style.fontFamily)
    TextPlacement.applyColor(nameText, style.nameColor)

    auraButton:SetIcon(icon)
    if effectiveSwipeEnabled or effectiveEdgeEnabled or style.dualCountdownProbe then
        auraButton:SetDurationCooldown(cooldown)
    elseif type(cooldown.Hide) == "function" then
        pcall(cooldown.Hide, cooldown)
    end
    if style.showCountdown or style.dualCountdownProbe then
        auraButton:SetDurationText(timerText)
    else
        timerText:Hide()
    end
    if style.showStacks then
        auraButton:SetApplicationCount(stackText)
    else
        stackText:Hide()
    end
    if style.showName then
        local custom = (style.customName and style.customName ~= "") and style.customName or nil
        buttonCustomNames[nameText] = custom
        if custom then
            nameText:SetText(custom)
        end
        if not buttonHooked[nameText] then
            buttonHooked[nameText] = true
            local origSetText = nameText.SetText
            nameText.SetText = function(self, text)
                local currentCustom = buttonCustomNames[self]
                if currentCustom and currentCustom ~= "" then
                    origSetText(self, currentCustom)
                else
                    origSetText(self, text)
                end
            end
        end
        if not custom then
            auraButton:SetSpellName(nameText)
        end
    else
        nameText:Hide()
    end
    if type(auraButton.SetHideTooltipInCombat) == "function" then
        auraButton:SetHideTooltipInCombat(true)
    end

    bindPandemicRegion(auraButton, style)
    bindDispelTypeTexture(auraButton, style)
    bindPandemicAnimations(auraButton, style)
    bindLifecycleAnimations(auraButton, style)
    bindApplicationBar(auraButton, style)
    bindDurationBar(auraButton, style)

    if style.showCasterName == true and hasButtonMethod(auraButton, "SetCasterName") and (rule and rule.unit ~= "player") then
        local casterText = auraButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
        TextPlacement.apply(casterText, auraButton, "OUTSIDE_TOP")
        TextPlacement.applyFont(casterText, style.nameFontSize or 10, style.fontFamily)
        local ok = pcall(auraButton.SetCasterName, auraButton, casterText)
        if ok then
            auraButton.eamCasterText = casterText
        else
            casterText:Hide()
        end
    end

    if Util.snapToPixels then
        Util.snapToPixels(auraButton)
        if auraButton.eamApplicationBar then
            Util.snapToPixels(auraButton.eamApplicationBar)
        end
        if auraButton.eamDurationBar then
            Util.snapToPixels(auraButton.eamDurationBar)
        end
        if timerText then Util.snapToPixels(timerText) end
        if stackText then Util.snapToPixels(stackText) end
        if nameText then Util.snapToPixels(nameText) end
        if auraButton.eamCasterText then Util.snapToPixels(auraButton.eamCasterText) end
    end
    if style.dualCountdownProbe then
        NativeAuraRenderer.dualCountdownButtonCount =
            NativeAuraRenderer.dualCountdownButtonCount + 1
    end

    auraButton.eamNativeInitialized = true
    auraButton.eamTimerText = timerText
    auraButton.eamStackText = stackText
    auraButton.eamNameText = nameText

    local inCombatNow = (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (api.UnitAffectingCombat and api.UnitAffectingCombat("player") == true)
        or false
    local hideOutsideCombat = style and style.hideOutsideCombat == true or false
    local combatVisible = (not hideOutsideCombat) or inCombatNow
    auraButton.eamHideOutsideCombat = hideOutsideCombat
    auraButton.eamCombatVisible = combatVisible
    if hasButtonMethod(auraButton, "SetAlpha") then
        pcall(auraButton.SetAlpha, auraButton, combatVisible and 1 or 0)
    end
    if hasButtonMethod(auraButton, "HookScript") then
        pcall(auraButton.HookScript, auraButton, "OnShow", function(btn)
            local info = NativeAuraRenderer.buttons[btn]
            if info and info.hideOutsideCombat then
                local ic = (api.InCombatLockdown and api.InCombatLockdown() == true)
                    or (api.UnitAffectingCombat and api.UnitAffectingCombat("player") == true)
                    or false
                if not ic and hasButtonMethod(btn, "SetAlpha") then
                    pcall(btn.SetAlpha, btn, 0)
                end
            end
        end)
    end
    NativeAuraRenderer.buttons[auraButton] = {
        timer = timerText,
        stack = stackText,
        name = nameText,
        hideOutsideCombat = hideOutsideCombat,
        combatVisible = combatVisible,
    }
    NativeAuraRenderer.initializedButtonCount =
        NativeAuraRenderer.initializedButtonCount + 1
    NativeAuraRenderer.textLayoutApplyCount =
        NativeAuraRenderer.textLayoutApplyCount + 1
end

function NativeAuraRenderer.createInitializer(rule, container, slotIndex)
    local style = snapshotStyle(rule)
    return function(auraButton)
        initializeButton(auraButton, rule, container, slotIndex, style)
    end
end

function NativeAuraRenderer.resetButtons()
    NativeAuraRenderer.buttons = setmetatable({}, { __mode = "k" })
end

-- 邊框設定變更時的熱更新：僅處理尚未被 Blizzard 鎖定的按鈕；鎖定者由容器重建（指紋已含外框設定）處理。
function NativeAuraRenderer.refreshBorders()
    local count = 0
    local config = EAM.db and EAM.db.config
    local showBorder = not config or config.showBorder ~= false
    for button in pairs(NativeAuraRenderer.buttons) do
        local isLocked = button and rawget(button, "_eamInitializationLocked") == true
        local border = button and rawget(button, "eamTypeBorder")
        local styleKey = button and rawget(button, "eamBorderStyleKey")
        if not isLocked and border then
            pcall(AlertBorderStyles.apply, border, styleKey)
            count = count + 1
        end
        local color = AlertBorderStyles.getColor(styleKey)
        if not showBorder or not color then
            safeRemoveDispelTypeTexture(button)
        end
    end
    return count
end

function NativeAuraRenderer.updateButtonFonts(config)
    config = config or (EAM.db and EAM.db.config)
    if not config then
        return false, "configUnavailable"
    end
    local fontFamily = TextPlacement.getFontFamily(config)
    local timerFontSize = TextPlacement.getFontSize(config, "timer")
    local stackFontSize = TextPlacement.getFontSize(config, "applications")
    local nameFontSize = TextPlacement.getFontSize(config, "spellName")
    local timerColor = TextPlacement.getColor(config, "timer")
    local stackColor = TextPlacement.getColor(config, "applications")
    local nameColor = TextPlacement.getColor(config, "spellName")

    local count = 0
    for button, texts in pairs(NativeAuraRenderer.buttons) do
        local isLocked = button and rawget(button, "_eamInitializationLocked") == true
        if not isLocked then
            if texts.timer then
                pcall(TextPlacement.applyFont, texts.timer, timerFontSize, fontFamily)
                pcall(TextPlacement.applyColor, texts.timer, timerColor)
            end
            if texts.stack then
                pcall(TextPlacement.applyFont, texts.stack, stackFontSize, fontFamily)
                pcall(TextPlacement.applyColor, texts.stack, stackColor)
            end
            if texts.name then
                pcall(TextPlacement.applyFont, texts.name, nameFontSize, fontFamily)
                pcall(TextPlacement.applyColor, texts.name, nameColor)
            end
            count = count + 1
        end
    end
    NativeAuraRenderer.textLayoutApplyCount = NativeAuraRenderer.textLayoutApplyCount + 1
    return true, count
end

function NativeAuraRenderer.applyTextLayout()
    return false, "nativeRebuildRequired"
end

function NativeAuraRenderer.updateCombatVisibility(inCombatNow)
    if inCombatNow == nil then
        inCombatNow = (api.InCombatLockdown and api.InCombatLockdown() == true)
            or (api.UnitAffectingCombat and api.UnitAffectingCombat("player") == true)
            or false
    end
    local count = 0
    for button, info in pairs(NativeAuraRenderer.buttons) do
        if button and type(info) == "table" then
            local visible = (not info.hideOutsideCombat) or (inCombatNow == true)
            info.combatVisible = visible
            button.eamCombatVisible = visible
            local isLocked = rawget(button, "_eamInitializationLocked") == true
            if not isLocked and hasButtonMethod(button, "SetAlpha") then
                pcall(button.SetAlpha, button, visible and 1 or 0)
            end
            count = count + 1
        end
    end
    return true, count
end

function NativeAuraRenderer.onCombatEnd()
    NativeAuraRenderer.updateCombatVisibility(false)
    return true, "noPostInitializationMutation"
end

function NativeAuraRenderer.anchorSlot()
    return false, "initializeFrameOnly"
end

local function countTrackedButtons()
    local count = 0
    for _ in pairs(NativeAuraRenderer.buttons) do
        count = count + 1
    end
    return count
end

function NativeAuraRenderer.getStatus()
    local config = EAM.db and EAM.db.config or nil
    return {
        initializedButtonCount = NativeAuraRenderer.initializedButtonCount,
        trackedButtonCount = countTrackedButtons(),
        textLayoutPending = false,
        textLayoutApplyCount = NativeAuraRenderer.textLayoutApplyCount,
        nativeBorderCapabilityCount = NativeAuraRenderer.nativeBorderCapabilityCount,
        nativeDispelBorderAvailable = NativeAuraRenderer.nativeBorderCapabilityCount > 0,
        hasPandemicRegionAPI = NativeAuraRenderer.nativePandemicRegionCapabilityCount > 0,
        nativePandemicRegionCapabilityCount = NativeAuraRenderer.nativePandemicRegionCapabilityCount,
        pandemicRegionBoundCount = NativeAuraRenderer.pandemicRegionBoundCount,
        hasPandemicAnimationAPI = (NativeAuraRenderer.nativePandemicAnimationCapabilityCount or 0) > 0,
        nativePandemicAnimationCapabilityCount = NativeAuraRenderer.nativePandemicAnimationCapabilityCount or 0,
        pandemicAnimationBoundCount = NativeAuraRenderer.pandemicAnimationBoundCount or 0,
        nativeApplicationBarCapabilityCount = NativeAuraRenderer.nativeApplicationBarCapabilityCount or 0,
        applicationBarBoundCount = NativeAuraRenderer.applicationBarBoundCount or 0,
        nativeDurationBarCapabilityCount = NativeAuraRenderer.nativeDurationBarCapabilityCount or 0,
        durationBarBoundCount = NativeAuraRenderer.durationBarBoundCount or 0,
        nativeDispelTextureBoundCount = NativeAuraRenderer.nativeDispelTextureBoundCount,
        blizzardPandemicOnUpdateManaged = NativeAuraRenderer.pandemicRegionBoundCount > 0,
        dualCountdownProbeEnabled = config and config.nativeAuraDualCountdownProbe == true or false,
        dualCountdownButtonCount = NativeAuraRenderer.dualCountdownButtonCount,
        postInitializationMutationEnabled = false,
        usesAuraState = false,
        usesOnUpdate = false,
    }
end
