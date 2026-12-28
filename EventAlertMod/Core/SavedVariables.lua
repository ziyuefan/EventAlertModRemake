--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Core/SavedVariables
檔案: Core\SavedVariables.lua

理念:
- 用版本化 schema 接管舊 EAM SavedVariables，讓重寫可穩定 migration。
- SavedVariables 只保存設定，不保存 runtime facts。

責任:
- 初始化 EAM_DB、保存 defaults、執行舊 EA_* migration、提供語系與 alert add/remove mutation API。

資料所有權:
- 擁有 EAM_DB schema 與 persistent config 的唯一寫入入口。

可變狀態:
- 只在載入、migration、語系或其他使用者設定變更時寫入；語系變更不在此模組觸發 ReloadUI。
- 不得 freeze EAM_DB 或舊 EA_* tables。

邊界:
- 不讀 aura/cooldown API。
- 不寫入每 frame 或事件 hot path 狀態。

效能注意:
- migration 應一次性執行；大量修正需分批且避免戰鬥中處理。
- add/remove 是使用者觸發路徑，不進事件 hot path。

Retail API 注意:
- 保留舊 EA_* SavedVariables 名稱在 TOC，供 Retail-only migration 使用。

]]
local _, EAM = ...

local mathFloor = math.floor
local freeze = EAM.Util and EAM.Util.tableFreeze or function(value)
    return value
end
local Catalog = EAM.Data and EAM.Data.PlayerResourceCatalog

local COOLDOWN_BEHAVIOR_FIELDS = {
    "cooldownRemoveAura",
    "showSCDOutsideCombat",
    "glowSCDWhenUsable",
    "cooldownPreRender",
}

local AURA_BEHAVIOR_FIELDS = { "hideAuraOutsideCombat", "auraFilter" }

local VALID_SELF_DEBUFF_MODES = {
    ALL = true,
    TYPED_DISPEL = true,
    PLAYER_DISPELLABLE = true,
    BOSS_OR_PRIORITY = true,
    OFF = true,
}

local function normalizeSelfDebuffGroupMode(mode)
    if type(mode) == "string" and VALID_SELF_DEBUFF_MODES[mode] then
        return mode
    end
    return "ALL"
end

local function normalizeSelfDebuffMaxCount(value)
    local num = tonumber(value)
    if not num then
        return 8
    end
    num = mathFloor(num)
    if num < 1 then
        return 1
    end
    if num > 10 then
        return 10
    end
    return num
end

local function normalizeCooldownBehaviorOverride(value)
    if type(value) == "boolean" then
        return value
    end
    return nil
end

local function normalizeCooldownBehaviorAlert(alert)
    if type(alert) ~= "table" then
        return
    end
    for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
        local field = COOLDOWN_BEHAVIOR_FIELDS[index]
        if alert[field] ~= nil and type(alert[field]) ~= "boolean" then
            alert[field] = nil
        end
    end
end

local function normalizeCooldownBehaviorLists(db)
    if type(db) ~= "table" then
        return
    end
    local profiles = type(db.profiles) == "table" and db.profiles.classes or nil
    if type(profiles) == "table" then
        for _, profile in pairs(profiles) do
            local alerts = type(profile) == "table" and profile.alerts or nil
            local list = type(alerts) == "table" and alerts.spellCooldowns or nil
            if type(list) == "table" then
                for _, alert in pairs(list) do
                    normalizeCooldownBehaviorAlert(alert)
                end
            end
        end
    end
    local legacyList = type(db.alerts) == "table" and db.alerts.spellCooldowns or nil
    if type(legacyList) == "table" then
        for _, alert in pairs(legacyList) do
            normalizeCooldownBehaviorAlert(alert)
        end
    end
end
local SavedVariables = {
    activeClassToken = nil,
    migrationReport = {
        imported = 0,
        skipped = 0,
    },
}
EAM.Modules.SavedVariables = SavedVariables

local defaults = {
    schemaVersion = EAM.Constants.SCHEMA_VERSION,
    revision = 0,
    meta = {
        lastSavedAt = "",
        lastSavedEpoch = 0,
        addonVersion = "12.1.0",
    },
    debug = false,
    cooldownTrace = {},
    hotPathMetrics = {
        cumulative = {},
        lastSession = {},
        totalRuntimeSeconds = 0,
        totalSessionCalls = 0,
        lastSavedAt = "",
    },
    profiles = {
        classes = {},
    },
    layout = {
        iconSize = 40,
        spacing = 6,
        frames = {
            selfAura = { growDirection = 1, x = 0, y = 120, point = "CENTER", columns = 8 },      -- 1 = RIGHT (向右)
            targetAura = { growDirection = 1, x = 0, y = 200, point = "CENTER", columns = 8 },
            spellCooldown = { growDirection = 1, x = -120, y = 0, point = "CENTER", columns = 8 },
            itemCooldown = { growDirection = 1, x = 120, y = 0, point = "CENTER", columns = 8 },
            classPower = { growDirection = 1, x = 0, y = -80, point = "CENTER", columns = 8 },
            groundEffect = { growDirection = 1, x = 0, y = -160, point = "CENTER", columns = 8 },
            totem = { growDirection = 1, x = 0, y = -240, point = "CENTER", columns = 8 },
            playerStat = { growDirection = 1, x = 0, y = -220, point = "CENTER", columns = 8 },
            petAlert = { growDirection = 1, x = -120, y = 120, point = "CENTER", columns = 8 },
            weaponEnchant = { growDirection = 1, x = 120, y = -120, point = "CENTER", columns = 4 },
            synergyFocus = { growDirection = 1, x = 0, y = -180, point = "CENTER", columns = 6 },
            executeAlert = { growDirection = 1, x = 0, y = -90, point = "CENTER", columns = 2 },
            groupCapAura = { growDirection = 1, x = 0, y = 160, point = "CENTER", columns = 4 },
        }
    },
    executeAlert = {
        enabled = true,
        iconSize = 48,
        showHealthBar = true,
        point = "CENTER",
        x = 0,
        y = -90,
        executeLabel = "斬殺",
        reverseLabel = "反斬殺",
    },
    groupCapAura = {
        enabled = true,
        iconSize = 44,
        spacing = 8,
        point = "CENTER",
        x = 0,
        y = 160,
        showTargetName = true,
        alertWhenMissing = true,
        rulesByClass = {},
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
    playerStats = {},
    groups = {},
    weaponEnchant = {
        enabled = true,
        showMainHand = true,
        showOffHand = true,
        showRanged = false,
        showActive = true,
        glowActive = false,
        warnMissing = true,
        warnExpiring = true,
        expireThreshold = 300,
        glowMissing = true,
        glowExpiring = true,
        showEnchantBadge = true,
        badgeOutside = true,
        badgePosition = "TOPLEFT",
        badgeScale = 0.45,
        playSound = false,
        soundName = "ShayBell",
        iconSize = 40,
        growDirection = 1,
        spacing = 6,
        x = 120,
        y = -120,
        point = "CENTER",
    },
    totem = {
        enabled = true,
        showFire = true,
        showEarth = true,
        showWater = true,
        showAir = true,
        showName = true,
        showCooldownText = true,
        showSwipe = true,
        glowActive = false,
        warnExpiring = true,
        glowExpiring = true,
        expireThreshold = 5,
        playSound = false,
        soundName = "ShayBell",
        iconSize = 40,
        growDirection = 1,
        spacing = 6,
        x = 0,
        y = -240,
        point = "CENTER",
    },
    config = {
        language = "auto",
        theme = "eam",
        fontFamily = "STANDARD",
        auraBackend = "AUTO",
        moduleToggles = {
            playerAura = true,
            targetAura = true,
            spellCooldown = true,
            itemCooldown = true,
            groundEffect = true,
            classPower = true,
            totem = true,
            playerStat = true,
            tooltipMonitor = true,
            petAlert = true,
            weaponEnchant = true,
            synergyFocus = true,
            executeAlert = true,
            groupCapAura = true,
        },
        showFrame = true,
        showSpellName = true,
        showCasterName = false,
        tooltipShowAuraCasterNames = false,
        showTimeVal = true,
        showChangeInOut = true,
        showFlash = true,
        showSound = true,
        soundName = "ShayBell",
        allowEscCancel = false,
        showExtraAlert = false,
        hideAuraOutsideCombat = false,
        selfDebuffGroupMode = "ALL",
        selfDebuffMaxCount = 8,
        selfDebuffNewLine = true,
        cooldownRemoveAura = false,
        showSCDOutsideCombat = true,
        glowSCDWhenUsable = true,
        cooldownPreRender = true,
        groundEffectPreRender = true,
        showDKRune = true,
        enableItemCooldown = true,
        enableWeaponEnchant = true,
        enableTotem = true,
        enableSynergyFocus = true,
        enableExecuteAlert = true,
        enableGroupCapAura = true,
        defaultPlayerAuraUnitScope = "PLAYER_AND_PET",
        enableCDM = false,
        
        -- 滑桿數值
        iconSize = 40,
        iconSpacing = 6,
        verticalSpacing = 0,
        iconAlpha = 1.0,
        selfDebuffRed = 0.5,
        targetDebuffGreen = 0.5,
        bossExecuteThreshold = 0.2,
        enableBossExecute = false,
        reverseExecuteThreshold = 0.80,
        enableReverseExecute = false,
        executeOnlyEliteOrBoss = false,
        executeFlash = false,
        reverseExecuteFlash = false,
        fontSizeSpellName = 12,
        fontSizeTimeVal = 14,
        fontSizeStack = 12,
        textLayout = {
            schema = 1,
            timer = {
                placement = "OUTSIDE_TOP",
                fontSize = 14,
                color = { 1.0, 1.0, 1.0, 1.0 },
            },
            applications = {
                placement = "INSIDE_BOTTOM_RIGHT",
                fontSize = 12,
                color = { 1.0, 1.0, 1.0, 1.0 },
            },
            spellName = {
                placement = "OUTSIDE_BOTTOM",
                fontSize = 12,
                color = { 1.0, 0.95, 0.5, 1.0 },
            },
        },
        timerColorCurve = {
            enabled = true,
            stages = {
                { threshold = 3, color = { 1.0, 0.15, 0.15, 1.0 } },
                { threshold = 5, color = { 1.0, 0.82, 0.0, 1.0 } },
            },
            normalColor = { 1.0, 1.0, 1.0, 1.0 },
        },
        cooldownShadow = true,
        showAuraCooldownSwipe = true,
        showCooldownSwipe = true,
        cooldownSwipeAlpha = 0.5,
        cooldownSwipeColor = { r = 0.0, g = 0.0, b = 0.0 },
        showCooldownEdge = false,
        cooldownEdgeColor = { r = 1.0, g = 0.82, b = 0.0 },
        cooldownProgressCurve = "LINEAR",
        showBorder = true,
        borderColors = {
            selfHelpful = { 0.10, 0.82, 1.00, 1.00 },
            selfHarmful = { 1.00, 0.18, 0.18, 1.00 },
            targetHelpful = { 0.25, 0.42, 1.00, 1.00 },
            targetHarmful = { 1.00, 0.36, 0.08, 1.00 },
            spellCooldown = { 1.00, 0.85, 0.05, 1.00 },
            itemCooldown = { 0.15, 0.95, 0.25, 1.00 },
            groundEffect = { 0.72, 0.25, 1.00, 1.00 },
            petAlert = { 0.35, 0.95, 0.55, 1.00 },
            weaponEnchant = { 0.85, 0.55, 1.00, 1.00 },
        },
        borderEnabled = {
            selfHelpful = true,
            selfHarmful = true,
            targetHelpful = true,
            targetHarmful = true,
            spellCooldown = true,
            itemCooldown = true,
            groundEffect = true,
            petAlert = true,
            weaponEnchant = true,
            synergyFocus = true,
            executeAlert = true,
            groupCapAura = true,
        },
        chargeBarLayout = "BOTTOM",
        chargeBarLengthPercent = 150,
        chargeBarThickness = 8,
        auraStackBar = true,
        showApplicationBar = true,
        applicationBarMax = 5,
        applicationBarMin = 1,
        showDurationBar = false,
        audioThrottle = 0.3,
        minApplications = 1,
        overdriveGlow = true,
        nativeAuraDualCountdownProbe = false,
        resourceDynamicColor = true,
        lowHealthFlash = true,
        lowHealthThreshold = 0.35,
        
        -- 職業特殊能量 (20種)
        powerHoly = true,
        powerShard = true,
        powerCombo = true,
        powerChi = true,
        powerRage = true,
        powerInsanity = true,
        powerMaelstrom = true,
        powerRunic = true,
        powerAstral = true,
        powerLifebloom = true,
        powerEnergy = true,
        powerFocus = true,
        powerArcane = true,
        powerRunes = true,
        powerFury = true,
        powerPain = true,
        powerFrenzy = true,
        powerMana = true,
        powerPetFocus = true,
        powerPetEnergy = true,
        powerEssence = true,
        powerVigor = true,
    }
}

local function copySerializable(value, seen)
    local valueType = type(value)
    if valueType == "nil" or valueType == "boolean" or valueType == "number" or valueType == "string" then
        return value
    end
    if valueType ~= "table" then
        return nil
    end
    seen = seen or {}
    if seen[value] then
        return nil
    end
    seen[value] = true
    local copy = {}
    for key, nestedValue in pairs(value) do
        local keyType = type(key)
        if keyType == "string" or keyType == "number" then
            local copiedValue = copySerializable(nestedValue, seen)
            if copiedValue ~= nil then
                copy[key] = copiedValue
            end
        end
    end
    seen[value] = nil
    return copy
end

local VALID_CLASS_TOKENS = {
    WARRIOR = true,
    PALADIN = true,
    HUNTER = true,
    ROGUE = true,
    PRIEST = true,
    DEATHKNIGHT = true,
    SHAMAN = true,
    MAGE = true,
    WARLOCK = true,
    MONK = true,
    DRUID = true,
    DEMONHUNTER = true,
    EVOKER = true,
}

local function createAlertLists()
    return {
        playerAuras = {},
        targetAuras = {},
        spellCooldowns = {},
        itemCooldowns = {},
        groundEffects = {},
    }
end

local function isValidClassToken(value)
    return type(value) == "string" and VALID_CLASS_TOKENS[value] == true
end

local function getPlayerClassToken()
    local unitClass = EAM.API and EAM.API.UnitClass or UnitClass
    if type(unitClass) ~= "function" then
        return nil
    end
    local ok, _, classToken = pcall(unitClass, "player")
    if ok and isValidClassToken(classToken) then
        return classToken
    end
    return nil
end

local PLAYER_RESOURCE_DEFINITIONS = Catalog and Catalog.Definitions or {}

local PLAYER_RESOURCE_BY_KEY = Catalog and Catalog.ByKey or {}
local PLAYER_RESOURCE_BY_LEGACY_KEY = {}
local PLAYER_RESOURCE_LEGACY_ALIAS_COLLISIONS = {}
local PLAYER_RESOURCE_BY_POWER_TYPE = Catalog and Catalog.ByPowerType or {}
for index = 1, #PLAYER_RESOURCE_DEFINITIONS do
    local definition = PLAYER_RESOURCE_DEFINITIONS[index]
    local legacyKey = string.upper(definition.legacyKey)
    local legacyDefinition = PLAYER_RESOURCE_BY_LEGACY_KEY[legacyKey]
    if legacyDefinition == nil and not PLAYER_RESOURCE_LEGACY_ALIAS_COLLISIONS[legacyKey] then
        PLAYER_RESOURCE_BY_LEGACY_KEY[legacyKey] = definition
        if definition.key == "ESSENCE" then
            PLAYER_RESOURCE_BY_LEGACY_KEY["POWERVIGOR"] = definition
        end
    elseif legacyDefinition ~= definition then
        PLAYER_RESOURCE_BY_LEGACY_KEY[legacyKey] = nil
        PLAYER_RESOURCE_LEGACY_ALIAS_COLLISIONS[legacyKey] = true
    end
end

local PLAYER_RESOURCE_DISPLAY_MODES = freeze({
    AUTO = true,
    BAR = true,
    POINTS = true,
})

local PLAYER_RESOURCE_ORIENTATIONS = freeze({
    HORIZONTAL = true,
    VERTICAL = true,
})

local PLAYER_RESOURCE_ANCHOR_POINTS = freeze({
    TOPLEFT = true,
    TOP = true,
    TOPRIGHT = true,
    LEFT = true,
    CENTER = true,
    RIGHT = true,
    BOTTOMLEFT = true,
    BOTTOM = true,
    BOTTOMRIGHT = true,
})

local PLAYER_RESOURCE_ATTACH_TARGETS = freeze({
    EAM_ANCHOR = true,
    UIParent = true,
    PlayerFrame = true,
    TargetFrame = true,
    FocusFrame = true,
    PetFrame = true,
    PersonalResourceDisplayFrame = true,
})

local function normalizePlayerResourceFontFamily(value, fillDefaults)
    if type(value) ~= "string" or value == "" then
        return fillDefaults and (EAM.Constants.FONT_FAMILY_DEFAULT or "STANDARD") or nil
    end
    local options = EAM.Constants and EAM.Constants.FONT_FAMILY_OPTIONS or {}
    for index = 1, #options do
        if options[index].value == value then
            return value
        end
    end
    local MediaService = EAM.Services and EAM.Services.MediaService
    if MediaService then
        if MediaService.isValidMedia and MediaService.isValidMedia("font", value) then
            return value
        end
    end
    if _G.LibStub then
        local ok, lsm = pcall(_G.LibStub, "LibSharedMedia-3.0", true)
        if ok and lsm and lsm.IsValid and lsm:IsValid("font", value) then
            return value
        end
    end
    return fillDefaults and (EAM.Constants.FONT_FAMILY_DEFAULT or "STANDARD") or nil
end

local PLAYER_RESOURCE_SETTING_FIELDS = freeze({
    "displayMode",
    "attachTo",
    "useCustomPos",
    "anchor",
    "position",
    "showForeground",
    "showBackground",
    "showValue",
    "showPercent",
    "fullGlow",
    "fontFamily",
    "fontSize",
    "valueFontSize",
    "valueOffsetX",
    "valueOffsetY",
    "orientation",
    "threshold",
    "offsetX",
    "offsetY",
    "scale",
    "alpha",
    "foregroundAlpha",
    "backgroundAlpha",
    "order",
    "barWidth",
    "barHeight",
    "iconSize",
    "spacing",
    "customMaxPoints",
    "colorMode",
    "colorStartR",
    "colorStartG",
    "colorStartB",
    "colorEndR",
    "colorEndG",
    "colorEndB",
    "alertOperator",
    "alertColorEnabled",
    "alertColorR",
    "alertColorG",
    "alertColorB",
    "alertSoundEnabled",
})

local PLAYER_RESOURCE_SETTING_FIELD_SET = freeze({
    displayMode = true,
    attachTo = true,
    useCustomPos = true,
    anchor = true,
    position = true,
    useCustomPos = true,
    showForeground = true,
    showBackground = true,
    showValue = true,
    showPercent = true,
    fullGlow = true,
    fontFamily = true,
    fontSize = true,
    valueFontSize = true,
    valueOffsetX = true,
    valueOffsetY = true,
    orientation = true,
    threshold = true,
    offsetX = true,
    offsetY = true,
    scale = true,
    alpha = true,
    foregroundAlpha = true,
    backgroundAlpha = true,
    order = true,
    barWidth = true,
    barHeight = true,
    iconSize = true,
    spacing = true,
    customMaxPoints = true,
    colorMode = true,
    colorStartR = true,
    colorStartG = true,
    colorStartB = true,
    colorEndR = true,
    colorEndG = true,
    colorEndB = true,
    alertOperator = true,
    alertColorEnabled = true,
    alertColorR = true,
    alertColorG = true,
    alertColorB = true,
    alertSoundEnabled = true,
})

local VALID_RESOURCE_COLOR_MODES = freeze({
    DEFAULT = true,
    SOLID = true,
    GRADIENT = true,
})

local VALID_RESOURCE_ALERT_OPERATORS = freeze({
    GE = true,
    LE = true,
})

local PLAYER_RESOURCE_BOOLEAN_FIELDS = freeze({
    useCustomPos = true,
    showForeground = true,
    showBackground = true,
    showValue = true,
    showPercent = true,
    fullGlow = true,
    alertColorEnabled = true,
    alertSoundEnabled = true,
})

local PLAYER_RESOURCE_NUMBER_LIMITS = freeze({
    offsetX = freeze({ -2000, 2000, 0 }),
    offsetY = freeze({ -2000, 2000, 0 }),
    scale = freeze({ 0.25, 4, 1 }),
    alpha = freeze({ 0, 1, 1 }),
    foregroundAlpha = freeze({ 0, 1, 1 }),
    backgroundAlpha = freeze({ 0, 1, 0.55 }),
    order = freeze({ 1, #PLAYER_RESOURCE_DEFINITIONS, 1 }),
    barWidth = freeze({ 64, 400, 126 }),
    barHeight = freeze({ 8, 60, 16 }),
    iconSize = freeze({ 16, 80, 30 }),
    spacing = freeze({ 0, 60, 6 }),
    fontSize = freeze({ 8, 36, 12 }),
    valueFontSize = freeze({ 8, 36, 14 }),
    valueOffsetX = freeze({ -100, 100, 0 }),
    valueOffsetY = freeze({ -100, 100, 0 }),
    threshold = freeze({ 0, 1, 0.9 }),
    customMaxPoints = freeze({ 0, 20, 0 }),
    colorStartR = freeze({ 0, 1, 1 }),
    colorStartG = freeze({ 0, 1, 0.82 }),
    colorStartB = freeze({ 0, 1, 0.15 }),
    colorEndR = freeze({ 0, 1, 1 }),
    colorEndG = freeze({ 0, 1, 0.25 }),
    colorEndB = freeze({ 0, 1, 0.25 }),
    alertColorR = freeze({ 0, 1, 1 }),
    alertColorG = freeze({ 0, 1, 0.15 }),
    alertColorB = freeze({ 0, 1, 0.15 }),
})

local function boundedPlayerResourceNumber(value, field, fallback)
    local limits = PLAYER_RESOURCE_NUMBER_LIMITS[field]
    if not limits or type(value) ~= "number" or value ~= value
        or value == math.huge or value == -math.huge
    then
        return fallback
    end
    if value < limits[1] then
        value = limits[1]
    elseif value > limits[2] then
        value = limits[2]
    end
    if field == "order" or field == "customMaxPoints" then
        value = mathFloor(value + 0.5)
    end
    return value
end

local function createPlayerResourceSetting(defaultOrder, definition)
    if type(defaultOrder) == "table" and definition == nil then
        definition = defaultOrder
        defaultOrder = definition.defaultOrder or 1
    end
    local baseColor = (definition and type(definition.color) == "table") and definition.color or { 1, 0.82, 0.15, 1 }
    return {
        displayMode = "AUTO",
        attachTo = "EAM_ANCHOR",
        useCustomPos = false,
        anchor = "TOPLEFT",
        position = "TOPLEFT",
        showForeground = true,
        showBackground = true,
        showValue = true,
        showPercent = false,
        fullGlow = false,
        fontFamily = EAM.Constants.FONT_FAMILY_DEFAULT or "STANDARD",
        fontSize = 12,
        valueFontSize = 14,
        valueOffsetX = 0,
        valueOffsetY = 0,
        orientation = "HORIZONTAL",
        threshold = 0.9,
        offsetX = 0,
        offsetY = 0,
        scale = 1,
        alpha = 1,
        foregroundAlpha = 1,
        backgroundAlpha = 0.55,
        order = defaultOrder or 1,
        barWidth = 126,
        barHeight = 16,
        iconSize = 30,
        spacing = 6,
        customMaxPoints = 0,
        colorMode = "DEFAULT",
        colorStartR = baseColor[1] or 1,
        colorStartG = baseColor[2] or 0.82,
        colorStartB = baseColor[3] or 0.15,
        colorEndR = 1,
        colorEndG = 0.25,
        colorEndB = 0.25,
        alertOperator = "GE",
        alertColorEnabled = false,
        alertColorR = 1,
        alertColorG = 0.15,
        alertColorB = 0.15,
        alertSoundEnabled = false,
    }
end

local function normalizePlayerResourceSetting(setting, fillDefaults, defaultOrder, definition)
    if type(setting) ~= "table" then
        return fillDefaults and createPlayerResourceSetting(defaultOrder, definition) or nil
    end
    for field in pairs(setting) do
        if not PLAYER_RESOURCE_SETTING_FIELD_SET[field] then
            setting[field] = nil
        end
    end
    if not PLAYER_RESOURCE_DISPLAY_MODES[setting.displayMode] then
        setting.displayMode = fillDefaults and "AUTO" or nil
    end
    if not PLAYER_RESOURCE_ORIENTATIONS[setting.orientation] then
        setting.orientation = fillDefaults and "HORIZONTAL" or nil
    end
    if not PLAYER_RESOURCE_ATTACH_TARGETS[setting.attachTo] then
        setting.attachTo = fillDefaults and "EAM_ANCHOR" or nil
    end
    if not PLAYER_RESOURCE_ANCHOR_POINTS[setting.anchor] then
        setting.anchor = fillDefaults and "TOPLEFT" or nil
    end
    if not PLAYER_RESOURCE_ANCHOR_POINTS[setting.position] then
        setting.position = fillDefaults and "TOPLEFT" or nil
    end
    if not VALID_RESOURCE_COLOR_MODES[setting.colorMode] then
        setting.colorMode = fillDefaults and "DEFAULT" or nil
    end
    if not VALID_RESOURCE_ALERT_OPERATORS[setting.alertOperator] then
        setting.alertOperator = fillDefaults and "GE" or nil
    end
    setting.fontFamily = normalizePlayerResourceFontFamily(setting.fontFamily, fillDefaults)
    for field in pairs(PLAYER_RESOURCE_BOOLEAN_FIELDS) do
        if type(setting[field]) ~= "boolean" then
            local defaultValue = true
            if field == "showPercent" or field == "fullGlow" or field == "useCustomPos" or field == "alertColorEnabled" or field == "alertSoundEnabled" then
                defaultValue = false
            end
            setting[field] = fillDefaults and defaultValue or nil
        end
    end
    local baseColor = (definition and type(definition.color) == "table") and definition.color or nil
    for field, limits in pairs(PLAYER_RESOURCE_NUMBER_LIMITS) do
        local fallback = nil
        if fillDefaults then
            if field == "order" then
                fallback = defaultOrder
            elseif field == "colorStartR" then
                fallback = (baseColor and baseColor[1]) or limits[3]
            elseif field == "colorStartG" then
                fallback = (baseColor and baseColor[2]) or limits[3]
            elseif field == "colorStartB" then
                fallback = (baseColor and baseColor[3]) or limits[3]
            else
                fallback = limits[3]
            end
        end
        setting[field] = boundedPlayerResourceNumber(setting[field], field, fallback)
    end
    if not fillDefaults and next(setting) == nil then
        return nil
    end
    return setting
end

local function createPlayerResourceScope()
    local scope = { enabled = {}, order = {}, settings = {} }
    for index = 1, #PLAYER_RESOURCE_DEFINITIONS do
        local definition = PLAYER_RESOURCE_DEFINITIONS[index]
        scope.enabled[definition.key] = true
        scope.order[index] = definition.key
    end
    return scope
end

local function createPlayerResourceConfigFromLegacy(db)
    local resources = {
        schema = EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION,
        globalDefaults = createPlayerResourceSetting(1),
        classDefaults = createPlayerResourceScope(),
        specs = {},
    }
    local config = type(db) == "table" and db.config or nil
    if type(config) == "table" then
        for index = 1, #PLAYER_RESOURCE_DEFINITIONS do
            local definition = PLAYER_RESOURCE_DEFINITIONS[index]
            if type(config[definition.legacyKey]) == "boolean" then
                resources.classDefaults.enabled[definition.key] = config[definition.legacyKey]
            elseif definition.key == "ESSENCE" and type(config.powerVigor) == "boolean" then
                resources.classDefaults.enabled[definition.key] = config.powerVigor
            end
        end
    end
    return resources
end

local function normalizePlayerResourceScope(scope, fillDefaults)
    scope = type(scope) == "table" and scope or {}
    scope.enabled = type(scope.enabled) == "table" and scope.enabled or {}
    scope.order = type(scope.order) == "table" and scope.order or {}
    scope.settings = type(scope.settings) == "table" and scope.settings or {}
    for key, value in pairs(scope.enabled) do
        if not PLAYER_RESOURCE_BY_KEY[key] or type(value) ~= "boolean" then
            scope.enabled[key] = nil
        end
    end
    for key, setting in pairs(scope.settings) do
        local definition = PLAYER_RESOURCE_BY_KEY[key]
        if not definition then
            scope.settings[key] = nil
        else
            scope.settings[key] = normalizePlayerResourceSetting(
                setting,
                false,
                definition.defaultOrder,
                definition
            )
        end
    end
    if fillDefaults then
        for index = 1, #PLAYER_RESOURCE_DEFINITIONS do
            local definition = PLAYER_RESOURCE_DEFINITIONS[index]
            if type(scope.enabled[definition.key]) ~= "boolean" then
                scope.enabled[definition.key] = true
            end
            if scope.settings[definition.key] ~= nil then
                scope.settings[definition.key] = normalizePlayerResourceSetting(
                    scope.settings[definition.key],
                    false,
                    index,
                    definition
                )
            end
        end
    end
    local normalizedOrder = {}
    local seen = {}
    for index = 1, #scope.order do
        local key = scope.order[index]
        if PLAYER_RESOURCE_BY_KEY[key] and not seen[key] then
            normalizedOrder[#normalizedOrder + 1] = key
            seen[key] = true
        end
    end
    if fillDefaults then
        for index = 1, #PLAYER_RESOURCE_DEFINITIONS do
            local key = PLAYER_RESOURCE_DEFINITIONS[index].key
            if not seen[key] then
                normalizedOrder[#normalizedOrder + 1] = key
            end
        end
    end
    scope.order = normalizedOrder
    return scope
end

local function normalizePlayerResourceConfig(resources)
    if type(resources) ~= "table" then
        return createPlayerResourceConfigFromLegacy(nil)
    end
    resources.schema = EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION
    resources.globalDefaults = normalizePlayerResourceSetting(resources.globalDefaults, true, 1)
    resources.classDefaults = normalizePlayerResourceScope(resources.classDefaults, true)
    resources.specs = type(resources.specs) == "table" and resources.specs or {}
    for specID, scope in pairs(resources.specs) do
        local numericSpecID = tonumber(specID)
        if numericSpecID then
            numericSpecID = mathFloor(numericSpecID)
            if numericSpecID <= 0 then
                numericSpecID = nil
            end
        end
        if not numericSpecID then
            resources.specs[specID] = nil
        else
            resources.specs[specID] = nil
            resources.specs[numericSpecID] = normalizePlayerResourceScope(scope, false)
        end
    end
    return resources
end
local function appendProfileWarning(db, warning)
    db.migrationWarnings = type(db.migrationWarnings) == "table" and db.migrationWarnings or {}
    db.migrationWarnings[#db.migrationWarnings + 1] = warning
end

local function ensureClassProfile(db, classToken)
    if type(db) ~= "table" or not isValidClassToken(classToken) then
        return nil
    end
    db.profiles = type(db.profiles) == "table" and db.profiles or {}
    db.profiles.classes = type(db.profiles.classes) == "table" and db.profiles.classes or {}
    local profile = db.profiles.classes[classToken]
    if type(profile) ~= "table" then
        profile = {
            profileSchema = 1,
            defaultsSeeded = false,
            legacyImportVersion = 0,
            alerts = createAlertLists(),
            resources = createPlayerResourceConfigFromLegacy(db),
        }
        db.profiles.classes[classToken] = profile
    end
    profile.profileSchema = 1
    profile.alerts = type(profile.alerts) == "table" and profile.alerts or createAlertLists()
    profile.resources = type(profile.resources) == "table" and normalizePlayerResourceConfig(profile.resources) or createPlayerResourceConfigFromLegacy(db)
    profile.playerStats = type(profile.playerStats) == "table" and profile.playerStats or {}
    local alerts = profile.alerts
    alerts.playerAuras = type(alerts.playerAuras) == "table" and alerts.playerAuras or {}
    alerts.targetAuras = type(alerts.targetAuras) == "table" and alerts.targetAuras or {}
    alerts.spellCooldowns = type(alerts.spellCooldowns) == "table" and alerts.spellCooldowns or {}
    alerts.itemCooldowns = type(alerts.itemCooldowns) == "table" and alerts.itemCooldowns or {}
    alerts.groundEffects = type(alerts.groundEffects) == "table" and alerts.groundEffects or {}
    return profile
end

local function getProfileAlerts(db, classToken, create)
    if type(db) ~= "table" then
        return nil
    end
    classToken = classToken or SavedVariables.activeClassToken
    if not isValidClassToken(classToken) then
        return nil
    end
    local profiles = db.profiles
    local classes = type(profiles) == "table" and profiles.classes or nil
    local profile = type(classes) == "table" and classes[classToken] or nil
    if type(profile) ~= "table" and create then
        profile = ensureClassProfile(db, classToken)
    end
    return type(profile) == "table" and profile.alerts or nil, profile
end

local function serializableValuesEqual(left, right, seen)
    if type(left) ~= type(right) then
        return false
    end
    if type(left) ~= "table" then
        return left == right
    end
    seen = seen or {}
    if seen[left] == right then
        return true
    end
    seen[left] = right
    for key, value in pairs(left) do
        if not serializableValuesEqual(value, right[key], seen) then
            return false
        end
    end
    for key in pairs(right) do
        if left[key] == nil then
            return false
        end
    end
    return true
end

local function restoreSerializable(target, backup)
    wipe(target)
    for key, value in pairs(backup) do
        target[key] = value
    end
end

local function migrateAuraListV1(list)
    if type(list) ~= "table" then
        return
    end
    for _, alert in pairs(list) do
        if type(alert) == "table" then
            if alert.nativeBackend == nil then
                alert.nativeBackend = "AUTO"
            end
            if alert.showStacks == nil then
                alert.showStacks = true
            end
            if alert.showName == nil then
                alert.showName = true
            end
            if alert.showCountdown == nil then
                alert.showCountdown = true
            end
        end
    end
end

local function migrateV1ToV2(db)
    db.migrationBackups = type(db.migrationBackups) == "table" and db.migrationBackups or {}
    if db.migrationBackups.auraSchemaV1 == nil then
        db.migrationBackups.auraSchemaV1 = copySerializable({
            playerAuras = db.alerts and db.alerts.playerAuras or {},
            targetAuras = db.alerts and db.alerts.targetAuras or {},
        })
    end
    if type(db.alerts) == "table" then
        migrateAuraListV1(db.alerts.playerAuras)
        migrateAuraListV1(db.alerts.targetAuras)
    end
    db.schemaVersion = 2
end

local VALID_TEXT_PLACEMENTS = {
    INSIDE_CENTER = true,
    INSIDE_TOP = true,
    INSIDE_TOP_RIGHT = true,
    INSIDE_RIGHT = true,
    INSIDE_BOTTOM_RIGHT = true,
    INSIDE_BOTTOM = true,
    INSIDE_BOTTOM_LEFT = true,
    INSIDE_LEFT = true,
    INSIDE_TOP_LEFT = true,
    OUTSIDE_TOP_AT_LEFT = true,
    OUTSIDE_LEFT_AT_TOP = true,
    OUTSIDE_TOP = true,
    OUTSIDE_TOP_AT_RIGHT = true,
    OUTSIDE_RIGHT_AT_TOP = true,
    OUTSIDE_RIGHT = true,
    OUTSIDE_RIGHT_AT_BOTTOM = true,
    OUTSIDE_BOTTOM_AT_RIGHT = true,
    OUTSIDE_BOTTOM = true,
    OUTSIDE_BOTTOM_AT_LEFT = true,
    OUTSIDE_LEFT_AT_BOTTOM = true,
    OUTSIDE_LEFT = true,
}

local LEGACY_INSIDE_PLACEMENTS = {
    CENTER = "INSIDE_CENTER",
    TOP = "INSIDE_TOP",
    TOPRIGHT = "INSIDE_TOP_RIGHT",
    RIGHT = "INSIDE_RIGHT",
    BOTTOMRIGHT = "INSIDE_BOTTOM_RIGHT",
    BOTTOM = "INSIDE_BOTTOM",
    BOTTOMLEFT = "INSIDE_BOTTOM_LEFT",
    LEFT = "INSIDE_LEFT",
    TOPLEFT = "INSIDE_TOP_LEFT",
}

local LEGACY_OUTSIDE_PLACEMENTS = {
    TOP = "OUTSIDE_TOP",
    TOPRIGHT = "OUTSIDE_TOP_AT_RIGHT",
    RIGHT = "OUTSIDE_RIGHT",
    BOTTOMRIGHT = "OUTSIDE_BOTTOM_AT_RIGHT",
    BOTTOM = "OUTSIDE_BOTTOM",
    BOTTOMLEFT = "OUTSIDE_BOTTOM_AT_LEFT",
    LEFT = "OUTSIDE_LEFT",
    TOPLEFT = "OUTSIDE_TOP_AT_LEFT",
}

local function appendMigrationWarning(db, warning)
    db.migrationWarnings = type(db.migrationWarnings) == "table" and db.migrationWarnings or {}
    db.migrationWarnings[#db.migrationWarnings + 1] = warning
end

local function normalizeTextFontSize(value, fallback)
    local numberValue = tonumber(value)
    if not numberValue then
        return fallback
    end
    numberValue = mathFloor(numberValue)
    if numberValue < EAM.Constants.TEXT_FONT_SIZE_MIN then
        return EAM.Constants.TEXT_FONT_SIZE_MIN
    elseif numberValue > EAM.Constants.TEXT_FONT_SIZE_MAX then
        return EAM.Constants.TEXT_FONT_SIZE_MAX
    end
    return numberValue
end

local function normalizeTextPlacement(value, fallback)
    if type(value) == "string" and VALID_TEXT_PLACEMENTS[value] then
        return value
    end
    return fallback
end

local function normalizeTextColor(color, defaultR, defaultG, defaultB, defaultA)
    if type(color) == "table" then
        local r = tonumber(color[1] or color.r)
        local g = tonumber(color[2] or color.g)
        local b = tonumber(color[3] or color.b)
        local a = tonumber(color[4] or color.a) or (defaultA or 1.0)
        if r and g and b then
            return {
                math.min(1.0, math.max(0.0, r)),
                math.min(1.0, math.max(0.0, g)),
                math.min(1.0, math.max(0.0, b)),
                math.min(1.0, math.max(0.0, a)),
            }
        end
    end
    return { defaultR or 1.0, defaultG or 1.0, defaultB or 1.0, defaultA or 1.0 }
end

local function migrateLegacyPlacement(isInside, position, fallback)
    if isInside == true then
        return LEGACY_INSIDE_PLACEMENTS[position] or fallback
    elseif isInside == false then
        return LEGACY_OUTSIDE_PLACEMENTS[position] or fallback
    end
    return fallback
end

local function normalizeLanguageSelection(value)
    local locale = EAM.Locale
    if locale and type(locale.normalizeSelection) == "function" then
        return locale.normalizeSelection(value)
    end
    if value == "auto" or value == "enUS" or value == "zhTW" or value == "zhCN" or value == "koKR" or value == "ruRU" then
        return value
    end
    return "auto"
end

local function normalizeLanguageConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local normalized = normalizeLanguageSelection(config.language)
    if config.language ~= nil and config.language ~= normalized then
        appendMigrationWarning(db, "invalidLanguageDefaulted")
    end
    config.language = normalized
end

local function normalizeThemeSelection(value)
    if value == "eam" or value == "ff7" or value == "winxp" or value == "win7" or value == "win10" or value == "win31" or value == "borland" or value == "doscrt" or value == "eten" or value == "redalert" or value == "aqua" then
        return value
    end
    return "eam"
end

local function normalizeFontFamilySelection(value)
    if type(value) ~= "string" or value == "" then
        return EAM.Constants and EAM.Constants.FONT_FAMILY_DEFAULT or "STANDARD"
    end
    local options = EAM.Constants and EAM.Constants.FONT_FAMILY_OPTIONS or {}
    for index = 1, #options do
        if options[index].value == value then
            return value
        end
    end
    local MediaService = EAM.Services and EAM.Services.MediaService
    if MediaService then
        if MediaService.isValidMedia and MediaService.isValidMedia("font", value) then
            return value
        end
    end
    if _G.LibStub then
        local ok, lsm = pcall(_G.LibStub, "LibSharedMedia-3.0", true)
        if ok and lsm and lsm.IsValid and lsm:IsValid("font", value) then
            return value
        end
    end
    return EAM.Constants and EAM.Constants.FONT_FAMILY_DEFAULT or "STANDARD"
end

local function normalizeFontFamilyConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local normalized = normalizeFontFamilySelection(config.fontFamily)
    if config.fontFamily ~= nil and config.fontFamily ~= normalized then
        appendMigrationWarning(db, "invalidFontFamilyDefaulted")
    end
    config.fontFamily = normalized
end
local function normalizeThemeConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local normalized = normalizeThemeSelection(config.theme)
    if config.theme ~= nil and config.theme ~= normalized then
        appendMigrationWarning(db, "invalidThemeDefaulted")
    end
    config.theme = normalized
end

local function normalizeModuleToggles(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local toggles = type(config.moduleToggles) == "table" and config.moduleToggles or {}
    config.moduleToggles = toggles
    local invalidFound = false
    for key, defaultValue in pairs(defaults.config.moduleToggles) do
        if type(toggles[key]) ~= "boolean" then
            if toggles[key] ~= nil then
                invalidFound = true
            end
            toggles[key] = defaultValue
        end
    end
    if invalidFound then
        appendMigrationWarning(db, "invalidModuleToggleDefaulted")
    end
    config.enableItemCooldown = toggles.itemCooldown
end

local function normalizeBorderConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    if type(config.showBorder) ~= "boolean" then
        config.showBorder = true
    end
    if type(config.borderColors) ~= "table" then
        config.borderColors = {}
    end
    for key, defaultColor in pairs(defaults.config.borderColors) do
        local c = config.borderColors[key]
        if type(c) ~= "table" or #c < 3 then
            config.borderColors[key] = { defaultColor[1], defaultColor[2], defaultColor[3], defaultColor[4] or 1.0 }
        end
    end
    if type(config.borderEnabled) ~= "table" then
        config.borderEnabled = {}
    end
    for key, defaultVal in pairs(defaults.config.borderEnabled) do
        if type(config.borderEnabled[key]) ~= "boolean" then
            config.borderEnabled[key] = defaultVal
        end
    end
end

local VALID_CHARGE_BAR_LAYOUTS = freeze({
    TOP = true,
    BOTTOM = true,
    LEFT = true,
    RIGHT = true,
    RING = true,
})

local function normalizeChargeBarConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config

    local layout = config.chargeBarLayout
    if not VALID_CHARGE_BAR_LAYOUTS[layout] then
        if layout ~= nil then
            appendMigrationWarning(db, "invalidChargeBarLayoutDefaulted")
        end
        layout = "BOTTOM"
    end
    config.chargeBarLayout = layout

    local lengthPercent = config.chargeBarLengthPercent
    if not EAM.Util.isSafeNumber(lengthPercent) then
        lengthPercent = 150
    elseif lengthPercent < 100 then
        lengthPercent = 100
    elseif lengthPercent > 250 then
        lengthPercent = 250
    end
    config.chargeBarLengthPercent = mathFloor(lengthPercent + 0.5)

    local thickness = config.chargeBarThickness
    if not EAM.Util.isSafeNumber(thickness) then
        thickness = 8
    elseif thickness < 4 then
        thickness = 4
    elseif thickness > 16 then
        thickness = 16
    end
    config.chargeBarThickness = mathFloor(thickness + 0.5)
end

local function normalizeCooldownSwipeColor(color, defR, defG, defB)
    local fallbackR = defR or 0.0
    local fallbackG = defG or 0.0
    local fallbackB = defB or 0.0
    if type(color) ~= "table" then
        return { r = fallbackR, g = fallbackG, b = fallbackB }
    end
    local r = tonumber(color.r)
    local g = tonumber(color.g)
    local b = tonumber(color.b)
    if not EAM.Util.isSafeNumber(r) or not EAM.Util.isSafeNumber(g) or not EAM.Util.isSafeNumber(b) then
        return { r = fallbackR, g = fallbackG, b = fallbackB }
    end
    r = math.min(1.0, math.max(0.0, r))
    g = math.min(1.0, math.max(0.0, g))
    b = math.min(1.0, math.max(0.0, b))
    return { r = r, g = g, b = b }
end

local function normalizeCooldownSwipeConfig(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config

    local alpha = config.cooldownSwipeAlpha
    if not EAM.Util.isSafeNumber(alpha) then
        alpha = 0.5
    elseif alpha < 0 then
        alpha = 0
    elseif alpha > 1 then
        alpha = 1
    end
    if config.cooldownSwipeColor == nil then
        if config.cooldownSwipeAlpha == 1 then
            alpha = 0.5
        end
        config.cooldownSwipeColor = { r = 0.0, g = 0.0, b = 0.0 }
    else
        config.cooldownSwipeColor = normalizeCooldownSwipeColor(config.cooldownSwipeColor)
    end
    config.cooldownSwipeAlpha = alpha
    if config.showAuraCooldownSwipe == nil then
        config.showAuraCooldownSwipe = (config.cooldownShadow ~= false)
    else
        config.showAuraCooldownSwipe = config.showAuraCooldownSwipe == true
    end
    if config.showCooldownSwipe == nil then
        config.showCooldownSwipe = (config.cooldownShadow ~= false)
    else
        config.showCooldownSwipe = config.showCooldownSwipe == true
    end
    config.showCooldownEdge = config.showCooldownEdge == true
    config.showCasterName = config.showCasterName == true
    config.tooltipShowAuraCasterNames = config.tooltipShowAuraCasterNames == true
    config.selfDebuffGroupMode = normalizeSelfDebuffGroupMode(config.selfDebuffGroupMode)
    config.selfDebuffMaxCount = normalizeSelfDebuffMaxCount(config.selfDebuffMaxCount)
    if config.selfDebuffNewLine == nil then
        config.selfDebuffNewLine = true
    else
        config.selfDebuffNewLine = config.selfDebuffNewLine == true
    end
    if config.cooldownEdgeColor == nil then
        config.cooldownEdgeColor = { r = 1.0, g = 0.82, b = 0.0 }
    else
        config.cooldownEdgeColor = normalizeCooldownSwipeColor(config.cooldownEdgeColor, 1.0, 0.82, 0.0)
    end
end


local function normalizeTextLayout(db, preserveLegacy)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local textLayout = type(config.textLayout) == "table" and config.textLayout or {}
    config.textLayout = textLayout

    local timer = type(textLayout.timer) == "table" and textLayout.timer or {}
    local applications = type(textLayout.applications) == "table" and textLayout.applications or {}
    local spellName = type(textLayout.spellName) == "table" and textLayout.spellName or {}
    textLayout.timer = timer
    textLayout.applications = applications
    textLayout.spellName = spellName
    textLayout.schema = EAM.Constants.TEXT_LAYOUT_SCHEMA_VERSION

    local timerFallback = EAM.Constants.TEXT_PLACEMENT_TIMER_DEFAULT
    local applicationsFallback = EAM.Constants.TEXT_PLACEMENT_APPLICATIONS_DEFAULT
    local spellNameFallback = EAM.Constants.TEXT_PLACEMENT_SPELL_NAME_DEFAULT or "OUTSIDE_BOTTOM"
    if preserveLegacy then
        timerFallback = migrateLegacyPlacement(config.timerInside, config.timerPosition, timerFallback)
        applicationsFallback = migrateLegacyPlacement(config.stackInside, config.stackPosition, applicationsFallback)
    end

    local normalizedTimerPlacement = normalizeTextPlacement(timer.placement, timerFallback)
    local normalizedApplicationsPlacement = normalizeTextPlacement(applications.placement, applicationsFallback)
    local normalizedSpellNamePlacement = normalizeTextPlacement(spellName.placement, spellNameFallback)
    if timer.placement ~= nil and timer.placement ~= normalizedTimerPlacement then
        appendMigrationWarning(db, "invalidTimerPlacementDefaulted")
    end
    if applications.placement ~= nil and applications.placement ~= normalizedApplicationsPlacement then
        appendMigrationWarning(db, "invalidApplicationsPlacementDefaulted")
    end
    if spellName.placement ~= nil and spellName.placement ~= normalizedSpellNamePlacement then
        appendMigrationWarning(db, "invalidSpellNamePlacementDefaulted")
    end

    timer.placement = normalizedTimerPlacement
    timer.fontSize = normalizeTextFontSize(timer.fontSize or config.fontSizeTimeVal, 14)
    timer.color = normalizeTextColor(timer.color, 1.0, 1.0, 1.0, 1.0)
    applications.placement = normalizedApplicationsPlacement
    applications.fontSize = normalizeTextFontSize(applications.fontSize or config.fontSizeStack, 12)
    applications.color = normalizeTextColor(applications.color, 1.0, 1.0, 1.0, 1.0)
    spellName.placement = normalizedSpellNamePlacement
    spellName.fontSize = normalizeTextFontSize(spellName.fontSize or config.fontSizeSpellName, 12)
    spellName.color = normalizeTextColor(spellName.color, 1.0, 0.95, 0.5, 1.0)
    config.fontSizeTimeVal = timer.fontSize
    config.fontSizeStack = applications.fontSize
    config.fontSizeSpellName = spellName.fontSize
end

local function migrateV2ToV3(db)
    db.migrationBackups = type(db.migrationBackups) == "table" and db.migrationBackups or {}
    if db.migrationBackups.textLayoutV2 == nil then
        local config = type(db.config) == "table" and db.config or {}
        db.migrationBackups.textLayoutV2 = copySerializable({
            timerInside = config.timerInside,
            timerPosition = config.timerPosition,
            stackInside = config.stackInside,
            stackPosition = config.stackPosition,
            fontSizeTimeVal = config.fontSizeTimeVal,
            fontSizeStack = config.fontSizeStack,
            showChangeInOut = config.showChangeInOut,
            textLayout = config.textLayout,
        })
    end
    normalizeTextLayout(db, true)
    db.schemaVersion = 3
end

local function normalizeTimerColorCurve(db)
    local config = type(db.config) == "table" and db.config or {}
    db.config = config
    local tcc = type(config.timerColorCurve) == "table" and config.timerColorCurve or {}
    config.timerColorCurve = tcc

    if tcc.enabled == nil then
        tcc.enabled = true
    else
        tcc.enabled = tcc.enabled == true
    end

    if type(tcc.stages) ~= "table" then
        tcc.stages = {
            { threshold = 3, color = { 1.0, 0.15, 0.15, 1.0 } },
            { threshold = 5, color = { 1.0, 0.82, 0.0, 1.0 } },
        }
    else
        for i = 1, #tcc.stages do
            local stage = tcc.stages[i]
            if type(stage) == "table" then
                stage.threshold = tonumber(stage.threshold) or (i * 3)
                if type(stage.color) ~= "table" then
                    stage.color = (i == 1) and { 1.0, 0.15, 0.15, 1.0 } or { 1.0, 0.82, 0.0, 1.0 }
                else
                    stage.color[1] = tonumber(stage.color[1]) or 1.0
                    stage.color[2] = tonumber(stage.color[2]) or 1.0
                    stage.color[3] = tonumber(stage.color[3]) or 1.0
                    stage.color[4] = tonumber(stage.color[4]) or 1.0
                end
            end
        end
    end

    if type(tcc.normalColor) ~= "table" then
        tcc.normalColor = { 1.0, 1.0, 1.0, 1.0 }
    else
        tcc.normalColor[1] = tonumber(tcc.normalColor[1]) or 1.0
        tcc.normalColor[2] = tonumber(tcc.normalColor[2]) or 1.0
        tcc.normalColor[3] = tonumber(tcc.normalColor[3]) or 1.0
        tcc.normalColor[4] = tonumber(tcc.normalColor[4]) or 1.0
    end
end

local function normalizeGroundDurationMode(value)
    if value == EAM.Constants.GROUND_DURATION_MANUAL then
        return EAM.Constants.GROUND_DURATION_MANUAL
    end
    return EAM.Constants.GROUND_DURATION_AUTO
end

local function normalizeGroundDuration(value, fallback)
    local numberValue = nil
    if type(value) == "number" and EAM.Util.isSafeNumber(value) then
        numberValue = value
    elseif type(value) == "string" then
        numberValue = tonumber(value)
    end
    if not numberValue then
        return fallback or 8
    end
    if numberValue < 0.1 then
        return 0.1
    elseif numberValue > 3600 then
        return 3600
    end
    return numberValue
end

local function extractGroundSpellID(key, alert)
    local value = type(alert) == "table" and alert.spellID or nil
    if value == nil then
        value = key
    end
    if type(value) == "string" then
        value = tonumber(value) or tonumber(string.match(value, "^groundEffect:player:(%d+)$"))
    end
    if not EAM.Util.isSafePositiveNumber(value) then
        return nil
    end
    return mathFloor(value)
end

local function normalizeGroundEffectsForAlerts(db, alerts, appendWarnings)
    local source = type(alerts.groundEffects) == "table" and alerts.groundEffects or {}
    local normalized = {}
    local priorities = {}

    for key, alert in pairs(source) do
        local spellID = extractGroundSpellID(key, alert)
        -- 🛡️ 歷史殘留筆誤防禦：19306 (舊版暴風雪筆誤)、19036 與 343292 (舊版火焰之環筆誤) 永久自 SavedVariables 中徹底剔除
        if spellID == 19306 or spellID == 19036 or spellID == 343292 then
            spellID = nil
        end
        if spellID and type(alert) == "table" then
            local id = "groundEffect:player:" .. spellID
            local priority = key == id and 2 or 1
            if not normalized[id] or priority > priorities[id] then
                local record = copySerializable(alert) or {}
                record.id = id
                record.kind = EAM.Constants.ALERT_KIND_GROUND_EFFECT
                record.spellID = spellID
                record.itemID = nil
                record.unit = "player"
                record.enabled = alert.enabled ~= false
                record.durationMode = normalizeGroundDurationMode(alert.durationMode)
                record.durationMatchIndex = (type(alert.durationMatchIndex) == "number" and alert.durationMatchIndex > 1) and math.floor(alert.durationMatchIndex) or nil
                record.manualDuration = normalizeGroundDuration(alert.manualDuration, 8)
                record.order = (type(alert.order) == "number") and alert.order or nil
                record.groundEffectPreRender = (type(alert.groundEffectPreRender) == "boolean") and alert.groundEffectPreRender or nil
                record.customName = (type(alert.customName) == "string" and alert.customName ~= "") and alert.customName or nil
                record.customIcon = (alert.customIcon and alert.customIcon ~= "") and alert.customIcon or nil
                normalized[id] = record
                priorities[id] = priority
            elseif appendWarnings then
                appendMigrationWarning(db, "duplicateGroundEffectAlertSkipped")
            end
        elseif appendWarnings then
            appendMigrationWarning(db, "invalidGroundEffectAlertSkipped")
        end
    end

    -- 確保所有 groundEffect alerts 具備連續自然數 order 序號 (1..N)
    local orderedItems = {}
    for _, item in pairs(normalized) do
        orderedItems[#orderedItems + 1] = item
    end
    table.sort(orderedItems, function(a, b)
        local orderA = (type(a.order) == "number") and a.order or 9999
        local orderB = (type(b.order) == "number") and b.order or 9999
        if orderA ~= orderB then return orderA < orderB end
        return (a.spellID or 0) < (b.spellID or 0)
    end)
    for idx = 1, #orderedItems do
        orderedItems[idx].order = idx
    end

    alerts.groundEffects = normalized
end

local function normalizeGroundEffects(db, appendWarnings)
    if type(db) ~= "table" or type(db.alerts) ~= "table" then
        return
    end
    normalizeGroundEffectsForAlerts(db, db.alerts, appendWarnings)
end

local function normalizeProfileGroundEffects(db)
    local profiles = db and db.profiles
    local classes = type(profiles) == "table" and profiles.classes or nil
    if type(classes) ~= "table" then
        return
    end
    for classToken, profile in pairs(classes) do
        if isValidClassToken(classToken) and type(profile) == "table" then
            local alerts = profile.alerts
            if type(alerts) == "table" then
                normalizeGroundEffectsForAlerts(db, alerts, false)
            end
        end
    end
end

local function migrateV3ToV4(db)
    db.migrationBackups = type(db.migrationBackups) == "table" and db.migrationBackups or {}
    if db.migrationBackups.groundEffectsV3 == nil then
        db.migrationBackups.groundEffectsV3 = copySerializable(db.alerts and db.alerts.groundEffects or {})
    end
    if db.migrationBackups.cooldownVisualV3 == nil then
        local config = type(db.config) == "table" and db.config or {}
        db.migrationBackups.cooldownVisualV3 = copySerializable({
            cooldownShadow = config.cooldownShadow,
            cooldownSwipeAlpha = config.cooldownSwipeAlpha,
            nativeAuraDualCountdownProbe = config.nativeAuraDualCountdownProbe,
        })
    end

    normalizeGroundEffects(db, true)
    db.config = type(db.config) == "table" and db.config or {}
    local legacyAlpha = db.config.cooldownShadow
    local alpha = db.config.cooldownSwipeAlpha
    if not EAM.Util.isSafeNumber(alpha) then
        alpha = type(legacyAlpha) == "number" and EAM.Util.isSafeNumber(legacyAlpha) and legacyAlpha or 1
    end
    if alpha < 0 then
        alpha = 0
    elseif alpha > 1 then
        alpha = 1
    end
    db.config.cooldownSwipeAlpha = alpha
    db.config.nativeAuraDualCountdownProbe = db.config.nativeAuraDualCountdownProbe == true
    db.schemaVersion = 4
end

local ALERT_LIST_NAMES = {
    "playerAuras",
    "targetAuras",
    "spellCooldowns",
    "itemCooldowns",
    "groundEffects",
}

local function alertListsHaveEntries(alerts)
    if type(alerts) ~= "table" then
        return false
    end
    for index = 1, #ALERT_LIST_NAMES do
        local list = alerts[ALERT_LIST_NAMES[index]]
        if type(list) == "table" and next(list) ~= nil then
            return true
        end
    end
    return false
end

local function migrateV4ToV5(db)
    db.migrationBackups = type(db.migrationBackups) == "table" and db.migrationBackups or {}
    local sourceAlerts = type(db.alerts) == "table" and db.alerts or createAlertLists()
    if db.migrationBackups.globalAlertsV4 == nil then
        db.migrationBackups.globalAlertsV4 = copySerializable(sourceAlerts) or createAlertLists()
    end

    db.profiles = type(db.profiles) == "table" and db.profiles or {}
    db.profiles.classes = type(db.profiles.classes) == "table" and db.profiles.classes or {}
    local classToken = getPlayerClassToken()
    if classToken then
        local profile = ensureClassProfile(db, classToken)
        if profile and not alertListsHaveEntries(profile.alerts) then
            profile.alerts = copySerializable(sourceAlerts) or createAlertLists()
            ensureClassProfile(db, classToken)
            profile.defaultsSeeded = alertListsHaveEntries(sourceAlerts)
            profile.legacyImportVersion = 0
            appendProfileWarning(db, "globalAlertsV4AssignedToActiveClass:" .. classToken)
        end
    else
        db.profiles.unassignedLegacy = copySerializable(sourceAlerts) or createAlertLists()
        appendProfileWarning(db, "globalAlertsV4AwaitingClassAssignment")
    end

    db.config = type(db.config) == "table" and db.config or {}
    local moduleToggles = type(db.config.moduleToggles) == "table" and db.config.moduleToggles or {}
    db.config.moduleToggles = moduleToggles
    for key, defaultValue in pairs(defaults.config.moduleToggles) do
        if type(moduleToggles[key]) ~= "boolean" then
            moduleToggles[key] = defaultValue
        end
    end
    if type(db.config.enableItemCooldown) == "boolean" then
        moduleToggles.itemCooldown = db.config.enableItemCooldown
    end
    db.config.enableItemCooldown = moduleToggles.itemCooldown

    db.alerts = nil
    db.schemaVersion = 5
end

local function migrateV5ToV6(db)
    db.migrationBackups = type(db.migrationBackups) == "table" and db.migrationBackups or {}
    if db.migrationBackups.playerResourceFlagsV5 == nil then
        local sourceConfig = type(db.config) == "table" and db.config or {}
        local legacyFlags = {}
        local legacyKeys = {
            "powerHoly", "powerShard", "powerCombo", "powerChi", "powerRage",
            "powerInsanity", "powerMaelstrom", "powerRunic", "powerAstral",
            "powerEnergy", "powerFocus", "powerArcane", "powerRunes", "powerFury", "powerPain",
            "powerMana", "powerEssence", "powerVigor", "powerLifebloom", "powerPetFocus",
            "powerPetEnergy", "powerFrenzy",
        }
        for index = 1, #legacyKeys do
            local key = legacyKeys[index]
            if type(sourceConfig[key]) == "boolean" then
                legacyFlags[key] = sourceConfig[key]
            end
        end
        db.migrationBackups.playerResourceFlagsV5 = legacyFlags
    end
    db.profiles = type(db.profiles) == "table" and db.profiles or {}
    db.profiles.classes = type(db.profiles.classes) == "table" and db.profiles.classes or {}
    for classToken, profile in pairs(db.profiles.classes) do
        if isValidClassToken(classToken) and type(profile) == "table" then
            ensureClassProfile(db, classToken)
        end
    end
    db.schemaVersion = EAM.Constants.SCHEMA_VERSION
end
local MIGRATIONS = {
    [1] = migrateV1ToV2,
    [2] = migrateV2ToV3,
    [3] = migrateV3ToV4,
    [4] = migrateV4ToV5,
    [5] = migrateV5ToV6,
}

local function runMigrations(db)
    local version = tonumber(db.schemaVersion) or 1
    if version > EAM.Constants.SCHEMA_VERSION then
        return false, "futureSchemaPreserved", version
    end

    while version < EAM.Constants.SCHEMA_VERSION do
        local migration = MIGRATIONS[version]
        if not migration then
            db.migrationWarnings = type(db.migrationWarnings) == "table" and db.migrationWarnings or {}
            db.migrationWarnings[#db.migrationWarnings + 1] = "migrationPathMissing"
            return false, "migrationPathMissing", version
        end
        local rollback = copySerializable(db)
        local ok = pcall(migration, db)
        if not ok then
            restoreSerializable(db, rollback)
            db.migrationWarnings = type(db.migrationWarnings) == "table" and db.migrationWarnings or {}
            db.migrationWarnings[#db.migrationWarnings + 1] = "migrationFailed"
            return false, "migrationFailed", version
        end
        version = tonumber(db.schemaVersion) or version
    end
    return true
end

local function activateClassProfile(db)
    local classToken = getPlayerClassToken()
    SavedVariables.activeClassToken = classToken
    if not classToken then
        return nil, nil, "classUnavailable"
    end

    local profile = ensureClassProfile(db, classToken)
    local profiles = db.profiles
    local unassigned = type(profiles) == "table" and profiles.unassignedLegacy or nil
    if type(unassigned) == "table" and profile and not alertListsHaveEntries(profile.alerts) then
        profile.alerts = copySerializable(unassigned) or createAlertLists()
        ensureClassProfile(db, classToken)
        profile.defaultsSeeded = alertListsHaveEntries(unassigned)
        profiles.unassignedLegacy = nil
        appendProfileWarning(db, "unassignedLegacyAssignedToActiveClass:" .. classToken)
    end
    return profile, classToken, "active"
end

SavedVariables.defaults = defaults

local function ensureTable(parent, key)
    if type(parent[key]) ~= "table" then
        parent[key] = {}
    end
    return parent[key]
end

local function normalizePositiveInteger(value)
    local numberValue = tonumber(value)
    if not numberValue or numberValue <= 0 then
        return nil
    end
    numberValue = mathFloor(numberValue)
    return numberValue > 0 and numberValue or nil
end

local AURA_SOUND_TRIGGER_KEYS = {
    "added",
    "applicationsIncreased",
    "removed",
}

local function normalizeAuraSoundEntry(value)
    if type(value) ~= "table" then
        return nil
    end

    local soundFileID = normalizePositiveInteger(value.soundFileID)
    local soundFileName = type(value.soundFileName) == "string" and value.soundFileName or nil
    if soundFileName and not soundFileName:find("%S") then
        soundFileName = nil
    end
    if not soundFileID and not soundFileName then
        return nil
    end

    local normalized = {}
    if soundFileID then
        normalized.soundFileID = soundFileID
    else
        normalized.soundFileName = soundFileName
    end
    if type(value.outputChannel) == "string" and value.outputChannel:find("%S") then
        normalized.outputChannel = value.outputChannel
    end
    return normalized
end

local function normalizeAuraSound(value)
    if type(value) ~= "table" then
        return nil
    end

    local normalized = {}
    local count = 0
    for index = 1, #AURA_SOUND_TRIGGER_KEYS do
        local key = AURA_SOUND_TRIGGER_KEYS[index]
        local entry = normalizeAuraSoundEntry(value[key])
        if entry then
            normalized[key] = entry
            count = count + 1
        end
    end
    return count > 0 and normalized or nil
end

local function normalizeAlertPriority(value)
    local numberValue = tonumber(value)
    if not numberValue then
        return 10
    end
    numberValue = mathFloor(numberValue)
    if numberValue < 1 then
        return 1
    end
    if numberValue > 20 then
        return 20
    end
    return numberValue
end

local function normalizePlayerAuraUnitScope(value)
    if value == "PLAYER_ONLY" or value == "PET_ONLY" or value == "PLAYER_AND_PET" then
        return value
    end
    return "PLAYER_AND_PET"
end
SavedVariables.normalizePlayerAuraUnitScope = normalizePlayerAuraUnitScope

local function normalizeAuraPriorityList(list, applyDefaultUnitScope)
    if type(list) ~= "table" then
        return false
    end
    local changed = false
    for _, alert in pairs(list) do
        if type(alert) == "table" then
            local normalized = normalizeAlertPriority(alert.priority)
            if alert.priority ~= normalized then
                alert.priority = normalized
                changed = true
            end
            if applyDefaultUnitScope then
                local scope = normalizePlayerAuraUnitScope(alert.unitScope)
                if alert.unitScope ~= scope then
                    alert.unitScope = scope
                    changed = true
                end
            end
        end
    end
    return changed
end

local function normalizeAuraPriorities(db)
    local changed = false
    local profiles = db and db.profiles
    local classes = type(profiles) == "table" and profiles.classes or nil
    if type(classes) == "table" then
        for classToken, profile in pairs(classes) do
            if isValidClassToken(classToken) and type(profile) == "table" then
                local alerts = profile.alerts
                if type(alerts) == "table" then
                    if normalizeAuraPriorityList(alerts.playerAuras, true) then
                        changed = true
                    end
                    if normalizeAuraPriorityList(alerts.targetAuras, false) then
                        changed = true
                    end
                end
            end
        end
    elseif type(db and db.alerts) == "table" then
        changed = normalizeAuraPriorityList(db.alerts.playerAuras, true)
        if normalizeAuraPriorityList(db.alerts.targetAuras, false) then
            changed = true
        end
    end
    return changed
end

local function normalizeAuraSoundList(list)
    if type(list) ~= "table" then
        return false
    end
    local changed = false
    for _, alert in pairs(list) do
        if type(alert) == "table" and alert.sound ~= nil then
            local normalized = normalizeAuraSound(alert.sound)
            if not serializableValuesEqual(alert.sound, normalized) then
                alert.sound = normalized
                changed = true
            end
        end
    end
    return changed
end

local function normalizeProfileAuraSounds(db)
    local changed = false
    local profiles = db and db.profiles
    local classes = type(profiles) == "table" and profiles.classes or nil
    if type(classes) == "table" then
        for classToken, profile in pairs(classes) do
            if isValidClassToken(classToken) and type(profile) == "table" then
                local alerts = profile.alerts
                if type(alerts) == "table" then
                    if normalizeAuraSoundList(alerts.playerAuras) then
                        changed = true
                    end
                    if normalizeAuraSoundList(alerts.targetAuras) then
                        changed = true
                    end
                end
            end
        end
    elseif type(db and db.alerts) == "table" then
        changed = normalizeAuraSoundList(db.alerts.playerAuras)
        if normalizeAuraSoundList(db.alerts.targetAuras) then
            changed = true
        end
    end
    if changed then
        appendMigrationWarning(db, "invalidAuraSoundNormalized")
    end
    return changed
end

local function normalizeTimerColorCurve(db)
    local config = db and db.config
    if type(config) ~= "table" then
        return false
    end
    if type(config.timerColorCurve) ~= "table" then
        config.timerColorCurve = copySerializable(defaults.config.timerColorCurve)
        return true
    end
    local tcc = config.timerColorCurve
    if tcc.enabled == nil then
        tcc.enabled = true
    end
    if type(tcc.stages) ~= "table" then
        tcc.stages = copySerializable(defaults.config.timerColorCurve.stages)
    end
    if type(tcc.normalColor) ~= "table" then
        tcc.normalColor = { 1.0, 1.0, 1.0, 1.0 }
    end
    return false
end

local function normalizeCurveFeatures(db)
    local config = db and db.config
    if type(config) ~= "table" then
        return false
    end
    if config.cooldownProgressCurve ~= "LINEAR"
        and config.cooldownProgressCurve ~= "CUBIC"
        and config.cooldownProgressCurve ~= "COSINE"
    then
        config.cooldownProgressCurve = "LINEAR"
    end
    if config.resourceDynamicColor == nil then
        config.resourceDynamicColor = true
    end
    if config.lowHealthFlash == nil then
        config.lowHealthFlash = true
    end
    if type(config.lowHealthThreshold) ~= "number" or config.lowHealthThreshold <= 0 or config.lowHealthThreshold >= 1 then
        config.lowHealthThreshold = 0.35
    end
    if config.auraStackBar == nil then
        config.auraStackBar = true
    end
    if config.showApplicationBar == nil then
        config.showApplicationBar = (config.auraStackBar ~= nil) and config.auraStackBar or true
    end
    if type(config.applicationBarMax) ~= "number" or config.applicationBarMax < 1 or config.applicationBarMax > 20 then
        config.applicationBarMax = 5
    end
    if type(config.applicationBarMin) ~= "number" or config.applicationBarMin < 1 or config.applicationBarMin > 20 then
        config.applicationBarMin = (type(config.minApplications) == "number") and config.minApplications or 1
    end
    if config.showDurationBar == nil then
        config.showDurationBar = false
    end
    if type(config.audioThrottle) ~= "number" or config.audioThrottle < 0.05 or config.audioThrottle > 5.0 then
        config.audioThrottle = 0.3
    end
    if type(config.minApplications) ~= "number" or config.minApplications < 1 or config.minApplications > 20 then
        config.minApplications = 1
    end
    if config.overdriveGlow == nil then
        config.overdriveGlow = true
    end
    return false
end

local function buildAlertID(kind, unit, spellID, itemID, slotID)
    if kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
        if slotID then
            return kind .. ":slot:" .. slotID
        end
        if not itemID then
            return nil
        end
        return kind .. ":item:" .. itemID
    end

    if not spellID then
        return nil
    end

    return kind .. ":" .. (unit or "player") .. ":" .. spellID
end

local function getAlertList(db, kind, unit, classToken)
    if not db then
        return nil
    end

    local alerts = nil
    if type(db.profiles) == "table" then
        alerts = getProfileAlerts(db, classToken, true)
    elseif type(db.alerts) == "table" then
        alerts = db.alerts
    else
        alerts = getProfileAlerts(db, classToken, true)
    end
    if type(alerts) ~= "table" then
        return nil
    end
    if kind == EAM.Constants.ALERT_KIND_AURA then
        if unit == "target" then
            return ensureTable(alerts, "targetAuras")
        end
        return ensureTable(alerts, "playerAuras")
    elseif kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN then
        return ensureTable(alerts, "spellCooldowns")
    elseif kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
        return ensureTable(alerts, "itemCooldowns")
    elseif kind == "groundEffect" then
        return ensureTable(alerts, "groundEffects")
    end

    return nil
end

local function stampLastSaved(db)
    local target = db or EAM.db or EAM_DB
    if type(target) ~= "table" then return end
    target.meta = target.meta or {}
    if date then
        local ok, dateStr = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok and type(dateStr) == "string" then
            target.meta.lastSavedAt = dateStr
        end
    end
    if time then
        local ok, epoch = pcall(time)
        if ok and type(epoch) == "number" then
            target.meta.lastSavedEpoch = epoch
        end
    end
    local getBuild = (api and api.GetBuildInfo) or GetBuildInfo
    if type(getBuild) == "function" then
        local ok, ver, build, dateStr, iface = pcall(getBuild)
        if ok then
            target.meta.clientBuild = build
            target.meta.clientInterface = iface
        end
    end
    target.meta.addonVersion = "12.1.0"
end
SavedVariables.stampLastSaved = stampLastSaved

local function touchRevision(db)
    if not db then
        return
    end
    db.revision = (db.revision or 0) + 1
    stampLastSaved(db)
end

local function copyMissingDefaults(target, source)
    for key, value in pairs(source) do
        if type(value) == "table" then
            local child = ensureTable(target, key)
            copyMissingDefaults(child, value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function normalizePlayerResourceKey(resourceKey)
    if type(resourceKey) == "string" then
        local normalizedKey = string.upper(resourceKey)
        local definition = PLAYER_RESOURCE_BY_KEY[normalizedKey]
        if definition then
            return definition
        end
        if PLAYER_RESOURCE_LEGACY_ALIAS_COLLISIONS[normalizedKey] then
            return nil, "ambiguousResourceKey"
        end
        return PLAYER_RESOURCE_BY_LEGACY_KEY[normalizedKey]
    end
    local powerType = tonumber(resourceKey)
    return powerType and PLAYER_RESOURCE_BY_POWER_TYPE[mathFloor(powerType)] or nil
end

local function getLegacyPlayerResourceEnabled(db, definition)
    local config = type(db) == "table" and db.config or nil
    if type(config) == "table" and type(config[definition.legacyKey]) == "boolean" then
        return config[definition.legacyKey], "legacy"
    elseif type(config) == "table" and definition.key == "ESSENCE" and type(config.powerVigor) == "boolean" then
        return config.powerVigor, "legacy"
    end
    return true, "default"
end

local function getRawPlayerResourceProfile(db, classToken)
    local profiles = type(db) == "table" and db.profiles or nil
    local classes = type(profiles) == "table" and profiles.classes or nil
    local profile = type(classes) == "table" and classes[classToken] or nil
    return type(profile) == "table" and profile or nil
end

local function copyPlayerResourceSetting(target, source)
    if type(source) ~= "table" then
        return target
    end
    for index = 1, #PLAYER_RESOURCE_SETTING_FIELDS do
        local field = PLAYER_RESOURCE_SETTING_FIELDS[index]
        if source[field] ~= nil then
            target[field] = source[field]
        end
    end
    return target
end

local function buildPlayerResourceValue(db, classToken, specializationID, definition)
    local profile = getRawPlayerResourceProfile(db, classToken)
    local resources = nil
    if profile then
        resources = type(profile.resources) == "table"
            and normalizePlayerResourceConfig(profile.resources)
            or createPlayerResourceConfigFromLegacy(db)
    end
    local classDefaults = resources and resources.classDefaults or nil
    local effective = createPlayerResourceSetting(definition.defaultOrder, definition)
    if resources and resources.globalDefaults then
        copyPlayerResourceSetting(effective, resources.globalDefaults)
    end
    local source = "class"
    local enabled = classDefaults and classDefaults.enabled[definition.key]
    if type(enabled) ~= "boolean" then
        enabled, source = getLegacyPlayerResourceEnabled(db, definition)
    end
    effective.enabled = enabled
    if classDefaults and classDefaults.settings then
        copyPlayerResourceSetting(effective, classDefaults.settings[definition.key])
    end

    local specKey = normalizePositiveInteger(specializationID)
    local specScope = resources and specKey and resources.specs[specKey] or nil
    if type(specScope) == "table" then
        if type(specScope.enabled[definition.key]) == "boolean" then
            effective.enabled = specScope.enabled[definition.key]
            source = "spec"
        end
        local specSetting = specScope.settings and specScope.settings[definition.key]
        if type(specSetting) == "table" then
            copyPlayerResourceSetting(effective, specSetting)
            source = "spec"
        end
    end

    effective.key = definition.key
    effective.powerType = definition.powerType
    effective.source = source
    effective.classToken = classToken
    effective.specializationID = specKey
    return effective, specKey
end
local function addAlert(list, kind, spellID, itemID, unit, sourceTable, sourceKey, options)
    if type(list) ~= "table" then
        return false
    end

    local id = buildAlertID(kind, unit, spellID, itemID)
    if not id then
        return false
    end

    if list[id] then
        return false
    end

    list[id] = {
        id = id,
        kind = kind,
        spellID = spellID,
        itemID = itemID,
        unit = unit,
        enabled = options and options.enable ~= false,
        fromPlayer = options and options.self == true,
        legacy = {
            tableName = sourceTable,
            key = sourceKey,
        },
    }
    return true
end

local function importSpellTable(target, source, kind, unit, tableName)
    if type(source) ~= "table" then
        return 0, 0
    end

    local imported = 0
    local skipped = 0
    for spellID, options in pairs(source) do
        local numericID = tonumber(spellID)
        if numericID then
            if addAlert(target, kind, numericID, nil, unit, tableName, spellID, options) then
                imported = imported + 1
            end
        else
            skipped = skipped + 1
        end
    end

    return imported, skipped
end

local function importLegacyTables(db)
    local report = SavedVariables.migrationReport
    local classToken = SavedVariables.activeClassToken
    local alerts, profile = getProfileAlerts(db, classToken, true)
    if not alerts or not profile or (tonumber(profile.legacyImportVersion) or 0) >= 1 then
        return 0, 0
    end

    local playerAuras = alerts.playerAuras
    local targetAuras = alerts.targetAuras
    local spellCooldowns = alerts.spellCooldowns
    local totalImported = 0
    local totalSkipped = 0
    local imported, skipped
    if type(EA_Items) == "table" then
        imported, skipped = importSpellTable(playerAuras, EA_Items[classToken], "aura", "player", "EA_Items")
        totalImported = totalImported + imported
        totalSkipped = totalSkipped + skipped
        imported, skipped = importSpellTable(playerAuras, EA_Items.OTHER, "aura", "player", "EA_Items")
        totalImported = totalImported + imported
        totalSkipped = totalSkipped + skipped
    end

    if type(EA_AltItems) == "table" then
        imported, skipped = importSpellTable(playerAuras, EA_AltItems[classToken], "aura", "player", "EA_AltItems")
        totalImported = totalImported + imported
        totalSkipped = totalSkipped + skipped
    end

    if type(EA_TarItems) == "table" then
        imported, skipped = importSpellTable(targetAuras, EA_TarItems[classToken], "aura", "target", "EA_TarItems")
        totalImported = totalImported + imported
        totalSkipped = totalSkipped + skipped
    end

    if type(EA_ScdItems) == "table" then
        imported, skipped = importSpellTable(spellCooldowns, EA_ScdItems[classToken], "spellCooldown", "player", "EA_ScdItems")
        totalImported = totalImported + imported
        totalSkipped = totalSkipped + skipped
    end

    profile.legacyImportVersion = 1
    report.imported = report.imported + totalImported
    report.skipped = report.skipped + totalSkipped
    if totalImported > 0 then
        touchRevision(db)
    end
    return totalImported, totalSkipped
end

local function seedActiveProfileDefaults(profile, classToken)
    if not profile or profile.defaultsSeeded == true then
        return false, "alreadySeeded"
    end
    local function loadDefaultList(sourceList)
        if type(sourceList) ~= "table" then
            return
        end
        for index = 1, #sourceList do
            local spell = sourceList[index]
            if type(spell) == "table" then
                local opts = {
                    enabled = spell.enable ~= false,
                    fromPlayer = false,
                    glowOnApply = spell.glowOnApply,
                    glowOnUsable = spell.glowOnUsable,
                    pandemicTime = spell.pandemicTime,
                    maxStacksAlert = spell.maxStacksAlert,
                    minStacksAlert = spell.minStacksAlert,
                    grayOnMove = spell.grayOnMove,
                    moveBuffs = spell.moveBuffs,
                    showValue = spell.showValue,
                }
                if spell.type == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
                    SavedVariables.addAlert(spell.type, spell.unit, nil, spell.id, opts)
                elseif spell.type == EAM.Constants.ALERT_KIND_AURA
                    or spell.type == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN
                    or spell.type == EAM.Constants.ALERT_KIND_GROUND_EFFECT
                then
                    SavedVariables.addAlert(spell.type, spell.unit, spell.id, nil, opts)
                end
            end
        end
    end

    if EAM.isForever and EAM.Data and EAM.Data.ForeverCatalog and type(EAM.Data.ForeverCatalog.GetDefaultAlerts) == "function" then
        local foreverDefaults = EAM.Data.ForeverCatalog.GetDefaultAlerts(classToken)
        if type(foreverDefaults) == "table" and #foreverDefaults > 0 then
            profile.defaultsSeeded = true
            loadDefaultList(foreverDefaults)
            return true, "seededForever"
        end
    end

    local spellArray = EAM.Data and EAM.Data.SpellArray
    local classData = spellArray and spellArray[classToken]
    if type(classData) ~= "table" then
        return false, "classDefaultsUnavailable"
    end

    profile.defaultsSeeded = true
    loadDefaultList(classData.general)
    for specializationIndex = 1, 4 do
        loadDefaultList(classData[specializationIndex])
    end
    return true, "seeded"
end

local function normalizeLayout(db)
    if type(db) ~= "table" then return end
    db.layout = type(db.layout) == "table" and db.layout or {}
    local layout = db.layout

    if type(layout.frames) ~= "table" then
        layout.frames = {}
        for fName, fDef in pairs(defaults.layout.frames) do
            layout.frames[fName] = {
                growDirection = fDef.growDirection,
                x = fDef.x,
                y = fDef.y,
                point = fDef.point,
                columns = fDef.columns or 8,
            }
        end
        -- 舊的全域坐標映射給自身光環 (selfAura)
        if layout.x and layout.y then
            layout.frames.selfAura.x = layout.x
            layout.frames.selfAura.y = layout.y
            layout.frames.selfAura.point = layout.point or "CENTER"
            layout.x = nil
            layout.y = nil
            layout.point = nil
        end
    else
        for fName, fDef in pairs(defaults.layout.frames) do
            if not layout.frames[fName] then
                layout.frames[fName] = {
                    growDirection = fDef.growDirection,
                    x = fDef.x,
                    y = fDef.y,
                    point = fDef.point,
                    columns = fDef.columns or 8,
                }
            end
        end
    end

    local iconSize = (type(db.config) == "table" and db.config.iconSize) or layout.iconSize or 40
    local uCenterX, uCenterY
    if UIParent and type(UIParent.GetCenter) == "function" then
        uCenterX, uCenterY = UIParent:GetCenter()
    elseif type(GetScreenWidth) == "function" and type(GetScreenHeight) == "function" then
        local sw, sh = GetScreenWidth(), GetScreenHeight()
        if sw and sh and sw > 0 and sh > 0 then
            uCenterX = sw / 2
            uCenterY = sh / 2
        end
    end

    for fName, cfg in pairs(layout.frames) do
        if type(cfg) == "table" then
            if type(cfg.columns) ~= "number" or cfg.columns < 1 then
                cfg.columns = 8
            end
            -- 自動校正或相容舊有存檔的 BOTTOMLEFT 錨點為 CENTER
            if type(cfg.point) == "string" and string.upper(cfg.point) == "BOTTOMLEFT" then
                local fDef = defaults.layout.frames[fName]
                if uCenterX and uCenterY and type(cfg.x) == "number" and type(cfg.y) == "number" then
                    cfg.x = (cfg.x + iconSize / 2) - uCenterX
                    cfg.y = (cfg.y + iconSize / 2) - uCenterY
                else
                    cfg.x = (fDef and fDef.x) or 0
                    cfg.y = (fDef and fDef.y) or 0
                end
                cfg.point = "CENTER"
            end
        end
    end
end
SavedVariables.normalizeLayout = normalizeLayout

function SavedVariables.initialize()
    EAM_DB = EAM_DB or {}
    local migrated, migrationReason, sourceVersion = runMigrations(EAM_DB)
    if not migrated and migrationReason == "futureSchemaPreserved" then
        SavedVariables.migrationReport.futureSchemaPreserved = true
        SavedVariables.migrationReport.futureSchemaVersion = sourceVersion
        local runtimeDB = copySerializable(defaults)
        runtimeDB.migrationWarnings = { "futureSchemaPreserved" }
        runtimeDB.futureSchemaSourceVersion = sourceVersion
        EAM.db = runtimeDB
        SavedVariables.activeClassToken = getPlayerClassToken()
        if SavedVariables.activeClassToken then
            ensureClassProfile(runtimeDB, SavedVariables.activeClassToken)
        end
        return runtimeDB
    end

    copyMissingDefaults(EAM_DB, defaults)
    EAM.db = EAM_DB
    local activeProfile, activeClassToken = activateClassProfile(EAM_DB)
    normalizeLanguageConfig(EAM_DB)
    normalizeThemeConfig(EAM_DB)
    normalizeFontFamilyConfig(EAM_DB)
    normalizeModuleToggles(EAM_DB)
    normalizeChargeBarConfig(EAM_DB)
    normalizeTextLayout(EAM_DB, false)
    normalizeGroundEffects(EAM_DB, false)
    normalizeProfileGroundEffects(EAM_DB)
    normalizeCooldownBehaviorLists(EAM_DB)
    normalizeAuraPriorities(EAM_DB)
    normalizeProfileAuraSounds(EAM_DB)
    normalizeTimerColorCurve(EAM_DB)
    normalizeCurveFeatures(EAM_DB)
    normalizeCooldownSwipeConfig(EAM_DB)
    normalizeBorderConfig(EAM_DB)

    -- 多框架升級相容與舊坐標遷移
    normalizeLayout(EAM_DB)

    importLegacyTables(EAM_DB)
    seedActiveProfileDefaults(activeProfile, activeClassToken)
    stampLastSaved(EAM_DB)

    local Performance = EAM.Modules and EAM.Modules.Performance
    if Performance and Performance.loadFromDB then
        Performance.loadFromDB(EAM_DB)
    end

    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and router.register then
        router.register("PLAYER_LOGOUT", function()
            local perf = EAM.Modules and EAM.Modules.Performance
            if perf and perf.saveToDB then
                perf.saveToDB(EAM.db or EAM_DB)
            end
            stampLastSaved(EAM.db or EAM_DB)
        end)
    end

    return EAM_DB
end

function SavedVariables.saveHotPathMetrics(db)
    local perf = EAM.Modules and EAM.Modules.Performance
    if perf and perf.saveToDB then
        perf.saveToDB(db or EAM.db or EAM_DB)
    end
end

function SavedVariables.getPlayerResourceConfig(resourceKey, specializationID)
    local db = EAM.db
    if type(db) ~= "table" then
        return nil, "dbUnavailable"
    end
    local definition, keyReason = normalizePlayerResourceKey(resourceKey)
    if not definition then
        return nil, keyReason or "invalidResourceKey"
    end
    local classToken = SavedVariables.activeClassToken or getPlayerClassToken()
    if not isValidClassToken(classToken) then
        return nil, "classUnavailable"
    end
    return buildPlayerResourceValue(db, classToken, specializationID, definition)
end

local function validatePlayerResourcePatchValue(field, value)
    if field == "displayMode" then
        if PLAYER_RESOURCE_DISPLAY_MODES[value] then
            return true, value
        end
        return false, nil, "invalidResourceDisplayMode"
    end
    if field == "orientation" then
        if PLAYER_RESOURCE_ORIENTATIONS[value] then
            return true, value
        end
        return false, nil, "invalidResourceOrientation"
    end
    if field == "attachTo" then
        if PLAYER_RESOURCE_ATTACH_TARGETS[value] then
            return true, value
        end
        return false, nil, "invalidResourceAttachTarget"
    end
    if field == "anchor" or field == "position" then
        if PLAYER_RESOURCE_ANCHOR_POINTS[value] then
            return true, value
        end
        return false, nil, "invalidResourceAnchorPoint"
    end
    if field == "colorMode" then
        if VALID_RESOURCE_COLOR_MODES[value] then
            return true, value
        end
        return false, nil, "invalidResourceColorMode"
    end
    if field == "alertOperator" then
        if VALID_RESOURCE_ALERT_OPERATORS[value] then
            return true, value
        end
        return false, nil, "invalidResourceAlertOperator"
    end
    if field == "fontFamily" then
        local normalized = normalizePlayerResourceFontFamily(value, false)
        if normalized then
            return true, normalized
        end
        return false, nil, "invalidResourceFontFamily"
    end
    if PLAYER_RESOURCE_BOOLEAN_FIELDS[field] then
        if type(value) == "boolean" then
            return true, value
        end
        return false, nil, "invalidResourceBoolean"
    end
    if PLAYER_RESOURCE_NUMBER_LIMITS[field] then
        if type(value) ~= "number" or value ~= value
            or value == math.huge or value == -math.huge
        then
            return false, nil, "invalidResourceNumber"
        end
        return true, boundedPlayerResourceNumber(value, field, nil)
    end
    return false, nil, "invalidResourceField"
end

local function playerResourceScopeIsEmpty(scope)
    return type(scope) ~= "table"
        or (next(scope.enabled) == nil and next(scope.settings) == nil)
end

function SavedVariables.updatePlayerResourceConfig(resourceKey, patch, specializationID)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local definition, keyReason = normalizePlayerResourceKey(resourceKey)
    if not definition then
        return false, keyReason or "invalidResourceKey"
    end
    if type(patch) ~= "table" then
        return false, "invalidResourcePatch"
    end
    local classToken = SavedVariables.activeClassToken or getPlayerClassToken()
    if not isValidClassToken(classToken) then
        return false, "classUnavailable"
    end
    local specKey = normalizePositiveInteger(specializationID)
    if specializationID ~= nil and not specKey then
        return false, "invalidSpecializationID"
    end

    local resetToClass = patch.resetToClass
    if resetToClass ~= nil and type(resetToClass) ~= "boolean" then
        return false, "invalidResourceReset"
    end
    local normalizedPatch = {}
    local fieldCount = 0
    for field, value in pairs(patch) do
        if field == "resetToClass" then
            -- handled after validation
        elseif field == "enabled" then
            if type(value) ~= "boolean" then
                return false, "invalidResourceEnabled"
            end
            normalizedPatch.enabled = value
            fieldCount = fieldCount + 1
        else
            local valid, normalized, reason = validatePlayerResourcePatchValue(field, value)
            if not valid then
                return false, reason
            end
            normalizedPatch[field] = normalized
            fieldCount = fieldCount + 1
        end
    end
    if resetToClass == true then
        if not specKey or fieldCount > 0 then
            return false, "invalidResourceResetScope"
        end
    elseif fieldCount == 0 then
        return false, "invalidResourcePatch"
    end

    local profile = ensureClassProfile(db, classToken)
    if not profile then
        return false, "profileUnavailable"
    end
    local resources = normalizePlayerResourceConfig(profile.resources)
    local before = copySerializable(resources)
    local classEffective = buildPlayerResourceValue(db, classToken, nil, definition)
    local targetScope = resources.classDefaults

    if specKey then
        targetScope = resources.specs[specKey]
        if type(targetScope) ~= "table" then
            targetScope = normalizePlayerResourceScope({}, false)
            resources.specs[specKey] = targetScope
        else
            targetScope = normalizePlayerResourceScope(targetScope, false)
        end
    end

    if resetToClass == true then
        targetScope.enabled[definition.key] = nil
        targetScope.settings[definition.key] = nil
    else
        if normalizedPatch.enabled ~= nil then
            if specKey and normalizedPatch.enabled == classEffective.enabled then
                targetScope.enabled[definition.key] = nil
            else
                targetScope.enabled[definition.key] = normalizedPatch.enabled
            end
        end
        local targetSetting = targetScope.settings[definition.key]
        if type(targetSetting) ~= "table" then
            targetSetting = {}
            targetScope.settings[definition.key] = targetSetting
        end
        for index = 1, #PLAYER_RESOURCE_SETTING_FIELDS do
            local field = PLAYER_RESOURCE_SETTING_FIELDS[index]
            local value = normalizedPatch[field]
            if value ~= nil then
                if specKey and value == classEffective[field] then
                    targetSetting[field] = nil
                else
                    targetSetting[field] = value
                end
            end
        end
        if specKey and next(targetSetting) == nil then
            targetScope.settings[definition.key] = nil
        end
    end

    if specKey and playerResourceScopeIsEmpty(targetScope) then
        resources.specs[specKey] = nil
    end
    if serializableValuesEqual(before, resources) then
        return false, "unchanged", db.revision
    end

    local newEffective = buildPlayerResourceValue(db, classToken, specKey, definition)
    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router then
        router.fire(
            "EAM_PLAYER_RESOURCE_CONFIG_CHANGED",
            definition.key,
            newEffective,
            db.revision,
            specKey
        )
    end
    return true, "updated", db.revision, newEffective
end

function SavedVariables.buildAlertID(kind, unit, spellID, itemID, slotID)
    return buildAlertID(kind, unit, spellID, itemID, slotID)
end

function SavedVariables.getActiveClassToken()
    return SavedVariables.activeClassToken
end

function SavedVariables.getClassProfile(classToken, db)
    if not isValidClassToken(classToken) then
        return nil
    end
    local _, profile = getProfileAlerts(db or EAM.db, classToken, false)
    return profile
end

function SavedVariables.getActiveAlerts(db)
    local targetDB = db or EAM.db
    local alerts = getProfileAlerts(targetDB, SavedVariables.activeClassToken, false)
    if type(alerts) == "table" then
        return alerts
    end
    return type(targetDB) == "table" and targetDB.alerts or nil
end

function SavedVariables.getAlertList(kind, unit, classToken)
    return getAlertList(EAM.db, kind, unit, classToken)
end

function SavedVariables.markRevisionChanged()
    if type(EAM.db) ~= "table" then
        return false
    end
    touchRevision(EAM.db)
    return true, EAM.db.revision
end
SavedVariables.touchRevision = SavedVariables.markRevisionChanged

function SavedVariables.updateLanguage(selection)
    local db = EAM.db
    if type(db) ~= "table" or type(db.config) ~= "table" then
        return false, "dbUnavailable"
    end

    local normalized = normalizeLanguageSelection(selection)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if db.config.language == normalized then
        if router then
            router.fire("EAM_LANGUAGE_CHANGED", normalized, db.revision, "unchanged")
        end
        return true, "unchanged"
    end

    db.config.language = normalized
    touchRevision(db)
    if router then
        router.fire("EAM_LANGUAGE_CHANGED", normalized, db.revision, "updated")
    end
    return true, "updated", db.revision
end

function SavedVariables.updateTheme(selection)
    local db = EAM.db
    if type(db) ~= "table" or type(db.config) ~= "table" then
        return false, "dbUnavailable"
    end

    local normalized = normalizeThemeSelection(selection)
    if db.config.theme == normalized then
        return true, "unchanged"
    end

    db.config.theme = normalized
    touchRevision(db)
    return true, "updated", db.revision
end

function SavedVariables.updateFontFamily(selection)
    local db = EAM.db
    if type(db) ~= "table" or type(db.config) ~= "table" then
        return false, "dbUnavailable"
    end
    local normalized = normalizeFontFamilySelection(selection)
    if db.config.fontFamily == normalized then
        return true, "unchanged", db.revision
    end
    db.config.fontFamily = normalized
    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router then
        router.fire("EAM_FONT_FAMILY_CHANGED", normalized, db.revision)
    end
    return true, "updated", db.revision
end
function SavedVariables.updateModuleToggle(key, enabled)
    local db = EAM.db
    local moduleDefaults = defaults.config.moduleToggles
    if type(db) ~= "table" or type(db.config) ~= "table" then
        return false, "dbUnavailable"
    end
    if moduleDefaults[key] == nil then
        return false, "invalidModuleKey"
    end
    if type(enabled) ~= "boolean" then
        return false, "invalidModuleValue"
    end

    local toggles = type(db.config.moduleToggles) == "table" and db.config.moduleToggles or {}
    db.config.moduleToggles = toggles
    if toggles[key] == enabled then
        return true, "unchanged", db.revision
    end

    toggles[key] = enabled
    if key == EAM.Constants.MODULE_KEYS.itemCooldown then
        db.config.enableItemCooldown = enabled
    elseif key == EAM.Constants.MODULE_KEYS.weaponEnchant then
        db.config.enableWeaponEnchant = enabled
        if type(db.weaponEnchant) == "table" then
            db.weaponEnchant.enabled = enabled
        end
    elseif key == EAM.Constants.MODULE_KEYS.totem then
        db.config.enableTotem = enabled
        if type(db.totem) == "table" then
            db.totem.enabled = enabled
        end
    elseif key == EAM.Constants.MODULE_KEYS.synergyFocus then
        db.config.enableSynergyFocus = enabled
        if type(db.synergyFocus) == "table" then
            db.synergyFocus.enabled = enabled
        end
    elseif key == EAM.Constants.MODULE_KEYS.executeAlert then
        db.config.enableExecuteAlert = enabled
        if type(db.executeAlert) == "table" then
            db.executeAlert.enabled = enabled
        end
    elseif key == EAM.Constants.MODULE_KEYS.groupCapAura then
        db.config.enableGroupCapAura = enabled
        if type(db.groupCapAura) == "table" then
            db.groupCapAura.enabled = enabled
        end
    end
    touchRevision(db)
    local router = EAM.Modules.EventRouter
    if router then
        router.fire("EAM_MODULE_TOGGLE_CHANGED", key, enabled, db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateTextLayout(kind, placement, fontSize, color)
    local db = EAM.db
    if type(db) ~= "table" or type(db.config) ~= "table" then
        return false, "dbUnavailable"
    end
    if kind ~= "timer" and kind ~= "applications" and kind ~= "spellName" then
        return false, "invalidTextLayoutKind"
    end

    normalizeTextLayout(db, false)
    local section = db.config.textLayout[kind]
    local changed = false
    if placement ~= nil then
        local normalizedPlacement = normalizeTextPlacement(placement, nil)
        if not normalizedPlacement then
            return false, "invalidTextPlacement"
        end
        if section.placement ~= normalizedPlacement then
            section.placement = normalizedPlacement
            changed = true
        end
    end
    if fontSize ~= nil then
        local fallback = (kind == "timer" and 14) or (kind == "applications" and 12) or 12
        local normalizedFontSize = normalizeTextFontSize(fontSize, fallback)
        if section.fontSize ~= normalizedFontSize then
            section.fontSize = normalizedFontSize
            changed = true
        end
        if kind == "timer" then
            db.config.fontSizeTimeVal = normalizedFontSize
        elseif kind == "applications" then
            db.config.fontSizeStack = normalizedFontSize
        elseif kind == "spellName" then
            db.config.fontSizeSpellName = normalizedFontSize
        end
    end
    if color ~= nil then
        local defaultColor = (kind == "spellName") and { 1.0, 0.95, 0.5, 1.0 } or { 1.0, 1.0, 1.0, 1.0 }
        local normalizedColor = normalizeTextColor(color, defaultColor[1], defaultColor[2], defaultColor[3], defaultColor[4])
        local curColor = section.color
        if type(curColor) ~= "table"
            or curColor[1] ~= normalizedColor[1]
            or curColor[2] ~= normalizedColor[2]
            or curColor[3] ~= normalizedColor[3]
            or curColor[4] ~= normalizedColor[4]
        then
            section.color = normalizedColor
            changed = true
        end
    end

    if not changed then
        return true, "unchanged"
    end
    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and router.fire then
        router.fire("EAM_TEXT_LAYOUT_CHANGED", kind, db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateTextColor(kind, color)
    return SavedVariables.updateTextLayout(kind, nil, nil, color)
end

function SavedVariables.updateBorderColor(styleKey, color)
    local db = EAM.db
    if not db or type(db.config) ~= "table" then return false, "dbUnavailable" end
    if type(db.config.borderColors) ~= "table" then
        db.config.borderColors = {}
    end
    if type(color) == "table" and #color >= 3 then
        db.config.borderColors[styleKey] = { color[1], color[2], color[3], color[4] or 1.0 }
        db.revision = (db.revision or 0) + 1
        return true, "updated", db.revision
    end
    return false, "invalidColor"
end

function SavedVariables.updateBorderEnabled(styleKey, enabled)
    local db = EAM.db
    if not db or type(db.config) ~= "table" then return false, "dbUnavailable" end
    if type(db.config.borderEnabled) ~= "table" then
        db.config.borderEnabled = {}
    end
    db.config.borderEnabled[styleKey] = (enabled == true)
    db.revision = (db.revision or 0) + 1
    return true, "updated", db.revision
end

function SavedVariables.resetBorderColors()
    local db = EAM.db
    if not db or type(db.config) ~= "table" then return false, "dbUnavailable" end
    db.config.showBorder = true
    db.config.borderColors = {}
    db.config.borderEnabled = {}
    for key, defaultColor in pairs(defaults.config.borderColors) do
        db.config.borderColors[key] = { defaultColor[1], defaultColor[2], defaultColor[3], defaultColor[4] or 1.0 }
        db.config.borderEnabled[key] = true
    end
    db.revision = (db.revision or 0) + 1
    return true, "updated", db.revision
end

function SavedVariables.addAlert(kind, unit, spellID, itemID, options)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end

    spellID = spellID and normalizePositiveInteger(spellID) or nil
    itemID = itemID and normalizePositiveInteger(itemID) or nil
    local slotID = options and options.slotID and normalizePositiveInteger(options.slotID) or nil
    if not slotID and kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and options and options.itemType == "SLOT" and itemID then
        slotID = normalizePositiveInteger(itemID)
        itemID = nil
    end
    local list = getAlertList(db, kind, unit)
    if not list then
        return false, "invalidKind"
    end

    if kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT then
        if spellID == 19306 or spellID == 19036 or spellID == 343292 then
            return false, nil, "invalidSpellID"
        end
    end

    local id = buildAlertID(kind, unit, spellID, itemID, slotID)
    if not id then
        return false, "invalidID"
    end

    if list[id] then
        local existing = list[id]
        local changed = false
        if existing.enabled ~= true then
            existing.enabled = true
            changed = true
        end
        if options and existing.fromPlayer ~= (options.fromPlayer == true or nil) then
            existing.fromPlayer = options.fromPlayer == true or nil
            changed = true
        end
        if kind == EAM.Constants.ALERT_KIND_AURA and options then
            local catalogScope = options.catalogScope
            if catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
                or catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS then
                if existing.catalogScope ~= catalogScope then
                    existing.catalogScope = catalogScope
                    changed = true
                end
            end
            local auraFilter = nil
            if options.auraFilter == "HELPFUL" or options.auraFilter == "HARMFUL" then
                auraFilter = options.auraFilter
            end
            if auraFilter and existing.auraFilter ~= auraFilter then
                existing.auraFilter = auraFilter
                changed = true
            end
            local fields = { "showStacks", "showName", "showCountdown" }
            for index = 1, #fields do
                local field = fields[index]
                if options[field] ~= nil and existing[field] ~= (options[field] == true) then
                    existing[field] = options[field] == true
                    changed = true
                end
            end
            if options.priority ~= nil then
                local priority = normalizeAlertPriority(options.priority)
                if existing.priority ~= priority then
                    existing.priority = priority
                    changed = true
                end
            end
            if options.sound ~= nil then
                local sound = normalizeAuraSound(options.sound)
                if not serializableValuesEqual(existing.sound, sound) then
                    existing.sound = sound
                    changed = true
                end
            end
            if options.hideAuraOutsideCombat ~= nil and existing.hideAuraOutsideCombat ~= options.hideAuraOutsideCombat then
                existing.hideAuraOutsideCombat = (type(options.hideAuraOutsideCombat) == "boolean") and options.hideAuraOutsideCombat or nil
                changed = true
            end
        end
        if kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and options then
            local durationMode = normalizeGroundDurationMode(options.durationMode)
            local manualDuration = normalizeGroundDuration(options.manualDuration, 8)
            if existing.durationMode ~= durationMode then
                existing.durationMode = durationMode
                changed = true
            end
            if existing.manualDuration ~= manualDuration then
                existing.manualDuration = manualDuration
                changed = true
            end
            if options.groundEffectPreRender ~= nil and existing.groundEffectPreRender ~= options.groundEffectPreRender then
                existing.groundEffectPreRender = (type(options.groundEffectPreRender) == "boolean") and options.groundEffectPreRender or nil
                changed = true
            end
            if options.durationMatchIndex ~= nil then
                local matchIndex = (type(options.durationMatchIndex) == "number" and options.durationMatchIndex >= 1) and math.floor(options.durationMatchIndex) or 1
                local storedMatchIndex = (matchIndex > 1) and matchIndex or nil
                if existing.durationMatchIndex ~= storedMatchIndex then
                    existing.durationMatchIndex = storedMatchIndex
                    changed = true
                end
            end
        end
        if (kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN or kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) and options then
            for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
                local field = COOLDOWN_BEHAVIOR_FIELDS[index]
                if options[field] ~= nil then
                    local override = normalizeCooldownBehaviorOverride(options[field])
                    if override == nil then
                        return false, "invalidCooldownBehavior"
                    end
                    if existing[field] ~= override then
                        existing[field] = override
                        changed = true
                    end
                end
            end
        end
        if options and options.customName ~= nil then
            local normCustomName = (type(options.customName) == "string" and options.customName ~= "") and options.customName or nil
            if existing.customName ~= normCustomName then
                existing.customName = normCustomName
                changed = true
            end
        end
        if options and options.customIcon ~= nil then
            local normCustomIcon = (options.customIcon ~= "") and options.customIcon or nil
            if existing.customIcon ~= normCustomIcon then
                existing.customIcon = normCustomIcon
                changed = true
            end
        end
        if changed then
            if not (options and options.deferCommit == true) then
                touchRevision(db)
                if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
                    EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
                elseif kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and EAM.Modules.EventRouter then
                    EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
                end
            end
            return true, id, "updated"
        end
        return true, id, "unchanged"
    end

    local newOrder = (options and type(options.order) == "number") and options.order or nil
    if not newOrder then
        local maxOrder = 0
        for _, alert in pairs(list) do
            if type(alert.order) == "number" and alert.order > maxOrder then
                maxOrder = alert.order
            end
        end
        newOrder = maxOrder + 1
    end

    local newAlert = {
        id = id,
        kind = kind,
        spellID = spellID,
        itemID = itemID,
        slotID = slotID,
        itemType = slotID and "SLOT" or (itemID and "ITEM" or nil),
        unit = unit,
        enabled = true,
        order = newOrder,
        fromPlayer = options and options.fromPlayer == true or nil,
        catalogScope = kind == EAM.Constants.ALERT_KIND_AURA and options
            and (options.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
                or options.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS)
            and options.catalogScope or nil,
        nativeBackend = kind == EAM.Constants.ALERT_KIND_AURA and "AUTO" or nil,
        auraFilter = kind == EAM.Constants.ALERT_KIND_AURA and options
            and (options.auraFilter == "HELPFUL" or options.auraFilter == "HARMFUL")
            and options.auraFilter or nil,
        showStacks = kind == EAM.Constants.ALERT_KIND_AURA and (not options or options.showStacks ~= false) or nil,
        showName = kind == EAM.Constants.ALERT_KIND_AURA and (not options or options.showName ~= false) or nil,
        showCountdown = kind == EAM.Constants.ALERT_KIND_AURA and (not options or options.showCountdown ~= false) or nil,
        priority = kind == EAM.Constants.ALERT_KIND_AURA and normalizeAlertPriority(options and options.priority) or nil,
        sound = kind == EAM.Constants.ALERT_KIND_AURA and options and normalizeAuraSound(options.sound) or nil,
        durationMode = kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT
            and normalizeGroundDurationMode(options and options.durationMode) or nil,
        durationMatchIndex = kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT
            and ((type(options and options.durationMatchIndex) == "number" and options.durationMatchIndex > 1) and math.floor(options.durationMatchIndex) or nil) or nil,
        manualDuration = kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT
            and normalizeGroundDuration(options and options.manualDuration, 8) or nil,
        groundEffectPreRender = kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT
            and (type(options and options.groundEffectPreRender) == "boolean" and options.groundEffectPreRender or nil) or nil,
        customName = options and type(options.customName) == "string" and options.customName ~= "" and options.customName or nil,
        customIcon = options and options.customIcon ~= "" and options.customIcon or nil,
        hideAuraOutsideCombat = kind == EAM.Constants.ALERT_KIND_AURA and options and (type(options.hideAuraOutsideCombat) == "boolean" and options.hideAuraOutsideCombat or nil) or nil,
    }
    if (kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN or kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) and options then
        for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
            local field = COOLDOWN_BEHAVIOR_FIELDS[index]
            if type(options[field]) == "boolean" then
                newAlert[field] = options[field]
            end
        end
    end
    list[id] = newAlert
    if not (options and options.deferCommit == true) then
        touchRevision(db)
        if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
            EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
        elseif kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and EAM.Modules.EventRouter then
            EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
        end
    end
    return true, id, "added"
end

-- 批次 UI 在逐筆驗證後只提交一次 revision 與 Aura 設定事件。
function SavedVariables.commitAlertBatch(kind, changed)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    if changed ~= true then
        return true, "unchanged", db.revision
    end
    touchRevision(db)
    if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
    elseif kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateAlertPriority(kind, unit, spellID, itemID, value, slotID)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local numericSpellID = spellID and normalizePositiveInteger(spellID) or nil
    local numericItemID = itemID and normalizePositiveInteger(itemID) or nil
    local numericSlotID = slotID and normalizePositiveInteger(slotID) or nil
    local list = getAlertList(db, kind, unit)
    local id = buildAlertID(kind, unit, numericSpellID, numericItemID, numericSlotID)
    if not list or not id then
        return false, "invalidID"
    end
    local alert = list[id]
    if type(alert) ~= "table" then
        return false, "notFound"
    end
    local priority = normalizeAlertPriority(value)
    if alert.priority == priority then
        return true, "unchanged", priority
    end
    alert.priority = priority
    touchRevision(db)
    if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateAlertCustomName(kind, unit, spellID, itemID, value, slotID)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local numericSpellID = spellID and normalizePositiveInteger(spellID) or nil
    local numericItemID = itemID and normalizePositiveInteger(itemID) or nil
    local numericSlotID = slotID and normalizePositiveInteger(slotID) or nil
    local list = getAlertList(db, kind, unit)
    local id = buildAlertID(kind, unit, numericSpellID, numericItemID, numericSlotID)
    if not list or not id then
        return false, "invalidID"
    end
    local alert = list[id]
    if type(alert) ~= "table" then
        return false, "notFound"
    end
    local customName = (type(value) == "string" and value ~= "") and value or nil
    if alert.customName == customName then
        return true, "unchanged", customName
    end
    alert.customName = customName
    touchRevision(db)
    if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
    elseif kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
    elseif kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_COOLDOWN_CONFIG_CHANGED", db.revision)
    elseif kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_ITEM_COOLDOWN_CONFIG_CHANGED", db.revision)
    end
    return true, "updated", db.revision
end
function SavedVariables.updateAuraSound(unit, spellID, sound)
    local db = EAM.db
    if type(db) ~= "table" or (unit ~= "player" and unit ~= "target") then
        return false, "invalidUnit"
    end

    local numericSpellID = normalizePositiveInteger(spellID)
    local list = getAlertList(db, EAM.Constants.ALERT_KIND_AURA, unit)
    local id = numericSpellID and buildAlertID(EAM.Constants.ALERT_KIND_AURA, unit, numericSpellID) or nil
    local alert = id and list and list[id] or nil
    if type(alert) ~= "table" then
        return false, "notFound"
    end

    local normalized = normalizeAuraSound(sound)
    if serializableValuesEqual(alert.sound, normalized) then
        return true, "unchanged", db.revision
    end

    alert.sound = normalized
    touchRevision(db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AURA_SOUND_CHANGED", db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateAuraBehavior(unit, spellID, field, value)
    local db = EAM.db
    local numericSpellID = normalizePositiveInteger(spellID)
    if type(db) ~= "table" or (unit ~= "player" and unit ~= "target" and unit ~= "pet") or not numericSpellID then
        return false, "invalidAuraTarget", type(db) == "table" and db.revision or 0
    end
    if field == "hideAuraOutsideCombat" then
        if value ~= nil and type(value) ~= "boolean" then
            return false, "invalidAuraBehaviorValue", db.revision
        end
    elseif field == "auraFilter" then
        if value ~= nil and value ~= "HELPFUL" and value ~= "HARMFUL" then
            return false, "invalidAuraBehaviorValue", db.revision
        end
    else
        return false, "invalidAuraBehaviorField", db.revision
    end

    local list = getAlertList(db, EAM.Constants.ALERT_KIND_AURA, unit)
    local id = buildAlertID(EAM.Constants.ALERT_KIND_AURA, unit, numericSpellID)
    local alert = (id and list) and list[id] or nil
    if not alert then
        return false, "notFound", db.revision
    end
    if alert[field] == value then
        return true, "unchanged", db.revision
    end

    alert[field] = value
    touchRevision(db)
    local revision = db.revision
    local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
    if router and router.fire then
        router.fire("EAM_AURA_CONFIG_CHANGED", {
            reason = "auraBehaviorUpdated",
            unit = unit,
            spellID = numericSpellID,
            field = field,
            value = value,
            revision = revision,
        })
    end
    return true, "updated", revision
end

local PROFILE_IMPORT_DEFINITIONS = {
    playerAura = { listName = "playerAuras", kind = EAM.Constants.ALERT_KIND_AURA, unit = "player", idField = "spellID" },
    targetAura = { listName = "targetAuras", kind = EAM.Constants.ALERT_KIND_AURA, unit = "target", idField = "spellID" },
    spellCooldown = { listName = "spellCooldowns", kind = EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, unit = "player", idField = "spellID" },
    itemCooldown = { listName = "itemCooldowns", kind = EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, unit = nil, idField = "itemID" },
    groundEffect = { listName = "groundEffects", kind = EAM.Constants.ALERT_KIND_GROUND_EFFECT, unit = "player", idField = "spellID" },
}

local function buildImportedAlert(moduleName, record)
    local definition = PROFILE_IMPORT_DEFINITIONS[moduleName]
    if not definition or type(record) ~= "table" then
        return nil, "recordInvalid"
    end
    local numericID = record[definition.idField]
    if type(numericID) ~= "number" or numericID % 1 ~= 0 or numericID <= 0 then
        return nil, "recordIDInvalid"
    end
    local isSlotItem = definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and record.slotID ~= nil
    local alertID = buildAlertID(
        definition.kind,
        definition.unit,
        definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and nil or numericID,
        (definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and not isSlotItem) and numericID or nil,
        isSlotItem and normalizePositiveInteger(record.slotID) or nil
    )
    if not alertID then
        return nil, "recordIDInvalid"
    end

    local alert = {
        id = alertID,
        kind = definition.kind,
        spellID = definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and nil or numericID,
        itemID = (definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and not isSlotItem) and numericID or nil,
        unit = definition.unit,
        enabled = record.enabled ~= false,
    }

    if definition.kind == EAM.Constants.ALERT_KIND_AURA then
        alert.fromPlayer = record.fromPlayer == true or nil
        alert.nativeBackend = "AUTO"
        alert.catalogScope = (record.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
            or record.catalogScope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS)
            and record.catalogScope or nil
        alert.unitScope = (record.unitScope == "PLAYER_ONLY" or record.unitScope == "PET_ONLY" or record.unitScope == "PLAYER_AND_PET")
            and record.unitScope or nil
        alert.auraFilter = (record.auraFilter == "HELPFUL" or record.auraFilter == "HARMFUL") and record.auraFilter or nil
        alert.showStacks = record.showStacks ~= false
        alert.showName = record.showName ~= false
        alert.showCountdown = record.showCountdown ~= false
        alert.priority = normalizeAlertPriority(record.priority)
        if record.sound ~= nil then
            alert.sound = normalizeAuraSound(record.sound)
            if not alert.sound then
                return nil, "soundInvalid"
            end
        end
        if record.hideAuraOutsideCombat ~= nil then
            if type(record.hideAuraOutsideCombat) ~= "boolean" then
                return nil, "auraBehaviorInvalid"
            end
            alert.hideAuraOutsideCombat = record.hideAuraOutsideCombat
        end
    elseif definition.kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT then
        alert.durationMode = normalizeGroundDurationMode(record.durationMode)
        alert.manualDuration = normalizeGroundDuration(record.manualDuration, 8)
        if type(record.groundEffectPreRender) == "boolean" then
            alert.groundEffectPreRender = record.groundEffectPreRender
        end
    elseif definition.kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN or definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
        for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
            local field = COOLDOWN_BEHAVIOR_FIELDS[index]
            if record[field] ~= nil then
                local override = normalizeCooldownBehaviorOverride(record[field])
                if override == nil then
                    return nil, "cooldownBehaviorInvalid"
                end
                alert[field] = override
            end
        end
        if definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and record.slotID then
            alert.slotID = normalizePositiveInteger(record.slotID)
            alert.itemType = "SLOT"
        end
    end
    return alert
end

local function exportComparableImportedAlert(moduleName, alert)
    local definition = PROFILE_IMPORT_DEFINITIONS[moduleName]
    if not definition or type(alert) ~= "table" then
        return nil
    end
    local record = {
        [definition.idField] = alert[definition.idField],
        enabled = alert.enabled ~= false,
    }
    if definition.kind == EAM.Constants.ALERT_KIND_AURA then
        record.fromPlayer = alert.fromPlayer == true
        record.auraFilter = alert.auraFilter
        record.catalogScope = alert.catalogScope
        record.unitScope = (alert.unitScope == "PLAYER_ONLY" or alert.unitScope == "PET_ONLY") and alert.unitScope or nil
        record.showStacks = alert.showStacks ~= false
        record.showName = alert.showName ~= false
        record.showCountdown = alert.showCountdown ~= false
        record.priority = normalizeAlertPriority(alert.priority)
        record.sound = normalizeAuraSound(alert.sound)
        if type(alert.hideAuraOutsideCombat) == "boolean" then
            record.hideAuraOutsideCombat = alert.hideAuraOutsideCombat
        end
    elseif definition.kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT then
        record.durationMode = normalizeGroundDurationMode(alert.durationMode)
        record.manualDuration = normalizeGroundDuration(alert.manualDuration, 8)
        if type(alert.groundEffectPreRender) == "boolean" then
            record.groundEffectPreRender = alert.groundEffectPreRender
        end
    elseif definition.kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN or definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
        for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
            local field = COOLDOWN_BEHAVIOR_FIELDS[index]
            if type(alert[field]) == "boolean" then
                record[field] = alert[field]
            end
        end
        if definition.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and alert.slotID then
            record.slotID = alert.slotID
            record.itemType = "SLOT"
        end
    end
    return record
end

function SavedVariables.applyProfileImport(classToken, moduleRecordsOrPayload, mode, selectedSections)
    local db = EAM.db
    if type(db) ~= "table" or type(moduleRecordsOrPayload) ~= "table" then
        return false, "dbUnavailable"
    end
    if not isValidClassToken(classToken) then
        return false, "invalidClass"
    end
    if mode ~= "merge" and mode ~= "replace" then
        return false, "invalidMode"
    end
    if EAM.API and type(EAM.API.InCombatLockdown) == "function" and EAM.API.InCombatLockdown() then
        return false, "combatDeferred"
    end

    local alerts, profile = getProfileAlerts(db, classToken, true)
    if type(alerts) ~= "table" or type(profile) ~= "table" then
        return false, "profileUnavailable"
    end

    local moduleRecords = moduleRecordsOrPayload.modules or (moduleRecordsOrPayload.playerAura or moduleRecordsOrPayload.spellCooldown or moduleRecordsOrPayload.targetAura or moduleRecordsOrPayload.itemCooldown or moduleRecordsOrPayload.groundEffect) and moduleRecordsOrPayload or nil
    local layoutData = moduleRecordsOrPayload.layout
    local playerResourcesData = moduleRecordsOrPayload.playerResources
    local generalConfigData = moduleRecordsOrPayload.generalConfig

    local applyModules = (selectedSections == nil or selectedSections.modules ~= false) and type(moduleRecords) == "table"
    local applyLayout = (selectedSections == nil or selectedSections.layout == true) and type(layoutData) == "table"
    local applyResources = (selectedSections == nil or selectedSections.playerResources == true or selectedSections.playerResource == true) and type(playerResourcesData) == "table"
    local applyConfig = (selectedSections == nil or selectedSections.generalConfig == true or selectedSections.config == true) and type(generalConfigData) == "table"

    local changed = false
    local auraChanged = false
    local soundChanged = false
    local report = { added = 0, updated = 0, unchanged = 0, removed = 0 }

    if applyModules then
        local prepared = {}
        for moduleName, records in pairs(moduleRecords) do
            local definition = PROFILE_IMPORT_DEFINITIONS[moduleName]
            if not definition or type(records) ~= "table" then
                return false, "moduleInvalid"
            end
            local preparedModule = {}
            local count = 0
            for index, record in pairs(records) do
                if type(index) ~= "number" or index % 1 ~= 0 or index < 1 then
                    return false, "recordsNotArray"
                end
                count = count + 1
                if count > 1024 then
                    return false, "moduleLimit"
                end
                local alert, reason = buildImportedAlert(moduleName, record)
                if not alert then
                    return false, reason
                end
                if preparedModule[alert.id] then
                    return false, "duplicateAlertID"
                end
                preparedModule[alert.id] = alert
            end
            prepared[moduleName] = preparedModule
        end

        local snapshots = {}
        local nextLists = {}
        for moduleName, imported in pairs(prepared) do
            local definition = PROFILE_IMPORT_DEFINITIONS[moduleName]
            local current = alerts[definition.listName]
            if type(current) ~= "table" then
                current = {}
            end
            if mode == "replace" then
                snapshots[moduleName] = copySerializable(current) or {}
                nextLists[moduleName] = {}
            else
                nextLists[moduleName] = copySerializable(current) or {}
            end
            local nextList = nextLists[moduleName]
            for alertID, alert in pairs(imported) do
                local existing = current[alertID]
                local comparable = existing and exportComparableImportedAlert(moduleName, existing) or nil
                local incoming = exportComparableImportedAlert(moduleName, alert)
                if existing and comparable and serializableValuesEqual(comparable, incoming) then
                    report.unchanged = report.unchanged + 1
                else
                    if existing then
                        report.updated = report.updated + 1
                    else
                        report.added = report.added + 1
                    end
                    changed = true
                    if definition.kind == EAM.Constants.ALERT_KIND_AURA then
                        auraChanged = true
                        soundChanged = true
                    end
                end
                nextList[alertID] = copySerializable(alert) or alert
            end
            if mode == "replace" then
                for alertID in pairs(current) do
                    if not imported[alertID] then
                        report.removed = report.removed + 1
                        changed = true
                        if definition.kind == EAM.Constants.ALERT_KIND_AURA then
                            auraChanged = true
                            soundChanged = true
                        end
                    end
                end
            end
        end

        if mode == "replace" then
            profile.importBackups = type(profile.importBackups) == "table" and profile.importBackups or {}
            local backupEntry = {
                revision = db.revision or 0,
                modules = snapshots,
            }
            profile.importBackups[#profile.importBackups + 1] = backupEntry
            while #profile.importBackups > 3 do
                table.remove(profile.importBackups, 1)
            end
        end
        for moduleName, nextList in pairs(nextLists) do
            local definition = PROFILE_IMPORT_DEFINITIONS[moduleName]
            alerts[definition.listName] = nextList
        end
    end

    if applyLayout then
        db.layout = db.layout or {}
        db.config = db.config or {}
        if layoutData.iconSize ~= nil then db.layout.iconSize = layoutData.iconSize; db.config.iconSize = layoutData.iconSize end
        if layoutData.spacing ~= nil then db.layout.spacing = layoutData.spacing; db.config.iconSpacing = layoutData.spacing end
        if layoutData.verticalSpacing ~= nil then db.config.verticalSpacing = layoutData.verticalSpacing end
        if layoutData.fontSizeSpellName ~= nil then db.config.fontSizeSpellName = layoutData.fontSizeSpellName end
        if layoutData.fontSizeTimeVal ~= nil then db.config.fontSizeTimeVal = layoutData.fontSizeTimeVal end
        if layoutData.fontSizeStack ~= nil then db.config.fontSizeStack = layoutData.fontSizeStack end
        if layoutData.cooldownSwipeAlpha ~= nil then db.config.cooldownSwipeAlpha = layoutData.cooldownSwipeAlpha end
        if layoutData.showAuraCooldownSwipe ~= nil then db.config.showAuraCooldownSwipe = layoutData.showAuraCooldownSwipe == true end
        if layoutData.showCooldownSwipe ~= nil then db.config.showCooldownSwipe = layoutData.showCooldownSwipe == true end
        if type(layoutData.cooldownSwipeColor) == "table" then db.config.cooldownSwipeColor = copySerializable(layoutData.cooldownSwipeColor) end
        if layoutData.showCooldownEdge ~= nil then db.config.showCooldownEdge = layoutData.showCooldownEdge == true end
        if type(layoutData.cooldownEdgeColor) == "table" then db.config.cooldownEdgeColor = copySerializable(layoutData.cooldownEdgeColor) end
        if layoutData.selfDebuffRed ~= nil then db.config.selfDebuffRed = layoutData.selfDebuffRed end
        if layoutData.targetDebuffGreen ~= nil then db.config.targetDebuffGreen = layoutData.targetDebuffGreen end
        if layoutData.bossExecuteThreshold ~= nil then db.config.bossExecuteThreshold = layoutData.bossExecuteThreshold end
        if layoutData.enableBossExecute ~= nil then db.config.enableBossExecute = layoutData.enableBossExecute end
        if layoutData.chargeBarLayout ~= nil then db.config.chargeBarLayout = layoutData.chargeBarLayout end
        if layoutData.chargeBarLengthPercent ~= nil then db.config.chargeBarLengthPercent = layoutData.chargeBarLengthPercent end
        if layoutData.chargeBarThickness ~= nil then db.config.chargeBarThickness = layoutData.chargeBarThickness end
        if layoutData.fontFamily ~= nil then db.config.fontFamily = layoutData.fontFamily end
        if type(layoutData.frames) == "table" then
            db.layout.frames = db.layout.frames or {}
            for fName, fDef in pairs(layoutData.frames) do
                if type(fDef) == "table" then
                    db.layout.frames[fName] = copySerializable(fDef)
                end
            end
            normalizeLayout(db)
        end
        if type(layoutData.textLayout) == "table" then
            db.config.textLayout = copySerializable(layoutData.textLayout)
        end
        changed = true
        local renderer = EAM.UI and EAM.UI.Renderer
        if renderer and type(renderer.requestLayout) == "function" then
            local framesToRefresh = { "selfAura", "targetAura", "spellCooldown", "itemCooldown", "classPower", "groundEffect", "totem" }
            for i = 1, #framesToRefresh do
                renderer.requestLayout(framesToRefresh[i])
            end
        end
    end

    if applyResources then
        profile.resources = profile.resources or { classDefaults = { enabled = {}, settings = {} }, specs = {} }
        if mode == "replace" then
            local existingSchema = profile.resources.schema
            local existingGlobal = profile.resources.globalDefaults
            local nextResources = {
                schema = existingSchema or EAM.Constants.PLAYER_RESOURCE_SCHEMA_VERSION,
                globalDefaults = existingGlobal,
                classDefaults = copySerializable(playerResourcesData.classDefaults) or { enabled = {}, settings = {} },
                specs = {},
            }
            if type(playerResourcesData.specs) == "table" then
                for specKey, specData in pairs(playerResourcesData.specs) do
                    local specNum = tonumber(specKey) or specKey
                    nextResources.specs[specNum] = copySerializable(specData)
                end
            end
            profile.resources = normalizePlayerResourceConfig(nextResources)
        else
            if type(playerResourcesData.classDefaults) == "table" then
                profile.resources.classDefaults = profile.resources.classDefaults or { enabled = {}, settings = {} }
                if type(playerResourcesData.classDefaults.enabled) == "table" then
                    profile.resources.classDefaults.enabled = profile.resources.classDefaults.enabled or {}
                    for k, v in pairs(playerResourcesData.classDefaults.enabled) do
                        profile.resources.classDefaults.enabled[k] = v
                    end
                end
                if type(playerResourcesData.classDefaults.settings) == "table" then
                    profile.resources.classDefaults.settings = profile.resources.classDefaults.settings or {}
                    for k, s in pairs(playerResourcesData.classDefaults.settings) do
                        profile.resources.classDefaults.settings[k] = copySerializable(s)
                    end
                end
            end
            if type(playerResourcesData.specs) == "table" then
                profile.resources.specs = profile.resources.specs or {}
                for specKey, specData in pairs(playerResourcesData.specs) do
                    local specNum = tonumber(specKey) or specKey
                    profile.resources.specs[specNum] = copySerializable(specData)
                end
            end
        end
        changed = true
        if EAM.Services and EAM.Services.PlayerResourceService and type(EAM.Services.PlayerResourceService.reconfigureAll) == "function" then
            EAM.Services.PlayerResourceService.reconfigureAll()
        end
    end

    if applyConfig then
        db.config = db.config or {}
        local fields = { "showFrame", "showSpellName", "showCasterName", "tooltipShowAuraCasterNames", "showTimeVal", "showFlash", "showSound", "soundName", "allowEscCancel", "showExtraAlert", "cooldownRemoveAura", "showSCDOutsideCombat", "glowSCDWhenUsable", "theme", "hideAuraOutsideCombat", "selfDebuffGroupMode", "selfDebuffNewLine", "enableReverseExecute", "reverseExecuteThreshold", "executeOnlyEliteOrBoss", "executeFlash", "reverseExecuteFlash" }
        for i = 1, #fields do
            local field = fields[i]
            if generalConfigData[field] ~= nil then
                db.config[field] = generalConfigData[field]
            end
        end
        if generalConfigData.theme and EAM.Theme and type(EAM.Theme.setSelection) == "function" then
            EAM.Theme.setSelection(generalConfigData.theme)
        end
        if generalConfigData.hideAuraOutsideCombat ~= nil
            or generalConfigData.showCasterName ~= nil
            or generalConfigData.selfDebuffGroupMode ~= nil
            or generalConfigData.selfDebuffNewLine ~= nil
        then
            auraChanged = true
        end
        if generalConfigData.tooltipShowAuraCasterNames ~= nil or generalConfigData.showCasterName == true then
            local tms = EAM.Services and EAM.Services.TooltipMonitorService
            if tms and type(tms.applyAuraCasterNameCVar) == "function" then
                pcall(tms.applyAuraCasterNameCVar, db.config.tooltipShowAuraCasterNames == true or db.config.showCasterName == true)
            end
        end
        changed = true
    end

    if not changed then
        return true, "unchanged", report
    end

    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and auraChanged then
        router.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
    end
    if router and soundChanged then
        router.fire("EAM_AURA_SOUND_CHANGED", db.revision)
    end
    if router then
        router.fire("EAM_CONFIG_CHANGED", db.revision)
    end
    return true, "updated", report
end
function SavedVariables.removeAlert(kind, unit, spellID, itemID, slotID)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end

    spellID = spellID and normalizePositiveInteger(spellID) or nil
    itemID = itemID and normalizePositiveInteger(itemID) or nil
    slotID = slotID and normalizePositiveInteger(slotID) or nil
    local list = getAlertList(db, kind, unit)
    if not list then
        return false, "invalidKind"
    end

    local id = buildAlertID(kind, unit, spellID, itemID, slotID)
    if not id or not list[id] then
        -- 容錯：若直接傳入 ID 但實際可能為 slot 形式，或以 slotID 傳入 itemID 欄位
        if kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN and itemID then
            local altID = buildAlertID(kind, unit, nil, nil, itemID)
            if altID and list[altID] then
                id = altID
            end
        end
        if not id or not list[id] then
            return false, "notFound"
        end
    end

    list[id] = nil
    touchRevision(db)
    if kind == EAM.Constants.ALERT_KIND_AURA and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AURA_CONFIG_CHANGED", db.revision)
    elseif kind == EAM.Constants.ALERT_KIND_GROUND_EFFECT and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
    end
    return true, id, "removed"
end

function SavedVariables.addAuraAlert(unit, spellID, options)
    return SavedVariables.addAlert(EAM.Constants.ALERT_KIND_AURA, unit or "player", spellID, nil, options)
end

function SavedVariables.removeAuraAlert(unit, spellID)
    return SavedVariables.removeAlert(EAM.Constants.ALERT_KIND_AURA, unit or "player", spellID, nil)
end

function SavedVariables.addSpellCooldownAlert(spellID, options)
    return SavedVariables.addAlert(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player", spellID, nil, options)
end

function SavedVariables.removeSpellCooldownAlert(spellID)
    return SavedVariables.removeAlert(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player", spellID, nil)
end

function SavedVariables.addItemCooldownAlert(itemID, options)
    return SavedVariables.addAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, itemID, options)
end

function SavedVariables.removeItemCooldownAlert(itemID)
    return SavedVariables.removeAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, itemID)
end

function SavedVariables.addInventorySlotCooldownAlert(slotID, options)
    options = options or {}
    options.slotID = slotID
    options.itemType = "SLOT"
    return SavedVariables.addAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, nil, options)
end

function SavedVariables.removeInventorySlotCooldownAlert(slotID)
    return SavedVariables.removeAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, nil, slotID)
end

function SavedVariables.addGroundEffectAlert(spellID, options)
    return SavedVariables.addAlert(EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player", spellID, nil, options)
end

function SavedVariables.removeGroundEffectAlert(spellID)
    return SavedVariables.removeAlert(EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player", spellID, nil)
end

function SavedVariables.updateCooldownBehavior(spellID, field, value)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local numericSpellID = normalizePositiveInteger(spellID)
    local validField = false
    for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
        if COOLDOWN_BEHAVIOR_FIELDS[index] == field then
            validField = true
            break
        end
    end
    if not numericSpellID or not validField then
        return false, "invalidCooldownBehavior"
    end
    if value ~= nil and type(value) ~= "boolean" then
        return false, "invalidCooldownBehavior"
    end
    local list = getAlertList(db, EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player")
    local id = buildAlertID(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player", numericSpellID, nil)
    local alert = id and list and list[id] or nil
    if type(alert) ~= "table" then
        return false, "notFound"
    end
    if alert[field] == value then
        return true, "unchanged", db.revision
    end
    alert[field] = value
    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router then
        router.fire("EAM_COOLDOWN_CONFIG_CHANGED", numericSpellID, field, value, db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateItemCooldownBehavior(identifier, field, value)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local validField = false
    for index = 1, #COOLDOWN_BEHAVIOR_FIELDS do
        if COOLDOWN_BEHAVIOR_FIELDS[index] == field then
            validField = true
            break
        end
    end
    if not validField then
        return false, "invalidCooldownBehavior"
    end
    if value ~= nil and type(value) ~= "boolean" then
        return false, "invalidCooldownBehavior"
    end
    local list = getAlertList(db, EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil)
    if not list then
        return false, "listUnavailable"
    end
    local alert = nil
    if type(identifier) == "string" and list[identifier] then
        alert = list[identifier]
    else
        local num = normalizePositiveInteger(identifier)
        if num then
            local itemAlertID = buildAlertID(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, num, nil)
            local slotAlertID = buildAlertID(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, nil, num)
            alert = (itemAlertID and list[itemAlertID]) or (slotAlertID and list[slotAlertID])
        end
    end
    if type(alert) ~= "table" then
        return false, "notFound"
    end
    if alert[field] == value then
        return true, "unchanged", db.revision
    end
    alert[field] = value
    touchRevision(db)
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router then
        router.fire("EAM_ITEM_COOLDOWN_CONFIG_CHANGED", alert.id, field, value, db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateAlertOrder(kind, unit, spellID, itemID, order)
    local db = EAM.db
    if type(db) ~= "table" then return false, "dbUnavailable" end
    local list = getAlertList(db, kind, unit)
    local id = buildAlertID(kind, unit, spellID, itemID)
    local alert = id and list and list[id] or nil
    if type(alert) ~= "table" then return false, "notFound" end
    alert.order = type(order) == "number" and order or nil
    touchRevision(db)
    return true, "updated", db.revision
end

function SavedVariables.swapAlertOrder(kind, unit, id1, id2)
    local db = EAM.db
    if type(db) ~= "table" then return false, "dbUnavailable" end
    local list = getAlertList(db, kind, unit)
    local alert1 = id1 and list and list[id1] or nil
    local alert2 = id2 and list and list[id2] or nil
    if not alert1 or not alert2 then return false, "notFound" end
    local o1 = alert1.order
    local o2 = alert2.order
    alert1.order = o2
    alert2.order = o1
    touchRevision(db)
    return true, "swapped", db.revision
end

function SavedVariables.updateGroundEffectAlert(spellID, durationMode, manualDuration, groundEffectPreRender, durationMatchIndex)
    local numericID = normalizePositiveInteger(spellID)
    local list = getAlertList(EAM.db, EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player")
    local id = numericID and buildAlertID(EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player", numericID) or nil
    local alert = id and list and list[id] or nil
    if not alert then
        return false, "notFound"
    end

    local normalizedMode = normalizeGroundDurationMode(durationMode)
    local normalizedDuration = normalizeGroundDuration(manualDuration, 8)
    local normalizedPreRender = (type(groundEffectPreRender) == "boolean") and groundEffectPreRender or nil
    local matchIdx = (type(durationMatchIndex) == "number" and durationMatchIndex >= 1) and math.floor(durationMatchIndex) or 1
    local normalizedMatchIndex = (matchIdx > 1) and matchIdx or nil

    if alert.durationMode == normalizedMode
        and alert.manualDuration == normalizedDuration
        and alert.groundEffectPreRender == normalizedPreRender
        and alert.durationMatchIndex == normalizedMatchIndex
    then
        return true, "unchanged"
    end
    alert.durationMode = normalizedMode
    alert.manualDuration = normalizedDuration
    if groundEffectPreRender ~= nil then
        alert.groundEffectPreRender = normalizedPreRender
    end
    alert.durationMatchIndex = normalizedMatchIndex
    touchRevision(EAM.db)
    if EAM.Modules and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", EAM.db.revision)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateGroundEffectBehavior(spellID, field, value)
    local db = EAM.db
    if type(db) ~= "table" then
        return false, "dbUnavailable"
    end
    local numericSpellID = normalizePositiveInteger(spellID)
    if not numericSpellID or (field ~= "groundEffectPreRender" and field ~= "cooldownPreRender") then
        return false, "invalidGroundEffectBehavior"
    end
    if value ~= nil and type(value) ~= "boolean" then
        return false, "invalidGroundEffectBehavior"
    end
    local list = getAlertList(db, EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player")
    local id = buildAlertID(EAM.Constants.ALERT_KIND_GROUND_EFFECT, "player", numericSpellID, nil)
    local alert = id and list and list[id] or nil
    if type(alert) ~= "table" then
        return false, "notFound"
    end
    if alert.groundEffectPreRender == value then
        return true, "unchanged"
    end
    alert.groundEffectPreRender = value
    touchRevision(db)
    if EAM.Modules and EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_GROUND_EFFECT_CONFIG_CHANGED", db.revision)
    end
    return true, "updated", db.revision
end

function SavedVariables.updateConfigNumber(key, value)
    if type(EAM.db) ~= "table" then
        return false, "databaseUnavailable"
    end
    local minimum, maximum, integerValue
    if key == "cooldownSwipeAlpha" then
        minimum, maximum, integerValue = 0, 1, false
    elseif key == "iconAlpha" then
        minimum, maximum, integerValue = 0.1, 1.0, false
    elseif key == "chargeBarLengthPercent" then
        minimum, maximum, integerValue = 100, 250, true
    elseif key == "chargeBarThickness" then
        minimum, maximum, integerValue = 4, 16, true
    else
        return false, "invalidConfigKey"
    end

    local numberValue = type(value) == "number" and value or tonumber(value)
    if not EAM.Util.isSafeNumber(numberValue) then
        return false, "invalidConfigValue"
    end
    if numberValue < minimum then
        numberValue = minimum
    elseif numberValue > maximum then
        numberValue = maximum
    end
    if integerValue then
        numberValue = mathFloor(numberValue + 0.5)
    end
    if EAM.db.config[key] == numberValue then
        return true, "unchanged"
    end
    EAM.db.config[key] = numberValue
    touchRevision(EAM.db)
    local revision = EAM.db.revision
    if key == "hideAuraOutsideCombat" then
        local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
        if router and router.fire then
            router.fire("EAM_AURA_CONFIG_CHANGED", {
                reason = "configBooleanUpdated",
                key = key,
                value = booleanValue,
                revision = revision,
            })
        end
    end
    return true, "updated", revision
end

function SavedVariables.updateChargeBarLayout(layout)
    if type(EAM.db) ~= "table" or not VALID_CHARGE_BAR_LAYOUTS[layout] then
        return false, "invalidChargeBarLayout"
    end
    if EAM.db.config.chargeBarLayout == layout then
        return true, "unchanged"
    end
    EAM.db.config.chargeBarLayout = layout
    touchRevision(EAM.db)
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateConfigBoolean(key, value)
    local allowed = {
        nativeAuraDualCountdownProbe = true,
        showApplicationBar = true,
        auraStackBar = true,
        showDurationBar = true,
        hideAuraOutsideCombat = true,
        selfDebuffNewLine = true,
    }
    if not allowed[key] or type(EAM.db) ~= "table" then
        return false, "invalidConfigKey"
    end
    local booleanValue = value == true
    if EAM.db.config[key] == booleanValue then
        return true, "unchanged"
    end
    EAM.db.config[key] = booleanValue
    if key == "showApplicationBar" then
        EAM.db.config.auraStackBar = booleanValue
    elseif key == "auraStackBar" then
        EAM.db.config.showApplicationBar = booleanValue
    end
    touchRevision(EAM.db)
    if key == "hideAuraOutsideCombat" or key == "selfDebuffNewLine" then
        local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
        if router and router.fire then
            router.fire("EAM_AURA_CONFIG_CHANGED", {
                reason = "configBooleanUpdated",
                key = key,
                value = booleanValue,
                revision = EAM.db.revision,
            })
        end
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateSelfDebuffGroupMode(mode)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "dbUnavailable"
    end
    if type(mode) ~= "string" or not VALID_SELF_DEBUFF_MODES[mode] then
        return false, "invalidSelfDebuffGroupMode"
    end
    if EAM.db.config.selfDebuffGroupMode == mode then
        return true, "unchanged", EAM.db.revision
    end
    EAM.db.config.selfDebuffGroupMode = mode
    touchRevision(EAM.db)
    local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
    if router and router.fire then
        router.fire("EAM_AURA_CONFIG_CHANGED", {
            reason = "selfDebuffGroupModeUpdated",
            mode = mode,
            revision = EAM.db.revision,
        })
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.getGroups()
    if type(EAM.db) ~= "table" then
        return {}
    end
    EAM.db.groups = EAM.db.groups or {}
    return EAM.db.groups
end

function SavedVariables.saveGroup(groupId, data)
    if type(EAM.db) ~= "table" or not groupId or type(data) ~= "table" then
        return false, "invalidGroupArgs"
    end
    EAM.db.groups = EAM.db.groups or {}
    EAM.db.groups[groupId] = data
    touchRevision(EAM.db)
    return true, "saved", EAM.db.revision
end

function SavedVariables.removeGroup(groupId)
    if type(EAM.db) ~= "table" or not groupId then
        return false, "invalidGroupId"
    end
    if EAM.db.groups and EAM.db.groups[groupId] then
        EAM.db.groups[groupId] = nil
        touchRevision(EAM.db)
        return true, "removed", EAM.db.revision
    end
    return true, "unchanged"
end

function SavedVariables.setGroupProperty(groupId, key, value)
    if type(EAM.db) ~= "table" or not groupId or not key then
        return false, "invalidArgs"
    end
    EAM.db.groups = EAM.db.groups or {}
    EAM.db.groups[groupId] = EAM.db.groups[groupId] or {}
    EAM.db.groups[groupId][key] = value
    touchRevision(EAM.db)
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateAlertGroups(kind, unit, spellID, itemID, groups)
    local alert = SavedVariables.getAlert(kind, unit, spellID, itemID)
    if not alert then
        return false, "alertNotFound"
    end
    alert.groups = type(groups) == "table" and groups or {}
    touchRevision(EAM.db)
    return true, "updated", EAM.db.revision
end

function SavedVariables.getTimerColorCurve()
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return defaults.config.timerColorCurve
    end
    return EAM.db.config.timerColorCurve
end

function SavedVariables.setTimerColorCurveEnabled(enabled)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    EAM.db.config.timerColorCurve.enabled = enabled == true
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_TIMER_COLOR_CHANGED", EAM.db.config.timerColorCurve)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.setTimerColorCurveStage(index, threshold, color)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local tcc = EAM.db.config.timerColorCurve
    if not tcc or not tcc.stages or not tcc.stages[index] then
        return false, "invalidStageIndex"
    end
    if threshold ~= nil then
        tcc.stages[index].threshold = tonumber(threshold) or tcc.stages[index].threshold
    end
    if type(color) == "table" then
        tcc.stages[index].color = tcc.stages[index].color or {}
        tcc.stages[index].color[1] = tonumber(color[1]) or tcc.stages[index].color[1] or 1.0
        tcc.stages[index].color[2] = tonumber(color[2]) or tcc.stages[index].color[2] or 1.0
        tcc.stages[index].color[3] = tonumber(color[3]) or tcc.stages[index].color[3] or 1.0
        tcc.stages[index].color[4] = tonumber(color[4]) or tcc.stages[index].color[4] or 1.0
    end
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_TIMER_COLOR_CHANGED", tcc)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.setTimerColorCurveNormalColor(color)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local tcc = EAM.db.config.timerColorCurve
    if not tcc or not tcc.normalColor then
        return false, "invalidConfig"
    end
    if type(color) == "table" then
        tcc.normalColor[1] = tonumber(color[1]) or tcc.normalColor[1] or 1.0
        tcc.normalColor[2] = tonumber(color[2]) or tcc.normalColor[2] or 1.0
        tcc.normalColor[3] = tonumber(color[3]) or tcc.normalColor[3] or 1.0
        tcc.normalColor[4] = tonumber(color[4]) or tcc.normalColor[4] or 1.0
    end
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_TIMER_COLOR_CHANGED", tcc)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.getCooldownSwipeColor()
    local config = EAM.db and EAM.db.config
    local color = config and config.cooldownSwipeColor
    if type(color) == "table" then
        return {
            r = tonumber(color.r) or 0.0,
            g = tonumber(color.g) or 0.0,
            b = tonumber(color.b) or 0.0,
        }
    end
    return { r = 0.0, g = 0.0, b = 0.0 }
end

function SavedVariables.setCooldownSwipeColor(color)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local normalized = normalizeCooldownSwipeColor(color)
    local cur = EAM.db.config.cooldownSwipeColor
    if cur and cur.r == normalized.r and cur.g == normalized.g and cur.b == normalized.b then
        return true, "unchanged", EAM.db.revision
    end
    EAM.db.config.cooldownSwipeColor = normalized
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_COOLDOWN_SWIPE_CHANGED", normalized)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.getCooldownEdgeColor()
    local config = EAM.db and EAM.db.config
    local color = config and config.cooldownEdgeColor
    if type(color) == "table" then
        return {
            r = tonumber(color.r) or 1.0,
            g = tonumber(color.g) or 0.82,
            b = tonumber(color.b) or 0.0,
        }
    end
    return { r = 1.0, g = 0.82, b = 0.0 }
end

function SavedVariables.setCooldownEdgeColor(color)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local normalized = normalizeCooldownSwipeColor(color, 1.0, 0.82, 0.0)
    local cur = EAM.db.config.cooldownEdgeColor
    if cur and cur.r == normalized.r and cur.g == normalized.g and cur.b == normalized.b then
        return true, "unchanged", EAM.db.revision
    end
    EAM.db.config.cooldownEdgeColor = normalized
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_COOLDOWN_SWIPE_CHANGED", normalized)
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateApplicationBarSettings(showBar, maxApps, minApps, showDurationBar)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local cfg = EAM.db.config
    if showBar ~= nil then
        cfg.showApplicationBar = showBar == true
        cfg.auraStackBar = showBar == true
    end
    if maxApps ~= nil then
        cfg.applicationBarMax = math.max(1, math.min(20, tonumber(maxApps) or 5))
    end
    if minApps ~= nil then
        cfg.applicationBarMin = math.max(1, math.min(20, tonumber(minApps) or 1))
        cfg.minApplications = cfg.applicationBarMin
    end
    if showDurationBar ~= nil then
        cfg.showDurationBar = showDurationBar == true
    end
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_APPLICATION_BAR_CHANGED", {
            showApplicationBar = cfg.showApplicationBar,
            applicationBarMax = cfg.applicationBarMax,
            applicationBarMin = cfg.applicationBarMin,
            showDurationBar = cfg.showDurationBar,
        })
    end
    return true, "updated", EAM.db.revision
end

function SavedVariables.updateAudioThrottle(seconds)
    if type(EAM.db) ~= "table" or type(EAM.db.config) ~= "table" then
        return false, "databaseUnavailable"
    end
    local val = tonumber(seconds) or 0.3
    val = math.min(math.max(val, 0.05), 5.0)
    EAM.db.config.audioThrottle = val
    touchRevision(EAM.db)
    if EAM.Modules.EventRouter then
        EAM.Modules.EventRouter.fire("EAM_AUDIO_THROTTLE_CHANGED", val)
    end
    return true, "updated", EAM.db.revision
end



