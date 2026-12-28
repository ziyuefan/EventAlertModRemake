--[[ EAM_FILE_COMMENTARY
Module: Tests/Mocks/WoW121AuraMock

責任:
- 提供 12.1 AuraContainer/AuraButton/AuraSound 的嚴格離線契約 mock。
- 未列入白名單的方法直接失敗，並記錄 Legacy Aura getter 與結構 mutation 次數。

邊界:
- 僅證明 EAM 呼叫流程，不代表 PTR Widget、Secret、taint 或聲音播放實機通過。
]]

local Mock = {
    interface = 120100,
    inCombat = false,
    keyboardFocus = nil,
    controlDown = false,
    altDown = false,
    shiftDown = false,
    metaDown = false,
    statusBarTextureMode = "accept",
    statusBarRadialApplied = true,
    nextSoundID = 1,
    activeSounds = {},
    auraSoundAddMode = "success",
    auraSoundRemoveMode = "success",
    tooltipPostCalls = {},
    macroActions = {},
    macroSpells = {},
    macroItems = {},
    macroIDsByName = {},
    itemIDsByLink = {},
    secretTables = {},
    secretValues = {},
    runeCounts = { 1, 1, 1, 1, 1, 1 },
    cvars = {},
    lastMenuCandidate = nil,
    trace = {},
}

local restrictedTooltip = setmetatable({}, {
    __index = function()
        Mock.trace.restrictedTooltipAccesses = Mock.trace.restrictedTooltipAccesses + 1
        error("restricted AuraButtonTooltip read")
    end,
    __newindex = function()
        Mock.trace.restrictedTooltipAccesses = Mock.trace.restrictedTooltipAccesses + 1
        error("restricted AuraButtonTooltip write")
    end,
})

local function resetTrace()
    Mock.trace = {
        auraGetterCalls = 0,
        unitAuraPayloadReads = 0,
        containerCreates = 0,
        containerMutations = 0,
        slotAdds = 0,
        groupAdds = 0,
        groupLayouts = 0,
        flowPaddingCalls = 0,
        initializedButtons = 0,
        pandemicRegionAdds = 0,
        dispelTextureAdds = 0,
        pandemicActiveAnimAdds = 0,
        pandemicEnterAnimAdds = 0,
        pandemicLeaveAnimAdds = 0,
        timedSignalMapCreates = 0,
        timedSignalAtCalls = 0,
        timedSignalCancelCalls = 0,
        timedSignalClearCalls = 0,
        addAuraSoundCalls = 0,
        removeAuraSoundCalls = 0,
        auraSoundCalls = {},
        tooltipPostCallRegistrations = 0,
        tooltipEmits = 0,
        tooltipLines = 0,
        rendererTooltipOwnerCalls = 0,
        rendererTooltipSpellCalls = 0,
        rendererTooltipItemCalls = 0,
        secretTooltipReads = 0,
        restrictedTooltipAccesses = 0,
        secretScalarOperations = 0,
        secretKeyTableOperations = 0,
        menuOpens = 0,
        configNotifications = 0,
        auraContainerRefreshes = 0,
        auraRefreshes = 0,
        cooldownRefreshes = 0,
        itemRefreshes = 0,
        layoutRefreshes = 0,
        regionSetPoints = 0,
        regionSetFonts = 0,
        postInitializationMutations = 0,
        auraAssignmentsCleared = 0,
        durationCreates = 0,
        durationSetTimeCalls = 0,
        durationBindingCreates = 0,
        durationBindingEnables = 0,
        cooldownDurationObjectCalls = 0,
        cooldownNumericCalls = 0,
        statusBarTimerDurationCalls = 0,
        chargeStatusBarValueCalls = 0,
        chargeStatusBarRangeCalls = 0,
        chargeStatusBarRenderModeCalls = 0,
        chargeStatusBarRenderModeReads = 0,
        chargeStatusBarTextureCalls = 0,
        lastChargeStatusBarTexture = nil,
        chargeStatusBarOrientationCalls = 0,
        unitPowerReads = 0,
        unitPowerMaxReads = 0,
        unitPowerPercentReads = 0,
        runeCountReads = 0,
        runeCooldownReads = 0,
        nativePowerSinkWrites = 0,
        nativePowerSinkWritesByFrame = {},
        svgVectorCreates = 0,
        svgSetCalls = 0,
        svgClearCalls = 0,
        svgTextureIntrospectionCalls = 0,
        gameplayAutomationCalls = 0,
    }
end

local function noOperation()
end

local function assertInitializationOpen(widget)
    local owner = widget and rawget(widget, "_eamOwner") or widget
    if owner and rawget(owner, "_eamInitializationLocked") then
        Mock.trace.postInitializationMutations = Mock.trace.postInitializationMutations + 1
        error("AuraButton mutation after initializeFrame")
    end
end

local function regionNoOperation(self)
    assertInitializationOpen(self)
end

local regionMethods = {}
local regionMethodNames = {
    "SetAllPoints", "SetTexCoord",
    "SetText", "ClearText", "SetEnabled", "SetMouseMotionEnabled",
    "SetColorTexture", "SetRadialProgressBarStartOffset", "SetRadialProgressBarEndOffset",
    "SetRadialProgressBarFeather",
}

function regionMethods:SetTexture(value)
    assertInitializationOpen(self)
    self.texture = value
end

function regionMethods:SetBlendMode(value)
    assertInitializationOpen(self)
    self.blendMode = value
end

function regionMethods:SetVertexColor(red, green, blue, alpha)
    assertInitializationOpen(self)
    self.vertexColor = { red, green, blue, alpha }
end

function regionMethods:Show()
    assertInitializationOpen(self)
    self.shown = true
end

function regionMethods:SetDesaturated(value)
    assertInitializationOpen(self)
    self.desaturated = value == true
end

function regionMethods:Hide()
    assertInitializationOpen(self)
    self.shown = false
end
for index = 1, #regionMethodNames do
    regionMethods[regionMethodNames[index]] = regionNoOperation
end

function regionMethods:SetPoint(point, relativeTo, relativePoint, x, y)
    assertInitializationOpen(self)
    self.lastPoint = {
        point = point,
        relativeTo = relativeTo,
        relativePoint = relativePoint,
        x = x,
        y = y,
    }
    Mock.trace.regionSetPoints = Mock.trace.regionSetPoints + 1
end

function regionMethods:ClearAllPoints()
    assertInitializationOpen(self)
    self.lastPoint = nil
end

function regionMethods:SetSize(width, height)
    assertInitializationOpen(self)
    self.width = width
    self.height = height
end

function regionMethods:SetWidth(width)
    assertInitializationOpen(self)
    self.width = width
end

function regionMethods:SetHeight(height)
    assertInitializationOpen(self)
    self.height = height
end

function regionMethods:SetFont(font, size, flags)
    assertInitializationOpen(self)
    self.font = font
    self.fontSize = size
    self.fontFlags = flags
    Mock.trace.regionSetFonts = Mock.trace.regionSetFonts + 1
end

function regionMethods:SetTextColor(r, g, b, a)
    assertInitializationOpen(self)
    self.textColor = { r, g, b, a or 1.0 }
end

function regionMethods:SetHideCountdownNumbers(value)
    assertInitializationOpen(self)
    self.hideCountdownNumbers = value == true
end

function regionMethods:SetSwipeColor(red, green, blue, alpha)
    assertInitializationOpen(self)
    self.swipeColor = { red, green, blue, alpha }
    self.swipeAlpha = alpha
end

function regionMethods:SetDrawEdge(enabled)
    assertInitializationOpen(self)
    self.drawEdge = enabled == true
end

function regionMethods:SetEdgeColor(red, green, blue, alpha)
    assertInitializationOpen(self)
    self.edgeColor = { red, green, blue, alpha }
end

function regionMethods:SetDrawBling(enabled)
    assertInitializationOpen(self)
    self.drawBling = enabled == true
end

function regionMethods:SetDrawSwipe(enabled)
    assertInitializationOpen(self)
    self.drawSwipe = enabled == true
end

function regionMethods:SetReverse(enabled)
    assertInitializationOpen(self)
    self.reverse = enabled == true
end

function regionMethods:Clear()
    assertInitializationOpen(self)
    self.durationObject = nil
    self.startTime = nil
    self.duration = nil
end

function regionMethods:SetCooldownFromDurationObject(durationObject)
    assertInitializationOpen(self)
    self.durationObject = durationObject
    Mock.trace.cooldownDurationObjectCalls = Mock.trace.cooldownDurationObjectCalls + 1
end

function regionMethods:SetProgressCurve(curve)
    assertInitializationOpen(self)
    self.progressCurve = curve
end

function regionMethods:SetCooldownDuration(durationObject, progressCurve)
    assertInitializationOpen(self)
    self.durationObject = durationObject
    self.progressCurve = progressCurve
    Mock.trace.cooldownDurationObjectCalls = Mock.trace.cooldownDurationObjectCalls + 1
end

function regionMethods:SetRoundLayoutToNearestPixel(enabled)
    self.roundLayoutToNearestPixel = enabled == true
    return true
end

function regionMethods:GetFrameLevel()
    local owner = rawget(self, "_eamOwner")
    if owner and type(owner.GetFrameLevel) == "function" then
        return owner:GetFrameLevel()
    end
    return rawget(self, "frameLevel") or 1
end

function regionMethods:SetFrameLevel(value)
    assertInitializationOpen(self)
    self.frameLevel = value or 1
end

function regionMethods:SetCooldown(startTime, duration)
    assertInitializationOpen(self)
    self.startTime = startTime
    self.duration = duration
    Mock.trace.cooldownNumericCalls = Mock.trace.cooldownNumericCalls + 1
end

function regionMethods:SetRadialProgressBarPercent(value)
    assertInitializationOpen(self)
    self.radialPercentClass = Mock.secretValues[value] == true and "secret" or type(value)
    Mock.trace.nativePowerSinkWrites = Mock.trace.nativePowerSinkWrites + 1
end

function regionMethods:SetSVG(asset)
    assertInitializationOpen(self)
    self.svgAsset = asset
    Mock.trace.svgSetCalls = Mock.trace.svgSetCalls + 1
    return true
end

function regionMethods:ClearSVG()
    assertInitializationOpen(self)
    self.svgAsset = nil
    Mock.trace.svgClearCalls = Mock.trace.svgClearCalls + 1
end

function regionMethods:HasSVG()
    if self.regionType == "Texture" then
        Mock.trace.svgTextureIntrospectionCalls = Mock.trace.svgTextureIntrospectionCalls + 1
    end
    return rawget(self, "svgAsset") ~= nil
end

function regionMethods:GetSVGFileID()
    if self.regionType == "Texture" then
        Mock.trace.svgTextureIntrospectionCalls = Mock.trace.svgTextureIntrospectionCalls + 1
    end
    -- PTR 69189 可顯示 addon-local SVG，但 GetSVGFileID() 回傳 0。
    return 0
end

local function createRegion(owner, regionType)
    return setmetatable({
        _eamOwner = owner,
        regionType = regionType,
        shown = true,
    }, {
        __index = function(_, key)
            if key == "SetSVG" or key == "ClearSVG" or key == "HasSVG" or key == "GetSVGFileID" then
                if regionType == "VectorGraphics"
                    or (regionType == "Texture" and (key == "SetSVG" or key == "ClearSVG"))
                then
                    return regionMethods[key]
                end
                return nil
            end
            local method = regionMethods[key]
            if method then
                return method
            end
            error("Unknown strict region method: " .. tostring(key))
        end,
    })
end

local auraButtonMethods = {}

function auraButtonMethods:SetSize(width, height)
    assertInitializationOpen(self)
    self.width = width
    self.height = height
end

function auraButtonMethods:CreateTexture()
    assertInitializationOpen(self)
    local region = createRegion(self, "Texture")
    self.createdTextures[#self.createdTextures + 1] = region
    return region
end

function auraButtonMethods:CreateFontString()
    assertInitializationOpen(self)
    local region = createRegion(self, "FontString")
    self.createdFontStrings[#self.createdFontStrings + 1] = region
    return region
end

function auraButtonMethods:SetIcon(value)
    assertInitializationOpen(self)
    self.icon = value
end

function auraButtonMethods:SetDurationCooldown(value)
    assertInitializationOpen(self)
    self.cooldown = value
end

function auraButtonMethods:SetDurationText(value)
    assertInitializationOpen(self)
    self.durationText = value
end

function auraButtonMethods:SetApplicationCount(value)
    assertInitializationOpen(self)
    self.applicationCount = value
end

function auraButtonMethods:SetSpellName(value)
    assertInitializationOpen(self)
    self.spellName = value
end

function auraButtonMethods:SetHideTooltipInCombat(value)
    assertInitializationOpen(self)
    self.hideTooltipInCombat = value
end

function auraButtonMethods:ClearAllPoints()
    assertInitializationOpen(self)
    self.lastPoint = nil
end

function auraButtonMethods:SetPoint(point, relativeTo, relativePoint, x, y)
    assertInitializationOpen(self)
    self.lastPoint = {
        point = point,
        relativeTo = relativeTo,
        relativePoint = relativePoint,
        x = x,
        y = y,
    }
end

function auraButtonMethods:AddPandemicRegion(region)
    assertInitializationOpen(self)
    if not region then
        error("Usage: CustomAuraButton:AddPandemicRegion(region)")
    end
    for i = 1, #self.pandemicRegions do
        if self.pandemicRegions[i] == region then
            error("CustomAuraButton:AddPandemicRegion: Region already added")
        end
    end
    self.pandemicRegions[#self.pandemicRegions + 1] = region
    Mock.trace.pandemicRegionAdds = Mock.trace.pandemicRegionAdds + 1
    return nil
end

function auraButtonMethods:RemovePandemicRegion(regionOrIndex)
    assertInitializationOpen(self)
    if type(regionOrIndex) == "table" then
        for i = 1, #self.pandemicRegions do
            if self.pandemicRegions[i] == regionOrIndex then
                table.remove(self.pandemicRegions, i)
                break
            end
        end
    elseif type(regionOrIndex) == "number" then
        table.remove(self.pandemicRegions, regionOrIndex)
    else
        error("Usage: CustomAuraButton:RemovePandemicRegion(region)")
    end
end

function auraButtonMethods:ClearPandemicRegions()
    assertInitializationOpen(self)
    self.pandemicRegions = {}
end

function auraButtonMethods:AddDispelTypeTexture(texture, options)
    assertInitializationOpen(self)
    if not texture then
        error("Usage: CustomAuraButton:AddDispelTypeTexture(texture, options)")
    end
    for i = 1, #self.dispelTypeTextures do
        if self.dispelTypeTextures[i].texture == texture then
            error("CustomAuraButton:AddDispelTypeTexture: Texture already added")
        end
    end
    self.dispelTypeTextures[#self.dispelTypeTextures + 1] = {
        texture = texture,
        options = options,
    }
    Mock.trace.dispelTextureAdds = Mock.trace.dispelTextureAdds + 1
    return nil
end

function auraButtonMethods:RemoveDispelTypeTexture(textureOrIndex)
    assertInitializationOpen(self)
    if type(textureOrIndex) == "table" then
        for i = 1, #self.dispelTypeTextures do
            if self.dispelTypeTextures[i].texture == textureOrIndex then
                table.remove(self.dispelTypeTextures, i)
                break
            end
        end
    elseif type(textureOrIndex) == "number" then
        table.remove(self.dispelTypeTextures, textureOrIndex)
    else
        error("Usage: CustomAuraButton:RemoveDispelTypeTexture(texture)")
    end
end

function auraButtonMethods:ClearDispelTypeTextures()
    assertInitializationOpen(self)
    self.dispelTypeTextures = {}
end

function auraButtonMethods:GetDispelTypeTextureCount()
    return #self.dispelTypeTextures
end

function auraButtonMethods:GetDispelTypeTexture(index)
    return self.dispelTypeTextures[index]
end

function auraButtonMethods:SetRoundLayoutToNearestPixel(enabled)
    self.roundLayoutToNearestPixel = enabled == true
    return true
end

function auraButtonMethods:CreateAnimationGroup()
    local animGroup = {
        animations = {},
        looping = "NONE",
        playing = false,
    }
    function animGroup:SetLooping(mode)
        self.looping = mode
    end
    function animGroup:CreateAnimation(animType)
        local anim = { animType = animType }
        function anim:SetFromAlpha(val) self.fromAlpha = val end
        function anim:SetToAlpha(val) self.toAlpha = val end
        function anim:SetDuration(val) self.duration = val end
        function anim:SetScale(x, y) self.scaleX = x; self.scaleY = y end
        animGroup.animations[#animGroup.animations + 1] = anim
        return anim
    end
    function animGroup:Play() self.playing = true end
    function animGroup:Stop() self.playing = false end
    return animGroup
end

function auraButtonMethods:AddPandemicActiveAnimation(animGroup)
    assertInitializationOpen(self)
    self.pandemicActiveAnim = animGroup
    Mock.trace.pandemicActiveAnimAdds = Mock.trace.pandemicActiveAnimAdds + 1
    return true
end

function auraButtonMethods:AddPandemicEnterAnimation(animGroup)
    assertInitializationOpen(self)
    self.pandemicEnterAnim = animGroup
    Mock.trace.pandemicEnterAnimAdds = Mock.trace.pandemicEnterAnimAdds + 1
    return true
end

function auraButtonMethods:AddPandemicLeaveAnimation(animGroup)
    assertInitializationOpen(self)
    self.pandemicLeaveAnim = animGroup
    Mock.trace.pandemicLeaveAnimAdds = Mock.trace.pandemicLeaveAnimAdds + 1
    return true
end

local function createAuraButton()
    local button = setmetatable({
        createdTextures = {},
        createdFontStrings = {},
        pandemicRegions = {},
        dispelTypeTextures = {},
    }, {
        __index = function(_, key)
            if type(key) == "string" and (key:sub(1, 3) == "eam" or key:sub(1, 4) == "_eam") then
                return nil
            end
            local method = auraButtonMethods[key]
            if method then
                return method
            end
            error("Unknown strict AuraButton method: " .. tostring(key))
        end,
    })
    Mock.lastAuraButton = button
    return button
end

local function lockAuraButton(button)
    rawset(button, "_eamInitializationLocked", true)
    return button
end

local auraContainerMethods = {}

local function countMutation()
    Mock.trace.containerMutations = Mock.trace.containerMutations + 1
end

function auraContainerMethods:SetUnit(unit)
    countMutation()
    self.unit = unit
end

function auraContainerMethods:SetEnabled(enabled)
    countMutation()
    self.enabled = enabled
    if not enabled then
        for index = 1, #self.buttons do
            local button = self.buttons[index]
            button.icon = nil
            button.cooldown = nil
            button.durationText = nil
            button.applicationCount = nil
            button.spellName = nil
            Mock.trace.auraAssignmentsCleared = Mock.trace.auraAssignmentsCleared + 1
        end
    end
end

function auraContainerMethods:AddAuraSlot(key, filterString, options)
    countMutation()
    Mock.trace.slotAdds = Mock.trace.slotAdds + 1
    assert(type(key) == "string", "slot key must be string")
    assert(type(filterString) == "string", "slot filter must be string")
    assert(type(options) == "table" and type(options.initializeFrame) == "function", "slot options incomplete")
    local button = createAuraButton()
    self.buttons[#self.buttons + 1] = button
    options.initializeFrame(button)
    lockAuraButton(button)
    Mock.trace.initializedButtons = Mock.trace.initializedButtons + 1
    return button
end

function auraContainerMethods:AddAuraGroup(key, filterString, options)
    countMutation()
    Mock.trace.groupAdds = Mock.trace.groupAdds + 1
    assert(type(key) == "string", "group key must be string")
    assert(type(filterString) == "string", "group filter must be string")
    assert(type(options) == "table" and type(options.initializeFrame) == "function", "group options incomplete")
    local count = math.min(options.maxFrameCount or 1, 10)
    for _ = 1, count do
        local button = createAuraButton()
        self.buttons[#self.buttons + 1] = button
        options.initializeFrame(button)
        lockAuraButton(button)
        Mock.trace.initializedButtons = Mock.trace.initializedButtons + 1
    end
end

function auraContainerMethods:SetAuraGroupLayout(key, layout)
    countMutation()
    Mock.trace.groupLayouts = Mock.trace.groupLayouts + 1
    assert(type(key) == "string" and type(layout) == "table", "group layout incomplete")
end

function auraContainerMethods:SetFlowLayoutPadding(left, right, top, bottom)
    countMutation()
    Mock.trace.flowPaddingCalls = Mock.trace.flowPaddingCalls + 1
    self.flowPadding = { left, right, top, bottom }
end

function auraContainerMethods:SetSize()
    countMutation()
end

function auraContainerMethods:ClearAllPoints()
    countMutation()
end

function auraContainerMethods:SetPoint()
    countMutation()
end

function auraContainerMethods:Show()
    countMutation()
    self.shown = true
end

function auraContainerMethods:Hide()
    countMutation()
    self.shown = false
end

local function createAuraContainer()
    Mock.trace.containerCreates = Mock.trace.containerCreates + 1
    return setmetatable({
        buttons = {},
        enabled = true,
    }, {
        __index = function(_, key)
            local method = auraContainerMethods[key]
            if method then
                return method
            end
            error("Unknown strict AuraContainer method: " .. tostring(key))
        end,
    })
end

local function createGenericFrame(frameType, frameName)
    local frame = {
        scripts = {},
        events = {},
        shown = true,
        text = "",
        frameType = frameType or "Frame",
        frameName = frameName,
        timerBinding = false,
    }

    function frame:SetScript(name, callback)
        self.scripts[name] = callback
    end

    function frame:GetScript(name)
        return self.scripts[name]
    end

    function frame:RegisterEvent(event)
        self.events[event] = true
    end

    function frame:UnregisterEvent(event)
        self.events[event] = nil
    end

    function frame:CreateTexture()
        return createRegion(nil, "Texture")
    end

    function frame:CreateVectorGraphics()
        Mock.trace.svgVectorCreates = Mock.trace.svgVectorCreates + 1
        return createRegion(nil, "VectorGraphics")
    end

    function frame:CreateFontString()
        return createGenericFrame("FontString")
    end

    local function setButtonTexture(field, value)
        if type(value) == "string" then
            local texture = createRegion(nil, "Texture")
            texture:SetTexture(value)
            rawset(frame, field, texture)
        else
            rawset(frame, field, value)
        end
    end

    function frame:SetNormalTexture(value)
        setButtonTexture("normalTexture", value)
    end

    function frame:GetNormalTexture()
        return rawget(self, "normalTexture")
    end

    function frame:SetPushedTexture(value)
        setButtonTexture("pushedTexture", value)
    end

    function frame:GetPushedTexture()
        return rawget(self, "pushedTexture")
    end

    function frame:SetDisabledTexture(value)
        setButtonTexture("disabledTexture", value)
    end

    function frame:GetDisabledTexture()
        return rawget(self, "disabledTexture")
    end

    function frame:SetHighlightTexture(value)
        setButtonTexture("highlightTexture", value)
    end

    function frame:GetHighlightTexture()
        return rawget(self, "highlightTexture")
    end

    function frame:GetFontString()
        return rawget(self, "fontString")
    end

    function frame:Show()
        local wasShown = self.shown
        self.shown = true
        if not wasShown and self.scripts.OnShow then
            self.scripts.OnShow(self)
        end
    end

    function frame:Hide()
        local wasShown = self.shown
        self.shown = false
        if wasShown and self.scripts.OnHide then
            self.scripts.OnHide(self)
        end
    end

    function frame:IsShown()
        return self.shown == true
    end

    function frame:SetShown(shown)
        if shown == true then
            self:Show()
        else
            self:Hide()
        end
    end

    function frame:SetText(value)
        self.text = value == nil and "" or value
    end

    function frame:SetFormattedText(formatString, ...)
        self.text = string.format(formatString, ...)
    end

    function frame:GetText()
        return self.text
    end

    function frame:GetNumber()
        return tonumber(self.text) or 0
    end

    function frame:ClearText()
        self.text = ""
    end

    function frame:SetStatusBarTexture(asset)
        Mock.trace.chargeStatusBarTextureCalls = Mock.trace.chargeStatusBarTextureCalls + 1
        Mock.trace.lastChargeStatusBarTexture = asset
        local rejected = Mock.statusBarTextureMode == "rejectAll"
            or Mock.statusBarTextureMode == "rejectAddon"
                and type(asset) == "string"
                and string.find(asset, "Interface\\AddOns\\", 1, true) ~= nil
        if rejected then
            return false
        end
        self.statusBarTexture = asset
        return true
    end

    function frame:SetValue(value)
        self.valueClass = Mock.secretValues[value] == true and "secret" or type(value)
        self.safeValue = nil
        if self.valueClass ~= "secret" then
            self.safeValue = value
        end
        Mock.trace.nativePowerSinkWrites = Mock.trace.nativePowerSinkWrites + 1
        Mock.trace.chargeStatusBarValueCalls = Mock.trace.chargeStatusBarValueCalls + 1
        local frameName = rawget(self, "frameName") or "anonymous"
        local byFrame = Mock.trace.nativePowerSinkWritesByFrame
        byFrame[frameName] = (byFrame[frameName] or 0) + 1
    end

    function frame:SetMinMaxValues(minimum, maximum)
        self.minimum = minimum
        self.maximum = maximum
        Mock.trace.chargeStatusBarRangeCalls = Mock.trace.chargeStatusBarRangeCalls + 1
    end

    function frame:SetOrientation(orientation)
        self.orientation = orientation
        Mock.trace.chargeStatusBarOrientationCalls = Mock.trace.chargeStatusBarOrientationCalls + 1
    end

    function frame:SetRenderMode(renderMode)
        Mock.trace.chargeStatusBarRenderModeCalls = Mock.trace.chargeStatusBarRenderModeCalls + 1
        if Mock.statusBarRadialApplied == true then
            self.renderMode = renderMode
        end
    end

    function frame:GetRenderMode()
        Mock.trace.chargeStatusBarRenderModeReads = Mock.trace.chargeStatusBarRenderModeReads + 1
        return self.renderMode
    end

    function frame:SetTimerDuration(durationObject, interpolation, direction)
        self.timerDurationObject = durationObject
        self.timerInterpolation = interpolation
        self.timerDirection = direction
        Mock.trace.statusBarTimerDurationCalls = Mock.trace.statusBarTimerDurationCalls + 1
    end

    function frame:SetAlpha(value)
        self.alpha = value
    end

    function frame:SetScale(value)
        self.scale = value
    end

    function frame:SetFocus()        Mock.keyboardFocus = self
    end

    function frame:ClearFocus()
        if Mock.keyboardFocus == self then
            Mock.keyboardFocus = nil
        end
    end

    function frame:HighlightText()
    end

    function frame:GetName()
        return self.frameName
    end

    function frame:GetEffectiveScale()
        return 1
    end

    function frame:Raise()
    end

    function frame:Click(...)
        local callback = self.scripts.OnClick
        if callback then
            return callback(self, ...)
        end
    end

    frame.frameLevel = 1
    function frame:GetFrameLevel()
        return self.frameLevel or 1
    end

    function frame:SetFrameLevel(value)
        self.frameLevel = value or 1
    end

    function frame:EnableMouseWheel(value)
        self.mouseWheelEnabled = (value == true)
    end

    frame.points = {}
    function frame:ClearAllPoints()
        self.points = {}
    end

    function frame:SetPoint(point, relativeTo, relativePoint, x, y)
        self.points = self.points or {}
        self.points[#self.points + 1] = {
            point = point or "CENTER",
            relativeTo = relativeTo,
            relativePoint = relativePoint or point or "CENTER",
            x = x or 0,
            y = y or 0,
        }
    end

    function frame:SetAllPoints(relativeTo)
        self.points = self.points or {}
        self.points[1] = {
            point = "TOPLEFT",
            relativeTo = relativeTo,
            relativePoint = "TOPLEFT",
            x = 0,
            y = 0,
        }
    end

    function frame:GetNumPoints()
        return self.points and #self.points or 0
    end

    function frame:GetPoint(index)
        index = index or 1
        local p = self.points and self.points[index]
        if p then
            return p.point, p.relativeTo, p.relativePoint, p.x, p.y
        end
        return nil
    end

    function frame:GetCenter()
        if self._customCenterX and self._customCenterY then
            return self._customCenterX, self._customCenterY
        end
        return 500, 400
    end

    function frame:StopMovingOrSizing()
        self.points = {
            {
                point = "BOTTOMLEFT",
                relativeTo = UIParent,
                relativePoint = "BOTTOMLEFT",
                x = 100,
                y = 100,
            }
        }
    end

    function frame:GetAlpha()
        return self.alpha or 1.0
    end

    function frame:SetRoundLayoutToNearestPixel(enabled)
        self.roundLayoutToNearestPixel = enabled == true
        return true
    end

    function frame:CreateAnimationGroup()
        local animGroup = {
            animations = {},
            looping = "NONE",
            playing = false,
        }
        function animGroup:SetLooping(mode) self.looping = mode end
        function animGroup:CreateAnimation(animType)
            local anim = { animType = animType }
            function anim:SetFromAlpha(val) self.fromAlpha = val end
            function anim:SetToAlpha(val) self.toAlpha = val end
            function anim:SetDuration(val) self.duration = val end
            function anim:SetScale(x, y) self.scaleX = x; self.scaleY = y end
            animGroup.animations[#animGroup.animations + 1] = anim
            return anim
        end
        function animGroup:Play() self.playing = true end
        function animGroup:Stop() self.playing = false end
        return animGroup
    end

    local noOperationMethods = {
        "SetTexCoord", "SetSize", "SetFont", "SetFontObject",
        "SetEnabled", "SetMouseMotionEnabled", "SetFrameStrata", "SetToplevel",
        "SetClampedToScreen", "EnableMouse", "SetBackdrop", "SetJustifyH", "SetJustifyV",
        "SetHeight", "SetAutoFocus", "SetNumeric", "SetMaxLetters", "SetBackdropColor", "SetBackdropBorderColor", "SetTextColor",
        "SetStatusBarColor", "RegisterForDrag", "SetParent", "GetParent", "StartMoving", "SetID",
    }
    for index = 1, #noOperationMethods do
        frame[noOperationMethods[index]] = noOperation
    end

    return setmetatable(frame, {
        __index = function(_, key)
            local firstChar = type(key) == "string" and string.sub(key, 1, 1) or ""
            if firstChar >= "A" and firstChar <= "Z" then
                error("Unknown strict generic frame method: " .. tostring(key))
            end
            return nil
        end,
    })
end

local function createGameTooltip()
    local tooltip = {
        shown = false,
        lines = {},
        processingInfo = nil,
        currentType = nil,
        owner = nil,
        anchor = nil,
        lastSpellID = nil,
        lastItemID = nil,
    }


    function tooltip:SetOwner(owner, anchor)
        self.owner = owner
        self.anchor = anchor
        Mock.trace.rendererTooltipOwnerCalls = Mock.trace.rendererTooltipOwnerCalls + 1
    end

    function tooltip:SetSpellByID(spellID)
        self.lastSpellID = spellID
        self.lastItemID = nil
        Mock.trace.rendererTooltipSpellCalls = Mock.trace.rendererTooltipSpellCalls + 1
    end

    function tooltip:SetItemByID(itemID)
        self.lastItemID = itemID
        self.lastSpellID = nil
        Mock.trace.rendererTooltipItemCalls = Mock.trace.rendererTooltipItemCalls + 1
    end
    function tooltip:AddDoubleLine(leftText, rightText)
        self.lines[#self.lines + 1] = {
            kind = "double",
            leftText = leftText,
            rightText = rightText,
        }
        Mock.trace.tooltipLines = Mock.trace.tooltipLines + 1
    end

    function tooltip:AddLine(text)
        self.lines[#self.lines + 1] = {
            kind = "single",
            leftText = text,
        }
        Mock.trace.tooltipLines = Mock.trace.tooltipLines + 1
    end

    function tooltip:GetProcessingTooltipInfo()
        return self.processingInfo
    end

    function tooltip:IsShown()
        return self.shown == true
    end

    function tooltip:IsTooltipType(tooltipType)
        return self.currentType == tooltipType
    end

    function tooltip:Show()
        self.shown = true
    end

    function tooltip:Hide()
        self.shown = false
    end

    return tooltip
end

function Mock.install(interfaceVersion)
    Mock.interface = interfaceVersion or 120100
    Mock.inCombat = false
    Mock.keyboardFocus = nil
    Mock.controlDown = false
    Mock.altDown = false
    Mock.shiftDown = false
    Mock.metaDown = false
    Mock.statusBarTextureMode = "accept"
    Mock.statusBarRadialApplied = true
    Mock.nextSoundID = 1
    Mock.activeSounds = {}
    Mock.auraSoundAddMode = "success"
    Mock.auraSoundRemoveMode = "success"
    Mock.tooltipPostCalls = {}
    Mock.macroActions = {}
    Mock.macroSpells = {}
    Mock.macroItems = {}
    Mock.macroIDsByName = {}
    Mock.itemIDsByLink = {}
    Mock.secretTables = {}
    Mock.secretValues = {}
    Mock.cvars = {
        tooltipShowAuraSpellIDs = "0",
        tooltipShowAuraCasterNames = "0",
    }
    Mock.lastMenuCandidate = nil
    Mock.lastAuraButton = nil
    resetTrace()

    CreateFrame = function(frameType, frameName, parent)
        if frameType == "AuraContainer" then
            return createAuraContainer()
        end
        if frameType == "Cooldown" then
            return createRegion(parent, "Cooldown")
        end
        return createGenericFrame(frameType, frameName)
    end
    InCombatLockdown = function()
        return Mock.inCombat
    end
    GetCurrentKeyBoardFocus = function()
        return Mock.keyboardFocus
    end
    GetCursorPosition = function()
        return 640, 360
    end
    IsControlKeyDown = function()
        return Mock.controlDown
    end
    IsAltKeyDown = function()
        return Mock.altDown
    end
    IsShiftKeyDown = function()
        return Mock.shiftDown
    end
    IsMetaKeyDown = function()
        return Mock.metaDown
    end
    C_AddOns = C_AddOns or {}
    C_AddOns.GetAddOnMetadata = function(_, field)
        if field == "Version" then
            return "EventAlertMod_MN_test"
        end
        return nil
    end    GetBuildInfo = function()
        if Mock.interface >= 120100 then
            return "12.1.0", "mock-68914", "2026-07-26", Mock.interface
        end
        return "12.0.7", "mock-68887", "2026-07-26", Mock.interface
    end
    -- PTR 69189 的真實 raw flags 是 publicTest=true、testBuild=false、beta=false。
    IsTestBuild = function()
        return false
    end
    IsPublicTestClient = function()
        return true
    end
    IsBetaBuild = function()
        return false
    end
    WOW_PROJECT_ID = 1
    local function rejectGameplayAutomation(apiName)
        return function()
            Mock.trace.gameplayAutomationCalls = Mock.trace.gameplayAutomationCalls + 1
            error("forbidden gameplay automation API: " .. apiName)
        end
    end
    CastSpellByID = rejectGameplayAutomation("CastSpellByID")
    UseAction = rejectGameplayAutomation("UseAction")
    RunMacro = rejectGameplayAutomation("RunMacro")
    TargetUnit = rejectGameplayAutomation("TargetUnit")
    ReloadUI = rejectGameplayAutomation("ReloadUI")
    Mock.unitClassToken = "PALADIN"
    Mock.specializationIndex = 1
    Mock.specializationID = 65
    Mock.unitPowerType = 0
    Mock.unitPowerToken = "MANA"
    Mock.unitPowerValues = {}
    Mock.unitPowerMaxValues = {}
    Mock.unitHealthValues = {}
    Mock.unitHealthMaxValues = {}
    Mock.secretPowerTypes = {}
    Mock.secretPowerMaxTypes = {}
    Mock.runeCounts = { 1, 1, 1, 1, 1, 1 }
    GetRuneCount = function(runeIndex)
        Mock.trace.runeCountReads = Mock.trace.runeCountReads + 1
        return Mock.runeCounts[runeIndex] or 0
    end
    GetRuneCooldown = function(runeIndex)
        Mock.trace.runeCooldownReads = Mock.trace.runeCooldownReads + 1
        local ready = (Mock.runeCounts[runeIndex] or 0) > 0
        if ready then
            return 0, 0, true
        end
        return 10, 10, false
    end
    UnitClass = function()
        return "Paladin", Mock.unitClassToken, 2
    end
    GetSpecialization = function()
        return Mock.specializationIndex
    end
    GetSpecializationInfo = function()
        return Mock.specializationID
    end
    UnitPowerType = function()
        return Mock.unitPowerType, Mock.unitPowerToken
    end
    UnitHasPowerType = function(_, powerType)
        return Mock.unitPowerMaxValues[powerType] ~= nil
    end
    UnitPower = function(_, powerType)
        Mock.trace.unitPowerReads = Mock.trace.unitPowerReads + 1
        if Mock.secretPowerTypes[powerType] then
            return Mock.createSecretScalar()
        end
        return Mock.unitPowerValues[powerType] or 0
    end
    UnitPowerMax = function(_, powerType)
        Mock.trace.unitPowerMaxReads = Mock.trace.unitPowerMaxReads + 1
        if Mock.secretPowerMaxTypes[powerType] then
            return Mock.createSecretScalar()
        end
        return Mock.unitPowerMaxValues[powerType] or 0
    end
    UnitPowerPercent = function(_, powerType, unmodified, curve)
        Mock.trace.unitPowerPercentReads = Mock.trace.unitPowerPercentReads + 1
        if Mock.secretPowerTypes[powerType] then
            if curve and curve.Evaluate then
                return curve:Evaluate(0.5)
            end
            return Mock.createSecretScalar()
        end
        local maximum = Mock.unitPowerMaxValues[powerType] or 0
        local pct = 0
        if maximum > 0 then
            pct = (Mock.unitPowerValues[powerType] or 0) / maximum
        end
        if curve and curve.Evaluate then
            return curve:Evaluate(pct)
        end
        return pct
    end
    UnitHealthPercent = function(unitToken, predicted, curve)
        local pct = 1.0
        if Mock.unitHealthValues and Mock.unitHealthValues[unitToken] and Mock.unitHealthMaxValues and Mock.unitHealthMaxValues[unitToken] then
            local maxH = Mock.unitHealthMaxValues[unitToken]
            if maxH > 0 then
                pct = Mock.unitHealthValues[unitToken] / maxH
            else
                pct = 0
            end
        end
        if curve and curve.Evaluate then
            return curve:Evaluate(pct)
        end
        return pct
    end
    Mock.totems = {}
    GetTotemInfo = function(slot)
        local totem = Mock.totems[slot]
        if not totem then
            return false, "", 0, 0, 0, 1, 0
        end
        return true, totem.name, totem.startTime, totem.duration, totem.icon, 1, totem.spellID
    end
    GetTotemDuration = function(slot)
        local totem = Mock.totems[slot]
        if not totem then
            return nil
        end
        return C_DurationUtil.CreateDuration()
    end
    STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    AuraContainerSortMethod = { Default = 0 }
    AuraContainerSortDirection = { Normal = 0 }
    Enum = Enum or {}
    CurveConstants = {
        ZeroToOne = {},
    }
    Enum.PowerType = {
        Mana = 0,
        Rage = 1,
        Focus = 2,
        Energy = 3,
        ComboPoints = 4,
        Runes = 5,
        RunicPower = 6,
        SoulShards = 7,
        LunarPower = 8,
        HolyPower = 9,
        Maelstrom = 11,
        Chi = 12,
        Insanity = 13,
        ArcaneCharges = 16,
        Fury = 17,
        Pain = 18,
        Essence = 19,
    }
    Enum.SecretAspect = { Shown = 1, BarValue = 2, RadialProgress = 3 }
    Enum.StatusBarRenderMode = { Linear = 0, Radial = 1 }
    Enum.SecrecyLevel = { NeverSecret = 0, ContextuallySecret = 1, AlwaysSecret = 2 }
    Enum.CustomAuraButtonDispelTypeStealableFilter = {
        Stealable = 1,
        NotStealable = 2,
    }
    Enum.CustomAuraButtonDispelTypeTextureStyle = {
        Border = 1,
        BorderWithIcon = 2,
        Icon = 3,
        PreserveAsset = 4,
        CustomAsset = 5,
    }
    Enum.UnitAuraSoundTrigger = {
        Added = 0,
        ApplicationsIncreased = 1,
        Removed = 2,
    }
    Enum.TooltipDataType = {
        Item = 0,
        Spell = 1,
        UnitAura = 7,
        Macro = 25,
    }
    Enum.TooltipDataLineType = {
        SpellDescription = 13,
    }
    Enum.SecondsFormatterAbbreviation = {
        OneLetter = 1,
    }
    Enum.SecondsFormatterIntervalWhitespace = {
        Strip = 1,
    }
    Enum.LuaCurveType = {
        Linear = 0,
        Step = 1,
        Cosine = 2,
        Cubic = 3,
    }
    Enum.DurationTextBindingProperty = {
        RemainingDuration = 0,
        RemainingPercent = 1,
        ElapsedDuration = 2,
        ElapsedPercent = 3,
        TotalDuration = 4,
    }
    Enum.StatusBarFillStyle = {
        Standard = 0,
        Center = 1,
        Reverse = 2,
    }
    Enum.UnitAuraSortRule = {
        Unsorted = 0,
        Default = 1,
        BigDefensive = 2,
        Expiration = 3,
        ExpirationOnly = 4,
        Name = 5,
    }
    Enum.UnitAuraSortDirection = {
        Normal = 0,
        Reverse = 1,
    }
    Enum.CustomAuraButtonBorderStyle = {
        Default = 0,
        Square = 1,
    }
    Enum.SpellBookSpellBank = {
        Player = 0,
        Pet = 1,
    }
    Enum.SpellBookItemType = {
        None = 0,
        Spell = 1,
        FutureSpell = 2,
        PetAction = 3,
        Flyout = 4,
    }
    Enum.ItemQuality = {
        Poor = 0,
        Common = 1,
        Uncommon = 2,
        Rare = 3,
        Epic = 4,
        Legendary = 5,
        Artifact = 6,
        Heirloom = 7,
        WowToken = 8,
    }
    Enum.CooldownViewerCategory = {
        Essential = 0,
        Utility = 1,
        TrackedBuff = 2,
        TrackedBar = 3,
        GroupBuff = 4,
        SpecAgnosticEssential = 5,
    }
    Enum.AuraFrameOrientation = {
        Horizontal = 0,
        Vertical = 1,
    }
    C_DurationUtil = {
        CreateDuration = function()
            Mock.trace.durationCreates = Mock.trace.durationCreates + 1
            local durationObject = {}
            function durationObject:SetTimeFromStart(startTime, duration)
                self.startTime = startTime
                self.duration = duration
                Mock.trace.durationSetTimeCalls = Mock.trace.durationSetTimeCalls + 1
            end
            function durationObject:EvaluateRemainingPercent(curve)
                local pct = 0.5
                if curve and curve.Evaluate then
                    return curve:Evaluate(pct)
                end
                return pct
            end
            return durationObject
        end,
        CreateDurationTextBinding = function()
            Mock.trace.durationBindingCreates = Mock.trace.durationBindingCreates + 1
            local binding = {}
            function binding:SetFontString(fontString)
                self.fontString = fontString
            end
            function binding:SetDuration(durationObject)
                self.durationObject = durationObject
            end
            function binding:SetFormatter(formatter)
                self.formatter = formatter
            end
            function binding:SetZeroDurationText(value)
                self.zeroDurationText = value
            end
            function binding:SetExpiredText(value)
                self.expiredText = value
            end
            function binding:SetEnabled(value)
                self.enabled = value == true
                Mock.trace.durationBindingEnables = Mock.trace.durationBindingEnables + 1
            end
            function binding:Disable()
                self.enabled = false
            end
            function binding:SetToDefaults()
                self.reset = true
            end
            return binding
        end,
    }
    CreateColor = function(r, g, b, a)
        local color = {
            r = r or 1,
            g = g or 1,
            b = b or 1,
            a = a or 1,
        }
        function color:GetRGB()
            return self.r, self.g, self.b
        end
        function color:GetRGBA()
            return self.r, self.g, self.b, self.a
        end
        function color:SetRGB(nr, ng, nb)
            self.r, self.g, self.b = nr, ng, nb
        end
        function color:SetRGBA(nr, ng, nb, na)
            self.r, self.g, self.b, self.a = nr, ng, nb, na
        end
        return color
    end
    C_CurveUtil = {
        CreateCurve = function()
            local curve = {
                points = {},
                curveType = Enum.LuaCurveType and Enum.LuaCurveType.Linear or 0,
            }
            function curve:AddPoint(x, y)
                table.insert(self.points, { x = x, y = y })
                table.sort(self.points, function(a, b) return a.x < b.x end)
            end
            function curve:Clear()
                self.points = {}
            end
            function curve:SetCurveType(cType)
                self.curveType = cType
            end
            function curve:GetCurveType()
                return self.curveType
            end
            function curve:Evaluate(x)
                if #self.points == 0 then return x or 0 end
                if #self.points == 1 then return self.points[1].y end
                if x <= self.points[1].x then return self.points[1].y end
                if x >= self.points[#self.points].x then return self.points[#self.points].y end
                for i = 1, #self.points - 1 do
                    local p1 = self.points[i]
                    local p2 = self.points[i + 1]
                    if x >= p1.x and x <= p2.x then
                        if self.curveType == (Enum.LuaCurveType and Enum.LuaCurveType.Step or 1) then
                            return p1.y
                        end
                        local span = p2.x - p1.x
                        local t = (span > 0) and ((x - p1.x) / span) or 0
                        return p1.y + (p2.y - p1.y) * t
                    end
                end
                return self.points[#self.points].y
            end
            return curve
        end,
        CreateColorCurve = function()
            local curve = {
                points = {},
                curveType = Enum.LuaCurveType and Enum.LuaCurveType.Linear or 0,
            }
            function curve:AddPoint(x, color)
                table.insert(self.points, { x = x, color = color })
                table.sort(self.points, function(a, b) return a.x < b.x end)
            end
            function curve:Clear()
                self.points = {}
            end
            function curve:SetCurveType(cType)
                self.curveType = cType
            end
            function curve:GetCurveType()
                return self.curveType
            end
            function curve:Evaluate(x)
                if #self.points == 0 then
                    return CreateColor(1, 1, 1, 1)
                end
                if #self.points == 1 then
                    return self.points[1].color
                end
                if x <= self.points[1].x then
                    return self.points[1].color
                end
                if x >= self.points[#self.points].x then
                    return self.points[#self.points].color
                end
                for i = 1, #self.points - 1 do
                    local p1 = self.points[i]
                    local p2 = self.points[i + 1]
                    if x >= p1.x and x <= p2.x then
                        if self.curveType == (Enum.LuaCurveType and Enum.LuaCurveType.Step or 1) then
                            return p1.color
                        end
                        local span = p2.x - p1.x
                        local t = (span > 0) and ((x - p1.x) / span) or 0
                        local r1, g1, b1, a1 = p1.color:GetRGBA()
                        local r2, g2, b2, a2 = p2.color:GetRGBA()
                        return CreateColor(
                            r1 + (r2 - r1) * t,
                            g1 + (g2 - g1) * t,
                            b1 + (b2 - b1) * t,
                            (a1 or 1) + ((a2 or 1) - (a1 or 1)) * t
                        )
                    end
                end
                return self.points[#self.points].color
            end
            return curve
        end,
    }
    C_StringUtil = {
        CreateSecondsFormatter = function()
            local formatter = {}
            function formatter:SetDefaultAbbreviation(value)
                self.abbreviation = value
            end
            function formatter:SetStripIntervalWhitespace(value)
                self.stripWhitespace = value
            end
            function formatter:SetMillisecondsThreshold(value)
                self.millisecondsThreshold = value
            end
            function formatter:SetDesiredUnitCountCurve(curve)
                self.unitCountCurve = curve
            end
            return formatter
        end,
    }
    C_Secrets = {
        ShouldUnitPowerBeSecret = function(_, powerType)
            return Mock.secretPowerTypes[powerType] == true
        end,
        ShouldUnitPowerMaxBeSecret = function(_, powerType)
            return Mock.secretPowerMaxTypes[powerType] == true
        end,
        GetPowerTypeSecrecy = function(powerType)
            if Mock.secretPowerTypes[powerType] or Mock.secretPowerMaxTypes[powerType] then
                return Enum.SecrecyLevel.ContextuallySecret
            end
            return Enum.SecrecyLevel.NeverSecret
        end,
    }
    TooltipDataProcessor = {
        AddTooltipPostCall = function(tooltipType, callback)
            local callbacks = Mock.tooltipPostCalls[tooltipType]
            if not callbacks then
                callbacks = {}
                Mock.tooltipPostCalls[tooltipType] = callbacks
            end
            callbacks[#callbacks + 1] = callback
            Mock.trace.tooltipPostCallRegistrations = Mock.trace.tooltipPostCallRegistrations + 1
        end,
    }
    GameTooltip = createGameTooltip()
    C_CVar = {
        GetCVar = function(name)
            return Mock.cvars[name]
        end,
        SetCVar = function(name, value)
            if Mock.cvars[name] == nil then
                return false
            end
            Mock.cvars[name] = tostring(value)
            return true
        end,
    }
    GetActionInfo = function(slot)
        local action = Mock.macroActions[slot]
        if not action then
            return nil
        end
        return "macro", action.actionID, action.subType
    end
    GetMacroIndexByName = function(macroName)
        return Mock.macroIDsByName[macroName] or 0
    end
    GetMacroSpell = function(macroReference)
        return Mock.macroSpells[macroReference]
    end
    GetMacroItem = function(macroReference)
        local item = Mock.macroItems[macroReference]
        if not item then
            return nil, nil
        end
        return item.name, item.link
    end
    C_ActionBar = {
        GetActionText = function(slot)
            local action = Mock.macroActions[slot]
            return action and action.macroName or nil
        end,
    }
    C_Item = C_Item or {}
    C_Item.GetItemInfoInstant = function(itemLink)
        return Mock.itemIDsByLink[itemLink]
    end
    issecretvalue = function(value)
        return Mock.secretValues[value] == true
    end
    canaccessvalue = function(value)
        return Mock.secretValues[value] ~= true
    end
    issecrettable = function(value)
        return Mock.secretTables[value] == true
    end
    canaccesstable = function(value)
        return type(value) == "table" and Mock.secretTables[value] ~= true
    end
    hasanysecretvalues = function(value)
        if Mock.secretTables[value] == true then
            return true
        end
        if type(value) ~= "table" then
            return false
        end
        for _, fieldValue in pairs(value) do
            if Mock.secretValues[fieldValue] == true then
                return true
            end
        end
        return false
    end
    C_UnitAuras = {
        GetAuraDataByIndex = function()
            Mock.trace.auraGetterCalls = Mock.trace.auraGetterCalls + 1
            error("12.1 native path called legacy aura getter")
        end,
        GetAuraDataByAuraInstanceID = function()
            Mock.trace.auraGetterCalls = Mock.trace.auraGetterCalls + 1
            error("12.1 native path called legacy aura getter")
        end,
        AddAuraSound = function(trigger, info, throttleSeconds)
            assert(
                trigger == Enum.UnitAuraSoundTrigger.Added
                    or trigger == Enum.UnitAuraSoundTrigger.ApplicationsIncreased
                    or trigger == Enum.UnitAuraSoundTrigger.Removed,
                "known AuraSound trigger required"
            )
            assert(type(info) == "table", "sound info required")
            assert(info.unitToken == "player" or info.unitToken == "target", "known unit token required")
            assert(
                type(info.spellID) == "number" and info.spellID > 0 and info.spellID % 1 == 0,
                "positive integer spellID required"
            )
            local hasFileID = type(info.soundFileID) == "number"
                and info.soundFileID > 0
                and info.soundFileID % 1 == 0
            local hasFileName = type(info.soundFileName) == "string" and info.soundFileName ~= ""
            assert(hasFileID ~= hasFileName, "exactly one AuraSound asset required")
            assert(
                info.outputChannel == nil
                    or (type(info.outputChannel) == "string" and info.outputChannel ~= ""),
                "outputChannel must be a non-empty string"
            )

            local safeThrottle = nil
            if type(throttleSeconds) == "number" and throttleSeconds >= 0 then
                safeThrottle = throttleSeconds
            elseif info and type(info.throttleSeconds) == "number" and info.throttleSeconds >= 0 then
                safeThrottle = info.throttleSeconds
            end

            local call = {
                trigger = trigger,
                info = {
                    unitToken = info.unitToken,
                    spellID = info.spellID,
                    soundFileID = info.soundFileID,
                    soundFileName = info.soundFileName,
                    outputChannel = info.outputChannel,
                    throttleSeconds = safeThrottle,
                },
                throttleSeconds = safeThrottle,
            }
            Mock.trace.addAuraSoundCalls = Mock.trace.addAuraSoundCalls + 1
            Mock.trace.auraSoundCalls[#Mock.trace.auraSoundCalls + 1] = call
            if Mock.auraSoundAddMode == "throw" then
                error("mock AddAuraSound failure")
            elseif Mock.auraSoundAddMode == "returnNil" then
                return nil
            end

            local registrationID = Mock.nextSoundID
            Mock.nextSoundID = registrationID + 1
            Mock.activeSounds[registrationID] = call
            return registrationID
        end,
        RemoveAuraSound = function(registrationID)
            Mock.trace.removeAuraSoundCalls = Mock.trace.removeAuraSoundCalls + 1
            if Mock.auraSoundRemoveMode == "throw" then
                error("mock RemoveAuraSound failure")
            end
            assert(Mock.activeSounds[registrationID], "unknown sound registration")
            Mock.activeSounds[registrationID] = nil
        end,
        GetRefreshCarryOverDuration = function(unit, auraInstanceID)
            if Mock.refreshCarryOverDuration ~= nil then
                return Mock.refreshCarryOverDuration
            end
            return 3.0
        end,
        GetRefreshExtendedDuration = function(unit, auraInstanceID)
            if Mock.refreshExtendedDuration ~= nil then
                return Mock.refreshExtendedDuration
            end
            return 12.0
        end,
        GetAuraBaseDuration = function(unit, auraInstanceID)
            if Mock.auraBaseDuration ~= nil then
                return Mock.auraBaseDuration
            end
            return 10.0
        end,
    }
    C_Timer = {
        NewTimedSignalMap = function(callback)
            Mock.trace.timedSignalMapCreates = (Mock.trace.timedSignalMapCreates or 0) + 1
            local signals = {}
            local map = { callback = callback, signals = signals }
            function map:SignalAt(key, targetTime)
                Mock.trace.timedSignalAtCalls = (Mock.trace.timedSignalAtCalls or 0) + 1
                signals[key] = targetTime
                return true
            end
            function map:SignalAfter(key, delay)
                return self:SignalAt(key, 100 + (delay or 0))
            end
            function map:Cancel(key)
                Mock.trace.timedSignalCancelCalls = (Mock.trace.timedSignalCancelCalls or 0) + 1
                signals[key] = nil
                return true
            end
            function map:Clear()
                Mock.trace.timedSignalClearCalls = (Mock.trace.timedSignalClearCalls or 0) + 1
                for k in pairs(signals) do
                    signals[k] = nil
                end
                return true
            end
            function map:IsNative()
                return true
            end
            return map
        end,
    }
    CreateFrameWithOptions = function(options)
        if type(options) == "table" then
            local f = createGenericFrame(options.frameType, options.name)
            if options.hidden then
                f.shown = false
            end
            return f
        end
        return createGenericFrame("Frame", nil)
    end
    UIParent = createGenericFrame("Frame", "UIParent")
    return Mock
end

function Mock.setCombat(value)
    Mock.inCombat = value == true
end

function Mock.setKeyboardFocus(value)
    Mock.keyboardFocus = value
end

function Mock.setModifiers(controlDown, altDown, shiftDown, metaDown)
    Mock.controlDown = controlDown == true
    Mock.altDown = altDown == true
    Mock.shiftDown = shiftDown == true
    Mock.metaDown = metaDown == true
end

function Mock.setMacroAction(slot, macroID, spellID, itemID)
    local macroName = "Mock Macro " .. tostring(macroID)
    local actionID = spellID or itemID or macroID
    local subType = spellID and "spell" or (itemID and "item" or nil)
    Mock.macroActions[slot] = {
        macroID = macroID,
        macroName = macroName,
        actionID = actionID,
        subType = subType,
    }
    Mock.macroIDsByName[macroName] = macroID
    Mock.macroSpells[macroID] = spellID
    Mock.macroSpells[macroName] = spellID
    if itemID then
        local link = "item:" .. tostring(itemID)
        local item = {
            name = "Mock Item " .. tostring(itemID),
            link = link,
        }
        Mock.macroItems[macroID] = item
        Mock.macroItems[macroName] = item
        Mock.itemIDsByLink[link] = itemID
    else
        Mock.macroItems[macroID] = nil
        Mock.macroItems[macroName] = nil
    end
end

function Mock.setSecretMacroAction(slot, actionID)
    Mock.macroActions[slot] = {
        actionID = actionID,
        subType = nil,
    }
end

function Mock.emitTooltip(typeName, data, processingInfo)
    local tooltipType = Enum.TooltipDataType[typeName]
    assert(tooltipType ~= nil, "unknown tooltip type: " .. tostring(typeName))
    GameTooltip.lines = {}
    GameTooltip.processingInfo = processingInfo
    GameTooltip.currentType = tooltipType
    GameTooltip.shown = true
    Mock.trace.tooltipEmits = Mock.trace.tooltipEmits + 1
    local callbacks = Mock.tooltipPostCalls[tooltipType] or {}
    for index = 1, #callbacks do
        callbacks[index](GameTooltip, data)
    end
    return GameTooltip
end

function Mock.emitRestrictedTooltip(typeName, data)
    local tooltipType = Enum.TooltipDataType[typeName]
    assert(tooltipType ~= nil, "unknown tooltip type: " .. tostring(typeName))
    GameTooltip.lines = {}
    GameTooltip.processingInfo = nil
    GameTooltip.currentType = nil
    GameTooltip.shown = false
    Mock.trace.tooltipEmits = Mock.trace.tooltipEmits + 1
    local callbacks = Mock.tooltipPostCalls[tooltipType] or {}
    for index = 1, #callbacks do
        callbacks[index](restrictedTooltip, data)
    end
    return restrictedTooltip
end

function Mock.setTooltipType(typeName)
    GameTooltip.currentType = Enum.TooltipDataType[typeName]
end

function Mock.recordMenuOpen(source)
    Mock.trace.menuOpens = Mock.trace.menuOpens + 1
    Mock.lastMenuCandidate = {
        kind = source.kind,
        spellID = source.spellID,
        itemID = source.itemID,
        macroID = source.macroID,
    }
end

function Mock.clearMenuCapture()
    Mock.lastMenuCandidate = nil
end

function Mock.recordConfigNotification()
    Mock.trace.configNotifications = Mock.trace.configNotifications + 1
end

function Mock.recordConfigRefresh(kind)
    if kind == "auraContainer" then
        Mock.trace.auraContainerRefreshes = Mock.trace.auraContainerRefreshes + 1
    elseif kind == "aura" then
        Mock.trace.auraRefreshes = Mock.trace.auraRefreshes + 1
    elseif kind == "cooldown" then
        Mock.trace.cooldownRefreshes = Mock.trace.cooldownRefreshes + 1
    elseif kind == "item" then
        Mock.trace.itemRefreshes = Mock.trace.itemRefreshes + 1
    elseif kind == "layout" then
        Mock.trace.layoutRefreshes = Mock.trace.layoutRefreshes + 1
    else
        error("unknown config refresh kind")
    end
end

function Mock.resetTooltipScenario()
    Mock.inCombat = false
    Mock.keyboardFocus = nil
    Mock.controlDown = false
    Mock.altDown = false
    Mock.shiftDown = false
    Mock.metaDown = false
    Mock.macroActions = {}
    Mock.macroSpells = {}
    Mock.macroItems = {}
    Mock.macroIDsByName = {}
    Mock.itemIDsByLink = {}
    Mock.lastMenuCandidate = nil
    if GameTooltip then
        GameTooltip.lines = {}
        GameTooltip.processingInfo = nil
        GameTooltip.currentType = nil
        GameTooltip.shown = false
        GameTooltip.owner = nil
        GameTooltip.anchor = nil
        GameTooltip.lastSpellID = nil
        GameTooltip.lastItemID = nil
    end
end

function Mock.setTooltipShown(value)
    GameTooltip.shown = value == true
end


function Mock.getGameTooltipState()
    return {
        shown = GameTooltip.shown == true,
        owner = GameTooltip.owner,
        anchor = GameTooltip.anchor,
        lastSpellID = GameTooltip.lastSpellID,
        lastItemID = GameTooltip.lastItemID,
    }
end
function Mock.getTooltipLines()
    return GameTooltip.lines
end

function Mock.createSecretTooltipData()
    local value = setmetatable({}, {
        __index = function()
            Mock.trace.secretTooltipReads = Mock.trace.secretTooltipReads + 1
            error("secret tooltip data read")
        end,
    })
    Mock.secretTables[value] = true
    return value
end

function Mock.createSecretScalar()
    local function recordOperation()
        Mock.trace.secretScalarOperations = Mock.trace.secretScalarOperations + 1
    end
    local value = setmetatable({}, {
        __index = function()
            recordOperation()
            return nil
        end,
        __tostring = function()
            recordOperation()
            return "<secret>"
        end,
        __concat = function()
            recordOperation()
            return "<secret>"
        end,
        __add = function()
            recordOperation()
            return 0
        end,
        __sub = function()
            recordOperation()
            return 0
        end,
        __mul = function()
            recordOperation()
            return 0
        end,
        __div = function()
            recordOperation()
            return 0
        end,
        __lt = function()
            recordOperation()
            return false
        end,
        __le = function()
            recordOperation()
            return false
        end,
        __eq = function()
            recordOperation()
            return false
        end,
    })
    Mock.secretValues[value] = true
    return value
end

function Mock.createSecretKeyGuardedTable()
    local values = {}
    return setmetatable({
        buttons = {},
        enabled = true,
    }, {
        __index = function(_, key)
            if Mock.secretValues[key] == true then
                Mock.trace.secretKeyTableOperations = Mock.trace.secretKeyTableOperations + 1
                error("secret key table read")
            end
            return values[key]
        end,
        __newindex = function(_, key, value)
            if Mock.secretValues[key] == true then
                Mock.trace.secretKeyTableOperations = Mock.trace.secretKeyTableOperations + 1
                error("secret key table write")
            end
            values[key] = value
        end,
    })
end

function Mock.resetTrace()
    resetTrace()
end

function Mock.setChargeStatusBarCapability(textureMode, radialApplied)
    local validTextureModes = {
        accept = true,
        rejectAddon = true,
        rejectAll = true,
    }
    textureMode = textureMode or "accept"
    assert(validTextureModes[textureMode], "invalid StatusBar texture mode")
    Mock.statusBarTextureMode = textureMode
    Mock.statusBarRadialApplied = radialApplied ~= false
end

function Mock.setAuraSoundModes(addMode, removeMode)
    local validModes = {
        success = true,
        returnNil = true,
        throw = true,
    }
    addMode = addMode or "success"
    removeMode = removeMode or "success"
    assert(validModes[addMode], "invalid AuraSound add mode")
    assert(validModes[removeMode], "invalid AuraSound remove mode")
    Mock.auraSoundAddMode = addMode
    Mock.auraSoundRemoveMode = removeMode
end

function Mock.resetAuraSoundScenario()
    Mock.nextSoundID = 1
    Mock.activeSounds = {}
    Mock.auraSoundAddMode = "success"
    Mock.auraSoundRemoveMode = "success"
    resetTrace()
end

function Mock.createAuraButtonForTest()
    return createAuraButton()
end

function Mock.lockAuraButtonForTest(button)
    return lockAuraButton(button)
end

function Mock.setUnitPowerScenario(classToken, values, maximums, secretTypes, secretMaxTypes, specializationID)
    Mock.unitClassToken = classToken or "PALADIN"
    Mock.unitPowerValues = values or {}
    Mock.unitPowerMaxValues = maximums or {}
    Mock.secretPowerTypes = secretTypes or {}
    Mock.secretPowerMaxTypes = secretMaxTypes or {}
    if specializationID ~= nil then
        Mock.specializationID = specializationID
    end
end

function Mock.setRuneCounts(values)
    for index = 1, 6 do
        local value = type(values) == "table" and values[index] or nil
        Mock.runeCounts[index] = value and value > 0 and 1 or 0
    end
end

function Mock.setSpecialization(specializationID, specializationIndex)
    Mock.specializationID = specializationID
    Mock.specializationIndex = specializationIndex or 1
end

function Mock.setForegroundPower(powerType, powerToken)
    Mock.unitPowerType = powerType
    Mock.unitPowerToken = powerToken
end

function Mock.createSecretUnitAuraPayload()
    return setmetatable({}, {
        __index = function()
            Mock.trace.unitAuraPayloadReads = Mock.trace.unitAuraPayloadReads + 1
            error("secret UNIT_AURA payload read")
        end,
    })
end

return Mock
