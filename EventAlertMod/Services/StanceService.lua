--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail / Forever Dual-Flavor
Module: Services/StanceService
檔案: Services\StanceService.lua

理念:
- Forever 1.60.1 戰士三姿態 (2457/71/2458) 具 SPELL_ATTR1_NO_AURA_ICON (0x10000000)，一般光環 API 與原生容器無法偵測。
- 透過官方 Shapeshift API (GetNumShapeshiftForms / GetShapeshiftFormInfo) 動態偵測當前姿態／形態／光環／守護，零寫死 ID，雙版本通用。
- 當 playerAuras 中包含當前作用中姿態且一般光環查詢為 nil 時，由本服務預暖之輕量安全框架自動補償顯示（不重複疊圖）。

邊界:
- 脫戰預暖固定 4 槽；戰鬥中不建立框架。
- 絕不對 Secret Value 做比較、算術或布林分支。
]]
local _, EAM = ...

EAM.Services = EAM.Services or {}

local api = EAM.API or {}
local Util = EAM.Util or {}
local ModuleController = EAM.Modules and EAM.Modules.ModuleController

local MAX_STANCE_SLOTS = 4
local DEFAULT_ICON = 134400

local KNOWN_STANCE_IDS = {
    [2457] = true,   -- Classic/Forever Battle Stance
    [71] = true,     -- Classic/Forever Defensive Stance
    [2458] = true,   -- Classic/Forever Berserker Stance
    [386164] = true, -- Retail Battle Stance
    [386208] = true, -- Retail Defensive Stance
    [386196] = true, -- Retail Berserker Stance
}

local Service = {
    initialized = false,
    parentFrame = nil,
    slots = {},
    refreshQueued = false,
    prewarmPending = false,
    activeCount = 0,
    cachedForms = {},
}
EAM.Services.StanceService = Service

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

local function isSafeString(v)
    if Util.isSafeString then
        return Util.isSafeString(v)
    end
    if v ~= nil and _G.issecretvalue and _G.issecretvalue(v) then
        return false
    end
    return type(v) == "string"
end

local function safeCall(target, methodName, ...)
    if not target then return false end
    local ok, method = pcall(function() return target[methodName] end)
    if not ok or type(method) ~= "function" then return false end
    return pcall(method, target, ...)
end

local function getSpellDisplayName(spellID, fallback)
    local cSpell = _G.C_Spell or api.C_Spell
    if spellID and cSpell and type(cSpell.GetSpellInfo) == "function" then
        local ok, info = pcall(cSpell.GetSpellInfo, spellID)
        if ok and type(info) == "table" and isSafeString(info.name) and info.name ~= "" then
            return info.name
        end
    end
    return fallback or ("Stance " .. tostring(spellID or 0))
end

local function getSpellIconFallback(spellID)
    local cSpell = _G.C_Spell or api.C_Spell
    if spellID and cSpell and type(cSpell.GetSpellTexture) == "function" then
        local ok, tex = pcall(cSpell.GetSpellTexture, spellID)
        if ok and tex then return tex end
    end
    return DEFAULT_ICON
end

local function scanForms()
    local list = {}
    local getNum = api.GetNumShapeshiftForms or _G.GetNumShapeshiftForms
    local getInfo = api.GetShapeshiftFormInfo or _G.GetShapeshiftFormInfo
    if type(getNum) ~= "function" or type(getInfo) ~= "function" then
        Service.cachedForms = list
        return list
    end
    local okN, numForms = pcall(getNum)
    if not okN or not isSafeNumber(numForms) or numForms <= 0 then
        Service.cachedForms = list
        return list
    end
    for i = 1, math.floor(numForms) do
        local okI, tex, isActive, isCastable, spellID = pcall(getInfo, i)
        if okI and isSafeNumber(spellID) and spellID > 0 then
            local activeSafe = isSafeBoolean(isActive) and isActive == true or false
            local castableSafe = isSafeBoolean(isCastable) and isCastable == true or false
            list[#list + 1] = {
                formIndex = i,
                spellID = spellID,
                icon = tex or getSpellIconFallback(spellID),
                name = getSpellDisplayName(spellID),
                active = activeSafe,
                isCastable = castableSafe,
            }
        end
    end
    Service.cachedForms = list
    return list
end

function Service.getAllForms()
    return scanForms()
end

function Service.getActiveStance()
    local forms = scanForms()
    for i = 1, #forms do
        if forms[i].active then
            return forms[i]
        end
    end
    return nil
end

function Service.getStanceInfoBySpellID(spellID)
    local targetID = tonumber(spellID) or 0
    local out = {
        active = false,
        formIndex = nil,
        spellID = targetID,
        icon = getSpellIconFallback(targetID),
        name = getSpellDisplayName(targetID),
    }
    if targetID <= 0 then
        local active = Service.getActiveStance()
        if active then
            out.active = true
            out.formIndex = active.formIndex
            out.spellID = active.spellID
            out.icon = active.icon
            out.name = active.name
        end
        return out
    end
    local forms = scanForms()
    for i = 1, #forms do
        local f = forms[i]
        if f.spellID == targetID then
            out.active = f.active
            out.formIndex = f.formIndex
            out.icon = f.icon or out.icon
            out.name = f.name or out.name
            return out
        end
    end
    return out
end

function Service.isStanceSpell(spellID)
    local targetID = tonumber(spellID) or 0
    if targetID <= 0 then return false end
    if KNOWN_STANCE_IDS[targetID] then return true end
    local forms = scanForms()
    for i = 1, #forms do
        if forms[i].spellID == targetID then
            return true
        end
    end
    return false
end

local function isVisibleAsStandardAura(spellID)
    local cAura = _G.C_UnitAuras or api.C_UnitAuras
    if cAura and type(cAura.GetPlayerAuraBySpellID) == "function" then
        local ok, aura = pcall(cAura.GetPlayerAuraBySpellID, spellID)
        if ok and aura ~= nil then
            return true
        end
    end
    return false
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
    local container = api.CreateFrame("Frame", "EAM_StanceAuraFrame", parent)
    container:SetSize(40, 40)
    container:SetPoint("CENTER", parent, "CENTER", -160, 120)
    safeCall(container, "SetFrameStrata", "MEDIUM")
    safeCall(container, "SetClampedToScreen", true)
    Service.parentFrame = container

    Service.slots = {}
    for i = 1, MAX_STANCE_SLOTS do
        local slot = api.CreateFrame("Frame", "EAM_StanceAuraSlot_" .. tostring(i), container)
        slot:SetSize(40, 40)
        slot:SetPoint("LEFT", container, "LEFT", (i - 1) * 46, 0)
        local icon = slot:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(slot)
        icon:SetTexture(DEFAULT_ICON)
        slot.icon = icon
        local border = slot:CreateTexture(nil, "OVERLAY")
        border:SetPoint("TOPLEFT", slot, "TOPLEFT", -2, 2)
        border:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 2, -2)
        if border.SetColorTexture then
            pcall(border.SetColorTexture, border, 0.15, 0.82, 1.00, 0.40)
        end
        slot.border = border
        local label = slot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOP", slot, "BOTTOM", 0, -2)
        safeCall(label, "SetJustifyH", "CENTER")
        slot.label = label
        slot:Hide()
        Service.slots[i] = slot
    end
    container:Hide()
    Service.prewarmPending = false
    return true
end

function Service.updateCompensationHUD()
    if ModuleController and not ModuleController.isEnabled(EAM.Constants.MODULE_KEYS.playerAura) then
        if Service.parentFrame then Service.parentFrame:Hide() end
        Service.activeCount = 0
        return false, "moduleDisabled"
    end
    if not Service.parentFrame then
        if inCombat() then
            Service.prewarmPending = true
            return false, "combatDeferred"
        end
        if not Service.prewarmHUDFrames() then
            return false, "uiUnavailable"
        end
    end

    local sv = EAM.Modules and EAM.Modules.SavedVariables
    local alerts = sv and sv.getActiveAlerts and sv.getActiveAlerts() or (EAM.db and EAM.db.alerts)
    local playerAuras = alerts and alerts.playerAuras
    local forms = scanForms()
    local activeBySpell = {}
    for i = 1, #forms do
        if forms[i].active then
            activeBySpell[forms[i].spellID] = forms[i]
        end
    end

    local matches = {}
    if type(playerAuras) == "table" then
        for _, alert in pairs(playerAuras) do
            if type(alert) == "table" and alert.enabled ~= false and isSafeNumber(alert.spellID) then
                local st = activeBySpell[alert.spellID]
                if st and alert.unitScope ~= "PET_ONLY" and not isVisibleAsStandardAura(alert.spellID) then
                    matches[#matches + 1] = { alert = alert, stance = st }
                end
            end
        end
    end

    local cfg = EAM.db and EAM.db.config
    local iconSize = (cfg and isSafeNumber(cfg.iconSize) and cfg.iconSize > 0) and cfg.iconSize or 40
    local spacing = (cfg and isSafeNumber(cfg.iconSpacing) and cfg.iconSpacing >= 0) and cfg.iconSpacing or 6
    local showName = not cfg or cfg.showSpellName ~= false

    if not inCombat() then
        local frames = EAM.db and EAM.db.layout and EAM.db.layout.frames
        local selfCfg = frames and frames.selfAura
        local pt = selfCfg and selfCfg.point or "CENTER"
        local x = (selfCfg and selfCfg.x or 0) - (iconSize + spacing)
        local y = selfCfg and selfCfg.y or 120
        Service.parentFrame:ClearAllPoints()
        Service.parentFrame:SetPoint(pt, _G.UIParent, pt, x, y)
    end

    local count = math.min(#matches, MAX_STANCE_SLOTS)
    for i = 1, count do
        local m = matches[i]
        local slot = Service.slots[i]
        if not inCombat() then
            slot:SetSize(iconSize, iconSize)
            slot:ClearAllPoints()
            slot:SetPoint("RIGHT", Service.parentFrame, "RIGHT", -((i - 1) * (iconSize + spacing)), 0)
        end
        slot.icon:SetTexture(m.alert.customIcon or m.stance.icon or DEFAULT_ICON)
        if showName then
            local nm = (isSafeString(m.alert.customName) and m.alert.customName ~= "") and m.alert.customName or m.stance.name
            slot.label:SetText(tostring(nm or ""))
            slot.label:Show()
        else
            slot.label:SetText("")
            slot.label:Hide()
        end
        slot:Show()
    end
    for i = count + 1, MAX_STANCE_SLOTS do
        if Service.slots[i] then Service.slots[i]:Hide() end
    end

    Service.activeCount = count
    if count > 0 then
        Service.parentFrame:Show()
    else
        Service.parentFrame:Hide()
    end
    return true, count
end

local function onRefreshTimer()
    Service.refreshQueued = false
    Service.updateCompensationHUD()
end

local function scheduleRefresh()
    if Service.refreshQueued then return end
    local sched = EAM.Modules and EAM.Modules.Scheduler
    if sched and type(sched.after) == "function" then
        Service.refreshQueued = true
        sched.after(0.05, onRefreshTimer)
    else
        Service.updateCompensationHUD()
    end
end

local function onEvent(eventName)
    if eventName == "PLAYER_REGEN_ENABLED" and Service.prewarmPending then
        Service.prewarmHUDFrames()
    end
    scheduleRefresh()
end

function Service.initialize()
    if Service.initialized then
        return true, "unchanged"
    end
    Service.initialized = true
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and type(router.register) == "function" then
        router.register("UPDATE_SHAPESHIFT_FORM", onEvent)
        router.register("UPDATE_SHAPESHIFT_FORMS", onEvent)
        router.register("PLAYER_ENTERING_WORLD", onEvent)
        router.register("PLAYER_REGEN_ENABLED", onEvent)
        router.register("EAM_AURA_CONFIG_CHANGED", onEvent)
    end
    Service.prewarmHUDFrames()
    return true, "initialized"
end
