--[[ EAM_FILE_COMMENTARY
Module: Services/AuraContainerService

責任:
- 只在非戰鬥建立 player/target AuraContainer，套用 AuraSlot/AuraGroup 規則。
- 戰鬥中設定變更只記錄 pending，PLAYER_REGEN_ENABLED 後批次重建一次。

邊界:
- Native Aura 不建立 AuraState，不註冊 UNIT_AURA，不進入 AlertManager/Renderer。
- 公開 API 無 RemoveAuraSlot/RemoveAuraGroup；規則刪除以停用舊容器並重建處理。
]]

local _, EAM = ...
local api = EAM.API
local Constants = EAM.Constants

local AuraContainerService = {
    initialized = false,
    pending = false,
    pendingRevision = nil,
    current = nil,
    petContainer = nil,
    petPending = false,
    lastPetFingerprint = nil,
    petContainerCreatedCount = 0,
    maxPetContainerCreatedCount = 6,
    createdContainerCount = 0,
    maxCreatedContainerCount = 18,
    retiredContainerCount = 0,
    reloadRequired = false,
    rebuildCount = 0,
    failedRebuildCount = 0,
    settingsDirty = false,
    lastPlan = nil,
    lastReason = nil,
}

EAM.Services.AuraContainerService = AuraContainerService

local function inCombat()
    return api.InCombatLockdown and api.InCombatLockdown() == true
end

local function disableContainer(container)
    if not container then
        return
    end
    if container.SetEnabled then
        container:SetEnabled(false)
    end
    if container.Hide then
        container:Hide()
    end
end

local function retireContainers(containers)
    if not containers then
        return
    end
    disableContainer(containers.player)
    disableContainer(containers.target)
    AuraContainerService.retiredContainerCount = AuraContainerService.retiredContainerCount + 2
end

local function createContainer()
    if not api.CreateFrame then
        return nil, "createFrameUnavailable"
    end
    if AuraContainerService.createdContainerCount >= AuraContainerService.maxCreatedContainerCount then
        AuraContainerService.reloadRequired = true
        return nil, "nativeReloadRequired"
    end
    local ok, container = pcall(api.CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    if not ok or not container then
        return nil, "nativeContainerCreationFailed"
    end
    AuraContainerService.createdContainerCount = AuraContainerService.createdContainerCount + 1
    return container
end

local function buildCommonOptions(rule, container, slotIndex)
    local options = {
        templateNames = { "CustomAuraButtonTemplate" },
        initializeFrame = EAM.UI.NativeAuraRenderer.createInitializer(rule, container, slotIndex),
        candidateFilters = rule.candidateFilters,
    }
    local sortRuleEnum = api.UnitAuraSortRule or (_G.Enum and _G.Enum.UnitAuraSortRule) or AuraContainerSortMethod
    if sortRuleEnum and (sortRuleEnum.Default ~= nil or sortRuleEnum.Unsorted ~= nil) then
        options.sortMethod = sortRuleEnum.Default or 0
        options.sortRule = sortRuleEnum.Default or 0
    elseif AuraContainerSortMethod and AuraContainerSortMethod.Default ~= nil then
        options.sortMethod = AuraContainerSortMethod.Default
    end

    local sortDirEnum = api.UnitAuraSortDirection or (_G.Enum and _G.Enum.UnitAuraSortDirection) or AuraContainerSortDirection
    if sortDirEnum and sortDirEnum.Normal ~= nil then
        options.sortDirection = sortDirEnum.Normal
    elseif AuraContainerSortDirection and AuraContainerSortDirection.Normal ~= nil then
        options.sortDirection = AuraContainerSortDirection.Normal
    end
    return options
end

local function setFlowLayoutPadding(container, left, right, top, bottom)
    local ok, method = pcall(function()
        return container.SetFlowLayoutPadding
    end)
    if not ok or type(method) ~= "function" then
        return false
    end
    local applied = pcall(method, container, left, right, top, bottom)
    return applied == true
end

local function configureContainer(container, unit, plan)
    container:SetEnabled(false)
    local moduleController = EAM.Modules and EAM.Modules.ModuleController
    if moduleController and not moduleController.isAuraUnitEnabled(unit) then
        if container.Hide then
            container:Hide()
        end
        return
    end
    container:SetUnit(unit)

    local layout = nil
    local slotIndex = 0
    local ruleList = (unit == "pet" and plan.petRules) or plan.rules or {}
    for index = 1, #ruleList do
        local rule = ruleList[index]
        if rule.unit == unit and rule.backend == Constants.AURA_RULE_NATIVE_SLOT then
            slotIndex = slotIndex + 1
            local options = buildCommonOptions(rule, container, slotIndex)
            container:AddAuraSlot(rule.slotKey, rule.filterString, options)
        elseif rule.unit == unit and rule.backend == Constants.AURA_RULE_NATIVE_GROUP then
            local options = buildCommonOptions(rule, container, nil)
            options.maxFrameCount = (type(rule.maxFrameCount) == "number" and rule.maxFrameCount > 0)
                and rule.maxFrameCount
                or #rule.alertIDs
            options.layout = rule.layout
            container:AddAuraGroup(rule.groupKey, rule.filterString, options)
            container:SetAuraGroupLayout(rule.groupKey, rule.layout)
            layout = rule.layout
        end
    end

    local slotPadding = slotIndex * ((plan.layout and plan.layout.elementWidth or 40) + (plan.layout and plan.layout.elementSpacing or 6))
    setFlowLayoutPadding(container, slotPadding, 0, 0, 0)

    layout = layout or {
        elementWidth = EAM.db and EAM.db.config and EAM.db.config.iconSize or 40,
        elementHeight = EAM.db and EAM.db.config and EAM.db.config.iconSize or 40,
        elementSpacing = EAM.db and EAM.db.config and EAM.db.config.iconSpacing or 6,
    }
    container:SetSize((layout.elementWidth + layout.elementSpacing) * 10, layout.elementHeight * 2)
    local frameKey = (unit == "player" and "selfAura") or (unit == "pet" and "petAlert") or "targetAura"
    local dbFrames = EAM.db and EAM.db.layout and EAM.db.layout.frames
    local frameConfig = dbFrames and dbFrames[frameKey]
    local point = frameConfig and frameConfig.point or "CENTER"
    local x = frameConfig and frameConfig.x or 0
    local y = frameConfig and frameConfig.y or (unit == "player" and 120 or 200)
    container:ClearAllPoints()
    container:SetPoint(point, UIParent, point, x, y)
    container:SetEnabled(true)
    if container.SetUnit then
        container:SetUnit(unit)
    end
    container:Show()
end

local function buildNativeContainers(plan, probeContainer)
    local containers = {
        player = probeContainer,
        target = nil,
    }
    if not containers.player then
        local reason
        containers.player, reason = createContainer()
        if not containers.player then
            return nil, reason
        end
    end

    local reason
    containers.target, reason = createContainer()
    if not containers.target then
        disableContainer(containers.player)
        return nil, reason
    end

    local ok, failure = pcall(function()
        configureContainer(containers.player, "player", plan)
        configureContainer(containers.target, "target", plan)
    end)
    if not ok then
        disableContainer(containers.player)
        disableContainer(containers.target)
        return nil, tostring(failure)
    end
    return containers
end

local function ensureNativeCapability()
    local capability = EAM.Services.AuraCapabilityService
    if capability.isNative() then
        return true, nil
    end
    local probe, reason = createContainer()
    if not probe then
        capability.rejectContainer(reason)
        return false, nil
    end
    if not capability.acceptContainer(probe) then
        disableContainer(probe)
        return false, nil
    end
    return true, probe
end

function AuraContainerService.requestRebuild(reason)
    local capability = EAM.Services.AuraCapabilityService
    if not capability or not capability.initialized then
        return false, "capabilityUnavailable"
    end
    if not EAM.isModernEngineInterface(capability.clientInterface) then
        return false, "legacyBackend"
    end
    if capability.nativeRuntimeAllowed ~= true then
        AuraContainerService.lastReason = capability.limitationReason or "nativeRuntimeUnavailable"
        return false, AuraContainerService.lastReason
    end
    if inCombat() then
        AuraContainerService.pending = true
        AuraContainerService.pendingRevision = EAM.db and EAM.db.revision or 0
        AuraContainerService.lastReason = "combatDeferred"
        return false, "combatDeferred"
    end

    local nativeAvailable, probeContainer = ensureNativeCapability()
    if not nativeAvailable then
        AuraContainerService.lastReason = capability.limitationReason
        return false, capability.limitationReason
    end

    local capabilitySnapshot = capability.getSnapshot()
    local plan = EAM.Managers.AuraRuleCompiler.compile(EAM.db, capabilitySnapshot)
    if AuraContainerService.lastPlan
        and AuraContainerService.lastPlan.fingerprint == plan.fingerprint
        and AuraContainerService.current then
        disableContainer(probeContainer)
        AuraContainerService.pending = false
        AuraContainerService.pendingRevision = nil
        AuraContainerService.reloadRequired = false
        AuraContainerService.settingsDirty = false
        AuraContainerService.lastPlan = plan
        if AuraContainerService.applyContainerPositions then
            AuraContainerService.applyContainerPositions()
        end
        if AuraContainerService.current then
            if AuraContainerService.current.player then
                if AuraContainerService.current.player.SetEnabled then AuraContainerService.current.player:SetEnabled(true) end
                if AuraContainerService.current.player.SetUnit then AuraContainerService.current.player:SetUnit("player") end
                if AuraContainerService.current.player.Show then AuraContainerService.current.player:Show() end
            end
            if AuraContainerService.current.target then
                if AuraContainerService.current.target.SetEnabled then AuraContainerService.current.target:SetEnabled(true) end
                if AuraContainerService.current.target.SetUnit then AuraContainerService.current.target:SetUnit("target") end
                if AuraContainerService.current.target.Show then AuraContainerService.current.target:Show() end
            end
        end
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        if nativeRenderer and nativeRenderer.updateCombatVisibility then
            nativeRenderer.updateCombatVisibility(inCombat())
        end
        local soundService = EAM.Services.AuraSoundService
        if soundService then
            local soundOK, soundReason = soundService.sync(plan, capabilitySnapshot)
            if not soundOK then
                AuraContainerService.lastReason = soundReason or "auraSoundSyncFailed"
                return false, AuraContainerService.lastReason
            end
            if soundReason ~= "unchanged" then
                AuraContainerService.lastReason = soundReason
                return true, soundReason
            end
        end
        if reason == "OPTIONS_MANUAL_REBUILD" then
            local router = EAM.Modules and EAM.Modules.EventRouter
            if router and router.fire then
                router.fire("EAM_AURA_BACKEND_SWITCHED", capabilitySnapshot.selectedBackend, true)
            end
            AuraContainerService.lastReason = "reapplied"
            return true, "reapplied"
        end
        AuraContainerService.lastReason = "unchanged"
        return true, "unchanged"
    end

    if AuraContainerService.current
        and AuraContainerService.createdContainerCount + 2 > AuraContainerService.maxCreatedContainerCount
    then
        AuraContainerService.pending = false
        AuraContainerService.pendingRevision = nil
        AuraContainerService.reloadRequired = true
        AuraContainerService.lastReason = "nativeReloadRequired"
        return false, "nativeReloadRequired"
    end

    local containers, failure = buildNativeContainers(plan, probeContainer)
    if not containers then
        if failure == "nativeReloadRequired" then
            AuraContainerService.reloadRequired = true
        else
            AuraContainerService.failedRebuildCount = AuraContainerService.failedRebuildCount + 1
        end
        AuraContainerService.lastReason = failure or "nativeRebuildFailed"
        return false, AuraContainerService.lastReason
    end

    retireContainers(AuraContainerService.current)
    AuraContainerService.current = containers
    AuraContainerService.lastPlan = plan
    AuraContainerService.rebuildCount = AuraContainerService.rebuildCount + 1
    AuraContainerService.pending = false
    AuraContainerService.pendingRevision = nil
    AuraContainerService.reloadRequired = false
    AuraContainerService.settingsDirty = false
    AuraContainerService.lastReason = reason or "rebuilt"

    if EAM.Services.AuraSoundService then
        local soundOK, soundReason = EAM.Services.AuraSoundService.sync(plan, capabilitySnapshot)
        if not soundOK then
            AuraContainerService.lastReason = soundReason or "auraSoundSyncFailed"
            return false, AuraContainerService.lastReason
        end
    end

    local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
    if nativeRenderer and nativeRenderer.updateCombatVisibility then
        nativeRenderer.updateCombatVisibility(inCombat())
    end
    AuraContainerService.syncPetContainer(plan)

    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and router.fire then
        router.fire("EAM_AURA_BACKEND_SWITCHED", capabilitySnapshot.selectedBackend, true)
    end

    return true, "rebuilt"
end

function AuraContainerService.onModuleToggle(enabled, unit, reason)
    if not AuraContainerService.initialized then
        return true, "notInitialized"
    end
    return AuraContainerService.requestRebuild(
        "MODULE_TOGGLE_" .. tostring(unit) .. "_" .. tostring(reason or enabled)
    )
end

function AuraContainerService.markSettingsDirty(reason)
    AuraContainerService.settingsDirty = true
    AuraContainerService.lastReason = reason or "settingsDirty"
    return true, "settingsDirty"
end

function AuraContainerService.onCombatStart()
    local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
    if nativeRenderer and nativeRenderer.updateCombatVisibility then
        nativeRenderer.updateCombatVisibility(true)
    end
end

function AuraContainerService.onCombatEnd()
    if AuraContainerService.pending or AuraContainerService.settingsDirty then
        AuraContainerService.requestRebuild("PLAYER_REGEN_ENABLED")
    elseif AuraContainerService.petPending and AuraContainerService.lastPlan then
        AuraContainerService.syncPetContainer(AuraContainerService.lastPlan)
    end
    local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
    if nativeRenderer and nativeRenderer.onCombatEnd then
        nativeRenderer.onCombatEnd()
    end
end

function AuraContainerService.onTargetChanged()
    if EAM.recordHotPath then
        EAM.recordHotPath("AuraContainerService.onTargetChanged")
    end
    local Renderer = EAM.UI and EAM.UI.Renderer
    if Renderer and Renderer.clearFrame then
        Renderer.clearFrame(EAM.Constants.ALERT_FRAME_TYPES.targetAura)
    end
    local AlertManager = EAM.Managers and EAM.Managers.AlertManager
    if AlertManager and AlertManager.clearPending then
        AlertManager.clearPending(EAM.Constants.ALERT_FRAME_TYPES.targetAura)
    end

    if not AuraContainerService.current or not AuraContainerService.current.target then
        return
    end
    local container = AuraContainerService.current.target
    if not container then return end

    local moduleController = EAM.Modules and EAM.Modules.ModuleController
    if moduleController and not moduleController.isAuraUnitEnabled("target") then
        if container.Hide then container:Hide() end
        return
    end

    if api.UnitExists and not api.UnitExists("target") then
        if container.Hide then
            container:Hide()
        end
        if container.SetEnabled then
            container:SetEnabled(false)
        end
        return
    end

    if container.SetEnabled then
        container:SetEnabled(false)
        if container.SetUnit then
            container:SetUnit("target")
        end
        container:SetEnabled(true)
    elseif container.SetUnit then
        container:SetUnit("target")
    end
    local okUpdate, updateFunc = pcall(function() return container.Update end)
    if okUpdate and type(updateFunc) == "function" then
        pcall(updateFunc, container)
    end
    local okUpdateAuras, updateAurasFunc = pcall(function() return container.UpdateAuras end)
    if okUpdateAuras and type(updateAurasFunc) == "function" then
        pcall(updateAurasFunc, container)
    end
    if container.Show then
        container:Show()
    end
end

-- Independent lazy pet AuraContainer (does NOT consume player/target createdContainerCount!)
function AuraContainerService.syncPetContainer(plan)
    local activePlan = plan or AuraContainerService.lastPlan
    if not activePlan or activePlan.hasPetRules ~= true then
        if AuraContainerService.petContainer then
            disableContainer(AuraContainerService.petContainer)
        end
        AuraContainerService.petPending = false
        return true, "noPetRules"
    end
    local petExists = (api.UnitExists and api.UnitExists("pet") == true) or (_G.UnitExists and _G.UnitExists("pet") == true) or false
    if not petExists and not activePlan.hasExplicitPetOnlyRules then
        if AuraContainerService.petContainer then
            disableContainer(AuraContainerService.petContainer)
        end
        AuraContainerService.petPending = false
        return true, "noPet"
    end
    if inCombat() then
        AuraContainerService.petPending = true
        return false, "combatDeferred"
    end
    local dbFrames = EAM.db and EAM.db.layout and EAM.db.layout.frames
    local petCfg = dbFrames and dbFrames.petAlert
    local desiredFp = activePlan.petFingerprint
    if AuraContainerService.petContainer and AuraContainerService.lastPetFingerprint == desiredFp then
        local c = AuraContainerService.petContainer
        if c.SetEnabled then pcall(c.SetEnabled, c, true) end
        if c.SetUnit then pcall(c.SetUnit, c, "pet") end
        if c.SetPoint then
            c:ClearAllPoints()
            c:SetPoint(petCfg and petCfg.point or "CENTER", UIParent, petCfg and petCfg.point or "CENTER", petCfg and petCfg.x or -120, petCfg and petCfg.y or 120)
        end
        if c.Show then c:Show() end
        AuraContainerService.petPending = false
        return true, "unchanged"
    end
    if AuraContainerService.petContainer then
        disableContainer(AuraContainerService.petContainer)
        AuraContainerService.petContainer = nil
        AuraContainerService.lastPetFingerprint = nil
    end
    if (AuraContainerService.petContainerCreatedCount or 0) >= (AuraContainerService.maxPetContainerCreatedCount or 6) then
        AuraContainerService.petPending = false
        return false, "petContainerReloadRequired"
    end
    if not api.CreateFrame then return false, "createFrameUnavailable" end
    local okC, created = pcall(api.CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    if not okC or not created then
        return false, "petContainerCreationFailed"
    end
    AuraContainerService.petContainerCreatedCount = (AuraContainerService.petContainerCreatedCount or 0) + 1
    AuraContainerService.petContainer = created
    pcall(configureContainer, created, "pet", activePlan)
    AuraContainerService.lastPetFingerprint = desiredFp
    if created.SetPoint then
        created:ClearAllPoints()
        created:SetPoint(petCfg and petCfg.point or "CENTER", UIParent, petCfg and petCfg.point or "CENTER", petCfg and petCfg.x or -120, petCfg and petCfg.y or 120)
    end
    AuraContainerService.petPending = false
    return true, "synced"
end

function AuraContainerService.onUnitPet(_, unit)
    if unit and unit ~= "player" then return end
    AuraContainerService.syncPetContainer(AuraContainerService.lastPlan)
end

function AuraContainerService.initialize()
    if AuraContainerService.initialized then
        return
    end
    AuraContainerService.initialized = true

    local capability = EAM.Services.AuraCapabilityService
    capability.initialize()
    local router = EAM.Modules.EventRouter
    if router then
        router.register("PLAYER_REGEN_ENABLED", AuraContainerService.onCombatEnd)
        router.register("PLAYER_REGEN_DISABLED", AuraContainerService.onCombatStart)
        router.register("PLAYER_TARGET_CHANGED", AuraContainerService.onTargetChanged)
        router.register("UNIT_PET", AuraContainerService.onUnitPet)
        router.register("PLAYER_SPECIALIZATION_CHANGED", AuraContainerService.requestRebuild)
        router.register("EAM_AURA_CONFIG_CHANGED", AuraContainerService.requestRebuild)
        router.register("EAM_AURA_STYLE_CHANGED", AuraContainerService.requestRebuild)
        router.register("EAM_AURA_SOUND_CHANGED", AuraContainerService.requestRebuild)
        router.register("EAM_FONT_FAMILY_CHANGED", AuraContainerService.requestRebuild)
    end

    if EAM.isModernEngineInterface(capability.clientInterface) then
        AuraContainerService.requestRebuild("initialize")
    end
end

function AuraContainerService.getStatus()
    local capability = EAM.Services.AuraCapabilityService
    local limitationCount = 0
    local rules = AuraContainerService.lastPlan and AuraContainerService.lastPlan.rules or nil
    if rules then
        for ruleIndex = 1, #rules do
            limitationCount = limitationCount + #(rules[ruleIndex].limitations or {})
        end
    end
    return {
        backend = capability and capability.selectedBackend or Constants.AURA_BACKEND_UNSUPPORTED,
        pending = AuraContainerService.pending,
        pendingRevision = AuraContainerService.pendingRevision,
        reloadRequired = AuraContainerService.reloadRequired,
        createdContainerCount = AuraContainerService.createdContainerCount,
        maxCreatedContainerCount = AuraContainerService.maxCreatedContainerCount,
        rebuildCount = AuraContainerService.rebuildCount,
        failedRebuildCount = AuraContainerService.failedRebuildCount,
        settingsDirty = AuraContainerService.settingsDirty,
        retiredContainerCount = AuraContainerService.retiredContainerCount,
        limitationCount = limitationCount,
        lastReason = AuraContainerService.lastReason,
        fingerprint = AuraContainerService.lastPlan and AuraContainerService.lastPlan.fingerprint or nil,
        nativeSlotCount = AuraContainerService.lastPlan and AuraContainerService.lastPlan.nativeSlotCount or 0,
        nativeGroupCount = AuraContainerService.lastPlan and AuraContainerService.lastPlan.nativeGroupCount or 0,
    }
end

function AuraContainerService.applyContainerPositions()
    if not AuraContainerService.current then return end
    local units = { player = "selfAura", target = "targetAura" }
    for unit, frameKey in pairs(units) do
        local container = AuraContainerService.current[unit]
        if container then
            local dbFrames = EAM.db and EAM.db.layout and EAM.db.layout.frames
            local frameConfig = dbFrames and dbFrames[frameKey]
            local point = frameConfig and frameConfig.point or "CENTER"
            local x = frameConfig and frameConfig.x or 0
            local y = frameConfig and frameConfig.y or (unit == "player" and 120 or 200)
            container:ClearAllPoints()
            container:SetPoint(point, UIParent, point, x, y)
        end
    end
end
