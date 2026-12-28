--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Services/SynergyFocusService
檔案: Services\SynergyFocusService.lua

理念:
- 提供獨立「聯動焦點模組（Focus Synergy）」，將主監控項目與多項聯動監控項目（每組 0..4 項）聚集於單一固定焦點位置。
- 無條件顯示邏輯：純粹以空間凝聚提升戰鬥專注度，各通道互不讀取對方的 Secret boolean，零戰鬥 taint。
- 支援 7 大來源（光環、技能冷卻、物品冷卻／裝備欄位、武器臨時附魔、圖騰、職業資源、角色屬性）與 4 大視覺形態（角落徽章、側邊副圖示、外環進度圈、狀態燈號與底緣細條）。

責任:
- 管理 EAM.db.synergyFocus.groups[classToken] 配對與 linkedItems 陣列 CRUD 及順序調整（向下相容舊版 entry.linked）。
- 脫戰預暖固定 16 槽 × 4 聯動子元件 HUD 框架（EAM_SynergyFocusFrame / EAM_SynergySlotFrame_1..16）。
- 以事件驅動＋Scheduler 節流（0.1s，靜態函式零閉包）單向寫入 DurationObject、UnitPowerPercent 或安全 scalar 計時／數值。
- 提供防重疊排版、15 秒測試預覽（無配對時自動展示多項聯動與全部 4 種形態）與可拖曳移動錨點（退出時清理腳本，支援 Shift+右鍵選單）。

邊界:
- 不於戰鬥中建立框架或重構父層錨點。
- 不對 Secret Value 進行算術、比較、索引、tostring 或布林分支。
- 不觸碰 Native CustomAuraContainer 或任何 Blizzard protected frame。
- 不直接註冊 EAM_MODULE_TOGGLE_CHANGED（統一由 ModuleController 透過 Service.onModuleToggle 派送）。
]]
local _, EAM = ...

EAM.Services = EAM.Services or {}

local api = EAM.API or {}
local Util = EAM.Util or {}
local ModuleController = EAM.Modules and EAM.Modules.ModuleController

local MAX_SLOTS = 16
local MAX_LINKED_PER_GROUP = 4
local RING_TEXTURE = "Interface\\AddOns\\EventAlertMod\\Textures\\ChargeRing128"
local DEFAULT_ICON = 134400
local PREVIEW_DEFAULT_SECONDS = 15

local SOURCE_ORDER = {
    "aura",
    "spellCooldown",
    "itemCooldown",
    "weaponEnchant",
    "totem",
    "playerResource",
    "playerStat",
    "stance",
    "targetHealth",
}

local VISUAL_MODE_ORDER = {
    "CORNER_BADGE",
    "SIDE_WING",
    "OUTER_RING",
    "LED_BAR",
}

local CORNER_ANCHORS = { "BOTTOMRIGHT", "BOTTOMLEFT", "TOPRIGHT", "TOPLEFT" }
local SIDE_ANCHORS = { "RIGHT", "LEFT", "TOP", "BOTTOM" }

local VALID_SOURCES = {
    aura = true,
    spellCooldown = true,
    itemCooldown = true,
    weaponEnchant = true,
    totem = true,
    playerResource = true,
    playerStat = true,
    stance = true,
    targetHealth = true,
}

local VALID_MODES = {
    CORNER_BADGE = true,
    SIDE_WING = true,
    OUTER_RING = true,
    LED_BAR = true,
}

local FALLBACK_STAT_KEYS = {
    "crit", "haste", "mastery", "versatility",
    "strength", "agility", "intellect", "stamina",
}

local DEFAULT_BAR_COLOR = { 0.20, 0.85, 1.00, 0.95 }
local DEFAULT_STAT_BAR_COLOR = { 0.95, 0.78, 0.25, 0.95 }

local Service = {
    initialized = false,
    isMoving = false,
    previewUntil = 0,
    previewGeneration = 0,
    parentFrame = nil,
    slots = {},
    refreshQueued = false,
    prewarmPending = false,
    SOURCE_ORDER = SOURCE_ORDER,
    VISUAL_MODE_ORDER = VISUAL_MODE_ORDER,
    CORNER_ANCHORS = CORNER_ANCHORS,
    SIDE_ANCHORS = SIDE_ANCHORS,
    MAX_SLOTS = MAX_SLOTS,
    MAX_LINKED_PER_GROUP = MAX_LINKED_PER_GROUP,
    hasDedicatedHUD = true,
}
EAM.Services.SynergyFocusService = Service

local function inCombat()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end

local function safeCall(target, methodName, ...)
    if not target then
        return false
    end
    local ok, method = pcall(function()
        return target[methodName]
    end)
    if not ok or type(method) ~= "function" then
        return false
    end
    return pcall(method, target, ...)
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

local function isSafePositiveNumber(v)
    return isSafeNumber(v) and v > 0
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

local function clamp(num, lo, hi, fallback)
    num = tonumber(num)
    if not isSafeNumber(num) then
        return fallback
    end
    if num < lo then return lo end
    if num > hi then return hi end
    return num
end

local function getNow()
    local fn = api.GetTime or _G.GetTime
    if type(fn) == "function" then
        local ok, t = pcall(fn)
        if ok and isSafeNumber(t) then
            return t
        end
    end
    return 0
end

local function getClassToken()
    local sv = EAM.Modules and EAM.Modules.SavedVariables
    if sv and type(sv.getActiveClassToken) == "function" then
        local tok = sv.getActiveClassToken()
        if isSafeString(tok) and tok ~= "" then
            return tok
        end
    end
    local uc = _G.UnitClass
    if type(uc) == "function" then
        local ok, _, tok = pcall(uc, "player")
        if ok and isSafeString(tok) and tok ~= "" then
            return tok
        end
    end
    return "WARRIOR"
end

local function getResourceCatalog()
    return EAM.Data and EAM.Data.PlayerResourceCatalog
end

local function getStatService()
    return EAM.Services and EAM.Services.PlayerStatService
end

local function localizedText(key, fallback)
    return (EAM.L and key and EAM.L[key]) or fallback or key
end

function Service.getAvailableResourceKeys()
    local cat = getResourceCatalog()
    local out = {}
    local seen = {}
    if not cat then
        return { "MANA", "RAGE", "ENERGY", "FOCUS", "COMBO_POINTS", "RUNES", "RUNIC_POWER" }
    end
    local cls = getClassToken()
    local classList = cat.ClassFallback and cat.ClassFallback[cls]
    if type(classList) == "table" then
        for i = 1, #classList do
            local k = classList[i]
            if k and not seen[k] and cat.ByKey and cat.ByKey[k] then
                seen[k] = true
                out[#out + 1] = k
            end
        end
    end
    local defs = cat.Definitions
    if type(defs) == "table" then
        for i = 1, #defs do
            local d = defs[i]
            if d and d.key and not seen[d.key] then
                seen[d.key] = true
                out[#out + 1] = d.key
            end
        end
    end
    if #out == 0 then
        out[1] = "MANA"
    end
    return out
end

function Service.getAvailableStatKeys()
    local ps = getStatService()
    if ps then
        if type(ps.getOrder) == "function" then
            local ok, order = pcall(ps.getOrder)
            if ok and type(order) == "table" and #order > 0 then
                local copy = {}
                for i = 1, #order do
                    copy[i] = order[i]
                end
                return copy
            end
        end
        local base = EAM.isForever and ps.FOREVER_ORDERED_KEYS or ps.RETAIL_ORDERED_KEYS
        if type(base) == "table" and #base > 0 then
            local copy = {}
            for i = 1, #base do
                copy[i] = base[i]
            end
            return copy
        end
    end
    local fallback = {}
    for i = 1, #FALLBACK_STAT_KEYS do
        fallback[i] = FALLBACK_STAT_KEYS[i]
    end
    return fallback
end

local function getDefaultResourceKey()
    local cat = getResourceCatalog()
    local cls = getClassToken()
    local classList = cat and cat.ClassFallback and cat.ClassFallback[cls]
    if type(classList) == "table" and classList[1] then
        return classList[1]
    end
    return "MANA"
end

local function getDefaultStatKey()
    local ps = getStatService()
    if ps and ps.DEFINITIONS and ps.DEFINITIONS.crit then
        return "crit"
    end
    local keys = Service.getAvailableStatKeys()
    return keys[1] or "crit"
end

local function isModuleEnabled()
    if ModuleController and ModuleController.isEnabled then
        local key = EAM.Constants and EAM.Constants.MODULE_KEYS and EAM.Constants.MODULE_KEYS.synergyFocus
        if key and not ModuleController.isEnabled(key) then
            return false
        end
    end
    local cfg = EAM.db and EAM.db.synergyFocus
    if type(cfg) == "table" and cfg.enabled == false then
        return false
    end
    return true
end

function Service.getConfig()
    EAM.db = EAM.db or {}
    local cfg = EAM.db.synergyFocus
    if type(cfg) ~= "table" then
        cfg = {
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
        }
        EAM.db.synergyFocus = cfg
    end
    cfg.groups = type(cfg.groups) == "table" and cfg.groups or {}
    cfg.iconSize = clamp(cfg.iconSize, 28, 96, 48)
    cfg.spacing = clamp(cfg.spacing, 0, 48, 12)
    cfg.columns = math.floor(clamp(cfg.columns, 1, 16, 6))
    return cfg
end

local function normalizeSource(src, fallbackKind)
    local out = {}
    if type(src) ~= "table" then
        out.kind = fallbackKind or "spellCooldown"
    else
        out.kind = VALID_SOURCES[src.kind] and src.kind or (fallbackKind or "spellCooldown")
        out.unit = (src.unit == "target") and "target" or "player"
        if src.spellID ~= nil then
            local sid = math.floor(tonumber(src.spellID) or 0)
            if sid > 0 then out.spellID = sid end
        end
        if src.itemID ~= nil then
            local iid = math.floor(tonumber(src.itemID) or 0)
            if iid > 0 then out.itemID = iid end
        end
        if src.slotID ~= nil then
            local slot = math.floor(tonumber(src.slotID) or 0)
            if slot >= 1 and slot <= 19 then out.slotID = slot end
        end
        if src.slot ~= nil then
            local wSlot = math.floor(tonumber(src.slot) or 0)
            if wSlot == 16 or wSlot == 17 or wSlot == 18 then out.slot = wSlot end
        end
        if src.totemSlot ~= nil then
            local tSlot = math.floor(tonumber(src.totemSlot) or 0)
            if tSlot >= 1 and tSlot <= 4 then out.totemSlot = tSlot end
        end
        if isSafeString(src.resourceKey) and src.resourceKey ~= "" then
            out.resourceKey = src.resourceKey
        end
        if isSafeString(src.statKey) and src.statKey ~= "" then
            out.statKey = src.statKey
        end
        if src.healthMode == "EXECUTE" or src.healthMode == "REVERSE_EXECUTE" then
            out.healthMode = src.healthMode
        end
        if src.threshold ~= nil then
            out.threshold = clamp(src.threshold, 0.05, 0.95, 0.20)
        end
    end
    if out.kind == "aura" then
        out.unit = out.unit or "player"
        out.spellID = out.spellID or 0
    elseif out.kind == "spellCooldown" then
        out.spellID = out.spellID or 0
    elseif out.kind == "itemCooldown" then
        if not out.slotID and not out.itemID then
            out.slotID = 13
        end
    elseif out.kind == "weaponEnchant" then
        out.slot = (out.slot == 17 or out.slot == 18) and out.slot or 16
    elseif out.kind == "totem" then
        out.totemSlot = (out.totemSlot and out.totemSlot >= 1 and out.totemSlot <= 4) and out.totemSlot or 1
    elseif out.kind == "playerResource" then
        local cat = getResourceCatalog()
        if not out.resourceKey or (cat and cat.ByKey and not cat.ByKey[out.resourceKey]) then
            out.resourceKey = getDefaultResourceKey()
        end
    elseif out.kind == "playerStat" then
        local ps = getStatService()
        if not out.statKey or (ps and ps.DEFINITIONS and not ps.DEFINITIONS[out.statKey]) then
            out.statKey = getDefaultStatKey()
        end
    elseif out.kind == "stance" then
        out.spellID = out.spellID or 0
    elseif out.kind == "targetHealth" then
        out.healthMode = (out.healthMode == "REVERSE_EXECUTE") and "REVERSE_EXECUTE" or "EXECUTE"
        out.threshold = clamp(out.threshold, 0.05, 0.95, (out.healthMode == "REVERSE_EXECUTE") and 0.80 or 0.20)
    end
    return out
end

local function normalizeVisualMode(mode)
    return VALID_MODES[mode] and mode or "CORNER_BADGE"
end

local function normalizeAnchorPos(mode, pos)
    if mode == "SIDE_WING" then
        for i = 1, #SIDE_ANCHORS do
            if SIDE_ANCHORS[i] == pos then return pos end
        end
        return "RIGHT"
    end
    for i = 1, #CORNER_ANCHORS do
        if CORNER_ANCHORS[i] == pos then return pos end
    end
    return "BOTTOMRIGHT"
end

local function copySourceFieldsInto(dst, src)
    dst.kind = src.kind
    dst.unit = src.unit
    dst.spellID = src.spellID
    dst.itemID = src.itemID
    dst.slotID = src.slotID
    dst.slot = src.slot
    dst.totemSlot = src.totemSlot
    dst.resourceKey = src.resourceKey
    dst.statKey = src.statKey
    dst.healthMode = src.healthMode
    dst.threshold = src.threshold
end

local function normalizeLinkedItem(rawItem, parentEntry, fallbackIndex)
    local src = normalizeSource(rawItem, "spellCooldown")
    local mode = normalizeVisualMode(
        (type(rawItem) == "table" and rawItem.visualMode)
        or (parentEntry and parentEntry.visualMode)
        or "CORNER_BADGE"
    )
    local pos = normalizeAnchorPos(
        mode,
        (type(rawItem) == "table" and rawItem.anchorPos)
        or (parentEntry and parentEntry.anchorPos)
    )
    local scale = clamp(
        (type(rawItem) == "table" and rawItem.linkedScale)
        or (parentEntry and parentEntry.linkedScale),
        0.30, 1.00, 0.48
    )
    local ringThick = math.floor(clamp(
        (type(rawItem) == "table" and rawItem.ringThickness)
        or (parentEntry and parentEntry.ringThickness),
        4, 14, 6
    ))
    local id = (type(rawItem) == "table" and isSafeString(rawItem.id) and rawItem.id ~= "")
        and rawItem.id
        or ("lnk_" .. tostring(fallbackIndex or 1))
    local item = {
        id = id,
        enabled = not (type(rawItem) == "table" and rawItem.enabled == false),
        visualMode = mode,
        anchorPos = pos,
        linkedScale = scale,
        ringThickness = ringThick,
    }
    copySourceFieldsInto(item, src)
    return item
end

local function syncLegacyLinkedAlias(entry)
    if type(entry.linkedItems) ~= "table" then
        entry.linkedItems = {}
    end
    local first = entry.linkedItems[1]
    if first then
        entry.linked = first
        entry.visualMode = first.visualMode
        entry.anchorPos = first.anchorPos
        entry.linkedScale = first.linkedScale
        entry.ringThickness = first.ringThickness
    else
        entry.linked = nil
    end
end

local function ensureEntryLinkedItems(entry)
    if type(entry) ~= "table" then
        return nil
    end
    if type(entry.linkedItems) ~= "table" then
        entry.linkedItems = {}
        if type(entry.linked) == "table" then
            entry.linkedItems[1] = normalizeLinkedItem(entry.linked, entry, 1)
        end
    else
        local normalized = {}
        local seenIds = {}
        local count = math.min(#entry.linkedItems, MAX_LINKED_PER_GROUP)
        for i = 1, count do
            local raw = entry.linkedItems[i]
            if type(raw) == "table" then
                local item = normalizeLinkedItem(raw, entry, i)
                if seenIds[item.id] then
                    local seq = i
                    while seenIds["lnk_" .. tostring(seq)] do
                        seq = seq + 1
                    end
                    item.id = "lnk_" .. tostring(seq)
                end
                seenIds[item.id] = true
                normalized[#normalized + 1] = item
            end
        end
        entry.linkedItems = normalized
    end
    syncLegacyLinkedAlias(entry)
    return entry.linkedItems
end

Service.ensureEntryLinkedItems = ensureEntryLinkedItems

function Service.getActiveEntries()
    local cfg = Service.getConfig()
    local cls = getClassToken()
    if type(cfg.groups[cls]) ~= "table" then
        cfg.groups[cls] = {}
    end
    local entries = cfg.groups[cls]
    for i = 1, #entries do
        if type(entries[i]) == "table" then
            ensureEntryLinkedItems(entries[i])
        end
    end
    return entries
end

local function markChanged()
    local sv = EAM.Modules and EAM.Modules.SavedVariables
    if sv and type(sv.markRevisionChanged) == "function" then
        sv.markRevisionChanged()
    end
end

local function nextLinkedId(linkedItems)
    local maxNum = #linkedItems + 1
    for i = 1, #linkedItems do
        local n = tonumber(string.match(tostring(linkedItems[i].id or ""), "(%d+)$"))
        if n and n >= maxNum then
            maxNum = n + 1
        end
    end
    return "lnk_" .. tostring(maxNum)
end

local function pickSmartLinkedDefaults(kind, existingCount)
    if kind == "playerResource" then
        return "LED_BAR", "BOTTOMRIGHT", 0.48
    elseif kind == "playerStat" then
        return "SIDE_WING", "RIGHT", 0.52
    end
    local idx = (existingCount or 0) + 1
    if idx == 1 then
        return "CORNER_BADGE", "BOTTOMRIGHT", 0.48
    elseif idx == 2 then
        return "LED_BAR", "BOTTOMRIGHT", 0.48
    elseif idx == 3 then
        return "SIDE_WING", "RIGHT", 0.50
    end
    return "CORNER_BADGE", "TOPLEFT", 0.46
end

function Service.addEntry(spec)
    if type(spec) ~= "table" then
        return false, "invalidSpec"
    end
    local entries = Service.getActiveEntries()
    if #entries >= MAX_SLOTS then
        return false, "maxSlotsReached"
    end
    local seq = #entries + 1
    local id = spec.id
    if not isSafeString(id) or id == "" then
        local maxNum = seq
        for i = 1, #entries do
            local n = tonumber(string.match(tostring(entries[i].id or ""), "(%d+)$"))
            if n and n >= maxNum then
                maxNum = n + 1
            end
        end
        id = "syn_" .. tostring(maxNum)
    end
    local mode = normalizeVisualMode(spec.visualMode)
    local entry = {
        id = id,
        enabled = spec.enabled ~= false,
        label = isSafeString(spec.label) and spec.label or "",
        visualMode = mode,
        anchorPos = normalizeAnchorPos(mode, spec.anchorPos),
        linkedScale = clamp(spec.linkedScale, 0.30, 1.00, 0.48),
        ringThickness = math.floor(clamp(spec.ringThickness, 4, 14, 6)),
        primary = normalizeSource(spec.primary, "aura"),
        linkedItems = {},
    }
    if type(spec.linkedItems) == "table" then
        local count = math.min(#spec.linkedItems, MAX_LINKED_PER_GROUP)
        for i = 1, count do
            if type(spec.linkedItems[i]) == "table" then
                entry.linkedItems[#entry.linkedItems + 1] = normalizeLinkedItem(spec.linkedItems[i], entry, i)
            end
        end
    elseif spec.linked ~= false and type(spec.linked) == "table" then
        entry.linkedItems[1] = normalizeLinkedItem(spec.linked, entry, 1)
    elseif spec.linked == nil and spec.linkedItems == nil then
        entry.linkedItems[1] = normalizeLinkedItem({ kind = "spellCooldown", spellID = 0 }, entry, 1)
    end
    ensureEntryLinkedItems(entry)
    entries[#entries + 1] = entry
    markChanged()
    Service.updateHUD("addEntry")
    return true, entry
end

function Service.findEntryById(entryId)
    local entries = Service.getActiveEntries()
    for i = 1, #entries do
        if entries[i].id == entryId then
            return entries[i], i
        end
    end
    return nil, nil
end

local function findLinkedItemIndex(linkedItems, idxOrId)
    if type(linkedItems) ~= "table" then
        return nil
    end
    if type(idxOrId) == "number" then
        local i = math.floor(idxOrId)
        if i >= 1 and i <= #linkedItems then
            return i
        end
        return nil
    end
    for i = 1, #linkedItems do
        if linkedItems[i].id == idxOrId then
            return i
        end
    end
    return nil
end

function Service.updateEntry(entryId, patch)
    local entry = Service.findEntryById(entryId)
    if not entry or type(patch) ~= "table" then
        return false, "notFound"
    end
    ensureEntryLinkedItems(entry)
    if patch.enabled ~= nil then entry.enabled = patch.enabled == true end
    if isSafeString(patch.label) then entry.label = patch.label end
    if patch.visualMode then entry.visualMode = normalizeVisualMode(patch.visualMode) end
    if patch.anchorPos or patch.visualMode then
        entry.anchorPos = normalizeAnchorPos(entry.visualMode, patch.anchorPos or entry.anchorPos)
    end
    if patch.linkedScale ~= nil then entry.linkedScale = clamp(patch.linkedScale, 0.30, 1.00, entry.linkedScale or 0.48) end
    if patch.ringThickness ~= nil then entry.ringThickness = math.floor(clamp(patch.ringThickness, 4, 14, entry.ringThickness or 6)) end
    if type(patch.primary) == "table" then
        entry.primary = normalizeSource(patch.primary, entry.primary and entry.primary.kind or "aura")
    end

    if type(patch.linkedItems) == "table" then
        local updated = {}
        local count = math.min(#patch.linkedItems, MAX_LINKED_PER_GROUP)
        for i = 1, count do
            if type(patch.linkedItems[i]) == "table" then
                updated[#updated + 1] = normalizeLinkedItem(patch.linkedItems[i], entry, i)
            end
        end
        entry.linkedItems = updated
    else
        if type(patch.linked) == "table" then
            if entry.linkedItems[1] then
                local src = normalizeSource(patch.linked, entry.linkedItems[1].kind or "spellCooldown")
                copySourceFieldsInto(entry.linkedItems[1], src)
            else
                entry.linkedItems[1] = normalizeLinkedItem(patch.linked, entry, 1)
            end
        end
        local first = entry.linkedItems[1]
        if first then
            if patch.visualMode then first.visualMode = entry.visualMode end
            if patch.anchorPos or patch.visualMode then
                first.anchorPos = normalizeAnchorPos(first.visualMode, patch.anchorPos or first.anchorPos)
            end
            if patch.linkedScale ~= nil then first.linkedScale = entry.linkedScale end
            if patch.ringThickness ~= nil then first.ringThickness = entry.ringThickness end
        end
    end
    syncLegacyLinkedAlias(entry)
    markChanged()
    Service.updateHUD("updateEntry")
    return true, entry
end

function Service.removeEntry(entryId)
    local entries = Service.getActiveEntries()
    for i = 1, #entries do
        if entries[i].id == entryId then
            table.remove(entries, i)
            markChanged()
            Service.updateHUD("removeEntry")
            return true, "removed"
        end
    end
    return false, "notFound"
end

function Service.moveEntry(entryId, delta)
    local entries = Service.getActiveEntries()
    local _, idx = Service.findEntryById(entryId)
    if not idx or type(delta) ~= "number" then
        return false, "notFound"
    end
    local target = math.floor(clamp(idx + delta, 1, #entries, idx))
    if target == idx then
        return true, "unchanged"
    end
    local item = table.remove(entries, idx)
    table.insert(entries, target, item)
    markChanged()
    Service.updateHUD("moveEntry")
    return true, "moved"
end

-- Multi-linked item CRUD (0..MAX_LINKED_PER_GROUP per group)
function Service.addLinkedItem(entryId, itemSpec)
    local entry = Service.findEntryById(entryId)
    if not entry then
        return false, "notFound"
    end
    local items = ensureEntryLinkedItems(entry)
    if #items >= MAX_LINKED_PER_GROUP then
        return false, "maxLinkedReached"
    end
    local spec = type(itemSpec) == "table" and itemSpec or { kind = "spellCooldown", spellID = 0 }
    local defMode, defPos, defScale = pickSmartLinkedDefaults(spec.kind or "spellCooldown", #items)
    local merged = {
        id = isSafeString(spec.id) and spec.id ~= "" and spec.id or nextLinkedId(items),
        enabled = spec.enabled ~= false,
        kind = spec.kind or "spellCooldown",
        unit = spec.unit,
        spellID = spec.spellID,
        itemID = spec.itemID,
        slotID = spec.slotID,
        slot = spec.slot,
        totemSlot = spec.totemSlot,
        resourceKey = spec.resourceKey,
        statKey = spec.statKey,
        visualMode = spec.visualMode or defMode,
        anchorPos = spec.anchorPos or defPos,
        linkedScale = spec.linkedScale or defScale,
        ringThickness = spec.ringThickness or 6,
    }
    local normalized = normalizeLinkedItem(merged, entry, #items + 1)
    items[#items + 1] = normalized
    syncLegacyLinkedAlias(entry)
    markChanged()
    Service.updateHUD("addLinkedItem")
    return true, normalized, #items
end

function Service.updateLinkedItem(entryId, idxOrId, patch)
    local entry = Service.findEntryById(entryId)
    if not entry or type(patch) ~= "table" then
        return false, "notFound"
    end
    local items = ensureEntryLinkedItems(entry)
    local idx = findLinkedItemIndex(items, idxOrId)
    if not idx then
        return false, "linkedNotFound"
    end
    local item = items[idx]
    if patch.enabled ~= nil then
        item.enabled = patch.enabled == true
    end
    local hasSourcePatch = patch.kind ~= nil or patch.unit ~= nil or patch.spellID ~= nil
        or patch.itemID ~= nil or patch.slotID ~= nil or patch.slot ~= nil
        or patch.totemSlot ~= nil or patch.resourceKey ~= nil or patch.statKey ~= nil
    if hasSourcePatch then
        local merged = {}
        copySourceFieldsInto(merged, item)
        if patch.kind ~= nil then merged.kind = patch.kind end
        if patch.unit ~= nil then merged.unit = patch.unit end
        if patch.spellID ~= nil then merged.spellID = patch.spellID end
        if patch.itemID ~= nil then merged.itemID = patch.itemID end
        if patch.slotID ~= nil then merged.slotID = patch.slotID end
        if patch.slot ~= nil then merged.slot = patch.slot end
        if patch.totemSlot ~= nil then merged.totemSlot = patch.totemSlot end
        if patch.resourceKey ~= nil then merged.resourceKey = patch.resourceKey end
        if patch.statKey ~= nil then merged.statKey = patch.statKey end
        local src = normalizeSource(merged, item.kind)
        copySourceFieldsInto(item, src)
    end
    if patch.visualMode then
        item.visualMode = normalizeVisualMode(patch.visualMode)
    end
    if patch.anchorPos or patch.visualMode then
        item.anchorPos = normalizeAnchorPos(item.visualMode, patch.anchorPos or item.anchorPos)
    end
    if patch.linkedScale ~= nil then
        item.linkedScale = clamp(patch.linkedScale, 0.30, 1.00, item.linkedScale or 0.48)
    end
    if patch.ringThickness ~= nil then
        item.ringThickness = math.floor(clamp(patch.ringThickness, 4, 14, item.ringThickness or 6))
    end
    syncLegacyLinkedAlias(entry)
    markChanged()
    Service.updateHUD("updateLinkedItem")
    return true, item
end

function Service.removeLinkedItem(entryId, idxOrId)
    local entry = Service.findEntryById(entryId)
    if not entry then
        return false, "notFound"
    end
    local items = ensureEntryLinkedItems(entry)
    local idx = findLinkedItemIndex(items, idxOrId)
    if not idx then
        return false, "linkedNotFound"
    end
    table.remove(items, idx)
    syncLegacyLinkedAlias(entry)
    markChanged()
    Service.updateHUD("removeLinkedItem")
    return true, "removed"
end

function Service.moveLinkedItem(entryId, idxOrId, delta)
    local entry = Service.findEntryById(entryId)
    if not entry or type(delta) ~= "number" then
        return false, "notFound"
    end
    local items = ensureEntryLinkedItems(entry)
    local idx = findLinkedItemIndex(items, idxOrId)
    if not idx then
        return false, "linkedNotFound"
    end
    local target = math.floor(clamp(idx + delta, 1, #items, idx))
    if target == idx then
        return true, "unchanged"
    end
    local moved = table.remove(items, idx)
    table.insert(items, target, moved)
    syncLegacyLinkedAlias(entry)
    markChanged()
    Service.updateHUD("moveLinkedItem")
    return true, "moved"
end

local function buildLinkedSpecFromAlert(alertData, mode)
    if type(alertData) ~= "table" then
        return nil, "invalidAlert"
    end
    if mode == "weaponEnchant" then
        local slot = math.floor(tonumber(alertData.slot) or 16)
        return { kind = "weaponEnchant", slot = (slot == 17 or slot == 18) and slot or 16, visualMode = "SIDE_WING", anchorPos = "RIGHT", linkedScale = 0.52 }
    elseif mode == "totem" then
        local tSlot = math.floor(tonumber(alertData.totemSlot) or 1)
        return { kind = "totem", totemSlot = (tSlot >= 1 and tSlot <= 4) and tSlot or 1, visualMode = "LED_BAR" }
    elseif alertData.kind == "itemCooldown" or alertData.itemID or alertData.slotID then
        if alertData.slotID then
            return { kind = "itemCooldown", slotID = alertData.slotID, visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT", linkedScale = 0.48 }
        end
        return { kind = "itemCooldown", itemID = alertData.itemID, visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT", linkedScale = 0.48 }
    end
    local spellID = math.floor(tonumber(alertData.spellID) or 0)
    if spellID <= 0 then
        return nil, "missingSpellID"
    end
    if alertData.kind == "aura" then
        return { kind = "aura", unit = (alertData.unit == "target") and "target" or "player", spellID = spellID, visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT", linkedScale = 0.48 }
    end
    return { kind = "spellCooldown", spellID = spellID, visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT", linkedScale = 0.48 }
end

function Service.appendAlertToEntry(entryId, alertData, mode)
    local spec, err = buildLinkedSpecFromAlert(alertData, mode)
    if not spec then
        return false, err
    end
    return Service.addLinkedItem(entryId, spec)
end

function Service.addFromResource(resourceKey, targetEntryId)
    local cat = getResourceCatalog()
    local key = isSafeString(resourceKey) and resourceKey ~= "" and resourceKey or getDefaultResourceKey()
    if cat and cat.ByKey and not cat.ByKey[key] then
        key = getDefaultResourceKey()
    end
    if targetEntryId then
        local ok, res, extra = Service.addLinkedItem(targetEntryId, {
            kind = "playerResource",
            resourceKey = key,
            visualMode = "LED_BAR",
        })
        if ok then
            return true, Service.findEntryById(targetEntryId), extra
        end
        return false, res
    end
    local def = cat and cat.ByKey and cat.ByKey[key]
    local label = def and localizedText(def.nameKey, def.fallbackName or key) or key
    return Service.addEntry({
        label = label,
        visualMode = "LED_BAR",
        primary = { kind = "playerResource", resourceKey = key },
        linkedItems = {},
    })
end

function Service.addFromStat(statKey, targetEntryId)
    local ps = getStatService()
    local key = isSafeString(statKey) and statKey ~= "" and statKey or getDefaultStatKey()
    if ps and ps.DEFINITIONS and not ps.DEFINITIONS[key] then
        key = getDefaultStatKey()
    end
    if targetEntryId then
        local ok, res, extra = Service.addLinkedItem(targetEntryId, {
            kind = "playerStat",
            statKey = key,
            visualMode = "SIDE_WING",
            anchorPos = "RIGHT",
            linkedScale = 0.52,
        })
        if ok then
            return true, Service.findEntryById(targetEntryId), extra
        end
        return false, res
    end
    local def = ps and ps.DEFINITIONS and ps.DEFINITIONS[key]
    local label = def and localizedText(def.labelKey, def.defaultLabel or key) or key
    return Service.addEntry({
        label = label,
        visualMode = "SIDE_WING",
        anchorPos = "RIGHT",
        linkedScale = 0.52,
        primary = { kind = "playerStat", statKey = key },
        linkedItems = {},
    })
end

function Service.addFromAlert(alertData, mode)
    if type(alertData) ~= "table" then
        return false, "invalidAlert"
    end
    local kind = alertData.kind or ""
    if mode == "weaponEnchant" then
        local slot = math.floor(tonumber(alertData.slot) or 16)
        local other = (slot == 16) and 17 or 16
        return Service.addEntry({
            label = alertData.label or ("附魔 " .. tostring(slot)),
            visualMode = "SIDE_WING",
            anchorPos = "RIGHT",
            linkedScale = 0.55,
            primary = { kind = "weaponEnchant", slot = slot },
            linked = { kind = "weaponEnchant", slot = other },
        })
    elseif mode == "totem" then
        local tSlot = math.floor(tonumber(alertData.totemSlot) or 1)
        return Service.addEntry({
            label = alertData.label or ("圖騰 " .. tostring(tSlot)),
            visualMode = "LED_BAR",
            primary = { kind = "totem", totemSlot = tSlot },
            linked = { kind = "totem", totemSlot = tSlot },
        })
    elseif kind == "itemCooldown" or alertData.itemID or alertData.slotID then
        local primarySpec = alertData.slotID and { kind = "itemCooldown", slotID = alertData.slotID }
            or { kind = "itemCooldown", itemID = alertData.itemID }
        return Service.addEntry({
            label = alertData.name or (alertData.slotID and ("裝備槽 " .. tostring(alertData.slotID)) or ("物品 " .. tostring(alertData.itemID or 0))),
            visualMode = "CORNER_BADGE",
            anchorPos = "BOTTOMRIGHT",
            linkedScale = 0.50,
            primary = primarySpec,
            linked = primarySpec,
        })
    end

    local spellID = math.floor(tonumber(alertData.spellID) or 0)
    if spellID <= 0 then
        return false, "missingSpellID"
    end
    local unit = (alertData.unit == "target") and "target" or "player"
    local isAura = (kind == "aura")
    local spellName = nil
    local cSpell = _G.C_Spell or api.C_Spell
    if cSpell and type(cSpell.GetSpellInfo) == "function" then
        local ok, info = pcall(cSpell.GetSpellInfo, spellID)
        if ok and type(info) == "table" and isSafeString(info.name) then
            spellName = info.name
        end
    end
    if mode == "dualState" or isAura or kind == "spellCooldown" then
        if isAura then
            return Service.addEntry({
                label = spellName or ("法術 " .. tostring(spellID)),
                visualMode = "CORNER_BADGE",
                anchorPos = "BOTTOMRIGHT",
                linkedScale = 0.50,
                primary = { kind = "aura", unit = unit, spellID = spellID },
                linked = { kind = "spellCooldown", spellID = spellID },
            })
        else
            return Service.addEntry({
                label = spellName or ("技能 " .. tostring(spellID)),
                visualMode = "OUTER_RING",
                ringThickness = 6,
                primary = { kind = "spellCooldown", spellID = spellID },
                linked = { kind = "aura", unit = "player", spellID = spellID },
            })
        end
    end
    return false, "unsupportedKind"
end

-- Safe resolvers (ZERO Lua branches on Secret Values!)
local function resolveResourceState(src, result)
    local cat = getResourceCatalog()
    local key = (isSafeString(src.resourceKey) and src.resourceKey ~= "") and src.resourceKey or getDefaultResourceKey()
    local def = cat and cat.ByKey and (cat.ByKey[key] or cat.ByKey.MANA) or nil
    result.isNumericGauge = true
    result.label = def and localizedText(def.nameKey, def.fallbackName or key) or key
    result.icon = (def and def.icon) or DEFAULT_ICON
    result.barColor = (def and def.color) or DEFAULT_BAR_COLOR
    if not def then
        return result
    end
    if def.key == "RUNES" then
        local getRune = api.GetRuneCooldown or _G.GetRuneCooldown
        if type(getRune) == "function" then
            local ready = 0
            for slot = 1, 6 do
                local ok, _, _, isReady = pcall(getRune, slot)
                if ok and isReady == true then
                    ready = ready + 1
                end
            end
            result.active = ready > 0
            result.percentSafe = ready / 6
            result.displayText = string.format("%d/6", ready)
        end
        return result
    end
    local getPower = api.UnitPower or _G.UnitPower
    local getMax = api.UnitPowerMax or _G.UnitPowerMax
    if type(getPower) == "function" and type(getMax) == "function" then
        local okC, cur = pcall(getPower, "player", def.powerType)
        local okM, mx = pcall(getMax, "player", def.powerType)
        if okC and okM then
            if isSafeNumber(cur) and isSafePositiveNumber(mx) then
                local pct = clamp(cur / mx, 0, 1, 0)
                result.percentSafe = pct
                result.active = cur > 0
                if def.rendererKind == "POINTS" or mx <= 150 then
                    result.displayText = tostring(math.floor(cur + 0.5))
                else
                    result.displayText = string.format("%d%%", math.floor(pct * 100 + 0.5))
                end
            elseif cur ~= nil or mx ~= nil then
                -- Secret Value path: never branch/compare/tostring cur or mx
                result.isSecretPower = true
                result.secretPowerType = def.powerType
                result.active = true
                result.displayText = ""
            end
        end
    end
    return result
end

local function resolveStatState(src, result)
    local ps = getStatService()
    local key = (isSafeString(src.statKey) and src.statKey ~= "") and src.statKey or getDefaultStatKey()
    local def = ps and ps.DEFINITIONS and ps.DEFINITIONS[key] or nil
    result.isNumericGauge = true
    result.barColor = DEFAULT_STAT_BAR_COLOR
    result.label = (def and localizedText(def.labelKey, def.defaultLabel or key)) or tostring(key)
    if ps and type(ps.getStatIcon) == "function" then
        local ok, tex = pcall(ps.getStatIcon, key)
        result.icon = (ok and tex) or (def and def.defaultIcon) or DEFAULT_ICON
    else
        result.icon = (def and def.defaultIcon) or DEFAULT_ICON
    end
    local raw = nil
    if ps and type(ps.getRawStatValue) == "function" then
        local ok, val = pcall(ps.getRawStatValue, key)
        if ok then raw = val end
    end
    if isSafeNumber(raw) then
        local fmt = def and def.format or "number"
        if fmt == "percent" then
            result.displayText = string.format("%.1f%%", raw)
            result.percentSafe = clamp(raw / 100, 0, 1, 0)
        elseif fmt == "speed" then
            result.displayText = string.format("%d%%", math.floor(raw + 0.5))
            result.percentSafe = clamp(raw / 200, 0, 1, 0)
        else
            if raw >= 10000 then
                result.displayText = string.format("%.1fk", raw / 1000)
            else
                result.displayText = tostring(math.floor(raw + 0.5))
            end
            result.percentSafe = raw > 0 and 1 or 0
        end
        result.active = raw > 0
    elseif raw ~= nil then
        -- Secret stat one-way sink
        result.rawSecretText = raw
        result.rawSecretFormat = (def and def.format == "percent") and "%.1f%%" or "%s"
        result.active = true
        result.percentSafe = 1
    end
    return result
end

function Service.resolveSourceState(src)
    local result = {
        icon = DEFAULT_ICON,
        label = "",
        active = false,
        durationObj = nil,
        startTime = 0,
        duration = 0,
        count = 0,
        remainingSafe = nil,
        displayText = "",
        rawSecretText = nil,
        rawSecretFormat = nil,
        percentSafe = nil,
        isSecretPower = false,
        secretPowerType = nil,
        barColor = nil,
        isNumericGauge = false,
    }
    if type(src) ~= "table" or not VALID_SOURCES[src.kind] then
        return result
    end

    local kind = src.kind
    if kind == "playerResource" then
        return resolveResourceState(src, result)
    end
    if kind == "playerStat" then
        return resolveStatState(src, result)
    end
    if kind == "stance" then
        local ss = EAM.Services and EAM.Services.StanceService
        local sid = tonumber(src.spellID) or 0
        if ss and type(ss.getStanceInfoBySpellID) == "function" then
            local info = ss.getStanceInfoBySpellID(sid)
            if info then
                result.icon = info.icon or DEFAULT_ICON
                result.label = info.name or "Stance"
                result.active = info.active == true
                result.displayText = info.active and "ON" or ""
                result.percentSafe = info.active and 1 or 0
            end
        end
        return result
    end
    if kind == "targetHealth" then
        local eas = EAM.Services and EAM.Services.ExecuteAlertService
        if eas and type(eas.evaluateForSynergy) == "function" then
            local info = eas.evaluateForSynergy(src.healthMode, src.threshold)
            if info then
                result.icon = info.icon or DEFAULT_ICON
                result.label = info.label or "HP"
                result.active = info.active == true
                result.secretAlpha = info.secretAlpha
                result.percentSafe = info.percentSafe or 0
                result.barColor = info.barColor
                result.isNumericGauge = true
                result.displayText = (src.healthMode == "REVERSE_EXECUTE")
                    and string.format(">=%d%%", math.floor((src.threshold or 0.80) * 100 + 0.5))
                    or string.format("<=%d%%", math.floor((src.threshold or 0.20) * 100 + 0.5))
            end
        end
        return result
    end

    local now = getNow()

    if kind == "spellCooldown" then
        local sid = tonumber(src.spellID) or 0
        result.label = "CD " .. tostring(sid)
        if sid <= 0 then return result end
        local cSpell = _G.C_Spell or api.C_Spell
        if cSpell then
            if type(cSpell.GetSpellTexture) == "function" then
                local ok, tex = pcall(cSpell.GetSpellTexture, sid)
                if ok and tex then result.icon = tex end
            end
            if type(cSpell.GetSpellInfo) == "function" then
                local ok, info = pcall(cSpell.GetSpellInfo, sid)
                if ok and type(info) == "table" then
                    if isSafeString(info.name) and info.name ~= "" then result.label = info.name end
                    if info.iconID and result.icon == DEFAULT_ICON then result.icon = info.iconID end
                end
            end
            if type(cSpell.GetSpellCooldownDuration) == "function" then
                local ok, durObj = pcall(cSpell.GetSpellCooldownDuration, sid)
                if ok and durObj ~= nil then
                    result.durationObj = durObj
                    result.active = true
                end
            end
            if not result.durationObj and type(cSpell.GetSpellCooldown) == "function" then
                local ok, cd = pcall(cSpell.GetSpellCooldown, sid)
                if ok and type(cd) == "table" then
                    if isSafeNumber(cd.startTime) and isSafeNumber(cd.duration) and cd.duration > 1.5 then
                        result.startTime = cd.startTime
                        result.duration = cd.duration
                        result.active = (cd.startTime + cd.duration) > now
                        result.remainingSafe = math.max(0, (cd.startTime + cd.duration) - now)
                    end
                end
            end
        end
        return result
    end

    if kind == "itemCooldown" then
        local slotID = tonumber(src.slotID)
        local itemID = tonumber(src.itemID)
        if slotID and slotID >= 1 and slotID <= 19 then
            result.label = "Slot " .. tostring(slotID)
            local getTex = api.GetInventoryItemTexture or _G.GetInventoryItemTexture
            if type(getTex) == "function" then
                local ok, tex = pcall(getTex, "player", slotID)
                if ok and tex then result.icon = tex end
            end
            local getCD = api.GetInventoryItemCooldown or _G.GetInventoryItemCooldown
            if type(getCD) == "function" then
                local ok, st, dur = pcall(getCD, "player", slotID)
                if ok and isSafeNumber(st) and isSafeNumber(dur) and dur > 1.5 then
                    result.startTime = st
                    result.duration = dur
                    result.active = (st + dur) > now
                    result.remainingSafe = math.max(0, (st + dur) - now)
                end
            end
        elseif itemID and itemID > 0 then
            result.label = "Item " .. tostring(itemID)
            local cItem = _G.C_Item or api.C_Item
            if cItem then
                if type(cItem.GetItemIconByID) == "function" then
                    local ok, tex = pcall(cItem.GetItemIconByID, itemID)
                    if ok and tex then result.icon = tex end
                end
                if type(cItem.GetItemNameByID) == "function" then
                    local ok, name = pcall(cItem.GetItemNameByID, itemID)
                    if ok and isSafeString(name) and name ~= "" then result.label = name end
                end
                if type(cItem.GetItemCooldown) == "function" then
                    local ok, st, dur = pcall(cItem.GetItemCooldown, itemID)
                    if ok and isSafeNumber(st) and isSafeNumber(dur) and dur > 1.5 then
                        result.startTime = st
                        result.duration = dur
                        result.active = (st + dur) > now
                        result.remainingSafe = math.max(0, (st + dur) - now)
                    end
                end
            end
        end
        return result
    end

    if kind == "aura" then
        local sid = tonumber(src.spellID) or 0
        local unit = (src.unit == "target") and "target" or "player"
        result.label = "Aura " .. tostring(sid)
        if sid <= 0 then return result end
        local cSpell = _G.C_Spell or api.C_Spell
        if cSpell then
            if type(cSpell.GetSpellTexture) == "function" then
                local ok, tex = pcall(cSpell.GetSpellTexture, sid)
                if ok and tex then result.icon = tex end
            end
            if type(cSpell.GetSpellInfo) == "function" then
                local ok, info = pcall(cSpell.GetSpellInfo, sid)
                if ok and type(info) == "table" then
                    if isSafeString(info.name) and info.name ~= "" then result.label = info.name end
                    if info.iconID and result.icon == DEFAULT_ICON then result.icon = info.iconID end
                end
            end
        end
        local cAura = _G.C_UnitAuras or api.C_UnitAuras
        if unit == "player" and cAura and type(cAura.GetPlayerAuraBySpellID) == "function" then
            local ok, auraData = pcall(cAura.GetPlayerAuraBySpellID, sid)
            if ok and type(auraData) == "table" then
                result.active = true
                if isSafeNumber(auraData.applications) then
                    result.count = auraData.applications
                end
                if type(cAura.GetAuraDuration) == "function" and auraData.auraInstanceID ~= nil then
                    local okD, durObj = pcall(cAura.GetAuraDuration, "player", auraData.auraInstanceID)
                    if okD and durObj ~= nil then
                        result.durationObj = durObj
                    end
                end
                if not result.durationObj and isSafeNumber(auraData.expirationTime) and isSafeNumber(auraData.duration) and auraData.duration > 0 then
                    result.duration = auraData.duration
                    result.startTime = auraData.expirationTime - auraData.duration
                    result.remainingSafe = math.max(0, auraData.expirationTime - now)
                end
            end
        end
        return result
    end

    if kind == "weaponEnchant" then
        local slot = (src.slot == 17 or src.slot == 18) and src.slot or 16
        result.label = (slot == 16) and "MH" or ((slot == 17) and "OH" or "RNG")
        local getTex = api.GetInventoryItemTexture or _G.GetInventoryItemTexture
        if type(getTex) == "function" then
            local ok, tex = pcall(getTex, "player", slot)
            if ok and tex then result.icon = tex end
        end
        local getWE = api.GetWeaponEnchantInfo or _G.GetWeaponEnchantInfo
        if type(getWE) == "function" then
            local ok, hasMH, mhExp, mhChg, _, hasOH, ohExp, ohChg, _, hasR, rExp, rChg = pcall(getWE)
            if ok then
                local hasE, expMs, chg
                if slot == 16 then
                    hasE, expMs, chg = hasMH, mhExp, mhChg
                elseif slot == 17 then
                    hasE, expMs, chg = hasOH, ohExp, ohChg
                else
                    hasE, expMs, chg = hasR, rExp, rChg
                end
                if hasE == true and isSafePositiveNumber(expMs) then
                    local remSec = expMs / 1000
                    result.active = true
                    result.duration = math.max(remSec, 1800)
                    result.startTime = now - (result.duration - remSec)
                    result.remainingSafe = remSec
                    result.count = isSafeNumber(chg) and chg or 0
                end
            end
        end
        return result
    end

    if kind == "totem" then
        local tSlot = (src.totemSlot and src.totemSlot >= 1 and src.totemSlot <= 4) and src.totemSlot or 1
        result.label = "Totem " .. tostring(tSlot)
        local getTotem = api.GetTotemInfo or _G.GetTotemInfo
        if type(getTotem) == "function" then
            local ok, haveTotem, tName, st, dur, icon = pcall(getTotem, tSlot)
            if ok and haveTotem == true then
                result.active = true
                if isSafeString(tName) and tName ~= "" then result.label = tName end
                if icon then result.icon = icon end
                if isSafeNumber(st) and isSafeNumber(dur) and dur > 0 then
                    result.startTime = st
                    result.duration = dur
                    result.remainingSafe = math.max(0, (st + dur) - now)
                end
            end
        end
        return result
    end

    return result
end

local function applyCooldownVisual(cdFrame, state, showSwipe, showText)
    if not cdFrame then return end
    safeCall(cdFrame, "SetDrawSwipe", showSwipe ~= false)
    safeCall(cdFrame, "SetHideCountdownNumbers", showText == false)
    if state.durationObj and type(cdFrame.SetCooldownFromDurationObject) == "function" then
        pcall(cdFrame.SetCooldownFromDurationObject, cdFrame, state.durationObj)
    elseif isSafeNumber(state.startTime) and isSafeNumber(state.duration) and state.duration > 0 and type(cdFrame.SetCooldown) == "function" then
        pcall(cdFrame.SetCooldown, cdFrame, state.startTime, state.duration)
    elseif type(cdFrame.Clear) == "function" then
        pcall(cdFrame.Clear, cdFrame)
    end
end

local function applyGaugeBar(bar, state)
    if not bar then return end
    local col = state.barColor or DEFAULT_BAR_COLOR
    safeCall(bar, "SetStatusBarColor", col[1] or 0.2, col[2] or 0.85, col[3] or 1.0, col[4] or 0.95)
    safeCall(bar, "SetMinMaxValues", 0, 1)
    if state.isSecretPower and state.secretPowerType ~= nil then
        local unitPowerPct = api.UnitPowerPercent or _G.UnitPowerPercent
        local curves = api.CurveConstants or _G.CurveConstants
        local zeroToOne = curves and curves.ZeroToOne or nil
        if type(unitPowerPct) == "function" and zeroToOne ~= nil then
            local ok, secretPct = pcall(unitPowerPct, "player", state.secretPowerType, false, zeroToOne)
            if ok and secretPct ~= nil then
                safeCall(bar, "SetValue", secretPct)
            end
            secretPct = nil
        else
            safeCall(bar, "SetValue", 1)
        end
        return
    end
    local pct = 0
    if isSafeNumber(state.percentSafe) then
        pct = clamp(state.percentSafe, 0, 1, 0)
    elseif isSafeNumber(state.remainingSafe) and isSafePositiveNumber(state.duration) then
        pct = clamp(state.remainingSafe / state.duration, 0, 1, 0)
    elseif state.active then
        pct = 1
    end
    safeCall(bar, "SetValue", pct)
end

local function applyValueText(fs, state)
    if not fs then return end
    if state.rawSecretText ~= nil and type(fs.SetFormattedText) == "function" then
        pcall(fs.SetFormattedText, fs, state.rawSecretFormat or "%s", state.rawSecretText)
        fs:Show()
    elseif isSafeString(state.displayText) and state.displayText ~= "" then
        fs:SetText(state.displayText)
        fs:Show()
    else
        fs:SetText("")
        fs:Hide()
    end
end

local function createLinkedWidgetBundle(f, k)
    local badgeFrame = api.CreateFrame("Frame", nil, f)
    badgeFrame:SetSize(24, 24)
    safeCall(badgeFrame, "SetFrameLevel", 16 + k)
    local lBg = badgeFrame:CreateTexture(nil, "BACKGROUND")
    lBg:SetAllPoints(badgeFrame)
    if lBg.SetColorTexture then pcall(lBg.SetColorTexture, lBg, 0.05, 0.05, 0.05, 0.92) end
    local lIcon = badgeFrame:CreateTexture(nil, "ARTWORK")
    lIcon:SetPoint("TOPLEFT", badgeFrame, "TOPLEFT", 1, -1)
    lIcon:SetPoint("BOTTOMRIGHT", badgeFrame, "BOTTOMRIGHT", -1, 1)
    lIcon:SetTexture(DEFAULT_ICON)
    local lCD = api.CreateFrame("Cooldown", nil, badgeFrame, "CooldownFrameTemplate")
    lCD:SetAllPoints(lIcon)
    safeCall(lCD, "SetDrawEdge", false)
    local lVal = badgeFrame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    lVal:SetPoint("BOTTOM", badgeFrame, "BOTTOM", 0, 1)
    safeCall(lVal, "SetJustifyH", "CENTER")
    lVal:Hide()
    local miniBar = api.CreateFrame("StatusBar", nil, badgeFrame)
    miniBar:SetHeight(3)
    miniBar:SetPoint("BOTTOMLEFT", badgeFrame, "BOTTOMLEFT", 1, 1)
    miniBar:SetPoint("BOTTOMRIGHT", badgeFrame, "BOTTOMRIGHT", -1, 1)
    safeCall(miniBar, "SetStatusBarTexture", "Interface\\Buttons\\WHITE8X8")
    safeCall(miniBar, "SetMinMaxValues", 0, 1)
    safeCall(miniBar, "SetValue", 0)
    miniBar:Hide()
    badgeFrame.icon = lIcon
    badgeFrame.cooldown = lCD
    badgeFrame.valueText = lVal
    badgeFrame.miniBar = miniBar
    badgeFrame:Hide()

    local ringBg = f:CreateTexture(nil, "BACKGROUND")
    ringBg:SetPoint("CENTER", f, "CENTER", 0, 0)
    ringBg:SetSize(60, 60)
    ringBg:SetTexture(RING_TEXTURE)
    if ringBg.SetVertexColor then pcall(ringBg.SetVertexColor, ringBg, 0.25, 0.25, 0.25, 0.35) end
    ringBg:Hide()

    local ringCD = api.CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    ringCD:SetPoint("CENTER", f, "CENTER", 0, 0)
    ringCD:SetSize(60, 60)
    safeCall(ringCD, "SetSwipeTexture", RING_TEXTURE)
    safeCall(ringCD, "SetDrawEdge", false)
    safeCall(ringCD, "SetHideCountdownNumbers", true)
    safeCall(ringCD, "SetFrameLevel", 14 + k)
    ringCD:Hide()

    local ledPip = f:CreateTexture(nil, "OVERLAY")
    ledPip:SetSize(10, 10)
    ledPip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    if ledPip.SetColorTexture then pcall(ledPip.SetColorTexture, ledPip, 0.20, 0.95, 0.45, 0.95) end
    ledPip:Hide()

    local edgeBar = api.CreateFrame("StatusBar", nil, f)
    edgeBar:SetHeight(5)
    edgeBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, -6)
    edgeBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, -6)
    safeCall(edgeBar, "SetStatusBarTexture", "Interface\\Buttons\\WHITE8X8")
    safeCall(edgeBar, "SetMinMaxValues", 0, 1)
    safeCall(edgeBar, "SetValue", 0)
    safeCall(edgeBar, "SetStatusBarColor", 0.20, 0.85, 1.00, 0.95)
    edgeBar:Hide()

    local barVal = edgeBar:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    barVal:SetPoint("RIGHT", edgeBar, "RIGHT", -1, 0)
    safeCall(barVal, "SetJustifyH", "RIGHT")
    barVal:Hide()

    return {
        badgeFrame = badgeFrame,
        ringBg = ringBg,
        ringCooldown = ringCD,
        ledPip = ledPip,
        edgeBar = edgeBar,
        barValueText = barVal,
    }
end

local function createSlotFrame(parent, idx)
    local f = api.CreateFrame("Frame", "EAM_SynergySlotFrame_" .. tostring(idx), parent)
    f:SetSize(48, 48)
    safeCall(f, "SetFrameLevel", 10)

    local pIcon = f:CreateTexture(nil, "ARTWORK")
    pIcon:SetAllPoints(f)
    pIcon:SetTexture(DEFAULT_ICON)
    f.primaryIcon = pIcon

    local pCD = api.CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    pCD:SetAllPoints(f)
    safeCall(pCD, "SetDrawEdge", false)
    f.primaryCooldown = pCD

    local pCount = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    pCount:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 2, 2)
    f.primaryCount = pCount

    local pVal = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    pVal:SetPoint("BOTTOM", f, "BOTTOM", 0, 6)
    safeCall(pVal, "SetJustifyH", "CENTER")
    pVal:Hide()
    f.primaryValueText = pVal

    local pBar = api.CreateFrame("StatusBar", nil, f)
    pBar:SetHeight(4)
    pBar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    pBar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    safeCall(pBar, "SetStatusBarTexture", "Interface\\Buttons\\WHITE8X8")
    safeCall(pBar, "SetMinMaxValues", 0, 1)
    safeCall(pBar, "SetValue", 0)
    pBar:Hide()
    f.primaryBar = pBar

    local nameText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("TOP", f, "BOTTOM", 0, -2)
    safeCall(nameText, "SetJustifyH", "CENTER")
    f.nameText = nameText

    f.linkedWidgets = {}
    for k = 1, MAX_LINKED_PER_GROUP do
        f.linkedWidgets[k] = createLinkedWidgetBundle(f, k)
    end

    -- Legacy aliases pointing to bundle #1
    local first = f.linkedWidgets[1]
    f.linkedFrame = first.badgeFrame
    f.ringBg = first.ringBg
    f.ringCooldown = first.ringCooldown
    f.ledPip = first.ledPip
    f.edgeBar = first.edgeBar

    f:Hide()
    return f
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
    local container = api.CreateFrame("Frame", "EAM_SynergyFocusFrame", parent)
    container:SetSize(220, 64)
    container:SetPoint("CENTER", parent, "CENTER", 0, -180)
    safeCall(container, "SetFrameStrata", "MEDIUM")
    safeCall(container, "SetClampedToScreen", true)
    safeCall(container, "SetMovable", true)
    Service.parentFrame = container

    Service.slots = {}
    for i = 1, MAX_SLOTS do
        Service.slots[i] = createSlotFrame(container, i)
    end
    Service.prewarmPending = false
    return true
end

local function buildShowcaseEntries()
    return {
        {
            id = "preview_1",
            enabled = true,
            label = "Multi",
            visualMode = "CORNER_BADGE",
            anchorPos = "BOTTOMRIGHT",
            linkedScale = 0.50,
            ringThickness = 6,
            linkedItems = {
                { id = "pl1", enabled = true, kind = "spellCooldown", visualMode = "CORNER_BADGE", anchorPos = "BOTTOMRIGHT", linkedScale = 0.50, ringThickness = 6 },
                { id = "pl2", enabled = true, kind = "playerResource", resourceKey = "MANA", visualMode = "LED_BAR", anchorPos = "BOTTOMRIGHT", linkedScale = 0.48, ringThickness = 6 },
                { id = "pl3", enabled = true, kind = "playerStat", statKey = "crit", visualMode = "SIDE_WING", anchorPos = "RIGHT", linkedScale = 0.52, ringThickness = 6 },
            },
        },
        {
            id = "preview_2",
            enabled = true,
            label = "Side",
            visualMode = "SIDE_WING",
            anchorPos = "RIGHT",
            linkedScale = 0.55,
            ringThickness = 6,
            linkedItems = {
                { id = "pl4", enabled = true, kind = "itemCooldown", visualMode = "SIDE_WING", anchorPos = "RIGHT", linkedScale = 0.55, ringThickness = 6 },
            },
        },
        {
            id = "preview_3",
            enabled = true,
            label = "Ring",
            visualMode = "OUTER_RING",
            anchorPos = "BOTTOMRIGHT",
            linkedScale = 0.50,
            ringThickness = 8,
            linkedItems = {
                { id = "pl5", enabled = true, kind = "spellCooldown", visualMode = "OUTER_RING", anchorPos = "BOTTOMRIGHT", linkedScale = 0.50, ringThickness = 8 },
            },
        },
        {
            id = "preview_4",
            enabled = true,
            label = "LED+Bar",
            visualMode = "LED_BAR",
            anchorPos = "BOTTOMRIGHT",
            linkedScale = 0.50,
            ringThickness = 6,
            linkedItems = {
                { id = "pl6", enabled = true, kind = "playerResource", resourceKey = "MANA", visualMode = "LED_BAR", anchorPos = "BOTTOMRIGHT", linkedScale = 0.50, ringThickness = 6 },
            },
        },
    }
end

local function positionSlot(slot, idx, cfg)
    local size = cfg.iconSize or 48
    local gap = cfg.spacing or 12
    local cols = math.max(1, cfg.columns or 6)
    local row = math.floor((idx - 1) / cols)
    local col = (idx - 1) % cols
    local step = size + gap
    local dir = cfg.growDirection or "RIGHT"
    local ox, oy = col * step, -row * (step + 10)
    if dir == "LEFT" then
        ox = -col * step
    elseif dir == "UP" then
        ox, oy = row * step, col * (step + 10)
    elseif dir == "DOWN" then
        ox, oy = row * step, -col * (step + 10)
    end
    slot:ClearAllPoints()
    slot:SetPoint("TOPLEFT", Service.parentFrame, "TOPLEFT", ox, oy)
    slot:SetSize(size, size)
end

local function hideLinkedBundle(lw)
    if not lw then return end
    lw.badgeFrame:Hide()
    lw.ringBg:Hide()
    lw.ringCooldown:Hide()
    lw.ledPip:Hide()
    lw.edgeBar:Hide()
    lw.barValueText:Hide()
    lw.badgeFrame.valueText:Hide()
    lw.badgeFrame.miniBar:Hide()
end

local function renderLinkedItem(lw, slot, item, lState, size, cfg, trackers)
    local mode = normalizeVisualMode(item.visualMode)
    local scale = clamp(item.linkedScale, 0.30, 1.00, 0.48)
    local lSize = math.max(14, math.floor(size * scale + 0.5))
    local ringThick = math.floor(clamp(item.ringThickness, 4, 14, 6))

    if mode == "CORNER_BADGE" then
        local pos = normalizeAnchorPos(mode, item.anchorPos)
        lw.badgeFrame:SetSize(lSize, lSize)
        lw.badgeFrame:ClearAllPoints()
        local offX = (pos == "BOTTOMRIGHT" or pos == "TOPRIGHT") and 4 or -4
        local offY = (pos == "TOPRIGHT" or pos == "TOPLEFT") and 4 or -4
        lw.badgeFrame:SetPoint(pos, slot, pos, offX, offY)
        lw.badgeFrame.icon:SetTexture(lState.icon or DEFAULT_ICON)
        if lState.isNumericGauge then
            if lw.badgeFrame.cooldown.Clear then pcall(lw.badgeFrame.cooldown.Clear, lw.badgeFrame.cooldown) end
            applyValueText(lw.badgeFrame.valueText, lState)
            applyGaugeBar(lw.badgeFrame.miniBar, lState)
            lw.badgeFrame.miniBar:Show()
            if lState.secretAlpha ~= nil then
                safeCall(lw.badgeFrame, "SetAlpha", lState.secretAlpha)
            else
                safeCall(lw.badgeFrame, "SetAlpha", 1)
            end
        else
            safeCall(lw.badgeFrame, "SetAlpha", 1)
            lw.badgeFrame.valueText:Hide()
            lw.badgeFrame.miniBar:Hide()
            applyCooldownVisual(lw.badgeFrame.cooldown, lState, cfg.showSwipe ~= false, cfg.showCooldownText ~= false)
        end
        lw.badgeFrame:Show()
    elseif mode == "SIDE_WING" then
        local pos = normalizeAnchorPos(mode, item.anchorPos)
        local stackOff = trackers.sideOffsets[pos] or 0
        trackers.sideOffsets[pos] = stackOff + lSize + 3
        lw.badgeFrame:SetSize(lSize, lSize)
        lw.badgeFrame:ClearAllPoints()
        if pos == "LEFT" then
            lw.badgeFrame:SetPoint("RIGHT", slot, "LEFT", -(2 + stackOff), 0)
        elseif pos == "TOP" then
            lw.badgeFrame:SetPoint("BOTTOM", slot, "TOP", 0, 2 + stackOff)
        elseif pos == "BOTTOM" then
            lw.badgeFrame:SetPoint("TOP", slot, "BOTTOM", 0, -(2 + stackOff))
        else
            lw.badgeFrame:SetPoint("LEFT", slot, "RIGHT", 2 + stackOff, 0)
        end
        lw.badgeFrame.icon:SetTexture(lState.icon or DEFAULT_ICON)
        if lState.isNumericGauge then
            if lw.badgeFrame.cooldown.Clear then pcall(lw.badgeFrame.cooldown.Clear, lw.badgeFrame.cooldown) end
            applyValueText(lw.badgeFrame.valueText, lState)
            applyGaugeBar(lw.badgeFrame.miniBar, lState)
            lw.badgeFrame.miniBar:Show()
            if lState.secretAlpha ~= nil then
                safeCall(lw.badgeFrame, "SetAlpha", lState.secretAlpha)
            else
                safeCall(lw.badgeFrame, "SetAlpha", 1)
            end
        else
            safeCall(lw.badgeFrame, "SetAlpha", 1)
            lw.badgeFrame.valueText:Hide()
            lw.badgeFrame.miniBar:Hide()
            applyCooldownVisual(lw.badgeFrame.cooldown, lState, cfg.showSwipe ~= false, cfg.showCooldownText ~= false)
        end
        lw.badgeFrame:Show()
    elseif mode == "OUTER_RING" then
        trackers.ringIdx = trackers.ringIdx + 1
        local rSize = size + ringThick * 2 + (trackers.ringIdx - 1) * 8
        lw.ringBg:SetSize(rSize, rSize)
        lw.ringCooldown:SetSize(rSize, rSize)
        if lState.barColor and lw.ringBg.SetVertexColor then
            local c = lState.barColor
            pcall(lw.ringBg.SetVertexColor, lw.ringBg, c[1] or 0.25, c[2] or 0.25, c[3] or 0.25, 0.55)
        elseif lw.ringBg.SetVertexColor then
            pcall(lw.ringBg.SetVertexColor, lw.ringBg, 0.25, 0.25, 0.25, 0.35)
        end
        lw.ringBg:Show()
        if not lState.isNumericGauge then
            applyCooldownVisual(lw.ringCooldown, lState, true, false)
            lw.ringCooldown:Show()
        else
            lw.ringCooldown:Hide()
        end
    elseif mode == "LED_BAR" then
        trackers.ledIdx = trackers.ledIdx + 1
        trackers.barIdx = trackers.barIdx + 1
        lw.ledPip:ClearAllPoints()
        lw.ledPip:SetPoint("TOPRIGHT", slot, "TOPRIGHT", -2 - (trackers.ledIdx - 1) * 12, -2)
        if lState.active then
            if lw.ledPip.SetColorTexture then pcall(lw.ledPip.SetColorTexture, lw.ledPip, 0.20, 0.95, 0.45, 1.0) end
        else
            if lw.ledPip.SetColorTexture then pcall(lw.ledPip.SetColorTexture, lw.ledPip, 0.95, 0.30, 0.25, 0.85) end
        end
        lw.ledPip:Show()
        local yOff = -6 - (trackers.barIdx - 1) * 7
        lw.edgeBar:ClearAllPoints()
        lw.edgeBar:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", 0, yOff)
        lw.edgeBar:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0, yOff)
        applyGaugeBar(lw.edgeBar, lState)
        applyValueText(lw.barValueText, lState)
        lw.edgeBar:Show()
    end
end

local function applySlotVisuals(slot, entry, pState, linkedStates, cfg)
    local size = cfg.iconSize or 48
    slot.primaryIcon:SetTexture(pState.icon or DEFAULT_ICON)
    if pState.isNumericGauge then
        if slot.primaryCooldown.Clear then pcall(slot.primaryCooldown.Clear, slot.primaryCooldown) end
        applyValueText(slot.primaryValueText, pState)
        applyGaugeBar(slot.primaryBar, pState)
        slot.primaryBar:Show()
    else
        slot.primaryValueText:Hide()
        slot.primaryBar:Hide()
        applyCooldownVisual(slot.primaryCooldown, pState, cfg.showSwipe ~= false, cfg.showCooldownText ~= false)
    end
    if pState.count and pState.count > 1 then
        slot.primaryCount:SetText(tostring(pState.count))
    else
        slot.primaryCount:SetText("")
    end
    if cfg.showName == true and isSafeString(entry.label) and entry.label ~= "" then
        slot.nameText:SetText(entry.label)
        slot.nameText:Show()
    else
        slot.nameText:SetText("")
        slot.nameText:Hide()
    end

    for k = 1, MAX_LINKED_PER_GROUP do
        hideLinkedBundle(slot.linkedWidgets[k])
    end

    local items = ensureEntryLinkedItems(entry) or {}
    local trackers = {
        sideOffsets = {},
        ringIdx = 0,
        barIdx = 0,
        ledIdx = 0,
    }
    local rendered = 0
    for k = 1, #items do
        local item = items[k]
        local lState = linkedStates and linkedStates[k]
        if item and item.enabled ~= false and lState and rendered < MAX_LINKED_PER_GROUP then
            rendered = rendered + 1
            renderLinkedItem(slot.linkedWidgets[rendered], slot, item, lState, size, cfg, trackers)
        end
    end
end

local function buildPreviewState(src, now, isLinked)
    local kind = src and src.kind or "spellCooldown"
    if kind == "playerResource" then
        return {
            icon = 136096, label = "Mana", active = true,
            isNumericGauge = true, percentSafe = 0.72, displayText = "72%", barColor = { 0.10, 0.45, 1.00, 1.00 },
        }
    elseif kind == "playerStat" then
        return {
            icon = 135812, label = "Crit", active = true,
            isNumericGauge = true, percentSafe = 0.34, displayText = "34.2%", barColor = DEFAULT_STAT_BAR_COLOR,
        }
    end
    return {
        icon = isLinked and 136116 or 135812,
        label = isLinked and "Link" or "Main",
        active = true,
        startTime = now,
        duration = isLinked and (PREVIEW_DEFAULT_SECONDS * 0.7) or PREVIEW_DEFAULT_SECONDS,
        count = isLinked and 1 or 2,
        remainingSafe = isLinked and (PREVIEW_DEFAULT_SECONDS * 0.6) or PREVIEW_DEFAULT_SECONDS,
        isNumericGauge = false,
    }
end

function Service.updateHUD()
    if not isModuleEnabled() then
        if Service.parentFrame then
            Service.parentFrame:Hide()
        end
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

    local cfg = Service.getConfig()
    local now = getNow()
    local isPreview = Service.previewUntil > now
    local entries = Service.getActiveEntries()
    if isPreview and #entries == 0 then
        entries = buildShowcaseEntries()
    end

    if not inCombat() then
        Service.parentFrame:ClearAllPoints()
        Service.parentFrame:SetPoint(cfg.point or "CENTER", _G.UIParent, cfg.point or "CENTER", cfg.x or 0, cfg.y or -180)
    end

    local visible = 0
    for i = 1, #entries do
        local entry = entries[i]
        if entry and entry.enabled ~= false and visible < MAX_SLOTS then
            visible = visible + 1
            local slot = Service.slots[visible]
            if slot then
                if not inCombat() then
                    positionSlot(slot, visible, cfg)
                end
                local items = ensureEntryLinkedItems(entry) or {}
                local pState
                local linkedStates = {}
                if isPreview then
                    pState = buildPreviewState(entry.primary, now, false)
                    for k = 1, #items do
                        linkedStates[k] = buildPreviewState(items[k], now, true)
                    end
                else
                    pState = Service.resolveSourceState(entry.primary)
                    for k = 1, #items do
                        if items[k] and items[k].enabled ~= false then
                            linkedStates[k] = Service.resolveSourceState(items[k])
                        end
                    end
                end
                applySlotVisuals(slot, entry, pState, linkedStates, cfg)
                slot:Show()
            end
        end
    end

    for i = visible + 1, MAX_SLOTS do
        if Service.slots[i] then
            Service.slots[i]:Hide()
        end
    end

    if visible > 0 or Service.isMoving then
        Service.parentFrame:Show()
    else
        Service.parentFrame:Hide()
    end
    return true, visible
end

function Service.triggerTestPreview(seconds)
    if inCombat() then
        return false, "combatBlocked"
    end
    local dur = clamp(seconds, 3, 60, PREVIEW_DEFAULT_SECONDS)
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
    if inCombat() then
        return false, "combatDeferred"
    end
    if not Service.prewarmHUDFrames() then
        return false, "uiUnavailable"
    end
    local p = Service.parentFrame
    Service.isMoving = enable == true

    -- Clear scripts before rebinding or exiting move mode
    p:SetScript("OnDragStart", nil)
    p:SetScript("OnDragStop", nil)
    p:SetScript("OnMouseUp", nil)

    if enable then
        local cfg = Service.getConfig()
        p:SetSize(math.max(120, (cfg.iconSize or 48) * 2), math.max(60, (cfg.iconSize or 48) + 12))
        safeCall(p, "EnableMouse", true)
        safeCall(p, "RegisterForDrag", "LeftButton")
        p:SetScript("OnDragStart", function(self)
            safeCall(self, "StartMoving")
        end)
        p:SetScript("OnDragStop", function(self)
            safeCall(self, "StopMovingOrSizing")
            if type(self.GetPoint) == "function" then
                local pt, _, _, x, y = self:GetPoint()
                local c = Service.getConfig()
                c.point = pt or "CENTER"
                c.x = math.floor((tonumber(x) or 0) + 0.5)
                c.y = math.floor((tonumber(y) or 0) + 0.5)
                markChanged()
                if EAM.UI and EAM.UI.SynergyFocusPanel and EAM.UI.SynergyFocusPanel.refresh then
                    EAM.UI.SynergyFocusPanel.refresh()
                end
            end
        end)
        p:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" then
                local isShift = (_G.IsShiftKeyDown and _G.IsShiftKeyDown()) == true
                if isShift and EAM.UI.ContextMenuBuilders and EAM.UI.ContextMenuBuilders.openMoverMenu then
                    EAM.UI.ContextMenuBuilders.openMoverMenu(self, "synergyFocus", "synergyFocus")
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
    if Service.refreshQueued or not isModuleEnabled() then
        return
    end
    local sched = EAM.Modules and EAM.Modules.Scheduler
    if sched and type(sched.after) == "function" then
        Service.refreshQueued = true
        sched.after(0.10, onRefreshTimer)
    else
        Service.updateHUD("event")
    end
end

function Service.onModuleToggle(_, reason)
    Service.updateHUD(reason or "moduleToggle")
end

local PLAYER_UNIT_EVENTS = {
    UNIT_POWER_UPDATE = true,
    UNIT_MAXPOWER = true,
    UNIT_DISPLAYPOWER = true,
    UNIT_STATS = true,
    UNIT_ATTACK_POWER = true,
    UNIT_RANGED_ATTACK_POWER = true,
    UNIT_ABSORB_AMOUNT_CHANGED = true,
    UNIT_HEAL_ABSORB_AMOUNT_CHANGED = true,
    UNIT_RESISTANCES = true,
    UNIT_INVENTORY_CHANGED = true,
}

local function onEvent(eventName, arg1)
    if eventName == "PLAYER_REGEN_ENABLED" then
        if Service.prewarmPending then
            Service.prewarmHUDFrames()
        end
        scheduleRefresh()
        return
    end
    if not isModuleEnabled() then
        return
    end
    if eventName == "UNIT_AURA" and arg1 ~= "player" and arg1 ~= "target" then
        return
    end
    if (eventName == "UNIT_HEALTH" or eventName == "UNIT_MAXHEALTH") and arg1 ~= "target" then
        return
    end
    if PLAYER_UNIT_EVENTS[eventName] and arg1 ~= "player" then
        return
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
        local events = {
            "SPELL_UPDATE_COOLDOWN",
            "SPELL_UPDATE_CHARGES",
            "BAG_UPDATE_COOLDOWN",
            "UNIT_AURA",
            "UNIT_HEALTH",
            "UNIT_MAXHEALTH",
            "UPDATE_SHAPESHIFT_FORM",
            "PLAYER_TARGET_CHANGED",
            "PLAYER_TOTEM_UPDATE",
            "UNIT_INVENTORY_CHANGED",
            "UNIT_POWER_UPDATE",
            "UNIT_MAXPOWER",
            "UNIT_DISPLAYPOWER",
            "RUNE_POWER_UPDATE",
            "UNIT_STATS",
            "COMBAT_RATING_UPDATE",
            "UNIT_ATTACK_POWER",
            "UNIT_RANGED_ATTACK_POWER",
            "UNIT_ABSORB_AMOUNT_CHANGED",
            "UNIT_HEAL_ABSORB_AMOUNT_CHANGED",
            "UNIT_RESISTANCES",
            "PLAYER_REGEN_ENABLED",
        }
        for i = 1, #events do
            router.register(events[i], onEvent)
        end
    end
    Service.prewarmHUDFrames()
    return true, "initialized"
end
