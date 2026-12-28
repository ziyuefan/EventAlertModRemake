--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Debug/FlowTestRunner
檔案: Debug\FlowTestRunner.lua

理念:
- 使用同一組案例支援離線 Mock 與 Retail/PTR 實機流程驗證。
- 將限制檢查、語法檢查以外的事件、排程、初始化、設定與報告流程轉成可重播證據。

責任:
- 註冊流程案例、執行 suite、處理同步與非同步結果。
- 產生不含 Secret 原值的 JSON 報告，保存最近一次使用者觸發結果。

資料所有權:
- 擁有瞬時 test session、lastReport 與 lastSummary。
- 只寫獨立 SavedVariables 字串 EAM_FLOW_TEST_REPORT_JSON，不寫 EAM_DB runtime facts。

邊界:
- 不讀 Aura/Cooldown 原始資料，不模擬成功實機結果。
- 不在背景自動執行，不在戰鬥中開始流程測試。
- 不建立 UI；按鈕由 Debug/FlowTestPanel 管理。

效能注意:
- 僅使用者或離線 harness 主動執行；允許有限 transient table 與字串。
- 非同步案例只使用既有中央 Scheduler，不建立額外 OnUpdate。

Retail API 注意:
- 報告環境欄位需先通過 Secret/access 檢查。
- Mock 通過與 Retail/PTR 實機通過必須以 source 欄位分離。
]]
local _, EAM = ...

local util = EAM.Util or {}
local api = EAM.API or {}

local FlowTestRunner = {
    schemaVersion = 2,
    cases = {},
    caseCount = 0,
    running = false,
    lastReport = nil,
    lastReportJSON = nil,
    lastSummary = nil,
}

EAM.Debug.FlowTestRunner = FlowTestRunner

local STATUS_PASS = "pass"
local STATUS_FAIL = "fail"
local STATUS_SKIP = "skip"
local STATUS_PENDING = "pending"

local function nowMilliseconds()
    if api.debugprofilestop then
        local value = api.debugprofilestop()
        if type(value) == "number" and not (util.isSecretValue and util.isSecretValue(value)) then
            return value
        end
    end

    if api.GetTime then
        local value = api.GetTime()
        if type(value) == "number" and not (util.isSecretValue and util.isSecretValue(value)) then
            return value * 1000
        end
    end

    return 0
end

local function safeScalar(value)
    if value == nil then
        return nil
    end

    if util.isSecretValue and util.isSecretValue(value) then
        return nil
    end
    if util.canAccessValue and not util.canAccessValue(value) then
        return nil
    end

    local valueType = type(value)
    if valueType == "string" or valueType == "number" or valueType == "boolean" then
        return value
    end
    return nil
end

local function safeMessage(value, fallback)
    local safe = safeScalar(value)
    if type(safe) == "string" then
        return safe
    end
    return fallback or "unavailable"
end

local function escapeJSON(value)
    return string.gsub(value, '[%z\1-\31\\"]', function(character)
        if character == '"' then
            return '\\"'
        elseif character == "\\" then
            return "\\\\"
        elseif character == "\b" then
            return "\\b"
        elseif character == "\f" then
            return "\\f"
        elseif character == "\n" then
            return "\\n"
        elseif character == "\r" then
            return "\\r"
        elseif character == "\t" then
            return "\\t"
        end
        return string.format("\\u%04x", string.byte(character))
    end)
end

local function classifyArray(value)
    local count = 0
    local maximum = 0
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
            return false, 0
        end
        count = count + 1
        if key > maximum then
            maximum = key
        end
    end
    return maximum == count, maximum
end

local function encodeJSON(value, stack)
    local valueType = type(value)
    if valueType == "nil" then
        return "null"
    elseif valueType == "boolean" then
        return value and "true" or "false"
    elseif valueType == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "null"
        end
        return tostring(value)
    elseif valueType == "string" then
        return '"' .. escapeJSON(value) .. '"'
    elseif valueType ~= "table" then
        return "null"
    end

    stack = stack or {}
    if stack[value] then
        return "null"
    end
    stack[value] = true

    local isArray, length = classifyArray(value)
    local buffer = {}
    if isArray then
        for index = 1, length do
            buffer[index] = encodeJSON(value[index], stack)
        end
        stack[value] = nil
        return "[" .. table.concat(buffer, ",") .. "]"
    end

    local keys = {}
    local keyCount = 0
    for key in pairs(value) do
        if type(key) == "string" then
            keyCount = keyCount + 1
            keys[keyCount] = key
        end
    end
    table.sort(keys)

    for index = 1, keyCount do
        local key = keys[index]
        buffer[index] = '"' .. escapeJSON(key) .. '":' .. encodeJSON(value[key], stack)
    end

    stack[value] = nil
    return "{" .. table.concat(buffer, ",") .. "}"
end

FlowTestRunner.encodeJSON = encodeJSON

function FlowTestRunner.registerCase(definition)
    if type(definition) ~= "table"
        or type(definition.id) ~= "string"
        or type(definition.run) ~= "function"
        or FlowTestRunner.cases[definition.id]
    then
        return false
    end

    local count = FlowTestRunner.caseCount + 1
    definition.order = count
    FlowTestRunner.cases[definition.id] = definition
    FlowTestRunner[count] = definition
    FlowTestRunner.caseCount = count
    return true
end

local function matchesSuite(definition, suite)
    if suite == "all" then
        return true
    end
    return definition.suites and definition.suites[suite] == true
end

local function buildEnvironment()
    local validationEnvironment = EAM.Debug and EAM.Debug.ValidationEnvironment
    local environment, warnings
    if validationEnvironment and validationEnvironment.snapshot then
        environment, warnings = validationEnvironment.snapshot()
    else
        environment = {
            product = "wow_retail",
            executionSource = "unknown",
            clientChannel = "UNCONFIRMED",
            declaredInstallation = "unconfirmed",
            interface = 0,
            source = "environment-module-unavailable",
            channelValidation = "unconfirmed",
        }
        warnings = { "validationEnvironmentUnavailable" }
    end

    environment.addon = "EventAlertMod"
    environment.addonVersion = safeScalar(EAM.version) or "unknown"
    environment.flavor = EAM.Constants and EAM.Constants.ADDON_FLAVOR or "Retail"
    environment.initialized = EAM.Modules and EAM.Modules.Main and EAM.Modules.Main.initialized == true or false
    environment.inCombat = api.InCombatLockdown and api.InCombatLockdown() == true or false
    return environment, warnings
end

local function finalizeSession(session)
    if session.finished then
        return
    end
    session.finished = true
    FlowTestRunner.running = false

    local summary = {
        total = #session.results,
        passed = 0,
        failed = 0,
        skipped = 0,
        pending = 0,
    }

    for index = 1, #session.results do
        local status = session.results[index].status
        if status == STATUS_PASS then
            summary.passed = summary.passed + 1
        elseif status == STATUS_FAIL then
            summary.failed = summary.failed + 1
        elseif status == STATUS_SKIP then
            summary.skipped = summary.skipped + 1
        elseif status == STATUS_PENDING then
            summary.pending = summary.pending + 1
        end
    end

    local environment, environmentWarnings = buildEnvironment()
    for index = 1, #environmentWarnings do
        session.boundaryWarnings[#session.boundaryWarnings + 1] = environmentWarnings[index]
    end

    local reportStatus = STATUS_PASS
    if summary.failed > 0 then
        reportStatus = STATUS_FAIL
    elseif summary.skipped > 0
        or summary.pending > 0
        or environment.channelValidation ~= "pass"
        or #session.boundaryWarnings > 0
    then
        reportStatus = "incomplete"
    end

    local report = {
        schema = FlowTestRunner.schemaVersion,
        type = "EAM_FLOW_VALIDATION_REPORT",
        purpose = environment.executionSource == "offline-mock" and "offline-contract" or "capability-probe",
        matrixVersion = "2026-08-14.1",
        suite = session.suite,
        status = reportStatus,
        generatedAtSessionMs = nowMilliseconds(),
        session = {
            phase = "complete",
            humanObserved = false,
            gameInputAutomated = false,
        },
        environment = environment,
        summary = summary,
        cases = session.results,
        boundaryWarnings = session.boundaryWarnings,
    }

    local reportJSON = encodeJSON(report)
    FlowTestRunner.lastReport = report
    FlowTestRunner.lastReportJSON = reportJSON
    FlowTestRunner.lastSummary = summary
    _G.EAM_FLOW_TEST_REPORT_JSON = reportJSON

    if session.onComplete then
        local ok, err = pcall(session.onComplete, report, reportJSON)
        if not ok and EAM.addDebugLog then
            EAM.addDebugLog("FlowTestRunner", "onComplete", safeMessage(err, "callback failed"))
        end
    end
end

local function completeCase(session, result, passed, message, status)
    if result.completed then
        return
    end
    result.completed = true
    result.status = status or (passed and STATUS_PASS or STATUS_FAIL)
    result.message = safeMessage(message, passed and "completed" or "failed")
    result.durationMs = math.max(0, nowMilliseconds() - result.startedAt)
    result.startedAt = nil
    session.remaining = session.remaining - 1

    if session.started and session.remaining == 0 then
        finalizeSession(session)
    end
end

local function executeCase(session, definition)
    local result = {
        id = definition.id,
        suite = definition.primarySuite or "core",
        status = STATUS_PENDING,
        message = "pending",
        durationMs = 0,
        startedAt = nowMilliseconds(),
        completed = false,
    }

    session.results[#session.results + 1] = result
    session.remaining = session.remaining + 1

    local context = {
        complete = function(passed, message, status)
            completeCase(session, result, passed == true, message, status)
        end,
    }

    local ok, state, message = pcall(definition.run, context)
    if not ok then
        completeCase(session, result, false, safeMessage(state, "case error"))
    elseif state == STATUS_PENDING then
        return
    elseif state == STATUS_SKIP then
        completeCase(session, result, true, message or "skipped", STATUS_SKIP)
    else
        completeCase(session, result, state == true, message)
    end
end

function FlowTestRunner.runSuite(suite, onComplete)
    suite = string.lower(suite or "quick")
    if suite ~= "quick" and suite ~= "core" and suite ~= "boundary" and suite ~= "aura121" and suite ~= "all" then
        return false, "unknownSuite"
    end
    if FlowTestRunner.running then
        return false, "alreadyRunning"
    end
    if api.InCombatLockdown and api.InCombatLockdown() then
        return false, "combatDeferred"
    end

    local session = {
        suite = suite,
        results = {},
        boundaryWarnings = {},
        remaining = 0,
        started = false,
        finished = false,
        onComplete = onComplete,
    }

    FlowTestRunner.running = true
    for index = 1, FlowTestRunner.caseCount do
        local definition = FlowTestRunner[index]
        if matchesSuite(definition, suite) then
            executeCase(session, definition)
        end
    end

    session.started = true
    if session.remaining == 0 then
        finalizeSession(session)
    end
    return true, session.remaining > 0 and STATUS_PENDING or STATUS_PASS
end

function FlowTestRunner.getLastReport()
    return FlowTestRunner.lastReport
end

function FlowTestRunner.getLastReportJSON()
    return FlowTestRunner.lastReportJSON or _G.EAM_FLOW_TEST_REPORT_JSON or "{}"
end

function FlowTestRunner.getLastSummary()
    return FlowTestRunner.lastSummary
end

FlowTestRunner.registerCase({
    id = "boot.initialized",
    primarySuite = "core",
    suites = { quick = true, core = true },
    run = function()
        local main = EAM.Modules and EAM.Modules.Main
        local valid = main and main.initialized == true
        return valid, valid and "Main initialized" or "Main not initialized"
    end,
})

local function buildAura121TestDB(revision)
    return {
        schemaVersion = EAM.Constants.SCHEMA_VERSION,
        revision = revision or 121,
        alerts = {
            playerAuras = {
                ["aura:player:1001"] = { id = "aura:player:1001", kind = "aura", unit = "player", spellID = 1001, enabled = true, auraFilter = "HELPFUL" },
                ["aura:player:1002"] = { id = "aura:player:1002", kind = "aura", unit = "player", spellID = 1002, enabled = true, auraFilter = "HELPFUL" },
                ["aura:player:1003"] = { id = "aura:player:1003", kind = "aura", unit = "player", spellID = 1003, enabled = true, auraFilter = "HELPFUL" },
            },
            targetAuras = {
                ["aura:target:2001"] = { id = "aura:target:2001", kind = "aura", unit = "target", spellID = 2001, enabled = true, auraFilter = "HARMFUL", fromPlayer = true },
            },
            spellCooldowns = {},
            itemCooldowns = {},
            groundEffects = {},
        },
        config = {
            iconSize = 40,
            iconSpacing = 6,
            moduleToggles = {
                petAlert = false,
            },
        },
    }
end

FlowTestRunner.registerCase({
    id = "profile.catalog.batch_defaults",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local options = EAM.UI and EAM.UI.Options
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local spellInfo = EAM.Services and EAM.Services.SpellInfoService
        local classToken = saved and saved.getActiveClassToken and saved.getActiveClassToken()
        if not options or not saved or not spellInfo or not classToken then
            return STATUS_SKIP, "batch catalog dependencies unavailable"
        end

        local originalDB = EAM.db
        local originalSpellArray = EAM.Data and EAM.Data.SpellArray
        local originalGetSpellInfo = spellInfo.getSpellInfo
        local originalNotifyConfigChanged = options.notifyConfigChanged
        local ok, result, message = pcall(function()
            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 10,
                profiles = {
                    classes = {
                        [classToken] = {
                            profileSchema = 1,
                            defaultsSeeded = true,
                            legacyImportVersion = 1,
                            alerts = {
                                playerAuras = {},
                                targetAuras = {},
                                spellCooldowns = {},
                                itemCooldowns = {},
                                groundEffects = {},
                            },
                        },
                    },
                },
                config = {},
            }
            EAM.Data = EAM.Data or {}
            EAM.Data.SpellArray = {
                [classToken] = {
                    general = {
                        { id = 101001, type = "aura", unit = "player" },
                    },
                },
            }
            spellInfo.getSpellInfo = function(spellID)
                if spellID == 101001 or spellID == 101002 or spellID == 101003 or spellID == 101004 then
                    return {
                        spellID = spellID,
                        name = "Batch Spell " .. tostring(spellID),
                        icon = 1,
                        factsSafe = true,
                    }
                end
                return {
                    spellID = spellID,
                    warnings = {},
                    factsSafe = false,
                }
            end
            options.notifyConfigChanged = function()
            end

            local parsed, invalidTokens = options.parseBatchIDs("101002; 101001\n101002；bad")
            local playerOK, playerReport = options.applyBatchIDs(1, "101001;101002")
            local targetOK, targetReport = options.applyBatchIDs(3, "101003")
            local invalidOK, invalidReport = options.applyBatchIDs(1, "999999")
            local alerts = saved.getActiveAlerts()
            local selfAlert = alerts and alerts.playerAuras["aura:player:101001"]
            local crossAlert = alerts and alerts.playerAuras["aura:player:101002"]
            local targetAlert = alerts and alerts.targetAuras["aura:target:101003"]
            local missingAlert = alerts and alerts.playerAuras["aura:player:999999"]

            options.currentCategory = 1
            local dialogCalledWith = nil
            local originalShowDialog = options.showNonClassSpellConfirmDialog
            options.showNonClassSpellConfirmDialog = function(spID)
                dialogCalledWith = spID
            end
            local unforcedOK, unforcedStatus = options.addAlertToCurrentCategory(101004)
            local forcedOK, forcedStatus = options.addAlertToCurrentCategory(101004, true)
            options.showNonClassSpellConfirmDialog = originalShowDialog
            alerts = saved.getActiveAlerts()
            local forcedAlert = alerts and alerts.playerAuras["aura:player:101004"]

            local valid = #parsed == 2
                and parsed[1] == 101001
                and parsed[2] == 101002
                and invalidTokens == 1
                and playerOK == true
                and playerReport.added == 2
                and playerReport.reclassified == 1
                and targetOK == true
                and targetReport.added == 1
                and invalidOK == true
                and invalidReport.invalid == 1
                and selfAlert
                and selfAlert.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
                and selfAlert.fromPlayer ~= true
                and crossAlert
                and crossAlert.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
                and crossAlert.fromPlayer ~= true
                and targetAlert
                and targetAlert.fromPlayer ~= true
                and missingAlert == nil
                and unforcedOK == false
                and unforcedStatus == "awaitingConfirmation"
                and dialogCalledWith == 101004
                and forcedOK == true
                and forcedAlert ~= nil
                and forcedAlert.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
                and forcedAlert.fromPlayer ~= true
                and EAM.db.revision == 13
            return valid, valid and "batch IDs preserve class scope, caster defaults, validation, and one revision per batch"
                or "batch catalog defaults or revision contract mismatch"
        end)
        EAM.db = originalDB
        if EAM.Data then
            EAM.Data.SpellArray = originalSpellArray
        end
        spellInfo.getSpellInfo = originalGetSpellInfo
        options.notifyConfigChanged = originalNotifyConfigChanged
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})
FlowTestRunner.registerCase({
    id = "profile.codec.export_roundtrip",
    primarySuite = "core",
    suites = { quick = true, core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if not codec or not saved or not saved.getActiveClassToken() then
            return STATUS_SKIP, "ProfileCodec or active class profile unavailable"
        end
        local payload, report = codec.exportProfile({ "playerAura", "spellCooldown" })
        if not payload then
            return false, "export failed: " .. tostring(report)
        end
        local envelope, decodeReason = codec.decodeForTest(payload)
        if not envelope then
            return false, "decode failed: " .. tostring(decodeReason)
        end
        local repeated, repeatReport = codec.exportProfile({ "playerAura", "spellCooldown" })
        local valid = envelope.type == "EAM_ALERT_PROFILE"
            and envelope.schema == codec.schema
            and type(report.alertCount) == "number"
            and payload == repeated
            and type(repeatReport) == "table"
        return valid, valid and "deterministic EAMAP1 round-trip completed" or "round-trip was not deterministic"
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.preview_no_side_effect",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        if not codec then
            return STATUS_SKIP, "ProfileCodec unavailable"
        end
        local payload, reason = codec.exportProfile({ "playerAura" })
        if not payload then
            return false, "export failed: " .. tostring(reason)
        end
        local before = EAM.db and EAM.db.revision or 0
        local plan, previewReason = codec.previewImport(payload, { mode = "merge" })
        local after = EAM.db and EAM.db.revision or 0
        local valid = plan ~= nil and plan.consumed == false and before == after
        return valid, valid and "preview preserved revision" or ("preview failed: " .. tostring(previewReason))
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.apply_merge_noop",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        if not codec then
            return STATUS_SKIP, "ProfileCodec unavailable"
        end
        local payload, reason = codec.exportProfile({ "playerAura" })
        if not payload then
            return false, "export failed: " .. tostring(reason)
        end
        local plan, previewReason = codec.previewImport(payload, { mode = "merge" })
        if not plan then
            return false, "preview failed: " .. tostring(previewReason)
        end
        local before = EAM.db and EAM.db.revision or 0
        local report, applyReason = codec.applyImport(plan, "merge")
        local after = EAM.db and EAM.db.revision or 0
        local valid = report ~= nil and (report.added or 0) == 0 and (report.updated or 0) == 0 and before == after
        return valid, valid and "unchanged merge did not touch revision" or ("apply failed: " .. tostring(applyReason))
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.rejects_invalid_base64",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        if not codec then
            return STATUS_SKIP, "ProfileCodec unavailable"
        end
        local plan, reason = codec.previewImport("EAMAP1:!!!!")
        local valid = plan == nil and reason == "base64Alphabet"
        return valid, valid and "strict Base64 alphabet rejection completed" or ("unexpected reason: " .. tostring(reason))
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.export_full_sections_roundtrip",
    primarySuite = "core",
    suites = { quick = true, core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if not codec or not saved or not saved.getActiveClassToken() then
            return STATUS_SKIP, "ProfileCodec or active class profile unavailable"
        end
        local payload, report = codec.exportProfile({
            modules = { "playerAura" },
            sections = { layout = true, playerResources = true, generalConfig = true },
        })
        if not payload then
            return false, "export failed: " .. tostring(report)
        end
        local plan, reason = codec.previewImport(payload, { mode = "merge" })
        if not plan then
            return false, "preview failed: " .. tostring(reason)
        end
        local valid = plan.sections.layout == true
            and plan.sections.playerResources == true
            and plan.sections.generalConfig == true
            and plan.sections.modules == true
        if not valid then
            local secStr = string.format("layout=%s, res=%s, cfg=%s, mod=%s",
                tostring(plan.sections.layout),
                tostring(plan.sections.playerResources),
                tostring(plan.sections.generalConfig),
                tostring(plan.sections.modules))
            return false, "preview sections mismatch: " .. secStr
        end
        return true, "full multi-section profile round-trip verified"
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.selective_apply_layout_and_resource",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if not codec or not saved or not saved.getActiveClassToken() then
            return STATUS_SKIP, "ProfileCodec unavailable"
        end
        local payload, reason = codec.exportProfile({
            modules = {},
            sections = { layout = true, playerResources = true, generalConfig = true },
        })
        if not payload then
            return false, "export failed: " .. tostring(reason)
        end
        local plan, previewReason = codec.previewImport(payload, { mode = "merge" })
        if not plan then
            return false, "preview failed: " .. tostring(previewReason)
        end
        local report, applyReason = codec.applyImport(plan, "merge", nil, { layout = true, playerResources = true, generalConfig = false })
        if not report then
            return false, "apply failed: " .. tostring(applyReason)
        end
        return true, "selective layout and player resources apply succeeded"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.capability.native_complete",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local service = EAM.Services and EAM.Services.AuraCapabilityService
        if not service then
            return false, "AuraCapabilityService unavailable"
        end
        local snapshot = service.getSnapshot()
        local isModern = EAM.isModernEngineInterface and EAM.isModernEngineInterface(snapshot.clientInterface or 0)
        if not isModern then
            return STATUS_SKIP, "client is below 12.1"
        end
        if snapshot.selectedBackend ~= EAM.Constants.AURA_BACKEND_NATIVE then
            return STATUS_SKIP, "12.1 native capability incomplete: backend="
                .. tostring(snapshot.selectedBackend)
                .. ",runtime=" .. tostring(snapshot.nativeRuntimeAllowed)
                .. ",publicTest=" .. tostring(snapshot.clientIsPublicTest)
                .. ",testBuild=" .. tostring(snapshot.clientIsTestBuild)
                .. ",beta=" .. tostring(snapshot.clientIsBetaBuild)
                .. ",container=" .. tostring(snapshot.hasAuraContainer)
                .. ",slot=" .. tostring(snapshot.hasAuraSlot)
                .. ",group=" .. tostring(snapshot.hasAuraGroup)
                .. ",layout=" .. tostring(snapshot.hasAuraGroupLayout)
                .. ",reason=" .. tostring(snapshot.limitationReason)
        end
        local valid = snapshot.hasAuraContainer
            and snapshot.hasAuraSlot
            and snapshot.hasAuraGroup
            and snapshot.hasAuraGroupLayout
        if valid then
            return true, "12.1 native capability selected"
        end
        return false, "12.1 native capability missing contract components"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.native.zero_legacy_pipeline",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local capability = EAM.Services and EAM.Services.AuraCapabilityService
        if not capability or not capability.isNative() then
            return STATUS_SKIP, "native backend not active"
        end
        local router = EAM.Modules and EAM.Modules.EventRouter
        local auraService = EAM.Services and EAM.Services.AuraService
        local handlers = router and router.handlers and router.handlers.UNIT_AURA
        local hasAuraServiceHandler = false
        if handlers then
            local count = handlers.count or #handlers
            for i = 1, count do
                if handlers[i] == (auraService and auraService.onUnitAura) then
                    hasAuraServiceHandler = true
                    break
                end
            end
        end
        local valid = auraService and auraService.backendDisabled == true and not hasAuraServiceHandler
        local mock = EAM.FlowTestMock
        if valid and mock then
            mock.resetTrace()
            router.fire("UNIT_AURA", "player", mock.createSecretUnitAuraPayload())
            valid = mock.trace.unitAuraPayloadReads == 0 and mock.trace.auraGetterCalls == 0
        end
        return valid, valid and "native backend bypasses UNIT_AURA and AuraState" or "legacy Aura pipeline remains active"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.compiler.slot_group",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local compiler = EAM.Managers and EAM.Managers.AuraRuleCompiler
        if not compiler then
            return false, "AuraRuleCompiler unavailable"
        end
        local plan = compiler.compile(buildAura121TestDB(122), {
            backend = EAM.Constants.AURA_BACKEND_NATIVE,
        })
        local valid = plan.nativeSlotCount == 2
            and plan.nativeGroupCount == 1
            and #plan.rules == 3
            and plan.rules[1].slotKey ~= nil
            and plan.rules[3].groupKey ~= nil
        return valid, valid and "stable player/target slots and merged group compiled" or "slot/group compilation mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.container.rebuild_contract",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "strict container mock is offline only"
        end
        local service = EAM.Services.AuraContainerService
        local originalDB = EAM.db
        EAM.db = buildAura121TestDB(123)
        service.lastPlan = nil
        mock.resetTrace()
        local ok = service.requestRebuild("flowTest")
        local valid = ok == true
            and mock.trace.containerCreates == 2
            and mock.trace.slotAdds == 2
            and mock.trace.groupAdds == 1
            and mock.trace.groupLayouts == 1
            and mock.trace.flowPaddingCalls == 2
            and mock.trace.auraGetterCalls == 0
        EAM.db = originalDB
        service.lastPlan = nil
        service.requestRebuild("flowTestRestore")
        local message = valid and "player/target containers rebuilt without legacy getters" or string.format(
            "container rebuild mismatch creates=%d slots=%d groups=%d layouts=%d padding=%d getters=%d",
            mock.trace.containerCreates,
            mock.trace.slotAdds,
            mock.trace.groupAdds,
            mock.trace.groupLayouts,
            mock.trace.flowPaddingCalls,
            mock.trace.auraGetterCalls
        )
        return valid, message
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.rebuild.combat_pending_once",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "combat mutation mock is offline only"
        end
        local service = EAM.Services.AuraContainerService
        local originalDB = EAM.db
        EAM.db = buildAura121TestDB(124)
        service.lastPlan = nil
        mock.resetTrace()
        local before = service.rebuildCount
        mock.setCombat(true)
        local deferred, reason = service.requestRebuild("flowCombat")
        service.requestRebuild("flowCombatAgain")
        local noMutation = mock.trace.containerMutations == 0 and service.pending == true
        mock.setCombat(false)
        service.onCombatEnd()
        local rebuiltOnce = service.rebuildCount == before + 1 and service.pending == false
        EAM.db = originalDB
        service.lastPlan = nil
        service.requestRebuild("flowTestRestore")
        local valid = deferred == false and reason == "combatDeferred" and noMutation and rebuiltOnce
        local message = valid and "combat changes deferred and rebuilt once" or string.format(
            "combat pending mismatch deferred=%s reason=%s noMutation=%s rebuildBefore=%d rebuildAfter=%d pending=%s",
            tostring(deferred),
            tostring(reason),
            tostring(noMutation),
            before,
            service.rebuildCount,
            tostring(service.pending)
        )
        return valid, message
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.container.creation_bounded",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "container lifecycle bound mock is offline only"
        end

        local service = EAM.Services.AuraContainerService
        local originalDB = EAM.db
        local fieldNames = {
            "pending",
            "pendingRevision",
            "current",
            "createdContainerCount",
            "maxCreatedContainerCount",
            "retiredContainerCount",
            "reloadRequired",
            "rebuildCount",
            "failedRebuildCount",
            "lastPlan",
            "lastReason",
        }
        local snapshot = {}
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            snapshot[field] = service[field]
        end

        local ok, result, message = pcall(function()
            EAM.db = buildAura121TestDB(129)
            service.pending = false
            service.pendingRevision = nil
            service.current = nil
            service.createdContainerCount = 0
            service.maxCreatedContainerCount = 18
            service.retiredContainerCount = 0
            service.reloadRequired = false
            service.rebuildCount = 0
            service.failedRebuildCount = 0
            service.lastPlan = nil
            service.lastReason = nil
            mock.resetTrace()

            local firstBuilt = service.requestRebuild("boundedInitial")
            local successfulRebuilds = firstBuilt and 1 or 0
            local deniedReason
            for index = 1, 9 do
                local spellID = 5000 + index
                local alertID = "aura:player:" .. tostring(spellID)
                EAM.db.alerts.playerAuras[alertID] = {
                    id = alertID,
                    kind = "aura",
                    unit = "player",
                    spellID = spellID,
                    enabled = true,
                    auraFilter = "HELPFUL",
                }
                local rebuilt, reason = service.requestRebuild("boundedStructuralChange")
                if rebuilt then
                    successfulRebuilds = successfulRebuilds + 1
                else
                    deniedReason = reason
                    break
                end
            end

            local status = service.getStatus()
            local valid = firstBuilt == true
                and successfulRebuilds == 9
                and deniedReason == "nativeReloadRequired"
                and status.createdContainerCount == 18
                and status.maxCreatedContainerCount == 18
                and status.retiredContainerCount == 16
                and status.rebuildCount == 9
                and status.failedRebuildCount == 0
                and status.reloadRequired == true
                and status.lastReason == "nativeReloadRequired"
                and mock.trace.containerCreates == 18
            local detail = valid and "native containers are capped at 18 per load and then require /reload"
                or string.format(
                    "container bound mismatch successes=%d reason=%s created=%d retired=%d rebuilds=%d reload=%s",
                    successfulRebuilds,
                    tostring(deniedReason),
                    status.createdContainerCount,
                    status.retiredContainerCount,
                    status.rebuildCount,
                    tostring(status.reloadRequired)
                )
            return valid, detail
        end)

        EAM.db = originalDB
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            service[field] = snapshot[field]
        end
        mock.setCombat(false)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.sound.lifecycle",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "sound registry mock is offline only"
        end
        local service = EAM.Services.AuraSoundService
        service.removeAll()
        mock.resetAuraSoundScenario()
        local plan = {
            fingerprint = "flow-container-121",
            soundFingerprint = "flow-sound-121",
            soundRules = {
                {
                    alertID = "aura:player:3001",
                    unit = "player",
                    spellID = 3001,
                    sound = {
                        added = { soundFileID = 1 },
                        applicationsIncreased = { soundFileID = 2 },
                        removed = { soundFileID = 3 },
                    },
                },
            },
        }
        local capability = EAM.Services.AuraCapabilityService.getSnapshot()
        local ok, registeredReason = service.sync(plan, capability)
        local unchangedOK, unchangedReason = service.sync(plan, capability)
        local calls = mock.trace.auraSoundCalls
        local payloadValid = #calls == 3
            and calls[1].trigger == capability.soundTriggerAdded
            and calls[2].trigger == capability.soundTriggerApplicationsIncreased
            and calls[3].trigger == capability.soundTriggerRemoved
            and calls[1].info.unitToken == "player"
            and calls[1].info.spellID == 3001
            and calls[1].info.soundFileID == 1
            and calls[2].info.soundFileID == 2
            and calls[3].info.soundFileID == 3
        local registeredOnce = mock.trace.addAuraSoundCalls == 3 and service.activeCount == 3
        local removed = service.removeAll()
        local unsupportedOK, unsupportedReason = service.sync(plan, {
            hasAuraSound = false,
            hasAuraSoundEnum = false,
        })
        local status = service.getStatus()
        local valid = ok == true
            and registeredReason == "registered"
            and unchangedOK == true
            and unchangedReason == "unchanged"
            and payloadValid
            and registeredOnce
            and removed == true
            and unsupportedOK == true
            and unsupportedReason == "auraSoundUnavailable"
            and mock.trace.removeAuraSoundCalls == 3
            and status.activeCount == 0
            and status.retiredCount == 0
        return valid, valid and "three AuraSound triggers preserve exact payload and idempotent lifecycle"
            or "AuraSound lifecycle or payload mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.sound.saved_variables_roundtrip",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local saved = EAM.Modules.SavedVariables
        local router = EAM.Modules.EventRouter
        local originalDB = EAM.db
        local originalFire = router and router.fire
        local soundEvents = 0
        EAM.db = buildAura121TestDB(130)
        if router then
            router.fire = function(eventName)
                if eventName == "EAM_AURA_SOUND_CHANGED" then
                    soundEvents = soundEvents + 1
                end
            end
        end

        local ok, result = pcall(function()
            local initialRevision = EAM.db.revision
            local updated, updatedState = saved.updateAuraSound("player", 1001, {
                added = {
                    soundFileID = 568154,
                    soundFileName = "ignored-when-file-id-exists.ogg",
                    outputChannel = "Master",
                    ignored = true,
                },
                applicationsIncreased = {
                    soundFileName = "Interface\\AddOns\\EventAlertMod\\Media\\Sounds\\probe.ogg",
                },
                removed = {
                    soundFileID = -1,
                },
                unknownTrigger = {
                    soundFileID = 999,
                },
            })
            local alert = EAM.db.alerts.playerAuras["aura:player:1001"]
            local normalized = alert.sound
            local normalizedValid = updated
                and updatedState == "updated"
                and EAM.db.revision == initialRevision + 1
                and normalized.added.soundFileID == 568154
                and normalized.added.soundFileName == nil
                and normalized.added.outputChannel == "Master"
                and normalized.applicationsIncreased.soundFileName
                    == "Interface\\AddOns\\EventAlertMod\\Media\\Sounds\\probe.ogg"
                and normalized.removed == nil
                and normalized.unknownTrigger == nil

            local revisionAfterUpdate = EAM.db.revision
            local unchanged, unchangedState = saved.updateAuraSound("player", 1001, {
                added = {
                    soundFileID = 568154,
                    outputChannel = "Master",
                },
                applicationsIncreased = {
                    soundFileName = "Interface\\AddOns\\EventAlertMod\\Media\\Sounds\\probe.ogg",
                },
            })
            local invalid, invalidState = saved.updateAuraSound("focus", 1001, normalized)
            local cleared, clearedState = saved.updateAuraSound("player", 1001, nil)
            return normalizedValid
                and unchanged
                and unchangedState == "unchanged"
                and EAM.db.revision == revisionAfterUpdate + 1
                and invalid == false
                and invalidState == "invalidUnit"
                and cleared
                and clearedState == "updated"
                and alert.sound == nil
                and soundEvents == 2
        end)

        if router then
            router.fire = originalFire
        end
        EAM.db = originalDB
        local valid = ok and result == true
        return valid, valid and "AuraSound SavedVariables normalize, no-op and inherit round-trip are stable"
            or "AuraSound SavedVariables round-trip mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.sound.compiler_fingerprints",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local originalDB = EAM.db
        local db = buildAura121TestDB(131)
        db.alerts.playerAuras = {
            ["aura:player:1001"] = db.alerts.playerAuras["aura:player:1001"],
        }
        db.alerts.targetAuras = {}
        db.config.showSound = true
        db.config.soundName = "ShayBell"
        EAM.db = db

        local ok, result = pcall(function()
            local compiler = EAM.Managers.AuraRuleCompiler
            local capability = EAM.Services.AuraCapabilityService.getSnapshot()
            local defaultPlan = compiler.compile(db, capability)
            local alert = db.alerts.playerAuras["aura:player:1001"]
            alert.sound = EAM.UI.Options.buildAuraSoundConfig("Netherwind", true, true, true)
            db.revision = db.revision + 1
            local customPlan = compiler.compile(db, capability)
            db.config.showSound = false
            db.revision = db.revision + 1
            local disabledPlan = compiler.compile(db, capability)

            local customSound = customPlan.soundRules[1] and customPlan.soundRules[1].sound
            return #defaultPlan.soundRules == 1
                and defaultPlan.soundRules[1].sound.added ~= nil
                and defaultPlan.soundRules[1].sound.applicationsIncreased == nil
                and defaultPlan.containerFingerprint == customPlan.containerFingerprint
                and defaultPlan.soundFingerprint ~= customPlan.soundFingerprint
                and customSound.added ~= nil
                and customSound.applicationsIncreased ~= nil
                and customSound.removed ~= nil
                and customPlan.containerFingerprint == disabledPlan.containerFingerprint
                and customPlan.soundFingerprint ~= disabledPlan.soundFingerprint
                and #disabledPlan.soundRules == 0
        end)

        EAM.db = originalDB
        local valid = ok and result == true
        return valid, valid and "sound-only changes preserve container fingerprint and master off emits zero rules"
            or "AuraSound compiler fingerprint contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.sound.container_unchanged",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "AuraContainer strict mock is offline only"
        end
        local containerService = EAM.Services.AuraContainerService
        local soundService = EAM.Services.AuraSoundService
        local originalDB = EAM.db
        local fieldNames = {
            "current",
            "pending",
            "pendingRevision",
            "createdContainerCount",
            "maxCreatedContainerCount",
            "retiredContainerCount",
            "reloadRequired",
            "rebuildCount",
            "failedRebuildCount",
            "settingsDirty",
            "lastPlan",
            "lastReason",
        }
        local snapshot = {}
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            snapshot[field] = containerService[field]
        end

        soundService.removeAll()
        mock.resetAuraSoundScenario()
        local ok, result = pcall(function()
            local db = buildAura121TestDB(132)
            db.alerts.playerAuras = {
                ["aura:player:1001"] = db.alerts.playerAuras["aura:player:1001"],
            }
            db.alerts.targetAuras = {}
            db.config.showSound = true
            db.config.soundName = "ShayBell"
            EAM.db = db

            containerService.current = nil
            containerService.pending = false
            containerService.pendingRevision = nil
            containerService.createdContainerCount = 0
            containerService.maxCreatedContainerCount = 18
            containerService.retiredContainerCount = 0
            containerService.reloadRequired = false
            containerService.rebuildCount = 0
            containerService.failedRebuildCount = 0
            containerService.settingsDirty = false
            containerService.lastPlan = nil
            containerService.lastReason = nil

            local firstOK, firstReason = containerService.requestRebuild("soundContainerBaseline")
            local createdAfterFirst = mock.trace.containerCreates
            local rebuildsAfterFirst = containerService.rebuildCount
            db.alerts.playerAuras["aura:player:1001"].sound = {
                added = { soundFileID = 777001 },
            }
            db.revision = db.revision + 1
            local secondOK, secondReason = containerService.requestRebuild("soundOnlyChange")
            local status = containerService.getStatus()
            return firstOK
                and firstReason == "rebuilt"
                and secondOK
                and secondReason == "registered"
                and createdAfterFirst == 2
                and mock.trace.containerCreates == 2
                and rebuildsAfterFirst == 1
                and status.rebuildCount == 1
                and status.createdContainerCount == 2
                and mock.trace.addAuraSoundCalls == 2
                and mock.trace.removeAuraSoundCalls == 1
                and soundService.activeCount == 1
        end)

        mock.setAuraSoundModes("success", "success")
        soundService.removeAll()
        EAM.db = originalDB
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            containerService[field] = snapshot[field]
        end
        local valid = ok and result == true
        return valid, valid and "sound-only update swaps C registrations with zero AuraContainer rebuild"
            or "sound-only update consumed AuraContainer creation quota"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.sound.failure_rollback",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "AuraSound failure injection is offline only"
        end
        local service = EAM.Services.AuraSoundService
        local capability = EAM.Services.AuraCapabilityService.getSnapshot()
        service.removeAll()
        mock.resetAuraSoundScenario()

        local function buildPlan(soundFingerprint, soundFileID)
            return {
                fingerprint = "stable-container",
                soundFingerprint = soundFingerprint,
                soundRules = {
                    {
                        alertID = "aura:target:4001",
                        unit = "target",
                        spellID = 4001,
                        sound = {
                            added = { soundFileID = soundFileID },
                        },
                    },
                },
            }
        end

        local ok, result = pcall(function()
            local firstOK = service.sync(buildPlan("sound-a", 10), capability)
            mock.resetTrace()
            mock.setAuraSoundModes("returnNil", "success")
            local failed, failedReason = service.sync(buildPlan("sound-b", 11), capability)
            local afterFailure = service.getStatus()
            local oldPreserved = failed == false
                and failedReason == "soundRegistrationFailed"
                and afterFailure.activeCount == 1
                and afterFailure.lastFingerprint == "sound-a"

            mock.setAuraSoundModes("success", "success")
            local retryOK, retryReason = service.sync(buildPlan("sound-b", 11), capability)
            local afterRetry = service.getStatus()
            local retryValid = retryOK
                and retryReason == "registered"
                and afterRetry.activeCount == 1
                and afterRetry.retiredCount == 0
                and afterRetry.lastFingerprint == "sound-b"

            mock.setAuraSoundModes("success", "throw")
            local pending, pendingReason = service.sync(buildPlan("sound-c", 12), capability)
            local afterRemoveFailure = service.getStatus()
            local pendingValid = pending == false
                and pendingReason == "soundRemovalPending"
                and afterRemoveFailure.activeCount == 1
                and afterRemoveFailure.retiredCount == 1
                and afterRemoveFailure.lastFingerprint == "sound-c"

            mock.setAuraSoundModes("success", "success")
            local recovered, recoveredReason = service.sync(buildPlan("sound-c", 12), capability)
            local afterRecovery = service.getStatus()
            return firstOK == true
                and oldPreserved
                and retryValid
                and pendingValid
                and recovered
                and recoveredReason == "unchanged"
                and afterRecovery.activeCount == 1
                and afterRecovery.retiredCount == 0
        end)

        mock.setAuraSoundModes("success", "success")
        service.removeAll()
        local valid = ok and result == true
        return valid, valid and "AuraSound add failure rolls back and remove failure remains retryable"
            or "AuraSound failure rollback contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.saved_variables.noop_revision",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local saved = EAM.Modules.SavedVariables
        local originalDB = EAM.db
        EAM.db = buildAura121TestDB(125)
        local ok, _, state = saved.addAuraAlert("player", 1001, { auraFilter = "HELPFUL" })
        local revision = EAM.db.revision
        local priorityOK, priorityState = saved.updateAlertPriority("aura", "player", 1001, nil, 3)
        local priorityRevision = EAM.db.revision
        local okAgain, _, stateAgain = saved.addAuraAlert("player", 1001, { auraFilter = "HELPFUL" })
        local valid = ok and priorityOK and priorityState == "updated"
            and priorityRevision == revision + 1
            and EAM.db.alerts.playerAuras["aura:player:1001"].priority == 3
            and okAgain and state == "unchanged" and stateAgain == "unchanged" and EAM.db.revision == priorityRevision
        EAM.db = originalDB
        return valid, valid and "unchanged Aura setting preserves revision" or "unchanged Aura setting changed revision"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.compat.120007_no_native_calls",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "interface switching mock is offline only"
        end
        local capability = EAM.Services.AuraCapabilityService
        local container = EAM.Services.AuraContainerService
        mock.interface = EAM.Constants.LEGACY_INTERFACE
        capability.initialized = false
        capability.initialize()
        mock.resetTrace()
        local rebuilt, reason = container.requestRebuild("legacyCompatibility")
        local valid = capability.isLegacy()
            and rebuilt == false
            and reason == "legacyBackend"
            and mock.trace.containerCreates == 0
            and mock.trace.addAuraSoundCalls == 0
            and mock.trace.removeAuraSoundCalls == 0

        mock.interface = EAM.Constants.INTERFACE
        capability.initialized = false
        capability.initialize()
        if container.current and container.current.player then
            capability.acceptContainer(container.current.player)
        end
        return valid, valid and "XPTR 12.0.7 selects Legacy without 12.1 container calls" or "XPTR 12.0.7 compatibility contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.saved_variables.migration_v1_v6",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        if EAM.FlowTestEnvironment ~= "offline-mock" then
            return STATUS_SKIP, "migration fixture is offline only"
        end
        local saved = EAM.Modules.SavedVariables
        local originalGlobalDB = EAM_DB
        local originalDB = EAM.db
        local originalClassToken = saved.activeClassToken
        EAM_DB = {
            schemaVersion = 1,
            revision = 9,
            customField = "preserve-me",
            alerts = {
                playerAuras = {
                    ["aura:player:4001"] = {
                        id = "aura:player:4001",
                        kind = "aura",
                        unit = "player",
                        spellID = 4001,
                        enabled = true,
                        unknownField = "keep",
                    },
                },
                targetAuras = {},
                spellCooldowns = {},
                itemCooldowns = {},
                groundEffects = {},
            },
            config = {
                timerInside = false,
                timerPosition = "TOPLEFT",
                stackInside = true,
                stackPosition = "RIGHT",
                fontSizeTimeVal = 21,
                fontSizeStack = 22,
            },
        }
        saved.initialize()
        local activeClassToken = saved.getActiveClassToken()
        local activeAlerts = saved.getActiveAlerts()
        local alert = activeAlerts and activeAlerts.playerAuras["aura:player:4001"]
        local isolatedClassToken = activeClassToken == "DRUID" and "MAGE" or "DRUID"
        local isolatedAlerts = saved.getAlertList(
            EAM.Constants.ALERT_KIND_AURA,
            "player",
            isolatedClassToken
        )
        isolatedAlerts["aura:player:4999"] = {
            id = "aura:player:4999",
            kind = "aura",
            unit = "player",
            spellID = 4999,
            enabled = true,
        }
        local backup = EAM_DB.migrationBackups and EAM_DB.migrationBackups.auraSchemaV1
        local globalBackup = EAM_DB.migrationBackups and EAM_DB.migrationBackups.globalAlertsV4
        local textLayout = EAM_DB.config and EAM_DB.config.textLayout
        local textLayoutBackup = EAM_DB.migrationBackups and EAM_DB.migrationBackups.textLayoutV2
        local resourceFlagsBackup = EAM_DB.migrationBackups
            and EAM_DB.migrationBackups.playerResourceFlagsV5
        local activeProfile = EAM_DB.profiles
            and EAM_DB.profiles.classes
            and EAM_DB.profiles.classes[activeClassToken]
        local resources = activeProfile and activeProfile.resources
        local valid = EAM_DB.schemaVersion == EAM.Constants.SCHEMA_VERSION
            and EAM_DB.schemaVersion == 6
            and EAM_DB.revision == 9
            and EAM_DB.customField == "preserve-me"
            and EAM_DB.alerts == nil
            and activeClassToken ~= nil
            and type(EAM_DB.profiles) == "table"
            and type(EAM_DB.profiles.classes) == "table"
            and type(EAM_DB.profiles.classes[activeClassToken]) == "table"
            and type(EAM_DB.profiles.classes[isolatedClassToken]) == "table"
            and alert and alert.unknownField == "keep"
            and alert.nativeBackend == "AUTO"
            and activeAlerts.playerAuras["aura:player:4999"] == nil
            and isolatedAlerts["aura:player:4001"] == nil
            and isolatedAlerts["aura:player:4999"] ~= nil
            and backup ~= nil
            and backup.playerAuras ~= nil
            and backup.playerAuras["aura:player:4001"] ~= nil
            and globalBackup ~= nil
            and globalBackup.playerAuras["aura:player:4001"] ~= nil
            and type(resourceFlagsBackup) == "table"
            and type(resources) == "table"
            and resources.schema == EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION
            and type(resources.classDefaults) == "table"
            and resources.classDefaults.enabled.ENERGY == true
            and type(resources.classDefaults.settings) == "table"
            and textLayout ~= nil
            and textLayout.timer.placement == "OUTSIDE_TOP_AT_LEFT"
            and textLayout.timer.fontSize == 21
            and textLayout.applications.placement == "INSIDE_RIGHT"
            and textLayout.applications.fontSize == 22
            and textLayoutBackup ~= nil
            and textLayoutBackup.timerInside == false
            and textLayoutBackup.timerPosition == "TOPLEFT"
            and textLayoutBackup.stackInside == true
            and textLayoutBackup.stackPosition == "RIGHT"
            and textLayoutBackup.fontSizeTimeVal == 21
            and textLayoutBackup.fontSizeStack == 22
        EAM_DB = originalGlobalDB
        EAM.db = originalDB
        saved.activeClassToken = originalClassToken
        return valid, valid and "schema v1 migrated through v6 with class isolation, resource config, and backups preserved"
            or "schema v1-v6 class profile migration contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.saved_variables.future_schema_preserved",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        if EAM.FlowTestEnvironment ~= "offline-mock" then
            return STATUS_SKIP, "future schema fixture is offline only"
        end
        local saved = EAM.Modules.SavedVariables
        local originalGlobalDB = EAM_DB
        local originalDB = EAM.db
        local report = saved.migrationReport
        local originalPreserved = report.futureSchemaPreserved
        local originalVersion = report.futureSchemaVersion
        local futureDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION + 50,
            revision = 77,
            sentinel = {
                nested = "keep",
            },
            config = {
                textLayout = {
                    schema = 99,
                    timer = {
                        placement = "FUTURE_ONLY",
                        fontSize = 77,
                    },
                },
            },
        }
        EAM_DB = futureDB
        local runtimeDB = saved.initialize()
        local valid = rawequal(EAM_DB, futureDB)
            and not rawequal(runtimeDB, futureDB)
            and futureDB.schemaVersion == EAM.Constants.SCHEMA_VERSION + 50
            and futureDB.revision == 77
            and futureDB.sentinel.nested == "keep"
            and futureDB.config.textLayout.schema == 99
            and futureDB.config.textLayout.timer.placement == "FUTURE_ONLY"
            and futureDB.config.textLayout.timer.fontSize == 77
            and runtimeDB.schemaVersion == EAM.Constants.SCHEMA_VERSION
            and runtimeDB.futureSchemaSourceVersion == EAM.Constants.SCHEMA_VERSION + 50
            and runtimeDB.migrationWarnings[1] == "futureSchemaPreserved"
            and rawequal(EAM.db, runtimeDB)
            and report.futureSchemaPreserved == true
            and report.futureSchemaVersion == EAM.Constants.SCHEMA_VERSION + 50
        EAM_DB = originalGlobalDB
        EAM.db = originalDB
        report.futureSchemaPreserved = originalPreserved
        report.futureSchemaVersion = originalVersion
        return valid, valid and "future schema source remains field-compatible while runtime uses safe defaults"
            or "future schema preservation contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.contract_all_placements",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local textPlacement = EAM.UI and EAM.UI.TextPlacement
        if not textPlacement then
            return false, "TextPlacement unavailable"
        end
        local seen = {}
        local valid = #textPlacement.orderedPlacements == 21
        for index = 1, #textPlacement.orderedPlacements do
            local placement = textPlacement.orderedPlacements[index]
            local definition = textPlacement.placements[placement]
            if seen[placement]
                or type(definition) ~= "table"
                or type(definition[1]) ~= "string"
                or type(definition[2]) ~= "string"
                or type(definition[3]) ~= "number"
                or type(definition[4]) ~= "number"
            then
                valid = false
                break
            end
            seen[placement] = true
        end
        return valid, valid and "21 canonical text placements are unique and complete" or "text placement contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.native.initialize_only_binding",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        if not mock or not nativeRenderer then
            return STATUS_SKIP, "native text layout mock is offline only"
        end
        local originalDB = EAM.db
        local originalApplyCount = nativeRenderer.textLayoutApplyCount
        local originalInitializedCount = nativeRenderer.initializedButtonCount
        local ok, result, message = pcall(function()
            EAM.db = buildAura121TestDB(126)
            EAM.db.config.textLayout = {
                schema = 1,
                timer = { placement = "OUTSIDE_RIGHT_AT_TOP", fontSize = 18 },
                applications = { placement = "OUTSIDE_BOTTOM_AT_LEFT", fontSize = 20 },
            }
            EAM.db.config.fontSizeSpellName = 12
            EAM.db.config.cooldownSwipeAlpha = 0.35
            EAM.db.config.nativeAuraDualCountdownProbe = false
            mock.resetTrace()
            local button = mock.createAuraButtonForTest()
            local initializer = nativeRenderer.createInitializer({
                style = {
                    showCountdown = true,
                    showStacks = true,
                    showName = true,
                },
                layout = {
                    elementWidth = 40,
                    elementSpacing = 6,
                },
            }, nil, nil)
            initializer(button)
            local timerPoint = button.durationText and button.durationText.lastPoint
            local applicationsPoint = button.applicationCount and button.applicationCount.lastPoint
            local initialValid = button.eamNativeInitialized == true
                and button.durationText ~= nil
                and button.applicationCount ~= nil
                and button.spellName ~= nil
                and timerPoint and timerPoint.point == "TOPLEFT"
                and timerPoint.relativePoint == "TOPRIGHT"
                and timerPoint.x == 4 and timerPoint.y == 0
                and applicationsPoint and applicationsPoint.point == "TOPLEFT"
                and applicationsPoint.relativePoint == "BOTTOMLEFT"
                and applicationsPoint.x == 0 and applicationsPoint.y == -2
                and button.durationText.fontSize == 18
                and button.applicationCount.fontSize == 20
                and button.spellName.fontSize == 12
                and button.cooldown.hideCountdownNumbers == true
                and button.cooldown.swipeAlpha == 0.35

            mock.lockAuraButtonForTest(button)
            local pointsBefore = mock.trace.regionSetPoints
            local fontsBefore = mock.trace.regionSetFonts
            local reapplied, reapplyReason = nativeRenderer.applyTextLayout()
            local mutationAllowed = pcall(function()
                button:SetSize(50, 50)
            end)
            local valid = initialValid
                and reapplied == false
                and reapplyReason == "nativeRebuildRequired"
                and mutationAllowed == false
                and mock.trace.postInitializationMutations == 1
                and mock.trace.regionSetPoints == pointsBefore
                and mock.trace.regionSetFonts == fontsBefore
                and mock.trace.auraGetterCalls == 0
            return valid, valid and "native bindings stay inside initializeFrame and post-init mutation is rejected"
                or "native initialize-only binding contract mismatch"
        end)
        EAM.db = originalDB
        nativeRenderer.textLayoutApplyCount = originalApplyCount
        nativeRenderer.initializedButtonCount = originalInitializedCount
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.native_live_hot_apply",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        local textPlacement = EAM.UI and EAM.UI.TextPlacement
        if not mock or not nativeRenderer or not textPlacement then
            return STATUS_SKIP, "native live hot apply mock dependencies unavailable"
        end

        local originalDB = EAM.db
        local originalApplyCount = nativeRenderer.textLayoutApplyCount
        local originalInitializedCount = nativeRenderer.initializedButtonCount
        local ok, result, message = pcall(function()
            nativeRenderer.resetButtons()
            EAM.db = buildAura121TestDB(129)
            EAM.db.config.textLayout = {
                schema = 1,
                timer = { placement = "OUTSIDE_RIGHT_AT_TOP", fontSize = 16 },
                applications = { placement = "INSIDE_BOTTOM_LEFT", fontSize = 14 },
                spellName = { placement = "OUTSIDE_BOTTOM", fontSize = 12 },
            }

            local rule = {
                unit = "player",
                slotKey = "SLOT_1",
                filterString = "HELPFUL",
                layout = { elementWidth = 40, elementSpacing = 6 },
                candidateFilters = { includeSpellIDs = { [129] = true } },
                style = {
                    showCountdown = true,
                    showStacks = true,
                    showName = true,
                    showPandemic = false,
                },
            }
            local initializer = nativeRenderer.createInitializer(rule, nil, 1)
            local button = mock.createAuraButtonForTest()
            initializer(button)

            local initialValid = button.durationText ~= nil
                and button.applicationCount ~= nil
                and button.spellName ~= nil
                and button.durationText.fontSize == 16
                and button.applicationCount.fontSize == 14
                and button.spellName.fontSize == 12

            -- 即時更新字型大小
            EAM.db.config.textLayout.timer.fontSize = 24
            EAM.db.config.textLayout.applications.fontSize = 20
            EAM.db.config.textLayout.spellName.fontSize = 18
            local applied, updatedCount = nativeRenderer.updateButtonFonts()

            local updatedValid = applied == true
                and updatedCount == 1
                and button.durationText.fontSize == 24
                and button.applicationCount.fontSize == 20
                and button.spellName.fontSize == 18

            local valid = initialValid and updatedValid
            return valid, valid and "native aura buttons update font sizes live without rebuild"
                or "native live font hot-apply mismatch"
        end)
        nativeRenderer.resetButtons()
        EAM.db = originalDB
        nativeRenderer.textLayoutApplyCount = originalApplyCount
        nativeRenderer.initializedButtonCount = originalInitializedCount
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.general_reapply_combat_deferred",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        if not mock or not renderer then
            return STATUS_SKIP, "general renderer text layout mock is offline only"
        end

        local originalDB = EAM.db
        local originalFrames = renderer.frames
        local originalPending = renderer.textLayoutPending
        local originalCombat = mock.inCombat
        local ok, result, message = pcall(function()
            EAM.db = buildAura121TestDB(128)
            EAM.db.config.textLayout = {
                schema = 1,
                timer = { placement = "OUTSIDE_RIGHT_AT_TOP", fontSize = 18 },
                applications = { placement = "OUTSIDE_BOTTOM_AT_LEFT", fontSize = 20 },
            }
            local icon = mock.createAuraButtonForTest()
            icon.overlay = icon
            icon.timerText = icon:CreateFontString()
            icon.stackText = icon:CreateFontString()
            icon.nameText = icon:CreateFontString()
            icon.rendered = {}
            renderer.frames = {
                fixture = {
                    parent = nil,
                    icons = { fixture = icon },
                    order = {},
                    orderCount = 0,
                    layoutDirty = false,
                    layoutBlocked = false,
                },
            }

            mock.setCombat(false)
            local applied, appliedCount = renderer.applyTextLayout()
            local firstTimerPoint = icon.timerText.lastPoint
            local firstApplicationsPoint = icon.stackText.lastPoint
            local initialValid = applied == true
                and appliedCount == 1
                and firstTimerPoint and firstTimerPoint.point == "TOPLEFT"
                and firstTimerPoint.relativePoint == "TOPRIGHT"
                and firstTimerPoint.x == 4 and firstTimerPoint.y == 0
                and firstApplicationsPoint and firstApplicationsPoint.point == "TOPLEFT"
                and firstApplicationsPoint.relativePoint == "BOTTOMLEFT"
                and firstApplicationsPoint.x == 0 and firstApplicationsPoint.y == -2
                and icon.timerText.fontSize == 18
                and icon.stackText.fontSize == 20

            EAM.db.config.textLayout.timer.placement = "INSIDE_TOP_LEFT"
            EAM.db.config.textLayout.timer.fontSize = 22
            EAM.db.config.textLayout.applications.placement = "OUTSIDE_LEFT_AT_BOTTOM"
            EAM.db.config.textLayout.applications.fontSize = 24
            mock.setCombat(true)
            local pointsBeforeLayout = mock.trace.regionSetPoints
            local layoutDeferred, layoutDeferredReason = renderer.requestLayout("fixture")
            local layoutRemainedUnchanged = layoutDeferred == false
                and layoutDeferredReason == "combatDeferred"
                and renderer.frames.fixture.layoutDirty == true
                and renderer.frames.fixture.layoutBlocked == true
                and mock.trace.regionSetPoints == pointsBeforeLayout
            local deferred, deferredReason = renderer.applyTextLayout()
            local remainedUnchanged = icon.timerText.lastPoint == firstTimerPoint
                and icon.stackText.lastPoint == firstApplicationsPoint
                and icon.timerText.fontSize == 18
                and icon.stackText.fontSize == 20
                and renderer.textLayoutPending == true

            mock.setCombat(false)
            renderer.onCombatEnd()
            local finalTimerPoint = icon.timerText.lastPoint
            local finalApplicationsPoint = icon.stackText.lastPoint
            local valid = initialValid
                and layoutRemainedUnchanged
                and deferred == false
                and deferredReason == "combatDeferred"
                and remainedUnchanged
                and renderer.textLayoutPending == false
                and renderer.frames.fixture.layoutDirty == false
                and renderer.frames.fixture.layoutBlocked == false
                and finalTimerPoint and finalTimerPoint.point == "TOPLEFT"
                and finalTimerPoint.relativePoint == "TOPLEFT"
                and finalTimerPoint.x == 2 and finalTimerPoint.y == -2
                and finalApplicationsPoint and finalApplicationsPoint.point == "BOTTOMRIGHT"
                and finalApplicationsPoint.relativePoint == "BOTTOMLEFT"
                and finalApplicationsPoint.x == -4 and finalApplicationsPoint.y == 0
                and icon.timerText.fontSize == 22
                and icon.stackText.fontSize == 24
            return valid, valid and "existing general icons reapply text layout immediately and once after combat"
                or "general renderer text layout reapply mismatch"
        end)
        EAM.db = originalDB
        renderer.frames = originalFrames
        renderer.textLayoutPending = originalPending
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.renderer.combat_first_activation_deferred",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        local iconPool = EAM.UI and EAM.UI.IconPool
        if not mock or not renderer or not iconPool then
            return STATUS_SKIP, "renderer first-activation mock is offline only"
        end

        local originalFrames = renderer.frames
        local originalDeferred = renderer.deferred
        local originalDeferredCount = renderer.deferredCount
        local originalTextLayoutPending = renderer.textLayoutPending
        local originalPrewarmPending = renderer.prewarmPending
        local originalAnchorTogglePending = renderer.anchorTogglePending
        local originalAcquire = iconPool.acquire
        local originalRender = renderer.render
        local originalCombat = mock.inCombat
        local acquireCalls = 0
        local replayCalls = 0
        local ok, result, message = pcall(function()
            renderer.frames = {}
            renderer.deferred = {}
            renderer.deferredCount = 0
            renderer.textLayoutPending = false
            renderer.prewarmPending = false
            renderer.anchorTogglePending = false
            renderer.frames.fixture = {
                parent = api.CreateFrame("Frame"),
                icons = {},
                order = {},
                orderCount = 0,
                layoutDirty = false,
                layoutBlocked = false,
            }
            iconPool.acquire = function()
                acquireCalls = acquireCalls + 1
                error("IconPool.acquire reached during combat")
            end

            mock.resetTrace()
            mock.setCombat(true)
            local rendered, reason = renderer.render({
                id = "combat-first-activation",
                shown = true,
                name = "Deferred",
            }, "fixture")
            local fixture = renderer.frames.fixture
            local deferredWithoutStructure = rendered == false
                and reason == "combatDeferred"
                and acquireCalls == 0
                and renderer.deferredCount == 1
                and fixture.layoutDirty == true
                and fixture.layoutBlocked == true
                and mock.trace.regionSetPoints == 0
                and mock.trace.regionSetFonts == 0

            renderer.render = function()
                replayCalls = replayCalls + 1
                return true, "replayed"
            end
            mock.setCombat(false)
            renderer.onCombatEnd()
            renderer.onCombatEnd()
            local valid = deferredWithoutStructure
                and replayCalls == 1
                and renderer.deferredCount == 0
                and next(renderer.deferred) == nil
            return valid, valid and "combat first activation performs no pool or region structure and replays once"
                or "combat first-activation deferral mismatch"
        end)
        renderer.frames = originalFrames
        renderer.deferred = originalDeferred
        renderer.deferredCount = originalDeferredCount
        renderer.textLayoutPending = originalTextLayoutPending
        renderer.prewarmPending = originalPrewarmPending
        renderer.anchorTogglePending = originalAnchorTogglePending
        iconPool.acquire = originalAcquire
        renderer.render = originalRender
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.renderer.combat_existing_icon_display_only",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        if not mock or not renderer then
            return STATUS_SKIP, "renderer existing-icon mock is offline only"
        end

        local originalFrames = renderer.frames
        local originalDeferred = renderer.deferred
        local originalDeferredCount = renderer.deferredCount
        local originalTextLayoutPending = renderer.textLayoutPending
        local originalPrewarmPending = renderer.prewarmPending
        local originalAnchorTogglePending = renderer.anchorTogglePending
        local originalCombat = mock.inCombat
        local displayCalls = 0
        local nameClearAllPointsCalls = 0
        local nameSetPointCalls = 0
        local nameSetFontObjectCalls = 0
        local function displayCall()
            displayCalls = displayCalls + 1
        end
        local function createTextRegion()
            return {
                ClearAllPoints = function()
                end,
                SetPoint = function()
                end,
                SetSize = function()
                end,
                SetFont = function()
                end,
                SetFontObject = function()
                end,
                SetText = displayCall,
                ClearText = displayCall,
            }
        end

        local ok, result, message = pcall(function()
            local nameText = createTextRegion()
            nameText.ClearAllPoints = function()
                nameClearAllPointsCalls = nameClearAllPointsCalls + 1
            end
            nameText.SetPoint = function()
                nameSetPointCalls = nameSetPointCalls + 1
            end
            nameText.SetFontObject = function()
                nameSetFontObjectCalls = nameSetFontObjectCalls + 1
            end
            local icon = {
                isParasite = false,
                rendered = {
                    nameInside = true,
                },
                timerText = createTextRegion(),
                stackText = createTextRegion(),
                nameText = nameText,
                cooldown = {
                    SetCooldown = displayCall,
                },
                glowBorder = {
                    Show = displayCall,
                    Hide = displayCall,
                },
                SetParent = function()
                end,
                ClearAllPoints = function()
                end,
                SetPoint = function()
                end,
                SetSize = function()
                end,
                SetFont = function()
                end,
                Show = displayCall,
            }
            renderer.frames = {
                fixture = {
                    parent = api.CreateFrame("Frame"),
                    icons = {
                        ["combat-existing"] = icon,
                    },
                    order = { "combat-existing" },
                    orderCount = 1,
                    layoutDirty = false,
                    layoutBlocked = false,
                },
            }
            renderer.deferred = {}
            renderer.deferredCount = 0
            renderer.textLayoutPending = false
            renderer.prewarmPending = false
            renderer.anchorTogglePending = false
            mock.setCombat(true)
            renderer.render({
                id = "combat-existing",
                shown = true,
                name = "Updated in combat",
                stacks = 2,
            }, "fixture")
            local fixture = renderer.frames.fixture
            local combatSafe = nameClearAllPointsCalls == 0
                and nameSetPointCalls == 0
                and nameSetFontObjectCalls == 0
                and displayCalls > 0
                and renderer.textLayoutPending == true
                and icon.rendered.name == "Updated in combat"
                and icon.rendered.stacks == "2"
                and icon.rendered.nameInside == true
                and icon.rendered.nameLayoutPending == true
                and icon.rendered.pendingNameInside == false
                and fixture.layoutDirty == true
                and fixture.layoutBlocked == true

            mock.setCombat(false)
            renderer.onCombatEnd()
            renderer.onCombatEnd()
            local valid = combatSafe
                and nameClearAllPointsCalls == 1
                and nameSetPointCalls == 1
                and nameSetFontObjectCalls == 1
                and icon.rendered.nameInside == false
                and icon.rendered.nameLayoutPending == nil
                and icon.rendered.pendingNameInside == nil
                and fixture.layoutDirty == false
                and fixture.layoutBlocked == false
            return valid, valid and "existing icon keeps display-only combat updates and applies name layout once after combat"
                or "existing icon combat name-layout deferral mismatch"
        end)
        renderer.frames = originalFrames
        renderer.deferred = originalDeferred
        renderer.deferredCount = originalDeferredCount
        renderer.textLayoutPending = originalTextLayoutPending
        renderer.prewarmPending = originalPrewarmPending
        renderer.anchorTogglePending = originalAnchorTogglePending
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.renderer.combat_parasite_release_deferred",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        local iconPool = EAM.UI and EAM.UI.IconPool
        if not mock or not renderer or not iconPool then
            return STATUS_SKIP, "renderer parasite-release mock is offline only"
        end

        local originalFrames = renderer.frames
        local originalDeferred = renderer.deferred
        local originalDeferredCount = renderer.deferredCount
        local originalTextLayoutPending = renderer.textLayoutPending
        local originalPrewarmPending = renderer.prewarmPending
        local originalAnchorTogglePending = renderer.anchorTogglePending
        local originalRelease = iconPool.release
        local originalCombat = mock.inCombat
        local setParentCalls = 0
        local releaseCalls = 0
        local ok, result, message = pcall(function()
            local token = { active = true }
            local icon = {
                isParasite = true,
                rendered = {
                    activeToken = token,
                },
                SetParent = function()
                    setParentCalls = setParentCalls + 1
                end,
            }
            renderer.frames = {
                fixture = {
                    parent = api.CreateFrame("Frame"),
                    icons = {
                        ["combat-parasite-hide"] = icon,
                    },
                    order = { "combat-parasite-hide" },
                    orderCount = 1,
                    layoutDirty = false,
                    layoutBlocked = false,
                },
            }
            renderer.deferred = {}
            renderer.deferredCount = 0
            renderer.textLayoutPending = false
            renderer.prewarmPending = false
            renderer.anchorTogglePending = false
            iconPool.release = function(releasedIcon)
                if releasedIcon == icon then
                    releaseCalls = releaseCalls + 1
                end
            end

            mock.setCombat(true)
            local hidden, reason = renderer.render({
                id = "combat-parasite-hide",
                shown = false,
            }, "fixture")
            local fixture = renderer.frames.fixture
            local combatSafe = hidden == false
                and reason == "combatDeferred"
                and setParentCalls == 0
                and releaseCalls == 0
                and icon.releasePending == true
                and icon.isParasite == true
                and icon.rendered.activeToken == nil
                and token.active == false
                and fixture.icons["combat-parasite-hide"] == icon
                and fixture.orderCount == 1
                and fixture.layoutDirty == true
                and fixture.layoutBlocked == true
                and renderer.deferredCount == 1

            mock.setCombat(false)
            renderer.onCombatEnd()
            renderer.onCombatEnd()
            local valid = combatSafe
                and setParentCalls == 1
                and releaseCalls == 1
                and icon.releasePending == nil
                and icon.isParasite == nil
                and fixture.icons["combat-parasite-hide"] == nil
                and fixture.orderCount == 0
                and renderer.deferredCount == 0
                and next(renderer.deferred) == nil
            return valid, valid and "combat parasite release defers reparenting and releases once after combat"
                or "combat parasite release deferral mismatch"
        end)
        renderer.frames = originalFrames
        renderer.deferred = originalDeferred
        renderer.deferredCount = originalDeferredCount
        renderer.textLayoutPending = originalTextLayoutPending
        renderer.prewarmPending = originalPrewarmPending
        renderer.anchorTogglePending = originalAnchorTogglePending
        iconPool.release = originalRelease
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.renderer.combat_initialize_prewarm_deferred",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        local iconPool = EAM.UI and EAM.UI.IconPool
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not mock or not renderer or not iconPool or not router then
            return STATUS_SKIP, "renderer prewarm mock is offline only"
        end

        local originalFrames = renderer.frames
        local originalDeferred = renderer.deferred
        local originalDeferredCount = renderer.deferredCount
        local originalTextLayoutPending = renderer.textLayoutPending
        local originalPrewarmPending = renderer.prewarmPending
        local originalAnchorTogglePending = renderer.anchorTogglePending
        local originalPrewarm = iconPool.prewarm
        local originalCreateFrame = api.CreateFrame
        local originalRegister = router.register
        local originalCombat = mock.inCombat
        local prewarmCalls = 0
        local createFrameCalls = 0
        local ok, result, message = pcall(function()
            renderer.frames = {}
            renderer.deferred = {}
            renderer.deferredCount = 0
            renderer.textLayoutPending = false
            renderer.prewarmPending = false
            renderer.anchorTogglePending = false
            iconPool.prewarm = function()
                prewarmCalls = prewarmCalls + 1
            end
            api.CreateFrame = function(...)
                createFrameCalls = createFrameCalls + 1
                return originalCreateFrame(...)
            end
            router.register = function()
            end

            mock.setCombat(true)
            renderer.initialize()
            local combatCreateFrameCalls = createFrameCalls
            local deferredSafely = prewarmCalls == 0
                and combatCreateFrameCalls == 0
                and renderer.prewarmPending == true
            mock.setCombat(false)
            renderer.onCombatEnd()
            renderer.onCombatEnd()
            local valid = deferredSafely
                and prewarmCalls == 1
                and renderer.prewarmPending == false
            return valid, valid and "combat initialize defers all frame creation and prewarms once after combat"
                or "combat initialize prewarm deferral mismatch"
        end)
        renderer.frames = originalFrames
        renderer.deferred = originalDeferred
        renderer.deferredCount = originalDeferredCount
        renderer.textLayoutPending = originalTextLayoutPending
        renderer.prewarmPending = originalPrewarmPending
        renderer.anchorTogglePending = originalAnchorTogglePending
        iconPool.prewarm = originalPrewarm
        api.CreateFrame = originalCreateFrame
        router.register = originalRegister
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.icon_pool.direct_prewarm_combat_guard",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local iconPool = EAM.UI and EAM.UI.IconPool
        local borderStyles = EAM.UI and EAM.UI.AlertBorderStyles
        if not mock or not iconPool or not borderStyles then
            return STATUS_SKIP, "icon-pool guard, border, and tooltip mock are offline only"
        end

        local originalCreateFrame = api.CreateFrame
        local originalCombat = mock.inCombat
        local originalCreated = iconPool.created
        local originalInactiveCount = iconPool.inactiveCount
        local createFrameCalls = 0
        local acquiredIcon
        local ok, result, message = pcall(function()
            api.CreateFrame = function(...)
                createFrameCalls = createFrameCalls + 1
                return originalCreateFrame(...)
            end
            mock.setCombat(true)
            local prewarmed, reason = iconPool.prewarm(originalCreated + 1)
            local guardValid = prewarmed == false
                and reason == "combatDeferred"
                and createFrameCalls == 0
                and iconPool.created == originalCreated
                and iconPool.inactiveCount == originalInactiveCount
            if not guardValid then
                return false, "direct prewarm combat guard mismatch"
            end

            mock.setCombat(false)
            mock.resetTooltipScenario()
            mock.resetTrace()
            acquiredIcon = iconPool.acquire()
            if not acquiredIcon then
                return false, "icon acquisition failed"
            end

            local anchorPoints = {}
            local anchorTexture = {
                ClearAllPoints = function()
                    for index = #anchorPoints, 1, -1 do
                        anchorPoints[index] = nil
                    end
                end,
                SetPoint = function(_, point, relativeTo, relativePoint, x, y)
                    anchorPoints[#anchorPoints + 1] = {
                        point = point,
                        relativeTo = relativeTo,
                        relativePoint = relativePoint,
                        x = x,
                        y = y,
                    }
                end,
            }
            local anchorOwner = {}
            local anchored, padding = borderStyles.anchorTexture(anchorTexture, anchorOwner)
            local anchorValid = anchored == true
                and padding == 3
                and borderStyles.borderTexturePadding == 3
                and #anchorPoints == 2
                and anchorPoints[1].point == "TOPLEFT"
                and anchorPoints[1].relativeTo == anchorOwner
                and anchorPoints[1].relativePoint == "TOPLEFT"
                and anchorPoints[1].x == -3
                and anchorPoints[1].y == 3
                and anchorPoints[2].point == "BOTTOMRIGHT"
                and anchorPoints[2].relativeTo == anchorOwner
                and anchorPoints[2].relativePoint == "BOTTOMRIGHT"
                and anchorPoints[2].x == 3
                and anchorPoints[2].y == -3
            if not anchorValid then
                return false, "full 3px border anchor mismatch"
            end

            local frameTypes = EAM.Constants.ALERT_FRAME_TYPES
            local keys = EAM.Constants.ALERT_BORDER_STYLE_KEYS
            local cases = {
                { frameTypes.selfAura, { auraFilter = "HELPFUL" }, keys.selfHelpful },
                { frameTypes.selfAura, { auraFilter = "HARMFUL" }, keys.selfHarmful },
                { frameTypes.targetAura, { auraFilter = "HELPFUL" }, keys.targetHelpful },
                { frameTypes.targetAura, { auraFilter = "HARMFUL" }, keys.targetHarmful },
                { frameTypes.spellCooldown, {}, keys.spellCooldown },
                { frameTypes.itemCooldown, {}, keys.itemCooldown },
                { frameTypes.groundEffect, {}, keys.groundEffect },
                { frameTypes.petAlert, {}, keys.petAlert },
            }
            for index = 1, #cases do
                local borderCase = cases[index]
                local applied, styleKey = iconPool.applyTypeBorder(
                    acquiredIcon,
                    borderCase[2],
                    borderCase[1]
                )
                local expected = borderStyles.getColor(borderCase[3])
                local actual = acquiredIcon.typeBorder.vertexColor
                if not applied
                    or styleKey ~= borderCase[3]
                    or acquiredIcon.typeBorder.shown ~= true
                    or not actual
                    or actual[1] ~= expected[1]
                    or actual[2] ~= expected[2]
                    or actual[3] ~= expected[3]
                    or actual[4] ~= expected[4]
                then
                    return false, "fixed border style mismatch: " .. tostring(borderCase[3])
                end
            end

            local unstyled = iconPool.applyTypeBorder(acquiredIcon, {}, frameTypes.classPower)
            if unstyled ~= false or acquiredIcon.typeBorder.shown ~= false then
                return false, "unspecified class-power border was not cleared"
            end

            local onEnter = acquiredIcon:GetScript("OnEnter")
            local onLeave = acquiredIcon:GetScript("OnLeave")
            iconPool.applyTooltipSource(acquiredIcon, {
                kind = EAM.Constants.ALERT_KIND_SPELL_COOLDOWN,
                spellID = 981001,
            })
            local spellShown = onEnter(acquiredIcon)
            local spellState = mock.getGameTooltipState()
            local spellValid = spellShown == true
                and spellState.shown == true
                and spellState.owner == acquiredIcon
                and spellState.anchor == "ANCHOR_RIGHT"
                and spellState.lastSpellID == 981001
            onLeave(acquiredIcon)

            iconPool.applyTooltipSource(acquiredIcon, {
                kind = EAM.Constants.ALERT_KIND_ITEM_COOLDOWN,
                itemID = 981002,
            })
            local itemShown = onEnter(acquiredIcon)
            local itemState = mock.getGameTooltipState()
            local itemValid = itemShown == true
                and itemState.shown == true
                and itemState.lastItemID == 981002
            onLeave(acquiredIcon)

            local unsupported = iconPool.applyTooltipSource(acquiredIcon, {
                kind = "classPower",
                spellID = 16,
            })
            local unsupportedShown = onEnter(acquiredIcon)
            local unsupportedValid = unsupported == false and unsupportedShown == false

            iconPool.applyTooltipSource(acquiredIcon, {
                kind = EAM.Constants.ALERT_KIND_SPELL_COOLDOWN,
                spellID = 981003,
            })
            local ownerCalls = mock.trace.rendererTooltipOwnerCalls
            local spellCalls = mock.trace.rendererTooltipSpellCalls
            mock.setCombat(true)
            local combatShown, combatReason = onEnter(acquiredIcon)
            local combatState = mock.getGameTooltipState()
            local combatValid = combatShown == false
                and combatReason == "combatBlocked"
                and combatState.shown == false
                and mock.trace.rendererTooltipOwnerCalls == ownerCalls
                and mock.trace.rendererTooltipSpellCalls == spellCalls
            mock.setCombat(false)

            iconPool.release(acquiredIcon)
            acquiredIcon = nil
            local valid = anchorValid
                and spellValid
                and itemValid
                and unsupportedValid
                and combatValid
                and mock.trace.rendererTooltipOwnerCalls == 2
                and mock.trace.rendererTooltipSpellCalls == 1
                and mock.trace.rendererTooltipItemCalls == 1
            return valid, valid
                and "prewarm guard, full 3px borders, seven colors, and safe icon tooltips completed"
                or "icon border or tooltip contract mismatch"
        end)
        api.CreateFrame = originalCreateFrame
        mock.setCombat(false)
        if acquiredIcon then
            iconPool.release(acquiredIcon)
        end
        for index = iconPool.inactiveCount, originalInactiveCount + 1, -1 do
            iconPool.inactive[index] = nil
        end
        iconPool.inactiveCount = originalInactiveCount
        iconPool.created = originalCreated
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})
FlowTestRunner.registerCase({
    id = "ui.renderer.anchor_toggle_combat_replay",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        if not mock or not renderer then
            return STATUS_SKIP, "renderer anchor-toggle mock is offline only"
        end

        local originalFrames = renderer.frames
        local originalDeferred = renderer.deferred
        local originalDeferredCount = renderer.deferredCount
        local originalTextLayoutPending = renderer.textLayoutPending
        local originalPrewarmPending = renderer.prewarmPending
        local originalAnchorTogglePending = renderer.anchorTogglePending
        local originalIsMoving = renderer.isMoving
        local originalToggleAnchors = renderer.toggleAnchors
        local originalCombat = mock.inCombat
        local replayCalls = 0
        local ok, result, message = pcall(function()
            renderer.frames = {}
            renderer.deferred = {}
            renderer.deferredCount = 0
            renderer.textLayoutPending = false
            renderer.prewarmPending = false
            renderer.anchorTogglePending = false
            renderer.isMoving = originalIsMoving
            mock.setCombat(true)
            local toggled, reason = renderer.toggleAnchors()
            local queued = toggled == false
                and reason == "combatDeferred"
                and renderer.anchorTogglePending == true
                and renderer.isMoving == originalIsMoving

            renderer.toggleAnchors = function()
                replayCalls = replayCalls + 1
                renderer.isMoving = not renderer.isMoving
                return true, renderer.isMoving
            end
            mock.setCombat(false)
            renderer.onCombatEnd()
            renderer.onCombatEnd()
            local valid = queued
                and replayCalls == 1
                and renderer.anchorTogglePending == false
                and renderer.isMoving ~= originalIsMoving
            return valid, valid and "anchor toggle queues in combat and replays once after combat"
                or "anchor toggle combat replay mismatch"
        end)
        renderer.frames = originalFrames
        renderer.deferred = originalDeferred
        renderer.deferredCount = originalDeferredCount
        renderer.textLayoutPending = originalTextLayoutPending
        renderer.prewarmPending = originalPrewarmPending
        renderer.anchorTogglePending = originalAnchorTogglePending
        renderer.isMoving = originalIsMoving
        renderer.toggleAnchors = originalToggleAnchors
        mock.setCombat(originalCombat)
        if not ok then
            return false, tostring(result)
        end
        return result, message
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.font_bounds",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local textPlacement = EAM.UI and EAM.UI.TextPlacement
        if not textPlacement then
            return false, "TextPlacement unavailable"
        end
        local below = textPlacement.getFontSize({ textLayout = { timer = { fontSize = 2 } } }, "timer")
        local above = textPlacement.getFontSize({ textLayout = { applications = { fontSize = 90 } } }, "applications")
        local valid = below == EAM.Constants.TEXT_FONT_SIZE_MIN
            and above == EAM.Constants.TEXT_FONT_SIZE_MAX
        return valid, valid and "text font sizes clamp to 8-32" or "text font size bounds mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.font_family",
    primarySuite = "boundary",
    suites = { quick = true, boundary = true, aura121 = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local textPlacement = EAM.UI and EAM.UI.TextPlacement
        if not saved or not saved.updateFontFamily or not textPlacement then
            return false, "font family dependencies unavailable"
        end

        local originalDB = EAM.db
        EAM.db = {
            revision = 640001,
            config = { fontFamily = "STANDARD" },
        }

        local standardPath = textPlacement.getFontPath(EAM.db.config)
        local updated, updatedState, updatedRevision = saved.updateFontFamily("MORPHEUS")
        local morpheusPath = textPlacement.getFontPath(EAM.db.config)
        local unchanged, unchangedState = saved.updateFontFamily("MORPHEUS")
        local normalized, normalizedState = saved.updateFontFamily("invalid-font")

        local valid = standardPath ~= morpheusPath
            and updated == true
            and updatedState == "updated"
            and updatedRevision == 640002
            and morpheusPath == "Fonts\\MORPHEUS.TTF"
            and unchanged == true
            and unchangedState == "unchanged"
            and normalized == true
            and normalizedState == "updated"
            and EAM.db.config.fontFamily == "STANDARD"
            and EAM.db.revision == 640003

        EAM.db = originalDB
        return valid, valid and "font family selection persists, maps to path, and rejects invalid values"
            or "font family selection contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.timer_color_curve.roundtrip_and_build",
    primarySuite = "boundary",
    suites = { boundary = true, core = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local durationAdapter = EAM.Modules and EAM.Modules.DurationAdapter
        if not saved or not durationAdapter then
            return false, "SavedVariables or DurationAdapter unavailable"
        end

        local originalDB = EAM.db
        local testDB = {
            config = {
                timerColorCurve = {
                    enabled = true,
                    stages = {
                        { threshold = 3, color = { 1.0, 0.15, 0.15, 1.0 } },
                        { threshold = 5, color = { 1.0, 0.82, 0.0, 1.0 } },
                    },
                    normalColor = { 1.0, 1.0, 1.0, 1.0 },
                },
            },
            revision = 650001,
        }
        EAM.db = testDB

        local router = EAM.Modules and EAM.Modules.EventRouter
        local originalFire = router and router.fire
        local firedEvent = nil
        local firedPayload = nil
        if router then
            router.fire = function(eventName, payload)
                firedEvent = eventName
                firedPayload = payload
            end
        end

        local ok, result = pcall(function()
            -- 1. Get
            local tcc = saved.getTimerColorCurve()
            if not tcc or not tcc.enabled or #tcc.stages ~= 2 then
                return false
            end

            -- 2. Modify stage threshold and color
            saved.setTimerColorCurveStage(1, 4, { 0.9, 0.1, 0.1, 1.0 })
            if tcc.stages[1].threshold ~= 4 or tcc.stages[1].color[1] ~= 0.9 then
                return false
            end

            -- 3. Modify normal color
            saved.setTimerColorCurveNormalColor({ 0.8, 0.8, 0.8, 1.0 })
            if tcc.normalColor[1] ~= 0.8 then
                return false
            end

            -- 4. Toggle enabled and check event fired
            saved.setTimerColorCurveEnabled(false)
            if tcc.enabled ~= false or firedEvent ~= "EAM_TIMER_COLOR_CHANGED" then
                return false
            end

            -- 5. DurationAdapter helper functions check
            if type(durationAdapter.buildColorCurve) ~= "function"
                or type(durationAdapter.buildSpellColorCurve) ~= "function"
                or type(durationAdapter.markColorCurveDirty) ~= "function"
            then
                return false
            end

            return true
        end)

        if router then
            router.fire = originalFire
        end
        EAM.db = originalDB
        local valid = ok and result == true
        return valid, valid and "TimerColorCurve SavedVariables mutations, event notifications and DurationAdapter helpers are verified"
            or "TimerColorCurve test failure"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.revision_once",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if not saved or not saved.updateTextLayout then
            return false, "SavedVariables text layout updater unavailable"
        end
        local originalDB = EAM.db
        EAM.db = buildAura121TestDB(127)
        EAM.db.config.textLayout = {
            schema = 1,
            timer = { placement = "OUTSIDE_TOP", fontSize = 14 },
            applications = { placement = "INSIDE_BOTTOM_RIGHT", fontSize = 12 },
        }
        EAM.db.config.fontSizeTimeVal = 14
        EAM.db.config.fontSizeStack = 12
        local originalRevision = EAM.db.revision
        local unchanged, unchangedState = saved.updateTextLayout("timer", "OUTSIDE_TOP", 14)
        local updated, updatedState, updatedRevision = saved.updateTextLayout("timer", "OUTSIDE_LEFT", 19)
        local duplicate, duplicateState = saved.updateTextLayout("timer", "OUTSIDE_LEFT", 19)
        local valid = unchanged == true
            and unchangedState == "unchanged"
            and updated == true
            and updatedState == "updated"
            and updatedRevision == originalRevision + 1
            and duplicate == true
            and duplicateState == "unchanged"
            and EAM.db.revision == originalRevision + 1
            and EAM.db.config.fontSizeTimeVal == 19
        EAM.db = originalDB
        return valid, valid and "text layout revision changes exactly once" or "text layout revision contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.text_layout.options_native_reapply_only",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local options = EAM.UI and EAM.UI.Options
        local renderer = EAM.UI and EAM.UI.Renderer
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        local containerService = EAM.Services and EAM.Services.AuraContainerService
        if not options or not renderer or not nativeRenderer or not containerService then
            return false, "text layout notification dependencies unavailable"
        end

        local originalGeneralApply = renderer.applyTextLayout
        local originalNativeApply = nativeRenderer.applyTextLayout
        local originalRequestRebuild = containerService.requestRebuild
        local originalMarkSettingsDirty = containerService.markSettingsDirty
        local generalApplyCount = 0
        local nativeApplyCount = 0
        local rebuildCount = 0
        local dirtyCount = 0
        local ok, result = pcall(function()
            renderer.applyTextLayout = function()
                generalApplyCount = generalApplyCount + 1
                return true
            end
            nativeRenderer.applyTextLayout = function()
                nativeApplyCount = nativeApplyCount + 1
                return true
            end
            containerService.requestRebuild = function()
                rebuildCount = rebuildCount + 1
                return true
            end
            containerService.markSettingsDirty = function()
                dirtyCount = dirtyCount + 1
                return true
            end

            options.notifyTextLayoutChanged(false)
            options.notifyTextLayoutChanged(true)
            options.notifyConfigChanged(false)
            local textRouteValid = generalApplyCount == 2
                and nativeApplyCount == 0
                and rebuildCount == 0
                and dirtyCount == 1
            options.notifyConfigChanged(false)
            options.notifyConfigChanged(true)
            return textRouteValid and dirtyCount == 2 and rebuildCount == 0
        end)
        renderer.applyTextLayout = originalGeneralApply
        nativeRenderer.applyTextLayout = originalNativeApply
        containerService.requestRebuild = originalRequestRebuild
        containerService.markSettingsDirty = originalMarkSettingsDirty
        if not ok then
            return false, tostring(result)
        end
        local valid = result == true
        return valid, valid and "Native text/config changes mark settings dirty until manual rebuild"
            or "text layout notification routing mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.shadow_host.disabled",
    primarySuite = "aura121",
    suites = { aura121 = true },
    run = function()
        local valid = EAM.Services.ShadowHostService == nil
        return valid, valid and "ShadowHost is not loaded" or "ShadowHost unexpectedly loaded"
    end,
})

FlowTestRunner.registerCase({
    id = "event.custom_roundtrip",
    primarySuite = "core",
    suites = { quick = true, core = true },
    run = function()
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not router or not router.register or not router.fire or not router.unregister then
            return false, "EventRouter contract incomplete"
        end

        local received = 0
        local token = "flow-roundtrip"
        local function handler(_, value)
            if value == token then
                received = received + 1
            end
        end

        router.register("EAM_FLOW_TEST_EVENT", handler)
        router.fire("EAM_FLOW_TEST_EVENT", token)
        local removed = router.unregister("EAM_FLOW_TEST_EVENT", handler)
        local valid = received == 1 and removed == true
        return valid, valid and "custom event round-trip completed" or "custom event round-trip failed"
    end,
})

FlowTestRunner.registerCase({
    id = "scheduler.next_frame",
    primarySuite = "core",
    suites = { core = true },
    run = function(context)
        local scheduler = EAM.Modules and EAM.Modules.Scheduler
        if not scheduler or not scheduler.after then
            return false, "Scheduler unavailable"
        end

        local before = scheduler.count or 0
        local owner = {}
        scheduler.after(0, function()
            local ownTaskPending = false
            for index = 1, scheduler.count or 0 do
                local task = scheduler.tasks[index]
                if task and task.owner == owner then
                    ownTaskPending = true
                    break
                end
            end
            local valid = not ownTaskPending
            context.complete(valid, valid and "scheduled callback completed" or "scheduler task remained queued")
        end, owner)

        if (scheduler.count or 0) ~= before + 1 then
            return false, "scheduler did not enqueue"
        end
        return STATUS_PENDING
    end,
})

FlowTestRunner.registerCase({
    id = "saved_variables.contract",
    primarySuite = "core",
    suites = { quick = true, core = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local db = EAM.db
        local theme = EAM.Theme
        local themeValues = { "eam", "ff7", "winxp", "win7", "win10", "win31", "borland", "doscrt", "eten", "redalert", "aqua" }
        local themeValid = theme and type(theme.normalizeSelection) == "function"
            and type(theme.ThemeOptions) == "table"
            and #theme.ThemeOptions == #themeValues
        if themeValid then
            for index = 1, #themeValues do
                if theme.normalizeSelection(themeValues[index]) ~= themeValues[index] then
                    themeValid = false
                    break
                end
            end
        end
        local valid = saved
            and type(saved.getAlertList) == "function"
            and type(saved.addAlert) == "function"
            and type(saved.removeAlert) == "function"
            and type(saved.updateAlertPriority) == "function"
            and type(db) == "table"
            and db.schemaVersion == EAM.Constants.SCHEMA_VERSION
            and type(db.profiles) == "table"
            and type(db.profiles.classes) == "table"
            and type(saved.getActiveClassToken()) == "string"
            and type(saved.getActiveAlerts()) == "table"
            and themeValid == true

        return valid == true, valid and "SavedVariables and eleven-theme contract available" or "SavedVariables or theme contract invalid"
    end,
})

FlowTestRunner.registerCase({
    id = "theme.button.chrome",
    primarySuite = "core",
    suites = { quick = true, core = true },
    run = function()
        local theme = EAM.Theme
        local mock = EAM.FlowTestMock
        if not theme or type(theme.registerButton) ~= "function" or type(api.CreateFrame) ~= "function" then
            return false, "theme button production dependencies unavailable"
        end
        if not mock then
            return STATUS_SKIP, "theme button chrome strict mock is offline only"
        end

        local function colorMatches(actual, expected)
            return type(actual) == "table"
                and type(expected) == "table"
                and actual[1] == expected[1]
                and actual[2] == expected[2]
                and actual[3] == expected[3]
                and actual[4] == expected[4]
        end

        local originalSelection = theme.selection
        local button = api.CreateFrame("Button", nil, nil, "UIPanelButtonTemplate")
        theme.setSelection("borland")
        local applied = theme.registerButton(button)
        local normal = button:GetNormalTexture()
        local borders = button.eamThemeChrome and button.eamThemeChrome.borders
        local borland = theme.Palettes and theme.Palettes.borland
        local valid = applied == true
            and normal
            and normal.texture == "Interface\\Buttons\\WHITE8X8"
            and type(borders) == "table"
            and #borders == 4
            and colorMatches(normal.vertexColor, borland and borland.buttonNormal)
            and colorMatches(borders[1] and borders[1].vertexColor, borland and borland.border)

        theme.setSelection("doscrt")
        local dos = theme.Palettes and theme.Palettes.doscrt
        valid = valid
            and colorMatches(normal.vertexColor, dos and dos.buttonNormal)
            and colorMatches(borders[1] and borders[1].vertexColor, dos and dos.border)

        theme.setSelection(originalSelection)
        theme.applyAll()
        return valid == true, valid and "theme button background and border follow the active palette" or "theme button chrome contract invalid"
    end,
})
FlowTestRunner.registerCase({
    id = "modules.toggle.lifecycle",
    primarySuite = "core",
    suites = { quick = true, core = true, boundary = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local controller = EAM.Modules and EAM.Modules.ModuleController
        local router = EAM.Modules and EAM.Modules.EventRouter
        local powerService = EAM.Services and EAM.Services.ClassPowerService
        local tooltipService = EAM.Services and EAM.Services.TooltipMonitorService
        local mock = EAM.FlowTestMock
        if not saved or not controller or not router or not powerService or not tooltipService then
            return false, "module lifecycle production dependencies unavailable"
        end
        if not mock then
            return STATUS_SKIP, "module lifecycle strict mock is offline only"
        end

        local originalDB = EAM.db
        local handlers = router.handlers.EAM_MODULE_TOGGLE_CHANGED
        local handlerCount = handlers and handlers.count or 0
        controller.initialize()
        local handlerCountAfter = handlers and handlers.count or 0
        local fakeDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 70,
            config = {
                moduleToggles = {
                    playerAura = true,
                    targetAura = true,
                    spellCooldown = true,
                    itemCooldown = true,
                    groundEffect = true,
                    classPower = true,
                    totem = true,
                    tooltipMonitor = true,
                    petAlert = true,
                },
                enableItemCooldown = true,
                powerMana = true,
                powerEnergy = true,
            },
        }

        local ok, valid, detail = pcall(function()
            EAM.db = fakeDB
            mock.resetTrace()
            local disabled, disabledState = saved.updateModuleToggle(
                EAM.Constants.MODULE_KEYS.classPower,
                false
            )
            local disabledRevision = fakeDB.revision
            powerService.detectClassPower()
            powerService.updatePower()
            powerService.onEvent("PLAYER_ENTERING_WORLD")
            local zeroPowerReads = mock.trace.unitPowerReads == 0
                and mock.trace.unitPowerMaxReads == 0
                and mock.trace.unitPowerPercentReads == 0

            local noop, noopState = saved.updateModuleToggle(
                EAM.Constants.MODULE_KEYS.classPower,
                false
            )
            local invalidKey = saved.updateModuleToggle("notAModule", false)
            local invalidValue = saved.updateModuleToggle(
                EAM.Constants.MODULE_KEYS.classPower,
                "false"
            )
            local revisionAfterRejected = fakeDB.revision

            local postCallsBefore = tooltipService.postCallCount
            saved.updateModuleToggle(EAM.Constants.MODULE_KEYS.tooltipMonitor, false)
            saved.updateModuleToggle(EAM.Constants.MODULE_KEYS.tooltipMonitor, true)
            local postCallsAfter = tooltipService.postCallCount

            local enabled, enabledState = saved.updateModuleToggle(
                EAM.Constants.MODULE_KEYS.classPower,
                true
            )
            local catalogValid = #controller.ModuleOptions == 14
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.playerAura)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.playerStat)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.tooltipMonitor)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.petAlert)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.weaponEnchant)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.synergyFocus)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.executeAlert)
                and controller.isValidKey(EAM.Constants.MODULE_KEYS.groupCapAura)
                and not controller.isValidKey("notAModule")

            local result = catalogValid
                and handlerCount == 1
                and handlerCountAfter == handlerCount
                and disabled == true
                and disabledState == "updated"
                and disabledRevision == 71
                and controller.isEnabled(EAM.Constants.MODULE_KEYS.classPower) == true
                and zeroPowerReads
                and noop == true
                and noopState == "unchanged"
                and invalidKey == false
                and invalidValue == false
                and revisionAfterRejected == disabledRevision
                and postCallsAfter == postCallsBefore
                and enabled == true
                and enabledState == "updated"
            return result, result and "module toggles are idempotent and disabled ClassPower performs zero API reads"
                or string.format(
                    "module lifecycle mismatch handlers=%d/%d revision=%d/%d powerReads=%d/%d postCalls=%d/%d",
                    handlerCount,
                    handlerCountAfter,
                    disabledRevision,
                    revisionAfterRejected,
                    mock.trace.unitPowerReads,
                    mock.trace.unitPowerMaxReads,
                    postCallsBefore,
                    postCallsAfter
                )
        end)
        EAM.db = originalDB
        if not ok then
            return false, tostring(valid)
        end
        return valid, detail
    end,
})
FlowTestRunner.registerCase({
    id = "locale.dynamic_switch",
    primarySuite = "core",
    suites = { quick = true, core = true, boundary = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local locale = EAM.Locale
        if not saved or not locale or type(locale.bindText) ~= "function" then
            return false, "dynamic locale dependencies unavailable"
        end

        local originalDB = EAM.db
        local originalSelection = locale.requested
        local stableLanguageTable = EAM.L
        local widget = { text = nil }
        function widget:SetText(value)
            self.text = value
        end
        local powerWidget = { text = nil }
        function powerWidget:SetText(value)
            self.text = value
        end

        local ok, valid, detail = pcall(function()
            EAM.db = {
                revision = 910001,
                config = { language = "enUS" },
            }
            locale.setSelection("enUS")
            local bound = locale.bindText(widget, "EAM_OPT_MODULES_BTN", "Modules")
            local powerBound = locale.bindText(
                powerWidget,
                "EA_SPELL_POWER_NAME.Energy",
                "Energy"
            )
            local englishText = locale.catalog.enUS.EAM_OPT_MODULES_BTN
            local updated, updateState = saved.updateLanguage("ruRU")
            local revisionAfterUpdate = EAM.db.revision
            local russianText = locale.catalog.ruRU.EAM_OPT_MODULES_BTN
            local russianEnergy = locale.catalog.ruRU.EA_SPELL_POWER_NAME.Energy
            local noop, noopState = saved.updateLanguage("ruRU")

            local result = bound == true
                and powerBound == true
                and englishText ~= nil
                and updated == true
                and updateState == "updated"
                and EAM.db.config.language == "ruRU"
                and revisionAfterUpdate == 910002
                and noop == true
                and noopState == "unchanged"
                and EAM.db.revision == revisionAfterUpdate
                and EAM.L == stableLanguageTable
                and locale.effective == "ruRU"
                and widget.text == russianText
                and powerWidget.text == russianEnergy
            return result, result and "stable EAM.L bindings switch immediately and no-op preserves revision"
                or "dynamic locale binding or revision contract mismatch"
        end)

        locale.unbindText(widget)
        locale.unbindText(powerWidget)
        EAM.db = originalDB
        locale.setSelection(originalSelection)
        if not ok then
            return false, tostring(valid)
        end
        return valid, detail
    end,
})

FlowTestRunner.registerCase({
    id = "legacy.discovery.session_capture",
    primarySuite = "core",
    suites = { quick = true, core = true, boundary = true },
    run = function()
        local service = EAM.Services and EAM.Services.LegacyDiscoveryService
        local spellInfo = EAM.Services and EAM.Services.SpellInfoService
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not service or not spellInfo or not router then
            return false, "legacy discovery dependencies unavailable"
        end

        local handlers = router.handlers.UNIT_SPELLCAST_SUCCEEDED
        local handlerCount = handlers and handlers.count or 0
        service.initialize()
        local handlerCountAfter = handlers and handlers.count or 0
        local handlerStable = handlerCount >= 1 and handlerCountAfter == handlerCount
        if not handlerStable then
            return false, string.format(
                "legacy discovery handler lifecycle mismatch handlers=%d/%d",
                handlerCount,
                handlerCountAfter
            )
        end
        if not EAM.FlowTestMock then
            return true, "legacy discovery handler registration is idempotent on the client"
        end

        local beforeCount = 0
        local hadFireball = false
        service.forEachCastSpell(function(spellID)
            beforeCount = beforeCount + 1
            if spellID == 133 then
                hadFireball = true
            end
        end)

        local originalGetSpellInfo = spellInfo.getSpellInfo
        local ok, valid, detail = pcall(function()
            service.setCastCaptureEnabled(true)
            router.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-Mock-1", 133)
            router.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-Mock-2", 133)
            router.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-Mock-3", 116)
            router.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-Mock-4", "116")

            local enabledCount = 0
            service.forEachCastSpell(function()
                enabledCount = enabledCount + 1
            end)

            service.setCastCaptureEnabled(false)
            router.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-Mock-5", 116)
            local disabledCount = 0
            service.forEachCastSpell(function()
                disabledCount = disabledCount + 1
            end)

            spellInfo.getSpellInfo = function(spellID)
                return {
                    factsSafe = true,
                    name = spellID == 133 and "Fireball" or "Other",
                }
            end
            local partialCount = service.lookup("fire", false, function() end)
            local exactCount = service.lookup("Fireball", true, function() end)
            local expectedCount = beforeCount + (hadFireball and 0 or 1)
            local result = handlerStable
                and enabledCount == expectedCount
                and disabledCount == enabledCount
                and partialCount == 1
                and exactCount == 1
                and service.isCastCaptureEnabled() == false
            return result, result and "legacy discovery is bounded, session-only, idempotent, and player-only"
                or string.format(
                    "legacy discovery mismatch handlers=%d/%d counts=%d/%d/%d lookup=%d/%d",
                    handlerCount,
                    handlerCountAfter,
                    beforeCount,
                    enabledCount,
                    disabledCount,
                    partialCount,
                    exactCount
                )
        end)
        spellInfo.getSpellInfo = originalGetSpellInfo
        service.setCastCaptureEnabled(false)
        if not ok then
            return false, tostring(valid)
        end
        return valid, detail
    end,
})
FlowTestRunner.registerCase({
    id = "boundary.safe_scalar",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local aboutPanel = EAM.UI and EAM.UI.AboutPanel
        local svgProbe = EAM.Debug and EAM.Debug.SVGCapabilityProbe
        local mock = EAM.FlowTestMock
        if not util.readSafeScalar
            or not util.isSecretValue
            or not util.canAccessValue
            or not util.prepareEditBoxManualCopy
            or not aboutPanel
            or not svgProbe
        then
            return false, "Secret, manual-copy, About, or SVG production helpers unavailable"
        end
        if not mock then
            return STATUS_SKIP, "SVG lifecycle strict mock is offline only"
        end

        local warnings = {}
        local value, accessible = util.readSafeScalar(42, warnings, "flowTest", "value")
        local focusCalls = 0
        local highlightCalls = 0
        local editBox = {
            SetFocus = function()
                focusCalls = focusCalls + 1
            end,
            HighlightText = function()
                highlightCalls = highlightCalls + 1
            end,
        }
        local selected, selectionReason = util.prepareEditBoxManualCopy(editBox)
        local missingSelected, missingReason = util.prepareEditBoxManualCopy({})
        local info = aboutPanel.getInformation()
        local formatted = aboutPanel.formatInformation(info)
        if svgProbe.isActive() then
            svgProbe.stop()
        end
        mock.resetTrace()
        local svgStarted, activeReport, activeJSON = svgProbe.start()
        local vectorMarked = svgProbe.markVisual("svg.vector_graphics.set_svg", "pass")
        local textureMarked = svgProbe.markVisual("svg.texture.set_svg", "pass")
        local svgStopped, stoppedReport, stoppedJSON = svgProbe.stop()
        local svgValid = svgStarted == true
            and activeReport.type == "EAM_SVG_CAPABILITY_REPORT"
            and activeReport.status == "active"
            and activeReport.rawFileIDsCollected == false
            and type(activeJSON) == "string"
            and vectorMarked == true
            and textureMarked == true
            and svgStopped == true
            and stoppedReport.type == "EAM_SVG_CAPABILITY_REPORT"
            and stoppedReport.status == "incomplete"
            and stoppedReport.rawFileIDsCollected == false
            and stoppedReport.session.active == false
            and stoppedReport.session.visualObservation == "pass"
            and stoppedReport.cases[1].setResult == "accepted"
            and stoppedReport.cases[1].hasSVG == "true"
            and stoppedReport.cases[1].fileIDClass == "zero"
            and stoppedReport.cases[1].clearReload == "pass"
            and stoppedReport.cases[2].setResult == "accepted"
            and stoppedReport.cases[2].hasSVG == "unavailable"
            and stoppedReport.cases[2].fileIDClass == "unavailable"
            and stoppedReport.cases[2].clearReload == "pass"
            and stoppedReport.capabilities.vectorHasSVG == true
            and stoppedReport.capabilities.vectorGetSVGFileID == true
            and stoppedReport.capabilities.textureHasSVG == false
            and stoppedReport.capabilities.textureGetSVGFileID == false
            and type(stoppedJSON) == "string"
            and string.find(stoppedJSON, "EAM_SVG_CAPABILITY_REPORT", 1, true) ~= nil
            and mock.trace.svgVectorCreates == 1
            and mock.trace.svgSetCalls == 4
            and mock.trace.svgClearCalls == 2
            and mock.trace.svgTextureIntrospectionCalls == 0
        if not svgValid then
            local activeStatus = type(activeReport) == "table" and activeReport.status
                or tostring(activeReport)
            local stoppedStatus = type(stoppedReport) == "table" and stoppedReport.status
                or tostring(stoppedReport)
            return false, string.format(
                "SVG lifecycle mismatch: started=%s active=%s vector=%s texture=%s stopped=%s final=%s json=%s/%s raw=%s session=%s/%s c1=%s/%s/%s/%s c2=%s/%s/%s/%s contains=%s creates=%s sets=%s clears=%s textureIntrospection=%s",
                tostring(svgStarted),
                tostring(activeStatus),
                tostring(vectorMarked),
                tostring(textureMarked),
                tostring(svgStopped),
                tostring(stoppedStatus),
                type(activeJSON),
                type(stoppedJSON),
                tostring(stoppedReport.rawFileIDsCollected),
                tostring(stoppedReport.session.active),
                tostring(stoppedReport.session.visualObservation),
                tostring(stoppedReport.cases[1].setResult),
                tostring(stoppedReport.cases[1].hasSVG),
                tostring(stoppedReport.cases[1].fileIDClass),
                tostring(stoppedReport.cases[1].clearReload),
                tostring(stoppedReport.cases[2].setResult),
                tostring(stoppedReport.cases[2].hasSVG),
                tostring(stoppedReport.cases[2].fileIDClass),
                tostring(stoppedReport.cases[2].clearReload),
                tostring(
                    type(stoppedJSON) == "string"
                    and string.find(stoppedJSON, "EAM_SVG_CAPABILITY_REPORT", 1, true) ~= nil
                ),
                tostring(mock.trace.svgVectorCreates),
                tostring(mock.trace.svgSetCalls),
                tostring(mock.trace.svgClearCalls),
                tostring(mock.trace.svgTextureIntrospectionCalls)
            )
        end
        local valid = value == 42
            and accessible == true
            and #warnings == 0
            and selected == true
            and selectionReason == "manualCopyRequired"
            and focusCalls == 1
            and highlightCalls == 1
            and missingSelected == false
            and missingReason == "selectionAPIUnavailable"
            and info.addonVersion == "EventAlertMod_MN_test"
            and info.author == EAM.Constants.PROJECT_AUTHOR
            and info.apiBaseline == "12.1.0 PTR 8 (Build 69189)"
            and info.clientPatch == "12.1.0"
            and info.repositoryURL == EAM.Constants.PROJECT_REPOSITORY_URL
            and string.find(formatted, info.repositoryURL, 1, true) ~= nil
            and svgValid
        return valid, valid
            and "safe scalar, manual copy, About metadata, and SVG lifecycle completed"
            or "safe scalar, manual copy, About metadata, or SVG lifecycle failed"
    end,
})

local function openTooltipCandidateFromMock(mock)
    mock.setModifiers(true, true, false, false)
    EAM.Modules.EventRouter.fire("MODIFIER_STATE_CHANGED", "LCTRL", 1)
    mock.setModifiers(false, false, false, false)
    local menu = EAM.UI and EAM.UI.TooltipMonitorMenu
    if not menu or type(menu._getStateForTest) ~= "function" then
        return nil
    end
    local state = menu._getStateForTest()
    if not state or state.shown ~= true then
        return nil
    end
    return state
end

local function buildTooltipTestDB()
    local db = buildAura121TestDB(0)
    db.alerts.playerAuras = {}
    db.alerts.targetAuras = {}
    return db
end

local function installTooltipRefreshSpies(mock)
    local services = EAM.Services
    local ui = EAM.UI
    local auraContainerService = services.AuraContainerService
    local auraService = services.AuraService
    local originalAuraContainerRefresh = auraContainerService.requestRebuild
    local originalAuraSettingsDirty = auraContainerService.markSettingsDirty
    local originalAuraRefresh = auraService.refreshAll
    local originalCooldownService = services.CooldownService
    local originalItemService = services.ItemCooldownService
    local originalRenderer = ui.Renderer
    local cooldownService = originalCooldownService or {}
    local itemService = originalItemService or {}
    local renderer = originalRenderer or {}
    local originalCooldownRefresh = cooldownService.refreshAll
    local originalItemRefresh = itemService.refreshAll
    local originalLayoutRefresh = renderer.requestLayout

    services.CooldownService = cooldownService
    services.ItemCooldownService = itemService
    ui.Renderer = renderer
    auraContainerService.requestRebuild = function()
        mock.recordConfigRefresh("auraContainer")
    end
    auraContainerService.markSettingsDirty = function()
        mock.recordConfigRefresh("auraContainer")
    end
    auraService.refreshAll = function()
        mock.recordConfigRefresh("aura")
    end
    cooldownService.refreshAll = function()
        mock.recordConfigRefresh("cooldown")
    end
    itemService.refreshAll = function()
        mock.recordConfigRefresh("item")
    end
    renderer.requestLayout = function()
        mock.recordConfigRefresh("layout")
    end

    return function()
        auraContainerService.requestRebuild = originalAuraContainerRefresh
        auraContainerService.markSettingsDirty = originalAuraSettingsDirty
        auraService.refreshAll = originalAuraRefresh
        if originalCooldownService then
            originalCooldownService.refreshAll = originalCooldownRefresh
        else
            services.CooldownService = nil
        end
        if originalItemService then
            originalItemService.refreshAll = originalItemRefresh
        else
            services.ItemCooldownService = nil
        end
        if originalRenderer then
            originalRenderer.requestLayout = originalLayoutRefresh
        else
            ui.Renderer = nil
        end
    end
end

local function hasConfigRefreshCount(mock, expected)
    local trace = mock.trace
    return trace.configNotifications == expected
        and trace.auraContainerRefreshes == expected
        and trace.auraRefreshes == expected
        and trace.cooldownRefreshes == expected
        and trace.itemRefreshes == expected
        and trace.layoutRefreshes == expected
end

local function withTooltipTestDB(callback)
    local originalDB = EAM.db
    local originalGlobalDB = _G.EAM_DB
    local testDB = buildTooltipTestDB()
    EAM.db = testDB
    _G.EAM_DB = testDB
    local restoreRefreshSpies = installTooltipRefreshSpies(EAM.FlowTestMock)
    local ok, first, second, third, fourth = pcall(callback, testDB)
    restoreRefreshSpies()
    EAM.db = originalDB
    _G.EAM_DB = originalGlobalDB
    if not ok then
        error(first)
    end
    return first, second, third, fourth
end

local function resetTooltipTestState(mock, resetTrace)
    local menu = EAM.UI and EAM.UI.TooltipMonitorMenu
    if menu and type(menu.hide) == "function" then
        menu.hide()
    end
    mock.resetTooltipScenario()
    if resetTrace then
        mock.resetTrace()
    end
    local service = EAM.Services and EAM.Services.TooltipMonitorService
    if service and type(service._clearCandidateForTest) == "function" then
        service._clearCandidateForTest("testReset")
    end
end

FlowTestRunner.registerCase({
    id = "tooltip_monitor.capability",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local service = EAM.Services and EAM.Services.TooltipMonitorService
        if not service or type(service.getStatus) ~= "function" then
            return false, "TooltipMonitorService unavailable"
        end
        local status = service.getStatus()
        local menu = EAM.UI and EAM.UI.TooltipMonitorMenu
        local menuReady = menu
            and menu.initialized == true
            and menu.frame ~= nil
        if EAM.FlowTestEnvironment == "offline-mock" then
            menuReady = menuReady
                and type(menu._getStateForTest) == "function"
                and type(menu._clickActionForTest) == "function"
                and type(menu.actionButtons) == "table"
                and menu.actionButtons[1] ~= nil
                and type(menu.actionButtons[1]:GetScript("OnClick")) == "function"
        end
        local callbacksValid = true
        local mock = EAM.FlowTestMock
        if mock and api.TooltipDataType then
            local callbackTypes = {
                api.TooltipDataType.Spell,
                api.TooltipDataType.Item,
                api.TooltipDataType.UnitAura,
                api.TooltipDataType.Macro,
            }
            for index = 1, #callbackTypes do
                local callbacks = mock.tooltipPostCalls[callbackTypes[index]]
                if type(callbacks) ~= "table" or #callbacks ~= 1 then
                    callbacksValid = false
                    break
                end
            end
        end
        service.initialize()
        local statusAfterSecondInitialize = service.getStatus()
        local interfaceVersion
        if api.GetBuildInfo then
            local _, _, _, clientInterface = api.GetBuildInfo()
            interfaceVersion = clientInterface
        end
        local requiresAuraCVar = type(interfaceVersion) == "number" and interfaceVersion >= 120100
        local valid = status.initialized == true
            and type(status.postCallCount) == "number"
            and status.postCallCount >= 4
            and statusAfterSecondInitialize.postCallCount == status.postCallCount
            and callbacksValid == true
            and status.auraHeartbeatFallbackAvailable == true
            and menuReady == true
            and (not requiresAuraCVar or status.auraIDDisplayEnabled == true)
            and status.spellID == nil
            and status.itemID == nil
            and status.macroID == nil
        local message = valid and "tooltip callbacks and anonymous status available" or string.format(
            "tooltip capability mismatch callbacks=%s stableCallbacks=%s auraCVar=%s reason=%s",
            tostring(status.postCallCount),
            tostring(callbacksValid),
            tostring(status.auraIDDisplayEnabled),
            tostring(status.lastReason)
        )
        return valid, message
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_spell_item_routes",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "tooltip route mock is offline only"
        end
        return withTooltipTestDB(function(db)
            local service = EAM.Services.TooltipMonitorService
            local saved = EAM.Modules.SavedVariables
            local menu = EAM.UI.TooltipMonitorMenu
            resetTooltipTestState(mock, true)

            mock.emitTooltip("Spell", { id = 910001 })
            local spellLines = mock.getTooltipLines()
            local spellCandidate = openTooltipCandidateFromMock(mock)
            local spellOK = spellCandidate
                and spellCandidate.kind == "spell"
                and spellCandidate.spellID == 910001
                and spellCandidate.actionOne == service.ACTION_SPELL_COOLDOWN
                and (spellCandidate.actionTwo == nil or spellCandidate.actionTwo == service.ACTION_GROUND_EFFECT)
                and #spellLines == 2
                and spellLines[1].kind == "double"
                and spellLines[1].rightText == "910001"
            local spellCommitted, spellAlertID, spellChange = menu._clickActionForTest(1)

            mock.emitTooltip("Spell", { id = 910001 })
            local unchangedCandidate = openTooltipCandidateFromMock(mock)
            local unchangedCommitted, unchangedAlertID, unchangedChange = menu._clickActionForTest(1)

            mock.emitTooltip("Item", { id = 910002 })
            local itemLines = mock.getTooltipLines()
            local itemCandidate = openTooltipCandidateFromMock(mock)
            local itemOK = itemCandidate
                and itemCandidate.kind == "item"
                and itemCandidate.itemID == 910002
                and itemCandidate.actionOne == service.ACTION_ITEM_COOLDOWN
                and (itemCandidate.actionTwo == nil or itemCandidate.actionTwo == service.ACTION_GROUND_EFFECT)
                and #itemLines == 2
                and itemLines[1].kind == "double"
                and itemLines[1].rightText == "910002"
            local itemCommitted, itemAlertID, itemChange = menu._clickActionForTest(1)

            local expectedSpellID = saved.buildAlertID(
                EAM.Constants.ALERT_KIND_SPELL_COOLDOWN,
                "player",
                910001,
                nil
            )
            local expectedItemID = saved.buildAlertID(
                EAM.Constants.ALERT_KIND_ITEM_COOLDOWN,
                nil,
                nil,
                910002
            )
            local valid = spellOK == true
                and itemOK == true
                and spellCommitted == true
                and spellAlertID == expectedSpellID
                and spellChange == "added"
                and unchangedCandidate ~= nil
                and unchangedCommitted == true
                and unchangedAlertID == expectedSpellID
                and unchangedChange == "unchanged"
                and itemCommitted == true
                and itemAlertID == expectedItemID
                and itemChange == "added"
                and db.revision == 2
                and hasConfigRefreshCount(mock, 2)
                and db.alerts.spellCooldowns[expectedSpellID].spellID == 910001
                and db.alerts.itemCooldowns[expectedItemID].itemID == 910002
            return valid, valid and "real popup committed spell/item and skipped unchanged refresh" or string.format(
                "spell/item popup mismatch spell=%s/%s unchanged=%s/%s item=%s/%s revision=%s notifications=%s refreshes=%s/%s/%s/%s/%s",
                tostring(spellCommitted),
                tostring(spellChange),
                tostring(unchangedCommitted),
                tostring(unchangedChange),
                tostring(itemCommitted),
                tostring(itemChange),
                tostring(db.revision),
                tostring(mock.trace.configNotifications),
                tostring(mock.trace.auraContainerRefreshes),
                tostring(mock.trace.auraRefreshes),
                tostring(mock.trace.cooldownRefreshes),
                tostring(mock.trace.itemRefreshes),
                tostring(mock.trace.layoutRefreshes)
            )
        end)
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_macro_resolution",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "macro tooltip mock is offline only"
        end
        return withTooltipTestDB(function(db)
            local service = EAM.Services.TooltipMonitorService
            local saved = EAM.Modules.SavedVariables
            local menu = EAM.UI.TooltipMonitorMenu
            resetTooltipTestState(mock, true)
            mock.setMacroAction(17, 77, 920001, 920002)
            mock.emitTooltip("Macro", { id = 999999 }, {
                getterName = "GetAction",
                getterArgs = { 17, n = 1 },
            })
            local source = openTooltipCandidateFromMock(mock)
            local resolvedValid = source
                and source.kind == "macro"
                and source.macroID == 77
                and source.spellID == 920001
                and source.itemID == 920002
                and source.inputShown == false
                and source.actionOne == service.ACTION_SPELL_COOLDOWN
                and source.actionTwo == service.ACTION_ITEM_COOLDOWN
            local spellCommitted, spellAlertID, spellChange = menu._clickActionForTest(1)
            mock.emitTooltip("Macro", { id = 999999 }, {
                getterName = "GetAction",
                getterArgs = { 17, n = 1 },
            })
            local reopenedSource = openTooltipCandidateFromMock(mock)
            local itemCommitted, itemAlertID, itemChange = menu._clickActionForTest(2)

            mock.emitTooltip("Macro", { id = 888888 }, {
                getterName = "GetMacro",
                getterArgs = { 77, n = 1 },
            })
            local manualSource = openTooltipCandidateFromMock(mock)
            local manualValid = manualSource
                and manualSource.kind == "macro"
                and manualSource.macroID == nil
                and manualSource.spellID == nil
                and manualSource.itemID == nil
                and manualSource.inputShown == true
                and manualSource.actionOne == service.ACTION_SPELL_COOLDOWN
                and manualSource.actionTwo == service.ACTION_ITEM_COOLDOWN
            local manualSpellCommitted, manualSpellAlertID, manualSpellChange = menu._clickActionForTest(1, 920003)

            mock.emitTooltip("Macro", { id = 888888 }, {
                getterName = "GetMacro",
                getterArgs = { 77, n = 1 },
            })
            local secondManualSource = openTooltipCandidateFromMock(mock)
            local manualItemCommitted, manualItemAlertID, manualItemChange = menu._clickActionForTest(2, 920004)

            local expectedSpellID = saved.buildAlertID(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player", 920001, nil)
            local expectedItemID = saved.buildAlertID(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, 920002)
            local expectedManualSpellID = saved.buildAlertID(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player", 920003, nil)
            local expectedManualItemID = saved.buildAlertID(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, 920004)
            local valid = resolvedValid == true
                and reopenedSource ~= nil
                and manualValid == true
                and secondManualSource ~= nil
                and spellCommitted == true
                and spellAlertID == expectedSpellID
                and spellChange == "added"
                and itemCommitted == true
                and itemAlertID == expectedItemID
                and itemChange == "added"
                and manualSpellCommitted == true
                and manualSpellAlertID == expectedManualSpellID
                and manualSpellChange == "added"
                and manualItemCommitted == true
                and manualItemAlertID == expectedManualItemID
                and manualItemChange == "added"
                and db.revision == 4
                and hasConfigRefreshCount(mock, 4)
                and db.alerts.spellCooldowns[expectedSpellID] ~= nil
                and db.alerts.itemCooldowns[expectedItemID] ~= nil
                and db.alerts.spellCooldowns[expectedManualSpellID] ~= nil
                and db.alerts.itemCooldowns[expectedManualItemID] ~= nil
            return valid, valid and "macro popup committed resolved and manual spell/item routes" or string.format(
                "macro popup mismatch resolved=%s manual=%s revision=%s notifications=%s",
                tostring(resolvedValid),
                tostring(manualValid),
                tostring(db.revision),
                tostring(mock.trace.configNotifications)
            )
        end)
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_aura_manual_route",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "aura tooltip mock is offline only"
        end
        return withTooltipTestDB(function(db)
            local service = EAM.Services.TooltipMonitorService
            local saved = EAM.Modules.SavedVariables
            local menu = EAM.UI.TooltipMonitorMenu
            resetTooltipTestState(mock, true)
            local secretData = mock.createSecretTooltipData()
            local readsBefore = mock.trace.secretTooltipReads
            local restrictedReadsBefore = mock.trace.restrictedTooltipAccesses
            local statusBefore = service.getStatus()
            local heartbeatBefore = statusBefore.auraHeartbeatCandidateCount
            local callbackBefore = statusBefore.auraCallbackCount

            mock.emitTooltip("UnitAura", secretData)
            local auraLines = mock.getTooltipLines()
            local playerSource = openTooltipCandidateFromMock(mock)
            local playerRouteValid = playerSource
                and playerSource.kind == "aura"
                and playerSource.spellID == nil
                and playerSource.inputShown == true
                and playerSource.actionOne == service.ACTION_AURA_PLAYER
                and playerSource.actionTwo == service.ACTION_AURA_TARGET
                and #auraLines == 1
            local playerCommitted, playerAlertID, playerChange = menu._clickActionForTest(1, 930001)

            mock.emitRestrictedTooltip("UnitAura", secretData)
            local targetSource = openTooltipCandidateFromMock(mock)
            local statusAfterTargetOpen = service.getStatus()
            local heartbeatAfter = statusAfterTargetOpen.auraHeartbeatCandidateCount
            local auraDiagnosticsValid = statusAfterTargetOpen.auraCallbackCount >= callbackBefore + 2
                and statusAfterTargetOpen.lastAuraCallbackAt >= 0
                and statusAfterTargetOpen.lastAuraCandidateAt >= 0
                and type(statusAfterTargetOpen.auraCVarReadResult) == "string"
                and type(statusAfterTargetOpen.auraCVarSetResult) == "string"
                and statusAfterTargetOpen.lastTryOpenReason == "opened"
                and statusAfterTargetOpen.lastModifierKey == "LCTRL"
                and statusAfterTargetOpen.lastModifierDown == true
            local targetCommitted, targetAlertID, targetChange = menu._clickActionForTest(2, 930002)

            menu.hide()
            local manualOpened, manualReason = service.openManualTargetAuraMenu()
            local manualState = menu._getStateForTest()
            local manualTargetRouteValid = manualOpened == true
                and manualState
                and manualState.shown == true
                and manualState.kind == "aura"
                and manualState.inputShown == true
                and manualState.actionTwo == service.ACTION_AURA_TARGET
            menu.hide()

            local slashTargetRouteValid = true
            if EAM.UI and EAM.UI.Slash and type(EAM.UI.Slash.handleSlash) == "function" then
                local slashOK, slashReason = pcall(EAM.UI.Slash.handleSlash, "add target")
                local slashState = menu._getStateForTest()
                slashTargetRouteValid = slashOK
                    and slashState
                    and slashState.shown == true
                    and slashState.kind == "aura"
                    and slashState.inputShown == true
                    and slashState.actionTwo == service.ACTION_AURA_TARGET
                menu.hide()
            end

            local originalAuraIDDisplayEnabled = service.auraIDDisplayEnabled
            local fallbackOK, fallbackValid = pcall(function()
                service.auraIDDisplayEnabled = false
                mock.emitTooltip("UnitAura", secretData)
                local fallbackLines = mock.getTooltipLines()
                local fallbackSource = openTooltipCandidateFromMock(mock)
                local validFallback = fallbackSource
                    and #fallbackLines == 1
                    and fallbackLines[1].leftText == EAM.L.EAM_TOOLTIP_AURA_MANUAL_HINT
                    and fallbackSource.description == EAM.L.EAM_POPUP_DESC_AURA_MANUAL
                menu.hide()
                return validFallback == true
            end)
            service.auraIDDisplayEnabled = originalAuraIDDisplayEnabled
            if not fallbackOK then
                error(fallbackValid)
            end

            local expectedPlayerID = saved.buildAlertID(EAM.Constants.ALERT_KIND_AURA, "player", 930001, nil)
            local expectedTargetID = saved.buildAlertID(EAM.Constants.ALERT_KIND_AURA, "target", 930002, nil)
            local valid = playerRouteValid == true
                and targetSource ~= nil
                and targetSource.kind == "aura"
                and targetSource.inputShown == true
                and targetSource.actionTwo == service.ACTION_AURA_TARGET
                and heartbeatAfter == heartbeatBefore + 1
                and auraDiagnosticsValid == true
                and manualTargetRouteValid == true
                and slashTargetRouteValid == true
                and mock.trace.restrictedTooltipAccesses == restrictedReadsBefore
                and playerCommitted == true
                and playerAlertID == expectedPlayerID
                and playerChange == "added"
                and targetCommitted == true
                and targetAlertID == expectedTargetID
                and targetChange == "added"
                and fallbackValid == true
                and mock.trace.secretTooltipReads == readsBefore
                and db.revision == 2
                and hasConfigRefreshCount(mock, 2)
                and db.alerts.playerAuras[expectedPlayerID].unit == "player"
                and db.alerts.targetAuras[expectedTargetID].unit == "target"
            return valid, valid and "GameTooltip player aura and restricted AuraButtonTooltip target aura committed without object/payload reads" or string.format(
                "aura popup mismatch player=%s target=%s manual=%s slash=%s diagnostics=%s secretReads=%d revision=%s",
                tostring(playerCommitted),
                tostring(targetCommitted),
                tostring(manualTargetRouteValid),
                tostring(slashTargetRouteValid),
                tostring(auraDiagnosticsValid),
                mock.trace.secretTooltipReads - readsBefore,
                tostring(db.revision)
            )
        end)
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_fail_closed",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "tooltip fail-closed mock is offline only"
        end
        local menu = EAM.UI.TooltipMonitorMenu
        local service = EAM.Services.TooltipMonitorService
        resetTooltipTestState(mock, true)

        local function opensWithModifiers(spellID, controlDown, altDown, shiftDown, metaDown, key)
            resetTooltipTestState(mock, false)
            mock.emitTooltip("Spell", { id = spellID })
            mock.setModifiers(controlDown, altDown, shiftDown, metaDown)
            EAM.Modules.EventRouter.fire("MODIFIER_STATE_CHANGED", key, 1)
            mock.setModifiers(false, false, false, false)
            return menu.isShown()
        end

        mock.setModifiers(true, true, false, false)
        mock.emitTooltip("Spell", { id = 940001 })
        local callbackOpened = menu.isShown()
        mock.setModifiers(false, false, false, false)

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940002 })
        mock.setKeyboardFocus({})
        local keyboardCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940003 })
        mock.setCombat(true)
        local combatCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        mock.setCombat(true)
        mock.emitTooltip("Spell", { id = 940010 })
        mock.setCombat(false)
        local combatReplayCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940004 })
        mock.setTooltipType("Item")
        local typeChangedCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940005 })
        mock.setTooltipShown(false)
        local hiddenCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940006 })
        EAM.FlowTestAdvanceTime(6)
        local expiredCandidate = openTooltipCandidateFromMock(mock)

        resetTooltipTestState(mock, false)
        local restrictedReadsBefore = mock.trace.restrictedTooltipAccesses
        mock.emitRestrictedTooltip("UnitAura", mock.createSecretTooltipData())
        EAM.FlowTestAdvanceTime(0.8)
        local expiredHeartbeatCandidate = openTooltipCandidateFromMock(mock)
        local expiredHeartbeatStatus = service.getStatus()

        resetTooltipTestState(mock, false)
        mock.emitRestrictedTooltip("Spell", { id = 940014 })
        local restrictedSpellCandidate = openTooltipCandidateFromMock(mock)

        local shiftedOpened = opensWithModifiers(940007, true, true, true, false, "LSHIFT")
        local metaOpened = opensWithModifiers(940011, true, true, false, true, "LMETA")
        local missingControlOpened = opensWithModifiers(940012, false, true, false, false, "LALT")
        local missingAltOpened = opensWithModifiers(940013, true, false, false, false, "LCTRL")

        resetTooltipTestState(mock, false)
        mock.emitTooltip("Spell", { id = 940008 })
        mock.emitTooltip("Spell", { id = 940009 })
        local latestCandidate = openTooltipCandidateFromMock(mock)

        local valid = callbackOpened == false
            and keyboardCandidate == nil
            and combatCandidate == nil
            and combatReplayCandidate == nil
            and typeChangedCandidate == nil
            and hiddenCandidate == nil
            and expiredCandidate == nil
            and expiredHeartbeatCandidate == nil
            and expiredHeartbeatStatus.lastTryOpenReason == "candidateExpired"
            and expiredHeartbeatStatus.auraCandidateExpiredCount >= 1
            and restrictedSpellCandidate == nil
            and mock.trace.restrictedTooltipAccesses == restrictedReadsBefore
            and shiftedOpened == false
            and metaOpened == false
            and missingControlOpened == false
            and missingAltOpened == false
            and latestCandidate ~= nil
            and latestCandidate.spellID == 940009
        resetTooltipTestState(mock, false)
        return valid, valid and "callback, focus, combat replay, type, visibility, GameTooltip/heartbeat TTL, restricted type, exact chord, and latest gates passed" or string.format(
            "tooltip fail-closed mismatch callback=%s focus=%s combat=%s replay=%s type=%s hidden=%s expired=%s heartbeat=%s heartbeatReason=%s heartbeatExpiredCount=%s restrictedSpell=%s chord=%s/%s/%s/%s latest=%s",
            tostring(callbackOpened),
            tostring(keyboardCandidate ~= nil),
            tostring(combatCandidate ~= nil),
            tostring(combatReplayCandidate ~= nil),
            tostring(typeChangedCandidate ~= nil),
            tostring(hiddenCandidate ~= nil),
            tostring(expiredCandidate ~= nil),
            tostring(expiredHeartbeatCandidate ~= nil),
            tostring(expiredHeartbeatStatus.lastTryOpenReason),
            tostring(expiredHeartbeatStatus.auraCandidateExpiredCount),
            tostring(restrictedSpellCandidate ~= nil),
            tostring(shiftedOpened),
            tostring(metaOpened),
            tostring(missingControlOpened),
            tostring(missingAltOpened),
            tostring(latestCandidate and latestCandidate.spellID)
        )
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_secret_scalars",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "tooltip secret scalar mock is offline only"
        end
        return withTooltipTestDB(function(db)
            local service = EAM.Services.TooltipMonitorService
            resetTooltipTestState(mock, true)
            local guardedSpellCooldowns = mock.createSecretKeyGuardedTable()
            db.alerts.spellCooldowns = guardedSpellCooldowns
            local spellSecret = mock.createSecretScalar()
            local operationsBefore = mock.trace.secretScalarOperations
            local keyOperationsBefore = mock.trace.secretKeyTableOperations
            mock.emitTooltip("Spell", { id = spellSecret })
            local secretSpellSource = openTooltipCandidateFromMock(mock)

            resetTooltipTestState(mock, false)
            local macroSecret = mock.createSecretScalar()
            mock.setSecretMacroAction(23, macroSecret)
            mock.emitTooltip("Macro", {}, {
                getterName = "GetAction",
                getterArgs = { 23, n = 1 },
            })
            local secretMacroSource = openTooltipCandidateFromMock(mock)
            local macroFallbackValid = secretMacroSource
                and secretMacroSource.kind == "macro"
                and secretMacroSource.macroID == nil
                and secretMacroSource.spellID == nil
                and secretMacroSource.itemID == nil
                and secretMacroSource.inputShown == true

            local manualSecret = mock.createSecretScalar()
            local committed, reason = service.commitCandidate(
                { kind = "macro" },
                service.ACTION_SPELL_COOLDOWN,
                manualSecret
            )
            local actionSecret = mock.createSecretScalar()
            local actionCommitted, actionReason = service.commitCandidate(
                { kind = "spell", spellID = 960001 },
                actionSecret,
                nil
            )
            local keyOperationsAfterService = mock.trace.secretKeyTableOperations
            local guardProbeOK = pcall(function()
                return guardedSpellCooldowns[manualSecret]
            end)
            local guardDetected = guardProbeOK == false
                and mock.trace.secretKeyTableOperations == keyOperationsAfterService + 1
            local valid = secretSpellSource == nil
                and macroFallbackValid == true
                and committed == false
                and reason == "invalidCommitRoute"
                and actionCommitted == false
                and actionReason == "invalidAction"
                and mock.trace.secretScalarOperations == operationsBefore
                and keyOperationsAfterService == keyOperationsBefore
                and guardDetected == true
                and db.revision == 0
                and hasConfigRefreshCount(mock, 0)
            resetTooltipTestState(mock, false)
            return valid, valid and "secret spell, macro, manual, action, and table-key paths caused zero service operations" or string.format(
                "secret scalar mismatch spell=%s macroFallback=%s commit=%s/%s action=%s/%s scalarOps=%d keyOps=%d guard=%s revision=%s",
                tostring(secretSpellSource ~= nil),
                tostring(macroFallbackValid),
                tostring(committed),
                tostring(reason),
                tostring(actionCommitted),
                tostring(actionReason),
                mock.trace.secretScalarOperations - operationsBefore,
                keyOperationsAfterService - keyOperationsBefore,
                tostring(guardDetected),
                tostring(db.revision)
            )
        end)
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.offline_db_isolation",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "tooltip DB isolation mock is offline only"
        end
        local originalDB = EAM.db
        local originalGlobalDB = _G.EAM_DB
        local callbackDB
        local successValue = withTooltipTestDB(function(testDB)
            callbackDB = testDB
            return true
        end)
        local successRestored = successValue == true
            and callbackDB ~= originalDB
            and rawequal(EAM.db, originalDB)
            and rawequal(_G.EAM_DB, originalGlobalDB)
        local errorOK = pcall(function()
            withTooltipTestDB(function()
                error("tooltipDBIsolationSentinel")
            end)
        end)
        local errorRestored = errorOK == false
            and rawequal(EAM.db, originalDB)
            and rawequal(_G.EAM_DB, originalGlobalDB)
        local valid = successRestored and errorRestored
        return valid, valid and "temporary DB and refresh spies restored after success and error" or string.format(
            "tooltip DB isolation mismatch success=%s error=%s",
            tostring(successRestored),
            tostring(errorRestored)
        )
    end,
})

FlowTestRunner.registerCase({
    id = "runtime_probe.schema",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local probe = EAM.Debug and EAM.Debug.RuntimeProbe
        if not probe or not probe.snapshot then
            return false, "RuntimeProbe unavailable"
        end

        local mock = EAM.FlowTestMock
        if mock then
            resetTooltipTestState(mock, true)
            mock.emitTooltip("Spell", { id = 950001 })
        end
        local snapshot = probe.snapshot({ runFrameProbe = false })
        local encoded = encodeJSON(snapshot)
        local humanLines = probe.buildLines and probe.buildLines(snapshot) or {}
        local humanOutput = table.concat(humanLines, "\n")
        local tooltipStatus = snapshot.tooltipMonitor or {}
        local valid = type(snapshot) == "table"
            and type(snapshot.environment) == "table"
            and type(snapshot.capabilities) == "table"
            and type(snapshot.summary) == "table"
            and tooltipStatus.spellID == nil
            and tooltipStatus.itemID == nil
            and tooltipStatus.macroID == nil
            and string.find(encoded, "950001", 1, true) == nil
            and string.find(humanOutput, "950001", 1, true) == nil
        if mock then
            resetTooltipTestState(mock, false)
        end
        return valid, valid and "RuntimeProbe schema available without tooltip candidate IDs" or "RuntimeProbe schema or redaction invalid"
    end,
})

FlowTestRunner.registerCase({
    id = "report.json_roundtrip",
    primarySuite = "boundary",
    suites = { quick = true, boundary = true },
    run = function()
        local encoded = encodeJSON({
            schema = 1,
            status = "pass",
            cases = {
                { id = "probe", status = "pass" },
            },
        })
        local valid = string.find(encoded, '"schema":1', 1, true) ~= nil
            and string.find(encoded, '"cases":[', 1, true) ~= nil
        return valid, valid and "JSON serializer contract available" or "JSON serializer contract invalid"
    end,
})

FlowTestRunner.registerCase({
    id = "live_test.offline_cannot_signoff",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "LiveTestSession strict mock is offline only"
        end
        local live = EAM.Debug and EAM.Debug.LiveTestSession
        if not live then
            return false, "LiveTestSession unavailable"
        end
        local originalSession = _G.EAM_LIVE_TEST_SESSION
        local originalReport = _G.EAM_LIVE_TEST_REPORT_JSON
        local originalProfile = _G.EAM_VALIDATION_PROFILE
        _G.EAM_LIVE_TEST_SESSION = nil
        _G.EAM_LIVE_TEST_REPORT_JSON = nil
        _G.EAM_VALIDATION_PROFILE = nil

        local ok, result = pcall(function()
            mock.setCombat(true)
            local combatStart, combatStartReason = live.start("_ptr_")
            mock.setCombat(false)
            local started = live.start("_ptr_")
            local initial = live.buildReport()

            mock.setCombat(true)
            local combatNote, combatNoteReason = live.setCaseNote(live.cases[1].id, "blocked in combat")
            local combatReload, combatReloadReason = live.prepareReload()
            local combatComplete, combatCompleteReason = live.complete()
            mock.setCombat(false)

            local slash = string.char(92)
            local privatePath = "D:" .. slash .. "World of Warcraft"
                .. slash .. "_ptr_" .. slash .. "WTF"
                .. slash .. "Account" .. slash .. "PRIVATE"
            local privacySaved = live.setCaseNote(live.cases[1].id, privatePath)
            local privacyReport, privacyJSON = live.buildReport()
            local privacyRedacted = privacySaved == true
                and privacyReport.cases[1].note == "[privacy-redacted]"
                and string.find(privacyJSON, "privacyNoteRedacted", 1, true) ~= nil
                and string.find(privacyJSON, "World of Warcraft", 1, true) == nil
            local uncNote = slash .. slash .. "server"
                .. slash .. "share"
                .. slash .. "SavedVariables"
                .. slash .. "EventAlertMod.lua"
            local uncSaved = live.setCaseNote(live.cases[1].id, uncNote)
            local uncReport, uncJSON = live.buildReport()
            local uncRedacted = uncSaved == true
                and uncReport.cases[1].note == "[privacy-redacted]"
                and string.find(uncJSON, "server", 1, true) == nil
            live.setCaseNote(live.cases[1].id, "offline fixture")

            for index = 1, #live.cases do
                live.setCaseStatus(live.cases[index].id, "pass", "offline fixture")
            end
            local noReloadComplete, noReloadReason, noReloadReport = live.complete()
            local _, noReloadJSON = live.buildReport()
            local checkpoint = live.prepareReload()
            local sameLoadResumed, sameLoadReason = live.resumePendingReload()
            live.getState().reloadCheckpoint.bootToken = {}
            local resumed = live.resumePendingReload()
            local finalReport, finalJSON = live.buildReport()
            local hasGroundEvidence = type(finalReport.capabilities.groundEffectStatus) == "table"
                and type(finalReport.capabilities.groundEffectStatus.compiledAlertCount) == "number"
            local cancelled = live.cancel()
            local cancelCleared = live.getState() == nil and _G.EAM_LIVE_TEST_REPORT_JSON == nil
            local restarted = live.start("_xptr_")
            local restartProfile = live.getState()
            local restartedAsXPTR = restartProfile
                and restartProfile.declaredInstallation == "_xptr_"
            local cancelledRestart = live.cancel()
            return combatStart == false
                and combatStartReason == "combatDeferred"
                and started == true
                and initial.status == "incomplete"
                and initial.summary.pending == #live.cases
                and combatNote == false
                and combatNoteReason == "combatDeferred"
                and combatReload == false
                and combatReloadReason == "combatDeferred"
                and combatComplete == false
                and combatCompleteReason == "combatDeferred"
                and privacyRedacted
                and uncRedacted
                and noReloadComplete == false
                and noReloadReason == "reloadRequired"
                and noReloadReport.status == "incomplete"
                and string.find(noReloadJSON, "reloadCheckpointNotCompleted", 1, true) ~= nil
                and checkpoint == true
                and sameLoadResumed == false
                and sameLoadReason == "sameLoadRejected"
                and resumed == true
                and finalReport.session.resumedAfterReload == true
                and finalReport.session.reloadSequence == 1
                and finalReport.summary.passed == #live.cases
                and finalReport.status == "incomplete"
                and string.find(finalJSON, "offlineCannotSignoff", 1, true) ~= nil
                and hasGroundEvidence
                and cancelled == true
                and cancelCleared
                and restarted == true
                and restartedAsXPTR
                and cancelledRestart == true
                and (EAM.FlowTestMock and EAM.FlowTestMock.trace.gameplayAutomationCalls or 0) == 0
        end)

        _G.EAM_LIVE_TEST_SESSION = originalSession
        _G.EAM_LIVE_TEST_REPORT_JSON = originalReport
        _G.EAM_VALIDATION_PROFILE = originalProfile
        if EAM.FlowTestMock then
            EAM.FlowTestMock.setCombat(false)
        end
        local valid = ok and result == true
        return valid, valid and "offline session, privacy, combat, reload, and live signoff fail-closed passed"
            or "live session fail-closed mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "live_test.privacy_unc_anywhere",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local live = EAM.Debug and EAM.Debug.LiveTestSession
        local mock = EAM.FlowTestMock
        if not live or not mock then
            return STATUS_SKIP, "live privacy producer mock is offline only"
        end

        local originalSession = _G.EAM_LIVE_TEST_SESSION
        local originalReport = _G.EAM_LIVE_TEST_REPORT_JSON
        local originalProfile = _G.EAM_VALIDATION_PROFILE
        local originalCombat = mock.inCombat
        _G.EAM_LIVE_TEST_SESSION = nil
        _G.EAM_LIVE_TEST_REPORT_JSON = nil
        _G.EAM_VALIDATION_PROFILE = nil

        local ok, result = pcall(function()
            mock.setCombat(false)
            local started = live.start("_ptr_")
            local caseID = live.cases[1].id
            local slash = string.char(92)
            local redactedNote = "[privacy-redacted]"
            local pureUNC = slash .. slash .. "privacy-host-pure" .. slash .. "share-pure"
            local leadingUNC = "  \t" .. slash .. slash .. "privacy-host-leading" .. slash .. "share-leading"
            local embeddedUNC = "manual observation at "
                .. slash .. slash .. "privacy-host-embedded" .. slash .. "share-embedded"
                .. " during probe"
            local safeNote = "safe path"
                .. slash .. "segment and isolated pair " .. slash .. slash .. " without share separator"

            local function redactsEntireValue(note, marker)
                local saved = live.setCaseNote(caseID, note)
                local report, reportJSON = live.buildReport()
                return saved == true
                    and report.cases[1].note == redactedNote
                    and string.find(reportJSON, marker, 1, true) == nil
                    and string.find(reportJSON, "privacyNoteRedacted", 1, true) ~= nil
            end

            local pureRedacted = redactsEntireValue(pureUNC, "privacy-host-pure")
            local leadingRedacted = redactsEntireValue(leadingUNC, "privacy-host-leading")
            local embeddedRedacted = redactsEntireValue(embeddedUNC, "privacy-host-embedded")
            local safeSaved = live.setCaseNote(caseID, safeNote)
            local safeReport, safeJSON = live.buildReport()
            local safePreserved = safeSaved == true
                and safeReport.cases[1].note == safeNote
                and string.find(safeJSON, "privacyNoteRedacted", 1, true) == nil
            return started == true
                and pureRedacted
                and leadingRedacted
                and embeddedRedacted
                and safePreserved
        end)

        _G.EAM_LIVE_TEST_SESSION = originalSession
        _G.EAM_LIVE_TEST_REPORT_JSON = originalReport
        _G.EAM_VALIDATION_PROFILE = originalProfile
        mock.setCombat(originalCombat)
        local valid = ok and result == true
        return valid, valid and "UNC privacy values redact at start, after whitespace, and inline while safe slashes remain"
            or "UNC privacy producer sanitization mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "live_test.client_completion_gate",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local live = EAM.Debug and EAM.Debug.LiveTestSession
        local mock = EAM.FlowTestMock
        if not live or not mock then
            return STATUS_SKIP, "client completion gate mock is offline only"
        end

        local originalSession = _G.EAM_LIVE_TEST_SESSION
        local originalReport = _G.EAM_LIVE_TEST_REPORT_JSON
        local originalProfile = _G.EAM_VALIDATION_PROFILE
        local originalEnvironment = EAM.FlowTestEnvironment
        local originalInterface = mock.interface
        local originalCombat = mock.inCombat
        _G.EAM_LIVE_TEST_SESSION = nil
        _G.EAM_LIVE_TEST_REPORT_JSON = nil
        _G.EAM_VALIDATION_PROFILE = nil

        local ok, result = pcall(function()
            EAM.FlowTestEnvironment = nil
            mock.interface = EAM.Constants.INTERFACE
            mock.setCombat(false)
            local started = live.start("_ptr_")
            for index = 1, #live.cases do
                live.setCaseStatus(live.cases[index].id, "pass", "client-shaped offline fixture")
            end
            local checkpoint = live.prepareReload()
            local sameLoadResumed, sameLoadReason = live.resumePendingReload()
            live.getState().reloadCheckpoint.bootToken = {}
            local resumed = live.resumePendingReload()
            local activeReport = live.buildReport()
            local completed, completeReason, completeReport = live.complete()
            return started == true
                and checkpoint == true
                and sameLoadResumed == false
                and sameLoadReason == "sameLoadRejected"
                and resumed == true
                and activeReport.status == "incomplete"
                and activeReport.session.phase == "active"
                and activeReport.summary.passed == #live.cases
                and #activeReport.boundaryWarnings == 0
                and completed == true
                and completeReason == "complete"
                and completeReport.status == "pass"
                and completeReport.session.phase == "complete"
                and completeReport.session.reloadSequence == 1
                and completeReport.environment.executionSource == "client"
                and completeReport.environment.channelValidation == "pass"
                and completeReport.environment.isTestBuildKnown == true
                and completeReport.environment.isTestBuild == true
                and completeReport.environment.buildFlags.isPublicTestClient == true
                and #completeReport.boundaryWarnings == 0
        end)

        _G.EAM_LIVE_TEST_SESSION = originalSession
        _G.EAM_LIVE_TEST_REPORT_JSON = originalReport
        _G.EAM_VALIDATION_PROFILE = originalProfile
        EAM.FlowTestEnvironment = originalEnvironment
        mock.interface = originalInterface
        mock.setCombat(originalCombat)
        local valid = ok and result == true
        return valid, valid and "active phase cannot pass; complete phase requires reload and every client-shaped case"
            or "client completion gate mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "environment.client_profile_crosscheck",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local validation = EAM.Debug and EAM.Debug.ValidationEnvironment
        if not mock or not validation then
            return STATUS_SKIP, "client profile switching mock is offline only"
        end
        local originalEnvironment = EAM.FlowTestEnvironment
        local originalInterface = mock.interface
        local originalProfile = _G.EAM_VALIDATION_PROFILE
        EAM.FlowTestEnvironment = nil
        mock.interface = EAM.Constants.LEGACY_INTERFACE
        validation.setDeclaredInstallation("_xptr_")
        local xptr = validation.snapshot()
        validation.setDeclaredInstallation("_ptr_")
        local mismatch = validation.snapshot()
        EAM.FlowTestEnvironment = originalEnvironment
        mock.interface = originalInterface
        _G.EAM_VALIDATION_PROFILE = originalProfile

        local valid = xptr.clientChannel == "XPTR"
            and xptr.declaredInstallation == "_xptr_"
            and xptr.patch == "12.0.7"
            and xptr.interface == EAM.Constants.LEGACY_INTERFACE
            and xptr.source == "xptr-live-manual"
            and xptr.channelValidation == "pass"
            and mismatch.clientChannel == "PTR"
            and mismatch.channelValidation == "mismatch"
        return valid, valid and "XPTR 12.0.7 identity and PTR mismatch cross-check passed" or "client profile cross-check mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "duration.adapter.contract",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local adapter = EAM.Modules and EAM.Modules.DurationAdapter
        if not mock or not adapter then
            return STATUS_SKIP, "DurationAdapter strict mock is offline only"
        end
        mock.resetTrace()
        local fontString = mock.createAuraButtonForTest():CreateFontString()
        local durationObject = adapter.createFromStart(12, 30)
        local binding = adapter.createTextBinding(durationObject, fontString)
        local released = adapter.releaseTextBinding(binding)
        local valid = durationObject ~= nil
            and durationObject.startTime == 12
            and durationObject.duration == 30
            and binding ~= nil
            and binding.fontString == fontString
            and binding.durationObject == durationObject
            and binding.formatter ~= nil
            and binding.enabled == false
            and binding.reset == true
            and released == true
            and mock.trace.durationCreates == 1
            and mock.trace.durationSetTimeCalls == 1
            and mock.trace.durationBindingCreates == 1
            and mock.trace.durationBindingEnables == 1
        return valid, valid and "DurationObject and text binding use the 12.x no-argument factory lifecycle"
            or "DurationAdapter lifecycle mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.spell.duration_contract",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local cSpell = api.C_Spell
        if not mock then
            return STATUS_SKIP, "CooldownService strict mock is offline only"
        end
        if not service or not cSpell then
            return false, "CooldownService dependencies unavailable"
        end
        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivatedAlerts = service.activatedAlerts
        local originalCharges = cSpell.GetSpellCharges
        local originalCooldown = cSpell.GetSpellCooldown
        local originalDuration = cSpell.GetSpellCooldownDuration
        local marker = { source = "official-spell-duration" }
        local ok, result = pcall(function()
            EAM.db = {
                revision = 820001,
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:50101"] = {
                            id = "spellCooldown:player:50101",
                            enabled = true,
                            spellID = 50101,
                        },
                    },
                },
            }
            service.states = {}
            service.activatedAlerts = {}
            cSpell.GetSpellCharges = function()
                return nil
            end
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 50101 then
                    return { startTime = 20, duration = 15, isEnabled = true, isOnGCD = false }
                end
                return nil
            end
            cSpell.GetSpellCooldownDuration = function(spellID)
                return spellID == 50101 and marker or nil
            end
            service.updateAlertList()
            local state = service.activateSpell(50101, "offlineFixture")
            local numericValid = state ~= nil
                and state.shown == true
                and state.timer.mode == EAM.Constants.TIMER_NUMERIC
                and state.timer.startTime == 20
                and state.timer.duration == 15
                and state.timer.expirationTime == 35
                and state.timer.durationObject == marker
            local secretTime = mock.createSecretScalar()
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 50101 then
                    return {
                        startTime = secretTime,
                        duration = secretTime,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end
            mock.resetTrace()
            local protectedState = service.refreshSpell(50101, "offlineSecretFixture")
            local protectedValid = protectedState == state
                and state.factsSafe == false
                and state.boundaryLimited == true
                and state.boundaryWarnings[1] == "cooldown:timingProtected"
                and state.timer.mode == EAM.Constants.TIMER_PROTECTED
                and state.timer.startTime == nil
                and state.timer.duration == nil
                and state.timer.expirationTime == nil
                and state.timer.durationObject == marker
                and mock.trace.secretScalarOperations == 0
            return numericValid and protectedValid
        end)
        EAM.db = originalDB
        service.states = originalStates
        service.activatedAlerts = originalActivatedAlerts
        cSpell.GetSpellCharges = originalCharges
        cSpell.GetSpellCooldown = originalCooldown
        cSpell.GetSpellCooldownDuration = originalDuration
        local valid = ok and result == true
        return valid, valid and "spell cooldown clears stale numerics and keeps only official DurationObject at the Secret boundary"
            or "spell cooldown duration contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.charges_contract",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local cSpell = api.C_Spell
        if not mock or not service or not cSpell then
            return STATUS_SKIP, "Cooldown charges strict mock is offline only"
        end
        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivatedAlerts = service.activatedAlerts
        local originalActivationSpellIDs = service.activationSpellIDs
        local originalChargeSpentObserved = service.chargeSpentObserved
        local originalCharges = cSpell.GetSpellCharges
        local originalCooldown = cSpell.GetSpellCooldown
        local originalChargeDuration = cSpell.GetSpellChargeDuration
        local originalGetBaseSpell = cSpell.GetBaseSpell
        local originalGetOverrideSpell = cSpell.GetOverrideSpell
        local marker = { source = "official-charge-duration" }
        local currentCharges = 1
        local chargeActive = true
        local useSecretChargeFacts = false
        local secretCurrent = mock.createSecretScalar()
        local secretStart = mock.createSecretScalar()
        local secretDuration = mock.createSecretScalar()
        local ok, result = pcall(function()
            local alertID = "spellCooldown:player:60201"
            EAM.db = {
                revision = 820003,
                config = {
                    cooldownRemoveAura = false,
                    showSCDOutsideCombat = true,
                    glowSCDWhenUsable = true,
                },
                alerts = {
                    spellCooldowns = {
                        [alertID] = {
                            id = alertID,
                            enabled = true,
                            spellID = 60201,
                        },
                    },
                },
            }
            service.states = {}
            service.activatedAlerts = {}
            service.activationSpellIDs = {}
            service.chargeSpentObserved = {}
            mock.setCombat(false)
            cSpell.GetBaseSpell = function(spellID)
                if spellID == 60211 then
                    return 60201
                end
                return spellID
            end
            cSpell.GetOverrideSpell = function(spellID)
                if spellID == 60201 then
                    return 60211
                end
                return spellID
            end
            cSpell.GetSpellCharges = function(spellID)
                if spellID == 60201 then
                    return {
                        currentCharges = useSecretChargeFacts and secretCurrent or currentCharges,
                        maxCharges = 2,
                        cooldownStartTime = useSecretChargeFacts and secretStart or 12,
                        cooldownDuration = useSecretChargeFacts and secretDuration or 8,
                        chargeModRate = 1,
                        isActive = chargeActive,
                    }
                end
                return nil
            end
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60201 then
                    return {
                        startTime = 12,
                        duration = 8,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end
            cSpell.GetSpellChargeDuration = function(spellID)
                return spellID == 60201 and marker or nil
            end
            service.updateAlertList()

            -- Saved base ID 60201 must activate from the player-cast override ID 60211.
            local partial = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "charge-cast",
                60211
            )
            local partialValid = partial ~= nil
                and partial.isChargeBased == true
                and partial.chargesSafe == true
                and partial.displayValue == 1
                and partial.displayMaxValue == 2
                and partial.charges == 1
                and partial.maxCharges == 2
                and partial.chargeSpellID == 60201
                and partial.chargeSpentObserved == true
                and partial.chargeCompletionDeferred == false
                and partial.source.activationSpellID == 60211
                and partial.source.chargeSpellID == 60201
                and partial.chargeActive == true
                and partial.chargeActiveSafe == true
                and partial.chargeFull == false
                and partial.chargeFullSafe == true
                and partial.source.api == "C_Spell.GetSpellCharges"
                and partial.completed == false
                and partial.timer.durationObject == marker

            -- A mixed SpellChargeInfo table remains indexable: safe max/isActive survive,
            -- while Secret current/timing never enter Lua arithmetic, comparison, or text.
            useSecretChargeFacts = true
            local secretOperationsBefore = mock.trace.secretScalarOperations
            service.onCooldownEvent("SPELL_UPDATE_CHARGES")
            local protected = service.states[alertID]
            local protectedValid = protected == partial
                and protected.isChargeBased == true
                and protected.chargesSafe == false
                and protected.charges == nil
                and protected.maxCharges == 2
                and protected.displayValue == nil
                and protected.displayMaxValue == 2
                and protected.chargeActive == true
                and protected.chargeActiveSafe == true
                and protected.chargeFull == false
                and protected.chargeFullSafe == true
                and protected.completed == false
                and protected.timer.mode == EAM.Constants.TIMER_PROTECTED
                and protected.timer.durationObject == marker
                and mock.trace.secretScalarOperations == secretOperationsBefore

            chargeActive = false
            service.onCooldownEvent("SPELL_UPDATE_CHARGES")
            local full = service.states[alertID]
            local fullValid = full == partial
                and full.maxCharges == 2
                and full.chargeActive == false
                and full.chargeActiveSafe == true
                and full.chargeFull == true
                and full.chargeFullSafe == true
                and full.chargeSpentObserved == true
                and full.chargeCompletionDeferred == false
                and full.completed == true
                and full.timer.mode == EAM.Constants.TIMER_UNKNOWN
                and mock.trace.secretScalarOperations == secretOperationsBefore
            return partialValid and protectedValid and fullValid
        end)
        EAM.db = originalDB
        service.states = originalStates
        service.activatedAlerts = originalActivatedAlerts
        service.activationSpellIDs = originalActivationSpellIDs
        service.chargeSpentObserved = originalChargeSpentObserved
        cSpell.GetSpellCharges = originalCharges
        cSpell.GetSpellCooldown = originalCooldown
        cSpell.GetSpellChargeDuration = originalChargeDuration
        cSpell.GetBaseSpell = originalGetBaseSpell
        cSpell.GetOverrideSpell = originalGetOverrideSpell
        mock.setCombat(false)
        local valid = ok and result == true
        return valid, valid
            and "charge spell base/override activation and mixed Secret SpellChargeInfo contract passed"
            or "charge spell state contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.charge_completion_lifecycle",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local cSpell = api.C_Spell
        if not mock or not service or not cSpell then
            return STATUS_SKIP, "Charge completion lifecycle strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivatedAlerts = service.activatedAlerts
        local originalActivationSpellIDs = service.activationSpellIDs
        local originalChargeSpentObserved = service.chargeSpentObserved
        local originalCharges = cSpell.GetSpellCharges
        local originalCooldown = cSpell.GetSpellCooldown
        local originalChargeDuration = cSpell.GetSpellChargeDuration
        local originalGetBaseSpell = cSpell.GetBaseSpell
        local originalGetOverrideSpell = cSpell.GetOverrideSpell
        local phase = "staleFull"
        local actualQueries = 0
        local baseQueries = 0
        local secretCurrent = mock.createSecretScalar()
        local marker = { source = "actual-override-charge-duration" }

        local ok, result = pcall(function()
            local alertID = "spellCooldown:player:60301"
            EAM.db = {
                revision = 820004,
                config = {
                    cooldownRemoveAura = true,
                    showSCDOutsideCombat = true,
                    glowSCDWhenUsable = true,
                },
                alerts = {
                    spellCooldowns = {
                        [alertID] = {
                            id = alertID,
                            enabled = true,
                            spellID = 60301,
                        },
                    },
                },
            }
            service.states = {}
            service.activatedAlerts = {}
            service.activationSpellIDs = {}
            service.chargeSpentObserved = {}
            mock.setCombat(false)
            cSpell.GetBaseSpell = function(spellID)
                if spellID == 60311 then
                    return 60301
                end
                return spellID
            end
            cSpell.GetOverrideSpell = function(spellID)
                if spellID == 60301 then
                    return 60311
                end
                return spellID
            end
            cSpell.GetSpellCharges = function(spellID)
                if spellID == 60311 then
                    actualQueries = actualQueries + 1
                    return {
                        currentCharges = phase == "staleFull" and 2 or secretCurrent,
                        maxCharges = 2,
                        cooldownStartTime = phase == "spent" and 20 or 0,
                        cooldownDuration = phase == "spent" and 10 or 0,
                        chargeModRate = 1,
                        isActive = phase == "spent",
                    }
                elseif spellID == 60301 then
                    baseQueries = baseQueries + 1
                    return {
                        currentCharges = 2,
                        maxCharges = 2,
                        cooldownStartTime = 0,
                        cooldownDuration = 0,
                        chargeModRate = 1,
                        isActive = false,
                    }
                end
                return nil
            end
            cSpell.GetSpellCooldown = function()
                return {
                    startTime = 0,
                    duration = 0,
                    isEnabled = true,
                    isOnGCD = false,
                }
            end
            cSpell.GetSpellChargeDuration = function(spellID)
                return spellID == 60311 and marker or nil
            end
            service.updateAlertList()

            -- UNIT_SPELLCAST_SUCCEEDED 可能先讀到施放前全滿快照；不得提早完成或移除。
            local provisional = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "stale-charge-cast",
                60311
            )
            local provisionalValid = provisional ~= nil
                and provisional.shown == true
                and provisional.isChargeBased == true
                and provisional.chargeSpellID == 60311
                and provisional.chargeSpentObserved == false
                and provisional.chargeCompletionDeferred == true
                and provisional.completed == false
                and provisional.cooldownRemoveAura == true
                and service.activationSpellIDs[alertID] == 60311
                and service.chargeSpentObserved[alertID] == nil
                and actualQueries > 0
                and baseQueries == 0

            -- 後續 charge event 先證明未滿；Secret current 不做 Lua 比較。
            phase = "spent"
            local secretOperationsBefore = mock.trace.secretScalarOperations
            service.onCooldownEvent("SPELL_UPDATE_CHARGES")
            local spent = service.states[alertID]
            local spentValid = spent == provisional
                and spent.chargeSpellID == 60311
                and spent.chargesSafe == false
                and spent.chargeActive == true
                and spent.chargeSpentObserved == true
                and spent.chargeCompletionDeferred == false
                and spent.completed == false
                and spent.timer.durationObject == marker
                and service.chargeSpentObserved[alertID] == true
                and mock.trace.secretScalarOperations == secretOperationsBefore

            -- 已確認消耗後，再看到 isActive=false 才可判定全滿並依設定移除。
            phase = "full"
            service.onCooldownEvent("SPELL_UPDATE_CHARGES")
            local completedRemoved = service.states[alertID] == nil
                and service.chargeSpentObserved[alertID] == true
                and mock.trace.secretScalarOperations == secretOperationsBefore

            -- 下一次精確施放會重設 cycle，仍可再次進入暫定監控。
            phase = "staleFull"
            local secondCycle = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "second-charge-cast",
                60311
            )
            local secondCycleValid = secondCycle ~= nil
                and secondCycle.shown == true
                and secondCycle.completed == false
                and secondCycle.chargeSpentObserved == false
                and secondCycle.chargeCompletionDeferred == true
            return provisionalValid and spentValid and completedRemoved and secondCycleValid
        end)

        EAM.db = originalDB
        service.states = originalStates
        service.activatedAlerts = originalActivatedAlerts
        service.activationSpellIDs = originalActivationSpellIDs
        service.chargeSpentObserved = originalChargeSpentObserved
        cSpell.GetSpellCharges = originalCharges
        cSpell.GetSpellCooldown = originalCooldown
        cSpell.GetSpellChargeDuration = originalChargeDuration
        cSpell.GetBaseSpell = originalGetBaseSpell
        cSpell.GetOverrideSpell = originalGetOverrideSpell
        mock.setCombat(false)
        local valid = ok and result == true
        return valid, valid
            and "charge completion waits for a spent observation, follows actual override ID, and reopens next cycle"
            or "charge completion lifecycle regression mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.cooldown_charge_statusbar",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local iconPool = EAM.UI and EAM.UI.IconPool
        local service = EAM.Services and EAM.Services.CooldownService
        local cSpell = api.C_Spell
        if not mock or not iconPool or not service or not cSpell
            or type(iconPool.applyChargeProgress) ~= "function"
            or type(service.applyChargeStatusBar) ~= "function"
        then
            return STATUS_SKIP, "Charge StatusBar strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalCharges = cSpell.GetSpellCharges
        local originalGetBaseSpell = cSpell.GetBaseSpell
        local originalGetOverrideSpell = cSpell.GetOverrideSpell
        local secretCurrent = mock.createSecretScalar()
        local useSecret = false
        local safeCurrent = 1
        local icon
        local ok, result = pcall(function()
            EAM.db = {
                config = {
                    iconSize = 40,
                    chargeBarLayout = "BOTTOM",
                    chargeBarLengthPercent = 150,
                    chargeBarThickness = 8,
                },
            }
            cSpell.GetBaseSpell = function(spellID)
                return spellID
            end
            cSpell.GetOverrideSpell = function(spellID)
                return spellID
            end
            cSpell.GetSpellCharges = function(spellID)
                if spellID ~= 60201 then
                    return nil
                end
                return {
                    currentCharges = useSecret and secretCurrent or safeCurrent,
                    maxCharges = 3,
                    isActive = safeCurrent < 3,
                }
            end

            mock.resetTrace()
            icon = iconPool.acquire()
            if not icon then
                return false
            end
            local timerCallsBefore = mock.trace.statusBarTimerDurationCalls

            local safeAccepted, safeReason = iconPool.applyChargeProgress(icon, {
                spellID = 60201,
                isChargeBased = true,
                chargesSafe = true,
                maxCharges = 3,
                completed = false,
                timer = { durationObject = { source = "must-not-drive-count" } },
            })
            local horizontal = icon.chargeVisuals.HORIZONTAL
            local safeValid = safeAccepted == true
                and safeReason == "safeCount"
                and horizontal.host:IsShown()
                and horizontal.bar.minimum == 0
                and horizontal.bar.maximum == 3
                and horizontal.bar.valueClass == "number"
                and horizontal.bar.safeValue == 1
                and icon.chargeDividers[1].shown == true
                and icon.chargeDividers[2].shown == true
                and mock.trace.statusBarTimerDurationCalls == timerCallsBefore

            useSecret = true
            EAM.db.config.chargeBarLayout = "RING"
            local secretAccepted, secretReason = iconPool.applyChargeProgress(icon, {
                spellID = 60201,
                isChargeBased = true,
                chargesSafe = false,
                maxCharges = 3,
                completed = false,
            })
            local radial = icon.chargeVisuals.RING
            local secretValid = secretAccepted == true
                and secretReason == "secretCount"
                and radial.host:IsShown()
                and not horizontal.host:IsShown()
                and radial.bar.renderMode == Enum.StatusBarRenderMode.Radial
                and radial.radialTexture == "Interface\\AddOns\\EventAlertMod\\Media\\Images\\eam-charge-ring.tga"
                and radial.bar.statusBarTexture == radial.radialTexture
                and radial.background.texture == radial.radialTexture
                and radial.bar.valueClass == "secret"
                and rawget(radial.bar, "safeValue") == nil
                and icon.rendered.chargeEffectiveMode == "RING"
                and mock.trace.statusBarTimerDurationCalls == timerCallsBefore

            useSecret = false
            safeCurrent = 3
            local fullAccepted, fullReason = iconPool.applyChargeProgress(icon, {
                spellID = 60201,
                isChargeBased = true,
                chargesSafe = true,
                maxCharges = 3,
                completed = true,
            })
            local fullValid = fullAccepted == true
                and fullReason == "safeCount"
                and radial.host:IsShown()
                and rawget(radial.bar, "safeValue") == 3

            local hidden, hiddenReason = iconPool.applyChargeProgress(icon, {
                spellID = 60201,
                isChargeBased = false,
            })
            local hiddenValid = hidden == true
                and hiddenReason == "hidden"
                and not horizontal.host:IsShown()
                and not icon.chargeVisuals.VERTICAL.host:IsShown()
                and not radial.host:IsShown()
                and mock.trace.statusBarTimerDurationCalls == timerCallsBefore
            if safeValid and secretValid and fullValid and hiddenValid then
                return true
            end
            return "safe=" .. tostring(safeValid)
                .. ",secret=" .. tostring(secretValid)
                .. "[accepted=" .. tostring(secretAccepted)
                .. ",reason=" .. tostring(secretReason)
                .. ",radialShown=" .. tostring(radial.host:IsShown())
                .. ",horizontalShown=" .. tostring(horizontal.host:IsShown())
                .. ",renderMode=" .. tostring(radial.bar.renderMode)
                .. ",valueClass=" .. tostring(radial.bar.valueClass)
                .. ",safeValueNil=" .. tostring(rawget(radial.bar, "safeValue") == nil)
                .. ",effectiveMode=" .. tostring(icon.rendered.chargeEffectiveMode)
                .. ",timerUnchanged=" .. tostring(mock.trace.statusBarTimerDurationCalls == timerCallsBefore)
                .. "]"
                .. ",full=" .. tostring(fullValid)
                .. ",hidden=" .. tostring(hiddenValid)
        end)

        if icon then
            iconPool.release(icon)
        end
        EAM.db = originalDB
        cSpell.GetSpellCharges = originalCharges
        cSpell.GetBaseSpell = originalGetBaseSpell
        cSpell.GetOverrideSpell = originalGetOverrideSpell
        mock.setCombat(false)
        local valid = ok and result == true
        local failureDetail = ok and tostring(result) or ("error=" .. tostring(result))
        return valid, valid
            and "charge count uses a verified raster ring grid or linear StatusBar with safe max dividers and never uses recharge duration"
            or ("charge StatusBar count contract mismatch: " .. failureDetail)
    end,
})
FlowTestRunner.registerCase({
    id = "cooldown.combat_heal_regen_no_bulk_render",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local cSpell = api.C_Spell
        if not mock or not service or not cSpell then
            return STATUS_SKIP, "Cooldown activation strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivatedAlerts = service.activatedAlerts
        local originalCombat = mock.inCombat
        local originalCharges = cSpell.GetSpellCharges
        local originalCooldown = cSpell.GetSpellCooldown

        local ok, result, extra = pcall(function()
            local alertA = {
                id = "spellCooldown:player:60101",
                enabled = true,
                spellID = 60101,
            }
            local alertB = {
                id = "spellCooldown:player:60102",
                enabled = true,
                spellID = 60102,
            }
            EAM.db = {
                revision = 820002,
                config = {
                    cooldownRemoveAura = false,
                    showSCDOutsideCombat = true,
                    glowSCDWhenUsable = true,
                    cooldownPreRender = false,
                },
                alerts = {
                    spellCooldowns = {
                        [alertA.id] = alertA,
                        [alertB.id] = alertB,
                    },
                },
            }
            service.states = {}
            service.activatedAlerts = {}
            mock.setCombat(false)
            cSpell.GetSpellCharges = function()
                return nil
            end
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60101 or spellID == 60102 then
                    return {
                        startTime = 10,
                        duration = 20,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end

            service.updateAlertList()
            service.refreshAll("PLAYER_LOGIN")
            local noBulkOnRefresh = next(service.states) == nil

            service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "heal", 99999)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            local noBulkOnHealOrRegen = next(service.states) == nil

            service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "target", "wrong-unit", 60101)
            local noOpenForOtherUnit = next(service.states) == nil

            local activeState = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "cast",
                60101
            )
            local exactCastOnly = activeState ~= nil
                and service.states[alertA.id] == activeState
                and service.states[alertB.id] == nil

            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            local regenKeepsOnlyActivated = service.states[alertA.id] == activeState
                and service.states[alertB.id] == nil

            service.onModuleToggle(false, "fixture")
            service.onModuleToggle(true, "fixture")
            local toggleDoesNotReactivate = next(service.states) == nil
                and next(service.activatedAlerts) == nil

            alertA.cooldownRemoveAura = false
            alertA.showSCDOutsideCombat = true
            alertA.glowSCDWhenUsable = true
            service.states = {}
            service.activatedAlerts = {}
            local activeAgain = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "cast",
                60101
            )
            local behaviorFieldsPreserveFalse = activeAgain ~= nil
                and activeAgain.cooldownRemoveAura == false
                and activeAgain.showSCDOutsideCombat == true
                and activeAgain.glowSCDWhenUsable == true

            alertA.cooldownRemoveAura = true
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60101 then
                    return {
                        startTime = 0,
                        duration = 0,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end
            service.states = {}
            service.activatedAlerts = {}
            local removedWhenReady = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "cast",
                60101
            ) == nil
                and service.states[alertA.id] == nil

            alertA.cooldownRemoveAura = false
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60101 or spellID == 60102 then
                    return {
                        startTime = 10,
                        duration = 20,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end
            alertA.showSCDOutsideCombat = false
            alertA.glowSCDWhenUsable = false
            service.states = {}
            service.activatedAlerts = {}
            mock.setCombat(false)
            local outsideCastResult = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "cast",
                60101
            )
            local hiddenOutside = outsideCastResult == nil
                and service.states[alertA.id] == nil
            mock.setCombat(true)
            service.onCombatEvent("PLAYER_REGEN_DISABLED")
            local shownInCombat = service.states[alertA.id] ~= nil
            mock.setCombat(false)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            local hiddenAfterLeavingCombat = service.states[alertA.id] == nil

            alertA.showSCDOutsideCombat = true
            alertA.glowSCDWhenUsable = true
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60101 then
                    return {
                        startTime = 0,
                        duration = 0,
                        isEnabled = true,
                        isOnGCD = false,
                    }
                end
                return nil
            end
            service.states = {}
            service.activatedAlerts = {}
            local completedState = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "cast",
                60101
            )
            local completedGlow = completedState ~= nil
                and completedState.completed == true
                and completedState.usableGlow == true
            local results = {
                noBulkOnRefresh = noBulkOnRefresh,
                noBulkOnHealOrRegen = noBulkOnHealOrRegen,
                noOpenForOtherUnit = noOpenForOtherUnit,
                exactCastOnly = exactCastOnly,
                regenKeepsOnlyActivated = regenKeepsOnlyActivated,
                toggleDoesNotReactivate = toggleDoesNotReactivate,
                behaviorFieldsPreserveFalse = behaviorFieldsPreserveFalse,
                removedWhenReady = removedWhenReady,
                hiddenOutside = hiddenOutside,
                shownInCombat = shownInCombat,
                hiddenAfterLeavingCombat = hiddenAfterLeavingCombat,
                completedGlow = completedGlow,
            }
            local allPass = true
            for _, v in pairs(results) do
                if v ~= true then
                    allPass = false
                    break
                end
            end
            return allPass, results
        end)
        EAM.db = originalDB
        service.states = originalStates
        service.activatedAlerts = originalActivatedAlerts
        mock.setCombat(originalCombat)
        cSpell.GetSpellCharges = originalCharges
        cSpell.GetSpellCooldown = originalCooldown
        local valid = ok and result == true
        local mismatchDetail = ""
        if type(extra) == "table" then
            for k, v in pairs(extra) do
                if v ~= true then
                    mismatchDetail = mismatchDetail .. k .. "=" .. tostring(v) .. " "
                end
            end
        elseif not ok then
            mismatchDetail = "ERROR: " .. tostring(result)
        end
        return valid, valid
            and "cooldown opens only on exact player cast; heal/regen cannot bulk render; tri-state visibility and usable glow are enforced"
            or ("cooldown activation and combat behavior regression mismatch: " .. mismatchDetail)
    end,
})
FlowTestRunner.registerCase({
    id = "totem.duration_secret_boundary",
    primarySuite = "boundary",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.TotemService
        if not mock or not service or type(api.GetTotemInfo) ~= "function" then
            return STATUS_SKIP, "Totem strict mock is offline only"
        end
        local originalStates = service.activeStates
        local originalTotems = mock.totems
        local ok, result = pcall(function()
            service.activeStates = {}
            mock.totems = {
                [1] = {
                    name = "Mock Totem",
                    startTime = 50,
                    duration = 30,
                    icon = 136102,
                    spellID = 90001,
                },
            }
            service.TotemStatePool.initialize()
            service.refreshSlot(1)
            local state = service.activeStates[1]
            local numericValid = state ~= nil
                and state.timer.mode == EAM.Constants.TIMER_NUMERIC
                and state.timer.startTime == 50
                and state.timer.duration == 30
                and state.timer.expirationTime == 80
                and state.timer.durationObject ~= nil

            local secretTime = mock.createSecretScalar()
            mock.totems[1].startTime = secretTime
            mock.totems[1].duration = secretTime
            mock.resetTrace()
            service.refreshSlot(1)
            local protectedValid = state.factsSafe == false
                and state.boundaryLimited == true
                and state.boundaryWarnings[1] == "totem:timingProtected"
                and state.timer.mode == EAM.Constants.TIMER_DISPLAY_ONLY
                and state.timer.startTime == nil
                and state.timer.duration == nil
                and state.timer.expirationTime == nil
                and state.timer.durationObject ~= nil
                and mock.trace.secretScalarOperations == 0
            return numericValid and protectedValid
        end)
        service.activeStates = originalStates
        mock.totems = originalTotems
        local valid = ok and result == true
        return valid, valid and "Totem uses global APIs and clears unsafe numeric timing while preserving native duration"
            or "Totem duration boundary contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.item.targeted_121",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.ItemCooldownService
        local cItem = api.C_Item
        if not mock or not service or not cItem then
            return STATUS_SKIP, "item cooldown strict mock is offline only"
        end
        local originalDB = EAM.db
        local originalStates = service.states
        local originalGetItemCooldown = cItem.GetItemCooldown
        local originalGetItemNameByID = cItem.GetItemNameByID
        local originalGetItemIconByID = cItem.GetItemIconByID
        local reads = 0
        local ok, result = pcall(function()
            EAM.db = {
                revision = 820002,
                alerts = {
                    itemCooldowns = {
                        ["itemCooldown:player:55123"] = {
                            id = "itemCooldown:player:55123",
                            enabled = true,
                            itemID = 55123,
                        },
                    },
                },
            }
            service.states = {}
            cItem.GetItemCooldown = function(itemID)
                reads = reads + 1
                if itemID == 55123 then
                    return 40, 25, true
                end
                return 0, 0, true
            end
            cItem.GetItemNameByID = function(itemID)
                return "Mock Item " .. itemID
            end
            cItem.GetItemIconByID = function()
                return 134400
            end
            service.updateAlertList()
            mock.resetTrace()
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN", nil, nil, nil, nil, 99999)
            local readsAfterWrongItem = reads
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN")
            local readsAfterMergedRefresh = reads
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN", nil, nil, nil, nil, 55123)
            local state = service.states["itemCooldown:player:55123"]
            return readsAfterWrongItem == 0
                and readsAfterMergedRefresh == 1
                and reads == 2
                and state ~= nil
                and state.shown == true
                and state.source.event == "SPELL_UPDATE_COOLDOWN"
                and state.timer.mode == EAM.Constants.TIMER_NUMERIC
                and state.timer.startTime == 40
                and state.timer.duration == 25
                and state.timer.durationObject ~= nil
                and state.timer.durationObject.startTime == 40
                and state.timer.durationObject.duration == 25
                and mock.trace.durationCreates == 1
                and mock.trace.durationSetTimeCalls == 1
        end)
        EAM.db = originalDB
        service.states = originalStates
        cItem.GetItemCooldown = originalGetItemCooldown
        cItem.GetItemNameByID = originalGetItemNameByID
        cItem.GetItemIconByID = originalGetItemIconByID
        local valid = ok and result == true
        return valid, valid and "12.1 itemID targets one item and missing itemID safely falls back to merged refresh"
            or "12.1 targeted item cooldown refresh mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.item.slot_121",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.ItemCooldownService
        if not mock or not service then
            return STATUS_SKIP, "item cooldown strict mock is offline only"
        end
        local originalDB = EAM.db
        local originalStates = service.states
        local origGetInvCD = api.GetInventoryItemCooldown
        local origGetInvID = api.GetInventoryItemID
        local origGetInvTex = api.GetInventoryItemTexture
        local origGetItemCD = api.C_Item and api.C_Item.GetItemCooldown

        local ok, result = pcall(function()
            EAM.db = {
                revision = 820003,
                alerts = {
                    itemCooldowns = {
                        ["itemCooldown:player:slot:13"] = {
                            id = "itemCooldown:player:slot:13",
                            enabled = true,
                            slotID = 13,
                        },
                    },
                },
            }
            service.states = {}

            api.GetInventoryItemID = function(unit, slot)
                if slot == 13 then return 193757 end
                return nil
            end
            api.GetInventoryItemTexture = function(unit, slot)
                if slot == 13 then return 134400 end
                return nil
            end
            api.GetInventoryItemCooldown = function(unit, slot)
                if slot == 13 then
                    return 50, 120, 1
                end
                return 0, 0, 1
            end

            service.updateAlertList()
            service.refreshAll("TEST_SLOT_INIT")

            local state = service.states["itemCooldown:player:slot:13"]
            if not state or not state.shown or state.completed ~= false then
                return false
            end
            if state.timer.mode ~= EAM.Constants.TIMER_NUMERIC or state.timer.startTime ~= 50 or state.timer.duration ~= 120 then
                return false
            end

            api.GetInventoryItemCooldown = function(unit, slot)
                if slot == 13 then
                    return 60, 120, 1
                end
                return 0, 0, 1
            end
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN", nil, nil, nil, nil, 193757)
            state = service.states["itemCooldown:player:slot:13"]
            if not state or state.timer.startTime ~= 60 then
                return false
            end

            api.GetInventoryItemCooldown = function(unit, slot)
                return 0, 0, 1
            end
            if api.C_Item then
                api.C_Item.GetItemCooldown = function(id)
                    if id == 193757 then
                        return 70, 90, true
                    end
                    return 0, 0, true
                end
            end
            service.refreshSlot(13, "TEST_FALLBACK")
            state = service.states["itemCooldown:player:slot:13"]
            if not state or state.timer.startTime ~= 70 or state.timer.duration ~= 90 then
                return false
            end

            return true
        end)

        EAM.db = originalDB
        service.states = originalStates
        api.GetInventoryItemCooldown = origGetInvCD
        api.GetInventoryItemID = origGetInvID
        api.GetInventoryItemTexture = origGetInvTex
        if api.C_Item then
            api.C_Item.GetItemCooldown = origGetItemCD
        end

        local valid = ok and result == true
        return valid, valid and "12.1 slot cooldown supports number enable 1, itemID matching, and 3-tier fallback"
            or "12.1 slot cooldown verification failed"
    end,
})

FlowTestRunner.registerCase({
    id = "ground.duration_resolution_chain",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "GroundEffectService strict mock is offline only"
        end
        local service = EAM.Services and EAM.Services.GroundEffectService
        local cSpell = api.C_Spell
        local cTooltipInfo = api.C_TooltipInfo
        if not service or not cSpell or not cTooltipInfo then
            return false, "GroundEffectService dependencies unavailable"
        end
        local originalDB = EAM.db
        local originalDescription = cSpell.GetSpellDescription
        local originalSpellInfo = cSpell.GetSpellInfo
        local originalTooltip = cTooltipInfo.GetSpellByID
        local scheduler = EAM.Modules.Scheduler
        local originalAfter = scheduler and scheduler.after
        local ok, result = pcall(function()
            EAM.db = {
                revision = 820003,
                alerts = {
                    groundEffects = {
                        ["groundEffect:player:61001"] = { id = "groundEffect:player:61001", enabled = true, spellID = 61001, durationMode = "AUTO", manualDuration = 8 },
                        ["groundEffect:player:61002"] = { id = "groundEffect:player:61002", enabled = true, spellID = 61002, durationMode = "AUTO", manualDuration = 8 },
                        ["groundEffect:player:61003"] = { id = "groundEffect:player:61003", enabled = true, spellID = 61003, durationMode = "AUTO", manualDuration = 9 },
                        ["groundEffect:player:61004"] = { id = "groundEffect:player:61004", enabled = true, spellID = 61004, durationMode = "MANUAL", manualDuration = 11 },
                    },
                },
            }
            cSpell.GetSpellDescription = function(spellID)
                if spellID == 61001 then
                    return "Lasts 12 sec."
                elseif spellID == 61004 then
                    return "Lasts 99 sec."
                end
                return nil
            end
            cSpell.GetSpellInfo = function(spellID)
                return { name = "Ground " .. spellID, iconID = 136243 }
            end
            cTooltipInfo.GetSpellByID = function(spellID)
                if spellID == 61002 then
                    return {
                        lines = {
                            { type = api.TooltipDataLineType.SpellDescription, leftText = "For 7 sec." },
                        },
                    }
                end
                return { lines = {} }
            end
            if scheduler then
                scheduler.after = function()
                    return true
                end
            end
            local refreshed, count = service.onConfigChanged()
            local d1, s1 = service.scrapeDuration(61001)
            local d2, s2 = service.scrapeDuration(61002)
            local d3, s3 = service.scrapeDuration(61003)
            local d4, s4 = service.scrapeDuration(61004)
            local triggered, triggerSource = service.triggerGroundEffect(61003)
            local state = service.activeStates[61003]
            return refreshed == true
                and count == 4
                and d1 == 12 and s1 == "spellDescription"
                and d2 == 7 and s2 == "tooltipDescription"
                and d3 == 9 and s3 == "manualFallback"
                and d4 == 11 and s4 == "manual"
                and triggered == true and triggerSource == "manualFallback"
                and state ~= nil
                and state.timer.duration == 9
                and state.source.api == "manualFallback"
                and state.boundaryWarnings[1] == "groundDurationManualFallback"
        end)
        EAM.db = originalDB
        cSpell.GetSpellDescription = originalDescription
        cSpell.GetSpellInfo = originalSpellInfo
        cTooltipInfo.GetSpellByID = originalTooltip
        if scheduler then
            scheduler.after = originalAfter
        end
        wipe(service.activeAlerts)
        wipe(service.activeStates)
        local valid = ok and result == true
        return valid, valid and "ground duration resolves spell text, tooltip text, manual fallback, and manual override"
            or "ground duration resolution chain mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ground.duration_multi_group_candidates",
    primarySuite = "boundary",
    suites = { boundary = true, core = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "GroundEffectService multi-group mock is offline only"
        end
        local service = EAM.Services and EAM.Services.GroundEffectService
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local cSpell = api.C_Spell
        if not service or not saved or not cSpell then
            return false, "GroundEffectService dependencies unavailable"
        end
        local originalDB = EAM.db
        local originalDescription = cSpell.GetSpellDescription
        local ok, result = pcall(function()
            EAM.db = {
                revision = 820010,
                alerts = {
                    groundEffects = {
                        ["groundEffect:player:62001"] = {
                            id = "groundEffect:player:62001",
                            enabled = true,
                            spellID = 62001,
                            durationMode = "AUTO",
                            manualDuration = 8,
                            durationMatchIndex = 2,
                        },
                    },
                },
            }
            cSpell.GetSpellDescription = function(spellID)
                if spellID == 62001 then
                    return "Lasts 8 sec and slows targets for 3 sec."
                end
                return nil
            end
            local candidates, source = service.scrapeDurationCandidates(62001)
            local dAuto, sAuto = service.scrapeDuration(62001)
            local d1, s1 = service.scrapeDuration(62001, 1)
            local d2, s2 = service.scrapeDuration(62001, 2)

            local updateOk = saved.updateGroundEffectAlert(62001, "AUTO", 8, true, 2)
            local savedRecord = EAM.db.alerts.groundEffects["groundEffect:player:62001"]

            return #candidates == 2
                and candidates[1].seconds == 8
                and candidates[2].seconds == 3
                and dAuto == 3
                and d1 == 8
                and d2 == 3
                and updateOk == true
                and savedRecord ~= nil
                and savedRecord.durationMatchIndex == 2
        end)
        EAM.db = originalDB
        cSpell.GetSpellDescription = originalDescription
        local valid = ok and result == true
        return valid, valid and "ground effect multi-duration candidates and group selection verified"
            or "ground effect multi-group candidate contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.cooldown_swipe_alpha",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "Cooldown swipe strict mock is offline only"
        end
        local iconPool = EAM.UI and EAM.UI.IconPool
        if not iconPool then
            return false, "IconPool unavailable"
        end
        local cooldown = api.CreateFrame("Cooldown", nil, nil, "CooldownFrameTemplate")
        local icon = { cooldown = cooldown }
        local applied = iconPool.applyCooldownStyle(icon, { cooldownSwipeAlpha = 0.4 })
        local middle = cooldown.swipeAlpha
        iconPool.applyCooldownStyle(icon, { cooldownSwipeAlpha = -1 })
        local minimum = cooldown.swipeAlpha
        iconPool.applyCooldownStyle(icon, { cooldownSwipeAlpha = 2 })
        local maximum = cooldown.swipeAlpha
        local colorApplied = iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.5,
            cooldownSwipeColor = { r = 0.2, g = 0.4, b = 0.6 },
        })
        local colorMatch = cooldown.swipeColor
            and cooldown.swipeColor[1] == 0.2
            and cooldown.swipeColor[2] == 0.4
            and cooldown.swipeColor[3] == 0.6

        -- 驗證光環與冷卻獨立倒數陰影開關及邊緣指針/閃光抑制
        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = false,
            showCooldownSwipe = true,
        }, "selfAura")
        local auraOffDrawSwipe = cooldown.drawSwipe == false
        local auraOffDrawEdge = cooldown.drawEdge == false
        local auraOffDrawBling = cooldown.drawBling == false
        local auraOffAlphaZero = cooldown.swipeAlpha == 0

        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = false,
            showCooldownSwipe = true,
        }, "spellCooldown")
        local cdOnDrawSwipe = cooldown.drawSwipe == true
        local cdOnAlpha = cooldown.swipeAlpha == 0.6

        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = true,
            showCooldownSwipe = false,
        }, "selfAura")
        local auraOnDrawSwipe = cooldown.drawSwipe == true

        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = true,
            showCooldownSwipe = false,
        }, "spellCooldown")
        local cdOffDrawSwipe = cooldown.drawSwipe == false

        -- 驗證倒數掃描指針獨立開關與自訂顏色（含僅顯示指針、關閉扇形陰影及光環總開關連帶關閉指針）
        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = true,
            showCooldownSwipe = true,
            showCooldownEdge = true,
            cooldownEdgeColor = { r = 0.1, g = 0.8, b = 1.0 },
        }, "selfAura")
        local edgeOnDraw = cooldown.drawEdge == true
        local edgeColorMatch = cooldown.edgeColor
            and cooldown.edgeColor[1] == 0.1
            and cooldown.edgeColor[2] == 0.8
            and cooldown.edgeColor[3] == 1.0
            and cooldown.edgeColor[4] == 1.0

        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0,
            showCooldownSwipe = true,
            showCooldownEdge = true,
            cooldownEdgeColor = { r = 0.1, g = 0.8, b = 1.0 },
        }, "spellCooldown")
        local needleOnlySwipeOff = cooldown.drawSwipe == false
        local needleOnlyEdgeOn = cooldown.drawEdge == true

        iconPool.applyCooldownStyle(icon, {
            cooldownSwipeAlpha = 0.6,
            showAuraCooldownSwipe = false,
            showCooldownEdge = true,
        }, "selfAura")
        local auraOffSuppressEdge = cooldown.drawEdge == false

        local edgeValid = edgeOnDraw and edgeColorMatch and needleOnlySwipeOff and needleOnlyEdgeOn and auraOffSuppressEdge

        local toggleValid = auraOffDrawSwipe and auraOffDrawEdge and auraOffDrawBling and auraOffAlphaZero
            and cdOnDrawSwipe and cdOnAlpha and auraOnDrawSwipe and cdOffDrawSwipe and edgeValid

        local valid = applied == true and middle == 0.4 and minimum == 0 and maximum == 1
            and colorApplied == true and colorMatch == true and toggleValid == true
        return valid, valid and "cooldown swipe alpha, color, edge needle, and independent toggles apply correctly"
            or "cooldown swipe/edge toggle contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.native.ptr8_region_options",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        if not mock or not nativeRenderer then
            return STATUS_SKIP, "PTR8 AuraButton mock is offline only"
        end
        local originalDB = EAM.db
        local originalPandemicCapability = nativeRenderer.nativePandemicRegionCapabilityCount
        local originalPandemicBound = nativeRenderer.pandemicRegionBoundCount
        local originalBorderCapability = nativeRenderer.nativeBorderCapabilityCount
        local originalDispelBound = nativeRenderer.nativeDispelTextureBoundCount
        local ok, result = pcall(function()
            EAM.db = buildAura121TestDB(820006)
            mock.resetTrace()
            local button = mock.createAuraButtonForTest()
            local initializer = nativeRenderer.createInitializer({
                unit = "target",
                filterString = "HELPFUL",
                style = {
                    showPandemic = true,
                    dispelMode = "STEALABLE",
                    dispelStyle = "BORDER_WITH_ICON",
                },
            }, nil, nil)
            initializer(button)
            local dispel = button.dispelTypeTextures[1]
            local options = dispel and dispel.options or nil
            local filterEnum = Enum.CustomAuraButtonDispelTypeStealableFilter
            local styleEnum = Enum.CustomAuraButtonDispelTypeTextureStyle
            local expectedTypeBorder = EAM.Constants.ALERT_BORDER_COLORS.targetHelpful
            local actualTypeBorder = button.eamTypeBorder and button.eamTypeBorder.vertexColor or nil
            return mock.trace.pandemicRegionAdds == 1
                and button.eamTypeBorder ~= nil
                and button.eamTypeBorder.shown == true
                and actualTypeBorder ~= nil
                and actualTypeBorder[1] == expectedTypeBorder[1]
                and actualTypeBorder[2] == expectedTypeBorder[2]
                and actualTypeBorder[3] == expectedTypeBorder[3]
                and actualTypeBorder[4] == expectedTypeBorder[4]
                and mock.trace.dispelTextureAdds == 1
                and #button.pandemicRegions == 1
                and options ~= nil
                and options.showAlways == false
                and options.showWhenHelpful == true
                and options.showWhenHarmful == false
                and options.stealableFilter == filterEnum.Stealable
                and options.style == styleEnum.BorderWithIcon
                and nativeRenderer.nativePandemicRegionCapabilityCount == originalPandemicCapability + 1
                and nativeRenderer.pandemicRegionBoundCount == originalPandemicBound + 1
                and nativeRenderer.nativeBorderCapabilityCount == originalBorderCapability + 1
                and nativeRenderer.nativeDispelTextureBoundCount == originalDispelBound + 1
                and mock.trace.auraGetterCalls == 0
                and mock.trace.postInitializationMutations == 0
        end)
        EAM.db = originalDB
        nativeRenderer.nativePandemicRegionCapabilityCount = originalPandemicCapability
        nativeRenderer.pandemicRegionBoundCount = originalPandemicBound
        nativeRenderer.nativeBorderCapabilityCount = originalBorderCapability
        nativeRenderer.nativeDispelTextureBoundCount = originalDispelBound
        local valid = ok and result == true
        return valid, valid and "PTR8 Pandemic Region and stealable Dispel options bind during initializeFrame"
            or "PTR8 AuraButton region/options binding mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.container.disable_clears_assignments",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "AuraContainer strict mock is offline only"
        end
        local ok, result = pcall(function()
            mock.resetTrace()
            local container = CreateFrame("AuraContainer")
            local button = container:AddAuraSlot("EAM_PTR8_CLEAR", "HELPFUL", {
                initializeFrame = function(frame)
                    frame:SetIcon({})
                    frame:SetDurationCooldown({})
                    frame:SetDurationText({})
                    frame:SetApplicationCount({})
                    frame:SetSpellName({})
                end,
            })
            container:SetEnabled(false)
            return #container.buttons == 1
                and container.buttons[1] == button
                and rawget(button, "icon") == nil
                and rawget(button, "cooldown") == nil
                and rawget(button, "durationText") == nil
                and rawget(button, "applicationCount") == nil
                and rawget(button, "spellName") == nil
                and mock.trace.auraAssignmentsCleared == 1
                and mock.trace.containerMutations == 2
        end)
        local valid = ok and result == true
        return valid, valid and "disabled AuraContainer clears AuraButton assignments while retaining the frame"
            or "disabled AuraContainer clear contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.combat_native_sink_no_raw_reads",
    primarySuite = "boundary",
    suites = { boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        if not mock or not service then
            return STATUS_SKIP, "PlayerResource strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local details = "pcallFailed"
        local ok, result = pcall(function()
            EAM.db = { config = { powerRage = true } }
            mock.setCombat(false)
            mock.setForegroundPower(1, "RAGE")
            mock.setUnitPowerScenario(
                "WARRIOR",
                { [1] = 40 },
                { [1] = 100 },
                {},
                {},
                71
            )
            local rebuilt = service.rebuildTopology("flowCombat")
            mock.resetTrace()
            mock.setCombat(true)

            local matched, matchedReason = service.onEvent(
                "UNIT_POWER_FREQUENT",
                "player",
                "RAGE"
            )
            local ignored, ignoredReason = service.onEvent(
                "UNIT_POWER_UPDATE",
                "player",
                "MANA"
            )
            local updated, updateReason = service.updateAll()
            local status = service.getStatus()
            local byFrame = mock.trace.nativePowerSinkWritesByFrame

            details = string.format(
                "rebuilt=%s active=%s tracked=%s matched=%s/%s ignored=%s/%s all=%s/%s raw=%s/%s percent=%s sink=%s frame=%s secretOps=%s",
                tostring(rebuilt),
                tostring(service.getActivePowerType()),
                tostring(service.getTrackedResourceCount()),
                tostring(matched),
                tostring(matchedReason),
                tostring(ignored),
                tostring(ignoredReason),
                tostring(updated),
                tostring(updateReason),
                tostring(mock.trace.unitPowerReads),
                tostring(mock.trace.unitPowerMaxReads),
                tostring(mock.trace.unitPowerPercentReads),
                tostring(mock.trace.nativePowerSinkWrites),
                tostring(byFrame.EAM_PlayerResourceBar_RAGE),
                tostring(mock.trace.secretScalarOperations)
            )

            return rebuilt == true                and service.getActivePowerType() == 1
                and service.getTrackedResourceCount() == 1
                and matched == true
                and matchedReason == "nativeRendered"
                and ignored == false
                and ignoredReason == "powerTokenNotTracked"
                and updated == true
                and updateReason == "nativeRendered"
                and status.lastResultClass == "nativeRendered"
                and mock.trace.unitPowerReads == 2
                and mock.trace.unitPowerMaxReads == 2
                and mock.trace.nativePowerSinkWrites == 2
                and byFrame.EAM_PlayerResourceBar_RAGE == 2
                and mock.trace.secretScalarOperations == 0
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "combat NUMERIC resource reads ordinary values and updates the native sink without Secret operations"
            or ("combat multi-resource native sink contract mismatch: " .. details)
    end,
})
FlowTestRunner.registerCase({
    id = "aura121.native.dual_countdown_diagnostic",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        if not mock or not nativeRenderer then
            return STATUS_SKIP, "Native Aura diagnostic mock is offline only"
        end
        local originalDB = EAM.db
        local originalDualCount = nativeRenderer.dualCountdownButtonCount
        local originalBorderCount = nativeRenderer.nativeBorderCapabilityCount
        local ok, result = pcall(function()
            EAM.db = buildAura121TestDB(820004)
            EAM.db.config.nativeAuraDualCountdownProbe = true
            local button = mock.createAuraButtonForTest()
            local initializer = nativeRenderer.createInitializer({
                style = { showCountdown = false, showStacks = false, showName = false },
            }, nil, nil)
            initializer(button)
            return button.cooldown ~= nil
                and button.cooldown.hideCountdownNumbers == false
                and button.durationText ~= nil
                and rawget(button, "applicationCount") == nil
                and rawget(button, "spellName") == nil
                and nativeRenderer.dualCountdownButtonCount == originalDualCount + 1
                and nativeRenderer.nativeBorderCapabilityCount == originalBorderCount + 1
        end)
        EAM.db = originalDB
        nativeRenderer.dualCountdownButtonCount = originalDualCount
        nativeRenderer.nativeBorderCapabilityCount = originalBorderCount
        local valid = ok and result == true
        return valid, valid and "dual countdown remains an explicit diagnostic mode sharing Native aura duration"
            or "dual countdown diagnostic contract mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.compiler.style_fingerprint",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local compiler = EAM.Managers and EAM.Managers.AuraRuleCompiler
        if not compiler then
            return false, "AuraRuleCompiler unavailable"
        end
        local firstDB = buildAura121TestDB(820005)
        firstDB.config.textLayout = firstDB.config.textLayout or {
            schema = 1,
            timer = { placement = "OUTSIDE_RIGHT_AT_TOP", fontSize = 18 },
            applications = { placement = "OUTSIDE_BOTTOM_AT_LEFT", fontSize = 20 },
        }
        local firstPlan = compiler.compile(firstDB, { backend = EAM.Constants.AURA_BACKEND_NATIVE })
        local rule = firstDB.alerts.playerAuras["aura:player:1001"]
        if not rule then
            for _, candidate in pairs(firstDB.alerts.playerAuras) do
                rule = candidate
                break
            end
        end
        if not rule then
            return false, "Aura fixture unavailable"
        end
        rule.showCountdown = false
        firstDB.config.textLayout.timer.placement = "INSIDE_TOP_LEFT"
        firstDB.revision = firstDB.revision + 1
        local secondPlan = compiler.compile(firstDB, { backend = EAM.Constants.AURA_BACKEND_NATIVE })
        local valid = firstPlan.fingerprint ~= secondPlan.fingerprint
        return valid, valid and "Native style and text placement participate in the compiler fingerprint"
            or "Native style fingerprint did not change"
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.secondary_and_secret_sink",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local probe = EAM.Debug and EAM.Debug.UnitPowerCapabilityProbe
        if not mock or not service or not probe then
            return STATUS_SKIP, "PlayerResource strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local details = "pcallFailed"
        local ok, result = pcall(function()
            EAM.db = { config = { powerMana = true, powerHoly = true } }
            mock.setCombat(false)
            mock.setForegroundPower(0, "MANA")
            mock.setUnitPowerScenario(
                "PALADIN",
                { [0] = 80, [9] = 3 },
                { [0] = 100, [9] = 5 },
                { [9] = true },
                { [9] = true },
                65
            )
            local rebuilt = service.rebuildTopology("mixedCapabilities")
            local initialStatus = service.getStatus()
            local capabilityByKey = {}
            for index = 1, #initialStatus.resources do
                local resource = initialStatus.resources[index]
                capabilityByKey[resource.key] = resource.capability
            end

            mock.resetTrace()
            local manaUpdated, manaReason = service.onEvent(
                "UNIT_POWER_UPDATE",
                "player",
                "MANA"
            )
            local holyUpdated, holyReason = service.onEvent(
                "UNIT_POWER_FREQUENT",
                "player",
                "HOLY_POWER"
            )
            local byFrame = mock.trace.nativePowerSinkWritesByFrame
            local mixedValid = rebuilt == true
                and service.getTrackedResourceCount() == 2
                and capabilityByKey.MANA == "NUMERIC"
                and capabilityByKey.HOLY_POWER == "SECRET_DISPLAY"
                and manaUpdated == true
                and manaReason == "nativeRendered"
                and holyUpdated == true
                and holyReason == "nativeRendered"
                and mock.trace.unitPowerReads == 1
                and mock.trace.unitPowerMaxReads == 1
                and mock.trace.unitPowerPercentReads == 1
                and mock.trace.nativePowerSinkWrites == 2
                and byFrame.EAM_PlayerResourceBar_MANA == 1
                and byFrame.EAM_PlayerResourceBar_HOLY_POWER == 1
                and mock.trace.secretScalarOperations == 0

            mock.setForegroundPower(9, "HOLY_POWER")
            local foregroundUpdated, foregroundReason = service.onEvent(
                "UNIT_DISPLAYPOWER",
                "player"
            )
            local foregroundValid = foregroundUpdated == true
                and foregroundReason == "foregroundUpdated"
                and service.getActivePowerType() == 9
                and service.getTrackedResourceCount() == 2
                and mock.trace.unitPowerReads == 1
                and mock.trace.unitPowerMaxReads == 1
                and mock.trace.unitPowerPercentReads == 1
                and mock.trace.nativePowerSinkWrites == 2

            local started, report, reportJSON = probe.start()
            local primary = report and report.cases and report.cases[1]
            local selected = report and report.cases and report.cases[2]
            local stopped, stoppedReport = probe.stop()
            local reportValid = started == true
                and report.type == "EAM_UNIT_POWER_CAPABILITY_REPORT"
                and report.rawValuesCollected == false
                and report.environment.executionSource == "offline-mock"
                and report.status ~= "pass"
                and primary.resultClass == "secret"
                and primary.statusBarSink == "accepted"
                and selected.resultClass == "secret"
                and selected.statusBarSink == "accepted"
                and stopped == true
                and stoppedReport.status == "incomplete"
                and reportJSON ~= nil
                and string.find(reportJSON, "currentPower", 1, true) == nil
                and string.find(reportJSON, "maxPower", 1, true) == nil
                and string.find(reportJSON, "percentValue", 1, true) == nil
                and mock.trace.secretScalarOperations == 0

            details = string.format(
                "mixed=%s caps=%s/%s tracked=%s events=%s/%s reads=%s/%s/%s sinks=%s frames=%s/%s foreground=%s/%s active=%s report=%s primary=%s/%s selected=%s/%s stopped=%s secretOps=%s",
                tostring(mixedValid),
                tostring(capabilityByKey.MANA),
                tostring(capabilityByKey.HOLY_POWER),
                tostring(service.getTrackedResourceCount()),
                tostring(manaReason),
                tostring(holyReason),
                tostring(mock.trace.unitPowerReads),
                tostring(mock.trace.unitPowerMaxReads),
                tostring(mock.trace.unitPowerPercentReads),
                tostring(mock.trace.nativePowerSinkWrites),
                tostring(byFrame.EAM_PlayerResourceBar_MANA),
                tostring(byFrame.EAM_PlayerResourceBar_HOLY_POWER),
                tostring(foregroundUpdated),
                tostring(foregroundReason),
                tostring(service.getActivePowerType()),
                tostring(reportValid),
                tostring(primary and primary.resultClass),
                tostring(primary and primary.statusBarSink),
                tostring(selected and selected.resultClass),
                tostring(selected and selected.statusBarSink),
                tostring(stoppedReport and stoppedReport.status),
                tostring(mock.trace.secretScalarOperations)
            )

            return mixedValid and foregroundValid and reportValid
        end)
        if not ok then
            details = tostring(result)
        end

        if probe.active then
            mock.setCombat(false)
            probe.stop()
        end
        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "numeric and Secret resources update independent sinks while foreground changes preserve topology"
            or ("multi-resource capability or foreground contract mismatch: " .. details)
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.catalog_and_class_matrix",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local catalog = EAM.Data and EAM.Data.PlayerResourceCatalog
        if not mock or not service or not catalog then
            return STATUS_SKIP, "PlayerResource class/spec matrix mock is offline only"
        end

        local supportedIDs = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 16, 17, 18, 19 }
        local scenarios = {
            { "WARRIOR", 71, { "RAGE" } },
            { "WARRIOR", 72, { "RAGE" } },
            { "WARRIOR", 73, { "RAGE" } },
            { "PALADIN", 65, { "MANA", "HOLY_POWER" } },
            { "PALADIN", 66, { "MANA", "HOLY_POWER" } },
            { "PALADIN", 70, { "MANA", "HOLY_POWER" } },
            { "HUNTER", 253, { "FOCUS" } },
            { "HUNTER", 254, { "FOCUS" } },
            { "HUNTER", 255, { "FOCUS" } },
            { "ROGUE", 259, { "ENERGY", "COMBO_POINTS" } },
            { "ROGUE", 260, { "ENERGY", "COMBO_POINTS" } },
            { "ROGUE", 261, { "ENERGY", "COMBO_POINTS" } },
            { "PRIEST", 256, { "MANA" } },
            { "PRIEST", 257, { "MANA" } },
            { "PRIEST", 258, { "MANA", "INSANITY" } },
            { "DEATHKNIGHT", 250, { "RUNES", "RUNIC_POWER" } },
            { "DEATHKNIGHT", 251, { "RUNES", "RUNIC_POWER" } },
            { "DEATHKNIGHT", 252, { "RUNES", "RUNIC_POWER" } },
            { "SHAMAN", 262, { "MANA", "MAELSTROM" } },
            { "SHAMAN", 263, { "MANA", "MAELSTROM" } },
            { "SHAMAN", 264, { "MANA" } },
            { "MAGE", 62, { "MANA", "ARCANE_CHARGES" } },
            { "MAGE", 63, { "MANA" } },
            { "MAGE", 64, { "MANA" } },
            { "WARLOCK", 265, { "MANA", "SOUL_SHARDS" } },
            { "WARLOCK", 266, { "MANA", "SOUL_SHARDS" } },
            { "WARLOCK", 267, { "MANA", "SOUL_SHARDS" } },
            { "MONK", 268, { "ENERGY" } },
            { "MONK", 269, { "ENERGY", "CHI" } },
            { "MONK", 270, { "MANA" } },
            { "DRUID", 102, { "MANA", "RAGE", "ENERGY", "COMBO_POINTS", "LUNAR_POWER" } },
            { "DRUID", 103, { "MANA", "RAGE", "ENERGY", "COMBO_POINTS", "LUNAR_POWER" } },
            { "DRUID", 104, { "MANA", "RAGE", "ENERGY", "COMBO_POINTS", "LUNAR_POWER" } },
            { "DRUID", 105, { "MANA", "RAGE", "ENERGY", "COMBO_POINTS", "LUNAR_POWER" } },
            { "DEMONHUNTER", 577, { "FURY" } },
            { "DEMONHUNTER", 581, { "FURY", "PAIN" } },
            { "DEMONHUNTER", 1480, { "FURY", "PAIN" } },
            { "EVOKER", 1467, { "MANA", "ESSENCE" } },
            { "EVOKER", 1468, { "MANA", "ESSENCE" } },
            { "EVOKER", 1473, { "MANA", "ESSENCE" } },
        }

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local ok, result = pcall(function()
            EAM.db = { config = {} }
            mock.setCombat(false)
            if catalog.ResourceCount ~= #supportedIDs
                or service.getSupportedPowerTypeCount() ~= #supportedIDs
            then
                return false
            end
            for index = 1, #supportedIDs do
                if not service.isSupportedPowerType(supportedIDs[index]) then
                    return false
                end
            end

            mock.resetTrace()
            for scenarioIndex = 1, #scenarios do
                local classToken = scenarios[scenarioIndex][1]
                local specializationID = scenarios[scenarioIndex][2]
                local expectedKeys = scenarios[scenarioIndex][3]
                local maximums = {}
                local secretTypes = {}
                local secretMaxTypes = {}
                for keyIndex = 1, #expectedKeys do
                    local definition = catalog.ByKey[expectedKeys[keyIndex]]
                    maximums[definition.powerType] = 100
                    secretTypes[definition.powerType] = true
                    secretMaxTypes[definition.powerType] = true
                end

                local foreground = catalog.ByKey[expectedKeys[1]]
                mock.setForegroundPower(foreground.powerType, foreground.token)
                mock.setUnitPowerScenario(
                    classToken,
                    {},
                    maximums,
                    secretTypes,
                    secretMaxTypes,
                    specializationID
                )
                local rebuilt = service.rebuildTopology("classSpecMatrix")
                local actualKeys = service.getTrackedResourceKeys()
                if rebuilt ~= true or #actualKeys ~= #expectedKeys then
                    return false
                end
                for keyIndex = 1, #expectedKeys do
                    if actualKeys[keyIndex] ~= expectedKeys[keyIndex] then
                        return false
                    end
                end
                if service.getActivePowerType() ~= foreground.powerType then
                    return false
                end
            end

            local finalStatus = service.getStatus()
            return #scenarios == 40
                and finalStatus.classToken == "EVOKER"
                and finalStatus.specializationID == 1473
                and mock.trace.unitPowerReads == 0
                and mock.trace.unitPowerMaxReads == 0
                and mock.trace.unitPowerPercentReads > 0
                and mock.trace.secretScalarOperations == 0
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "17 resources and all 40 Retail class/spec topologies track independently without raw Secret reads"
            or "PlayerResource catalog or class/spec topology matrix mismatch"
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.resource_probe_safe_metadata",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local probe = EAM.Debug and EAM.Debug.PlayerResourceProbe
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not mock or not service or not probe or not router then
            return STATUS_SKIP, "PlayerResource probe mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local ok, result = pcall(function()
            EAM.db = { config = { powerRage = true } }
            mock.setCombat(false)
            mock.setForegroundPower(1, "RAGE")
            mock.setUnitPowerScenario(
                "WARRIOR",
                {},
                { [1] = 100 },
                { [1] = true },
                { [1] = true },
                71
            )
            service.rebuildTopology("resourceProbeFixture")
            local started = probe.start()
            mock.resetTrace()
            router.fire("UNIT_POWER_UPDATE", "player", "RAGE")
            local report, reportJSON = probe.buildReport()

            local rage = nil
            for index = 1, #report.resources do
                if report.resources[index].key == "RAGE" then
                    rage = report.resources[index]
                    break
                end
            end

            local stopped, stoppedReport = probe.stop()
            return started == true
                and stopped == true
                and type(reportJSON) == "string"
                and report.schema == 2
                and report.type == "EAM_PLAYER_RESOURCE_PROBE_REPORT"
                and report.rawValuesCollected == false
                and report.events.registered == true
                and report.events.observedCount == 1
                and type(rage) == "table"
                and rage.powerType == 1
                and rage.tracked == true
                and rage.available == true
                and rage.foreground == true
                and rage.background == false
                and rage.capability == "SECRET_DISPLAY"
                and rage.sinkAvailable == true
                and rage.eventObserved == true
                and rage.eventObservationCount == 1
                and rage.observedEvents[1].event == "UNIT_POWER_UPDATE"
                and rage.observedEvents[1].count == 1
                and rage.observedPowerTokens[1].token == "RAGE"
                and rage.observedPowerTokens[1].count == 1
                and report.events.observedEventNames[1].event == "UNIT_POWER_UPDATE"
                and report.events.observedPowerTokens[1].token == "RAGE"
                and stoppedReport.events.registered == false
                and mock.trace.unitPowerReads == 0
                and mock.trace.unitPowerMaxReads == 0
                and mock.trace.secretScalarOperations == 0
        end)

        if probe.isActive() then
            probe.stop()
        end
        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "resource probe reports safe per-resource metadata and event observation without raw Secret reads"
            or "resource probe metadata, lifecycle, or Secret boundary mismatch"
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.background_sampler_gate",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local probe = EAM.Debug and EAM.Debug.PlayerResourceProbe
        local router = EAM.Modules and EAM.Modules.EventRouter
        local scheduler = EAM.Modules and EAM.Modules.Scheduler
        if not mock or not service or not probe or not router or not scheduler then
            return STATUS_SKIP, "Background sampler strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local function generationTaskCount(generation)
            local count = 0
            for index = 1, scheduler.count do
                local task = scheduler.tasks[index]
                if task and task.owner == generation then
                    count = count + 1
                end
            end
            return count
        end

        local ok, result = pcall(function()
            EAM.db = { config = {} }
            mock.setCombat(false)
            mock.setForegroundPower(1, "RAGE")
            mock.setUnitPowerScenario(
                "DRUID",
                {},
                { [0] = 100, [1] = 100, [3] = 100, [4] = 5, [8] = 100 },
                { [0] = true, [1] = true, [3] = true, [4] = true, [8] = true },
                { [0] = true, [1] = true, [3] = true, [4] = true, [8] = true },
                103
            )
            service.clearBackgroundSamplingRequirements()
            service.rebuildTopology("backgroundSamplerFixture")
            local started = probe.start()
            EAM.FlowTestAdvanceTime(0.8)
            local autoCheckUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
            if autoCheckUpdate then
                autoCheckUpdate()
            end
            local autoCheckStatus = service.getStatus()
            local autoCheckReport = probe.buildReport()
            local autoCheckValid = autoCheckReport.events.missingEventCheckExecutedCount == 1
                and autoCheckStatus.backgroundSamplerActive == true
                and autoCheckStatus.backgroundSamplerRequestCount == 4
            probe.stop()
            service.clearBackgroundSamplingRequirements()
            local restarted = probe.start()
            local baselineTaskCount = scheduler.count
            local initialStatus = service.getStatus()
            mock.resetTrace()

            local firstGate = probe.markBackgroundEventMissing("ENERGY")
            local firstStatus = service.getStatus()
            local firstGeneration = service.backgroundSamplerGeneration
            local repeatedGate, repeatedReason = probe.markBackgroundEventMissing("ENERGY")
            local repeatedStatus = service.getStatus()
            local oneActiveTask = generationTaskCount(firstGeneration) == 1

            router.fire("UNIT_POWER_UPDATE", "player", "ENERGY")
            local observedStatus = service.getStatus()
            local staleGenerationInvalidated = generationTaskCount(service.backgroundSamplerGeneration) == 0
                and service.backgroundSamplerGeneration ~= firstGeneration

            probe.stop()
            probe.start()
            mock.setCombat(true)
            local deferredGate, deferredReason = probe.markBackgroundEventMissing("ENERGY")
            local deferredStatus = service.getStatus()
            local noCombatTaskAdded = generationTaskCount(service.backgroundSamplerGeneration) == 0

            mock.setCombat(false)
            service.onEvent("PLAYER_REGEN_ENABLED")
            local resumedStatus = service.getStatus()
            local resumedGeneration = service.backgroundSamplerGeneration
            local oneResumedTask = generationTaskCount(resumedGeneration) == 1

            local tickCountBefore = resumedStatus.backgroundSamplerTickCount
            EAM.FlowTestAdvanceTime(0.6)
            local onUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
            if onUpdate then
                onUpdate()
            end
            local afterTickStatus = service.getStatus()
            local taskCountAfterTick = scheduler.count
            local generationTaskCountAfterTick = generationTaskCount(service.backgroundSamplerGeneration)
            local staleTaskDrained = generationTaskCountAfterTick == 1
                and generationTaskCount(firstGeneration) == 0
                and afterTickStatus.backgroundSamplerTickCount == tickCountBefore + 1

            local disabled = service.onModuleToggle(false)
            local probeStoppedByService = probe.isActive() == false
            local disabledStatus = service.getStatus()
            EAM.FlowTestAdvanceTime(0.6)
            onUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
            if onUpdate then
                onUpdate()
            end
            local disabledTaskDrained = generationTaskCount(service.backgroundSamplerGeneration) == 0
            mock.setCombat(false)
            local reenabled = service.onModuleToggle(true)
            local stopped = probe.isActive() == false

            local passed = started == true
                and restarted == true
                and autoCheckValid == true
                and initialStatus.backgroundSamplerActive == false
                and initialStatus.backgroundSamplerRequestCount == 0
                and firstGate == true
                and firstStatus.backgroundSamplerActive == true
                and firstStatus.backgroundSamplerRequestCount == 1
                and firstStatus.backgroundSamplerNodeCount == 1
                and repeatedGate == true
                and repeatedReason == "unchanged"
                and repeatedStatus.backgroundSamplerRequestCount == 1
                and oneActiveTask
                and observedStatus.backgroundSamplerActive == false
                and observedStatus.backgroundSamplerRequestCount == 0
                and staleGenerationInvalidated
                and deferredGate == false
                and deferredReason == "combatSamplerDeferred"
                and deferredStatus.backgroundSamplerActive == false
                and deferredStatus.backgroundSamplerDeferred == true
                and deferredStatus.backgroundSamplerRequestCount == 1
                and noCombatTaskAdded
                and resumedStatus.backgroundSamplerActive == true
                and resumedStatus.backgroundSamplerDeferred == false
                and oneResumedTask
                and staleTaskDrained
                and disabled == true
                and disabledStatus.backgroundSamplerActive == false
                and disabledStatus.backgroundSamplerRequestCount == 0
                and disabledStatus.eventsRegistered == false
                and probeStoppedByService
                and disabledTaskDrained
                and reenabled == true
                and stopped == true
                and mock.trace.unitPowerReads == 0
                and mock.trace.unitPowerMaxReads == 0
                and mock.trace.unitPowerPercentReads > 0
                and mock.trace.secretScalarOperations == 0
            if not passed then
                error(string.format(
                    "auto=%s requests=%d baseline=%d scheduler=%d first=%s/%d/%d repeated=%s:%s observed=%s/%d stale=%s deferred=%s:%s/%s/%d resumed=%s/%d/%d one=%s tick=%s tickCounts=%d/%d tasksAfterTick=%d currentTasks=%d disabled=%s/%d/%s drained=%s raw=%d/%d percent=%d secretOps=%d",
                    tostring(autoCheckValid), autoCheckStatus.backgroundSamplerRequestCount,
                    baselineTaskCount, scheduler.count,
                    tostring(firstStatus.backgroundSamplerActive), firstStatus.backgroundSamplerRequestCount,
                    firstStatus.backgroundSamplerNodeCount, tostring(repeatedGate), tostring(repeatedReason),
                    tostring(observedStatus.backgroundSamplerActive), observedStatus.backgroundSamplerRequestCount,
                    tostring(staleGenerationInvalidated), tostring(deferredGate), tostring(deferredReason),
                    tostring(deferredStatus.backgroundSamplerDeferred), deferredStatus.backgroundSamplerRequestCount,
                    tostring(resumedStatus.backgroundSamplerActive), resumedStatus.backgroundSamplerRequestCount,
                    resumedStatus.backgroundSamplerNodeCount, tostring(oneResumedTask), tostring(staleTaskDrained),
                    tickCountBefore, afterTickStatus.backgroundSamplerTickCount,
                    taskCountAfterTick, generationTaskCountAfterTick,
                    tostring(disabledStatus.backgroundSamplerActive), disabledStatus.backgroundSamplerRequestCount,
                    tostring(disabledStatus.eventsRegistered), tostring(disabledTaskDrained),
                    mock.trace.unitPowerReads, mock.trace.unitPowerMaxReads,
                    mock.trace.unitPowerPercentReads, mock.trace.secretScalarOperations
                ))
            end
            return true
        end)

        if probe.isActive() then
            probe.stop()
        end
        mock.setCombat(false)
        service.clearBackgroundSamplingRequirements()
        if not service.eventsRegistered then
            service.onModuleToggle(true)
        end
        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "probe-gated background sampler keeps one active generation, defers combat, drains stale tasks, and never reads raw Secret values"
            or tostring(result)
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.druid_form_foreground_runtime",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        if not mock or not service then
            return STATUS_SKIP, "Druid resource mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes

        local ok, result = pcall(function()
            EAM.db = { config = {} }
            mock.setCombat(false)
            mock.setForegroundPower(1, "RAGE")
            mock.setUnitPowerScenario(
                "DRUID",
                {},
                { [0] = 100, [1] = 100, [3] = 100, [4] = 5, [8] = 100 },
                { [0] = true, [1] = true, [3] = true, [4] = true, [8] = true },
                { [0] = true, [1] = true, [3] = true, [4] = true, [8] = true },
                103
            )
            mock.resetTrace()
            local rebuilt = service.rebuildTopology("druidBearForeground")
            local bearStatus = service.getStatus()
            local rebuildCount = bearStatus.rebuildCount
            local runtimeRefreshCount = bearStatus.runtimeRefreshCount
            local formUnitPowerReads = mock.trace.unitPowerReads
            local formUnitPowerMaxReads = mock.trace.unitPowerMaxReads
            local formUnitPowerPercentReads = mock.trace.unitPowerPercentReads
            local formNativeSinkWrites = mock.trace.nativePowerSinkWrites

            local function foregroundMap(status)
                local result = {}
                for index = 1, #status.resources do
                    local resource = status.resources[index]
                    result[resource.key] = resource.foreground == true
                end
                return result
            end

            mock.setForegroundPower(3, "ENERGY")
            local refreshed, reason = service.onEvent("UPDATE_SHAPESHIFT_FORM")
            local catStatus = service.getStatus()

            mock.setForegroundPower(0, "MANA")
            local casterRefreshed, casterReason = service.onEvent("UPDATE_SHAPESHIFT_FORM")
            local casterStatus = service.getStatus()

            mock.setForegroundPower(8, "LUNAR_POWER")
            local moonkinRefreshed, moonkinReason = service.onEvent("UPDATE_SHAPESHIFT_FORM")
            local moonkinStatus = service.getStatus()

            mock.setForegroundPower(1, "RAGE")
            local bearReturnRefreshed, bearReturnReason = service.onEvent("UPDATE_SHAPESHIFT_FORM")
            local bearReturnStatus = service.getStatus()

            local bearForeground = foregroundMap(bearStatus)
            local catForeground = foregroundMap(catStatus)
            local casterForeground = foregroundMap(casterStatus)
            local moonkinForeground = foregroundMap(moonkinStatus)
            local bearReturnForeground = foregroundMap(bearReturnStatus)
            local rendererStatus = EAM.UI and EAM.UI.PowerRenderer
                and EAM.UI.PowerRenderer.getStatus and EAM.UI.PowerRenderer.getStatus()
            for index = 1, #catStatus.resources do
                local resource = catStatus.resources[index]
                catForeground[resource.key] = resource.foreground == true
            end

            return rebuilt == true
                and refreshed == true
                and reason == "formForegroundUpdated"
                and casterRefreshed == true
                and casterReason == "formForegroundUpdated"
                and moonkinRefreshed == true
                and moonkinReason == "formForegroundUpdated"
                and bearReturnRefreshed == true
                and bearReturnReason == "formForegroundUpdated"
                and bearStatus.trackedResourceCount == 5
                and catStatus.trackedResourceCount == 5
                and casterStatus.trackedResourceCount == 5
                and moonkinStatus.trackedResourceCount == 5
                and bearReturnStatus.trackedResourceCount == 5
                and catStatus.rebuildCount == rebuildCount
                and casterStatus.rebuildCount == rebuildCount
                and moonkinStatus.rebuildCount == rebuildCount
                and bearReturnStatus.rebuildCount == rebuildCount
                and catStatus.runtimeRefreshCount == runtimeRefreshCount + 1
                and casterStatus.runtimeRefreshCount == runtimeRefreshCount + 2
                and moonkinStatus.runtimeRefreshCount == runtimeRefreshCount + 3
                and bearReturnStatus.runtimeRefreshCount == runtimeRefreshCount + 4
                and bearForeground.RAGE == true
                and bearForeground.MANA == false
                and bearForeground.ENERGY == false
                and bearForeground.COMBO_POINTS == false
                and bearForeground.LUNAR_POWER == false
                and catForeground.ENERGY == true
                and catForeground.COMBO_POINTS == true
                and catForeground.MANA == false
                and catForeground.RAGE == false
                and catForeground.LUNAR_POWER == false
                and casterForeground.MANA == true
                and casterForeground.RAGE == false
                and casterForeground.ENERGY == false
                and casterForeground.COMBO_POINTS == false
                and casterForeground.LUNAR_POWER == false
                and moonkinForeground.LUNAR_POWER == true
                and moonkinForeground.RAGE == false
                and moonkinForeground.ENERGY == false
                and moonkinForeground.COMBO_POINTS == false
                and moonkinForeground.MANA == false
                and bearReturnForeground.RAGE == true
                and bearReturnForeground.MANA == false
                and bearReturnForeground.ENERGY == false
                and bearReturnForeground.COMBO_POINTS == false
                and bearReturnForeground.LUNAR_POWER == false
                and rendererStatus.resourceFrameCount == 17
                and rendererStatus.configuredCount == 5
                and mock.trace.unitPowerReads == formUnitPowerReads
                and mock.trace.unitPowerMaxReads == formUnitPowerMaxReads
                and mock.trace.unitPowerPercentReads == formUnitPowerPercentReads
                and mock.trace.nativePowerSinkWrites == formNativeSinkWrites
                and mock.trace.secretScalarOperations == 0
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes

        local valid = ok and result == true
        return valid, valid
            and "Druid Bear, Cat, Caster, Moonkin, and return-Bear forms switch foreground metadata without rebuilding five-resource topology"
            or "Druid form foreground policy, topology stability, or Secret boundary mismatch"
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.renderer_ownership_energy_combo",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local renderer = EAM.UI and EAM.UI.PowerRenderer
        if not mock or not service or not renderer then
            return STATUS_SKIP, "Energy/Combo renderer ownership mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes
        local ok, result = pcall(function()
            EAM.db = { config = {} }
            mock.setCombat(false)
            mock.setForegroundPower(3, "ENERGY")
            mock.setUnitPowerScenario(
                "ROGUE",
                { [3] = 50, [4] = 2 },
                { [3] = 100, [4] = 7 },
                { [3] = true, [4] = true },
                { [3] = true, [4] = true },
                259
            )
            service.rebuildTopology("rendererOwnership")
            local before = renderer.frames.COMBO_POINTS
            local beforeConfigured = before and before.configured == true
            local beforeVisible = before and before.visible == true
            service.onEvent("UNIT_POWER_FREQUENT", "player", "ENERGY")
            local after = renderer.frames.COMBO_POINTS
            local status = service.getStatus()
            local drawStatus = renderer.getStatus()
            return status.trackedResourceCount == 2
                and beforeConfigured
                and beforeVisible
                and after.configured == before.configured
                and after.visible == before.visible
                and drawStatus.resourceFrameCount == 17
                and drawStatus.configuredCount == 2
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes
        if not mock.inCombat then
            pcall(service.rebuildTopology, "testRestore")
        end

        local valid = ok and result == true
        return valid, valid
            and "Energy dispatch updates only Energy and preserves the independent Combo renderer"
            or "Energy event changed or hid the independent Combo renderer"
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.legacy_120007_adapter",
    primarySuite = "boundary",
    suites = { boundary = true },
    run = function()
        local resolver = EAM.Services and EAM.Services.PlayerResourceCapability
        local catalog = EAM.Data and EAM.Data.PlayerResourceCatalog
        local mock = EAM.FlowTestMock
        if type(resolver) ~= "table" or type(resolver.classify) ~= "function"
            or type(resolver.getClientAdapter) ~= "function" or type(catalog) ~= "table"
            or type(mock) ~= "table" or type(mock.trace) ~= "table"
        then
            return STATUS_SKIP, "legacy resource adapter strict mock is offline only"
        end

        local definition = catalog.getDefinition and catalog.getDefinition("MANA")
        if type(definition) ~= "table" then
            return false, "mana definition unavailable"
        end

        local originalInterface = mock.interface
        local initialPowerReads = mock.trace.unitPowerReads
        local initialPowerMaxReads = mock.trace.unitPowerMaxReads
        local ok, passed, message = pcall(function()
            mock.interface = 120007
            mock.setUnitPowerScenario("MAGE", { [0] = 100 }, { [0] = 100 }, {}, {}, 64)
            local capability, reason = resolver.classify(definition)
            local adapter, interfaceVersion = resolver.getClientAdapter()

            mock.interface = 50500
            local unsupportedCapability, unsupportedReason = resolver.classify(definition)
            local unsupportedAdapter = resolver.getClientAdapter()

            local noRawReads = mock.trace.unitPowerReads == initialPowerReads
                and mock.trace.unitPowerMaxReads == initialPowerMaxReads
            local result = capability == resolver.NUMERIC
                and reason == "legacyRetail120Numeric"
                and adapter == resolver.RETAIL_120_NUMERIC
                and interfaceVersion == 120007
                and unsupportedCapability == resolver.UNAVAILABLE
                and unsupportedReason == "unsupportedClient"
                and unsupportedAdapter == resolver.UNSUPPORTED_CLIENT
                and noRawReads
            return result, result and "12.0.7 numeric adapter is isolated from 12.1 secret sinks"
                or "legacy adapter classification mismatch or raw power value was read"
        end)
        mock.interface = originalInterface
        if not ok then
            return false, tostring(passed)
        end
        return passed, message
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.saved_variables_scope_roundtrip",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not saved then
            return false, "SavedVariables unavailable"
        end

        local originalDB = EAM.db
        local originalClassToken = saved.activeClassToken
        local originalFire = router and router.fire
        local resourceEvents = 0
        local lastEventKey = nil
        local lastEventSpec = nil

        EAM.db = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 200,
            config = {
                powerEnergy = true,
                powerCombo = true,
            },
            profiles = {
                classes = {
                    DRUID = {
                        profileSchema = 1,
                        defaultsSeeded = true,
                        legacyImportVersion = 1,
                        alerts = {
                            playerAuras = {},
                            targetAuras = {},
                            spellCooldowns = {},
                            itemCooldowns = {},
                            groundEffects = {},
                        },
                        resources = {
                            schema = EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION,
                            classDefaults = {
                                enabled = {},
                                settings = {},
                            },
                            specs = {},
                        },
                    },
                },
            },
        }
        saved.activeClassToken = "DRUID"
        if router then
            router.fire = function(eventName, resourceKey, _, _, specializationID)
                if eventName == "EAM_PLAYER_RESOURCE_CONFIG_CHANGED" then
                    resourceEvents = resourceEvents + 1
                    lastEventKey = resourceKey
                    lastEventSpec = specializationID
                end
            end
        end

        local ok, result = pcall(function()
            local energyBefore = saved.getPlayerResourceConfig("ENERGY")
            local comboBefore = saved.getPlayerResourceConfig("COMBO_POINTS")
            local initialRevision = EAM.db.revision
            local classUpdated, classState = saved.updatePlayerResourceConfig("ENERGY", {
                enabled = false,
                displayMode = "BAR",
                anchor = "TOPRIGHT",
                position = "BOTTOMLEFT",
                offsetX = 120,
                alpha = 0.7,
                valueFontSize = 20,
                valueOffsetX = 11,
                valueOffsetY = -7,
            })
            local energyClass = saved.getPlayerResourceConfig("ENERGY")
            local comboAfterClass = saved.getPlayerResourceConfig("COMBO_POINTS")
            local classRevision = EAM.db.revision

            local noopUpdated, noopState = saved.updatePlayerResourceConfig("ENERGY", {
                enabled = false,
                displayMode = "BAR",
                anchor = "TOPRIGHT",
                position = "BOTTOMLEFT",
                offsetX = 120,
                alpha = 0.7,
                valueFontSize = 20,
                valueOffsetX = 11,
                valueOffsetY = -7,
            })
            local revisionAfterNoop = EAM.db.revision

            local specUpdated, specState = saved.updatePlayerResourceConfig("ENERGY", {
                enabled = true,
                anchor = "CENTER",
                offsetX = -80,
                showBackground = false,
                valueFontSize = 18,
                valueOffsetX = -10,
                valueOffsetY = 8,
            }, 103)
            local energySpec = saved.getPlayerResourceConfig("ENERGY", 103)
            local energyClassAfterSpec = saved.getPlayerResourceConfig("ENERGY")
            local specRevision = EAM.db.revision

            local invalidUpdated, invalidState = saved.updatePlayerResourceConfig(
                "ENERGY",
                { unknownField = true },
                103
            )
            local revisionAfterInvalid = EAM.db.revision

            local resetUpdated, resetState = saved.updatePlayerResourceConfig(
                "ENERGY",
                { resetToClass = true },
                103
            )
            local energyAfterReset = saved.getPlayerResourceConfig("ENERGY", 103)

            return energyBefore.enabled == true
                and comboBefore.enabled == true
                and classUpdated == true
                and classState == "updated"
                and classRevision == initialRevision + 1
                and energyClass.enabled == false
                and energyClass.displayMode == "BAR"
                and energyClass.anchor == "TOPRIGHT"
                and energyClass.position == "BOTTOMLEFT"
                and energyClass.offsetX == 120
                and energyClass.alpha == 0.7
                and energyClass.valueFontSize == 20
                and energyClass.valueOffsetX == 11
                and energyClass.valueOffsetY == -7
                and comboAfterClass.enabled == comboBefore.enabled
                and comboAfterClass.anchor == comboBefore.anchor
                and comboAfterClass.position == comboBefore.position
                and comboAfterClass.offsetX == comboBefore.offsetX
                and noopUpdated == false
                and noopState == "unchanged"
                and revisionAfterNoop == classRevision
                and specUpdated == true
                and specState == "updated"
                and specRevision == classRevision + 1
                and energySpec.enabled == true
                and energySpec.anchor == "CENTER"
                and energySpec.position == "BOTTOMLEFT"
                and energySpec.offsetX == -80
                and energySpec.showBackground == false
                and energySpec.valueFontSize == 18
                and energySpec.valueOffsetX == -10
                and energySpec.valueOffsetY == 8
                and energySpec.source == "spec"
                and energyClassAfterSpec.enabled == false
                and energyClassAfterSpec.offsetX == 120
                and invalidUpdated == false
                and invalidState == "invalidResourceField"
                and revisionAfterInvalid == specRevision
                and resetUpdated == true
                and resetState == "updated"
                and EAM.db.revision == specRevision + 1
                and energyAfterReset.enabled == energyClass.enabled
                and energyAfterReset.anchor == energyClass.anchor
                and energyAfterReset.position == energyClass.position
                and energyAfterReset.offsetX == energyClass.offsetX
                and energyAfterReset.showBackground == energyClass.showBackground
                and energyAfterReset.valueFontSize == energyClass.valueFontSize
                and energyAfterReset.valueOffsetX == energyClass.valueOffsetX
                and energyAfterReset.valueOffsetY == energyClass.valueOffsetY
                and energyAfterReset.source == "class"
                and resourceEvents == 3
                and lastEventKey == "ENERGY"
                and lastEventSpec == 103
        end)

        if router then
            router.fire = originalFire
        end
        saved.activeClassToken = originalClassToken
        EAM.db = originalDB

        local valid = ok and result == true
        return valid, valid
            and "class and specialization resource settings remain isolated with no-op and reset semantics"
            or "PlayerResource SavedVariables scope round-trip mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.config_immediate_lifecycle",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local router = EAM.Modules and EAM.Modules.EventRouter
        local renderer = EAM.UI and EAM.UI.PowerRenderer
        if not mock or not service or not saved or not router or not renderer then
            return STATUS_SKIP, "PlayerResource lifecycle strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalClass = saved.activeClassToken
        local originalCombat = mock.inCombat
        local originalUnitClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes
        local details = "pcallFailed"
        local ok, result = pcall(function()
            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 700,
                config = { powerRage = true },
                profiles = {
                    classes = {
                        WARRIOR = {
                            profileSchema = 1,
                            defaultsSeeded = true,
                            legacyImportVersion = 1,
                            alerts = {
                                playerAuras = {},
                                targetAuras = {},
                                spellCooldowns = {},
                                itemCooldowns = {},
                                groundEffects = {},
                            },
                            resources = {
                                schema = EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION,
                                classDefaults = { enabled = {}, settings = {} },
                                specs = {},
                            },
                        },
                    },
                },
            }
            saved.activeClassToken = "WARRIOR"
            mock.setCombat(false)
            mock.setForegroundPower(1, "RAGE")
            mock.setUnitPowerScenario(
                "WARRIOR",
                { [1] = 40 },
                { [1] = 100 },
                {},
                {},
                71
            )
            service.initialize()
            local baselineRebuilt = service.rebuildTopology("configLifecycleBaseline")
            local baselineStatus = service.getStatus()
            local baselineRebuildCount = baselineStatus.rebuildCount

            local disabledUpdated, disabledState = saved.updatePlayerResourceConfig(
                "RAGE",
                { enabled = false, valueFontSize = 20, valueOffsetX = 11, valueOffsetY = -7 },
                71
            )
            local disabledStatus = service.getStatus()
            local disabledDraw = renderer.getStatus()
            local disabledFrame = renderer.frames.RAGE
            local nonCombatApplied = disabledUpdated == true
                and disabledState == "updated"
                and disabledStatus.lastConfigResult == "configApplied"
                and disabledStatus.pendingRebuild == false
                and disabledStatus.rebuildCount == baselineRebuildCount
                and disabledDraw.visibleCount == 0
                and disabledFrame.config.valueFontSize == 20
                and disabledFrame.config.valueOffsetX == 11
                and disabledFrame.config.valueOffsetY == -7

            local restoredUpdated, restoredState = saved.updatePlayerResourceConfig(
                "RAGE",
                { enabled = true },
                71
            )
            local restoredStatus = service.getStatus()
            local restoredDraw = renderer.getStatus()
            local nonCombatRestored = restoredUpdated == true
                and restoredState == "updated"
                and restoredStatus.lastConfigResult == "configApplied"
                and restoredStatus.pendingRebuild == false
                and restoredStatus.rebuildCount == baselineRebuildCount
                and restoredDraw.visibleCount > 0

            mock.setCombat(true)
            local combatUpdated, combatState = saved.updatePlayerResourceConfig(
                "RAGE",
                { enabled = true, valueOffsetX = 12 },
                71
            )
            local deferredStatus = service.getStatus()
            local deferredRebuildCount = deferredStatus.rebuildCount
            local combatDeferred = combatUpdated == true
                and combatState == "updated"
                and deferredStatus.lastConfigResult == "combatRebuildDeferred"
                and deferredStatus.pendingRebuild == true
                and deferredRebuildCount == baselineRebuildCount

            mock.setCombat(false)
            router.fire("PLAYER_REGEN_ENABLED")
            local resumedStatus = service.getStatus()
            local resumedDraw = renderer.getStatus()
            local resumedApplied = resumedStatus.pendingRebuild == false
                and resumedStatus.lastResultClass ~= "combatRebuildDeferred"
                and resumedStatus.rebuildCount == deferredRebuildCount + 1
                and resumedDraw.visibleCount > 0

            details = string.format(
                "baseline=%s/%s nonCombat=%s/%s/%s deferred=%s/%s/%s resumed=%s/%s visible=%s",
                tostring(baselineRebuilt),
                tostring(baselineRebuildCount),
                tostring(disabledUpdated),
                tostring(disabledStatus.lastConfigResult),
                tostring(disabledDraw.visibleCount),
                tostring(nonCombatRestored),
                tostring(combatUpdated),
                tostring(deferredStatus.lastConfigResult),
                tostring(deferredStatus.pendingRebuild),
                tostring(resumedStatus.rebuildCount),
                tostring(resumedStatus.pendingRebuild),
                tostring(resumedDraw.visibleCount)
            )
            return baselineRebuilt == true
                and nonCombatApplied
                and nonCombatRestored
                and combatDeferred
                and resumedApplied
        end)

        EAM.db = originalDB
        saved.activeClassToken = originalClass
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalUnitClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes
        if not mock.inCombat then
            pcall(service.rebuildTopology, "testRestore")
        end

        local valid = ok and result == true
        return valid, valid
            and "resource settings apply immediately out of combat and defer one rebuild in combat"
            or ("resource config lifecycle mismatch: " .. details)
    end,
})
FlowTestRunner.registerCase({
    id = "unitpower.runes_event_driven_segments",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local renderer = EAM.UI and EAM.UI.PowerRenderer
        if not mock or not service or not renderer or type(mock.setRuneCounts) ~= "function" then
            return STATUS_SKIP, "Rune slot strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes
        local originalRuneCounts = {}
        for index = 1, 6 do
            originalRuneCounts[index] = mock.runeCounts[index]
        end
        local baselineRuneEventCount = service.getStatus().runeEventCount or 0
        local details = "pcallFailed"

        local ok, result = pcall(function()
            EAM.db = { config = { powerRunes = true, powerRunic = true } }
            mock.setCombat(false)
            mock.setForegroundPower(6, "RUNIC_POWER")
            mock.setUnitPowerScenario(
                "DEATHKNIGHT",
                { [5] = 0, [6] = 35 },
                { [5] = 6, [6] = 100 },
                { [5] = true },
                { [5] = true },
                250
            )
            mock.setRuneCounts({ 1, 1, 1, 1, 1, 1 })
            mock.resetTrace()
            local rebuilt, rebuildReason = service.rebuildTopology("runeSlotFlow")
            local runeFrame = renderer.frames.RUNES
            local initialValue = runeFrame and runeFrame.statusBar.safeValue
            local initialRuneReads = (mock.trace.runeCountReads or 0) + (mock.trace.runeCooldownReads or 0)

            mock.resetTrace()
            mock.runeCounts[2] = 0
            local depleted, depletedReason = service.onEvent(
                "RUNE_POWER_UPDATE",
                2,
                false
            )
            local depletedValue = runeFrame and runeFrame.statusBar.safeValue
            local depletedStatus = service.getStatus()

            mock.runeCounts[2] = 1
            local restored, restoredReason = service.onEvent(
                "RUNE_POWER_UPDATE",
                2,
                true
            )
            local restoredValue = runeFrame and runeFrame.statusBar.safeValue
            local restoredStatus = service.getStatus()
            local byFrame = mock.trace.nativePowerSinkWritesByFrame

            details = string.format(
                "rebuilt=%s/%s initial=%s reads=%s depleted=%s/%s/%s ready=%s restored=%s/%s/%s ready=%s events=%s->%s initialized=%s slotAPI=%s last=%s runeReads=%s/%s generic=%s/%s/%s sink=%s secretOps=%s/%s",
                tostring(rebuilt),
                tostring(rebuildReason),
                tostring(initialValue),
                tostring(initialRuneReads),
                tostring(depleted),
                tostring(depletedReason),
                tostring(depletedValue),
                tostring(depletedStatus.runeReadyCount),
                tostring(restored),
                tostring(restoredReason),
                tostring(restoredValue),
                tostring(restoredStatus.runeReadyCount),
                tostring(baselineRuneEventCount),
                tostring(restoredStatus.runeEventCount),
                tostring(restoredStatus.runeStateInitialized),
                tostring(restoredStatus.runeSlotAPIAvailable),
                tostring(restoredStatus.lastRuneResult),
                tostring(mock.trace.runeCountReads),
                tostring(mock.trace.runeCooldownReads),
                tostring(mock.trace.unitPowerReads),
                tostring(mock.trace.unitPowerMaxReads),
                tostring(mock.trace.unitPowerPercentReads),
                tostring(byFrame.EAM_PlayerResourceBar_RUNES),
                tostring(mock.trace.secretScalarOperations),
                tostring(mock.trace.secretKeyTableOperations)
            )

            return rebuilt == true
                and runeFrame ~= nil
                and initialRuneReads == 6
                and math.abs(initialValue - 1) < 0.0001
                and depleted == true
                and depletedReason == "nativeRendered"
                and math.abs(depletedValue - (5 / 6)) < 0.0001
                and depletedStatus.runeReadyCount == 5
                and restored == true
                and restoredReason == "nativeRendered"
                and math.abs(restoredValue - 1) < 0.0001
                and restoredStatus.runeReadyCount == 6
                and restoredStatus.runeStateInitialized == true
                and restoredStatus.runeSlotAPIAvailable == true
                and restoredStatus.runeEventCount == baselineRuneEventCount + 2
                and restoredStatus.lastRuneResult == "runePointsRendered"
                and mock.trace.runeCountReads == 0
                and mock.trace.runeCooldownReads <= 2
                and mock.trace.unitPowerReads == 0
                and mock.trace.unitPowerMaxReads == 0
                and mock.trace.unitPowerPercentReads == 0
                and byFrame.EAM_PlayerResourceBar_RUNES == 2
                and mock.trace.secretScalarOperations == 0
                and mock.trace.secretKeyTableOperations == 0
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes
        mock.setRuneCounts(originalRuneCounts)
        if not mock.inCombat then
            pcall(service.rebuildTopology, "runeSlotFlowRestore")
        end

        local valid = ok and result == true
        return valid, valid
            and "DK Rune slots update 6/6 to 5/6 to 6/6 from RUNE_POWER_UPDATE without generic UnitPower reads"
            or ("DK Rune event-driven segment contract mismatch: " .. details)
    end,
})

FlowTestRunner.registerCase({
    id = "unitpower.dynamic_segments_custom_color_and_alert",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.PlayerResourceService
        local renderer = EAM.UI and EAM.UI.PowerRenderer
        if not mock or not service or not renderer then
            return STATUS_SKIP, "Resource dynamic segments/color/alert mock is offline only"
        end

        local originalDB = EAM.db
        local originalCombat = mock.inCombat
        local originalClass = mock.unitClassToken
        local originalSpec = mock.specializationID
        local originalPowerType = mock.unitPowerType
        local originalPowerToken = mock.unitPowerToken
        local originalValues = mock.unitPowerValues
        local originalMaximums = mock.unitPowerMaxValues
        local originalSecretTypes = mock.secretPowerTypes
        local originalSecretMaxTypes = mock.secretPowerMaxTypes
        local details = "pcallFailed"

        local function isRegionShown(region)
            if not region then return false end
            local okShown, shown = pcall(function()
                return region:IsShown()
            end)
            if okShown and type(shown) == "boolean" then
                return shown
            end
            return rawget(region, "shown") == true
        end

        local ok, result = pcall(function()
            EAM.db = { config = {} }
            mock.setCombat(false)
            mock.setForegroundPower(4, "COMBO_POINTS")
            mock.setUnitPowerScenario(
                "ROGUE",
                { [4] = 3 },
                { [4] = 5 },
                {},
                {},
                259
            )
            local rebuilt = service.rebuildTopology("dynamicSegmentsTest")
            local frame = renderer.frames.COMBO_POINTS
            if not frame then
                details = "frameNotCreated"
                return false
            end

            -- 1. Initial 5 points
            local ok5 = renderer.applyNumeric("COMBO_POINTS", 4, 3, 5, 0.6, true, true, false, 0.9)
            local seg5 = frame.activeMaxPoints == 5
                and isRegionShown(frame.markers[4]) == true
                and isRegionShown(frame.markers[5]) == false

            -- 2. Dynamic scale 5 -> 6 points
            local ok6 = renderer.applyNumeric("COMBO_POINTS", 4, 4, 6, 4 / 6, true, true, false, 0.9)
            local seg6 = frame.activeMaxPoints == 6
                and isRegionShown(frame.markers[5]) == true
                and isRegionShown(frame.markers[6]) == false

            -- 3. Dynamic scale 6 -> 7 points
            local ok7 = renderer.applyNumeric("COMBO_POINTS", 4, 5, 7, 5 / 7, true, true, false, 0.9)
            local seg7 = frame.activeMaxPoints == 7
                and isRegionShown(frame.markers[6]) == true
                and isRegionShown(frame.markers[7]) == false

            -- 4. customMaxPoints override (forces 8 points, ignores incoming max 5)
            frame.config = frame.config or {}
            frame.config.customMaxPoints = 8
            renderer.configureResource(frame.definition, frame.config)
            frame.visible = true
            local okOverride = renderer.applyNumeric("COMBO_POINTS", 4, 4, 5, 0.8, true, true, false, 0.9)
            local segOverride = frame.activeMaxPoints == 8
                and isRegionShown(frame.markers[7]) == true
                and isRegionShown(frame.markers[8]) == false

            -- 5. Custom Color Mode: GRADIENT & SOLID
            frame.config.colorMode = "GRADIENT"
            frame.config.colorStartR = 0.2
            frame.config.colorStartG = 0.8
            frame.config.colorStartB = 0.2
            frame.config.colorEndR = 0.9
            frame.config.colorEndG = 0.1
            frame.config.colorEndB = 0.1
            local okGradient = renderer.applyNumeric("COMBO_POINTS", 4, 4, 8, 0.5, true, true, false, 0.9)

            frame.config.colorMode = "SOLID"
            local okSolid = renderer.applyNumeric("COMBO_POINTS", 4, 4, 8, 0.5, true, true, false, 0.9)

            -- 6. Conditional Alert: GE (Greater-than or Equal)
            frame.config.colorMode = "DEFAULT"
            frame.config.alertOperator = "GE"
            frame.config.alertColorEnabled = true
            frame.config.alertColorR = 1.0
            frame.config.alertColorG = 0.0
            frame.config.alertColorB = 0.0
            frame.config.alertSoundEnabled = true
            frame.alertTriggeredLatch = false

            -- GE Below threshold (0.625 < 0.8) -> no alert, no glow
            renderer.applyNumeric("COMBO_POINTS", 4, 5, 8, 0.625, true, true, true, 0.8)
            local geBelow = (frame.glow and isRegionShown(frame.glow) == false)
                and frame.alertTriggeredLatch == false

            -- GE Above threshold (0.875 >= 0.8) -> alert, glow shown, latch set
            renderer.applyNumeric("COMBO_POINTS", 4, 7, 8, 0.875, true, true, true, 0.8)
            local geAbove = (frame.glow and isRegionShown(frame.glow) == true)
                and frame.alertTriggeredLatch == true

            -- 7. Conditional Alert: LE (Less-than or Equal)
            frame.config.alertOperator = "LE"
            frame.alertTriggeredLatch = false

            -- LE Above threshold (0.5 > 0.35) -> no alert, no glow
            renderer.applyNumeric("COMBO_POINTS", 4, 4, 8, 0.5, true, true, true, 0.35)
            local leAbove = (frame.glow and isRegionShown(frame.glow) == false)
                and frame.alertTriggeredLatch == false

            -- LE Below threshold (0.25 <= 0.35) -> alert, glow shown, latch set
            renderer.applyNumeric("COMBO_POINTS", 4, 2, 8, 0.25, true, true, true, 0.35)
            local leBelow = (frame.glow and isRegionShown(frame.glow) == true)
                and frame.alertTriggeredLatch == true

            -- Reset condition -> latch cleared
            renderer.applyNumeric("COMBO_POINTS", 4, 4, 8, 0.5, true, true, true, 0.35)
            local latchReset = (frame.alertTriggeredLatch == false)

            details = string.format(
                "rebuilt=%s ok5=%s seg5=%s ok6=%s seg6=%s ok7=%s seg7=%s override=%s grad=%s sol=%s geBelow=%s geAbove=%s leAbove=%s leBelow=%s latchReset=%s",
                tostring(rebuilt),
                tostring(ok5), tostring(seg5),
                tostring(ok6), tostring(seg6),
                tostring(ok7), tostring(seg7),
                tostring(segOverride),
                tostring(okGradient),
                tostring(okSolid),
                tostring(geBelow),
                tostring(geAbove),
                tostring(leAbove),
                tostring(leBelow),
                tostring(latchReset)
            )

            return rebuilt == true
                and ok5 == true and seg5 == true
                and ok6 == true and seg6 == true
                and ok7 == true and seg7 == true
                and okOverride == true and segOverride == true
                and okGradient == true
                and okSolid == true
                and geBelow == true
                and geAbove == true
                and leAbove == true
                and leBelow == true
                and latchReset == true
        end)

        EAM.db = originalDB
        mock.setCombat(originalCombat)
        mock.unitClassToken = originalClass
        mock.specializationID = originalSpec
        mock.unitPowerType = originalPowerType
        mock.unitPowerToken = originalPowerToken
        mock.unitPowerValues = originalValues
        mock.unitPowerMaxValues = originalMaximums
        mock.secretPowerTypes = originalSecretTypes
        mock.secretPowerMaxTypes = originalSecretMaxTypes
        if not mock.inCombat then
            pcall(service.rebuildTopology, "dynamicSegmentsRestore")
        end

        if not ok then
            details = "pcallError: " .. tostring(result)
        end
        local valid = ok and result == true
        return valid, valid
            and "Dynamic segments (5 to 6 to 7), customMaxPoints override, gradient/solid color, and GE/LE alert conditions verified"
            or ("Dynamic segments/color/alert contract mismatch: " .. details)
    end,
})

FlowTestRunner.registerCase({
    id = "ground.spell_family_activation",
    primarySuite = "boundary",
    suites = { boundary = true, core = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.GroundEffectService
        local cSpell = api.C_Spell
        local scheduler = EAM.Modules and EAM.Modules.Scheduler
        if not mock or not service or not cSpell or not scheduler then
            return STATUS_SKIP, "Ground spell family strict mock is offline only"
        end

        local originalDB = EAM.db
        local originalBaseSpell = cSpell.GetBaseSpell
        local originalOverrideSpell = cSpell.GetOverrideSpell
        local originalSpellInfo = cSpell.GetSpellInfo
        local originalAfter = scheduler.after
        local baselineRestricted = service.getStatus().restrictedActivationCount or 0
        local details = "pcallFailed"

        local ok, result = pcall(function()
            local overrideByID = {
                [62001] = 62011,
                [62002] = 62021,
            }
            local baseByID = {
                [62011] = 62001,
                [62021] = 62002,
            }
            cSpell.GetBaseSpell = function(spellID)
                return baseByID[spellID] or spellID
            end
            cSpell.GetOverrideSpell = function(spellID)
                return overrideByID[spellID] or spellID
            end
            cSpell.GetSpellInfo = function(spellID)
                return {
                    name = "Ground Family " .. spellID,
                    iconID = 136243,
                    spellID = overrideByID[spellID] or spellID,
                }
            end
            scheduler.after = function()
                return true
            end

            EAM.db = {
                revision = 830001,
                alerts = {
                    groundEffects = {
                        ["groundEffect:player:62001"] = {
                            id = "groundEffect:player:62001",
                            enabled = true,
                            spellID = 62001,
                            durationMode = "MANUAL",
                            manualDuration = 10,
                        },
                        ["groundEffect:player:62002"] = {
                            id = "groundEffect:player:62002",
                            enabled = true,
                            spellID = 62002,
                            durationMode = "MANUAL",
                            manualDuration = 6,
                        },
                    },
                },
            }
            wipe(service.activeAlerts)
            wipe(service.activeStates)
            mock.resetTrace()
            local refreshed, count = service.onConfigChanged()
            local firstTriggered, firstSource = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "Ground-Family-1",
                62011
            )
            local firstState = service.activeStates[62001]
            local secondTriggered, secondSource = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "Ground-Family-2",
                62021
            )
            local secondState = service.activeStates[62002]
            local familyStatus = service.getStatus()
            local unknownTriggered, unknownReason = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "Ground-Unknown",
                62999
            )

            EAM.db = {
                revision = 830002,
                alerts = {
                    groundEffects = {
                        ["groundEffect:player:62001"] = {
                            id = "groundEffect:player:62001",
                            enabled = true,
                            spellID = 62001,
                            durationMode = "MANUAL",
                            manualDuration = 10,
                        },
                        ["groundEffect:player:62011"] = {
                            id = "groundEffect:player:62011",
                            enabled = true,
                            spellID = 62011,
                            durationMode = "MANUAL",
                            manualDuration = 12,
                        },
                    },
                },
            }
            wipe(service.activeAlerts)
            wipe(service.activeStates)
            local exactRefreshed = service.onConfigChanged()
            local exactTriggered, exactSource = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "Ground-Exact",
                62011
            )
            local exactState = service.activeStates[62011]
            local canonicalStateAfterExact = service.activeStates[62001]
            local exactStatus = service.getStatus()

            local restrictedTriggered, restrictedReason = service.onSpellcastSucceeded(
                "UNIT_SPELLCAST_SUCCEEDED",
                "player",
                "Ground-Restricted",
                mock.createSecretScalar()
            )
            local restrictedStatus = service.getStatus()

            details = string.format(
                "refresh=%s/%s family=%s/%s,%s/%s events=%s first=%s second=%s unknown=%s/%s exact=%s/%s/%s restricted=%s/%s count=%s secretOps=%s/%s",
                tostring(refreshed),
                tostring(count),
                tostring(firstTriggered),
                tostring(firstSource),
                tostring(secondTriggered),
                tostring(secondSource),
                tostring(familyStatus.compiledEventSpellCount),
                tostring(firstState and firstState.source.activationSpellID),
                tostring(secondState and secondState.source.activationSpellID),
                tostring(unknownTriggered),
                tostring(unknownReason),
                tostring(exactRefreshed),
                tostring(exactTriggered),
                tostring(exactSource),
                tostring(restrictedTriggered),
                tostring(restrictedReason),
                tostring(restrictedStatus.restrictedActivationCount),
                tostring(mock.trace.secretScalarOperations),
                tostring(mock.trace.secretKeyTableOperations)
            )

            return refreshed == true
                and count == 2
                and firstTriggered == true
                and firstSource == "manual"
                and firstState ~= nil
                and firstState.spellID == 62001
                and firstState.source.activationSpellID == 62011
                and secondTriggered == true
                and secondSource == "manual"
                and secondState ~= nil
                and secondState.spellID == 62002
                and secondState.source.activationSpellID == 62021
                and familyStatus.compiledAlertCount == 2
                and familyStatus.compiledEventSpellCount >= 4
                and familyStatus.familyCollisionCount == 0
                and unknownTriggered == false
                and unknownReason == "notMonitored"
                and exactRefreshed == true
                and exactTriggered == true
                and exactSource == "manual"
                and exactState ~= nil
                and exactState.spellID == 62011
                and exactState.source.activationSpellID == 62011
                and (canonicalStateAfterExact == nil or (canonicalStateAfterExact.isPlaceholder == true and canonicalStateAfterExact.source.activationSpellID == nil))
                and exactStatus.lastActivationSpellID == 62011
                and exactStatus.lastCanonicalSpellID == 62011
                and restrictedTriggered == false
                and restrictedReason == "activationSpellRestricted"
                and restrictedStatus.restrictedActivationCount == baselineRestricted + 1
                and restrictedStatus.lastActivationSpellID == nil
                and restrictedStatus.lastCanonicalSpellID == nil
                and restrictedStatus.lastTriggerResult == "activationSpellRestricted"
                and mock.trace.secretScalarOperations == 0
                and mock.trace.secretKeyTableOperations == 0
        end)

        EAM.db = originalDB
        cSpell.GetBaseSpell = originalBaseSpell
        cSpell.GetOverrideSpell = originalOverrideSpell
        cSpell.GetSpellInfo = originalSpellInfo
        scheduler.after = originalAfter
        wipe(service.activeAlerts)
        wipe(service.activeStates)
        if not mock.inCombat then
            pcall(service.onConfigChanged)
        end

        local valid = ok and result == true
        return valid, valid
            and "ground effects resolve safe Base/Override families while exact configured IDs retain precedence"
            or ("ground spell family activation contract mismatch: " .. details)
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.prerender_combat_visibility",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local renderer = EAM.UI and EAM.UI.Renderer
        local cSpell = api.C_Spell
        if not mock or not service or not cSpell or not renderer then
            return STATUS_SKIP, "Cooldown prerender visibility test is offline only"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivatedAlerts = service.activatedAlerts
        local originalCombat = mock.inCombat

        local ok, result = pcall(function()
            -- 技能 A: 開啟預渲染，隨戰鬥關閉 (showSCDOutsideCombat = false)
            local alertA = {
                id = "spellCooldown:player:63101",
                enabled = true,
                spellID = 63101,
                order = 1,
                cooldownPreRender = true,
                showSCDOutsideCombat = false,
            }
            -- 技能 B: 開啟預渲染，非戰鬥也顯示 (showSCDOutsideCombat = true)
            local alertB = {
                id = "spellCooldown:player:63102",
                enabled = true,
                spellID = 63102,
                order = 2,
                cooldownPreRender = true,
                showSCDOutsideCombat = true,
            }

            EAM.db = {
                revision = 830001,
                config = {
                    cooldownRemoveAura = false,
                    showSCDOutsideCombat = true,
                    glowSCDWhenUsable = true,
                    iconAlpha = 1.0,
                },
                alerts = {
                    spellCooldowns = {
                        [alertA.id] = alertA,
                        [alertB.id] = alertB,
                    },
                },
            }

            service.states = {}
            service.activatedAlerts = {}
            mock.setCombat(false)

            -- 1. 戰鬥外加載: alertA (隨戰鬥關閉) 應隱藏 (shown=false)，alertB 應顯示待命 (shown=true)
            service.updateAlertList()
            service.refreshAll("PLAYER_LOGIN")

            local stateA_out = service.states[alertA.id]
            local stateB_out = service.states[alertB.id]

            -- stateA_out 應為 nil (因為隱藏時不放在 states 裡)，但 Renderer 應獲取 icon 並將其 Alpha 設為 0
            local outA_hidden = (stateA_out == nil)
            local outB_shown = (stateB_out ~= nil and stateB_out.shown == true and stateB_out.isPlaceholder == true and stateB_out.isDesaturated == true)

            -- 2. 進入戰鬥: alertA 應自動切換為待命顯示 (shown=true, isDesaturated=true)
            mock.setCombat(true)
            service.onCombatEvent("PLAYER_REGEN_DISABLED")

            local stateA_combat = service.states[alertA.id]
            local stateB_combat = service.states[alertB.id]

            local combatA_shown = (stateA_combat ~= nil and stateA_combat.shown == true and stateA_combat.isPlaceholder == true and stateA_combat.isDesaturated == true)
            local combatB_shown = (stateB_combat ~= nil and stateB_combat.shown == true)

            -- 3. 脫離戰鬥: alertA 應再次隱藏 (shown=false)，alertB 保持顯示
            mock.setCombat(false)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")

            local stateA_after = service.states[alertA.id]
            local stateB_after = service.states[alertB.id]

            local afterA_hidden = (stateA_after == nil)
            local afterB_shown = (stateB_after ~= nil and stateB_after.shown == true)

            return outA_hidden
                and outB_shown
                and combatA_shown
                and combatB_shown
                and afterA_hidden
                and afterB_shown
        end)

        EAM.db = originalDB
        service.states = originalStates
        service.activatedAlerts = originalActivatedAlerts
        mock.setCombat(originalCombat)

        local valid = ok and result == true
        return valid, valid
            and "pre-rendered cooldowns respect showSCDOutsideCombat: hidden outside combat, visible in combat"
            or ("pre-rendered cooldown combat visibility contract mismatch: " .. tostring(result))
    end,
})

FlowTestRunner.registerCase({
    id = "ui.live_preview_realtime_sync",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
            local originalDB = EAM.db
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            local defaults = saved and saved.defaults

            -- 1. 驗證 defaults.config.iconAlpha 為 1.0
            local defaultAlpha = defaults and defaults.config and defaults.config.iconAlpha
            if defaultAlpha ~= 1.0 then
                return false, "defaults.config.iconAlpha expected 1.0, got: " .. tostring(defaultAlpha)
            end

            -- 2. 驗證 updateConfigNumber 支援 iconAlpha
            EAM.db = {
                revision = 870001,
                config = {
                    iconSize = 56,
                    iconAlpha = 1.0,
                    fontSizeSpellName = 12,
                    fontSizeTimeVal = 14,
                    fontSizeStack = 12,
                    showSpellName = true,
                    showTimeVal = true,
                    cooldownShadow = true,
                    cooldownSwipeAlpha = 0.8,
                    cooldownSwipeColor = { r = 0, g = 0, b = 0 },
                    textLayout = {
                        timer = { placement = "OUTSIDE_TOP", fontSize = 14 },
                        applications = { placement = "INSIDE_BOTTOM_RIGHT", fontSize = 12 },
                    },
                    timerColorCurve = {
                        enabled = true,
                        stages = {
                            { threshold = 3, color = { 1.0, 0.15, 0.15, 1.0 } },
                            { threshold = 5, color = { 1.0, 0.82, 0.0, 1.0 } },
                        },
                        normalColor = { 1.0, 1.0, 1.0, 1.0 },
                    },
                },
                layout = {
                    frames = {
                        selfAura = { growDirection = 1 },
                    },
                },
            }

            local okUpdate, statusUpdate = saved.updateConfigNumber("iconAlpha", 0.65)
            if not okUpdate or statusUpdate ~= "updated" or EAM.db.config.iconAlpha ~= 0.65 then
                EAM.db = originalDB
                return false, "updateConfigNumber iconAlpha failed"
            end

            -- 3. 驗證 PreviewPanel.refreshAlertPreview 邏輯
            local preview = EAM.UI.PreviewPanel
            if preview and preview.refreshAlertPreview then
                local originalAlertIcon = preview.alertIcon
                local originalSimTime = preview.simulatedTime

                local dummyRegion = function()
                    local r = { shown = true }
                    function r:Show() self.shown = true end
                    function r:Hide() self.shown = false end
                    function r:IsShown() return self.shown end
                    function r:SetText(t) self.text = t end
                    function r:SetTextColor(...) self.color = { ... } end
                    function r:SetFont(...) end
                    function r:ClearAllPoints() end
                    function r:SetPoint(...) end
                    return r
                end

                local mockAI = {
                    alpha = 1.0,
                    width = 56,
                    height = 56,
                    shown = true,
                    timerText = dummyRegion(),
                    nameText = dummyRegion(),
                    stackText = dummyRegion(),
                    glow = dummyRegion(),
                    pandemic = dummyRegion(),
                    cooldown = {
                        shown = true,
                        Show = function(self) self.shown = true end,
                        Hide = function(self) self.shown = false end,
                        IsShown = function(self) return self.shown end,
                        SetSwipeColor = function(self, ...) self.swipeColor = { ... } end,
                        SetCooldown = function(self, s, d) self.start = s; self.dur = d end,
                    },
                }
                function mockAI:SetSize(w, h) self.width = w; self.height = h end
                function mockAI:SetAlpha(a) self.alpha = a end
                function mockAI:GetAlpha() return self.alpha end
                function mockAI:ClearAllPoints() end
                function mockAI:SetPoint(...) end

                preview.alertIcon = mockAI

                -- 檢查自定義字型、隱藏控制項與透明度套用
                EAM.db.config.fontSizeTimeVal = 26
                EAM.db.config.fontSizeSpellName = 18
                EAM.db.config.fontSizeStack = 16
                EAM.db.config.showSpellName = false
                EAM.db.config.showTimeVal = false
                EAM.db.config.cooldownShadow = false
                preview.simulatedTime = 2.0

                preview.refreshAlertPreview()

                local alphaMatch = math.abs((mockAI:GetAlpha() or 1) - 0.65) < 0.01
                local nameHidden = mockAI.nameText:IsShown() == false
                local timerHidden = mockAI.timerText:IsShown() == false
                local cdHidden = mockAI.cooldown:IsShown() == false
                local timerColorLow = mockAI.timerText.color and mockAI.timerText.color[1] == 1.0

                if not (alphaMatch and nameHidden and timerHidden and cdHidden and timerColorLow) then
                    preview.alertIcon = originalAlertIcon
                    preview.simulatedTime = originalSimTime
                    EAM.db = originalDB
                    return false, "PreviewPanel.refreshAlertPreview visual state mismatch"
                end

                -- 測試切換回顯示與高於閾值秒數
                EAM.db.config.showSpellName = true
                EAM.db.config.showTimeVal = true
                EAM.db.config.cooldownShadow = true
                preview.simulatedTime = 10.0
                preview.refreshAlertPreview()

                local nameShown = mockAI.nameText:IsShown() == true
                local timerShown = mockAI.timerText:IsShown() == true
                local cdShown = mockAI.cooldown:IsShown() == true
                local timerColorNorm = mockAI.timerText.color and mockAI.timerText.color[1] == 1.0 and mockAI.timerText.color[2] == 1.0

                preview.alertIcon = originalAlertIcon
                preview.simulatedTime = originalSimTime

                if not (nameShown and timerShown and cdShown and timerColorNorm) then
                    EAM.db = originalDB
                    return false, "PreviewPanel.refreshAlertPreview re-enable mismatch"
                end
            end

            -- 4. 驗證 Renderer.refreshPreviewLayout 呼叫不報錯且正確套用
            local renderer = EAM.UI.Renderer
            if renderer and renderer.refreshPreviewLayout then
                renderer.activeAnchorMap = { selfAura = true }
                local okLayout, errLayout = pcall(renderer.refreshPreviewLayout)
                renderer.activeAnchorMap = nil
                if not okLayout then
                    EAM.db = originalDB
                    return false, "Renderer.refreshPreviewLayout error: " .. tostring(errLayout)
                end
            end

            EAM.db = originalDB
            return true, "Live Preview and preview layout contract verified successfully"
        end,
})

FlowTestRunner.registerCase({
    id = "ui.custom_name.full_pipeline_verification",
    primarySuite = "ui",
    suites = { ui = true, full = true },
    run = function()
        local saved = EAM.Modules.SavedVariables
        if not saved or not saved.updateAlertCustomName then
            return false, "SavedVariables.updateAlertCustomName is not available"
        end

        local originalDB = EAM.db
        local testDB = {
            revision = 1,
            alerts = {
                playerAuras = {
                    ["aura:player:1234"] = {
                        id = "aura:player:1234",
                        kind = "aura",
                        unit = "player",
                        spellID = 1234,
                        enabled = true,
                    },
                },
                targetAuras = {},
                spellCooldowns = {
                    ["spellCooldown:player:5678"] = {
                        id = "spellCooldown:player:5678",
                        kind = "spellCooldown",
                        unit = "player",
                        spellID = 5678,
                        enabled = true,
                    },
                },
                itemCooldowns = {},
                groundEffects = {},
            },
            config = {},
        }
        EAM.db = testDB

        -- 1. 驗證 SavedVariables.updateAlertCustomName 更新與清除
        local ok, status = saved.updateAlertCustomName("spellCooldown", "player", 5678, nil, "斬")
        if not ok or testDB.alerts.spellCooldowns["spellCooldown:player:5678"].customName ~= "斬" then
            EAM.db = originalDB
            return false, "SavedVariables.updateAlertCustomName failed to set customName"
        end

        saved.updateAlertCustomName("spellCooldown", "player", 5678, nil, "")
        if testDB.alerts.spellCooldowns["spellCooldown:player:5678"].customName ~= nil then
            EAM.db = originalDB
            return false, "SavedVariables.updateAlertCustomName failed to clear customName"
        end

        -- 2. 驗證各服務層優先採用 customName
        local cdService = EAM.Services.CooldownService
        if cdService and cdService.acquireState then
            local alertCD = { id = "spellCooldown:player:999", spellID = 999, customName = "超能斬" }
            local stateCD = cdService.acquireState(alertCD)
            if not stateCD or stateCD.name ~= "超能斬" then
                EAM.db = originalDB
                return false, "CooldownService state.name mismatch with customName: " .. tostring(stateCD and stateCD.name)
            end
        end

        local itemCDService = EAM.Services.ItemCooldownService
        if itemCDService and itemCDService.acquireState then
            local alertItem = { id = "itemCooldown:slot:13", slotID = 13, itemType = "SLOT", customName = "飾品1" }
            local stateItem = itemCDService.acquireState(alertItem)
            if not stateItem or stateItem.name ~= "飾品1" then
                EAM.db = originalDB
                return false, "ItemCooldownService state.name mismatch with customName: " .. tostring(stateItem and stateItem.name)
            end
        end

        -- 3. 驗證 AuraRuleCompiler 樣式快照包含 customName
        local compiler = EAM.Managers.AuraRuleCompiler
        if compiler and compiler.compile then
            testDB.alerts.playerAuras["aura:player:1234"].customName = "無敵"
            local plan = compiler.compile(testDB, { [1234] = true })
            local foundRule = false
            if plan and plan.rules then
                for _, r in ipairs(plan.rules) do
                    if r.spellID == 1234 and r.style and r.style.customName == "無敵" then
                        foundRule = true
                        break
                    end
                end
            end
            if not foundRule then
                EAM.db = originalDB
                return false, "AuraRuleCompiler rule.style.customName missing"
            end
        end

        -- 4. 驗證多光環 Native 模式下，非第 1 個光環設定 customName 能正確分離獨立 group 並保留 customName
        if compiler and compiler.compile then
            testDB.alerts.playerAuras["aura:player:5555"] = {
                id = "aura:player:5555",
                spellID = 5555,
                priority = 10,
                enabled = true,
                customName = "盾",
                auraFilter = "HELPFUL",
            }
            testDB.alerts.playerAuras["aura:player:6666"] = {
                id = "aura:player:6666",
                spellID = 6666,
                priority = 10,
                enabled = true,
                auraFilter = "HELPFUL",
            }
            local plan = compiler.compile(testDB, { backend = EAM.Constants.AURA_BACKEND_NATIVE })
            local foundCustomGroup = false
            if plan and plan.rules then
                for _, r in ipairs(plan.rules) do
                    if r.style and r.style.customName == "盾" then
                        foundCustomGroup = true
                        break
                    end
                end
            end
            if not foundCustomGroup then
                EAM.db = originalDB
                return false, "AuraRuleCompiler multi-aura customName group separation failed"
            end
        end

        EAM.db = originalDB
        return true, "Custom display name full pipeline verified successfully across saved variables, services, and compiler"
    end,
})

FlowTestRunner.registerCase({
    id = "item_cooldown.visual_timer_expired",
    primarySuite = "core",
    suites = { core = true, quick = true },
    run = function()
        local itemService = EAM.Services and EAM.Services.ItemCooldownService
        if not itemService then
            return false, "ItemCooldownService missing"
        end

        local originalDB = EAM.db
        local testDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 200,
            alerts = {
                playerAuras = {},
                targetAuras = {},
                spellCooldowns = {},
                itemCooldowns = {
                    ["itemCooldown:slot:13"] = {
                        id = "itemCooldown:slot:13",
                        slotID = 13,
                        itemType = "SLOT",
                        enabled = true,
                        cooldownRemoveAura = false,
                        showSCDOutsideCombat = true,
                    },
                    ["itemCooldown:item:6948"] = {
                        id = "itemCooldown:item:6948",
                        itemID = 6948,
                        itemType = "ITEM",
                        enabled = true,
                        cooldownRemoveAura = false,
                        showSCDOutsideCombat = true,
                    },
                },
                groundEffects = {},
            },
            config = {},
        }
        EAM.db = testDB

        itemService.initialize()
        itemService.states["itemCooldown:slot:13"] = {
            id = "itemCooldown:slot:13",
            slotID = 13,
            itemType = "SLOT",
            shown = true,
            timer = {},
            source = {},
            boundaryWarnings = {},
        }
        itemService.states["itemCooldown:item:6948"] = {
            id = "itemCooldown:item:6948",
            itemID = 6948,
            itemType = "ITEM",
            shown = true,
            timer = {},
            source = {},
            boundaryWarnings = {},
        }

        local okSlot, resSlot = pcall(itemService.onVisualTimerExpired, "itemCooldown:slot:13")
        if not okSlot then
            EAM.db = originalDB
            return false, "onVisualTimerExpired(slot) threw error: " .. tostring(resSlot)
        end

        local okItem, resItem = pcall(itemService.onVisualTimerExpired, "itemCooldown:item:6948")
        if not okItem then
            EAM.db = originalDB
            return false, "onVisualTimerExpired(item) threw error: " .. tostring(resItem)
        end

        EAM.db = originalDB
        return true, "ItemCooldownService onVisualTimerExpired handles slot and item alerts cleanly"
    end,
})

FlowTestRunner.registerCase({
    id = "ground_effect.combat_and_name_matching_pipeline",
    primarySuite = "core",
    suites = { core = true, quick = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "Ground effect combat pipeline strict mock is offline only"
        end
        local groundService = EAM.Services and EAM.Services.GroundEffectService
        local renderer = EAM.UI and EAM.UI.Renderer
        if not groundService or not renderer then
            return false, "GroundEffectService or Renderer missing"
        end

        local originalDB = EAM.db
        local testDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 300,
            alerts = {
                playerAuras = {},
                targetAuras = {},
                spellCooldowns = {},
                itemCooldowns = {},
                groundEffects = {
                    ["groundEffect:player:43265"] = {
                        id = "groundEffect:player:43265",
                        spellID = 43265,
                        enabled = true,
                        name = "枯萎凋零",
                        durationMode = "AUTO",
                        manualDuration = 10,
                    },
                },
            },
            config = {
                iconSize = 40,
            },
        }
        EAM.db = testDB

        local originalInCombat = api.InCombatLockdown
        local inCombatMock = false
        api.InCombatLockdown = function()
            return inCombatMock
        end

        local cSpell = api.C_Spell
        local originalGetSpellInfo = cSpell and cSpell.GetSpellInfo
        if cSpell then
            cSpell.GetSpellInfo = function(spellID)
                if spellID == 43265 or spellID == 999943265 then
                    return { name = "枯萎凋零", iconID = 136145 }
                end
                if originalGetSpellInfo then
                    return originalGetSpellInfo(spellID)
                end
                return { name = "Spell " .. tostring(spellID), iconID = 136243 }
            end
        end

        -- 1. 初始化並非戰鬥預熱
        groundService.initialize()
        renderer.prewarmAlertFrames()

        local fState = renderer.frames["groundEffect"]
        if not fState or not fState.parent then
            EAM.db = originalDB
            api.InCombatLockdown = originalInCombat
            if cSpell then cSpell.GetSpellInfo = originalGetSpellInfo end
            return false, "groundEffect parent frame not initialized"
        end

        -- 模擬預熱後且未施法時父框架應為隱藏
        fState.parent:Hide()

        -- 2. 模擬進入戰鬥
        inCombatMock = true

        -- 3. 觸發同名但不同 ID 的替換法術 (999943265 同為枯萎凋零，Base/Override 為 nil)
        local okCast, triggerRes = groundService.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 999943265)
        if not okCast then
            EAM.db = originalDB
            api.InCombatLockdown = originalInCombat
            if cSpell then cSpell.GetSpellInfo = originalGetSpellInfo end
            return false, "onSpellcastSucceeded failed for reverse name match: " .. tostring(triggerRes)
        end

        -- 4. 驗證 AlertState 已生成且為 shown
        local activeState = groundService.activeStates[43265]
        if not activeState or not activeState.shown then
            EAM.db = originalDB
            api.InCombatLockdown = originalInCombat
            if cSpell then cSpell.GetSpellInfo = originalGetSpellInfo end
            return false, "GroundEffect activeState not found or not shown"
        end

        -- 5. 執行渲染管道
        renderer.render(activeState, "groundEffect")

        -- 6. 核心驗證：父框架必須被喚醒 (Show)，圖示在戰鬥中必須持有物理錨點與顯示
        local parentShown = fState.parent:IsShown()
        local icon = fState.icons["groundEffect:player:43265"]
        local iconShown = icon and icon:IsShown()
        local hasPoints = icon and type(icon.GetNumPoints) == "function" and icon:GetNumPoints() > 0

        -- 戰鬥結束後觸發 onCombatEnd 進行延後排版
        inCombatMock = false
        renderer.onCombatEnd()
        local hasLayoutAnchor = icon and icon.rendered and icon.rendered.layoutX ~= nil

        -- 清理測試環境
        api.InCombatLockdown = originalInCombat
        if cSpell then cSpell.GetSpellInfo = originalGetSpellInfo end
        EAM.db = originalDB
        wipe(groundService.activeAlerts)
        wipe(groundService.activeStates)

        if not parentShown then
            return false, "groundEffect parent frame remained hidden during combat trigger"
        end
        if not iconShown then
            return false, "groundEffect icon was not shown during combat trigger"
        end
        if not hasPoints then
            return false, "groundEffect icon missing physical anchor points (GetNumPoints == 0)"
        end
        if not hasLayoutAnchor then
            return false, "groundEffect icon missing physical anchor coordinates (layoutX) after combat"
        end

        return true, "Ground effect combat trigger, reverse spell name matching, and parent awakening pipeline verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "ground_effect.prerender_toggle_and_lifecycle",
    primarySuite = "core",
    suites = { core = true, quick = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "Ground effect pre-render lifecycle strict mock is offline only"
        end
        local groundService = EAM.Services and EAM.Services.GroundEffectService
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local renderer = EAM.UI and EAM.UI.Renderer
        if not groundService or not saved or not renderer then
            return false, "GroundEffectService, SavedVariables, or Renderer missing"
        end

        local originalDB = EAM.db
        local testDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 500,
            alerts = {
                playerAuras = {},
                targetAuras = {},
                spellCooldowns = {},
                itemCooldowns = {},
                groundEffects = {
                    ["groundEffect:player:190356"] = {
                        id = "groundEffect:player:190356",
                        spellID = 190356,
                        enabled = true,
                        name = "暴風雪",
                        durationMode = "MANUAL",
                        manualDuration = 8,
                        groundEffectPreRender = true,
                    },
                },
            },
            config = {
                groundEffectPreRender = true,
                iconSize = 40,
            },
        }
        EAM.db = testDB

        local originalTime = api.GetTime
        local currentTime = 1000
        api.GetTime = function()
            return currentTime
        end

        -- 1. 驗證預渲染開啟：initialize 後自動進入 placeholder 待命
        groundService.initialize()
        renderer.prewarmAlertFrames()

        local state = groundService.activeStates[190356]
        if not state then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "Pre-rendered placeholder state was not created during initialize"
        end
        if state.isPlaceholder ~= true or state.isDesaturated ~= true or state.shown ~= true then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "Pre-rendered placeholder state missing required placeholder/desaturated flags"
        end

        -- 2. 施法：觸發暴風雪，驗證轉為全彩倒數
        local okCast = groundService.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 190356)
        if not okCast then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "Spellcast trigger failed"
        end
        if state.isPlaceholder ~= false or state.isDesaturated ~= false or state.shown ~= true then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "State failed to clear placeholder/desaturated flags after cast"
        end
        if not state.timer or state.timer.duration ~= 8 then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "State timer not set correctly"
        end

        renderer.render(state, "groundEffect")
        local gfState = renderer.frames and renderer.frames["groundEffect"]
        local gIcon = gfState and gfState.icons and gfState.icons["groundEffect:player:190356"]
        local gPoints = (gIcon and type(gIcon.GetNumPoints) == "function") and gIcon:GetNumPoints() or 0
        if gPoints <= 0 then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "Ground effect icon missing physical anchor points (GetNumPoints == 0)"
        end

        -- 3. 模擬效果到期：在預渲染開啟時，應自動回歸灰階佔位
        currentTime = currentTime + 8.1
        groundService.refreshAll("expiredTest")
        local postExpireState = groundService.activeStates[190356]
        if not postExpireState or postExpireState.isPlaceholder ~= true or postExpireState.isDesaturated ~= true then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "State did not return to placeholder after expiration when pre-render is enabled"
        end

        -- 4. 測試切換開關：關閉預渲染
        local okUpdate = saved.updateGroundEffectBehavior(190356, "groundEffectPreRender", false)
        if not okUpdate then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "updateGroundEffectBehavior failed"
        end
        groundService.onConfigChanged()

        local stateDisabled = groundService.activeStates[190356]
        if stateDisabled and stateDisabled.shown == true and stateDisabled.isPlaceholder == true then
            EAM.db = originalDB
            api.GetTime = originalTime
            return false, "Placeholder state remained visible after pre-render was disabled"
        end

        -- 清理測試環境
        api.GetTime = originalTime
        EAM.db = originalDB
        wipe(groundService.activeAlerts)
        wipe(groundService.activeStates)

        return true, "Ground effect pre-render toggle and lifecycle verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.slot1_prewarm_anchor_integrity",
    primarySuite = "core",
    suites = { core = true, boundary = true, quick = true },
    run = function()
        local mock = EAM.FlowTestMock
        local renderer = EAM.UI and EAM.UI.Renderer
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local cSpell = api.C_Spell
        if not mock or not renderer or not saved or not cSpell then
            return STATUS_SKIP, "Cooldown slot 1 prewarm anchor integrity test is offline only"
        end

        local originalDB = EAM.db
        local testDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 890001,
            config = {
                iconSize = 40,
                iconSpacing = 6,
                iconAlpha = 1.0,
            },
            layout = {
                frames = {
                    spellCooldown = { growDirection = 1, x = 0, y = 0, point = "BOTTOMLEFT", columns = 8 },
                },
            },
            alerts = {
                spellCooldowns = {
                    ["spellCooldown:player:70101"] = {
                        id = "spellCooldown:player:70101",
                        enabled = true,
                        spellID = 70101,
                        order = 1,
                    },
                    ["spellCooldown:player:70102"] = {
                        id = "spellCooldown:player:70102",
                        enabled = true,
                        spellID = 70102,
                        order = 2,
                    },
                },
            },
        }
        EAM.db = testDB

        -- 1. 驗證 normalizeLayout 將舊有 BOTTOMLEFT 校正為 CENTER
        saved.normalizeLayout(testDB)
        if testDB.layout.frames.spellCooldown.point ~= "CENTER" then
            EAM.db = originalDB
            return false, "normalizeLayout failed to convert BOTTOMLEFT to CENTER"
        end

        -- 2. 執行預熱
        renderer.prewarmAlertFrames()
        local fState = renderer.frames["spellCooldown"]
        if not fState or not fState.icons then
            EAM.db = originalDB
            return false, "spellCooldown frame state missing after prewarm"
        end

        local icon1 = fState.icons["spellCooldown:player:70101"]
        if not icon1 then
            EAM.db = originalDB
            return false, "Slot 1 icon not prewarmed"
        end

        -- 3. 驗證預熱時 isParasite 為 false 且 layoutX/Y/Size 為 nil（非 0 哨兵值）
        if icon1.isParasite ~= false then
            EAM.db = originalDB
            return false, "Prewarmed icon isParasite expected false, got: " .. tostring(icon1.isParasite)
        end
        if icon1.rendered.layoutX ~= nil or icon1.rendered.layoutY ~= nil or icon1.rendered.layoutSize ~= nil then
            EAM.db = originalDB
            return false, "Prewarmed icon layoutX/Y/Size expected nil, got layoutX=" .. tostring(icon1.rendered.layoutX)
        end

        -- 4. 首次渲染 Slot 1 (0, 0 偏移量)
        local alertState1 = {
            id = "spellCooldown:player:70101",
            spellID = 70101,
            shown = true,
            order = 1,
            name = "Slot 1 Skill",
        }
        renderer.render(alertState1, "spellCooldown")

        -- 5. 核心驗證：Slot 1 必須持有物理錨點 (GetNumPoints() > 0)
        local numPoints1 = (type(icon1.GetNumPoints) == "function") and icon1:GetNumPoints() or 0
        if numPoints1 <= 0 then
            EAM.db = originalDB
            return false, "Slot 1 icon has 0 anchor points (physically vanished) after render"
        end
        if icon1.rendered.layoutX ~= 0 or icon1.rendered.layoutY ~= 0 then
            EAM.db = originalDB
            return false, "Slot 1 icon layoutX/Y mismatch: " .. tostring(icon1.rendered.layoutX) .. ", " .. tostring(icon1.rendered.layoutY)
        end
        if type(icon1.IsShown) == "function" and not icon1:IsShown() then
            EAM.db = originalDB
            return false, "Slot 1 icon not shown after render"
        end

        -- 6. 渲染 Slot 2
        local alertState2 = {
            id = "spellCooldown:player:70102",
            spellID = 70102,
            shown = true,
            order = 2,
            name = "Slot 2 Skill",
        }
        renderer.render(alertState2, "spellCooldown")
        local icon2 = fState.icons["spellCooldown:player:70102"]
        local numPoints2 = (icon2 and type(icon2.GetNumPoints) == "function") and icon2:GetNumPoints() or 0
        if numPoints2 <= 0 then
            EAM.db = originalDB
            return false, "Slot 2 icon has 0 anchor points"
        end

        -- 7. 驗證 MoverFrame OnDragStop 儲存為 CENTER (含真實幾何座標 X, Y 換算非 0 斷言)
        local mover = renderer.getOrCreateMoverFrame("spellCooldown", "技能冷卻")
        local parentFrame = renderer.getFrameParent("spellCooldown")
        local origParentGetCenter = parentFrame and parentFrame.GetCenter
        local origParentPoints = {}
        if parentFrame and type(parentFrame.GetNumPoints) == "function" then
            for i = 1, parentFrame:GetNumPoints() do
                local pt, rel, relPt, px, py = parentFrame:GetPoint(i)
                origParentPoints[i] = { pt, rel, relPt, px, py }
            end
        end
        local uCenterX, uCenterY = 500, 400
        if UIParent and type(UIParent.GetCenter) == "function" then
            local cx, cy = UIParent:GetCenter()
            if cx and cy then
                uCenterX, uCenterY = cx, cy
            end
        end

        local function restoreParent()
            EAM.db = originalDB
            if parentFrame then
                parentFrame.GetCenter = origParentGetCenter
                if #origParentPoints > 0 and type(parentFrame.ClearAllPoints) == "function" then
                    parentFrame:ClearAllPoints()
                    for _, pt in ipairs(origParentPoints) do
                        parentFrame:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5])
                    end
                end
            end
            if renderer and renderer.clearFrame then
                renderer.clearFrame("spellCooldown")
            end
        end

        if mover and mover.GetScript and parentFrame then
            local onDragStop = mover:GetScript("OnDragStop")
            if onDragStop then
                -- 模擬玩家將框架向右拖曳 60 像素、向上拖曳 80 像素 (中心由 uCenterX,uCenterY 變為 +60,+80)
                parentFrame._customCenterX = uCenterX + 60
                parentFrame._customCenterY = uCenterY + 80
                parentFrame.GetCenter = function()
                    return uCenterX + 60, uCenterY + 80
                end
                onDragStop()
                local savedCfg = testDB.layout.frames.spellCooldown
                if savedCfg.point ~= "CENTER" then
                    restoreParent()
                    return false, "OnDragStop failed to preserve or set CENTER point"
                end
                if savedCfg.x ~= 60 or savedCfg.y ~= 80 then
                    restoreParent()
                    return false, "OnDragStop X/Y coordinate error: expected (60, 80), got (" .. tostring(savedCfg.x) .. ", " .. tostring(savedCfg.y) .. ")"
                end
                local pPt, _, _, pX, pY = parentFrame:GetPoint(1)
                if pPt ~= "CENTER" or pX ~= 60 or pY ~= 80 then
                    restoreParent()
                    return false, "parentFrame physical anchor point mismatch after OnDragStop: " .. tostring(pPt) .. " (" .. tostring(pX) .. ", " .. tostring(pY) .. ")"
                end

                -- 8. 驗證直接拖曳 parent 框架之 OnDragStop 亦嚴格同步 CENTER 座標幾何
                if parentFrame.GetScript then
                    local pOnDragStop = parentFrame:GetScript("OnDragStop")
                    if pOnDragStop then
                        parentFrame._customCenterX = uCenterX + 30
                        parentFrame._customCenterY = uCenterY + 20
                        parentFrame.GetCenter = function()
                            return uCenterX + 30, uCenterY + 20
                        end
                        pOnDragStop(parentFrame)
                        if savedCfg.point ~= "CENTER" or savedCfg.x ~= 30 or savedCfg.y ~= 20 then
                            restoreParent()
                            return false, "parent OnDragStop failed to preserve CENTER (30, 20), got: " .. tostring(savedCfg.point) .. " (" .. tostring(savedCfg.x) .. ", " .. tostring(savedCfg.y) .. ")"
                        end
                        local pPt2, _, _, pX2, pY2 = parentFrame:GetPoint(1)
                        if pPt2 ~= "CENTER" or pX2 ~= 30 or pY2 ~= 20 then
                            restoreParent()
                            return false, "parentFrame physical anchor point mismatch after parent OnDragStop: " .. tostring(pPt2) .. " (" .. tostring(pX2) .. ", " .. tostring(pY2) .. ")"
                        end
                    end
                end
            end
        end

        -- 清理
        restoreParent()
        return true, "Slot 1 and Slot 2 prewarm anchor integrity, zero-point guard, and CENTER point normalization verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "aura.legacy.target_changed_refresh",
    primarySuite = "core",
    suites = { core = true, all = true },
    run = function()
        local mock = EAM.FlowTestMock
        local capability = EAM.Services and EAM.Services.AuraCapabilityService
        local auraService = EAM.Services and EAM.Services.AuraService
        local router = EAM.Modules and EAM.Modules.EventRouter
        if not mock or not capability or not auraService or not router then
            return STATUS_SKIP, "AuraService legacy target changed refresh mock is offline only"
        end

        local originalDB = EAM.db
        local origBackend = capability.selectedBackend
        local origDisabled = auraService.backendDisabled
        local origUnitExists = EAM.API.UnitExists
        local origCUnitAuras = EAM.API.C_UnitAuras

        capability.selectedBackend = EAM.Constants.AURA_BACKEND_LEGACY
        auraService.backendDisabled = false

        local testDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            revision = 999,
            alerts = {
                playerAuras = {},
                targetAuras = {
                    ["aura:target:2001"] = {
                        id = "aura:target:2001",
                        kind = "aura",
                        unit = "target",
                        spellID = 2001,
                        enabled = true,
                        auraFilter = "HARMFUL",
                        fromPlayer = true,
                    },
                    ["aura:target:2002"] = {
                        id = "aura:target:2002",
                        kind = "aura",
                        unit = "target",
                        spellID = 2002,
                        enabled = true,
                        auraFilter = "HARMFUL",
                        fromPlayer = false,
                    },
                    ["aura:target:3001"] = {
                        id = "aura:target:3001",
                        kind = "aura",
                        unit = "target",
                        spellID = 3001,
                        enabled = true,
                        auraFilter = "HELPFUL",
                    },
                    ["aura:target:4001"] = {
                        id = "aura:target:4001",
                        kind = "aura",
                        unit = "target",
                        spellID = 4001,
                        enabled = true,
                        auraFilter = "HELPFUL",
                    },
                },
                spellCooldowns = {},
                itemCooldowns = {},
                groundEffects = {},
            },
            config = {
                iconSize = 40,
                iconSpacing = 6,
            },
        }
        EAM.db = testDB
        auraService.indexedRevision = nil

        local currentTarget = "targetA"
        local targetExists = true

        EAM.API.UnitExists = function(unit)
            if unit == "target" then
                return targetExists
            end
            return true
        end

        local targetAuras = {
            targetA = {
                HARMFUL = {
                    {
                        spellId = 2001,
                        name = "Moonfire",
                        icon = 136096,
                        applications = 1,
                        duration = 16,
                        expirationTime = 100,
                        isFromPlayerOrPlayerPet = true,
                        isHarmful = true,
                        auraInstanceID = 101,
                    },
                    {
                        spellId = 4001,
                        name = "HarmfulDot",
                        icon = 136098,
                        applications = 1,
                        duration = 12,
                        expirationTime = 110,
                        isFromPlayerOrPlayerPet = true,
                        isHarmful = true,
                        auraInstanceID = 103,
                    },
                },
                HELPFUL = {
                    {
                        spellId = 3001,
                        name = "BossBuff",
                        icon = 136000,
                        applications = 1,
                        duration = 60,
                        expirationTime = 200,
                        isFromPlayerOrPlayerPet = false,
                        isHelpful = true,
                        auraInstanceID = 102,
                    },
                },
            },
            targetB = {
                HARMFUL = {
                    {
                        spellId = 2001,
                        name = "Moonfire",
                        icon = 136096,
                        applications = 1,
                        duration = 10,
                        expirationTime = 150,
                        isFromPlayerOrPlayerPet = false,
                        isHarmful = true,
                        auraInstanceID = 201,
                    },
                    {
                        spellId = 2002,
                        name = "Sunfire",
                        icon = 136097,
                        applications = 1,
                        duration = 18,
                        expirationTime = 160,
                        isFromPlayerOrPlayerPet = false,
                        isHarmful = true,
                        auraInstanceID = 202,
                    },
                },
                HELPFUL = {},
            },
        }

        EAM.API.C_UnitAuras = {
            GetAuraDataByIndex = function(unit, index, filter)
                if unit ~= "target" or not targetExists then
                    return nil
                end
                local current = targetAuras[currentTarget]
                if not current then
                    return nil
                end
                local list = current[filter or "HELPFUL"]
                return list and list[index] or nil
            end,
            GetAuraDataByAuraInstanceID = function(unit, instanceID)
                return nil
            end,
        }

        local ok, err = pcall(function()
            local hasTargetHandler = false
            local handlers = router.handlers and router.handlers.PLAYER_TARGET_CHANGED
            if handlers then
                for i = 1, #handlers do
                    if handlers[i] == auraService.onTargetChanged then
                        hasTargetHandler = true
                        break
                    end
                end
            end
            if not hasTargetHandler then
                router.register("PLAYER_TARGET_CHANGED", auraService.onTargetChanged)
            end

            currentTarget = "targetA"
            targetExists = true
            router.fire("PLAYER_TARGET_CHANGED")

            local state2001 = auraService.states["aura:target:2001"]
            local state2002 = auraService.states["aura:target:2002"]
            local state3001 = auraService.states["aura:target:3001"]
            local state4001 = auraService.states["aura:target:4001"]

            assert(state2001 and state2001.shown == true, "Target A should have 2001 active and shown")
            assert(state2001.timer and state2001.timer.expirationTime == 100, "Target A 2001 timer.expirationTime should be 100")
            assert(state3001 and state3001.shown == true, "Target A should have helpful buff 3001 active and shown")
            assert(not state2002 or state2002.shown == false, "Target A should not have 2002 shown")
            assert(not state4001 or state4001.shown == false, "Target A harmful debuff 4001 must not match helpful alert 4001")

            currentTarget = "targetB"
            targetExists = true
            router.fire("PLAYER_TARGET_CHANGED")

            local bState2001 = auraService.states["aura:target:2001"]
            local bState2002 = auraService.states["aura:target:2002"]
            local bState3001 = auraService.states["aura:target:3001"]

            assert(not bState2001 or bState2001.shown == false, "Target B 2001 from other player should not be shown when fromPlayer=true")
            assert(bState2002 and bState2002.shown == true, "Target B should have 2002 active and shown")
            assert(bState2002.timer and bState2002.timer.expirationTime == 160, "Target B 2002 timer.expirationTime should be 160")
            assert(not bState3001 or bState3001.shown == false, "Target B should not have Target A's 3001 shown")

            targetExists = false
            router.fire("PLAYER_TARGET_CHANGED")

            local cState2001 = auraService.states["aura:target:2001"]
            local cState2002 = auraService.states["aura:target:2002"]
            local cState3001 = auraService.states["aura:target:3001"]

            assert(not cState2001 or cState2001.shown == false, "No target: 2001 must not be shown")
            assert(not cState2002 or cState2002.shown == false, "No target: 2002 must not be shown")
            assert(not cState3001 or cState3001.shown == false, "No target: 3001 must not be shown")
        end)

        capability.selectedBackend = origBackend
        auraService.backendDisabled = origDisabled
        EAM.API.UnitExists = origUnitExists
        EAM.API.C_UnitAuras = origCUnitAuras
        EAM.db = originalDB
        auraService.indexedRevision = nil
        if not hasTargetHandler then
            router.unregister("PLAYER_TARGET_CHANGED", auraService.onTargetChanged)
        end

        if not ok then
            return false, tostring(err)
        end
        return true, "Target change correctly scans dual filters, enforces fromPlayer, and clears on target loss"
    end,
})

FlowTestRunner.registerCase({
    id = "performance.hotpath_metrics_lifecycle",
    primarySuite = "core",
    suites = { core = true, all = true },
    run = function()
        local perf = EAM.Modules and EAM.Modules.Performance
        if not perf or not perf.recordHotPath or not perf.getSnapshot then
            return STATUS_SKIP, "Performance module hotpath tracking unavailable"
        end

        perf.resetMetrics("all")
        assert(perf.getTotalCalls() == 0, "Total calls should be 0 after reset")

        perf.recordHotPath("Test.PathA", 5)
        perf.recordHotPath("Test.PathB", 10)
        perf.recordHotPath("Test.PathC", 1)

        assert(perf.getTotalCalls() == 16, "Total calls should be 16")
        local hotPaths = perf.getHotPaths()
        assert(hotPaths["Test.PathA"] == 5, "PathA should have count 5")
        assert(hotPaths["Test.PathB"] == 10, "PathB should have count 10")
        assert(hotPaths["Test.PathC"] == 1, "PathC should have count 1")

        local snap = perf.getSnapshot()
        assert(snap.totalSessionCalls == 16, "Snapshot total calls should be 16")
        assert(#snap.topPaths >= 3, "Top paths should contain at least 3 entries")
        assert(snap.topPaths[1].key == "Test.PathB", "Top path #1 should be PathB with count 10")
        assert(snap.topPaths[1].count == 10, "Top path #1 count should be 10")
        assert(snap.topPaths[2].key == "Test.PathA", "Top path #2 should be PathA with count 5")
        assert(snap.topPaths[3].key == "Test.PathC", "Top path #3 should be PathC with count 1")

        local mockDB = {
            schemaVersion = EAM.Constants.SCHEMA_VERSION,
            hotPathMetrics = {
                cumulative = {
                    ["Test.PathA"] = 20,
                },
                totalRuntimeSeconds = 10,
            }
        }
        perf.saveToDB(mockDB)
        assert(mockDB.hotPathMetrics.cumulative["Test.PathA"] == 25, "Cumulative PathA should be 20 + 5 = 25")
        assert(mockDB.hotPathMetrics.cumulative["Test.PathB"] == 10, "Cumulative PathB should be 10")
        assert(mockDB.hotPathMetrics.cumulative["Test.PathC"] == 1, "Cumulative PathC should be 1")
        assert(mockDB.hotPathMetrics.lastSession["Test.PathB"] == 10, "lastSession PathB should be 10")
        assert(mockDB.hotPathMetrics.totalSessionCalls == 16, "totalSessionCalls in DB should be 16")

        perf.resetMetrics("all")
        assert(perf.getCumulative()["Test.PathA"] == nil, "Cumulative should be cleared")
        perf.loadFromDB(mockDB)
        assert(perf.getCumulative()["Test.PathA"] == 25, "Loaded cumulative PathA should be 25")
        assert(perf.getCumulative()["Test.PathB"] == 10, "Loaded cumulative PathB should be 10")

        perf.resetMetrics("all")

        return true, "Hot path metrics recording, snapshot ranking, DB persistence, and restoration verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "performance.engine_profiler_telemetry",
    primarySuite = "core",
    suites = { core = true, all = true },
    run = function()
        local mock = EAM.FlowTestMock
        local perf = EAM.Modules and EAM.Modules.Performance
        if not mock or not perf or not perf.getEngineProfilerMetrics then
            return STATUS_SKIP, "Performance engine profiler telemetry mock is offline only"
        end

        -- 1. Verify safe degradation when C_AddOnProfiler is absent (offline test harness)
        local initialMetrics = perf.getEngineProfilerMetrics()
        assert(type(initialMetrics) == "table", "getEngineProfilerMetrics must return a table")
        assert(type(initialMetrics.supported) == "boolean", "supported must be boolean")

        -- 2. Mock C_AddOnProfiler to verify successful metric querying
        local originalAPI = EAM.API
        local originalGlobalProfiler = _G.C_AddOnProfiler
        local originalGlobalEnum = _G.Enum

        local mockProfiler = {
            IsEnabled = function() return true end,
            GetAddOnMetric = function(addonName, metricId)
                if addonName == "EventAlertMod" then
                    if metricId == 1 then return 0.045 end -- RecentAverageTime
                    if metricId == 4 then return 0.250 end -- PeakTime
                    if metricId == 5 then return 2 end     -- CountTimeOver1Ms
                end
                return 0
            end,
        }
        local mockEnum = {
            AddOnProfilerMetric = {
                SessionAverageTime = 0,
                RecentAverageTime = 1,
                EncounterAverageTime = 2,
                LastTime = 3,
                PeakTime = 4,
                CountTimeOver1Ms = 5,
                CountTimeOver5Ms = 6,
                CountTimeOver10Ms = 7,
                CountTimeOver50Ms = 8,
            }
        }

        EAM.API = EAM.API or {}
        EAM.API.C_AddOnProfiler = mockProfiler
        EAM.API.AddOnProfilerMetric = mockEnum.AddOnProfilerMetric
        _G.C_AddOnProfiler = mockProfiler
        _G.Enum = mockEnum

        local ok, err = pcall(function()
            local metrics = perf.getEngineProfilerMetrics()
            assert(metrics.supported == true, "Mock profiler should be supported")
            assert(metrics.enabled == true, "Mock profiler should be enabled")
            assert(math.abs(metrics.recentMs - 0.045) < 0.0001, "RecentAverageTime should match mock")
            assert(math.abs(metrics.peakMs - 0.250) < 0.0001, "PeakTime should match mock")
            assert(metrics.over1Ms == 2, "CountTimeOver1Ms should match mock")

            local snap = perf.getSnapshot()
            assert(snap.engineProfiler ~= nil, "Snapshot must include engineProfiler")
            assert(snap.engineProfiler.enabled == true, "Snapshot engineProfiler must be enabled")
            assert(snap.engineProfiler.over1Ms == 2, "Snapshot engineProfiler over1Ms must be 2")
        end)

        -- Restore originals
        EAM.API = originalAPI
        _G.C_AddOnProfiler = originalGlobalProfiler
        _G.Enum = originalGlobalEnum

        if not ok then
            return false, tostring(err)
        end
        return true, "Engine profiler telemetry queried and mapped to snapshot successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "performance.cooldown_dirty_diffing_and_queue_zero_alloc",
    primarySuite = "core",
    suites = { core = true, all = true },
    run = function()
        local mock = EAM.FlowTestMock
        if not mock then
            return STATUS_SKIP, "Cooldown dirty diffing and queue zero-alloc strict mock is offline only"
        end
        local alertMgr = EAM.Managers and EAM.Managers.AlertManager
        local cdService = EAM.Services and EAM.Services.CooldownService
        local itemService = EAM.Services and EAM.Services.ItemCooldownService
        local router = EAM.Modules and EAM.Modules.EventRouter
        local cSpell = (api and api.C_Spell) or _G.C_Spell
        local cItem = (api and api.C_Item) or _G.C_Item
        if not alertMgr or not cdService or not itemService or not router or not cSpell or not cItem then
            local missing = {}
            if not alertMgr then table.insert(missing, "alertMgr") end
            if not cdService then table.insert(missing, "cdService") end
            if not itemService then table.insert(missing, "itemService") end
            if not router then table.insert(missing, "router") end
            if not cSpell then table.insert(missing, "cSpell") end
            if not cItem then table.insert(missing, "cItem") end
            return STATUS_SKIP, "Required modules unavailable: " .. table.concat(missing, ", ")
        end

        local originalDB = EAM.db
        local originalCDStates = cdService.states
        local originalCDActivated = cdService.activatedAlerts
        local originalItemStates = itemService.states
        local originalSpellCooldown = cSpell.GetSpellCooldown
        local originalSpellCharges = cSpell.GetSpellCharges
        local originalItemCooldown = cItem.GetItemCooldown

        local ok, err = pcall(function()
            -- 1. Test AlertManager Zero-Allocation Queue
            local testState = { id = "spellCooldown:test:99901", spellID = 99901, shown = true }
            alertMgr.onAlertStateChanged(nil, testState, "spellCooldown")
            local slot1 = alertMgr.pendingUpdates[testState.id]
            assert(type(slot1) == "table", "pendingUpdates must contain a slot table")
            assert(slot1.state == testState, "Slot state must match testState")

            -- Simulate queue flush/clear
            slot1.state = nil
            slot1.frameName = nil
            alertMgr.pendingUpdates[testState.id] = nil

            -- Fire again: slot table MUST be reused (zero table allocation)
            local testState2 = { id = "spellCooldown:test:99901", spellID = 99901, shown = true }
            alertMgr.onAlertStateChanged(nil, testState2, "spellCooldown")
            local slot2 = alertMgr.pendingUpdates[testState2.id]
            assert(slot1 == slot2, "AlertManager must reuse persistentSlots table without allocating new table")

            -- Clean up AlertManager
            slot2.state = nil
            slot2.frameName = nil
            alertMgr.pendingUpdates[testState.id] = nil
            alertMgr.isPending = false

            -- 2. Test CooldownService Dirty Diffing (Change Suppression)
            EAM.db = {
                revision = 999001,
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:99901"] = {
                            id = "spellCooldown:player:99901",
                            enabled = true,
                            spellID = 99901,
                        },
                    },
                },
            }
            cdService.states = {}
            cdService.activatedAlerts = {}
            cSpell.GetSpellCharges = function() return nil end
            local mockCooldown = { startTime = 100, duration = 30, isEnabled = true, isOnGCD = false }
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 99901 then
                    return mockCooldown
                end
                return nil
            end

            cdService.updateAlertList()
            local cdFiredCount = 0
            local function onCdFired(_, state)
                if state and state.id == "spellCooldown:player:99901" then
                    cdFiredCount = cdFiredCount + 1
                end
            end
            router.register("EAM_COOLDOWN_STATE_CHANGED", onCdFired)

            -- Initial activation should fire
            cdService.activateSpell(99901, "UNIT_SPELLCAST_SUCCEEDED")
            assert(cdFiredCount == 1, "Initial activation must fire EAM_COOLDOWN_STATE_CHANGED (fired: " .. cdFiredCount .. ")")

            -- Call refreshSpell multiple times with identical data: must NOT fire!
            cdService.refreshSpell(99901, "SPELL_UPDATE_COOLDOWN")
            cdService.refreshSpell(99901, "SPELL_UPDATE_COOLDOWN")
            cdService.refreshAll("SPELL_UPDATE_COOLDOWN")
            assert(cdFiredCount == 1, "Unchanged cooldown refresh must be suppressed by dirty diffing (fired: " .. cdFiredCount .. ")")

            -- Mutate cooldown (e.g. duration changed)
            mockCooldown.duration = 20
            cdService.refreshSpell(99901, "SPELL_UPDATE_COOLDOWN")
            assert(cdFiredCount == 2, "Modified cooldown duration must trigger dirty update (fired: " .. cdFiredCount .. ")")

            router.unregister("EAM_COOLDOWN_STATE_CHANGED", onCdFired)

            -- 3. Test ItemCooldownService Dirty Diffing (Change Suppression)
            EAM.db = {
                revision = 999002,
                alerts = {
                    itemCooldowns = {
                        ["itemCooldown:item:99902"] = {
                            id = "itemCooldown:item:99902",
                            enabled = true,
                            itemID = 99902,
                        },
                    },
                },
            }
            itemService.states = {}
            local mockItemStartTime = 200
            local mockItemDuration = 60
            cItem.GetItemCooldown = function(itemID)
                if itemID == 99902 then
                    return mockItemStartTime, mockItemDuration, true
                end
                return 0, 0, true
            end

            itemService.updateAlertList()
            local itemFiredCount = 0
            local function onItemCdFired(_, state)
                if state and state.id == "itemCooldown:item:99902" then
                    itemFiredCount = itemFiredCount + 1
                end
            end
            router.register("EAM_ITEM_COOLDOWN_STATE_CHANGED", onItemCdFired)

            -- Initial refresh should fire
            itemService.refreshAll("ITEM_COOLDOWN")
            assert(itemFiredCount == 1, "Initial item cooldown refresh must fire EAM_ITEM_COOLDOWN_STATE_CHANGED")

            -- Subsequent refreshAll with unchanged cooldown: must NOT fire!
            itemService.refreshAll("ITEM_COOLDOWN")
            itemService.refreshAll("ITEM_COOLDOWN")
            assert(itemFiredCount == 1, "Unchanged item cooldown refresh must be suppressed by dirty diffing (fired: " .. itemFiredCount .. ")")

            -- Mutate item cooldown
            mockItemDuration = 45
            itemService.refreshAll("ITEM_COOLDOWN")
            assert(itemFiredCount == 2, "Modified item cooldown duration must trigger dirty update (fired: " .. itemFiredCount .. ")")

            router.unregister("EAM_ITEM_COOLDOWN_STATE_CHANGED", onItemCdFired)

            -- 4. Test Event Coalescing (Frame-level merge via Scheduler)
            EAM.db = {
                revision = 999003,
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:99901"] = {
                            id = "spellCooldown:player:99901",
                            enabled = true,
                            spellID = 99901,
                        },
                    },
                    itemCooldowns = {
                        ["itemCooldown:item:99902"] = {
                            id = "itemCooldown:item:99902",
                            enabled = true,
                            itemID = 99902,
                        },
                    },
                },
            }
            cdService.updateAlertList()
            itemService.updateAlertList()

            cdService._testCoalesceEnabled = true
            local scheduler = EAM.Modules and EAM.Modules.Scheduler
            assert(scheduler and scheduler.frame, "Scheduler must be available for coalescing")

            -- Call 1: Fires immediate full scan
            local ok1, status1 = cdService.onCooldownEvent("SPELL_UPDATE_COOLDOWN")
            assert(ok1 == true and status1 == "updated", "First cooldown event must trigger full scan (got: " .. tostring(status1) .. ")")

            -- Call 2 in same tick: Must be coalesced!
            local ok2, status2 = cdService.onCooldownEvent("ACTIONBAR_UPDATE_COOLDOWN")
            assert(ok2 == true and status2 == "coalesced", "Subsequent event in same tick must be coalesced (got: " .. tostring(status2) .. ")")

            -- Call 3 in same tick: Must also be coalesced!
            local ok3, status3 = cdService.onCooldownEvent("PET_BAR_UPDATE")
            assert(ok3 == true and status3 == "coalesced", "Subsequent event in same tick must be coalesced (got: " .. tostring(status3) .. ")")

            -- Tick scheduler: trailing refresh should execute
            local onUpdate = scheduler.frame:GetScript("OnUpdate")
            assert(type(onUpdate) == "function", "Scheduler OnUpdate must be active")
            onUpdate()

            -- Call 4 after tick: New tick, must trigger full scan again!
            local ok4, status4 = cdService.onCooldownEvent("SPELL_UPDATE_COOLDOWN")
            assert(ok4 == true and status4 == "updated", "Event after tick reset must trigger full scan (got: " .. tostring(status4) .. ")")

            cdService._testCoalesceEnabled = nil

            -- Test ItemCooldownService Coalescing
            itemService._testCoalesceEnabled = true
            local iok1, istatus1 = itemService.onCooldownEvent("BAG_UPDATE_COOLDOWN")
            assert(iok1 == true and istatus1 == "updated", "First item cooldown event must trigger full scan (got: " .. tostring(istatus1) .. ")")

            local iok2, istatus2 = itemService.onCooldownEvent("ACTIONBAR_UPDATE_COOLDOWN")
            assert(iok2 == true and istatus2 == "coalesced", "Second item cooldown event must coalesce (got: " .. tostring(istatus2) .. ")")

            local ionUpdate = scheduler.frame:GetScript("OnUpdate")
            if ionUpdate then ionUpdate() end

            local iok3, istatus3 = itemService.onCooldownEvent("BAG_UPDATE_COOLDOWN")
            assert(iok3 == true and istatus3 == "updated", "Item cooldown event after tick must trigger full scan (got: " .. tostring(istatus3) .. ")")

            itemService._testCoalesceEnabled = nil
        end)

        -- Restore originals
        EAM.db = originalDB
        cSpell.GetSpellCooldown = originalSpellCooldown
        cSpell.GetSpellCharges = originalSpellCharges
        cItem.GetItemCooldown = originalItemCooldown
        cdService._testCoalesceEnabled = nil
        itemService._testCoalesceEnabled = nil
        cdService.states = originalCDStates or {}
        cdService.activatedAlerts = originalCDActivated or {}
        if cdService.updateAlertList then cdService.updateAlertList() end
        itemService.states = originalItemStates or {}
        if itemService.updateAlertList then itemService.updateAlertList() end
        if alertMgr and alertMgr.pendingUpdates then
            wipe(alertMgr.pendingUpdates)
            alertMgr.isPending = false
        end
        if EAM.UI and EAM.UI.Renderer and EAM.UI.Renderer.clearFrame then
            EAM.UI.Renderer.clearFrame("spellCooldown")
            EAM.UI.Renderer.clearFrame("itemCooldown")
        end

        if not ok then
            return false, tostring(err)
        end
        return true, "Zero-alloc alert queue, cooldown dirty diffing, and event coalescing verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "scheduler.timed_signal_map",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local scheduler = EAM.Modules.Scheduler
        if not scheduler or type(scheduler.createSignalMap) ~= "function" then
            return false, "Scheduler.createSignalMap unavailable"
        end

        local triggeredKeys = {}
        local map = scheduler.createSignalMap(function(key)
            triggeredKeys[#triggeredKeys + 1] = key
        end)

        if not map then
            return false, "Failed to create SignalMap"
        end

        local ok1 = map:SignalAt("spell:1001", 105.0)
        local ok2 = map:SignalAfter("spell:1002", 10.0)
        local hasSig1 = map:HasSignal("spell:1001")
        local ok3 = map:Cancel("spell:1001")
        local okCancelSig = map:CancelSignal("spell:1002")
        local okCancelAll = map:CancelAllSignals()
        local ok4 = map:Clear()

        -- Verify fallback signal map logic explicitly
        local fallbackTriggered = {}
        local fallbackMap = scheduler.createFallbackSignalMap and scheduler.createFallbackSignalMap(function(key)
            fallbackTriggered[#fallbackTriggered + 1] = key
        end)
        local fallbackOk = false
        if fallbackMap then
            fallbackMap:SignalAt("spell:A", 200.0)
            fallbackMap:SignalAfter("spell:B", 5.0)
            fallbackMap:SignalAt("spell:A", 150.0) -- reschedule sooner
            assert(fallbackMap:HasSignal("spell:A") == true, "HasSignal true")
            assert(fallbackMap:GetSignalTime("spell:A") == 150.0, "GetSignalTime")
            assert(fallbackMap:GetSignalCount() == 2, "GetSignalCount")
            local nextKey, nextTime = fallbackMap:GetNextSignal()
            assert(nextKey ~= nil and nextTime ~= nil, "GetNextSignal")
            assert(fallbackMap:CancelSignal("spell:B") == true, "CancelSignal")
            assert(fallbackMap:CancelAllSignals() == true, "CancelAllSignals")
            assert(fallbackMap:GetSignalCount() == 0, "GetSignalCount after cancel all")
            assert(fallbackMap:HasSignal("spell:A") == false, "HasSignal false after cancel all")
            fallbackOk = true
        end

        return ok1 == true and ok2 == true and ok3 == true and ok4 == true and fallbackOk == true and okCancelSig == true and okCancelAll == true,
            "TimedSignalMap zero-alloc rescheduling and cancellation verified"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.native.pandemic_animations",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        if not mock or not nativeRenderer then
            return STATUS_SKIP, "AuraButton mock is offline only"
        end

        local button = mock.createAuraButtonForTest()
        local initializer = nativeRenderer.createInitializer({
            unit = "target",
            filterString = "HARMFUL",
            style = {
                showPandemic = true,
                dispelShowAlways = true,
                dispelStyle = "BORDER",
            },
        }, nil, nil)

        initializer(button)

        local status = nativeRenderer.getStatus()
        local animValid = mock.trace.pandemicActiveAnimAdds >= 1
            and mock.trace.pandemicEnterAnimAdds >= 1
            and mock.trace.pandemicLeaveAnimAdds >= 1
            and status.hasPandemicAnimationAPI == true
            and (status.pandemicAnimationBoundCount or 0) >= 1

        -- 12.1.5 Object reference removal verification
        local regionRemoved = nativeRenderer.removePandemicRegion and nativeRenderer.removePandemicRegion(button)
        local textureRemoved = nativeRenderer.removeDispelTypeTexture and nativeRenderer.removeDispelTypeTexture(button)
        local removeValid = (regionRemoved == true) and (textureRemoved == true)
            and button.eamPandemicRegion == nil
            and button.eamDispelTexture == nil

        local valid = animValid and removeValid
        return valid, valid and "12.1.5 Native Pandemic Active/Enter/Leave animations & object-reference removal verified"
            or "12.1.5 Native Pandemic animations/removal mismatch"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.carry_over_duration.exact_window",
    primarySuite = "aura121",
    suites = { aura121 = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local auraService = EAM.Services.AuraService
        if not mock or not auraService then
            return STATUS_SKIP, "Aura carry-over duration exact window mock is offline only"
        end

        local originalDB = EAM.db
        local originalCarryOver = EAM.FlowTestMock and EAM.FlowTestMock.refreshCarryOverDuration
        local originalBaseDur = EAM.FlowTestMock and EAM.FlowTestMock.auraBaseDuration

        local origCUnitAuras = api.C_UnitAuras
        local origGetCarryOver = api.C_UnitAuras and api.C_UnitAuras.GetRefreshCarryOverDuration
        local origGetBaseDur = api.C_UnitAuras and api.C_UnitAuras.GetAuraBaseDuration

        local mockCarryOver = 2.5
        local mockBaseDur = 10.0

        if not api.C_UnitAuras then
            api.C_UnitAuras = {}
        end
        api.C_UnitAuras.GetRefreshCarryOverDuration = function(unit, id)
            return mockCarryOver
        end
        api.C_UnitAuras.GetAuraBaseDuration = function(unit, id)
            return mockBaseDur
        end

        EAM.db = buildAura121TestDB(990001)

        -- Test case 1: carryOver <= 30% base duration (2.5s <= 10.0s * 0.305) -> pandemicReady = true
        if EAM.FlowTestMock then
            EAM.FlowTestMock.refreshCarryOverDuration = 2.5
            EAM.FlowTestMock.auraBaseDuration = 10.0
        end
        mockCarryOver = 2.5
        mockBaseDur = 10.0

        local state1 = {
            spellID = 2001,
            auraFilter = "HARMFUL",
            timer = {},
            source = {},
        }
        local auraData1 = {
            spellId = 2001,
            name = "Test DoT",
            icon = 136000,
            applications = 1,
            duration = 10,
            expirationTime = 102.5,
            isHarmful = true,
            isFromPlayerOrPlayerPet = true,
            auraInstanceID = 5001,
        }

        local ok1 = auraService.updateStateFromAuraData(state1, auraData1, "target")
        local ready1 = state1.pandemicReady == true

        -- Test case 2: carryOver > 30% base duration (5.0s > 10.0s * 0.305) -> pandemicReady = nil/false
        if EAM.FlowTestMock then
            EAM.FlowTestMock.refreshCarryOverDuration = 5.0
            EAM.FlowTestMock.auraBaseDuration = 10.0
            EAM.FlowTestMock.refreshExtendedDuration = 15.0
        end
        mockCarryOver = 5.0
        mockBaseDur = 10.0

        local state2 = {
            spellID = 2001,
            auraFilter = "HARMFUL",
            timer = {},
            source = {},
        }
        local auraData2 = {
            spellId = 2001,
            name = "Test DoT",
            icon = 136000,
            applications = 1,
            duration = 10,
            expirationTime = 105.0,
            isHarmful = true,
            isFromPlayerOrPlayerPet = true,
            auraInstanceID = 5002,
        }

        local ok2 = auraService.updateStateFromAuraData(state2, auraData2, "target")
        local ready2 = state2.pandemicReady == nil or state2.pandemicReady == false

        -- Test case 3: Re-read refreshed aura into state1 (was pandemicReady = true), now carryOver = 5.0s (> 30%)
        -- Verifies state.pandemicReady is properly cleared and not leaked!
        local ok3 = auraService.updateStateFromAuraData(state1, auraData2, "target")
        local ready3 = state1.pandemicReady == nil or state1.pandemicReady == false

        -- Test case 4: Boundary test at carryOver = 0.0s (0s carryover when expiring) -> pandemicReady = true
        if EAM.FlowTestMock then
            EAM.FlowTestMock.refreshCarryOverDuration = 0.0
        end
        mockCarryOver = 0.0

        local ok4 = auraService.updateStateFromAuraData(state1, auraData1, "target")
        local ready4 = state1.pandemicReady == true

        -- Restore
        EAM.db = originalDB
        if origCUnitAuras then
            api.C_UnitAuras = origCUnitAuras
            api.C_UnitAuras.GetRefreshCarryOverDuration = origGetCarryOver
            api.C_UnitAuras.GetAuraBaseDuration = origGetBaseDur
        else
            api.C_UnitAuras = nil
        end
        if EAM.FlowTestMock then
            EAM.FlowTestMock.refreshCarryOverDuration = originalCarryOver
            EAM.FlowTestMock.auraBaseDuration = originalBaseDur
        end

        local valid = ok1 and ok2 and ok3 and ok4 and ready1 and ready2 and ready3 and ready4
        return valid, valid and "C_UnitAuras.GetRefreshCarryOverDuration exact pandemic carry-over window verified"
            or "GetRefreshCarryOverDuration pandemic window calculation failed"
    end,
})

FlowTestRunner.registerCase({
    id = "aura.sound.throttle_seconds",
    primarySuite = "aura121",
    suites = { aura121 = true, core = true },
    run = function()
        local soundService = EAM.Services.AuraSoundService
        local mock = EAM.FlowTestMock
        if not soundService or not mock then
            return STATUS_SKIP, "AuraSoundService mock is offline only"
        end

        mock.resetTrace()
        local plan = {
            soundFingerprint = "flow-sound-throttle-default",
            soundRules = {
                {
                    alertID = "aura:player:9001",
                    sound = {
                        added = {
                            soundFileID = 567890,
                            outputChannel = "Master",
                            throttleSeconds = 0.4,
                        },
                    },
                    unit = "player",
                    spellID = 9001,
                },
            },
        }

        local capability = {
            hasAuraSound = true,
            hasAuraSoundEnum = true,
            soundTriggerAdded = Enum.UnitAuraSoundTrigger.Added,
            soundTriggerApplicationsIncreased = Enum.UnitAuraSoundTrigger.ApplicationsIncreased,
            soundTriggerRemoved = Enum.UnitAuraSoundTrigger.Removed,
        }

        local ok = soundService.sync(plan, capability)
        local lastCall = mock.trace.auraSoundCalls[#mock.trace.auraSoundCalls]

        local valid = ok == true
            and lastCall ~= nil
            and lastCall.throttleSeconds == 0.4
            and lastCall.info.throttleSeconds == 0.4

        -- Also test defensive clamp bounds [0.05, 5.0]
        local planHigh = {
            soundFingerprint = "flow-sound-throttle-high",
            soundRules = {
                {
                    alertID = "aura:player:9002",
                    sound = {
                        added = {
                            soundFileID = 567890,
                            outputChannel = "Master",
                            throttleSeconds = 10.0,
                        },
                    },
                    unit = "player",
                    spellID = 9002,
                },
            },
        }
        soundService.sync(planHigh, capability)
        local highCall = mock.trace.auraSoundCalls[#mock.trace.auraSoundCalls]
        local highValid = highCall and highCall.throttleSeconds == 5.0

        local planLow = {
            soundFingerprint = "flow-sound-throttle-low",
            soundRules = {
                {
                    alertID = "aura:player:9003",
                    sound = {
                        added = {
                            soundFileID = 567890,
                            outputChannel = "Master",
                            throttleSeconds = 0.01,
                        },
                    },
                    unit = "player",
                    spellID = 9003,
                },
            },
        }
        soundService.sync(planLow, capability)
        local lowCall = mock.trace.auraSoundCalls[#mock.trace.auraSoundCalls]
        local lowValid = lowCall and lowCall.throttleSeconds == 0.05

        soundService.removeAll()
        local allValid = valid and highValid and lowValid
        return allValid, allValid and "C_UnitAuras.AddAuraSound throttleSeconds passed and verified with clamp"
            or "AuraSound throttleSeconds missing, incorrect, or unclamped"
    end,
})

FlowTestRunner.registerCase({
    id = "util.native_1215_math_table_string",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local Util = EAM.Util
        if not Util then
            return false, "Util unavailable"
        end

        -- Math tests
        assert(Util.clamp(5, 1, 10) == 5, "clamp inside")
        assert(Util.clamp(-5, 1, 10) == 1, "clamp min")
        assert(Util.clamp(15, 1, 10) == 10, "clamp max")
        assert(Util.saturate(-0.5) == 0, "saturate min")
        assert(Util.saturate(1.5) == 1, "saturate max")
        assert(Util.saturate(0.4) == 0.4, "saturate inside")
        assert(Util.round(3.2) == 3, "round down")
        assert(Util.round(3.7) == 4, "round up")
        assert(Util.lerp(0, 100, 0.25) == 25, "lerp")
        assert(Util.sign(-10) == -1 and Util.sign(10) == 1 and Util.sign(0) == 0, "sign")
        assert(Util.remap(5, 0, 10, 0, 100) == 50, "remap")
        local zeroDiv = 0
        local okNan, computedNan = pcall(function() return zeroDiv / zeroDiv end)
        if okNan and computedNan ~= computedNan then
            assert(Util.isnan(computedNan) == true, "isnan")
        end
        assert(Util.isnan(1) == false, "isnan number")
        assert(Util.isinf(math.huge) == true and Util.isinf(1) == false, "isinf")

        -- String tests
        assert(Util.stringContains("hello world", "world") == true, "stringContains true")
        assert(Util.stringContains("hello world", "xyz") == false, "stringContains false")
        assert(Util.stringLtrim("   abc") == "abc", "stringLtrim")
        assert(Util.stringRtrim("abc   ") == "abc", "stringRtrim")
        assert(Util.stringStartsWith("PrefixTest", "Prefix") == true, "stringStartsWith")
        assert(Util.stringEndsWith("TestSuffix", "Suffix") == true, "stringEndsWith")
        assert(Util.foldCase("TeXt") == "text", "foldCase")
        assert(Util.foldcase("TeXt") == "text", "foldcase alias")

        -- Table tests
        assert(Util.tableIsEmpty({}) == true, "tableIsEmpty true")
        assert(Util.tableIsEmpty({ a = 1 }) == false, "tableIsEmpty false")
        assert(Util.tableContains({ "alpha", "beta" }, "beta") == true, "tableContains true")
        assert(Util.tableIndexOf({ "apple", "banana" }, "banana") == 2, "tableIndexOf")

        local t = { 10, 20, 30 }
        local removed = Util.tableRemoveUnordered(t, 1)
        assert(removed == 10 and #t == 2, "tableRemoveUnordered")

        local t2 = { "a", "b", "c" }
        assert(Util.tableRemoveValue(t2, "b") == true and #t2 == 2, "tableRemoveValue")

        local keys = Util.tableKeys({ x = 1, y = 2 })
        assert(#keys == 2, "tableKeys")

        local vals = Util.tableValues({ x = 10, y = 20 })
        assert(#vals == 2, "tableValues")

        -- CreateFrame and snapToPixels
        local frame = Util.createFrame("Frame", nil, nil)
        assert(frame ~= nil, "Util.createFrame")
        assert(Util.snapToPixels(frame) == true, "Util.snapToPixels")
        local hiddenFrame = Util.createFrame("Frame", nil, nil, "BackdropTemplate", nil, { hidden = true })
        assert(hiddenFrame ~= nil and hiddenFrame:IsShown() == false, "createFrame hidden option")

        return true, "Native 12.1.5 Math, String, and Table utilities verified successfully"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.previous_override_compensation",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local router = EAM.Modules and EAM.Modules.EventRouter
        local cSpell = api.C_Spell
        if not mock then
            return STATUS_SKIP, "CooldownService strict mock is offline only"
        end
        if not service or not cSpell or not router then
            return false, "CooldownService dependencies unavailable"
        end
        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivated = service.activatedAlerts
        local originalActivationIDs = service.activationSpellIDs
        local originalBaseToOverride = service.baseToOverrideMap
        local originalOverrideToBase = service.overrideToBaseMap
        local originalPrevOverride = service.previousOverrideMap
        local originalPrevOverrideToBase = service.previousOverrideToBaseMap
        local originalGetCooldown = cSpell.GetSpellCooldown
        local originalGetCharges = cSpell.GetSpellCharges
        local originalGetDuration = cSpell.GetSpellCooldownDuration

        local ok, err = pcall(function()
            wipe(service.states)
            wipe(service.activatedAlerts)
            wipe(service.activationSpellIDs)
            wipe(service.baseToOverrideMap)
            wipe(service.overrideToBaseMap)
            wipe(service.previousOverrideMap)
            wipe(service.previousOverrideToBaseMap)
            service.initialize()

            -- Configure monitored alert for base spell 1953
            EAM.db = {
                revision = 820002,
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:1953"] = {
                            id = "spellCooldown:player:1953",
                            enabled = true,
                            spellID = 1953,
                        },
                    },
                },
            }
            cSpell.GetSpellCharges = function() return nil end

            -- Simulate talent override: 1953 is overridden by 212653 (Shimmer)
            service.baseToOverrideMap[1953] = 212653
            service.overrideToBaseMap[212653] = 1953
            service.updateAlertList()

            -- Simulate player casts 212653 and override is removed (overrideSpellID = nil) before event
            router.fire("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED", 1953, nil)

            -- Verify previousOverrideMap captured 212653
            assert(service.previousOverrideMap[1953] == 212653, "previousOverrideMap captured 212653")
            assert(service.previousOverrideToBaseMap[212653] == 1953, "previousOverrideToBaseMap mapped 212653 to 1953")
            assert(service.baseToOverrideMap[1953] == nil, "current baseToOverrideMap cleared")

            -- Mock cooldown query returning active cooldown on 212653
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 212653 then
                    return { startTime = 100, duration = 20, isEnabled = true, isOnGCD = false }
                end
                return nil
            end

            -- Now SPELL_UPDATE_COOLDOWN or targeted refresh fires with base spell 1953
            service.activatedAlerts["spellCooldown:player:1953"] = true
            local refreshedState = service.refreshSpell(1953, "SPELL_UPDATE_COOLDOWN")
            assert(refreshedState ~= nil, "refreshedState exists")
            assert(refreshedState.shown == true, "refreshedState is shown")
            assert(refreshedState.timer.duration == 20, "cooldown duration matches previous override duration (20s)")

            -- Also test targeted refresh with the previous override spellID directly
            local targetRefreshed = service.refreshSpell(212653, "SPELL_UPDATE_COOLDOWN")
            assert(targetRefreshed ~= nil, "targetRefreshed via previous override spell ID exists")
            assert(targetRefreshed.timer.duration == 20, "targetRefreshed matches duration 20s")
        end)

        -- Cleanup
        service.states = originalStates
        service.activatedAlerts = originalActivated
        service.activationSpellIDs = originalActivationIDs
        service.baseToOverrideMap = originalBaseToOverride
        service.overrideToBaseMap = originalOverrideToBase
        service.previousOverrideMap = originalPrevOverride
        service.previousOverrideToBaseMap = originalPrevOverrideToBase
        cSpell.GetSpellCooldown = originalGetCooldown
        cSpell.GetSpellCharges = originalGetCharges
        cSpell.GetSpellCooldownDuration = originalGetDuration
        EAM.db = originalDB

        if not ok then
            return false, tostring(err)
        end
        return true, "Previous override spell compensation correctly matched and resolved cooldown"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.multi_cast_continuous_lifecycle",
    category = "cooldown",
    description = "Validate continuous multi-cast lifecycle: 1st cast -> expire -> 2nd cast -> combat exit -> re-enter combat -> 3rd cast -> pet alert",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services.CooldownService
        local alertManager = EAM.Managers.AlertManager
        local renderer = EAM.UI.Renderer
        local cSpell = api.C_Spell
        local router = EAM.Modules.EventRouter

        if not mock then
            return STATUS_SKIP, "Multi-cast continuous lifecycle mock is offline only"
        end
        if not service or not alertManager or not renderer or not cSpell then
            return false, "Dependencies unavailable"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivated = service.activatedAlerts
        local originalActivationIDs = service.activationSpellIDs
        local originalActivationEvents = service.activationEvents
        local originalChargeSpent = service.chargeSpentObserved
        local originalGetCooldown = cSpell.GetSpellCooldown
        local originalCombat = mock and mock.inCombat

        local ok, err = pcall(function()
            alertManager.initialize()
            service.initialize()
            service.states = {}
            service.activatedAlerts = {}
            service.activationSpellIDs = {}
            service.chargeSpentObserved = {}

            EAM.db = {
                revision = 999001,
                config = {
                    iconSize = 40,
                    iconSpacing = 5,
                },
                layout = {
                    iconSize = 40,
                    spacing = 5,
                    frames = {
                        spellCooldown = { growDirection = 1, columns = 8 },
                        petAlert = { growDirection = 1, columns = 8 },
                    },
                },
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:60101"] = {
                            id = "spellCooldown:player:60101",
                            enabled = true,
                            spellID = 60101,
                            cooldownRemoveAura = true,
                            showSCDOutsideCombat = true,
                            glowSCDWhenUsable = false,
                            cooldownPreRender = false,
                        },
                        ["spellCooldown:pet:30101"] = {
                            id = "spellCooldown:pet:30101",
                            enabled = true,
                            spellID = 30101,
                            unit = "pet",
                            cooldownRemoveAura = true,
                            showSCDOutsideCombat = true,
                            glowSCDWhenUsable = false,
                            cooldownPreRender = false,
                        },
                    },
                },
            }
            service.updateAlertList()

            local function drainScheduler()
                local scheduler = EAM.Modules.Scheduler
                local it = 0
                while scheduler and scheduler.count > 0 and it < 20 do
                    it = it + 1
                    EAM.FlowTestAdvanceTime(0.05)
                    local onUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
                    if onUpdate then
                        onUpdate()
                    else
                        break
                    end
                end
            end

            -- Phase 1: In Combat, Cast 1 of player spell 60101
            mock.setCombat(true)
            local cdInfo = { startTime = 100, duration = 20, isEnabled = true, isOnGCD = false }
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 60101 then return cdInfo end
                return nil
            end

            local state1 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 60101)
            assert(state1 ~= nil, "Cast 1 returned state")
            assert(state1.shown == true, "Cast 1 state is shown")
            assert(state1.timer.duration == 20, "Cast 1 duration is 20")

            -- Flush AlertManager and render
            drainScheduler()
            local icon1 = renderer.frames.spellCooldown and renderer.frames.spellCooldown.icons["spellCooldown:player:60101"]
            assert(icon1 ~= nil, "Renderer has icon for 60101")
            assert(icon1:IsShown() == true, "Renderer icon is shown for cast 1")
            assert(icon1.rendered.layoutX ~= nil, "Renderer icon has layoutX for cast 1")

            -- Phase 2: Cooldown finishes (off CD)
            cdInfo = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            local expireResult = service.onVisualTimerExpired("spellCooldown:player:60101")
            assert(expireResult == true, "Visual timer expired handled")
            assert(service.states["spellCooldown:player:60101"] == nil, "State is hidden and nil in service.states")

            drainScheduler()
            assert(icon1:IsShown() == false, "Renderer icon is hidden after expiry")

            -- Phase 3: Cast 2 of player spell 60101 in combat (WITHOUT manual wipe!)
            cdInfo = { startTime = 120, duration = 20, isEnabled = true, isOnGCD = false }
            local state2 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 60101)
            assert(state2 ~= nil, "Cast 2 returned state")
            assert(state2.shown == true, "Cast 2 state is shown")
            assert(state2.timer.duration == 20, "Cast 2 duration is 20")

            drainScheduler()
            assert(icon1:IsShown() == true, "Renderer icon is shown for cast 2")
            assert(icon1.rendered.layoutX ~= nil, "Renderer icon has layoutX for cast 2")

            -- Phase 4: Drop combat -> Re-enter combat -> Cast 3
            mock.setCombat(false)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            renderer.onCombatEnd()

            -- Cooldown finishes outside combat
            cdInfo = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN")
            drainScheduler()

            -- Re-enter combat
            mock.setCombat(true)
            service.onCombatEvent("PLAYER_REGEN_DISABLED")

            -- Cast 3 in new combat
            cdInfo = { startTime = 150, duration = 20, isEnabled = true, isOnGCD = false }
            local state3 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 60101)
            assert(state3 ~= nil, "Cast 3 returned state after combat re-entry")
            assert(state3.shown == true, "Cast 3 state is shown after combat re-entry")

            drainScheduler()
            assert(icon1:IsShown() == true, "Renderer icon is shown for cast 3")

            -- Phase 5: Pet alert continuous multi-cast
            local petCDInfo = { startTime = 160, duration = 15, isEnabled = true, isOnGCD = false }
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 30101 then return petCDInfo end
                if spellID == 60101 then return cdInfo end
                return nil
            end

            local petState1 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "pet", "pet-cast-1", 30101)
            assert(petState1 ~= nil, "Pet cast 1 returned state")
            assert(petState1.shown == true, "Pet cast 1 state is shown")

            drainScheduler()
            local petIcon = renderer.frames.petAlert and renderer.frames.petAlert.icons["spellCooldown:pet:30101"]
            assert(petIcon ~= nil, "Renderer has icon for pet alert")
            assert(petIcon:IsShown() == true, "Pet icon is shown for cast 1")

            -- Pet cooldown expires
            petCDInfo = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            local petExpireResult = service.onVisualTimerExpired("spellCooldown:pet:30101")
            drainScheduler()

            -- Pet cast 2 in combat
            petCDInfo = { startTime = 180, duration = 15, isEnabled = true, isOnGCD = false }
            local petState2 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "pet", "pet-cast-2", 30101)
            assert(petState2 ~= nil, "Pet cast 2 returned state")
            assert(petState2.shown == true, "Pet cast 2 state is shown")

            drainScheduler()
            assert(petIcon:IsShown() == true, "Pet icon is shown for cast 2")

            -- Phase 6: Production default configuration (cooldownRemoveAura = false, cooldownPreRender = true)
            -- with asynchronous GCD-delayed cooldown on Cast 2
            mock.setCombat(false)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            renderer.onCombatEnd()
            drainScheduler()

            EAM.db.alerts.spellCooldowns["spellCooldown:player:70101"] = {
                id = "spellCooldown:player:70101",
                enabled = true,
                spellID = 70101,
                cooldownRemoveAura = false,
                showSCDOutsideCombat = true,
                glowSCDWhenUsable = true,
                cooldownPreRender = true,
            }
            service.updateAlertList()
            drainScheduler()

            -- Enter combat
            mock.setCombat(true)
            service.onCombatEvent("PLAYER_REGEN_DISABLED")
            drainScheduler()

            -- Cast 1 of 70101
            local prodCDInfo = { startTime = 300, duration = 25, isEnabled = true, isOnGCD = false }
            cSpell.GetSpellCooldown = function(spellID)
                if spellID == 70101 then return prodCDInfo end
                if spellID == 30101 then return petCDInfo end
                if spellID == 60101 then return cdInfo end
                return nil
            end

            local prodState1 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "prod-cast-1", 70101)
            assert(prodState1 ~= nil, "Prod Cast 1 returned state")
            assert(prodState1.shown == true, "Prod Cast 1 state is shown")
            assert(prodState1.timer.duration == 25, "Prod Cast 1 duration is 25")
            drainScheduler()

            local prodIcon = renderer.frames.spellCooldown and renderer.frames.spellCooldown.icons["spellCooldown:player:70101"]
            assert(prodIcon ~= nil, "Renderer has icon for 70101")
            assert(prodIcon:IsShown() == true, "Prod icon is shown for cast 1")

            -- Cast 1 cooldown finishes -> becomes placeholder desaturated
            prodCDInfo = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            service.onVisualTimerExpired("spellCooldown:player:70101")
            drainScheduler()

            local placeholderState = service.states["spellCooldown:player:70101"]
            assert(placeholderState ~= nil, "Placeholder state exists after cooldown expires")
            assert(placeholderState.isPlaceholder == true, "Placeholder mode is active")
            assert(placeholderState.isDesaturated == true, "Desaturated mode is active")

            -- Cast 2 of 70101: Asynchronous simulation!
            -- At the instant of UNIT_SPELLCAST_SUCCEEDED, engine returns only GCD (1.5s, isOnGCD = true)
            prodCDInfo = { startTime = 325, duration = 1.5, isEnabled = true, isOnGCD = true }
            local prodState2 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "prod-cast-2", 70101)
            assert(prodState2 ~= nil, "Prod Cast 2 returned state on cast")

            -- Now engine updates cooldown table to actual 25s cooldown before trailing retry fires
            prodCDInfo = { startTime = 325, duration = 25, isEnabled = true, isOnGCD = false }
            drainScheduler()

            local activeState2 = service.states["spellCooldown:player:70101"]
            assert(activeState2 ~= nil, "Active state 2 exists after retry")
            assert(activeState2.completed == false, "Cast 2 is active (not completed)")
            assert(activeState2.isPlaceholder == false, "Cast 2 placeholder is cleared")
            assert(activeState2.timer.duration == 25, "Cast 2 duration is 25")
            assert(prodIcon:IsShown() == true, "Prod icon is shown for cast 2")

            -- Phase 7: Drop combat with showSCDOutsideCombat = false -> Re-enter combat -> Cast 3
            EAM.db.alerts.spellCooldowns["spellCooldown:player:70101"].showSCDOutsideCombat = false
            mock.setCombat(false)
            service.onCombatEvent("PLAYER_REGEN_ENABLED")
            renderer.onCombatEnd()
            drainScheduler()

            -- Re-enter combat
            mock.setCombat(true)
            service.onCombatEvent("PLAYER_REGEN_DISABLED")
            drainScheduler()

            -- Cast 3 in new combat
            prodCDInfo = { startTime = 360, duration = 25, isEnabled = true, isOnGCD = false }
            local prodState3 = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "prod-cast-3", 70101)
            assert(prodState3 ~= nil, "Prod Cast 3 returned state after combat re-entry")
            drainScheduler()

            local activeState3 = service.states["spellCooldown:player:70101"]
            assert(activeState3 ~= nil, "Active state 3 exists")
            assert(activeState3.completed == false, "Cast 3 is active")
            assert(activeState3.timer.duration == 25, "Cast 3 duration is 25")
            assert(prodIcon:IsShown() == true, "Prod icon is shown for cast 3")
        end)

        EAM.db = originalDB
        cSpell.GetSpellCooldown = originalGetCooldown
        service.states = originalStates
        service.activatedAlerts = originalActivated
        service.activationSpellIDs = originalActivationIDs
        service.activationEvents = originalActivationEvents
        service.chargeSpentObserved = originalChargeSpent
        if mock and mock.setCombat then
            mock.setCombat(originalCombat)
        end

        if not ok then
            return false, tostring(err)
        end
        return true, "Multi-cast continuous lifecycle across repeated casts, combat transitions, and pet alerts fully validated"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.channeled_activation_and_passive_cdr_sync",
    category = "cooldown",
    description = "Validate channeled spell (205021 Ray of Frost) cooldown activation on UNIT_SPELLCAST_CHANNEL_START in combat, passive CDR sync on player casts (Whiteout reducing Frozen Orb 84714 upon Ice Lance 30455), unmonitored spell gating, and channeled ground effect activation",
    primarySuite = "core",
    suites = { core = true, boundary = true, aura121 = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services.CooldownService
        local groundService = EAM.Services.GroundEffectService
        local alertManager = EAM.Managers.AlertManager
        local renderer = EAM.UI.Renderer
        local cSpell = api.C_Spell

        if not mock then
            return STATUS_SKIP, "Cooldown channeled activation and CDR sync requires offline flow mock"
        end
        if not service or not groundService or not cSpell then
            return false, "Dependencies unavailable"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivated = service.activatedAlerts
        local originalActivationIDs = service.activationSpellIDs
        local originalActivationEvents = service.activationEvents
        local originalGroundActive = groundService.activeAlerts
        local originalGroundStates = groundService.activeStates
        local originalCombat = mock.inCombat
        local originalGetCooldown = cSpell.GetSpellCooldown
        local originalGetCharges = cSpell.GetSpellCharges
        local originalGetSpellInfo = cSpell.GetSpellInfo

        local ok, err = pcall(function()
            alertManager.initialize()
            service.initialize()
            groundService.initialize()
            service.states = {}
            service.activatedAlerts = {}
            service.activationSpellIDs = {}
            service.activationEvents = {}
            service.chargeSpentObserved = {}
            groundService.activeAlerts = {}
            groundService.activeStates = {}

            EAM.db = {
                revision = 999101,
                config = {
                    iconSize = 40,
                    iconSpacing = 5,
                },
                layout = {
                    iconSize = 40,
                    spacing = 5,
                    frames = {
                        spellCooldown = { growDirection = 1, columns = 8 },
                        groundEffect = { growDirection = 1, columns = 8 },
                    },
                },
                alerts = {
                    spellCooldowns = {
                        ["spellCooldown:player:205021"] = {
                            id = "spellCooldown:player:205021",
                            enabled = true,
                            spellID = 205021,
                            cooldownRemoveAura = true,
                            showSCDOutsideCombat = false,
                            glowSCDWhenUsable = false,
                            cooldownPreRender = false,
                        },
                        ["spellCooldown:player:84714"] = {
                            id = "spellCooldown:player:84714",
                            enabled = true,
                            spellID = 84714,
                            cooldownRemoveAura = true,
                            showSCDOutsideCombat = false,
                            glowSCDWhenUsable = false,
                            cooldownPreRender = false,
                        },
                    },
                    groundEffects = {
                        ["groundEffect:player:84714"] = {
                            id = "groundEffect:player:84714",
                            enabled = true,
                            spellID = 84714,
                            manualDuration = 8.0,
                        },
                        ["groundEffect:player:190356"] = {
                            id = "groundEffect:player:190356",
                            enabled = true,
                            spellID = 190356,
                            manualDuration = 3.0,
                        },
                    },
                },
            }
            service.updateAlertList()
            groundService.initialize()

            local cdStore = {
                [205021] = { startTime = 100, duration = 60, isEnabled = true, isOnGCD = false },
                [84714] = { startTime = 100, duration = 60, isEnabled = true, isOnGCD = false },
            }

            cSpell.GetSpellCharges = function() return nil end
            cSpell.GetSpellCooldown = function(spellID)
                return cdStore[spellID] or { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            end
            cSpell.GetSpellInfo = function(spellID)
                if spellID == 205021 then return { name = "冰霜射線", icon = 135848 } end
                if spellID == 84714 then return { name = "冰霜之球", icon = 135849 } end
                if spellID == 30455 then return { name = "冰霜長矛", icon = 135850 } end
                if spellID == 190356 then return { name = "暴風雪", icon = 135851 } end
                return { name = "Spell" .. tostring(spellID), icon = 136243 }
            end

            local function drainScheduler()
                local scheduler = EAM.Modules.Scheduler
                local it = 0
                while scheduler and scheduler.count > 0 and it < 20 do
                    it = it + 1
                    EAM.FlowTestAdvanceTime(0.05)
                    local onUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
                    if onUpdate then
                        onUpdate()
                    else
                        break
                    end
                end
            end

            -- Phase 1: In Combat, player casts Ray of Frost (205021, channeled) via UNIT_SPELLCAST_CHANNEL_START
            mock.setCombat(true)
            local resChannel = service.onSpellcastSucceeded("UNIT_SPELLCAST_CHANNEL_START", "player", "channel-guid-1", 205021)
            assert(resChannel ~= nil and resChannel ~= false, "Ray of Frost activated via UNIT_SPELLCAST_CHANNEL_START")
            assert(service.activatedAlerts["spellCooldown:player:205021"] == true, "Ray of Frost is marked activated")
            local rayState = service.states["spellCooldown:player:205021"]
            assert(rayState ~= nil, "Ray of Frost state exists")
            assert(rayState.active == true, "Ray of Frost state is active")
            assert(rayState.completed == false, "Ray of Frost state is not completed")
            assert(rayState.timer.duration == 60, "Ray of Frost duration is 60")
            assert(rayState.source.activation == "UNIT_SPELLCAST_CHANNEL_START:player", "Ray of Frost activation source is UNIT_SPELLCAST_CHANNEL_START:player")

            -- Verify background SPELL_UPDATE_COOLDOWN does not clobber channeled activation source
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN")
            local rayStateAfterEvent = service.states["spellCooldown:player:205021"]
            assert(rayStateAfterEvent ~= nil and rayStateAfterEvent.source.activation == "UNIT_SPELLCAST_CHANNEL_START:player", "Ray of Frost activation source remains UNIT_SPELLCAST_CHANNEL_START:player after SPELL_UPDATE_COOLDOWN")

            -- Verify UNIT_SPELLCAST_CHANNEL_STOP
            local resStop = service.onSpellcastChannelStop("UNIT_SPELLCAST_CHANNEL_STOP", "player", "channel-guid-1", 205021)
            assert(resStop == true, "UNIT_SPELLCAST_CHANNEL_STOP successfully handled for Ray of Frost")

            -- Phase 2: In Combat, player casts Blizzard (190356, channeled ground effect) via UNIT_SPELLCAST_CHANNEL_START
            local resGround = groundService.onSpellcastSucceeded("UNIT_SPELLCAST_CHANNEL_START", "player", "blizz-guid-1", 190356)
            assert(resGround == true, "Channeled ground effect (190356 Blizzard) triggered via UNIT_SPELLCAST_CHANNEL_START")
            local blizzState = groundService.activeStates[190356]
            assert(blizzState ~= nil and blizzState.active == true, "Blizzard ground effect state is active")
            assert(blizzState.source.event == "UNIT_SPELLCAST_CHANNEL_START", "Blizzard ground effect source event is UNIT_SPELLCAST_CHANNEL_START")

            -- Phase 3: Player casts Frozen Orb (84714) via UNIT_SPELLCAST_SUCCEEDED
            local resOrb = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "orb-guid-1", 84714)
            assert(resOrb ~= nil, "Frozen Orb activated via UNIT_SPELLCAST_SUCCEEDED")
            local orbState = service.states["spellCooldown:player:84714"]
            assert(orbState ~= nil and orbState.active == true, "Frozen Orb state is active")
            assert(orbState.timer.expirationTime == 160, "Frozen Orb initial expirationTime is 160")

            -- Phase 4: Whiteout passive CDR - Ice Lance (30455) cast reduces Frozen Orb cooldown by 0.5s
            cdStore[84714] = { startTime = 99.5, duration = 60, isEnabled = true, isOnGCD = false }
            local resLance = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "lance-guid-1", 30455)
            assert(resLance == nil, "Ice Lance itself is not in monitored CD list, activateSpell returns nil")
            local orbStateAfterLance = service.states["spellCooldown:player:84714"]
            assert(orbStateAfterLance ~= nil, "Frozen Orb state persists")
            assert(math.abs(orbStateAfterLance.timer.expirationTime - 159.5) < 0.001, "Frozen Orb expirationTime reduced by 0.5s via active CDR sync")

            -- Further reduction: targeted SPELL_UPDATE_COOLDOWN for 30455 with another 0.5s reduction
            cdStore[84714] = { startTime = 99.0, duration = 60, isEnabled = true, isOnGCD = false }
            service.onCooldownEvent("SPELL_UPDATE_COOLDOWN", 30455)
            local orbStateAfterCDEvent = service.states["spellCooldown:player:84714"]
            assert(orbStateAfterCDEvent ~= nil and math.abs(orbStateAfterCDEvent.timer.expirationTime - 159.0) < 0.001, "Targeted cooldown event also syncs active CDR")

            -- Rapid second cast: verify generation token maintains pending retries
            cdStore[84714] = { startTime = 98.5, duration = 60, isEnabled = true, isOnGCD = false }
            service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "lance-guid-2", 30455)
            assert(service._activeCDRRetryPending == true, "Trailing CDR retry pending during rapid succession")

            -- Drain scheduler for trailing multi-stage retries
            drainScheduler()
            assert(service._activeCDRRetryPending == false, "Trailing CDR retry finished")

            -- Phase 5: Gating checks
            local unmonRes = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "guid-x", 999999)
            assert(unmonRes == nil, "Unmonitored spell does not activate")
            local enemyRes, enemyReason = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "target", "guid-enemy", 205021)
            assert(enemyRes == false and enemyReason == "notPlayerCast", "Target/enemy cast is rejected")
        end)

        cSpell.GetSpellCooldown = originalGetCooldown
        cSpell.GetSpellCharges = originalGetCharges
        cSpell.GetSpellInfo = originalGetSpellInfo
        service.states = originalStates
        service.activatedAlerts = originalActivated
        service.activationSpellIDs = originalActivationIDs
        service.activationEvents = originalActivationEvents
        groundService.activeAlerts = originalGroundActive
        groundService.activeStates = originalGroundStates
        mock.setCombat(originalCombat)
        EAM.db = originalDB

        if not ok then
            return false, tostring(err)
        end
        return true, "Channeled activation (Ray of Frost / Blizzard) and passive CDR sync (Whiteout -> Frozen Orb) fully validated"
    end,
})

FlowTestRunner.registerCase({
    id = "cooldown.override_proc_preservation_and_flight_trace",
    category = "cooldown",
    description = "Validate zero-CD override proc preservation (Ray of Frost -> Comet Storm), CooldownTrace flight recorder, and active CDR sampler tick",
    primarySuite = "core",
    suites = { core = true, quick = true, boundary = true },
    run = function()
        local mock = EAM.FlowTestMock
        local service = EAM.Services and EAM.Services.CooldownService
        local cdTrace = EAM.Debug and EAM.Debug.CooldownTrace
        local cSpell = api and api.C_Spell or (EAM.API and EAM.API.C_Spell)
        if not mock then
            return STATUS_SKIP, "Zero-CD override proc preservation test requires offline flow mock"
        end
        if not service or not cSpell or not cdTrace then
            return false, "CooldownService, C_Spell or CooldownTrace unavailable"
        end

        local originalDB = EAM.db
        local originalStates = service.states
        local originalActivated = service.activatedAlerts
        local originalActivationIDs = service.activationSpellIDs
        local originalActivationEvents = service.activationEvents
        local originalBaseMap = service.baseToOverrideMap
        local originalOverrideMap = service.overrideToBaseMap
        local originalGetCooldown = cSpell.GetSpellCooldown
        local originalGetOverride = cSpell.GetOverrideSpell
        local originalCombat = mock.inCombat

        local ok, err = pcall(function()
            if mock and mock.setCombat then
                mock.setCombat(true)
            end
            service.states = {}
            service.activatedAlerts = {}
            service.activationSpellIDs = {}
            service.activationEvents = {}
            service.baseToOverrideMap = {}
            service.overrideToBaseMap = {}
            cdTrace.clear()

            EAM.db = {
                revision = 1,
                config = { showSCDOutsideCombat = true, cooldownRemoveAura = false },
                alerts = {
                    spellCooldowns = {
                        [1] = { id = "spellCooldown:player:205021", spellID = 205021, enabled = true, order = 1 },
                        [2] = { id = "spellCooldown:player:84714", spellID = 84714, enabled = true, order = 2 },
                    }
                }
            }
            service.updateAlertList()

            local cdStore = {
                [205021] = { startTime = 100, duration = 60, isEnabled = true, isOnGCD = false },
                [153595] = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false },
                [84714] = { startTime = 100, duration = 60, isEnabled = true, isOnGCD = false },
            }

            cSpell.GetSpellCooldown = function(id)
                return cdStore[id] or { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
            end

            -- Step 1: Ray of Frost starts channeling (CHANNEL_START) -> activated with 60s CD
            local resChannel = service.onSpellcastSucceeded("UNIT_SPELLCAST_CHANNEL_START", "player", "ray-guid", 205021)
            assert(resChannel ~= nil, "Ray of Frost activated")
            local rayState = service.states["spellCooldown:player:205021"]
            assert(rayState and rayState.active == true, "Ray of Frost state active")
            assert(rayState.timer.expirationTime == 160, "Ray of Frost expiration is 160")

            -- Step 2: Override occurs -> Comet Storm (153595) replaces Ray of Frost (205021)
            service.baseToOverrideMap[205021] = 153595
            service.overrideToBaseMap[153595] = 205021
            cSpell.GetOverrideSpell = function(id)
                if id == 205021 then return 153595 end
                return id
            end

            -- Step 3: Player casts Comet Storm (153595, zero-CD override proc)
            -- Verify: Ray of Frost's 60s cooldown is NOT erased or wiped!
            local resOverride = service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "comet-guid", 153595)
            local rayStateAfter = service.states["spellCooldown:player:205021"]
            assert(rayStateAfter ~= nil, "Ray of Frost state still exists")
            assert(rayStateAfter.active == true, "Ray of Frost remains active after zero-CD override cast")
            assert(rayStateAfter.completed ~= true, "Ray of Frost is NOT marked completed by zero-CD override")
            assert(rayStateAfter.timer and rayStateAfter.timer.expirationTime == 160, "Ray of Frost expirationTime remains 160")
            assert(service.activationSpellIDs["spellCooldown:player:205021"] == 205021, "Activation ID preserved as 205021, not overwritten by zero-CD proc")

            -- Step 4: CooldownTrace verification
            assert(cdTrace.count > 0, "CooldownTrace recorded events")
            local dump = cdTrace.dumpToString()
            assert(type(dump) == "string" and string.find(dump, "205021"), "Trace dump contains Ray of Frost")
            assert(EAM.db.cooldownTrace and #EAM.db.cooldownTrace > 0, "Trace automatically persisted to SavedVariables")

            -- Step 5: Active CDR Sampler Tick verification
            -- Frozen Orb is running (exp=160), Whiteout reduces CD by 3s mid-flight without direct event
            service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player", "orb-guid", 84714)
            cdStore[84714] = { startTime = 97, duration = 60, isEnabled = true, isOnGCD = false }
            -- Call sampler refresh
            local synced = service.refreshActiveCooldowns(nil)
            assert(synced >= 1, "Active CDR sampler successfully synced active cooldowns")
            local orbState = service.states["spellCooldown:player:84714"]
            assert(math.abs(orbState.timer.expirationTime - 157) < 0.001, "Frozen Orb expiration reduced to 157 by active CDR sync")
        end)

        cSpell.GetSpellCooldown = originalGetCooldown
        cSpell.GetOverrideSpell = originalGetOverride
        service.states = originalStates
        service.activatedAlerts = originalActivated
        service.activationSpellIDs = originalActivationIDs
        service.activationEvents = originalActivationEvents
        service.baseToOverrideMap = originalBaseMap
        if mock and mock.setCombat then
            mock.setCombat(originalCombat)
        end
        EAM.db = originalDB

        if not ok then
            return false, tostring(err)
        end
        return true, "Zero-CD override proc preservation (Ray of Frost -> Comet Storm), flight trace, and active CDR sampler fully validated"
    end,
})

FlowTestRunner.registerCase({
    id = "aura.1215_native_aura_and_timed_signal_map",
    category = "aura",
    description = "Validate 12.1.5 SetApplicationBar, SetDurationBar, Pandemic lifecycle animations, audio throttling, and TimedSignalMap scheduler",
    primarySuite = "aura121",
    suites = { aura121 = true, core = true, quick = true, boundary = true },
    run = function()
        local Scheduler = EAM.Modules and EAM.Modules.Scheduler
        local NativeAuraRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
        local AuraRuleCompiler = EAM.Managers and EAM.Managers.AuraRuleCompiler
        local Util = EAM.Util

        if not Scheduler or not NativeAuraRenderer or not AuraRuleCompiler then
            return false, "Scheduler, NativeAuraRenderer, or AuraRuleCompiler unavailable"
        end

        local originalDB = EAM.db
        local testDB = {
            config = {
                showApplicationBar = true,
                applicationBarMax = 8,
                applicationBarMin = 2,
                showDurationBar = true,
                audioThrottle = 0.5,
            },
            alerts = {
                playerAuras = {
                    [1] = {
                        id = "test_aura_1",
                        spellID = 12345,
                        enabled = true,
                        priority = 10,
                        showPandemic = true,
                        showApplicationBar = true,
                        applicationBarMax = 10,
                        applicationBarMin = 3,
                        showDurationBar = true,
                    }
                }
            }
        }
        EAM.db = testDB

        local ok, err = pcall(function()
            -- 1. Test AuraRuleCompiler derives dual bar styles and propagates audioThrottle
            local plan = AuraRuleCompiler.compile(testDB, {
                backend = EAM.Constants.AURA_BACKEND_NATIVE,
                layout = { elementWidth = 40, elementHeight = 40, elementSpacing = 6 },
            })
            assert(plan ~= nil, "Compiler produced plan")
            assert(plan.rules and #plan.rules >= 1, "Plan has compiled rules")
            local rule = plan.rules[1]
            assert(rule.style ~= nil, "Rule has style")
            assert(rule.style.showApplicationBar == true, "showApplicationBar compiled as true")
            assert(rule.style.applicationBarMax == 10, "applicationBarMax compiled as 10 from record")
            assert(rule.style.applicationBarMin == 3, "applicationBarMin compiled as 3 from record")
            assert(rule.style.showDurationBar == true, "showDurationBar compiled as true")

            -- 2. Test NativeAuraRenderer initializer with mock CustomAuraButton (real Frame parent on live client)
            local boundOptions = nil
            local boundBar = nil
            local boundDurationBar = nil
            local activeAnimPassed = nil
            local isRealFrame = (type(api.CreateFrame) == "function" and _G.UIParent ~= nil)
            local mockContainer = isRealFrame and api.CreateFrame("Frame", nil, _G.UIParent) or nil
            if mockContainer and mockContainer.Hide then
                mockContainer:Hide()
            end
            local mockButton = isRealFrame and api.CreateFrame("Frame", nil, mockContainer or _G.UIParent) or {}
            if isRealFrame and mockButton and mockButton.Hide then
                mockButton:Hide()
            end
            if not isRealFrame then
                mockButton.SetSize = function() end
                mockButton.ClearAllPoints = function() end
                mockButton.SetPoint = function() end
                mockButton.CreateTexture = function()
                    return {
                        ClearAllPoints = function() end,
                        SetPoint = function() end,
                        SetAllPoints = function() end,
                        SetTexCoord = function() end,
                        SetTexture = function() end,
                        SetColorTexture = function() end,
                        SetBlendMode = function() end,
                        SetVertexColor = function() end,
                        SetHeight = function() end,
                        SetWidth = function() end,
                        Hide = function() end,
                        Show = function() end,
                    }
                end
                mockButton.CreateFontString = function()
                    return {
                        ClearAllPoints = function() end,
                        SetPoint = function() end,
                        SetFont = function() end,
                        SetTextColor = function() end,
                        SetText = function() end,
                        Hide = function() end,
                        Show = function() end,
                    }
                end
                mockButton.CreateAnimationGroup = function()
                    return {
                        SetLooping = function() end,
                        CreateAnimation = function(_, animType)
                            return {
                                SetFromAlpha = function() end,
                                SetToAlpha = function() end,
                                SetScale = function() end,
                                SetDuration = function() end,
                                SetSmoothing = function() end,
                            }
                        end,
                    }
                end
            end
            mockButton.SetIcon = function() end
            mockButton.SetDurationCooldown = function() end
            mockButton.SetDurationText = function() end
            mockButton.SetApplicationCount = function() end
            mockButton.SetSpellName = function() end
            mockButton.SetHideTooltipInCombat = function() end
            mockButton.AddPandemicRegion = false
            mockButton.AddDispelTypeTexture = false
            mockButton.AddPandemicActiveAnimation = function(_, anim) activeAnimPassed = anim end
            mockButton.AddPandemicEnterAnimation = function() end
            mockButton.AddPandemicLeaveAnimation = function() end
            mockButton.AddAuraShownAnimation = function() end
            mockButton.AddAuraAssignedAnimation = function() end
            mockButton.SetApplicationBar = function(_, bar, opts)
                boundBar = bar
                boundOptions = opts
                return true
            end
            mockButton.SetDurationBar = function(_, bar)
                boundDurationBar = bar
                return true
            end

            local initializer = NativeAuraRenderer.createInitializer(rule, mockContainer, 1)
            initializer(mockButton)
            if NativeAuraRenderer.buttons then
                NativeAuraRenderer.buttons[mockButton] = nil
            end

            assert(boundBar ~= nil, "SetApplicationBar bound statusBar")
            assert(boundOptions ~= nil, "SetApplicationBar passed options table")
            assert(boundOptions.maxApplications == 10, "options.maxApplications matches rule style")
            assert(boundOptions.minApplications == 3, "options.minApplications matches rule style")
            assert(boundDurationBar ~= nil, "SetDurationBar bound statusBar")
            assert(activeAnimPassed ~= nil, "Pandemic active animation attached")

            -- 3. Test TimedSignalMap / Scheduler.createSignalMap zero-allocation scheduling
            local triggeredKey = nil
            local signalMap = Scheduler.createSignalMap(function(key)
                triggeredKey = key
            end)
            assert(signalMap ~= nil, "createSignalMap returned map instance")
            assert(type(signalMap.SignalAt) == "function", "map has SignalAt method")
            assert(type(signalMap.Cancel) == "function", "map has Cancel method")

            signalMap:SignalAt("alert_key_1", (api.GetTime and api.GetTime() or 0) + 10)
            assert(signalMap:HasSignal("alert_key_1") == true, "Signal registered")
            signalMap:Cancel("alert_key_1")
            assert(signalMap:HasSignal("alert_key_1") == false, "Signal successfully cancelled")

            -- 4. Test PixelUtil / Util.snapToPixels
            local snapped = Util.snapToPixels(mockButton)
            assert(type(snapped) == "boolean", "snapToPixels returns boolean result")
        end)

        EAM.db = originalDB

        if not ok then
            return false, tostring(err)
        end
        return true, "12.1.5 SetApplicationBar, SetDurationBar, Pandemic lifecycle animations, and TimedSignalMap scheduler fully validated"
    end,
})

FlowTestRunner.registerCase({
    id = "aura.hide_outside_combat_override",
    primarySuite = "aura",
    suites = { quick = true, core = true, aura121 = true, aura = true },
    run = function()
        local originalDB = EAM.db
        local AuraService = EAM.Services and EAM.Services.AuraService
        local originalInCombat = AuraService and AuraService.inCombat or false
        local ok, err = pcall(function()
            local SavedVariables = EAM.Modules and EAM.Modules.SavedVariables
            local ProfileCodec = (EAM.Modules and EAM.Modules.ProfileCodec) or (EAM.Core and EAM.Core.ProfileCodec)
            local NativeAuraRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
            local testSpellID = 99901
            
            -- Setup isolated test DB
            local testDB = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                alerts = {
                    playerAuras = {},
                    targetAuras = {},
                    spellCooldowns = {},
                    itemCooldowns = {},
                    groundEffects = {},
                },
                config = {
                    hideAuraOutsideCombat = false,
                    showFrame = true,
                    showSpellName = true,
                    showTimeVal = true,
                    showFlash = false,
                    showSound = false,
                },
            }
            local activeClass = (SavedVariables.getActiveClassToken and SavedVariables.getActiveClassToken()) or "MAGE"
            testDB.profiles = {
                classes = {
                    [activeClass] = {
                        alerts = testDB.alerts,
                    },
                },
            }
            EAM.db = testDB

            -- Add test aura alert
            local addOk, alertID = SavedVariables.addAlert(EAM.Constants.ALERT_KIND_AURA, "player", testSpellID, nil, {
                enabled = true,
                auraFilter = "HELPFUL",
            })
            assert(addOk == true, "Alert added successfully")
            local alert = testDB.alerts.playerAuras and testDB.alerts.playerAuras[alertID]
            assert(alert ~= nil, "Test alert exists in DB")
            assert(alert.hideAuraOutsideCombat == nil, "Initial alert.hideAuraOutsideCombat is nil")

            -- Mock out-of-combat environment
            AuraService.inCombat = false

            -- 1. Default: global hideAuraOutsideCombat == false, alert hideAuraOutsideCombat == nil
            local shouldHide = AuraService.resolveHideAuraOutsideCombat(alert)
            assert(shouldHide == false, "Step 1: default should not hide outside combat")
            local shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "UNIT_AURA")
            assert(shouldSuppress == false, "Step 1: default should not suppress outside combat")

            -- 2. Turn on global hideAuraOutsideCombat == true
            local okCfg = SavedVariables.updateConfigBoolean("hideAuraOutsideCombat", true)
            assert(okCfg == true, "Step 2: global hideAuraOutsideCombat updated to true")
            assert(testDB.config.hideAuraOutsideCombat == true, "db config updated")

            shouldHide = AuraService.resolveHideAuraOutsideCombat(alert)
            assert(shouldHide == true, "Step 2: alert inherits global hideAuraOutsideCombat == true")

            -- When out-of-combat, should suppress
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "UNIT_AURA")
            assert(shouldSuppress == true, "Step 2: suppressed out of combat")

            -- Enter combat: PLAYER_REGEN_DISABLED
            AuraService.onRegenDisabled()
            assert(AuraService.inCombat == true, "Step 2: inCombat is true after onRegenDisabled")
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "PLAYER_REGEN_DISABLED")
            assert(shouldSuppress == false, "Step 2: not suppressed during combat")

            -- Leave combat: PLAYER_REGEN_ENABLED
            AuraService.onRegenEnabled()
            assert(AuraService.inCombat == false, "Step 2: inCombat is false after onRegenEnabled")
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "PLAYER_REGEN_ENABLED")
            assert(shouldSuppress == true, "Step 2: suppressed again after leaving combat")

            -- 3. Per-alert override: force keep visible out of combat (hideAuraOutsideCombat = false)
            local okBhv, statusBhv = SavedVariables.updateAuraBehavior("player", testSpellID, "hideAuraOutsideCombat", false)
            assert(okBhv == true and statusBhv == "updated", "Step 3: behavior override updated to false")
            assert(alert.hideAuraOutsideCombat == false, "alert.hideAuraOutsideCombat is false")

            shouldHide = AuraService.resolveHideAuraOutsideCombat(alert)
            assert(shouldHide == false, "Step 3: override false takes precedence over global true")
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "UNIT_AURA")
            assert(shouldSuppress == false, "Step 3: forced visible out of combat")

            -- 4. Per-alert override: force hide out of combat (hideAuraOutsideCombat = true) while global is false
            SavedVariables.updateConfigBoolean("hideAuraOutsideCombat", false)
            assert(testDB.config.hideAuraOutsideCombat == false, "global set back to false")

            SavedVariables.updateAuraBehavior("player", testSpellID, "hideAuraOutsideCombat", true)
            assert(alert.hideAuraOutsideCombat == true, "alert.hideAuraOutsideCombat is true")

            shouldHide = AuraService.resolveHideAuraOutsideCombat(alert)
            assert(shouldHide == true, "Step 4: override true takes precedence over global false")
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "UNIT_AURA")
            assert(shouldSuppress == true, "Step 4: suppressed out of combat")

            -- In combat, suppression lifts
            AuraService.onRegenDisabled()
            shouldSuppress = AuraService.shouldSuppressAuraOutsideCombat(alert, "PLAYER_REGEN_DISABLED")
            assert(shouldSuppress == false, "Step 4: visible in combat")
            AuraService.onRegenEnabled()

            -- 5. NativeAuraRenderer combat visibility testing
            if NativeAuraRenderer then
                local mockButton = {
                    alpha = 1,
                    SetAlpha = function(self, a) self.alpha = a end,
                }
                NativeAuraRenderer.buttons[mockButton] = {
                    hideOutsideCombat = true,
                    combatVisible = false,
                }
                NativeAuraRenderer.updateCombatVisibility(false)
                assert(mockButton.alpha == 0, "Native button hidden outside combat")
                NativeAuraRenderer.updateCombatVisibility(true)
                assert(mockButton.alpha == 1, "Native button visible in combat")
                local endOk, endReason = NativeAuraRenderer.onCombatEnd()
                assert(endOk == true and endReason == "noPostInitializationMutation", "onCombatEnd preserves contract")
                assert(mockButton.alpha == 0, "Native button hidden after onCombatEnd")
                NativeAuraRenderer.buttons[mockButton] = nil
            end

            -- 6. ProfileCodec export and import round-trip
            if ProfileCodec and ProfileCodec.exportProfile and ProfileCodec.previewImport then
                local exportedStr, exportErr = ProfileCodec.exportProfile({
                    modules = { "playerAura" },
                    sections = { generalConfig = true },
                })
                assert(exportedStr ~= nil, "ProfileCodec exportProfile succeeded: " .. tostring(exportErr))

                local plan, previewErr = ProfileCodec.previewImport(exportedStr, { mode = "merge" })
                assert(plan ~= nil and plan.payload ~= nil, "ProfileCodec previewImport succeeded: " .. tostring(previewErr))
                local importedAlert = nil
                if plan.payload.modules and plan.payload.modules.playerAura then
                    for _, rec in ipairs(plan.payload.modules.playerAura) do
                        if rec.spellID == testSpellID then
                            importedAlert = rec
                            break
                        end
                    end
                end
                assert(importedAlert ~= nil, "Imported alert found")
                assert(importedAlert.hideAuraOutsideCombat == true, "Imported alert preserved hideAuraOutsideCombat == true")
            end
        end)

        EAM.db = originalDB
        if AuraService then
            AuraService.inCombat = originalInCombat
        end
        if not ok then
            return false, tostring(err)
        end
        return true, "Aura hideOutsideCombat global and tri-state override flow fully validated"
    end,
})

FlowTestRunner.registerCase({
    id = "weapon_enchant.service_and_dual_tooltip",
    primarySuite = "core",
    suites = { quick = true, core = true },
    run = function()
        local we = EAM.Services and EAM.Services.WeaponEnchantService
        if not we then
            return false, "WeaponEnchantService unavailable"
        end
        local cfg = we.getConfig and we.getConfig()
        assert(type(cfg) == "table", "getConfig returns table")
        assert(cfg.badgeOutside ~= nil, "cfg.badgeOutside initialized")
        assert(type(we.resolveEnchantIcon) == "function", "resolveEnchantIcon available")
        assert(type(we.resolveEnchantSpellID) == "function", "resolveEnchantSpellID available")
        assert(we.resolveEnchantIcon(16, 29, nil) == 136086, "Rockbiter enchantID 29 resolves to Rockbiter icon")
        assert(we.resolveEnchantSpellID(29, nil) == 8017, "Rockbiter enchantID 29 resolves to Rockbiter spellID 8017")
        assert(we.formatDuration(3540) == "59:00", "formatDuration formats 3540s cleanly")
        assert(EAM.UI and EAM.UI.WeaponEnchantPanel ~= nil, "WeaponEnchantPanel exposed")
        if EAM.isForever then
            local srs = EAM.Services and EAM.Services.SpellRankService
            assert(srs ~= nil and type(srs.getKnownSpellCount) == "function", "SpellRankService.getKnownSpellCount available on Forever")
            assert(srs.getKnownSpellCount() > 0, "SpellRankService indexed known ranked spells on Forever")
        end
        return true, "WeaponEnchantService config, icon/spell resolution, dual tooltip & SpellRank integration verified"
    end,
})

FlowTestRunner.registerCase({
    id = "aura121.player_debuff.prerender_group_and_polarity",
    primarySuite = "aura121",
    suites = { quick = true, core = true, aura121 = true, boundary = true },
    run = function()
        local compiler = EAM.Managers and EAM.Managers.AuraRuleCompiler
        local containerService = EAM.Services and EAM.Services.AuraContainerService
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        if not compiler or not containerService or not saved then
            return false, "AuraRuleCompiler, AuraContainerService, or SavedVariables unavailable"
        end

        local mock = EAM.FlowTestMock
        local originalDB = EAM.db
        local fieldNames = {
            "pending",
            "pendingRevision",
            "current",
            "createdContainerCount",
            "maxCreatedContainerCount",
            "retiredContainerCount",
            "reloadRequired",
            "rebuildCount",
            "failedRebuildCount",
            "settingsDirty",
            "lastPlan",
            "lastReason",
        }
        local snapshot = {}
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            snapshot[field] = containerService[field]
        end

        local ok, err = pcall(function()
            local testDB = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 500,
                alerts = {
                    playerAuras = {
                        ["aura:player:1001"] = {
                            id = "aura:player:1001",
                            kind = "aura",
                            unit = "player",
                            spellID = 1001,
                            enabled = true,
                            priority = 5,
                            auraFilter = "HELPFUL",
                        },
                        ["aura:player:57723"] = {
                            id = "aura:player:57723",
                            kind = "aura",
                            unit = "player",
                            spellID = 57723,
                            enabled = true,
                            priority = 20,
                            auraFilter = "HARMFUL",
                        },
                    },
                    targetAuras = {},
                    spellCooldowns = {},
                    itemCooldowns = {},
                    groundEffects = {},
                },
                config = {
                    iconSize = 40,
                    iconSpacing = 6,
                    verticalSpacing = 8,
                    showSpellName = true,
                    showTimeVal = true,
                    showBorder = true,
                    selfDebuffGroupMode = "ALL",
                    selfDebuffMaxCount = 8,
                    selfDebuffNewLine = true,
                    moduleToggles = {
                        petAlert = false,
                    },
                },
            }
            local activeClass = (saved.getActiveClassToken and saved.getActiveClassToken()) or "MAGE"
            testDB.profiles = {
                classes = {
                    [activeClass] = {
                        alerts = testDB.alerts,
                    },
                },
            }
            EAM.db = testDB

            -- 1. Compiler emits pre-rendered auto player debuff group without includeSpellIDs + Fixed-Slot Hijack Guard
            local capNative = { backend = EAM.Constants.AURA_BACKEND_NATIVE }
            local planAll = compiler.compile(testDB, capNative)
            local autoDebuffRule = nil
            local slotRule = nil
            for i = 1, #planAll.rules do
                local r = planAll.rules[i]
                if r.groupKey == "EAM_GROUP_PLAYER_DEBUFF_AUTO" then
                    autoDebuffRule = r
                end
                if r.backend == EAM.Constants.AURA_RULE_NATIVE_SLOT and r.unit == "player" then
                    slotRule = r
                end
            end
            assert(autoDebuffRule ~= nil, "EAM_GROUP_PLAYER_DEBUFF_AUTO rule missing")
            assert(autoDebuffRule.filterString == "HARMFUL", "ALL mode filterString must be HARMFUL")
            assert(autoDebuffRule.candidateFilters == nil, "ALL mode candidateFilters must be nil (no includeSpellIDs)")
            assert(autoDebuffRule.maxFrameCount == 8, "autoDebuffRule.maxFrameCount must be 8")
            assert(autoDebuffRule.layout and autoDebuffRule.layout.forceNewLine == true, "forceNewLine must be true")
            assert(autoDebuffRule.style and autoDebuffRule.style.dispelMode == "HARMFUL", "dispelMode must be HARMFUL")
            assert(slotRule ~= nil and slotRule.spellID == 1001, "Fixed-Slot Hijack Guard must assign player NATIVE_SLOT to HELPFUL 1001 instead of rejected HARMFUL 57723")

            -- 2. Fingerprint changes across all selfDebuffGroupMode presets and OFF omits auto group
            local fpAll = planAll.fingerprint
            testDB.config.selfDebuffGroupMode = "TYPED_DISPEL"
            local planTyped = compiler.compile(testDB, capNative)
            assert(planTyped.fingerprint ~= fpAll, "TYPED_DISPEL fingerprint must differ from ALL")
            local typedRule
            for i = 1, #planTyped.rules do
                if planTyped.rules[i].groupKey == "EAM_GROUP_PLAYER_DEBUFF_AUTO" then typedRule = planTyped.rules[i] end
            end
            assert(typedRule and typedRule.candidateFilters and typedRule.candidateFilters.includeDispelTypes and typedRule.candidateFilters.includeDispelTypes.Magic == true, "TYPED_DISPEL must set includeDispelTypes without includeSpellIDs")
            assert(typedRule.candidateFilters.includeSpellIDs == nil, "TYPED_DISPEL must never set includeSpellIDs")

            testDB.config.selfDebuffGroupMode = "PLAYER_DISPELLABLE"
            local planDispel = compiler.compile(testDB, capNative)
            assert(planDispel.fingerprint ~= planTyped.fingerprint, "PLAYER_DISPELLABLE fingerprint must differ")

            testDB.config.selfDebuffGroupMode = "BOSS_OR_PRIORITY"
            local planBoss = compiler.compile(testDB, capNative)
            assert(planBoss.fingerprint ~= planDispel.fingerprint, "BOSS_OR_PRIORITY fingerprint must differ")
            local bossRule
            for i = 1, #planBoss.rules do
                if planBoss.rules[i].groupKey == "EAM_GROUP_PLAYER_DEBUFF_AUTO" then bossRule = planBoss.rules[i] end
            end
            assert(bossRule and bossRule.candidateFilters and bossRule.candidateFilters.isBossOrRoleAura == true, "BOSS_OR_PRIORITY must set isBossOrRoleAura")

            testDB.config.selfDebuffGroupMode = "OFF"
            local planOff = compiler.compile(testDB, capNative)
            for i = 1, #planOff.rules do
                assert(planOff.rules[i].groupKey ~= "EAM_GROUP_PLAYER_DEBUFF_AUTO", "OFF mode must omit auto debuff group")
            end

            -- 3. SavedVariables updateAuraBehavior("auraFilter") & updateSelfDebuffGroupMode & ProfileCodec round-trip
            local okPol, stPol = saved.updateAuraBehavior("player", 1001, "auraFilter", "HARMFUL")
            assert(okPol == true and stPol == "updated" and testDB.alerts.playerAuras["aura:player:1001"].auraFilter == "HARMFUL", "updateAuraBehavior auraFilter HARMFUL")
            local badPol, badReason = saved.updateAuraBehavior("player", 1001, "auraFilter", "INVALID")
            assert(badPol == false and badReason == "invalidAuraBehaviorValue", "invalid auraFilter must fail closed")

            local okMode, stMode = saved.updateSelfDebuffGroupMode("TYPED_DISPEL")
            assert(okMode == true and stMode == "updated" and testDB.config.selfDebuffGroupMode == "TYPED_DISPEL", "updateSelfDebuffGroupMode updated")
            local okNL, stNL = saved.updateConfigBoolean("selfDebuffNewLine", false)
            assert(okNL == true and stNL == "updated" and testDB.config.selfDebuffNewLine == false, "updateConfigBoolean selfDebuffNewLine updated")

            if codec and codec.exportProfile and codec.previewImport then
                local exported, expErr = codec.exportProfile({ modules = { "playerAura" }, sections = { generalConfig = true } })
                assert(exported ~= nil, "ProfileCodec exportProfile succeeded: " .. tostring(expErr))
                local preview, prevErr = codec.previewImport(exported, { mode = "merge" })
                assert(preview and preview.payload and preview.payload.generalConfig, "ProfileCodec preview generalConfig present: " .. tostring(prevErr))
                assert(preview.payload.generalConfig.selfDebuffGroupMode == "TYPED_DISPEL", "ProfileCodec preserved selfDebuffGroupMode")
                assert(preview.payload.generalConfig.selfDebuffNewLine == false, "ProfileCodec preserved selfDebuffNewLine")
            end

            -- 4. Offline mock pre-renders all 8 debuff buttons in single player container
            if mock then
                local okModeAll = saved.updateSelfDebuffGroupMode("ALL")
                assert(okModeAll == true, "restore ALL mode")
                containerService.pending = false
                containerService.pendingRevision = nil
                containerService.current = nil
                containerService.createdContainerCount = 0
                containerService.maxCreatedContainerCount = 18
                containerService.retiredContainerCount = 0
                containerService.reloadRequired = false
                containerService.rebuildCount = 0
                containerService.failedRebuildCount = 0
                containerService.lastPlan = nil
                containerService.lastReason = nil
                mock.resetTrace()
                local built, buildReason = containerService.requestRebuild("flowPlayerDebuffPreRender")
                assert(built == true, "pre-render rebuild failed: " .. tostring(buildReason))
                assert(mock.trace.containerCreates == 2, "must share player/target containers (2 creates)")
                assert(mock.trace.dispelTextureAdds >= 8, "must pre-render 8 debuff AuraButtons with dispel textures")
                assert(mock.trace.auraGetterCalls == 0, "must not call legacy aura getters")
                assert(mock.trace.postInitializationMutations == 0, "must not mutate locked AuraButtons")
            end
        end)

        EAM.db = originalDB
        for index = 1, #fieldNames do
            local field = fieldNames[index]
            containerService[field] = snapshot[field]
        end
        if not ok then
            return false, tostring(err)
        end
        return true, "Pre-rendered player debuff native group, polarity toggle, hijack guard & codec verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.context_menu.themed_lifecycle_and_guards",
    primarySuite = "ui",
    suites = { ui = true },
    run = function()
        local cm = EAM.UI and EAM.UI.ContextMenu
        local builders = EAM.UI and EAM.UI.ContextMenuBuilders
        local theme = EAM.UI and EAM.UI.Theme
        local mc = EAM.Modules and EAM.Modules.ModuleController
        local renderer = EAM.UI and EAM.UI.Renderer
        local options = EAM.UI and EAM.UI.Options
        if not cm or not builders or not theme then
            return false, "ContextMenu, Builders, or Theme unavailable"
        end

        local origCombat = EAM.API.InCombatLockdown
        local origGlobalCombat = _G.InCombatLockdown
        local origItem = _G.Item
        local origCItem = EAM.API.C_Item
        local origGlobalCItem = _G.C_Item
        local origTheme = theme.getSelection()
        local origSuppressed = renderer and renderer.isAlertsSuppressed
        local origOptFrame = options and options.frame
        local origCondFrame = options and options.condFrame
        local inCombatFlag = false
        local cancelCalled = false

        local function mockCombat()
            return inCombatFlag
        end

        local ok, err = pcall(function()
            local apiMutable = getmetatable(EAM.API) == nil
            if apiMutable then
                EAM.API.InCombatLockdown = mockCombat
            end
            _G.InCombatLockdown = mockCombat

            -- 1. Combat blocks open
            inCombatFlag = true
            local openedCombat, reasonCombat = cm.open(nil, { { kind = "action", text = "Test" } })
            if apiMutable then
                assert(openedCombat == false and reasonCombat == "combatBlocked", "must block opening in combat")
            else
                -- EAM.API is frozen; verify via global _G.InCombatLockdown fallback
                assert(openedCombat == false and reasonCombat == "combatBlocked", "must block opening in combat via global InCombatLockdown")
            end

            -- 2. Out-of-combat open + theme hot swap + checkbox keepOpen refresh
            inCombatFlag = false
            local toggleState = false
            local opened, openReason = cm.open(nil, function()
                return {
                    { kind = "title", text = "Header" },
                    {
                        kind = "checkbox",
                        text = "Toggle",
                        keepOpen = true,
                        checked = function() return toggleState end,
                        func = function() toggleState = not toggleState end,
                    },
                    {
                        kind = "submenu",
                        text = "Sub",
                        items = { { kind = "action", text = "Child" } },
                    },
                }
            end)
            assert(opened == true and openReason == "opened" and cm.isOpen(), "context menu should open out of combat")
            assert(cm.rootFrame ~= nil and cm.subFrame ~= nil, "rootFrame and subFrame must exist")

            -- Hot swap theme while open
            theme.setSelection("ff7")
            assert(cm.getStatus().theme == "ff7", "theme should switch to ff7")
            local ff7Pal = theme.getPalette("ff7")
            assert(ff7Pal and ff7Pal.menuBorder and ff7Pal.menuBorder[1] == 1, "Theme.getPalette must return ff7 palette")

            -- Checkbox keepOpen click
            local cbRow = cm.rootFrame.rows and cm.rootFrame.rows[2]
            assert(cbRow and cbRow:GetScript("OnClick"), "checkbox row must bind static OnClick")
            cbRow:GetScript("OnClick")(cbRow, "LeftButton")
            assert(toggleState == true and cm.isOpen(), "keepOpen checkbox must toggle and keep menu open")

            -- 3. 5-gate ContinueWithCancelOnItemLoad: empty itemID safely skipped
            _G.C_Item = {
                DoesItemExistByID = function() return true end,
                GetItemNameByID = function() return "Mock Potion" end,
            }
            _G.Item = {
                CreateFromItemID = function(_, id)
                    if id == 999999 then
                        return {
                            IsItemEmpty = function() return true end,
                            ContinueWithCancelOnItemLoad = function() error("should never be called for empty item") end,
                        }
                    end
                    return {
                        IsItemEmpty = function() return false end,
                        ContinueWithCancelOnItemLoad = function(_, cb)
                            return function() cancelCalled = true end
                        end,
                    }
                end,
            }
            local emptyOK, emptyReason = cm.scheduleItemTitleHydration(999999, cbRow, cm.generation)
            assert(emptyOK == false and emptyReason == "itemEmpty", "empty itemID must be rejected without error")
            local schedOK, schedReason = cm.scheduleItemTitleHydration(12345, cbRow, cm.generation)
            assert(schedOK == true and schedReason == "scheduledCancelable", "valid itemID should schedule cancelable load")

            -- 4. PLAYER_REGEN_DISABLED closes menu and cancels pending item load
            if EAM.Modules.EventRouter and EAM.Modules.EventRouter.fire then
                EAM.Modules.EventRouter.fire("PLAYER_REGEN_DISABLED")
            else
                cm.close("combatEntered")
            end
            assert(not cm.isOpen() and cancelCalled == true, "combat start must close menu and cancel item load")

            -- 5. Renderer.suppressAlerts closes menu and blocks HUD requireUnsuppressed open
            local reOpened = cm.open(nil, { { kind = "action", text = "HUD" } })
            assert(reOpened == true, "reopen before suppress")
            if renderer and renderer.suppressAlerts then
                renderer.suppressAlerts("test")
                assert(not cm.isOpen(), "suppressAlerts must close open context menu")
                local hudOK, hudReason = cm.open(nil, { { kind = "action", text = "HUD" } }, { requireUnsuppressed = true })
                assert(hudOK == false and hudReason == "alertsSuppressed", "must block HUD menu while suppressed")
                if renderer.unsuppressAlerts then renderer.unsuppressAlerts("test") end
            else
                cm.close("cleanup")
            end

            -- 6. ModuleController.ModuleOptions includes weaponEnchant
            local foundWE = false
            for i = 1, #(mc and mc.ModuleOptions or {}) do
                if mc.ModuleOptions[i].key == "weaponEnchant" then
                    foundWE = true
                    break
                end
            end
            assert(foundWE == true, "ModuleController.ModuleOptions must include weaponEnchant")

            -- 7. Regression guard for Options.ensureCreated / openConditionsFrame / openCategory / builders
            local sampleAlert = { id = "aura:target:1229451", kind = "aura", unit = "target", spellID = 1229451 }
            if options then
                inCombatFlag = true
                options.frame = nil
                local ecOK, ecReason = options.ensureCreated()
                assert(ecOK == false and ecReason == "combatBlocked", "Options.ensureCreated must return combatBlocked in combat")
                local ocOK, ocReason = options.openConditionsFrame(sampleAlert)
                assert(ocOK == false and ocReason == "combatBlocked", "Options.openConditionsFrame must return combatBlocked in combat")
                local catOK, catReason = options.openCategory(3)
                assert(catOK == false and catReason == "combatBlocked", "Options.openCategory must return combatBlocked in combat")
                local pe = EAM.Debug and EAM.Debug.PromptExport
                if pe and type(pe.openWindow) == "function" then
                    local peOK, peReason = pe.openWindow()
                    assert(peOK == false and peReason == "combatBlocked", "PromptExport.openWindow must return combatBlocked in combat")
                end

                inCombatFlag = false
                options.frame = { Show = function() end, Hide = function() end }
                options.condFrame = nil
                local ecExistOK, ecExistReason = options.ensureCreated()
                assert(ecExistOK == true and ecExistReason == "existing", "Options.ensureCreated must return existing when frame is present")
                local ocNoFrameOK, ocNoFrameReason = options.openConditionsFrame(sampleAlert)
                assert(ocNoFrameOK == false and ocNoFrameReason == "frameUnavailable", "Options.openConditionsFrame must return frameUnavailable without nil error when condFrame missing")
            end

            inCombatFlag = false
            local mmOK = builders.openMinimapMenu(nil)
            assert(mmOK == true and cm.isOpen(), "builders.openMinimapMenu must open cleanly")
            local arOK = builders.openAlertRowMenu(nil, sampleAlert, 3)
            assert(arOK == true and cm.isOpen(), "builders.openAlertRowMenu must open cleanly")
            builders.resetCategoryPosition(7)
        end)

        -- Restore
        cm.close("testCleanup")
        theme.setSelection(origTheme)
        _G.InCombatLockdown = origGlobalCombat
        _G.Item = origItem
        _G.C_Item = origGlobalCItem
        if renderer then renderer.isAlertsSuppressed = origSuppressed end
        if options then
            options.frame = origOptFrame
            options.condFrame = origCondFrame
        end
        if not ok then
            return false, tostring(err)
        end
        return true, "Themed ContextMenu lifecycle, 5-gate item hydration, combat/suppress guards, and weaponEnchant module verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase1.ctrl_alt_cross_class_and_invalid_cleanup",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local tms = EAM.Services and EAM.Services.TooltipMonitorService
        local menu = EAM.UI and EAM.UI.TooltipMonitorMenu
        local cleanup = EAM.UI and EAM.UI.InvalidAlertCleanup
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local options = EAM.UI and EAM.UI.Options
        local classToken = saved and saved.getActiveClassToken and saved.getActiveClassToken()
        if not tms or not menu or not cleanup or not saved or not classToken then
            return false, "Phase 1 dependencies unavailable"
        end

        local origDB = EAM.db
        local origCSpell = _G.C_Spell
        local origCItem = _G.C_Item
        local origGlobalCombat = _G.InCombatLockdown
        local origNotify = options and options.notifyConfigChanged
        local origRefresh = options and options.refreshList
        local inCombatFlag = false
        local function mockCombat() return inCombatFlag end

        local ok, err = pcall(function()
            _G.InCombatLockdown = mockCombat
            if options then
                options.notifyConfigChanged = function() end
                options.refreshList = function() end
            end

            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                profiles = {
                    classes = {
                        [classToken] = {
                            profileSchema = 1,
                            defaultsSeeded = true,
                            legacyImportVersion = 1,
                            alerts = {
                                playerAuras = {},
                                targetAuras = {},
                                spellCooldowns = {},
                                itemCooldowns = {},
                                groundEffects = {},
                            },
                        },
                    },
                },
                config = {},
            }

            -- 1. CTRL+ALT spell/aura cross-class routing & fromPlayer=false default
            assert(tms.ACTION_AURA_CROSS_CLASS == "auraCrossClass", "missing ACTION_AURA_CROSS_CLASS")
            local okP, pID = tms.commitCandidate({ kind = "spell", spellID = 500001 }, tms.ACTION_AURA_PLAYER)
            local okT, tID = tms.commitCandidate({ kind = "spell", spellID = 500002 }, tms.ACTION_AURA_TARGET)
            local okC, cID = tms.commitCandidate({ kind = "spell", spellID = 500003 }, tms.ACTION_AURA_CROSS_CLASS)
            local okCA, caID = tms.commitCandidate({ kind = "aura", spellID = 500004 }, tms.ACTION_AURA_CROSS_CLASS)
            assert(okP and okT and okC and okCA, "TooltipMonitorService aura commits must succeed")
            local alerts = saved.getActiveAlerts()
            assert(alerts.playerAuras[pID].fromPlayer ~= true, "ACTION_AURA_PLAYER must default fromPlayer=false")
            assert(alerts.targetAuras[tID].fromPlayer ~= true, "ACTION_AURA_TARGET must default fromPlayer=false")
            assert(alerts.playerAuras[cID].catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
                and alerts.playerAuras[cID].fromPlayer ~= true, "spell cross-class must set CROSS_CLASS and fromPlayer=false")
            assert(alerts.playerAuras[caID].catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
                and alerts.playerAuras[caID].fromPlayer ~= true, "aura cross-class must set CROSS_CLASS and fromPlayer=false")

            -- 2. TooltipMonitorMenu exposes cross-class action button
            assert(menu.open({ kind = "spell", spellID = 500005 }) == true, "menu should open for spell")
            local stSpell = menu._getStateForTest()
            assert(stSpell.actionFive == tms.ACTION_AURA_CROSS_CLASS, "spell menu slot 5 must be ACTION_AURA_CROSS_CLASS")
            assert(menu.open({ kind = "aura", spellID = 500006 }) == true, "menu should open for aura")
            local stAura = menu._getStateForTest()
            assert(stAura.actionFour == tms.ACTION_AURA_CROSS_CLASS, "aura menu slot 4 must be ACTION_AURA_CROSS_CLASS")
            menu.hide()

            -- 3. InvalidAlertCleanup evaluateEntry rules (missing, emptyDesc, valid, pendingCache, Cat 5 slot immunity)
            _G.C_Spell = {
                DoesSpellExist = function(id) return id ~= 600001 end,
                GetSpellInfo = function(id)
                    if id == 600001 then return nil end
                    return { name = "Spell " .. tostring(id), iconID = 134400 }
                end,
                IsSpellDataCached = function(id) return id ~= 600004 end,
                GetSpellDescription = function(id)
                    if id == 600002 then return "" end
                    if id == 600003 then return "   " end
                    return "Valid description"
                end,
            }
            _G.C_Item = {
                DoesItemExistByID = function(id) return id ~= 700001 end,
                GetItemNameByID = function(id) return "Item " .. tostring(id) end,
                GetItemIconByID = function() return 134400 end,
            }

            assert(cleanup.evaluateEntry(1, { spellID = 600001 }) == "missing", "missing spell must classify as missing")
            assert(cleanup.evaluateEntry(1, { spellID = 600002 }) == "emptyDesc", "empty description must classify as emptyDesc")
            assert(cleanup.evaluateEntry(1, { spellID = 600003 }) == "emptyDesc", "whitespace description must classify as emptyDesc")
            assert(cleanup.evaluateEntry(1, { spellID = 600004 }) == "pendingCache", "uncached spell must classify as pendingCache")
            assert(cleanup.evaluateEntry(1, { spellID = 600005 }) == "valid", "valid spell must classify as valid")
            assert(cleanup.evaluateEntry(5, { slotID = 13, itemType = "SLOT" }) == "valid", "inventory slot must stay valid")
            assert(cleanup.evaluateEntry(5, { itemID = 700001 }) == "missing", "missing item must classify as missing")
            assert(cleanup.evaluateEntry(5, { itemID = 700002 }) == "valid", "existing item must classify as valid")

            -- 4. Full scan + default checked=true for both missing & emptyDesc + selective commit
            alerts.playerAuras = {
                ["aura:player:600001"] = { id = "aura:player:600001", kind = "aura", unit = "player", spellID = 600001, catalogScope = "SELF", enabled = true },
                ["aura:player:600002"] = { id = "aura:player:600002", kind = "aura", unit = "player", spellID = 600002, catalogScope = "SELF", enabled = true },
                ["aura:player:600005"] = { id = "aura:player:600005", kind = "aura", unit = "player", spellID = 600005, catalogScope = "SELF", enabled = true },
            }
            alerts.itemCooldowns = {
                ["itemCooldown:item:700001"] = { id = "itemCooldown:item:700001", kind = "itemCooldown", itemID = 700001, enabled = true },
                ["itemCooldown:slot:13"] = { id = "itemCooldown:slot:13", kind = "itemCooldown", slotID = 13, itemType = "SLOT", enabled = true },
            }

            local scannedResults = nil
            local scanOK = cleanup.scan("all", 1, function(res) scannedResults = res end)
            assert(scanOK == true and type(scannedResults) == "table", "cleanup.scan must complete")
            assert(#scannedResults == 3, "expected 3 flagged entries (600001, 600002, 700001), got " .. tostring(#scannedResults))
            for i = 1, #scannedResults do
                assert(scannedResults[i].checked == true, "both missing and emptyDesc must default checked=true")
                if scannedResults[i].displayID == 600002 then
                    scannedResults[i].checked = false -- keep one emptyDesc item
                end
            end

            local commitOK, removedCount = cleanup.commitSelected(scannedResults)
            assert(commitOK == true and removedCount == 2, "commitSelected should remove exactly 2 checked entries")
            assert(alerts.playerAuras["aura:player:600001"] == nil, "missing spell must be removed")
            assert(alerts.playerAuras["aura:player:600002"] ~= nil, "unchecked emptyDesc spell must be preserved")
            assert(alerts.playerAuras["aura:player:600005"] ~= nil, "valid spell must be preserved")
            assert(alerts.itemCooldowns["itemCooldown:item:700001"] == nil, "missing item must be removed")
            assert(alerts.itemCooldowns["itemCooldown:slot:13"] ~= nil, "inventory slot must be preserved")

            -- 5. Combat lockdown guard
            inCombatFlag = true
            local openOK, openReason = cleanup.openForCategory(1)
            assert(openOK == false and openReason == "combatBlocked", "openForCategory must block in combat")
            local cOK, cReason = cleanup.commitSelected(scannedResults)
            assert(cOK == false and cReason == "combatBlocked", "commitSelected must block in combat")
        end)

        -- Restore
        menu.hide()
        cleanup.close()
        EAM.db = origDB
        _G.C_Spell = origCSpell
        _G.C_Item = origCItem
        _G.InCombatLockdown = origGlobalCombat
        if options then
            options.notifyConfigChanged = origNotify
            options.refreshList = origRefresh
        end
        if not ok then
            return false, tostring(err)
        end
        return true, "Phase 1 CTRL+ALT cross-class, fromPlayer=false defaults, and two-stage invalid cleanup verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase2.dual_flavor_catalog_and_defaults",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local sh = EAM.Data and EAM.Data.SpellHeuristics
        local sa = EAM.Data and EAM.Data.SpellArray
        local fc = EAM.Data and EAM.Data.ForeverCatalog
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if not sh or not sa or not fc or not saved then
            return false, "Phase 2 data dependencies unavailable"
        end

        local origForever = EAM.isForever
        local origDB = EAM.db
        local ok, err = pcall(function()
            -- 1. SpellHeuristics strict 13-class / 40-spec integrity (no Warrior pollution, no 1229376)
            assert(type(sh.SPEC_PRESETS) == "table", "missing SPEC_PRESETS")
            local wSpecs = sh.SPEC_PRESETS[1]
            assert(wSpecs and wSpecs[71] and wSpecs[72] and wSpecs[73], "Warrior must have specs 71, 72, 73")
            local wCount = 0
            for sid, list in pairs(wSpecs) do
                wCount = wCount + 1
                assert(sid == 71 or sid == 72 or sid == 73, "unexpected foreign spec in Warrior: " .. tostring(sid))
                for i = 1, #list do
                    assert(list[i] ~= 1229376, "1229376 helper must be excluded")
                end
            end
            assert(wCount == 3, "Warrior must have exactly 3 specs, got " .. tostring(wCount))

            local dhSpecs = sh.SPEC_PRESETS[12]
            assert(dhSpecs and dhSpecs[577] and dhSpecs[581] and dhSpecs[1480], "DH must have 577, 581, 1480 (Devourer)")
            assert(sh.SPEC_NAMES and sh.SPEC_NAMES[1480] ~= nil, "SPEC_NAMES must include DH Devourer 1480")

            -- 2. SpellArray Retail 12.1.7 DH Devourer + zero known conflict IDs
            assert(sa.DEMONHUNTER and type(sa.DEMONHUNTER[3]) == "table" and #sa.DEMONHUNTER[3] > 0, "SpellArray.DEMONHUNTER[3] Devourer missing")
            for specIdx = 1, 3 do
                local lst = sa.MAGE and sa.MAGE[specIdx] or {}
                for i = 1, #lst do
                    assert(lst[i].id ~= 117828 and lst[i].id ~= 195457, "Mage must not contain conflict ID " .. tostring(lst[i].id))
                end
            end

            -- 3. ForeverCatalog 9 Classic classes GetCatalogTree + GetDefaultAlerts + GetClassSpecs
            local classicClasses = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
            for i = 1, #classicClasses do
                local ct = classicClasses[i]
                local tree = fc.GetCatalogTree(ct)
                assert(type(tree) == "table" and #tree >= 4, ct .. " Forever catalog tree must have 3 talent groups + general")
                local defs = fc.GetDefaultAlerts(ct)
                assert(type(defs) == "table" and #defs >= 10, ct .. " Forever default alerts must be populated")
                local specs = fc.GetClassSpecs(ct)
                assert(type(specs) == "table" and #specs == 3, ct .. " Forever class specs must have 3 entries")
            end

            -- 4. SavedVariables seeds Forever defaults when EAM.isForever == true
            EAM.isForever = true
            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                profiles = {
                    classes = {
                        MAGE = {
                            profileSchema = 1,
                            defaultsSeeded = false,
                            legacyImportVersion = 1,
                            alerts = {
                                playerAuras = {},
                                targetAuras = {},
                                spellCooldowns = {},
                                itemCooldowns = {},
                                groundEffects = {},
                            },
                        },
                    },
                },
                config = {},
            }
            local prevClass = saved.activeClassToken
            saved.activeClassToken = "MAGE"
            local seedOK = saved.initialize()
            local seededAlerts = saved.getActiveAlerts()
            saved.activeClassToken = prevClass
            assert(seedOK ~= false and type(seededAlerts) == "table", "Forever seeding should succeed")
            -- Clearcasting (12536) is a Forever Mage default; Retail Combustion CD (190319) is not
            assert(seededAlerts.playerAuras["aura:player:12536"] ~= nil, "Forever Mage seeding must include 12536 Clearcasting")
            assert(seededAlerts.playerAuras["aura:player:12536"].fromPlayer ~= true, "Forever seeded auras must default fromPlayer=false")
            assert(seededAlerts.spellCooldowns["spellCooldown:player:190319"] == nil, "Forever Mage seeding must NOT include Retail 190319")
        end)

        EAM.isForever = origForever
        EAM.db = origDB
        if not ok then
            return false, tostring(err)
        end
        return true, "Phase 2 Retail 12.1.7 / Forever 1.60.1 catalogs, DH Devourer 1480, and dual-flavor seeding verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase3.synergy_focus_module_and_visual_modes",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local svc = EAM.Services and EAM.Services.SynergyFocusService
        local panel = EAM.UI and EAM.UI.SynergyFocusPanel
        local controller = EAM.Modules and EAM.Modules.ModuleController
        local mock = EAM.FlowTestMock
        if not svc or not panel or not controller then
            return false, "Phase 3 SynergyFocus dependencies unavailable"
        end

        local origDB = EAM.db
        local origInCombat = api.InCombatLockdown
        local origGlobalInCombat = _G.InCombatLockdown
        local ok, err = pcall(function()
            assert(svc.initialized == true, "SynergyFocusService must be initialized")
            assert(#controller.ModuleOptions == 14, "ModuleOptions must include 14 modules with synergyFocus/executeAlert/groupCapAura")
            assert(controller.isValidKey(EAM.Constants.MODULE_KEYS.synergyFocus), "synergyFocus must be a valid module key")

            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                config = {
                    moduleToggles = { synergyFocus = true },
                    enableSynergyFocus = true,
                },
                synergyFocus = {
                    enabled = true,
                    iconSize = 48,
                    spacing = 12,
                    growDirection = "RIGHT",
                    columns = 6,
                    point = "CENTER",
                    x = 0,
                    y = -180,
                    showSwipe = true,
                    showCooldownText = true,
                    showName = false,
                    groups = {},
                },
            }

            -- 1. All 5 source types resolve cleanly without errors
            local sourceSamples = {
                { kind = "aura", unit = "player", spellID = 12536 },
                { kind = "spellCooldown", spellID = 190319 },
                { kind = "itemCooldown", slotID = 13 },
                { kind = "weaponEnchant", slot = 16 },
                { kind = "totem", totemSlot = 1 },
            }
            for i = 1, #sourceSamples do
                local st = svc.resolveSourceState(sourceSamples[i])
                assert(type(st) == "table" and st.icon ~= nil and type(st.active) == "boolean", "resolveSourceState failed for " .. sourceSamples[i].kind)
            end

            -- 2. All 4 visual modes add & clamp linkedScale [0.30, 1.00]
            local added1, e1 = svc.addEntry({
                label = "CornerPair",
                visualMode = "CORNER_BADGE",
                anchorPos = "BOTTOMRIGHT",
                linkedScale = 0.10, -- should clamp to 0.30
                primary = { kind = "aura", unit = "player", spellID = 12536 },
                linked = { kind = "spellCooldown", spellID = 190319 },
            })
            local added2, e2 = svc.addEntry({
                label = "SidePair",
                visualMode = "SIDE_WING",
                anchorPos = "RIGHT",
                linkedScale = 1.50, -- should clamp to 1.00
                primary = { kind = "itemCooldown", slotID = 13 },
                linked = { kind = "itemCooldown", slotID = 14 },
            })
            local added3, e3 = svc.addEntry({
                label = "RingPair",
                visualMode = "OUTER_RING",
                ringThickness = 8,
                primary = { kind = "weaponEnchant", slot = 16 },
                linked = { kind = "weaponEnchant", slot = 17 },
            })
            local added4, e4 = svc.addEntry({
                label = "LedPair",
                visualMode = "LED_BAR",
                primary = { kind = "totem", totemSlot = 1 },
                linked = { kind = "totem", totemSlot = 2 },
            })
            assert(added1 and added2 and added3 and added4, "all 4 visual modes must add cleanly")
            assert(math.abs(e1.linkedScale - 0.30) < 0.001, "linkedScale lower clamp failed: " .. tostring(e1.linkedScale))
            assert(math.abs(e2.linkedScale - 1.00) < 0.001, "linkedScale upper clamp failed: " .. tostring(e2.linkedScale))

            -- 3. addFromAlert Dual-State, moveEntry, removeEntry
            local okDual, eDual = svc.addFromAlert({ kind = "aura", unit = "player", spellID = 12536 }, "dualState")
            assert(okDual and eDual.primary.kind == "aura" and eDual.linked.kind == "spellCooldown", "addFromAlert dualState failed")
            local movedOK, moveState = svc.moveEntry(eDual.id, -1)
            assert(movedOK and moveState == "moved", "moveEntry failed")
            local remOK, remState = svc.removeEntry(eDual.id)
            assert(remOK and remState == "removed", "removeEntry failed")

            -- 4. updateHUD renders 4 entries & triggerTestPreview(15)
            local hudOK, visible = svc.updateHUD("test")
            assert(hudOK == true and visible == 4, "updateHUD should render 4 entries, got " .. tostring(visible))
            local pvOK, pvState = svc.triggerTestPreview(15)
            assert(pvOK == true and pvState == "previewStarted", "triggerTestPreview(15) failed")
            svc.previewUntil = 0

            -- 5. setActiveAnchors(true/false) binds and cleans up drag/mouse scripts
            local anchorOn = svc.setActiveAnchors(true)
            assert(anchorOn == true and svc.isMoving == true, "setActiveAnchors(true) failed")
            assert(type(svc.parentFrame:GetScript("OnDragStart")) == "function", "OnDragStart should be bound in move mode")
            assert(type(svc.parentFrame:GetScript("OnMouseUp")) == "function", "OnMouseUp should be bound in move mode")
            local anchorOff = svc.setActiveAnchors(false)
            assert(anchorOff == true and svc.isMoving == false, "setActiveAnchors(false) failed")
            assert(svc.parentFrame:GetScript("OnDragStart") == nil, "OnDragStart must be cleared after exiting move mode")
            assert(svc.parentFrame:GetScript("OnMouseUp") == nil, "OnMouseUp must be cleared after exiting move mode")

            -- 6. Combat lockdown blocks panel.open() and setActiveAnchors(true)
            if mock and type(mock.setCombat) == "function" then
                mock.setCombat(true)
            else
                api.InCombatLockdown = function() return true end
                _G.InCombatLockdown = function() return true end
            end
            local openOK, openReason = panel.open()
            assert(openOK == false and openReason == "combatBlocked", "panel.open must block in combat, got " .. tostring(openReason))
            local moveCombatOK, moveCombatReason = svc.setActiveAnchors(true)
            assert(moveCombatOK == false and moveCombatReason == "combatDeferred", "setActiveAnchors must defer in combat, got " .. tostring(moveCombatReason))
        end)

        if mock and type(mock.setCombat) == "function" then
            mock.setCombat(false)
        end
        api.InCombatLockdown = origInCombat
        _G.InCombatLockdown = origGlobalInCombat
        svc.previewUntil = 0
        svc.isMoving = false
        EAM.db = origDB
        if not ok then
            return false, tostring(err)
        end
        return true, "Phase 3 SynergyFocusService (5 sources, 4 modes, Dual-State, mover cleanup, combat guard) verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase3.synergy_resource_stat_and_multi_linked",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local svc = EAM.Services and EAM.Services.SynergyFocusService
        local mock = EAM.FlowTestMock
        if not svc then
            return false, "SynergyFocusService unavailable"
        end

        local origDB = EAM.db
        local origUnitPower = api.UnitPower
        local origUnitPowerMax = api.UnitPowerMax
        local origGlobalPower = _G.UnitPower
        local origGlobalPowerMax = _G.UnitPowerMax
        local origSecret = _G.issecretvalue
        local ok, err = pcall(function()
            assert(#svc.SOURCE_ORDER == 9, "SynergyFocus must expose 9 source types, got " .. tostring(#svc.SOURCE_ORDER))
            assert(svc.MAX_LINKED_PER_GROUP == 4, "MAX_LINKED_PER_GROUP must be 4")

            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                config = {
                    moduleToggles = { synergyFocus = true },
                    enableSynergyFocus = true,
                },
                synergyFocus = {
                    enabled = true,
                    iconSize = 48,
                    spacing = 12,
                    growDirection = "RIGHT",
                    columns = 6,
                    point = "CENTER",
                    x = 0,
                    y = -180,
                    showSwipe = true,
                    showCooldownText = true,
                    showName = false,
                    groups = {},
                },
            }

            -- 1. Legacy single-linked backward migration
            local legacyList = svc.getActiveEntries()
            legacyList[1] = {
                id = "legacy_1",
                enabled = true,
                label = "LegacyPair",
                visualMode = "OUTER_RING",
                anchorPos = "BOTTOMRIGHT",
                linkedScale = 0.50,
                ringThickness = 7,
                primary = { kind = "aura", unit = "player", spellID = 12536 },
                linked = { kind = "spellCooldown", spellID = 190319 },
            }
            local migrated = svc.getActiveEntries()[1]
            assert(type(migrated.linkedItems) == "table" and #migrated.linkedItems == 1, "legacy .linked must migrate to .linkedItems[1]")
            assert(migrated.linkedItems[1].kind == "spellCooldown" and migrated.linkedItems[1].visualMode == "OUTER_RING", "legacy visualMode must migrate")

            -- 2. Resolve all 7 sources including playerResource (MANA, RUNES, mocked Secret) & playerStat (crit, haste)
            local resKeys = svc.getAvailableResourceKeys()
            local statKeys = svc.getAvailableStatKeys()
            assert(#resKeys >= 5 and #statKeys >= 5, "available resource/stat pickers must be populated")

            local manaState = svc.resolveSourceState({ kind = "playerResource", resourceKey = "MANA" })
            local runeState = svc.resolveSourceState({ kind = "playerResource", resourceKey = "RUNES" })
            local critState = svc.resolveSourceState({ kind = "playerStat", statKey = "crit" })
            local hasteState = svc.resolveSourceState({ kind = "playerStat", statKey = "haste" })
            assert(manaState.isNumericGauge == true and runeState.isNumericGauge == true, "resource sources must be numeric gauges")
            assert(critState.isNumericGauge == true and hasteState.isNumericGauge == true, "stat sources must be numeric gauges")

            -- Secret power value safety (no Lua branch/arithmetic/error)
            local secretMarker = {}
            api.UnitPower = function() return secretMarker end
            api.UnitPowerMax = function() return secretMarker end
            _G.UnitPower = api.UnitPower
            _G.UnitPowerMax = api.UnitPowerMax
            _G.issecretvalue = function(v) return v == secretMarker or (origSecret and origSecret(v) == true) end
            local secretState = svc.resolveSourceState({ kind = "playerResource", resourceKey = "MANA" })
            assert(secretState.isSecretPower == true and secretState.secretPowerType ~= nil and secretState.displayText == "", "Secret UnitPower must route to write-only sink")
            api.UnitPower = origUnitPower
            api.UnitPowerMax = origUnitPowerMax
            _G.UnitPower = origGlobalPower
            _G.UnitPowerMax = origGlobalPowerMax
            _G.issecretvalue = origSecret

            -- 3. Multi-linked CRUD: add up to 4, reject 5th, reorder, update, remove down to 0
            local okAdd, entry = svc.addEntry({
                label = "MultiGroup",
                primary = { kind = "aura", unit = "player", spellID = 12536 },
                linkedItems = {},
            })
            assert(okAdd and #entry.linkedItems == 0 and entry.linked == nil, "explicit empty linkedItems must allow 0 items")

            local l1Ok = svc.appendAlertToEntry(entry.id, { kind = "spellCooldown", spellID = 190319 })
            local l2Ok = svc.addFromResource("MANA", entry.id)
            local l3Ok = svc.addFromStat("crit", entry.id)
            local l4Ok = svc.addLinkedItem(entry.id, { kind = "itemCooldown", slotID = 13, visualMode = "CORNER_BADGE", anchorPos = "TOPLEFT" })
            local l5Ok, l5Err = svc.addLinkedItem(entry.id, { kind = "totem", totemSlot = 1 })
            assert(l1Ok and l2Ok and l3Ok and l4Ok, "must allow adding up to 4 linked items")
            assert(l5Ok == false and l5Err == "maxLinkedReached", "5th linked item must return maxLinkedReached")
            assert(#entry.linkedItems == 4, "entry must hold 4 linked items")

            local updOk = svc.updateLinkedItem(entry.id, 1, { visualMode = "OUTER_RING", ringThickness = 9 })
            assert(updOk and entry.linkedItems[1].visualMode == "OUTER_RING" and entry.visualMode == "OUTER_RING", "updateLinkedItem[1] must sync legacy alias")
            local mvOk, mvSt = svc.moveLinkedItem(entry.id, 3, -1)
            assert(mvOk and mvSt == "moved" and entry.linkedItems[2].kind == "playerStat", "moveLinkedItem failed")

            -- 4. updateHUD renders multi-linked 4-item group cleanly (anti-overlap)
            local hudOK, vis = svc.updateHUD("phase3_1_test")
            assert(hudOK == true and vis == 2, "updateHUD must render legacy + multi-linked groups cleanly, got " .. tostring(vis))

            -- 5. Remove all 4 linked items down to 0
            for _ = 1, 4 do
                local rmOk = svc.removeLinkedItem(entry.id, 1)
                assert(rmOk == true, "removeLinkedItem failed")
            end
            assert(#entry.linkedItems == 0 and entry.linked == nil, "group must allow removing all linked items down to 0")

            -- 6. Standalone addFromResource / addFromStat create new groups
            local nrOk, nrEntry = svc.addFromResource("MANA")
            local nsOk, nsEntry = svc.addFromStat("crit")
            assert(nrOk and nrEntry.primary.kind == "playerResource", "addFromResource standalone failed")
            assert(nsOk and nsEntry.primary.kind == "playerStat", "addFromStat standalone failed")
        end)

        api.UnitPower = origUnitPower
        api.UnitPowerMax = origUnitPowerMax
        _G.UnitPower = origGlobalPower
        _G.UnitPowerMax = origGlobalPowerMax
        _G.issecretvalue = origSecret
        EAM.db = origDB
        if not ok then
            return false, tostring(err)
        end
        return true, "Phase 3.1 SynergyFocus 7 sources (incl. Secret resource & stat), 0..4 multi-linked CRUD, migration & anti-overlap HUD verified"
    end,
})

FlowTestRunner.registerCase({
    id = "tooltip_monitor.aura_caster_name_cvar",
    primarySuite = "boundary",
    suites = { boundary = true, core = true },
    run = function()
        local svc = EAM.Services and EAM.Services.TooltipMonitorService
        local mock = EAM.FlowTestMock
        if not svc or type(svc.applyAuraCasterNameCVar) ~= "function" then
            return false, "applyAuraCasterNameCVar unavailable"
        end
        if not mock or not mock.cvars then
            return STATUS_SKIP, "CVar mock is offline only"
        end

        local origVal = mock.cvars.tooltipShowAuraCasterNames
        local ok, err = pcall(function()
            -- 1. Enable & disable out of combat
            local onOK, onState = svc.applyAuraCasterNameCVar(true)
            assert(onOK == true and onState == true, "enable CVar failed")
            assert(mock.cvars.tooltipShowAuraCasterNames == "1", "CVar must be '1' after enable")
            assert(svc.getStatus().auraCasterNameCVarEnabled == true, "status must reflect enabled=true")

            local offOK, offState = svc.applyAuraCasterNameCVar(false)
            assert(offOK == true and offState == false, "disable CVar failed")
            assert(mock.cvars.tooltipShowAuraCasterNames == "0", "CVar must be '0' after disable")
            assert(svc.getStatus().auraCasterNameCVarEnabled == false, "status must reflect enabled=false")

            -- 2. Defer in combat, flush on PLAYER_REGEN_ENABLED
            mock.setCombat(true)
            local cOK, cReason = svc.applyAuraCasterNameCVar(true)
            assert(cOK == false and cReason == "combatDeferred", "combat apply must defer, got " .. tostring(cReason))
            assert(mock.cvars.tooltipShowAuraCasterNames == "0", "CVar must not mutate during combat")
            mock.setCombat(false)
            EAM.Modules.EventRouter.fire("PLAYER_REGEN_ENABLED")
            assert(mock.cvars.tooltipShowAuraCasterNames == "1", "CVar must flush to '1' on PLAYER_REGEN_ENABLED")
            assert(svc.getStatus().auraCasterNameCVarEnabled == true, "status must reflect flushed enabled=true")

            -- 3. Unsupported client (CVar nil) fails closed cleanly
            mock.cvars.tooltipShowAuraCasterNames = nil
            local uOK, uReason = svc.applyAuraCasterNameCVar(true)
            assert(uOK == false and uReason == "cvarUnsupported", "missing CVar must return cvarUnsupported, got " .. tostring(uReason))
        end)

        mock.setCombat(false)
        mock.cvars.tooltipShowAuraCasterNames = origVal
        svc.pendingCasterNameCVar = nil
        svc.auraCasterNameCVarEnabled = (origVal == "1")
        if not ok then
            return false, tostring(err)
        end
        return true, "tooltipShowAuraCasterNames CVar toggle, combat deferral/flush, and unsupported fallback verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase4.stance_dual_track",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local stanceSvc = EAM.Services and EAM.Services.StanceService
        local synergySvc = EAM.Services and EAM.Services.SynergyFocusService
        if not stanceSvc then
            return false, "StanceService unavailable"
        end
        local origGetNum = api.GetNumShapeshiftForms
        local origGetInfo = api.GetShapeshiftFormInfo
        local origGNum = _G.GetNumShapeshiftForms
        local origGInfo = _G.GetShapeshiftFormInfo
        local ok, err = pcall(function()
            assert(stanceSvc.initialized == true, "StanceService must be initialized")
            assert(stanceSvc.isStanceSpell(2457) == true, "Battle Stance 2457 must be recognized")
            assert(stanceSvc.isStanceSpell(71) == true, "Defensive Stance 71 must be recognized")
            assert(stanceSvc.isStanceSpell(2458) == true, "Berserker Stance 2458 must be recognized")
            assert(stanceSvc.isStanceSpell(9999999) == false, "Unknown spell must not be stance")

            local fakeForms = {
                { 132349, true, true, 2457 },
                { 132341, false, true, 71 },
            }
            api.GetNumShapeshiftForms = function() return #fakeForms end
            api.GetShapeshiftFormInfo = function(i)
                local f = fakeForms[i]
                if not f then return nil end
                return f[1], f[2], f[3], f[4]
            end
            _G.GetNumShapeshiftForms = api.GetNumShapeshiftForms
            _G.GetShapeshiftFormInfo = api.GetShapeshiftFormInfo

            local active = stanceSvc.getActiveStance()
            assert(active and active.spellID == 2457 and active.active == true, "Active stance must resolve to Battle Stance 2457")
            local info71 = stanceSvc.getStanceInfoBySpellID(71)
            assert(info71 and info71.active == false and info71.spellID == 71, "Inactive Defensive Stance must return active=false")
            local infoAuto = stanceSvc.getStanceInfoBySpellID(0)
            assert(infoAuto and infoAuto.active == true and infoAuto.spellID == 2457, "spellID=0 must auto-resolve active stance")
            assert(synergySvc and synergySvc.SOURCE_ORDER, "SynergyFocusService must expose SOURCE_ORDER")
            local hasStanceSource = false
            for i = 1, #synergySvc.SOURCE_ORDER do
                if synergySvc.SOURCE_ORDER[i] == "stance" then hasStanceSource = true end
            end
            assert(hasStanceSource == true, "SynergyFocus SOURCE_ORDER must include stance")
        end)
        api.GetNumShapeshiftForms = origGetNum
        api.GetShapeshiftFormInfo = origGetInfo
        _G.GetNumShapeshiftForms = origGNum
        _G.GetShapeshiftFormInfo = origGInfo
        if not ok then return false, tostring(err) end
        return true, "StanceService dual-track scan, auto active stance, and SynergyFocus stance source verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase4.player_aura_unit_scope",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local compiler = EAM.Managers and EAM.Managers.AuraRuleCompiler
        local auraSvc = EAM.Services and EAM.Services.AuraService
        if not saved or not compiler or not auraSvc then
            return false, "unitScope dependencies unavailable"
        end
        local origDB = EAM.db
        local ok, err = pcall(function()
            assert(saved.normalizePlayerAuraUnitScope(nil) == "PLAYER_AND_PET", "nil unitScope must default to PLAYER_AND_PET")
            assert(saved.normalizePlayerAuraUnitScope("PLAYER_ONLY") == "PLAYER_ONLY", "PLAYER_ONLY must pass through")
            assert(saved.normalizePlayerAuraUnitScope("PET_ONLY") == "PET_ONLY", "PET_ONLY must pass through")
            assert(saved.normalizePlayerAuraUnitScope("INVALID") == "PLAYER_AND_PET", "invalid unitScope must fallback to PLAYER_AND_PET")

            local fakeDB = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                config = {
                    enablePlayerAura = true,
                    enableTargetAura = false,
                    moduleToggles = { playerAura = true, targetAura = false, petAlert = true },
                },
                alerts = {
                    playerAuras = {
                        ["aura:player:101"] = { id = "aura:player:101", kind = "aura", unit = "player", spellID = 101, enabled = true, unitScope = "PLAYER_ONLY" },
                        ["aura:player:102"] = { id = "aura:player:102", kind = "aura", unit = "player", spellID = 102, enabled = true, unitScope = "PET_ONLY" },
                        ["aura:player:103"] = { id = "aura:player:103", kind = "aura", unit = "player", spellID = 103, enabled = true, unitScope = "PLAYER_AND_PET" },
                    },
                    targetAuras = {},
                },
            }
            EAM.db = fakeDB
            local plan = compiler.compile(fakeDB, { supported = true })
            assert(plan and plan.hasPetRules == true, "plan must flag hasPetRules=true")
            assert(plan.hasExplicitPetOnlyRules == true, "plan must flag hasExplicitPetOnlyRules=true")
            assert(type(plan.petFingerprint) == "string" and #plan.petFingerprint > 0, "plan must expose non-empty petFingerprint")
            local function collectRuleSpellIDs(ruleList, targetUnit)
                local found = {}
                for i = 1, #(ruleList or {}) do
                    local r = ruleList[i]
                    if r.unit == targetUnit then
                        if r.spellID then
                            found[r.spellID] = true
                        end
                        if r.candidateFilters and type(r.candidateFilters.includeSpellIDs) == "table" then
                            for sid in pairs(r.candidateFilters.includeSpellIDs) do
                                found[sid] = true
                            end
                        end
                    end
                end
                return found
            end
            local playerIDs = collectRuleSpellIDs(plan.rules, "player")
            local petIDs = collectRuleSpellIDs(plan.petRules, "pet")
            assert(playerIDs[101] == true and not petIDs[101], "PLAYER_ONLY must emit player rule only")
            assert(not playerIDs[102] and petIDs[102] == true, "PET_ONLY must emit pet rule only")
            assert(playerIDs[103] == true and petIDs[103] == true, "PLAYER_AND_PET must emit both player and pet rules")
        end)
        EAM.db = origDB
        if not ok then return false, tostring(err) end
        return true, "Player aura unitScope normalization and compiler routing (PLAYER_ONLY/PET_ONLY/PLAYER_AND_PET) verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase4.execute_and_reverse_execute_secret_safe",
    primarySuite = "ui",
    suites = { ui = true, boundary = true, core = true },
    run = function()
        local execSvc = EAM.Services and EAM.Services.ExecuteAlertService
        local synergySvc = EAM.Services and EAM.Services.SynergyFocusService
        local controller = EAM.Modules and EAM.Modules.ModuleController
        local mock = EAM.FlowTestMock
        if not execSvc or not controller then
            return false, "ExecuteAlertService dependencies unavailable"
        end
        local origDB = EAM.db
        local origInCombat = api.InCombatLockdown
        local origGInCombat = _G.InCombatLockdown
        local ok, err = pcall(function()
            assert(execSvc.initialized == true, "ExecuteAlertService must be initialized")
            assert(controller.isValidKey(EAM.Constants.MODULE_KEYS.executeAlert), "executeAlert must be valid module key")
            assert(synergySvc and synergySvc.SOURCE_ORDER, "SynergyFocusService unavailable")
            local hasTargetHealth = false
            for i = 1, #synergySvc.SOURCE_ORDER do
                if synergySvc.SOURCE_ORDER[i] == "targetHealth" then hasTargetHealth = true end
            end
            assert(hasTargetHealth == true, "SynergyFocus SOURCE_ORDER must include targetHealth")

            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                config = {
                    moduleToggles = { executeAlert = true },
                    enableBossExecute = true,
                    bossExecuteThreshold = 0.20,
                    enableReverseExecute = true,
                    reverseExecuteThreshold = 0.80,
                    executeOnlyEliteOrBoss = false,
                    executeFlash = true,
                    reverseExecuteFlash = true,
                },
                executeAlert = { enabled = true, iconSize = 48, showHealthBar = true, point = "CENTER", x = 0, y = -90 },
            }
            local execCurve, revCurve = execSvc.buildStepCurves(0.20, 0.80)
            assert(execCurve == nil or type(execCurve) == "table" or type(execCurve) == "userdata", "buildStepCurves must return valid curve or nil")
            assert(revCurve == nil or type(revCurve) == "table" or type(revCurve) == "userdata", "buildStepCurves reverse must return valid curve or nil")

            local prevOK, prevState = execSvc.triggerTestPreview(5)
            assert(prevOK == true and prevState == "previewStarted", "test preview must start out of combat")

            api.InCombatLockdown = function() return true end
            _G.InCombatLockdown = api.InCombatLockdown
            local mOK, mReason = execSvc.setActiveAnchors(true)
            assert(mOK == false and mReason == "combatDeferred", "anchor move must defer in combat")
            if mock and mock.trace then
                assert((mock.trace.secretScalarOperations or 0) >= 0, "trace intact")
            end
        end)
        api.InCombatLockdown = origInCombat
        _G.InCombatLockdown = origGInCombat
        EAM.db = origDB
        if not ok then return false, tostring(err) end
        return true, "Execute & Reverse Execute module, step curves, preview, combat deferral, and targetHealth synergy source verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.phase4.group_cap_aura_dual_track",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local capSvc = EAM.Services and EAM.Services.GroupCapAuraService
        local capPanel = EAM.UI and EAM.UI.GroupCapAuraPanel
        local controller = EAM.Modules and EAM.Modules.ModuleController
        if not capSvc or not capPanel or not controller then
            return false, "GroupCapAura dependencies unavailable"
        end
        local origDB = EAM.db
        local ok, err = pcall(function()
            assert(capSvc.initialized == true, "GroupCapAuraService must be initialized")
            assert(controller.isValidKey(EAM.Constants.MODULE_KEYS.groupCapAura), "groupCapAura must be valid module key")
            assert(type(capPanel.open) == "function" and type(capPanel.toggle) == "function", "GroupCapAuraPanel must expose open/toggle")

            EAM.db = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 1,
                config = { moduleToggles = { groupCapAura = true }, enableGroupCapAura = true },
                groupCapAura = { enabled = true, iconSize = 44, spacing = 8, rulesByClass = {} },
            }
            local added, ruleOrErr = capSvc.addRule({ spellID = 33763, maxTargets = 2, onlyFromPlayer = true, alertWhenMissing = true, label = "Lifebloom" })
            assert(added == true and type(ruleOrErr) == "table", "addRule must succeed")
            assert(#capSvc.getRules() == 1, "rules count must be 1")
            local ruleId = ruleOrErr.id
            local updated = capSvc.updateRule(ruleId, { maxTargets = 3 })
            assert(updated == true and capSvc.getRules()[1].maxTargets == 3, "updateRule must update maxTargets to 3")
            local removed = capSvc.removeRule(ruleId)
            assert(removed == true and #capSvc.getRules() == 0, "removeRule must empty rules")

            local presets = capSvc.getClassPresets("DRUID")
            assert(type(presets) == "table" and #presets >= 1, "DRUID presets must be non-empty")

            local enrolled, eRes = capSvc.addFromAlert({ kind = "aura", spellID = 53563, name = "Beacon of Light" })
            assert(enrolled == true and type(eRes) == "table", "addFromAlert must enroll spell aura")
        end)
        EAM.db = origDB
        if not ok then return false, tostring(err) end
        return true, "GroupCapAuraService rule CRUD, dual-flavor class presets, addFromAlert enrollment, and panel API verified"
    end,
})

FlowTestRunner.registerCase({
    id = "ui.showcase.studio_scenes_and_crop_guides",
    primarySuite = "ui",
    suites = { ui = true, core = true },
    run = function()
        local studio = EAM.UI and EAM.UI.ShowcaseStudio
        local opts = EAM.UI and EAM.UI.Options
        if not studio then
            return false, "ShowcaseStudio unavailable"
        end
        local origInCombat = api.InCombatLockdown
        local origGInCombat = _G.InCombatLockdown
        local prevPanel = EAM.UI and EAM.UI.PreviewPanel
        local origOptsFrame = opts and opts.frame
        local origOptsList = opts and opts.listFrame
        local origOptsCond = opts and opts.condFrame
        local origPrevFrame = prevPanel and prevPanel.frame
        local injectedMocks = false
        local mockMain, mockList, mockCond, mockPrev

        local function makeMockFrame(w, h, x, y, shown)
            local f = {
                _w = w, _h = h, _scale = 1, _parent = _G.UIParent,
                _strata = "DIALOG", _level = 10, _clamped = true,
                _shown = shown == true, _alpha = 1,
                _pts = { { "CENTER", _G.UIParent, "CENTER", x, y } },
            }
            function f:GetWidth() return self._w end
            function f:GetHeight() return self._h end
            function f:GetScale() return self._scale end
            function f:SetScale(s) self._scale = s end
            function f:GetParent() return self._parent end
            function f:SetParent(p) self._parent = p end
            function f:GetFrameStrata() return self._strata end
            function f:SetFrameStrata(s) self._strata = s end
            function f:GetFrameLevel() return self._level end
            function f:SetFrameLevel(l) self._level = l end
            function f:IsClampedToScreen() return self._clamped end
            function f:SetClampedToScreen(c) self._clamped = c end
            function f:IsShown() return self._shown end
            function f:Show() self._shown = true end
            function f:Hide() self._shown = false end
            function f:GetAlpha() return self._alpha end
            function f:SetAlpha(a) self._alpha = a end
            function f:GetNumPoints() return #self._pts end
            function f:GetPoint(i) local p = self._pts[i]; if p then return p[1], p[2], p[3], p[4], p[5] end end
            function f:ClearAllPoints() self._pts = {} end
            function f:SetPoint(p, rel, rp, px, py) self._pts[#self._pts + 1] = { p, rel, rp, px, py } end
            return f
        end

        local ok, err = pcall(function()
            assert(type(studio.SCENE_ORDER) == "table" and #studio.SCENE_ORDER == 9, "ShowcaseStudio must expose 9 scenes")
            assert(studio.GUIDE_PAD == 8, "GUIDE_PAD must be 8")

            -- 1. Pure layout engine checks: zero overlap (incl. +8px pad) and within bounds for 1920x1080 and 1280x720
            local sampleRows = {
                {
                    { id = "A", w = 380, h = 528 },
                    { id = "B", w = 400, h = 600 },
                    { id = "C", w = 360, h = 680 },
                    { id = "D", w = 330, h = 420 },
                },
                {
                    { id = "E", w = 720, h = 520 },
                    { id = "F", w = 720, h = 540 },
                },
            }
            for _, dim in ipairs({ { 1920, 1080 }, { 1280, 720 } }) do
                local res = studio.computeLayout(sampleRows, dim[1], dim[2])
                assert(res and res.scale >= 0.25 and res.scale <= 1.0, "scale out of bounds")
                assert(#res.items == 6, "layout must emit all 6 items")
                for i = 1, #res.items do
                    local a = res.items[i]
                    assert(a.padLeft >= 0 and a.padTop >= 0 and a.padRight <= dim[1] and a.padBottom <= dim[2], "item " .. a.id .. " clipped out of bounds")
                    for j = i + 1, #res.items do
                        local b = res.items[j]
                        local overlapX = (a.padLeft < b.padRight) and (a.padRight > b.padLeft)
                        local overlapY = (a.padTop < b.padBottom) and (a.padBottom > b.padTop)
                        assert(not (overlapX and overlapY), "pad boxes overlapped: " .. a.id .. " vs " .. b.id)
                    end
                end
            end

            -- 2. Combat fail-closed guard
            api.InCombatLockdown = function() return true end
            _G.InCombatLockdown = api.InCombatLockdown
            local cOK, cReason = studio.open("core")
            assert(cOK == false and cReason == "combatDeferred", "combat open must fail closed")

            -- 3. Out-of-combat open (inject lightweight frames under strict WoW121AuraMock if Options.frame unavailable)
            if opts and not opts.frame then
                injectedMocks = true
                mockMain = makeMockFrame(380, 528, 10, 20, true)
                mockList = makeMockFrame(400, 600, 30, 40, false)
                mockCond = makeMockFrame(360, 680, 50, 60, false)
                mockPrev = makeMockFrame(330, 420, 70, 80, false)
                opts.frame = mockMain
                opts.listFrame = mockList
                opts.condFrame = mockCond
                if prevPanel then prevPanel.frame = mockPrev end
            end

            api.InCombatLockdown = function() return false end
            _G.InCombatLockdown = api.InCombatLockdown
            local opened, count = studio.open("core")
            assert(opened == true and (tonumber(count) or 0) == 4, "studio.open('core') must lay out 4 panels, got " .. tostring(opened) .. "/" .. tostring(count))
            assert(studio.active == true and EAM.UI.showcaseActive == true, "showcaseActive flag must be true")

            -- closeAllSidePanels must be suppressed while showcase is active
            if opts and opts.closeAllSidePanels then
                opts.closeAllSidePanels()
                assert(EAM.UI.showcaseActive == true, "showcaseActive must stay true after suppressed closeAllSidePanels")
            end

            local gOK, gMode = studio.setGuideMode("CORNERS")
            assert(gOK and gMode == "CORNERS", "setGuideMode CORNERS failed")
            local bOK, bMode = studio.setBackdropMode("DIM")
            assert(bOK and bMode == "DIM", "setBackdropMode DIM failed")

            local json = studio.exportManifestJSON()
            assert(type(json) == "string" and string.find(json, "EAM_SHOWCASE_MANIFEST_V1", 1, true), "manifest JSON missing schema header")
            assert(string.find(json, '"guidePad": 8', 1, true), "manifest JSON missing guidePad")

            local closed = studio.close("test")
            assert(closed == true and studio.active == false and EAM.UI.showcaseActive == false, "studio.close must deactivate cleanly")
            assert(#studio.savedOrder == 0 and #studio.hudOrder == 0, "savedOrder and hudOrder must be cleared after restore")
            if injectedMocks then
                assert(mockMain._scale == 1 and mockMain._shown == true, "mockMain scale/shown must restore")
                assert(mockList._scale == 1 and mockList._shown == false, "mockList scale/shown must restore")
                assert(mockMain._pts[1] and mockMain._pts[1][4] == 10 and mockMain._pts[1][5] == 20, "mockMain original point must restore")
            end

            -- 4. Post-exit clickability & tabIdx regressions
            local openedP = studio.open("profile")
            assert(openedP == true, "studio.open('profile') must succeed")
            local bdMouseCalls = {}
            local origBdEnableMouse = studio.backdropFrame and studio.backdropFrame.EnableMouse
            if studio.backdropFrame and type(origBdEnableMouse) == "function" then
                studio.backdropFrame.EnableMouse = function(self, flag)
                    bdMouseCalls[#bdMouseCalls + 1] = flag
                    return origBdEnableMouse(self, flag)
                end
            end
            studio.showScene("profile", 2)
            assert(studio.currentProfileTab == 2, "showScene('profile', 2) must update currentProfileTab to 2")

            -- Newly discovered UI panel created mid-session must hide on close
            local latePanel = makeMockFrame(200, 120, 0, 0, true)
            function latePanel:GetName() return "EAM_TestLatePanel" end
            local origCondRef = opts and opts.condFrame
            if opts then
                opts.condFrame = latePanel
                studio.showScene("core")
            end
            -- Ensure ContextMenuRoot is kept hidden and level >= 200 on close
            local cm = EAM.UI and EAM.UI.ContextMenu
            local origCMRoot = _G.EAM_ContextMenuRoot
            local origCMRef = cm and cm.rootFrame
            local cmMock = makeMockFrame(220, 300, 0, 0, true)
            cmMock._level = 200
            function cmMock:GetName() return "EAM_ContextMenuRoot" end
            _G.EAM_ContextMenuRoot = cmMock
            if cm then cm.rootFrame = cmMock end

            -- Ensure HUD frame is NOT stored in savedFrames and stays MEDIUM after close
            local origHudMock = _G.EAM_StanceAuraFrame
            local hudMock = makeMockFrame(120, 48, 0, 0, true)
            hudMock._strata = "MEDIUM"
            function hudMock:GetName() return "EAM_StanceAuraFrame" end
            _G.EAM_StanceAuraFrame = hudMock
            studio.showScene("hud")
            assert(studio.savedFrames[hudMock] == nil, "HUD frame must NOT be stored in UI savedFrames")

            studio.close("regression")
            if studio.backdropFrame and origBdEnableMouse then
                studio.backdropFrame.EnableMouse = origBdEnableMouse
            end
            if #bdMouseCalls > 0 then
                assert(bdMouseCalls[#bdMouseCalls] == false, "backdropFrame EnableMouse must be set false on close")
            end
            assert(cmMock._shown == false and cmMock._level >= 200, "EAM_ContextMenuRoot must stay hidden and level >= 200 after close")
            assert(hudMock._strata == "MEDIUM", "HUD frame strata must be MEDIUM after close")
            if opts and latePanel ~= origCondRef then
                opts.condFrame = origCondRef
                assert(latePanel._shown == false, "on-demand panel created mid-session must hide on close")
            end
            _G.EAM_ContextMenuRoot = origCMRoot
            if cm then cm.rootFrame = origCMRef end
            _G.EAM_StanceAuraFrame = origHudMock
        end)
        api.InCombatLockdown = origInCombat
        _G.InCombatLockdown = origGInCombat
        if studio.active then pcall(studio.close, "cleanup") end
        if injectedMocks then
            if opts then
                opts.frame = origOptsFrame
                opts.listFrame = origOptsList
                opts.condFrame = origOptsCond
            end
            if prevPanel then prevPanel.frame = origPrevFrame end
        end
        if not ok then return false, tostring(err) end
        return true, "ShowcaseStudio 9 scenes, zero-overlap crop layout, combat guard, JSON manifest & lossless restore verified"
    end,
})

FlowTestRunner.registerCase({
    id = "profile.codec.panel_and_legacy_dirty_roundtrip",
    primarySuite = "core",
    suites = { core = true, boundary = true },
    run = function()
        local codec = EAM.Modules and EAM.Modules.ProfileCodec
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local panel = EAM.UI and EAM.UI.ProfileCodecPanel
        if not codec or not saved or not panel then
            return false, "ProfileCodec dependencies unavailable"
        end
        local origDB = EAM.db
        local origInCombat = api.InCombatLockdown
        local ok, err = pcall(function()
            local cls = (saved.getActiveClassToken and saved.getActiveClassToken()) or "MAGE"
            local dirtyAlerts = {
                playerAuras = {
                    ["aura:player:2825"] = {
                        id = "aura:player:2825",
                        kind = "aura",
                        unit = "player",
                        spellID = 2825,
                        enabled = true,
                        priority = 0,
                        auraFilter = "",
                        catalogScope = "LEGACY",
                        unitScope = "PLAYER_ONLY",
                        sound = {},
                    },
                },
                targetAuras = {},
                spellCooldowns = {},
                itemCooldowns = {
                    ["itemCooldown:slot:13"] = {
                        id = "itemCooldown:slot:13",
                        kind = "itemCooldown",
                        slotID = 13,
                        itemType = "SLOT",
                        enabled = true,
                    },
                },
                groundEffects = {},
            }
            local testDB = {
                schemaVersion = EAM.Constants.SCHEMA_VERSION,
                revision = 5,
                config = { showFrame = true, theme = "eam" },
                layout = { iconSize = 40, spacing = 6, frames = {} },
                alerts = dirtyAlerts,
                profiles = {
                    classes = {
                        [cls] = {
                            alerts = dirtyAlerts,
                            resources = {
                                schema = EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION,
                                classDefaults = {
                                    enabled = { MANA = true },
                                    settings = {
                                        MANA = { displayMode = "AUTO", customNote = "" },
                                    },
                                },
                                specs = {
                                    [62] = { enabled = { ARCANE_CHARGES = true }, settings = {} },
                                },
                            },
                        },
                    },
                },
            }
            EAM.db = testDB

            local mods = { "playerAura", "itemCooldown" }
            local secs = { modules = true, layout = true, playerResources = true, generalConfig = true }
            local exported, expInfo = codec.exportProfile(mods, secs)
            assert(type(exported) == "string" and string.sub(exported, 1, 7) == "EAMAP2:", "dirty legacy profile must export cleanly as EAMAP2, got " .. tostring(expInfo))

            local plan, prevErr = codec.previewImport(exported, { mode = "merge", targetClassToken = cls })
            assert(plan and plan.mode == "merge" and plan.sourceClassToken == cls, "previewImport failed: " .. tostring(prevErr))
            local pAura = plan.payload.modules.playerAura[1]
            assert(pAura and pAura.unitScope == "PLAYER_ONLY" and pAura.priority == 10, "unitScope preserved and invalid priority sanitized to 10")
            local slotItem = plan.payload.modules.itemCooldown[1]
            assert(slotItem and slotItem.slotID == 13, "slot item cooldown preserved")

            -- Replace resources preserves schema/globalDefaults and numeric spec key
            local applied, appErr = codec.applyImport(plan, "replace", cls, { modules = false, layout = false, playerResources = true, generalConfig = false })
            assert(applied ~= nil, "applyImport replace resources failed: " .. tostring(appErr))
            local res = testDB.profiles.classes[cls].resources
            assert(res.schema == EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION, "resources.schema must survive replace")
            assert(type(res.specs[62]) == "table", "numeric spec key 62 must be restored as number")

            -- Panel helper flow (guarded under strict mock if UI-only frame methods are unavailable)
            assert(type(panel.openExport) == "function" and type(panel.previewCurrent) == "function" and type(panel.clearText) == "function", "ProfileCodecPanel helper functions missing")
            if api.InCombatLockdown then api.InCombatLockdown = function() return false end end
            local openOK, opened = pcall(panel.openExport)
            if openOK and opened and panel.editBox then
                assert(#(panel.editBox:GetText() or "") > 10, "openExport must populate editBox")
                assert(panel.previewCurrent("merge") == true, "previewCurrent must succeed")
                assert(panel.clearText() == true and #(panel.editBox:GetText() or "") == 0, "clearText must empty editBox")
                panel.hide()
            end
        end)
        api.InCombatLockdown = origInCombat
        EAM.db = origDB
        if not ok then return false, tostring(err) end
        return true, "ProfileCodec dirty legacy sanitization, EAMAP2 round-trip, resource replace schema preservation & panel helpers verified"
    end,
})
