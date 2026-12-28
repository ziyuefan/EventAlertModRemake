--[[ EAM_FILE_COMMENTARY
Module: Managers/AuraRuleCompiler

責任:
- 將 SavedVariables 中可序列化的 Aura Alert 編譯為穩定 Runtime Rule。
- 只處理設定資料，不讀取 AuraData、不操作 UI、不執行戰鬥中結構修改。

資料邊界:
- Spell ID、unit、filter 與 stable key 只來自 EAM 設定。
- Runtime Frame、DurationObject 與 AuraContainer 絕不可寫回 SavedVariables。
]]

local _, EAM = ...
local Constants = EAM.Constants
local Util = EAM.Util

local AuraRuleCompiler = {}

EAM.Managers = EAM.Managers or {}
EAM.Managers.AuraRuleCompiler = AuraRuleCompiler

local SOUND_ASSETS = {
    ShayBell = 568154,
    FluteRun = 569642,
    Netherwind = 569487,
    PolyMorphCow = 568761,
    RockBiter = 569545,
    YarrrrImpact = 568382,
    BrokenHeart = 568945,
    MillhouseReady = 555336,
    MillhousePyro = 555337,
    SatyrePissed = 559630,
    MortarTeamPissed = 555839,
    ShaolinFootball = "Interface\\AddOns\\EventAlertMod\\Media\\Music\\ShaolinFootball.mp3",
}

local function append(list, value)
    list[#list + 1] = value
end

local function appendLimitation(rule, code)
    append(rule.limitations, code)
end

local function hasLimitation(rule, code)
    local limitations = rule and rule.limitations
    if type(limitations) ~= "table" then
        return false
    end
    for index = 1, #limitations do
        if limitations[index] == code then
            return true
        end
    end
    return false
end

local VALID_ACTIVE_SELF_DEBUFF_MODES = {
    ALL = true,
    TYPED_DISPEL = true,
    PLAYER_DISPELLABLE = true,
    BOSS_OR_PRIORITY = true,
}

local function sanitizeKey(value)
    return (string.gsub(value, "[^%w_]", "_"))
end
local function normalizeDispelMode(value)
    if value == "ALWAYS"
        or value == "HARMFUL"
        or value == "HELPFUL"
        or value == "ANY_DISPEL"
        or value == "NO_DISPEL"
        or value == "STEALABLE"
        or value == "NOT_STEALABLE"
    then
        return value
    end
    return nil
end

local function normalizeStealableFilter(value)
    if value == "STEALABLE" or value == "NOT_STEALABLE" then
        return value
    end
    return nil
end

local function normalizeDispelStyle(value)
    if value == "BORDER"
        or value == "BORDER_WITH_ICON"
        or value == "ICON"
        or value == "PRESERVE_ASSET"
        or value == "CUSTOM_ASSET"
    then
        return value
    end
    return nil
end

local function normalizePriority(value)
    local numberValue = tonumber(value)
    if not numberValue or numberValue < 1 then
        return 10
    end
    if numberValue > 20 then
        return 20
    end
    return math.floor(numberValue)
end

local function collectAlerts(db)
    local records = {}
    local petRecords = {}
    local savedVariables = EAM.Modules and EAM.Modules.SavedVariables
    local alerts = savedVariables and savedVariables.getActiveAlerts
        and savedVariables.getActiveAlerts(db) or (db and db.alerts)
    if type(alerts) ~= "table" then
        return records, petRecords
    end

    local function normalizeUnitScope(value)
        if value == "PLAYER_ONLY" or value == "PET_ONLY" or value == "PLAYER_AND_PET" then
            return value
        end
        return "PLAYER_AND_PET"
    end

    local function appendRecord(targetList, alertID, unit, alert, unitScope)
        append(targetList, {
            alertID = alertID,
            unit = unit,
            spellID = alert.spellID,
            fromPlayer = alert.fromPlayer == true,
            exactRankOnly = alert.exactRankOnly == true,
            unitScope = unitScope,
            priority = normalizePriority(alert.priority),
            auraFilter = Util.isSafeString(alert.auraFilter) and alert.auraFilter or nil,
            showStacks = alert.showStacks ~= false,
            showName = alert.showName ~= false,
            showCountdown = alert.showCountdown ~= false,
            showPandemic = alert.showPandemic == true,
            hideAuraOutsideCombat = type(alert.hideAuraOutsideCombat) == "boolean" and alert.hideAuraOutsideCombat or nil,
            showApplicationBar = alert.showApplicationBar,
            applicationBarMax = alert.applicationBarMax,
            applicationBarMin = alert.applicationBarMin,
            showDurationBar = alert.showDurationBar,
            dispelMode = normalizeDispelMode(alert.dispelMode),
            dispelShowAlways = alert.dispelShowAlways == true,
            dispelStealableFilter = normalizeStealableFilter(alert.dispelStealableFilter),
            dispelStyle = normalizeDispelStyle(alert.dispelStyle),
            sound = type(alert.sound) == "table" and alert.sound or nil,
            customName = (type(alert.customName) == "string" and alert.customName ~= "") and alert.customName or nil,
            customIcon = alert.customIcon ~= "" and alert.customIcon or nil,
        })
    end

    local moduleController = EAM.Modules and EAM.Modules.ModuleController
    local function collectUnit(list, unit)
        if type(list) ~= "table" then
            return
        end
        for id, alert in pairs(list) do
            if type(alert) == "table" and alert.enabled ~= false then
                local spellID = alert.spellID
                if Util.isSafePositiveNumber(spellID) and spellID % 1 == 0 then
                    local baseID = Util.isSafeString(alert.id) and alert.id or tostring(id)
                    if unit == "player" then
                        local scope = normalizeUnitScope(alert.unitScope)
                        if scope ~= "PET_ONLY" then
                            appendRecord(records, baseID, "player", alert, scope)
                        end
                        if scope ~= "PLAYER_ONLY" and (not moduleController or moduleController.isEnabled(Constants.MODULE_KEYS.petAlert)) then
                            appendRecord(petRecords, baseID .. "::pet", "pet", alert, scope)
                        end
                    else
                        appendRecord(records, baseID, unit, alert, nil)
                    end
                end
            end
        end
    end

    if not moduleController or moduleController.isAuraUnitEnabled("player") then
        collectUnit(alerts.playerAuras, "player")
    end
    if not moduleController or moduleController.isAuraUnitEnabled("target") then
        collectUnit(alerts.targetAuras, "target")
    end
    local function compareRecords(left, right)
        if left.unit == right.unit then
            if left.priority ~= right.priority then
                return left.priority > right.priority
            end
            if left.spellID == right.spellID then
                return left.alertID < right.alertID
            end
            return left.spellID < right.spellID
        end
        return left.unit < right.unit
    end
    table.sort(records, compareRecords)
    table.sort(petRecords, compareRecords)
    return records, petRecords
end

local function resolveFilter(record, rule)
    local filter = record.auraFilter
    if filter ~= "HELPFUL" and filter ~= "HARMFUL" then
        filter = record.unit == "target" and "HARMFUL" or "HELPFUL"
        appendLimitation(rule, "auraFilterInferred")
    end

    if record.fromPlayer then
        return filter .. "|PLAYER", filter
    end
    return filter, filter
end

local function buildBaseRule(record, capability, defaultSound, soundEnabled, db)
    local stableID = sanitizeKey(record.alertID)
    local config = db and db.config
    local globalShowName = not config or config.showSpellName ~= false
    local globalShowCasterName = config and config.showCasterName == true or false
    local globalShowCountdown = not config or config.showTimeVal ~= false
    local showName = globalShowName
    if record.showName ~= nil then
        showName = record.showName == true
    end
    local showCountdown = globalShowCountdown
    if record.showCountdown ~= nil then
        showCountdown = record.showCountdown == true
    end
    local showStacks = true
    if record.showStacks ~= nil then
        showStacks = record.showStacks == true
    end
    local showApplicationBar = false
    if config and config.showApplicationBar ~= nil then
        showApplicationBar = config.showApplicationBar == true
    elseif config and config.auraStackBar ~= nil then
        showApplicationBar = config.auraStackBar == true
    end
    if record.showApplicationBar ~= nil then
        showApplicationBar = record.showApplicationBar == true
    end
    local applicationBarMax = (record.applicationBarMax and tonumber(record.applicationBarMax))
        or (config and tonumber(config.applicationBarMax))
        or 5
    local applicationBarMin = (record.applicationBarMin and tonumber(record.applicationBarMin))
        or (config and tonumber(config.applicationBarMin))
        or (config and tonumber(config.minApplications))
        or 1
    local showDurationBar = false
    if config and config.showDurationBar ~= nil then
        showDurationBar = config.showDurationBar == true
    end
    if record.showDurationBar ~= nil then
        showDurationBar = record.showDurationBar == true
    end
    local hideOutsideCombat = false
    if config and config.hideAuraOutsideCombat ~= nil then
        hideOutsideCombat = config.hideAuraOutsideCombat == true
    end
    if record.hideAuraOutsideCombat ~= nil then
        hideOutsideCombat = record.hideAuraOutsideCombat == true
    end

    local ruleSound = soundEnabled and (record.sound or defaultSound) or nil
    if ruleSound and type(ruleSound) == "table" and config and tonumber(config.audioThrottle) then
        local throttle = tonumber(config.audioThrottle)
        if ruleSound.added and ruleSound.added.throttleSeconds == nil then
            ruleSound.added.throttleSeconds = throttle
        end
        if ruleSound.applicationsIncreased and ruleSound.applicationsIncreased.throttleSeconds == nil then
            ruleSound.applicationsIncreased.throttleSeconds = throttle
        end
        if ruleSound.removed and ruleSound.removed.throttleSeconds == nil then
            ruleSound.removed.throttleSeconds = throttle
        end
    end

    local rule = {
        alertID = record.alertID,
        priority = record.priority,
        unit = record.unit,
        spellID = record.spellID,
        backend = Constants.AURA_RULE_DISPLAY_UNSUPPORTED,
        slotKey = "EAM_SLOT_" .. stableID,
        filterString = nil,
        candidateFilters = {
            includeSpellIDs = {
                [record.spellID] = true,
            },
        },
        style = {
            showStacks = showStacks,
            showName = showName,
            showCasterName = globalShowCasterName,
            showCountdown = showCountdown,
            showPandemic = record.showPandemic,
            showApplicationBar = showApplicationBar,
            applicationBarMax = applicationBarMax,
            applicationBarMin = applicationBarMin,
            showDurationBar = showDurationBar,
            hideOutsideCombat = hideOutsideCombat,
            dispelMode = record.dispelMode,
            dispelShowAlways = record.dispelShowAlways,
            dispelStealableFilter = record.dispelStealableFilter,
            dispelStyle = record.dispelStyle,
            customName = record.customName,
            customIcon = record.customIcon,
        },
        layout = capability.layout,
        sound = ruleSound,
        limitations = {},
    }

    if EAM.isForever and record.exactRankOnly ~= true and EAM.Services and EAM.Services.SpellRankService then
        EAM.Services.SpellRankService.populateSpellIDSet(record.spellID, rule.candidateFilters.includeSpellIDs)
    end

    local polarity
    rule.filterString, polarity = resolveFilter(record, rule)
    if record.fromPlayer then
        rule.candidateFilters.isFromPlayerOrPlayerPet = true
    end

    local backend = capability.backend or capability.selectedBackend
    if backend == Constants.AURA_BACKEND_NATIVE then
        rule.backend = Constants.AURA_RULE_NATIVE_SLOT
        if rule.sound and (record.fromPlayer or record.auraFilter ~= nil) then
            appendLimitation(rule, "nativeAuraSoundFilterUnsupported")
        end
        if record.unit == "player" and polarity == "HARMFUL" then
            appendLimitation(rule, "secretIdentityFilterMayBeRejected")
        elseif record.unit == "target" and polarity == "HELPFUL" then
            appendLimitation(rule, "secretIdentityFilterMayBeRejected")
        end
    elseif backend == Constants.AURA_BACKEND_LEGACY then
        rule.backend = Constants.AURA_RULE_READABLE_LEGACY
    else
        appendLimitation(rule, capability.reason or capability.limitationReason or "nativeAuraUnavailable")
    end

    if record.showStacks then
        appendLimitation(rule, "stackDisplayRequiresNativeAccess")
    end
    return rule
end

local function buildGroup(groupID, rules, layout)
    local first = rules[1]
    local spellIDs = {}
    local alertIDs = {}
    local limitations = {}
    for index = 1, #rules do
        local rule = rules[index]
        if rule.candidateFilters and rule.candidateFilters.includeSpellIDs then
            for sid in pairs(rule.candidateFilters.includeSpellIDs) do
                spellIDs[sid] = true
            end
        else
            spellIDs[rule.spellID] = true
        end
        append(alertIDs, rule.alertID)
        for limitationIndex = 1, #rule.limitations do
            append(limitations, rule.limitations[limitationIndex])
        end
    end

    return {
        alertID = table.concat(alertIDs, ","),
        alertIDs = alertIDs,
        backend = Constants.AURA_RULE_NATIVE_GROUP,
        priority = first.priority,
        unit = first.unit,
        spellID = #rules == 1 and first.spellID or nil,
        groupKey = "EAM_GROUP_" .. sanitizeKey(groupID),
        filterString = first.filterString,
        candidateFilters = {
            includeSpellIDs = spellIDs,
            isFromPlayerOrPlayerPet = first.candidateFilters.isFromPlayerOrPlayerPet,
        },
        layout = layout,
        style = first.style,
        sound = nil,
        limitations = limitations,
    }
end

local function buildLayout(db)
    local config = db and db.config or nil
    local iconSize = config and config.iconSize or 40
    local spacing = config and config.iconSpacing or 6
    if not Util.isSafePositiveNumber(iconSize) then
        iconSize = 40
    end
    if not Util.isSafeNonNegativeNumber(spacing) then
        spacing = 6
    end
    local frames = db and db.layout and db.layout.frames
    local selfAura = frames and frames.selfAura
    local targetAura = frames and frames.targetAura
    return {
        elementWidth = iconSize,
        elementHeight = iconSize,
        elementSpacing = spacing,
        lineSpacing = spacing,
        groupSpacing = spacing,
        groupLineSpacing = spacing,
        selfPoint = selfAura and selfAura.point or "CENTER",
        selfX = selfAura and selfAura.x or 0,
        selfY = selfAura and selfAura.y or 120,
        targetPoint = targetAura and targetAura.point or "CENTER",
        targetX = targetAura and targetAura.x or 0,
        targetY = targetAura and targetAura.y or 200,
    }
end

local function buildContainerFingerprint(plan)
    local parts = {
        tostring(plan.schemaVersion),
        tostring(plan.backend),
        tostring(plan.visualFingerprint or "-"),
        tostring(plan.layout.elementWidth),
        tostring(plan.layout.elementHeight),
        tostring(plan.layout.elementSpacing),
        tostring(plan.layout.lineSpacing),
        tostring(plan.layout.groupSpacing),
        tostring(plan.layout.groupLineSpacing),
        tostring(plan.layout.selfPoint or "CENTER"),
        tostring(plan.layout.selfX or 0),
        tostring(plan.layout.selfY or 120),
        tostring(plan.layout.targetPoint or "CENTER"),
        tostring(plan.layout.targetX or 0),
        tostring(plan.layout.targetY or 200),
    }
    for index = 1, #plan.rules do
        local rule = plan.rules[index]
        append(parts, rule.backend)
        append(parts, rule.unit)
        append(parts, tostring(rule.unitScope or "-"))
        append(parts, rule.slotKey or rule.groupKey or "-")
        append(parts, tostring(rule.priority or 10))
        append(parts, rule.filterString or "-")
        append(parts, tostring(rule.style and rule.style.showStacks == true))
        append(parts, tostring(rule.style and rule.style.showName == true))
        append(parts, tostring(rule.style and rule.style.showCasterName == true))
        append(parts, tostring(rule.style and rule.style.showCountdown == true))
        append(parts, tostring(rule.style and rule.style.showPandemic == true))
        append(parts, tostring(rule.style and rule.style.showApplicationBar == true))
        append(parts, tostring(rule.style and rule.style.applicationBarMax or "-"))
        append(parts, tostring(rule.style and rule.style.applicationBarMin or "-"))
        append(parts, tostring(rule.style and rule.style.showDurationBar == true))
        append(parts, tostring(rule.style and rule.style.hideOutsideCombat == true))
        append(parts, tostring(rule.style and rule.style.dispelMode or "-"))
        append(parts, tostring(rule.style and rule.style.dispelShowAlways == true))
        append(parts, tostring(rule.style and rule.style.dispelStealableFilter or "-"))
        append(parts, tostring(rule.style and rule.style.dispelStyle or "-"))
        append(parts, tostring(rule.style and rule.style.customName or "-"))
        append(parts, tostring(rule.style and rule.style.customIcon or "-"))
        if rule.spellID then
            append(parts, tostring(rule.spellID))
        elseif rule.alertIDs then
            for alertIndex = 1, #rule.alertIDs do
                append(parts, rule.alertIDs[alertIndex])
            end
        end
        if rule.candidateFilters and rule.candidateFilters.includeSpellIDs then
            local rankKeys = {}
            for sid in pairs(rule.candidateFilters.includeSpellIDs) do
                append(rankKeys, sid)
            end
            table.sort(rankKeys)
            append(parts, "ranks:" .. table.concat(rankKeys, ","))
        end
        append(parts, tostring(rule.maxFrameCount or "-"))
        append(parts, tostring(rule.selfDebuffMode or "-"))
        append(parts, tostring(rule.layout and rule.layout.forceNewLine == true))
        append(parts, tostring(rule.layout and rule.layout.layoutIndex or "-"))
    end
    return table.concat(parts, "|")
end

local function buildSoundFingerprint(plan)
    local parts = {
        tostring(plan.schemaVersion),
        tostring(plan.backend),
    }
    local soundKeys = { "added", "applicationsIncreased", "removed" }
    for index = 1, #plan.soundRules do
        local rule = plan.soundRules[index]
        append(parts, "sound:" .. rule.alertID)
        append(parts, tostring(rule.unit or "-"))
        append(parts, tostring(rule.spellID or "-"))
        for keyIndex = 1, #soundKeys do
            local config = rule.sound and rule.sound[soundKeys[keyIndex]]
            if config then
                append(parts, soundKeys[keyIndex])
                append(parts, tostring(config.soundFileID or config.soundFileName or "-"))
                append(parts, tostring(config.outputChannel or "-"))
                append(parts, tostring(config.throttleSeconds or "-"))
            end
        end
    end
    return table.concat(parts, "|")
end

local function buildVisualFingerprint(db)
    local TextPlacement = EAM.UI and EAM.UI.TextPlacement
    local config = db and db.config or nil
    local textLayout = config and config.textLayout or nil
    local timer = textLayout and textLayout.timer or nil
    local applications = textLayout and textLayout.applications or nil
    local spellName = textLayout and textLayout.spellName or nil
    local spellNamePlacement = (spellName and spellName.placement)
        or (TextPlacement and TextPlacement.getPlacement and TextPlacement.getPlacement(config, "spellName"))
        or Constants.TEXT_PLACEMENT_SPELL_NAME_DEFAULT
        or "OUTSIDE_BOTTOM"
    local timerColor = TextPlacement and TextPlacement.getColor and TextPlacement.getColor(config, "timer") or { 1, 1, 1, 1 }
    local timerColorStr = string.format("%.2f:%.2f:%.2f:%.2f", timerColor[1] or 1, timerColor[2] or 1, timerColor[3] or 1, timerColor[4] or 1)
    local appColor = TextPlacement and TextPlacement.getColor and TextPlacement.getColor(config, "applications") or { 1, 1, 1, 1 }
    local appColorStr = string.format("%.2f:%.2f:%.2f:%.2f", appColor[1] or 1, appColor[2] or 1, appColor[3] or 1, appColor[4] or 1)
    local spellNameColor = TextPlacement and TextPlacement.getColor and TextPlacement.getColor(config, "spellName") or { 1, 0.95, 0.5, 1 }
    local spellNameColorStr = string.format("%.2f:%.2f:%.2f:%.2f", spellNameColor[1] or 1, spellNameColor[2] or 1, spellNameColor[3] or 1, spellNameColor[4] or 1)
    local swipeColor = config and config.cooldownSwipeColor or nil
    local colorStr = (swipeColor and string.format("%.2f:%.2f:%.2f", swipeColor.r or 0, swipeColor.g or 0, swipeColor.b or 0)) or "0:0:0"
    local edgeColor = config and config.cooldownEdgeColor or nil
    local edgeColorStr = (edgeColor and string.format("%.2f:%.2f:%.2f", edgeColor.r or 1.0, edgeColor.g or 0.82, edgeColor.b or 0.0)) or "1.00:0.82:0.00"
    local timerFontSize = timer and timer.fontSize or (config and config.fontSizeTimeVal) or 14
    local appFontSize = applications and applications.fontSize or (config and config.fontSizeStack) or 12
    local spellNameFontSize = spellName and spellName.fontSize or (config and config.fontSizeSpellName) or 12
    -- 外框開關、各模組啟用與色彩必須參與指紋；否則切換邊框時 Native 容器會被判定為未變更而略過重建。
    local borderParts = { tostring(not config or config.showBorder ~= false) }
    local borderEnabled = config and config.borderEnabled or nil
    local borderColors = config and config.borderColors or nil
    local borderKeys = { "selfHelpful", "selfHarmful", "targetHelpful", "targetHarmful", "petAlert" }
    for index = 1, #borderKeys do
        local key = borderKeys[index]
        borderParts[#borderParts + 1] = tostring(not (type(borderEnabled) == "table" and borderEnabled[key] == false))
        local c = type(borderColors) == "table" and borderColors[key] or nil
        if type(c) == "table" and tonumber(c[1]) and tonumber(c[2]) and tonumber(c[3]) then
            borderParts[#borderParts + 1] = string.format("%.2f,%.2f,%.2f,%.2f",
                tonumber(c[1]), tonumber(c[2]), tonumber(c[3]), tonumber(c[4]) or 1)
        else
            borderParts[#borderParts + 1] = "-"
        end
    end
    local borderStr = table.concat(borderParts, ";")
    return table.concat({
        borderStr,
        tostring(spellNameFontSize),
        tostring(config and config.fontFamily or "STANDARD"),
        tostring(timer and timer.placement or Constants.TEXT_PLACEMENT_TIMER_DEFAULT),
        tostring(timerFontSize),
        timerColorStr,
        tostring(applications and applications.placement or Constants.TEXT_PLACEMENT_APPLICATIONS_DEFAULT),
        tostring(appFontSize),
        appColorStr,
        tostring(spellNamePlacement),
        spellNameColorStr,
        tostring(config and config.showSpellName ~= false),
        tostring(config and config.showCasterName == true),
        tostring(config and config.showTimeVal ~= false),
        tostring(config and config.showAuraCooldownSwipe ~= false),
        tostring(config and config.cooldownSwipeAlpha or 0.5),
        colorStr,
        tostring(config and config.showCooldownEdge == true),
        edgeColorStr,
        tostring(config and config.iconAlpha or 1.0),
        tostring(config and config.nativeAuraDualCountdownProbe == true),
        tostring(config and config.showApplicationBar == true or (config and config.auraStackBar == true)),
        tostring(config and config.applicationBarMax or 5),
        tostring(config and config.applicationBarMin or (config and config.minApplications) or 1),
        tostring(config and config.showDurationBar == true),
    }, ":")
end

local function buildDefaultSound(db)
    local config = db and db.config or nil
    if not config or config.showSound ~= true then
        return nil
    end
    local sName = config.soundName or "ShayBell"
    local MediaService = EAM.Services and EAM.Services.MediaService
    local asset = (MediaService and MediaService.getSoundPath(sName))
        or SOUND_ASSETS[sName]
        or SOUND_ASSETS.ShayBell
    local added = {}
    if type(asset) == "number" then
        added.soundFileID = asset
    else
        added.soundFileName = asset
    end
    if config and config.audioThrottle and tonumber(config.audioThrottle) then
        added.throttleSeconds = tonumber(config.audioThrottle)
    end
    return { added = added }
end

local function buildPlayerDebuffGroupRule(db, layout)
    local config = db and db.config
    local mode = config and config.selfDebuffGroupMode
    if type(mode) ~= "string" or not VALID_ACTIVE_SELF_DEBUFF_MODES[mode] then
        return nil
    end
    local moduleController = EAM.Modules and EAM.Modules.ModuleController
    if moduleController and moduleController.isAuraUnitEnabled and not moduleController.isAuraUnitEnabled("player") then
        return nil
    end

    local maxCount = tonumber(config.selfDebuffMaxCount) or (Constants.SELF_DEBUFF_MAX_COUNT_DEFAULT or 8)
    maxCount = math.floor(maxCount)
    local maxLimit = Constants.SELF_DEBUFF_MAX_COUNT_LIMIT or 10
    if maxCount < 1 then
        maxCount = 1
    elseif maxCount > maxLimit then
        maxCount = maxLimit
    end

    -- 暴雪 CustomAuraContainerUtil.CanApplyIdentityCandidateFilters 禁止對玩家自身減益使用 includeSpellIDs；
    -- 不帶 includeSpellIDs 的 AuraGroup 會在脫戰下由 CreateFrameBatch 預先初始化全部按鈕並合法渲染所有戰鬥減益。
    local filterString = "HARMFUL"
    local candidateFilters = nil
    if mode == "TYPED_DISPEL" then
        candidateFilters = {
            includeDispelTypes = {
                Magic = true,
                Curse = true,
                Disease = true,
                Poison = true,
            },
        }
    elseif mode == "PLAYER_DISPELLABLE" then
        local capService = EAM.Services and EAM.Services.AuraCapabilityService
        local validDispelFilter = true
        if capService and type(capService.isValidFilterString) == "function" then
            validDispelFilter = capService.isValidFilterString("HARMFUL|RAID_PLAYER_DISPELLABLE") == true
        end
        if validDispelFilter then
            filterString = "HARMFUL|RAID_PLAYER_DISPELLABLE"
        else
            candidateFilters = {
                includeDispelTypes = {
                    Magic = true,
                    Curse = true,
                    Disease = true,
                    Poison = true,
                },
            }
        end
    elseif mode == "BOSS_OR_PRIORITY" then
        candidateFilters = {
            isBossOrRoleAura = true,
        }
    end

    local showApplicationBar = false
    if config.showApplicationBar ~= nil then
        showApplicationBar = config.showApplicationBar == true
    elseif config.auraStackBar ~= nil then
        showApplicationBar = config.auraStackBar == true
    end
    local groupLineSpacing = layout and layout.groupLineSpacing or 6
    if Util.isSafePositiveNumber(config.verticalSpacing) and config.verticalSpacing > groupLineSpacing then
        groupLineSpacing = config.verticalSpacing
    end
    local debuffLayout = {
        elementWidth = layout and layout.elementWidth or 40,
        elementHeight = layout and layout.elementHeight or 40,
        elementSpacing = layout and layout.elementSpacing or 6,
        lineSpacing = layout and layout.lineSpacing or 6,
        groupSpacing = layout and layout.groupSpacing or 6,
        groupLineSpacing = groupLineSpacing,
        forceNewLine = config.selfDebuffNewLine ~= false,
        layoutIndex = 50,
        selfPoint = layout and layout.selfPoint or "CENTER",
        selfX = layout and layout.selfX or 0,
        selfY = layout and layout.selfY or 120,
        targetPoint = layout and layout.targetPoint or "CENTER",
        targetX = layout and layout.targetX or 0,
        targetY = layout and layout.targetY or 200,
    }

    return {
        alertID = "auto:player:debuffs",
        alertIDs = { "auto:player:debuffs" },
        backend = Constants.AURA_RULE_NATIVE_GROUP,
        priority = 0,
        unit = "player",
        spellID = nil,
        groupKey = "EAM_GROUP_PLAYER_DEBUFF_AUTO",
        maxFrameCount = maxCount,
        selfDebuffMode = mode,
        filterString = filterString,
        candidateFilters = candidateFilters,
        layout = debuffLayout,
        style = {
            showStacks = true,
            showName = config.showSpellName ~= false,
            showCasterName = false,
            showCountdown = config.showTimeVal ~= false,
            showPandemic = false,
            showApplicationBar = showApplicationBar,
            applicationBarMax = tonumber(config.applicationBarMax) or 5,
            applicationBarMin = tonumber(config.applicationBarMin) or tonumber(config.minApplications) or 1,
            showDurationBar = config.showDurationBar == true,
            hideOutsideCombat = config.hideAuraOutsideCombat == true,
            dispelMode = "HARMFUL",
            dispelShowAlways = false,
            dispelStealableFilter = nil,
            dispelStyle = "BORDER_WITH_ICON",
            customName = nil,
            customIcon = nil,
        },
        sound = nil,
        limitations = {},
    }
end

function AuraRuleCompiler.compile(db, capability)
    capability = capability or {
        backend = Constants.AURA_BACKEND_UNSUPPORTED,
        reason = "capabilityUnavailable",
    }
    local layout = buildLayout(db)
    capability.layout = layout
    local selectedBackend = capability.backend or capability.selectedBackend
    local plan = {
        schemaVersion = Constants.SCHEMA_VERSION,
        revision = db and db.revision or 0,
        backend = selectedBackend,
        layout = layout,
        rules = {},
        petRules = {},
        soundRules = {},
        limitations = {},
        visualFingerprint = buildVisualFingerprint(db),
        nativeSlotCount = 0,
        nativeGroupCount = 0,
        legacyCount = 0,
        unsupportedCount = 0,
        hasPetRules = false,
        hasExplicitPetOnlyRules = false,
    }

    local records, petRecords = collectAlerts(db)

    local defaultSound = buildDefaultSound(db)
    local soundEnabled = db and db.config and db.config.showSound == true
    local nativeRules = {}
    for index = 1, #records do
        local rule = buildBaseRule(records[index], capability, defaultSound, soundEnabled, db)
        rule.unitScope = records[index].unitScope
        if rule.sound then
            append(plan.soundRules, rule)
        end
        if rule.backend == Constants.AURA_RULE_NATIVE_SLOT then
            append(nativeRules, rule)
        else
            append(plan.rules, rule)
            if rule.backend == Constants.AURA_RULE_READABLE_LEGACY then
                plan.legacyCount = plan.legacyCount + 1
            else
                plan.unsupportedCount = plan.unsupportedCount + 1
            end
        end
    end

    if selectedBackend == Constants.AURA_BACKEND_NATIVE then
        local slotsByUnit = {}
        local groups = {}
        for index = 1, #nativeRules do
            local rule = nativeRules[index]
            if not slotsByUnit[rule.unit] and not hasLimitation(rule, "secretIdentityFilterMayBeRejected") then
                slotsByUnit[rule.unit] = true
                append(plan.rules, rule)
                plan.nativeSlotCount = plan.nativeSlotCount + 1
            else
                local groupID = rule.unit
                    .. "_" .. rule.filterString
                    .. "_" .. tostring(rule.candidateFilters.isFromPlayerOrPlayerPet == true)
                    .. "_" .. tostring(rule.style.showStacks)
                    .. "_" .. tostring(rule.style.showName)
                    .. "_" .. tostring(rule.style.showCasterName == true)
                    .. "_" .. tostring(rule.style.showCountdown)
                    .. "_" .. tostring(rule.style.showPandemic)
                    .. "_" .. tostring(rule.style.showApplicationBar)
                    .. "_" .. tostring(rule.style.applicationBarMax or "-")
                    .. "_" .. tostring(rule.style.applicationBarMin or "-")
                    .. "_" .. tostring(rule.style.showDurationBar)
                    .. "_" .. tostring(rule.style.dispelMode or "-")
                    .. "_" .. tostring(rule.style.dispelShowAlways)
                    .. "_" .. tostring(rule.style.dispelStealableFilter or "-")
                    .. "_" .. tostring(rule.style.dispelStyle or "-")
                    .. "_" .. tostring(rule.style.hideOutsideCombat == true)
                    .. "_" .. tostring(rule.style.customName or "-")
                    .. "_" .. tostring(rule.style.customIcon or "-")
                local group = groups[groupID]
                if not group then
                    group = {}
                    groups[groupID] = group
                end
                append(group, rule)
            end
        end
        local groupIDs = {}
        for groupID in pairs(groups) do
            append(groupIDs, groupID)
        end
        table.sort(groupIDs)
        for index = 1, #groupIDs do
            append(plan.rules, buildGroup(groupIDs[index], groups[groupIDs[index]], layout))
            plan.nativeGroupCount = plan.nativeGroupCount + 1
        end
        local autoDebuffGroup = buildPlayerDebuffGroupRule(db, layout)
        if autoDebuffGroup then
            append(plan.rules, autoDebuffGroup)
            plan.nativeGroupCount = plan.nativeGroupCount + 1
        end
    end

    -- Compile isolated pet rules separately so player/target plan metrics & sound rules stay unpolluted
    local petNativeRules = {}
    for index = 1, #petRecords do
        local petRec = petRecords[index]
        local rule = buildBaseRule(petRec, capability, defaultSound, false, db)
        rule.unitScope = petRec.unitScope
        if petRec.unitScope == "PET_ONLY" then
            plan.hasExplicitPetOnlyRules = true
        end
        if selectedBackend == Constants.AURA_BACKEND_NATIVE and rule.backend == Constants.AURA_RULE_NATIVE_SLOT then
            append(petNativeRules, rule)
        else
            append(plan.petRules, rule)
        end
    end
    if selectedBackend == Constants.AURA_BACKEND_NATIVE and #petNativeRules > 0 then
        local petSlotAssigned = false
        local petGroups = {}
        for index = 1, #petNativeRules do
            local rule = petNativeRules[index]
            if not petSlotAssigned and not hasLimitation(rule, "secretIdentityFilterMayBeRejected") then
                petSlotAssigned = true
                append(plan.petRules, rule)
            else
                local groupID = rule.unit
                    .. "_" .. rule.filterString
                    .. "_" .. tostring(rule.candidateFilters.isFromPlayerOrPlayerPet == true)
                    .. "_" .. tostring(rule.style.showStacks)
                    .. "_" .. tostring(rule.style.showName)
                    .. "_" .. tostring(rule.style.showCasterName == true)
                    .. "_" .. tostring(rule.style.showCountdown)
                    .. "_" .. tostring(rule.style.showPandemic)
                    .. "_" .. tostring(rule.style.showApplicationBar)
                    .. "_" .. tostring(rule.style.applicationBarMax or "-")
                    .. "_" .. tostring(rule.style.applicationBarMin or "-")
                    .. "_" .. tostring(rule.style.showDurationBar)
                    .. "_" .. tostring(rule.style.dispelMode or "-")
                    .. "_" .. tostring(rule.style.dispelShowAlways)
                    .. "_" .. tostring(rule.style.dispelStealableFilter or "-")
                    .. "_" .. tostring(rule.style.dispelStyle or "-")
                    .. "_" .. tostring(rule.style.hideOutsideCombat == true)
                    .. "_" .. tostring(rule.style.customName or "-")
                    .. "_" .. tostring(rule.style.customIcon or "-")
                local group = petGroups[groupID]
                if not group then
                    group = {}
                    petGroups[groupID] = group
                end
                append(group, rule)
            end
        end
        local petGroupIDs = {}
        for groupID in pairs(petGroups) do
            append(petGroupIDs, groupID)
        end
        table.sort(petGroupIDs)
        for index = 1, #petGroupIDs do
            append(plan.petRules, buildGroup(petGroupIDs[index], petGroups[petGroupIDs[index]], layout))
        end
    end
    plan.hasPetRules = #plan.petRules > 0
    local petFpParts = {
        tostring(plan.schemaVersion),
        tostring(plan.backend),
        tostring(plan.visualFingerprint or "-"),
        tostring(plan.layout and plan.layout.elementWidth or 40),
        tostring(plan.layout and plan.layout.elementHeight or 40),
        tostring(plan.layout and plan.layout.elementSpacing or 6),
    }
    for index = 1, #plan.petRules do
        local r = plan.petRules[index]
        append(petFpParts, tostring(r.backend or "-"))
        append(petFpParts, tostring(r.slotKey or r.groupKey or "-"))
        append(petFpParts, tostring(r.filterString or "-"))
        append(petFpParts, tostring(r.spellID or "-"))
        append(petFpParts, tostring(r.alertID or "-"))
    end
    plan.petFingerprint = table.concat(petFpParts, "|")

    plan.containerFingerprint = buildContainerFingerprint(plan)
    plan.soundFingerprint = buildSoundFingerprint(plan)
    plan.fingerprint = plan.containerFingerprint
    return plan
end
