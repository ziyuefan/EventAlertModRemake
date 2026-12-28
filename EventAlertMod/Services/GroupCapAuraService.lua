--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail / Forever Dual-Flavor
Module: Services/GroupCapAuraService
檔案: Services\GroupCapAuraService.lua

理念:
- 專為全隊／全團同時只能存在 1~2 個（可設 1~4）的關鍵友善光環設計（例如：生命之花、癒合禱言、聖光信標、信仰信標、大地之盾、回響）。
- 雙軌穿透引擎：
  * 軌道 A（非 Secret / Forever / 脫戰 / NeverSecret）：掃描 player + party1..4 / raid1..40 收斂為 1..maxTargets 固定焦點槽位，並提供缺額補掛「缺 N」提醒。
  * 軌道 B（Retail 12.1.7 戰鬥 Secret 回退）：獨立脫戰預暖輕量原生 CustomAuraContainer（不佔用 AuraContainerService 18 容器配額），
    5 人小隊全覆蓋 (player + party1..4)，團隊精選 6 格 (player/focus/target + 最多 3 名坦克)，利用官方友善光環穿透政策持續顯示。

邊界:
- 不觸碰 AuraContainerService.createdContainerCount。
- 不直接註冊 EAM_MODULE_TOGGLE_CHANGED（統一由 ModuleController 透過 Service.onModuleToggle 派送）。
- 脫戰預暖所有框架；戰鬥中禁止建立框架與結構重排。
]]
local _, EAM = ...

EAM.Services = EAM.Services or {}

local api = EAM.API or {}
local Util = EAM.Util or {}
local ModuleController = EAM.Modules and EAM.Modules.ModuleController

local MAX_RULES = 8
local MAX_SLOTS = 16
local DEFAULT_ICON = 134400
local PREVIEW_SECONDS = 15

local RETAIL_PRESETS = {
    DRUID = {
        { spellID = 33763, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true, label = "生命之花" },
    },
    PRIEST = {
        { spellID = 41635, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true, label = "癒合禱言" },
    },
    PALADIN = {
        { spellID = 53563, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true, label = "聖光信標" },
        { spellID = 156910, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true, label = "信仰信標" },
    },
    SHAMAN = {
        { spellID = 974, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = true, label = "大地之盾" },
    },
    EVOKER = {
        { spellID = 364343, maxTargets = 2, onlyFromPlayer = true, alertWhenMissing = false, label = "回響" },
    },
}

local FOREVER_PRESETS = {
    PRIEST = {
        { spellID = 17, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "真言術：盾" },
        { spellID = 139, maxTargets = 2, onlyFromPlayer = true, alertWhenMissing = false, label = "恢復" },
    },
    DRUID = {
        { spellID = 774, maxTargets = 2, onlyFromPlayer = true, alertWhenMissing = false, label = "回春術" },
        { spellID = 8936, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "癒合" },
    },
    PALADIN = {
        { spellID = 1022, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "保護祝福" },
        { spellID = 6940, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "犧牲祝福" },
    },
    SHAMAN = {
        { spellID = 8071, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "石膚" },
    },
    MAGE = {
        { spellID = 1008, maxTargets = 1, onlyFromPlayer = true, alertWhenMissing = false, label = "魔法增效" },
    },
}

local Service = {
    initialized = false,
    isMoving = false,
    previewUntil = 0,
    previewGeneration = 0,
    parentFrame = nil,
    slots = {},
    nativeRoot = nil,
    nativeContainers = {},
    nativeContainerGroupAdded = {},
    nativeUnitList = {},
    activeTrack = "TRACK_A",
    refreshQueued = false,
    prewarmPending = false,
    nativePending = false,
    MAX_RULES = MAX_RULES,
    MAX_SLOTS = MAX_SLOTS,
    hasDedicatedHUD = true,
}
EAM.Services.GroupCapAuraService = Service

local function inCombat()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end

local function isSafeNumber(v)
    if Util.isSafeNumber then return Util.isSafeNumber(v) end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then return false end
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function isSafeBoolean(v)
    if Util.isSafeBoolean then return Util.isSafeBoolean(v) end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then return false end
    return type(v) == "boolean"
end

local function isSafeString(v)
    if Util.isSafeString then return Util.isSafeString(v) end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then return false end
    return type(v) == "string"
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

local function getClassToken()
    local sv = EAM.Modules and EAM.Modules.SavedVariables
    if sv and type(sv.getActiveClassToken) == "function" then
        local tok = sv.getActiveClassToken()
        if isSafeString(tok) and tok ~= "" then return tok end
    end
    local uc = _G.UnitClass
    if type(uc) == "function" then
        local ok, _, tok = pcall(uc, "player")
        if ok and isSafeString(tok) and tok ~= "" then return tok end
    end
    return "PRIEST"
end

local function isModuleEnabled()
    if ModuleController and ModuleController.isEnabled then
        local key = EAM.Constants and EAM.Constants.MODULE_KEYS and EAM.Constants.MODULE_KEYS.groupCapAura
        if key and not ModuleController.isEnabled(key) then return false end
    end
    local cfg = EAM.db and EAM.db.groupCapAura
    if type(cfg) == "table" and cfg.enabled == false then return false end
    return true
end

local function markChanged()
    local sv = EAM.Modules and EAM.Modules.SavedVariables
    if sv and type(sv.markRevisionChanged) == "function" then
        sv.markRevisionChanged()
    end
end

function Service.getConfig()
    EAM.db = EAM.db or {}
    local cfg = EAM.db.groupCapAura
    if type(cfg) ~= "table" then
        cfg = {
            enabled = true,
            iconSize = 44,
            spacing = 8,
            point = "CENTER",
            x = 0,
            y = 160,
            showTargetName = true,
            alertWhenMissing = true,
            rulesByClass = {},
        }
        EAM.db.groupCapAura = cfg
    end
    cfg.rulesByClass = type(cfg.rulesByClass) == "table" and cfg.rulesByClass or {}
    cfg.iconSize = math.floor(clamp(cfg.iconSize, 28, 72, 44))
    cfg.spacing = math.floor(clamp(cfg.spacing, 0, 32, 8))
    return cfg
end

function Service.getClassPresets(classToken)
    local cls = classToken or getClassToken()
    local tbl = EAM.isForever and FOREVER_PRESETS or RETAIL_PRESETS
    local list = tbl[cls] or {}
    local copy = {}
    for i = 1, #list do
        local p = list[i]
        copy[i] = {
            spellID = p.spellID,
            maxTargets = p.maxTargets,
            onlyFromPlayer = p.onlyFromPlayer ~= false,
            alertWhenMissing = p.alertWhenMissing ~= false,
            label = p.label,
        }
    end
    return copy
end

function Service.getRules()
    local cfg = Service.getConfig()
    local cls = getClassToken()
    if type(cfg.rulesByClass[cls]) ~= "table" then
        cfg.rulesByClass[cls] = {}
    end
    return cfg.rulesByClass[cls]
end

local function getSpellMeta(spellID, fallbackLabel)
    local sid = math.floor(tonumber(spellID) or 0)
    local icon = DEFAULT_ICON
    local name = fallbackLabel or ("Spell " .. tostring(sid))
    local cSpell = _G.C_Spell or api.C_Spell
    if sid > 0 and cSpell then
        if type(cSpell.GetSpellTexture) == "function" then
            local ok, tex = pcall(cSpell.GetSpellTexture, sid)
            if ok and tex then icon = tex end
        end
        if type(cSpell.GetSpellInfo) == "function" then
            local ok, info = pcall(cSpell.GetSpellInfo, sid)
            if ok and type(info) == "table" then
                if isSafeString(info.name) and info.name ~= "" then name = info.name end
                if info.iconID and icon == DEFAULT_ICON then icon = info.iconID end
            end
        end
    end
    return name, icon
end

function Service.addRule(spec)
    if type(spec) ~= "table" then return false, "invalidSpec" end
    local sid = math.floor(tonumber(spec.spellID) or 0)
    if sid <= 0 then return false, "invalidSpellID" end
    local rules = Service.getRules()
    for i = 1, #rules do
        if rules[i].spellID == sid then
            return false, "duplicateSpell"
        end
    end
    if #rules >= MAX_RULES then
        return false, "maxRulesReached"
    end
    local name = getSpellMeta(sid, isSafeString(spec.label) and spec.label or nil)
    local rule = {
        id = "cap_" .. tostring(sid),
        spellID = sid,
        label = isSafeString(spec.label) and spec.label ~= "" and spec.label or name,
        enabled = spec.enabled ~= false,
        maxTargets = math.floor(clamp(spec.maxTargets, 1, 4, 1)),
        onlyFromPlayer = spec.onlyFromPlayer ~= false,
        alertWhenMissing = spec.alertWhenMissing ~= false,
    }
    rules[#rules + 1] = rule
    markChanged()
    Service.syncNativeContainers("addRule")
    Service.updateHUD("addRule")
    return true, rule
end

function Service.updateRule(ruleId, patch)
    local rules = Service.getRules()
    if type(patch) ~= "table" then return false, "invalidPatch" end
    for i = 1, #rules do
        local r = rules[i]
        if r.id == ruleId or r.spellID == ruleId then
            if patch.enabled ~= nil then r.enabled = patch.enabled == true end
            if patch.maxTargets ~= nil then r.maxTargets = math.floor(clamp(patch.maxTargets, 1, 4, r.maxTargets or 1)) end
            if patch.onlyFromPlayer ~= nil then r.onlyFromPlayer = patch.onlyFromPlayer == true end
            if patch.alertWhenMissing ~= nil then r.alertWhenMissing = patch.alertWhenMissing == true end
            if isSafeString(patch.label) then r.label = patch.label end
            markChanged()
            Service.syncNativeContainers("updateRule")
            Service.updateHUD("updateRule")
            return true, r
        end
    end
    return false, "notFound"
end

function Service.removeRule(ruleId)
    local rules = Service.getRules()
    for i = 1, #rules do
        local r = rules[i]
        if r.id == ruleId or r.spellID == ruleId then
            table.remove(rules, i)
            markChanged()
            Service.syncNativeContainers("removeRule")
            Service.updateHUD("removeRule")
            return true, "removed"
        end
    end
    return false, "notFound"
end

function Service.loadClassPresets()
    local presets = Service.getClassPresets()
    local added = 0
    for i = 1, #presets do
        local ok = Service.addRule(presets[i])
        if ok then added = added + 1 end
    end
    return true, added
end

function Service.addFromAlert(alertData)
    if type(alertData) ~= "table" then return false, "invalidAlert" end
    local sid = math.floor(tonumber(alertData.spellID) or 0)
    if sid <= 0 then return false, "missingSpellID" end
    return Service.addRule({
        spellID = sid,
        maxTargets = 1,
        onlyFromPlayer = true,
        alertWhenMissing = true,
    })
end

local function getScanUnits()
    local units = {}
    local isRaid = _G.IsInRaid and _G.IsInRaid() == true
    if isRaid then
        local numFn = api.GetNumGroupMembers or _G.GetNumGroupMembers
        local okN, count = (type(numFn) == "function") and pcall(numFn) or false, 0
        count = (okN and isSafeNumber(count)) and math.min(40, math.floor(count)) or 0
        for i = 1, count do
            units[#units + 1] = "raid" .. tostring(i)
        end
        if #units == 0 then
            units[1] = "player"
        end
    else
        units[1] = "player"
        for i = 1, 4 do
            local u = "party" .. tostring(i)
            local existsFn = api.UnitExists or _G.UnitExists
            if type(existsFn) == "function" then
                local okE, exists = pcall(existsFn, u)
                if okE and isSafeBoolean(exists) and exists == true then
                    units[#units + 1] = u
                end
            end
        end
    end
    return units
end

local function getCuratedNativeUnits()
    local isRaid = _G.IsInRaid and _G.IsInRaid() == true
    if not isRaid then
        return { "player", "party1", "party2", "party3", "party4" }
    end
    local out = { "player", "focus", "target" }
    local seen = { player = true }
    local tankCount = 0
    local numFn = api.GetNumGroupMembers or _G.GetNumGroupMembers
    local roleFn = api.UnitGroupRolesAssigned or _G.UnitGroupRolesAssigned
    if type(numFn) == "function" and type(roleFn) == "function" then
        local okN, count = pcall(numFn)
        count = (okN and isSafeNumber(count)) and math.min(40, math.floor(count)) or 0
        for i = 1, count do
            if tankCount >= 3 then break end
            local u = "raid" .. tostring(i)
            local okR, role = pcall(roleFn, u)
            if okR and role == "TANK" and not seen[u] then
                seen[u] = true
                out[#out + 1] = u
                tankCount = tankCount + 1
            end
        end
    end
    return out
end

local function isAuraFromPlayerSafe(aura)
    if type(aura) ~= "table" then return false end
    if isSafeBoolean(aura.isFromPlayerOrPlayerPet) then
        return aura.isFromPlayerOrPlayerPet == true
    end
    if isSafeString(aura.sourceUnit) then
        return aura.sourceUnit == "player" or aura.sourceUnit == "pet" or aura.sourceUnit == "vehicle"
    end
    return false
end

local function getUnitShortName(unit)
    local nameFn = api.UnitName or _G.UnitName
    if type(nameFn) ~= "function" then return unit end
    local ok, name = pcall(nameFn, unit)
    if ok and isSafeString(name) and name ~= "" then
        return name
    end
    return unit
end

local function scanRuleMatches(rule, units)
    local matches = {}
    local cAura = _G.C_UnitAuras or api.C_UnitAuras
    if not cAura or type(cAura.GetUnitAuraBySpellID) ~= "function" then
        return matches
    end
    local sid = rule.spellID
    for i = 1, #units do
        local unit = units[i]
        local ok, aura = pcall(cAura.GetUnitAuraBySpellID, unit, sid)
        if ok and type(aura) == "table" then
            if (not rule.onlyFromPlayer) or isAuraFromPlayerSafe(aura) then
                matches[#matches + 1] = {
                    unit = unit,
                    unitName = getUnitShortName(unit),
                    aura = aura,
                }
                if #matches >= (rule.maxTargets or 1) then
                    break
                end
            end
        end
    end
    return matches
end

local function anyEnabledRuleSecretInCombat()
    if not inCombat() then return false end
    local cSec = api.C_Secrets or _G.C_Secrets
    if not cSec or type(cSec.ShouldSpellAuraBeSecret) ~= "function" then
        return false
    end
    local rules = Service.getRules()
    for i = 1, #rules do
        local r = rules[i]
        if r and r.enabled ~= false then
            local ok, isSec = pcall(cSec.ShouldSpellAuraBeSecret, r.spellID)
            if ok and isSec == true then
                return true
            end
        end
    end
    return false
end

function Service.prewarmHUDFrames()
    if Service.parentFrame then return true end
    if inCombat() then
        Service.prewarmPending = true
        return false, "combatDeferred"
    end
    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then return false, "uiUnavailable" end

    local container = api.CreateFrame("Frame", "EAM_GroupCapAuraFrame", parent)
    container:SetSize(200, 56)
    container:SetPoint("CENTER", parent, "CENTER", 0, 160)
    safeCall(container, "SetFrameStrata", "MEDIUM")
    safeCall(container, "SetClampedToScreen", true)
    safeCall(container, "SetMovable", true)
    Service.parentFrame = container

    Service.slots = {}
    for i = 1, MAX_SLOTS do
        local f = api.CreateFrame("Frame", "EAM_GroupCapAuraSlot_" .. tostring(i), container)
        f:SetSize(44, 44)
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(f)
        icon:SetTexture(DEFAULT_ICON)
        f.icon = icon

        local cd = api.CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
        cd:SetAllPoints(f)
        safeCall(cd, "SetDrawEdge", false)
        f.cooldown = cd

        local border = f:CreateTexture(nil, "OVERLAY")
        border:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
        border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
        if border.SetColorTexture then pcall(border.SetColorTexture, border, 0.2, 0.9, 0.5, 0.35) end
        f.border = border

        local count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        f.countText = count

        local nameText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("TOP", f, "BOTTOM", 0, -2)
        safeCall(nameText, "SetJustifyH", "CENTER")
        f.nameText = nameText

        local missText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        missText:SetPoint("CENTER", f, "CENTER", 0, 0)
        safeCall(missText, "SetJustifyH", "CENTER")
        missText:Hide()
        f.missText = missText

        f:Hide()
        Service.slots[i] = f
    end

    container:Hide()
    Service.prewarmPending = false
    return true
end

-- Track B: Independent lightweight native CustomAuraContainer pool (does NOT touch AuraContainerService.createdContainerCount!)
function Service.syncNativeContainers()
    if inCombat() then
        Service.nativePending = true
        return false, "combatDeferred"
    end
    local capSvc = EAM.Services and EAM.Services.AuraCapabilityService
    if not capSvc or not capSvc.isNative or not capSvc.isNative() then
        return false, "notNative"
    end
    local rules = Service.getRules()
    local includeSpellIDs = {}
    local hasAny = false
    for i = 1, #rules do
        if rules[i] and rules[i].enabled ~= false and isSafeNumber(rules[i].spellID) and rules[i].spellID > 0 then
            includeSpellIDs[rules[i].spellID] = true
            hasAny = true
        end
    end
    if not hasAny or not isModuleEnabled() then
        for i = 1, #Service.nativeContainers do
            local c = Service.nativeContainers[i]
            if c then
                safeCall(c, "SetEnabled", false)
                c:Hide()
            end
        end
        Service.nativePending = false
        return true, "disabled"
    end

    local parent = _G.UIParent
    if not parent or type(api.CreateFrame) ~= "function" then return false, "uiUnavailable" end
    if not Service.nativeRoot then
        local root = api.CreateFrame("Frame", "EAM_GroupCapNativeRoot", parent)
        root:SetSize(240, 56)
        root:SetPoint("CENTER", parent, "CENTER", 0, 160)
        root:Hide()
        Service.nativeRoot = root
    end

    local units = getCuratedNativeUnits()
    Service.nativeUnitList = units
    local cfg = Service.getConfig()
    local size = cfg.iconSize or 44
    local gap = cfg.spacing or 8

    for i = 1, #units do
        local unit = units[i]
        local c = Service.nativeContainers[i]
        if not c then
            local okC, created = pcall(api.CreateFrame, "AuraContainer", nil, Service.nativeRoot, "CustomAuraContainerTemplate")
            if okC and created then
                c = created
                Service.nativeContainers[i] = c
            end
        end
        if c then
            safeCall(c, "SetEnabled", false)
            safeCall(c, "SetUnit", unit)
            if type(c.AddAuraGroup) == "function" and not Service.nativeContainerGroupAdded[i] then
                local nativeRenderer = EAM.UI and EAM.UI.NativeAuraRenderer
                local initCapButton = function(button)
                    if nativeRenderer and type(nativeRenderer.initializeFrame) == "function" then
                        pcall(nativeRenderer.initializeFrame, button, {
                            elementWidth = size,
                            elementHeight = size,
                            showStacks = false,
                            showName = false,
                            showCountdown = true,
                        }, true)
                    end
                end
                local gOpts = {
                    templateNames = { "CustomAuraButtonTemplate" },
                    initializeFrame = initCapButton,
                    candidateFilters = {
                        includeSpellIDs = includeSpellIDs,
                        isFromPlayerOrPlayerPet = true,
                    },
                    maxFrameCount = 2,
                    layout = { elementWidth = size, elementHeight = size, elementSpacing = gap },
                }
                pcall(c.AddAuraGroup, c, "EAM_CAP_GRP", "HELPFUL|PLAYER", gOpts)
                if type(c.SetAuraGroupLayout) == "function" then
                    pcall(c.SetAuraGroupLayout, c, "EAM_CAP_GRP", gOpts.layout)
                end
                Service.nativeContainerGroupAdded[i] = true
            end
            c:ClearAllPoints()
            c:SetPoint("LEFT", Service.nativeRoot, "LEFT", (i - 1) * (size + gap), 0)
            c:SetSize(size, size)
            safeCall(c, "SetEnabled", true)
            c:Show()
        end
    end
    for i = #units + 1, #Service.nativeContainers do
        local c = Service.nativeContainers[i]
        if c then
            safeCall(c, "SetEnabled", false)
            c:Hide()
        end
    end
    Service.nativePending = false
    return true, #units
end

local function positionSlot(slot, idx, size, gap)
    slot:SetSize(size, size)
    slot:ClearAllPoints()
    slot:SetPoint("TOPLEFT", Service.parentFrame, "TOPLEFT", (idx - 1) * (size + gap), 0)
end

local function applyTrackASlot(slot, icon, label, active, aura, missingCount, showName, now)
    slot.icon:SetTexture(icon or DEFAULT_ICON)
    if active then
        if slot.icon.SetDesaturated then pcall(slot.icon.SetDesaturated, slot.icon, false) end
        if slot.border.SetColorTexture then pcall(slot.border.SetColorTexture, slot.border, 0.20, 0.92, 0.45, 0.45) end
        slot.missText:Hide()
        if type(aura) == "table" then
            local cAura = _G.C_UnitAuras or api.C_UnitAuras
            local appliedDur = false
            if cAura and type(cAura.GetAuraDuration) == "function" and aura.auraInstanceID ~= nil and slot.cooldown.SetCooldownFromDurationObject then
                local okD, durObj = pcall(cAura.GetAuraDuration, aura.unit or "player", aura.auraInstanceID)
                if okD and durObj ~= nil then
                    pcall(slot.cooldown.SetCooldownFromDurationObject, slot.cooldown, durObj)
                    appliedDur = true
                end
            end
            if not appliedDur and isSafeNumber(aura.expirationTime) and isSafeNumber(aura.duration) and aura.duration > 0 and slot.cooldown.SetCooldown then
                pcall(slot.cooldown.SetCooldown, slot.cooldown, aura.expirationTime - aura.duration, aura.duration)
            end
            local apps = isSafeNumber(aura.applications) and aura.applications or 0
            slot.countText:SetText(apps > 1 and tostring(apps) or "")
        else
            if slot.cooldown.Clear then pcall(slot.cooldown.Clear, slot.cooldown) end
            slot.countText:SetText("")
        end
    else
        if slot.icon.SetDesaturated then pcall(slot.icon.SetDesaturated, slot.icon, true) end
        if slot.border.SetColorTexture then pcall(slot.border.SetColorTexture, slot.border, 1.00, 0.22, 0.18, 0.72) end
        if slot.cooldown.Clear then pcall(slot.cooldown.Clear, slot.cooldown) end
        slot.countText:SetText("")
        slot.missText:SetText(string.format(localized("EAM_GROUP_CAP_MISSING_FMT", "缺 %d"), missingCount or 1))
        slot.missText:Show()
    end
    if showName and isSafeString(label) and label ~= "" then
        slot.nameText:SetText(label)
        slot.nameText:Show()
    else
        slot.nameText:SetText("")
        slot.nameText:Hide()
    end
    slot:Show()
end

function Service.updateHUD()
    if not isModuleEnabled() then
        if Service.parentFrame then Service.parentFrame:Hide() end
        if Service.nativeRoot then Service.nativeRoot:Hide() end
        return false, "moduleDisabled"
    end
    if not Service.parentFrame then
        if inCombat() then
            Service.prewarmPending = true
            return false, "combatDeferred"
        end
        if not Service.prewarmHUDFrames() then return false, "uiUnavailable" end
    end

    local cfg = Service.getConfig()
    local size = cfg.iconSize or 44
    local gap = cfg.spacing or 8
    local showName = cfg.showTargetName ~= false
    local now = getNow()
    local isPreview = Service.previewUntil > now

    if not inCombat() then
        Service.parentFrame:ClearAllPoints()
        Service.parentFrame:SetPoint(cfg.point or "CENTER", _G.UIParent, cfg.point or "CENTER", cfg.x or 0, cfg.y or 160)
        if Service.nativeRoot then
            Service.nativeRoot:ClearAllPoints()
            Service.nativeRoot:SetPoint(cfg.point or "CENTER", _G.UIParent, cfg.point or "CENTER", cfg.x or 0, cfg.y or 160)
        end
    end

    -- Track switch: use Track B native containers in combat when aura secrecy applies
    if not isPreview and anyEnabledRuleSecretInCombat() and #Service.nativeContainers > 0 then
        Service.activeTrack = "TRACK_B"
        Service.parentFrame:Hide()
        if Service.nativeRoot then Service.nativeRoot:Show() end
        return true, "TRACK_B"
    end

    Service.activeTrack = "TRACK_A"
    if Service.nativeRoot then Service.nativeRoot:Hide() end

    local rules = Service.getRules()
    local visible = 0

    if isPreview then
        local sampleCount = math.min(3, MAX_SLOTS)
        for i = 1, sampleCount do
            visible = visible + 1
            local slot = Service.slots[visible]
            if not inCombat() then positionSlot(slot, visible, size, gap) end
            if i == 1 then
                applyTrackASlot(slot, 134206, "Tank1", true, nil, 0, showName, now)
            elseif i == 2 then
                applyTrackASlot(slot, 135944, "Tank2", true, nil, 0, showName, now)
            else
                applyTrackASlot(slot, 135915, "缺額", false, nil, 1, showName, now)
            end
        end
    else
        local units = getScanUnits()
        for rIdx = 1, #rules do
            local rule = rules[rIdx]
            if rule and rule.enabled ~= false then
                local _, icon = getSpellMeta(rule.spellID, rule.label)
                local matches = scanRuleMatches(rule, units)
                local maxT = rule.maxTargets or 1
                for mIdx = 1, #matches do
                    if visible < MAX_SLOTS then
                        visible = visible + 1
                        local slot = Service.slots[visible]
                        if not inCombat() then positionSlot(slot, visible, size, gap) end
                        applyTrackASlot(slot, icon, matches[mIdx].unitName, true, matches[mIdx].aura, 0, showName, now)
                    end
                end
                local missing = maxT - #matches
                local wantMissing = (rule.alertWhenMissing ~= false) and (cfg.alertWhenMissing ~= false)
                if missing > 0 and wantMissing and visible < MAX_SLOTS then
                    visible = visible + 1
                    local slot = Service.slots[visible]
                    if not inCombat() then positionSlot(slot, visible, size, gap) end
                    applyTrackASlot(slot, icon, rule.label, false, nil, missing, showName, now)
                end
            end
        end
    end

    for i = visible + 1, MAX_SLOTS do
        if Service.slots[i] then Service.slots[i]:Hide() end
    end

    if visible > 0 or Service.isMoving then
        Service.parentFrame:Show()
    else
        Service.parentFrame:Hide()
    end
    return true, visible
end

function Service.onModuleToggle(_, reason)
    Service.syncNativeContainers(reason or "moduleToggle")
    Service.updateHUD(reason or "moduleToggle")
end

function Service.triggerTestPreview(seconds)
    if inCombat() then return false, "combatBlocked" end
    local dur = clamp(seconds, 3, 60, PREVIEW_SECONDS)
    Service.previewGeneration = Service.previewGeneration + 1
    local myGen = Service.previewGeneration
    Service.previewUntil = getNow() + dur
    Service.updateHUD("testPreview")
    local timer = api.C_Timer or _G.C_Timer
    if timer and type(timer.After) == "function" then
        timer.After(dur, function()
            if Service.previewGeneration == myGen then
                Service.previewUntil = 0
                Service.updateHUD("testPreviewEnd")
            end
        end)
    end
    return true, "previewStarted"
end

function Service.setActiveAnchors(enable)
    if inCombat() then return false, "combatDeferred" end
    if not Service.prewarmHUDFrames() then return false, "uiUnavailable" end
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
                local cfg = Service.getConfig()
                cfg.point = pt or "CENTER"
                cfg.x = math.floor((tonumber(x) or 0) + 0.5)
                cfg.y = math.floor((tonumber(y) or 0) + 0.5)
                markChanged()
            end
        end)
        p:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" then
                local isShift = (_G.IsShiftKeyDown and _G.IsShiftKeyDown()) == true
                if isShift and EAM.UI.ContextMenuBuilders and EAM.UI.ContextMenuBuilders.openMoverMenu then
                    EAM.UI.ContextMenuBuilders.openMoverMenu(self, "groupCapAura", "groupCapAura")
                    return
                end
                Service.setActiveAnchors(false)
            end
        end)
        Service.previewUntil = math.max(Service.previewUntil, getNow() + 60)
        Service.updateHUD("moveModeOn")
        p:Show()
    else
        safeCall(p, "EnableMouse", false)
        Service.previewUntil = 0
        Service.updateHUD("moveModeOff")
    end
    return true, Service.isMoving
end

local function onRefreshTimer()
    Service.refreshQueued = false
    Service.updateHUD("event")
end

local function scheduleRefresh()
    if Service.refreshQueued or not isModuleEnabled() then return end
    local sched = EAM.Modules and EAM.Modules.Scheduler
    if sched and type(sched.after) == "function" then
        Service.refreshQueued = true
        sched.after(0.10, onRefreshTimer)
    else
        Service.updateHUD("event")
    end
end

local function onEvent(eventName, arg1)
    if eventName == "PLAYER_REGEN_ENABLED" then
        if Service.prewarmPending then Service.prewarmHUDFrames() end
        if Service.nativePending then Service.syncNativeContainers("combatEnd") end
        scheduleRefresh()
        return
    end
    if eventName == "PLAYER_REGEN_DISABLED" then
        scheduleRefresh()
        return
    end
    if eventName == "GROUP_ROSTER_UPDATE" then
        if not inCombat() then Service.syncNativeContainers("roster") end
        scheduleRefresh()
        return
    end
    if eventName == "UNIT_AURA" and isSafeString(arg1) then
        if arg1 == "player" or string.sub(arg1, 1, 5) == "party" or string.sub(arg1, 1, 4) == "raid" then
            scheduleRefresh()
        end
    end
end

function Service.initialize()
    if Service.initialized then return true, "unchanged" end
    Service.initialized = true
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and type(router.register) == "function" then
        router.register("UNIT_AURA", onEvent)
        router.register("GROUP_ROSTER_UPDATE", onEvent)
        router.register("PLAYER_REGEN_DISABLED", onEvent)
        router.register("PLAYER_REGEN_ENABLED", onEvent)
    end
    Service.prewarmHUDFrames()
    Service.syncNativeContainers("initialize")
    return true, "initialized"
end
