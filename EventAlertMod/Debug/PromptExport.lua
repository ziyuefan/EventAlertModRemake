--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Debug/PromptExport
檔案: Debug\PromptExport.lua

理念:
- 將 DebugSnapshot、RuntimeProbe 與 EAM.DebugLog 轉成 AI 可讀、compact JSON-like output。
- 提供可手動複製的 UI 彈出視窗（Debug Export Window），方便玩家全選診斷資訊後回報給 AI。
- 專注於診斷匯出，與 Runtime Taint 保護隔離。

責任:
- 收集環境資訊、EAM 實體框架座標狀態、EventRouter 註冊事件、設定統計、提醒數量、Runtime 狀態、最近 40 條事件運行日誌與邊界警告。
- 建立並管理診斷 UI 視窗、多行 EditBox、捲軸與「全選診斷資訊」按鈕。

資料所有權:
- 擁有除錯視窗與文字框 widgets 的生命週期。
- 擁有 transient string builder buffers。

可變狀態:
- 僅在使用者點擊除錯診斷時 lazy-initialize 視窗並載入字串。

]]
local _, EAM = ...
local Theme = EAM.Theme
local Util = EAM.Util or {}

local PromptExport = {
    frame = nil,
    editBox = nil,
    statusText = nil,
}
EAM.Debug.PromptExport = PromptExport

local function safeJsonStr(val)
    if val == nil then return "null" end
    local s = tostring(val):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", ""):gsub("\n", "\\n")
    return '"' .. s .. '"'
end

-- 產生精簡版 snapshot
function PromptExport.build()
    local snapshot = EAM.Debug.DebugState and EAM.Debug.DebugState.snapshot()
    if not snapshot then
        return "{}"
    end

    local report = snapshot.derived and snapshot.derived.migrationReport
    local initialized = snapshot.environment and snapshot.environment.initialized
    local warnings = snapshot.boundaryWarnings and #snapshot.boundaryWarnings or 0
    local derived = snapshot.derived or {}
    local auraCache = derived.auraCache or {}
    local renderer = derived.renderer or {}
    local hotPath = derived.hotPathMetrics
    local hotPathStr = ""
    if hotPath then
        hotPathStr = ",hotPaths:{calls:" .. tostring(hotPath.totalSessionCalls or 0) .. ",cps:" .. string.format("%.1f", hotPath.callsPerSecond or 0) .. "}"
    end
    local flavor = EAM.isForever and "Forever" or "Retail"
    local iface = EAM.isForever and (EAM.interfaceVersion or 16001) or EAM.Constants.INTERFACE
    return "{environment:{interface:" .. tostring(iface)
        .. ",flavor:\"" .. flavor .. "\",initialized:" .. tostring(initialized)
        .. "},migration:{imported:" .. tostring(report and report.imported or 0)
        .. ",skipped:" .. tostring(report and report.skipped or 0)
        .. "},dbRevision:" .. tostring(derived.dbRevision or 0)
        .. ",auraCache:{player:" .. tostring(auraCache.playerInstances or 0)
        .. ",target:" .. tostring(auraCache.targetInstances or 0)
        .. "},renderer:{visible:" .. tostring(renderer.visibleIcons or 0)
        .. ",deferred:" .. tostring(renderer.deferred or 0)
        .. "}" .. hotPathStr
        .. ",boundaryWarnings:" .. tostring(warnings) .. "}"
end

-- 產生詳盡、漂亮的 JSON-like 除錯資訊
function PromptExport.buildDetailed()
    local buffer = {}
    local function add(text)
        table.insert(buffer, text)
    end

    local snapshot = EAM.Debug.DebugState and EAM.Debug.DebugState.snapshot()
    local probe = EAM.Debug.RuntimeProbe and EAM.Debug.RuntimeProbe.snapshot({ runFrameProbe = false })

    add("{\n")
    add('  "addonVersion": "' .. tostring(EAM.version or "unknown") .. '",\n')

    -- Environment
    add('  "environment": {\n')
    if snapshot and snapshot.environment then
        local env = snapshot.environment
        add('    "interface": ' .. tostring(env.interface or 0) .. ',\n')
        add('    "flavor": "' .. tostring(env.flavor or "Retail") .. '",\n')
        if EAM.isForever then
            add('    "gameFlavor": "Forever",\n')
            add('    "wowProjectID": ' .. tostring(_G.WOW_PROJECT_ID or 0) .. ',\n')
            add('    "clientVersion": "' .. tostring(EAM.clientVersion or "1.60.1") .. '",\n')
            add('    "clientBuild": ' .. tostring(EAM.clientBuild or 0) .. ',\n')
        end
        add('    "initialized": ' .. tostring(env.initialized) .. ',\n')
        add('    "inCombat": ' .. tostring(env.inCombat) .. ',\n')
        add('    "fps": ' .. tostring(env.fps and math.floor(env.fps) or "null") .. ',\n')
        add('    "locale": "' .. tostring(probe and probe.environment and probe.environment.locale or "unknown") .. '"\n')
    else
        add('    "status": "unavailable"\n')
    end
    add('  },\n')

    -- Flow validation summary
    add('  "flowValidation": {\n')
    local flowSummary = snapshot and snapshot.derived and snapshot.derived.flowValidation
    if flowSummary then
        add('    "available": true,\n')
        add('    "total": ' .. tostring(flowSummary.total or 0) .. ',\n')
        add('    "passed": ' .. tostring(flowSummary.passed or 0) .. ',\n')
        add('    "failed": ' .. tostring(flowSummary.failed or 0) .. ',\n')
        add('    "skipped": ' .. tostring(flowSummary.skipped or 0) .. ',\n')
        add('    "pending": ' .. tostring(flowSummary.pending or 0) .. '\n')
    else
        add('    "available": false\n')
    end
    add('  },\n')

    -- EAM Frame 狀態探查
    add('  "alertFrame": {\n')
    local frameNames = { "selfAura", "targetAura", "spellCooldown", "itemCooldown", "classPower", "groundEffect", "totem" }
    local anyExists = false
    local frameInfoBuffer = {}
    for _, fName in ipairs(frameNames) do
        local fObj = _G["EAM_AlertFrame_" .. fName]
        if fObj then
            anyExists = true
            local p, rf, rp, x, y = fObj:GetPoint()
            local isShown = fObj:IsShown() == true
            local alpha = fObj:GetAlpha() or 1
            local scale = fObj:GetScale() or 1
            table.insert(frameInfoBuffer, '    "' .. fName .. '": {\n' ..
                '      "exists": true,\n' ..
                '      "isShown": ' .. tostring(isShown) .. ',\n' ..
                '      "alpha": ' .. tostring(alpha) .. ',\n' ..
                '      "point": "' .. tostring(p or "nil") .. '",\n' ..
                '      "xOffset": ' .. tostring(x or 0) .. ',\n' ..
                '      "yOffset": ' .. tostring(y or 0) .. ',\n' ..
                '      "scale": ' .. tostring(scale) .. '\n' ..
                '    }')
        else
            table.insert(frameInfoBuffer, '    "' .. fName .. '": {\n' ..
                '      "exists": false\n' ..
                '    }')
        end
    end
    add('    "exists": ' .. tostring(anyExists) .. ',\n')
    add(table.concat(frameInfoBuffer, ",\n"))
    add('\n  },\n')

    -- EventRouter 註冊事件探查
    add('  "eventRouter": {\n')
    local eventRouterList = {}
    if EAM.Modules.EventRouter and EAM.Modules.EventRouter.handlers then
        for ev, hd in pairs(EAM.Modules.EventRouter.handlers) do
            table.insert(eventRouterList, '    "' .. ev .. '": ' .. tostring(hd.count or 0))
        end
    end
    add(table.concat(eventRouterList, ",\n"))
    add('\n  },\n')

    -- EAM Config Stats
    add('  "config": {\n')
    local configList = {}
    if EAM.db and EAM.db.config then
        for k, v in pairs(EAM.db.config) do
            if type(v) == "boolean" or type(v) == "number" then
                table.insert(configList, '    "' .. k .. '": ' .. tostring(v))
            elseif type(v) == "string" and string.len(v) < 30 then
                table.insert(configList, '    "' .. k .. '": "' .. v .. '"')
            end
        end
    end
    add(table.concat(configList, ",\n"))
    add('\n  },\n')

    -- Alerts Counts
    local selfCount = 0
    local classCount = 0
    local targetCount = 0
    local spellCdCount = 0
    local itemCdCount = 0

    if EAM.db then
        local saved = EAM.Modules.SavedVariables
        if saved then
            local selfAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "player") or {}
            for _, alert in pairs(selfAlerts) do
                if alert.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS then
                    classCount = classCount + 1
                else
                    selfCount = selfCount + 1
                end
            end
            local targetAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "target") or {}
            for _ in pairs(targetAlerts) do targetCount = targetCount + 1 end

            local cdAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player") or {}
            for _ in pairs(cdAlerts) do spellCdCount = spellCdCount + 1 end

            local itemAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) or {}
            for _ in pairs(itemAlerts) do itemCdCount = itemCdCount + 1 end
        end
    end

    add('  "alertsCount": {\n')
    add('    "selfAura": ' .. selfCount .. ',\n')
    add('    "classAura": ' .. classCount .. ',\n')
    add('    "targetAura": ' .. targetCount .. ',\n')
    add('    "spellCd": ' .. spellCdCount .. ',\n')
    add('    "itemCd": ' .. itemCdCount .. '\n')
    add('  },\n')

    -- Configured Cooldown Alerts
    add('  "configuredCooldowns": [\n')
    local cfgAlertsBuffer = {}
    if EAM.db and EAM.Modules and EAM.Modules.SavedVariables then
        local saved = EAM.Modules.SavedVariables
        local cdAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player") or {}
        for _, alert in pairs(cdAlerts) do
            if alert and alert.id then
                table.insert(cfgAlertsBuffer, '    {' ..
                    '"kind":"spellCooldown",' ..
                    '"id":' .. safeJsonStr(alert.id) .. ',' ..
                    '"spellID":' .. tostring(alert.spellID or 0) .. ',' ..
                    '"enabled":' .. tostring(alert.enabled ~= false) .. ',' ..
                    '"order":' .. tostring(alert.order or 0) .. ',' ..
                    '"customName":' .. safeJsonStr(alert.customName) .. ',' ..
                    '"cooldownPreRender":' .. tostring(alert.cooldownPreRender) .. ',' ..
                    '"showSCDOutsideCombat":' .. tostring(alert.showSCDOutsideCombat) .. ',' ..
                    '"glowSCDWhenUsable":' .. tostring(alert.glowSCDWhenUsable) .. ',' ..
                    '"cooldownRemoveAura":' .. tostring(alert.cooldownRemoveAura) ..
                    '}')
            end
        end
        local itemAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) or {}
        for _, alert in pairs(itemAlerts) do
            if alert and alert.id then
                table.insert(cfgAlertsBuffer, '    {' ..
                    '"kind":"itemCooldown",' ..
                    '"id":' .. safeJsonStr(alert.id) .. ',' ..
                    '"itemID":' .. tostring(alert.itemID or 0) .. ',' ..
                    '"slotID":' .. tostring(alert.slotID or 0) .. ',' ..
                    '"enabled":' .. tostring(alert.enabled ~= false) .. ',' ..
                    '"order":' .. tostring(alert.order or 0) .. ',' ..
                    '"customName":' .. safeJsonStr(alert.customName) .. ',' ..
                    '"cooldownPreRender":' .. tostring(alert.cooldownPreRender) .. ',' ..
                    '"showSCDOutsideCombat":' .. tostring(alert.showSCDOutsideCombat) .. ',' ..
                    '"glowSCDWhenUsable":' .. tostring(alert.glowSCDWhenUsable) .. ',' ..
                    '"cooldownRemoveAura":' .. tostring(alert.cooldownRemoveAura) ..
                    '}')
            end
        end
    end
    add(table.concat(cfgAlertsBuffer, ",\n"))
    add('\n  ],\n')

    -- Configured Aura Alerts
    add('  "configuredAuras": [\n')
    local cfgAurasBuffer = {}
    if EAM.db and EAM.Modules and EAM.Modules.SavedVariables then
        local saved = EAM.Modules.SavedVariables
        local selfAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "player") or {}
        for _, alert in pairs(selfAlerts) do
            if alert and alert.id then
                table.insert(cfgAurasBuffer, '    {' ..
                    '"kind":"selfAura",' ..
                    '"id":' .. safeJsonStr(alert.id) .. ',' ..
                    '"spellID":' .. tostring(alert.spellID or 0) .. ',' ..
                    '"enabled":' .. tostring(alert.enabled ~= false) .. ',' ..
                    '"priority":' .. tostring(alert.priority or 10) .. ',' ..
                    '"customName":' .. safeJsonStr(alert.customName) .. ',' ..
                    '"showName":' .. tostring(alert.showName ~= false) ..
                    '}')
            end
        end
        local targetAlerts = saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "target") or {}
        for _, alert in pairs(targetAlerts) do
            if alert and alert.id then
                table.insert(cfgAurasBuffer, '    {' ..
                    '"kind":"targetAura",' ..
                    '"id":' .. safeJsonStr(alert.id) .. ',' ..
                    '"spellID":' .. tostring(alert.spellID or 0) .. ',' ..
                    '"enabled":' .. tostring(alert.enabled ~= false) .. ',' ..
                    '"priority":' .. tostring(alert.priority or 10) .. ',' ..
                    '"customName":' .. safeJsonStr(alert.customName) .. ',' ..
                    '"showName":' .. tostring(alert.showName ~= false) ..
                    '}')
            end
        end
    end
    add(table.concat(cfgAurasBuffer, ",\n"))
    add('\n  ],\n')

    -- Runtime States
    local auraService = EAM.Services and EAM.Services.AuraService
    local cooldownService = EAM.Services and EAM.Services.CooldownService
    local itemCooldownService = EAM.Services and EAM.Services.ItemCooldownService
    local renderer = EAM.UI and EAM.UI.Renderer

    local auraStatesCount = 0
    if auraService and auraService.states then
        for _ in pairs(auraService.states) do auraStatesCount = auraStatesCount + 1 end
    end
    local cdStatesCount = 0
    if cooldownService and cooldownService.states then
        for _ in pairs(cooldownService.states) do cdStatesCount = cdStatesCount + 1 end
    end
    local itemStatesCount = 0
    if itemCooldownService and itemCooldownService.states then
        for _ in pairs(itemCooldownService.states) do itemStatesCount = itemStatesCount + 1 end
    end

    local memoryCount = collectgarbage and collectgarbage("count") or 0

    local auraActiveList = {}
    if auraService and auraService.states then
        for id, state in pairs(auraService.states) do
            if state.active then
                table.insert(auraActiveList, tostring(state.spellID or id))
            end
        end
    end

    local cdActiveList = {}
    if cooldownService and cooldownService.states then
        for id, state in pairs(cooldownService.states) do
            if state.active then
                table.insert(cdActiveList, tostring(state.spellID or id))
            end
        end
    end

    local itemActiveList = {}
    if itemCooldownService and itemCooldownService.states then
        for id, state in pairs(itemCooldownService.states) do
            if state.active then
                table.insert(itemActiveList, tostring(id))
            end
        end
    end

    local groundActiveList = {}
    local groundService = EAM.Services and EAM.Services.GroundEffectService
    if groundService and groundService.states then
        for id, state in pairs(groundService.states) do
            if state.active then
                table.insert(groundActiveList, tostring(state.spellID or id))
            end
        end
    end

    local totemActiveList = {}
    local totemService = EAM.Services and EAM.Services.TotemService
    if totemService and totemService.states then
        for id, state in pairs(totemService.states) do
            if state.active then
                table.insert(totemActiveList, tostring(id))
            end
        end
    end

    local powerActiveList = {}
    local powerResourceList = {}
    local powerService = EAM.Services and EAM.Services.PlayerResourceService
    local powerStatus = powerService and powerService.getStatus and powerService.getStatus() or nil
    local foregroundPowerType = powerStatus and (powerStatus.foregroundPowerType or powerStatus.activePowerType) or nil
    local foregroundToken = powerStatus and (powerStatus.foregroundToken or powerStatus.activePowerToken) or nil
    local activePowerType = foregroundPowerType
    local activePowerToken = foregroundToken
    local powerResources = powerStatus and powerStatus.resources or nil
    if Util.isReadableTable
        and Util.isReadableTable(powerStatus)
        and Util.isReadableTable(powerResources)
    then
        for index = 1, #powerResources do
            local resource = powerResources[index]
            if Util.isReadableTable(resource)
                and Util.isSafeString(resource.key)
                and Util.isSafeNumber(resource.powerType)
                and Util.isSafeString(resource.token)
                and Util.isSafeString(resource.capability)
                and Util.isSafeBoolean(resource.foreground)
            then
                powerActiveList[#powerActiveList + 1] = tostring(resource.powerType)
                powerResourceList[#powerResourceList + 1] = '{'
                    .. '"key":' .. string.format("%q", resource.key) .. ','
                    .. '"powerType":' .. tostring(resource.powerType) .. ','
                    .. '"token":' .. string.format("%q", resource.token) .. ','
                    .. '"capability":' .. string.format("%q", resource.capability) .. ','
                    .. '"foreground":' .. tostring(resource.foreground)
                    .. '}'
            end
        end
    end

    local managerGlowList = {}
    local alertManager = EAM.Managers and EAM.Managers.AlertManager
    if alertManager and alertManager.glowSpells then
        for spellID, isGlowing in pairs(alertManager.glowSpells) do
            if isGlowing then
                table.insert(managerGlowList, tostring(spellID))
            end
        end
    end

    add('  "runtimeStats": {\n')
    add('    "memoryKB": ' .. string.format("%.1f", memoryCount) .. ',\n')
    add('    "auraStates": ' .. auraStatesCount .. ',\n')
    add('    "cooldownStates": ' .. cdStatesCount .. ',\n')
    add('    "itemCooldownStates": ' .. itemStatesCount .. ',\n')
    add('    "activeAuras": [' .. table.concat(auraActiveList, ",") .. '],\n')
    add('    "activeCooldowns": [' .. table.concat(cdActiveList, ",") .. '],\n')
    add('    "activeItemCooldowns": [' .. table.concat(itemActiveList, ",") .. '],\n')
    add('    "activeGroundEffects": [' .. table.concat(groundActiveList, ",") .. '],\n')
    add('    "activeTotems": [' .. table.concat(totemActiveList, ",") .. '],\n')
    add('    "activeClassPowers": [' .. table.concat(powerActiveList, ",") .. '],\n')
    add('    "classPower": {\n')
    add('      "active": ' .. tostring(powerStatus and powerStatus.active == true) .. ',\n')
    add('      "foregroundPowerType": ' .. (
        Util.isSafeNumber and Util.isSafeNumber(foregroundPowerType) and tostring(foregroundPowerType) or "null"
    ) .. ',\n')
    add('      "foregroundToken": ' .. string.format("%q", (
        Util.isSafeString and Util.isSafeString(foregroundToken) and foregroundToken or ""
    )) .. ',\n')
    add('      "activePowerType": ' .. (
        Util.isSafeNumber and Util.isSafeNumber(activePowerType) and tostring(activePowerType) or "null"
    ) .. ',\n')
    add('      "activePowerToken": ' .. string.format("%q", (
        Util.isSafeString and Util.isSafeString(activePowerToken) and activePowerToken or ""
    )) .. ',\n')
    add('      "trackedResourceCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.trackedResourceCount)
            and powerStatus.trackedResourceCount or 0
    ) .. ',\n')
    add('      "resources": [' .. table.concat(powerResourceList, ",") .. '],\n')
    add('      "pendingRebuild": ' .. tostring(powerStatus and powerStatus.pendingRebuild == true) .. ',\n')
    add('      "rebuildCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.rebuildCount)
            and powerStatus.rebuildCount or 0
    ) .. ',\n')
    add('      "dispatchCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.dispatchCount)
            and powerStatus.dispatchCount or 0
    ) .. ',\n')
    add('      "nativeSinkWriteCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.nativeSinkWriteCount)
            and powerStatus.nativeSinkWriteCount or 0
    ) .. ',\n')
    add('      "numericUpdateCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.numericUpdateCount)
            and powerStatus.numericUpdateCount or 0
    ) .. ',\n')
    add('      "secretDisplayUpdateCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.secretDisplayUpdateCount)
            and powerStatus.secretDisplayUpdateCount or 0
    ) .. ',\n')
    add('      "lastResultClass": ' .. string.format("%q", (
        Util.isSafeString and Util.isSafeString(powerStatus and powerStatus.lastResultClass)
            and powerStatus.lastResultClass or "unavailable"
    )) .. ',\n')
    add('      "unavailableUpdateCount": ' .. tostring(
        Util.isSafeNumber and Util.isSafeNumber(powerStatus and powerStatus.unavailableUpdateCount)
            and powerStatus.unavailableUpdateCount or 0
    ) .. ',\n')
    add('      "rawValuesExposed": false\n')
    add('    },\n')
    local auraContainerService = EAM.Services and EAM.Services.AuraContainerService
    local nativeAuraRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
    local lastPlan = auraContainerService and auraContainerService.lastPlan
    add('    "nativeAura": {\n')
    add('      "initialized": ' .. tostring(auraContainerService and auraContainerService.initialized == true) .. ',\n')
    add('      "createdContainerCount": ' .. tostring(auraContainerService and auraContainerService.createdContainerCount or 0) .. ',\n')
    add('      "rebuildCount": ' .. tostring(auraContainerService and auraContainerService.rebuildCount or 0) .. ',\n')
    add('      "lastReason": ' .. safeJsonStr(auraContainerService and auraContainerService.lastReason) .. ',\n')
    add('      "nativeSlotCount": ' .. tostring(lastPlan and lastPlan.nativeSlotCount or 0) .. ',\n')
    add('      "nativeGroupCount": ' .. tostring(lastPlan and lastPlan.nativeGroupCount or 0) .. ',\n')
    add('      "initializedButtonCount": ' .. tostring(nativeAuraRenderer and nativeAuraRenderer.initializedButtonCount or 0) .. '\n')
    add('    },\n')
    -- Cooldown Service Detailed States
    add('  "cooldownStatesDetail": [\n')
    local cdStatesDetailBuffer = {}
    if cooldownService and cooldownService.states then
        for id, state in pairs(cooldownService.states) do
            table.insert(cdStatesDetailBuffer, '    {' ..
                '"id":' .. safeJsonStr(state.id or id) .. ',' ..
                '"kind":"spellCooldown",' ..
                '"spellID":' .. tostring(state.spellID or 0) .. ',' ..
                '"active":' .. tostring(state.active == true) .. ',' ..
                '"shown":' .. tostring(state.shown == true) .. ',' ..
                '"isPlaceholder":' .. tostring(state.isPlaceholder == true) .. ',' ..
                '"isDesaturated":' .. tostring(state.isDesaturated == true) .. ',' ..
                '"usableGlow":' .. tostring(state.usableGlow == true) .. ',' ..
                '"order":' .. tostring(state.order or 0) .. ',' ..
                '"name":' .. safeJsonStr(state.name) .. ',' ..
                '"icon":' .. safeJsonStr(state.icon) ..
                '}')
        end
    end
    if itemCooldownService and itemCooldownService.states then
        for id, state in pairs(itemCooldownService.states) do
            table.insert(cdStatesDetailBuffer, '    {' ..
                '"id":' .. safeJsonStr(state.id or id) .. ',' ..
                '"kind":"itemCooldown",' ..
                '"itemID":' .. tostring(state.itemID or 0) .. ',' ..
                '"slotID":' .. tostring(state.slotID or 0) .. ',' ..
                '"active":' .. tostring(state.active == true) .. ',' ..
                '"shown":' .. tostring(state.shown == true) .. ',' ..
                '"isPlaceholder":' .. tostring(state.isPlaceholder == true) .. ',' ..
                '"isDesaturated":' .. tostring(state.isDesaturated == true) .. ',' ..
                '"usableGlow":' .. tostring(state.usableGlow == true) .. ',' ..
                '"order":' .. tostring(state.order or 0) .. ',' ..
                '"name":' .. safeJsonStr(state.name) .. ',' ..
                '"icon":' .. safeJsonStr(state.icon) ..
                '}')
        end
    end
    add(table.concat(cdStatesDetailBuffer, ",\n"))
    add('\n  ],\n')

    add('    "managerGlowSpells": [' .. table.concat(managerGlowList, ",") .. '],\n')
    add('    "renderer": {\n')
    local visibleIconsCount = 0
    local anyLayoutDirty = false
    if renderer and renderer.frames then
        for _, fState in pairs(renderer.frames) do
            visibleIconsCount = visibleIconsCount + (fState.orderCount or 0)
            if fState.layoutDirty then
                anyLayoutDirty = true
            end
        end
    end
    local frameIconsInfo = {}
    if renderer and renderer.frames then
        for fName, fState in pairs(renderer.frames) do
            local iconList = {}
            local parentObj = fState.parent or _G["EAM_AlertFrame_" .. fName]
            local parentShown = parentObj and parentObj.IsShown and parentObj:IsShown() == true or false
            local parentAlpha = parentObj and parentObj.GetAlpha and parentObj:GetAlpha() or 0
            local parentW = parentObj and parentObj.GetWidth and math.floor(parentObj:GetWidth()) or 0
            local parentH = parentObj and parentObj.GetHeight and math.floor(parentObj:GetHeight()) or 0
            local pPoint, _, _, pX, pY = parentObj and parentObj.GetPoint and parentObj:GetPoint() or nil

            for index = 1, fState.orderCount do
                local id = fState.order[index]
                local icon = fState.icons[id]
                if icon then
                    local renderInfo = icon.rendered or {}
                    local iconShown = icon.IsShown and icon:IsShown() == true or false
                    local iconAlpha = icon.GetAlpha and icon:GetAlpha() or 0
                    local texObj = icon.texture
                    local texVal = texObj and texObj.GetTexture and texObj:GetTexture()
                    local desat = texObj and texObj.IsDesaturated and texObj:IsDesaturated() == true or false
                    local nameObj = icon.nameText
                    local nameVal = nameObj and nameObj.GetText and nameObj:GetText() or ""
                    local nameShown = nameObj and nameObj.IsShown and nameObj:IsShown() == true or false

                    table.insert(iconList, '{' ..
                        '"id":' .. safeJsonStr(id) .. ',' ..
                        '"alertOrder":' .. tostring(icon.alertOrder or 0) .. ',' ..
                        '"isShown":' .. tostring(iconShown) .. ',' ..
                        '"alpha":' .. tostring(iconAlpha) .. ',' ..
                        '"layoutAlpha":' .. tostring(renderInfo.layoutAlpha or 0) .. ',' ..
                        '"layoutX":' .. tostring(renderInfo.layoutX or 0) .. ',' ..
                        '"layoutY":' .. tostring(renderInfo.layoutY or 0) .. ',' ..
                        '"texture":' .. safeJsonStr(texVal) .. ',' ..
                        '"desaturated":' .. tostring(desat) .. ',' ..
                        '"nameText":' .. safeJsonStr(nameVal) .. ',' ..
                        '"nameShown":' .. tostring(nameShown) ..
                        '}')
                end
            end
            table.insert(frameIconsInfo, '        "' .. fName .. '": {\n' ..
                '          "parentShown": ' .. tostring(parentShown) .. ',\n' ..
                '          "parentAlpha": ' .. tostring(parentAlpha) .. ',\n' ..
                '          "parentSize": "' .. tostring(parentW) .. 'x' .. tostring(parentH) .. '",\n' ..
                '          "parentPoint": "' .. tostring(pPoint or "nil") .. ' (' .. tostring(math.floor(pX or 0)) .. ',' .. tostring(math.floor(pY or 0)) .. ')",\n' ..
                '          "orderCount": ' .. tostring(fState.orderCount or 0) .. ',\n' ..
                '          "icons": [' .. table.concat(iconList, ",") .. ']\n' ..
                '        }')
        end
    end
    add('      "visibleIcons": ' .. tostring(visibleIconsCount) .. ',\n')
    add('      "deferred": ' .. tostring(renderer and renderer.deferredCount or 0) .. ',\n')
    add('      "layoutDirty": ' .. tostring(anyLayoutDirty) .. ',\n')
    add('      "frameIcons": {\n')
    add(table.concat(frameIconsInfo, ",\n"))
    add('\n      }\n')
    add('    }\n')
    add('  },\n')

    -- Hot Path Profiling Metrics
    add('  "hotPathMetrics": {\n')
    local perf = EAM.Modules and EAM.Modules.Performance
    local snap = perf and perf.getSnapshot and perf.getSnapshot()
    if snap then
        add('    "sessionDurationSeconds": ' .. string.format("%.2f", snap.sessionDuration or 0) .. ',\n')
        add('    "totalSessionCalls": ' .. tostring(snap.totalSessionCalls or 0) .. ',\n')
        add('    "callsPerSecond": ' .. string.format("%.2f", snap.callsPerSecond or 0) .. ',\n')

        -- Top Hot Paths
        add('    "topHotPaths": [\n')
        local topList = {}
        local topLimit = math.min(15, #snap.topPaths)
        for i = 1, topLimit do
            local item = snap.topPaths[i]
            table.insert(topList, '      {"rank": ' .. tostring(i) ..
                ', "key": "' .. tostring(item.key) .. '"' ..
                ', "sessionCount": ' .. tostring(item.count) ..
                ', "cps": ' .. string.format("%.2f", item.cps or 0) ..
                ', "cumulativeCount": ' .. tostring(item.cumulativeCount or item.count) .. '}')
        end
        add(table.concat(topList, ",\n"))
        add('\n    ],\n')

        -- Session dictionary
        add('    "session": {\n')
        local sessList = {}
        for k, v in pairs(snap.hotPaths or {}) do
            table.insert(sessList, '      "' .. tostring(k) .. '": ' .. tostring(v))
        end
        add(table.concat(sessList, ",\n"))
        add('\n    },\n')

        -- Cumulative dictionary
        add('    "cumulative": {\n')
        local cumList = {}
        for k, v in pairs(snap.cumulative or {}) do
            table.insert(cumList, '      "' .. tostring(k) .. '": ' .. tostring(v))
        end
        add(table.concat(cumList, ",\n"))
        add('\n    },\n')

        -- Native Engine Profiler
        local eng = snap.engineProfiler or {}
        add('    "engineProfiler": {\n')
        add('      "supported": ' .. tostring(eng.supported == true) .. ',\n')
        add('      "enabled": ' .. tostring(eng.enabled == true) .. ',\n')
        add('      "recentMs": ' .. string.format("%.4f", eng.recentMs or 0) .. ',\n')
        add('      "sessionMs": ' .. string.format("%.4f", eng.sessionMs or 0) .. ',\n')
        add('      "encounterMs": ' .. string.format("%.4f", eng.encounterMs or 0) .. ',\n')
        add('      "peakMs": ' .. string.format("%.4f", eng.peakMs or 0) .. ',\n')
        add('      "lastMs": ' .. string.format("%.4f", eng.lastMs or 0) .. ',\n')
        add('      "over1Ms": ' .. tostring(eng.over1Ms or 0) .. ',\n')
        add('      "over5Ms": ' .. tostring(eng.over5Ms or 0) .. ',\n')
        add('      "reason": ' .. safeJsonStr(eng.reason) .. '\n')
        add('    }\n')
    else
        add('    "status": "unavailable"\n')
    end
    add('  },\n')

    -- Runtime Debug Logs
    add('  "debugLogs": [\n')
    local logList = {}
    if EAM.DebugLog then
        for i = 1, #EAM.DebugLog do
            local escaped = string.gsub(EAM.DebugLog[i], '"', '\\"')
            table.insert(logList, '    "' .. escaped .. '"')
        end
    end
    add(table.concat(logList, ",\n"))
    add('\n  ],\n')

    -- Cooldown & Override Flight Trace
    add('  "cooldownTrace": [\n')
    local traceBuffer = {}
    local cdTrace = EAM.Debug and EAM.Debug.CooldownTrace
    if cdTrace and cdTrace.entries and cdTrace.count > 0 then
        local max = cdTrace.maxEntries or 300
        local count = cdTrace.count
        local startIndex = (count == max) and (cdTrace.head + 1) or 1
        for i = 0, count - 1 do
            local idx = ((startIndex - 1 + i) % max) + 1
            local entry = cdTrace.entries[idx]
            if entry then
                local detailsStr = ""
                if type(entry.details) == "table" then
                    local dParts = {}
                    for k, v in pairs(entry.details) do
                        table.insert(dParts, tostring(k) .. "=" .. tostring(v))
                    end
                    detailsStr = table.concat(dParts, ", ")
                elseif entry.details then
                    detailsStr = tostring(entry.details)
                end
                local cdStr = "null"
                if entry.cd then
                    cdStr = string.format('{"startTime":%.2f,"duration":%.2f,"isOnGCD":%s,"isEnabled":%s}',
                        entry.cd.startTime or 0, entry.cd.duration or 0, tostring(entry.cd.isOnGCD), tostring(entry.cd.isEnabled))
                end
                table.insert(traceBuffer, string.format('    {"time":%s,"event":%s,"spellID":%s,"spellName":%s,"overrideID":%s,"cd":%s,"details":%s}',
                    safeJsonStr(entry.time),
                    safeJsonStr(entry.event),
                    tostring(entry.spellID or 0),
                    safeJsonStr(entry.spellName),
                    tostring(entry.overrideID or "null"),
                    cdStr,
                    safeJsonStr(detailsStr)
                ))
            end
        end
    end
    add(table.concat(traceBuffer, ",\n"))
    add('\n  ]')
    if EAM.isForever then
        add(',\n  "foreverDiagnostics": {\n')
        local srs = EAM.Services and EAM.Services.SpellRankService
        local rankCount = (srs and srs.getKnownSpellCount and srs.getKnownSpellCount()) or 0
        local pss = EAM.Services and EAM.Services.PlayerStatService
        local rState = pss and pss.getSpiritRegenState and pss.getSpiritRegenState()
        add('    "spellRanksKnown": ' .. tostring(rankCount) .. ',\n')
        add('    "spiritActive": ' .. tostring(rState and rState.isActive) .. ',\n')
        add('    "spiritMP5": ' .. tostring(rState and rState.spiritMP5 or 0) .. ',\n')
        add('    "spiritHP5": ' .. tostring(rState and rState.spiritHP5 or 0) .. '\n')
        add('  }\n')
    else
        add('\n')
    end
    add("}")
    local result = table.concat(buffer)
    if EAM.db then
        local stamp = (date and date("%Y-%m-%d %H:%M:%S")) or "now"
        EAM.db.debugDump = {
            timestamp = stamp,
            report = result,
        }
        if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
            EAM.Modules.SavedVariables.markRevisionChanged()
        end
    end
    return result
end

-- Lazy-initialize除錯視窗 UI
local function createDebugFrame()
    if (EAM.API and EAM.API.InCombatLockdown and EAM.API.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
    then
        return nil, "combatBlocked"
    end
    if PromptExport.frame then
        return PromptExport.frame
    end

    local api = EAM.API
    local f = api.CreateFrame("Frame", "EAM_DebugExportFrame", UIParent, "BackdropTemplate")
    f:SetSize(500, 480)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 }
    })
    f:SetBackdropColor(0.12, 0.08, 0.06, 0.98)
    f:SetBackdropBorderColor(0.8, 0.6, 0.4, 1.0)
    if Theme and Theme.registerFrame then Theme.registerFrame(f, "window") end

    _G["EAM_DebugExportFrame"] = f
    tinsert(UISpecialFrames, "EAM_DebugExportFrame")

    -- 頂部標題
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", f, "TOP", 0, -16)
    title:SetTextColor(0.95, 0.85, 0.4, 1.0)
    EAM.Locale.bindText(title, "EAM_PROMPT_TITLE", "EAM 系統診斷與除錯資訊匯出 (Debug)")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end

    -- 內邊框
    local scrollBG = api.CreateFrame("Frame", nil, f, "BackdropTemplate")
    scrollBG:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -45)
    scrollBG:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 60)
    scrollBG:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    scrollBG:SetBackdropColor(0.05, 0.03, 0.02, 0.9)
    scrollBG:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)

    -- ScrollFrame
    local sf = api.CreateFrame("ScrollFrame", "EAM_DebugExportScrollFrame", scrollBG, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", scrollBG, "TOPLEFT", 8, -8)
    sf:SetPoint("BOTTOMRIGHT", scrollBG, "BOTTOMRIGHT", -28, 8)

    -- ScrollChild 容器
    local scrollChild = api.CreateFrame("Frame", nil, sf)
    scrollChild:SetSize(430, 340)
    sf:SetScrollChild(scrollChild)

    -- EditBox 文字欄位
    local eb = api.CreateFrame("EditBox", nil, scrollChild)
    eb:SetSize(420, 330)
    eb:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 4, -4)
    eb:SetMultiLine(true)
    eb:SetMaxLetters(999999)
    eb:SetFontObject("ChatFontNormal")
    eb:SetAutoFocus(false)

    eb:SetScript("OnTextChanged", function(self)
        local textHeight = self:GetHeight()
        if textHeight < 330 then textHeight = 330 end
        scrollChild:SetHeight(textHeight + 10)
    end)

    eb:SetScript("OnEscapePressed", function(self)
        f:Hide()
    end)

    PromptExport.editBox = eb

    -- 狀態提示字串 (綠色)
    local statusText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 46)
    statusText:SetTextColor(0.2, 1.0, 0.2, 1.0)
    statusText:SetText("")
    PromptExport.statusText = statusText

    -- 底部按鈕 1: 聚焦並全選，玩家再按 Ctrl+C
    local copyBtn = api.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(copyBtn) end
    copyBtn:SetSize(180, 26)
    copyBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 18)
    EAM.Locale.bindText(copyBtn, "EAM_PROMPT_COPY_SELECT", "全選診斷資訊")
    copyBtn:SetScript("OnClick", function()
        local prepared = EAM.Util.prepareEditBoxManualCopy(eb)
        if prepared then
            statusText:SetText(EAM.L.EAM_PROMPT_COPY_SELECTED or "|cff20ff20診斷資訊已全選；請按 Ctrl+C 複製後回報。|r")
        else
            statusText:SetText(EAM.L.EAM_COPY_SELECTION_FAILED or "無法全選文字，請手動按 Ctrl+A、Ctrl+C。")
        end
    end)

    -- 底部按鈕 2: 重新整理
    local refreshBtn = api.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(refreshBtn) end
    refreshBtn:SetSize(100, 26)
    refreshBtn:SetPoint("LEFT", copyBtn, "RIGHT", 10, 0)
    EAM.Locale.bindText(refreshBtn, "EAM_PROMPT_REFRESH", "重新整理")
    refreshBtn:SetScript("OnClick", function()
        eb:SetText(PromptExport.buildDetailed())
        eb:HighlightText()
        statusText:SetText("")
    end)

    -- 底部按鈕 3: 關閉視窗
    local closeBtn = api.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(closeBtn) end
    closeBtn:SetSize(100, 26)
    closeBtn:SetPoint("LEFT", refreshBtn, "RIGHT", 10, 0)
    EAM.Locale.bindText(closeBtn, "EAM_PROMPT_CLOSE", "關閉視窗")
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    PromptExport.frame = f
    return f
end

-- 開啟除錯診斷與匯出視窗
function PromptExport.openWindow(customText)
    if (EAM.API and EAM.API.InCombatLockdown and EAM.API.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
    then
        print("|cff00ff96EAM|r " .. ((EAM.L and EAM.L.EAM_CTX_COMBAT_BLOCKED) or "戰鬥中無法開啟此視窗。"))
        return false, "combatBlocked"
    end
    local f = createDebugFrame()
    if not f then return false, "frameUnavailable" end

    if not customText and f:IsShown() then
        f:Hide()
    else
        f:Show()
        if PromptExport.editBox then
            local text = (type(customText) == "string" and customText ~= "") and customText or PromptExport.buildDetailed()
            PromptExport.editBox:SetText(text)
            PromptExport.editBox:HighlightText()
        end
        if PromptExport.statusText then
            PromptExport.statusText:SetText("")
        end
    end
    return true, "opened"
end
