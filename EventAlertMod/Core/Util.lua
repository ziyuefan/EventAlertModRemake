--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: Core/Util
檔案: Core\Util.lua

理念:
- 集中所有低階 Lua 相容 helper，避免各模組重複建立 table API fallback。
- 提供低 GC pool helper，讓 hot path 使用可重複物件。

責任:
- 提供 table.create/table.freeze/table.isfrozen fallback。
- 提供 acquireTable/releaseTable，並在 fallback 完成後 freeze EAM.API。
- 提供 secret/protected value 的集中安全讀取 adapter。
- 提供 EditBox 手動複製前的聚焦／全選能力檢測，不宣稱可寫入系統剪貼簿。

資料所有權:
- 擁有工具函式與 helper-local 行為。
- 不擁有任何業務 runtime state。

可變狀態:
- 只會 wipe/recycle 呼叫者傳入 pool 的 table。
- 不可 freeze SavedVariables 或 service runtime state。

邊界:
- 不讀 WoW aura/cooldown API。
- 不建立 frame 或註冊事件。

效能注意:
- pool helper 必須避免額外 closure 與 transient table。
- release 時使用 wipe 保留配置容量。
- 引入 warningStringCache 靜態字串快取，完全消除邊界限制警告路徑的高頻字串拼接 GC churn。

Retail API 注意:
- table.freeze/table.isfrozen 在 Retail 12.x 可用時使用；fallback 只維持語法安全。

]]
local _, EAM = ...

local api = EAM.API
local Util = {}
EAM.Util = Util

local tableCreate = table.create
if not tableCreate then
    tableCreate = function()
        return {}
    end
end

local tableFreeze = table.freeze
if not tableFreeze then
    tableFreeze = function(target)
        return target
    end
end

local tableIsFrozen = table.isfrozen
if not tableIsFrozen then
    tableIsFrozen = function()
        return false
    end
end

Util.tableCreate = tableCreate
Util.tableFreeze = tableFreeze
Util.tableIsFrozen = tableIsFrozen

-- 多國語系動態 Tooltip 正則匹配表 (Numerically Indexed Arrays，以 table.freeze 凍結避免 runtime mutation 與節省 HASH 負擔)
Util.MULTI_LOCALE_PATTERNS = tableFreeze({
    zhTW = tableFreeze({ "持續%s*(%d+%.?%d*)%s*秒", "(%d+%.?%d*)%s*秒內" }),
    zhCN = tableFreeze({ "持续%s*(%d+%.?%d*)%s*秒", "(%d+%.?%d*)%s*秒内" }),
    enUS = tableFreeze({ "lasts%s*(%d+%.?%d*)%s*sec", "for%s*(%d+%.?%d*)%s*sec", "over%s*(%d+%.?%d*)%s*sec", "lasts%s*(%d+%.?%d*)%s*second" }),
    koKR = tableFreeze({ "(%d+%.?%d*)초%s*동안", "(%d+%.?%d*)초%s*내에" }),
    ruRU = tableFreeze({ "в%s*течение%s*(%d+%.?%d*)%s*сек", "на%s*(%d+%.?%d*)%s*сек", "в%s*течение%s*(%d+%.?%d*)%s*с%.", "в%s*течение%s*(%d+%.?%d*)%s*секунд", "на%s*(%d+%.?%d*)%s*секунд" }),
})

local canAccessTable = canaccesstable or function(t) return type(t) == "table" end
local canAccessValue = canaccessvalue or function() return true end
local isSecretValue = issecretvalue or function() return false end
local isSecretTable = issecrettable or function() return false end
local hasAnySecretValues = hasanysecretvalues or function() return false end
local mathHuge = math.huge

Util.isModernEngineInterface = EAM.isModernEngineInterface or function(interfaceVersion)
    local iv = tonumber(interfaceVersion) or 0
    if iv >= 120100 then return true end
    if (iv >= 16000 and iv < 20000) or (iv == 0 and EAM.isForever) then return true end
    return false
end

function Util.canAccessTable(value)
    if canAccessTable then
        return canAccessTable(value)
    end
    return type(value) == "table"
end

function Util.canAccessValue(value)
    if canAccessValue then
        return canAccessValue(value)
    end
    return true
end

function Util.isSecretValue(value)
    if isSecretValue then
        return isSecretValue(value)
    end
    return false
end

function Util.isSecretTable(value)
    if isSecretTable then
        return isSecretTable(value)
    end
    return false
end

function Util.hasAnySecretValues(value)
    if hasAnySecretValues then
        return hasAnySecretValues(value)
    end
    return false
end

function Util.isSafeValue(value)
    if isSecretValue(value) then
        return false
    end
    if not canAccessValue(value) then
        return false
    end
    if value == nil then
        return true
    end
    return true
end

function Util.isSafeNumber(value)
    if not Util.isSafeValue(value) or type(value) ~= "number" then
        return false
    end
    return value == value and value ~= mathHuge and value ~= -mathHuge
end

function Util.isSafePositiveNumber(value)
    return Util.isSafeNumber(value) and value > 0
end

function Util.isSafeNonNegativeNumber(value)
    return Util.isSafeNumber(value) and value >= 0
end

function Util.isSafeString(value)
    return Util.isSafeValue(value) and type(value) == "string"
end

function Util.isSafeBoolean(value)
    return Util.isSafeValue(value) and type(value) == "boolean"
end

function Util.prepareEditBoxManualCopy(editBox)
    if editBox == nil
        or type(editBox.SetFocus) ~= "function"
        or type(editBox.HighlightText) ~= "function"
    then
        return false, "selectionAPIUnavailable"
    end
    local focusOK = pcall(editBox.SetFocus, editBox)
    if not focusOK then
        return false, "focusFailed"
    end
    local highlightOK = pcall(editBox.HighlightText, editBox)
    if not highlightOK then
        return false, "highlightFailed"
    end
    return true, "manualCopyRequired"
end

function Util.isSafeTableKey(value)
    if not Util.isSafeValue(value) then
        return false
    end
    local valueType = type(value)
    return valueType == "string" or valueType == "number" or valueType == "boolean"
end

function Util.isReadableTable(value)
    if isSecretValue(value) then
        return false
    end
    if type(value) ~= "table" then
        return false
    end
    if isSecretTable(value) then
        return false
    end
    if not canAccessTable(value) or hasAnySecretValues(value) then
        return false
    end
    return true
end

-- Warning string cache to eliminate runtime string concatenation GC churn
local warningStringCache = {}

function Util.appendBoundaryWarning(warnings, code, field)
    if not warnings or not Util.isSafeString(code) then
        return
    end

    if field ~= nil then
        if not Util.isSafeString(field) then
            return
        end
        local key = code .. ":" .. field
        local cached = warningStringCache[key]
        if not cached then
            cached = key
            warningStringCache[key] = cached
        end
        warnings[#warnings + 1] = cached
    else
        warnings[#warnings + 1] = code
    end
end

function Util.markBoundary(state, code, field)
    if not state then
        return
    end

    state.boundaryLimited = true
    state.boundaryWarnings = state.boundaryWarnings or {}
    Util.appendBoundaryWarning(state.boundaryWarnings, code, field)
end

function Util.clearTimer(timer, mode)
    if not timer then
        return
    end

    wipe(timer)
    timer.mode = mode or EAM.Constants.TIMER_UNKNOWN
end

function Util.readSafeScalar(value, warnings, warningCode, field)
    if value == nil then
        return nil, true
    end

    if not Util.isSafeValue(value) then
        Util.appendBoundaryWarning(warnings, warningCode, field)
        return nil, false
    end

    return value, true
end

function Util.readSafeField(source, key, warnings, warningCode)
    if source == nil or not Util.isReadableTable(source) then
        Util.appendBoundaryWarning(warnings, warningCode or EAM.Constants.BOUNDARY_TABLE_RESTRICTED, "table")
        return nil, false
    end

    if not Util.isSafeTableKey(key) then
        Util.appendBoundaryWarning(warnings, warningCode or EAM.Constants.BOUNDARY_SECRET_VALUE, "key")
        return nil, false
    end

    local value = source[key]
    return Util.readSafeScalar(value, warnings, warningCode, key)
end

local function safeIndex(t, k)
    return t[k]
end

function Util.readStructuredField(source, key, warnings, warningCode)
    if type(source) ~= "table" or Util.isSecretValue(source) or Util.isSecretTable(source) or not Util.canAccessTable(source) then
        Util.appendBoundaryWarning(warnings, warningCode or EAM.Constants.BOUNDARY_TABLE_RESTRICTED, "table")
        return nil, false
    end

    if not Util.isSafeTableKey(key) then
        Util.appendBoundaryWarning(warnings, warningCode or EAM.Constants.BOUNDARY_SECRET_VALUE, "key")
        return nil, false
    end

    local ok, rawVal = pcall(safeIndex, source, key)
    if not ok then
        Util.appendBoundaryWarning(warnings, warningCode or EAM.Constants.BOUNDARY_TABLE_RESTRICTED, key)
        return nil, false
    end

    return Util.readSafeScalar(rawVal, warnings, warningCode, key)
end

function Util.acquireTable(pool)
    local count = pool.count or 0
    if count > 0 then
        local value = pool[count]
        pool[count] = nil
        pool.count = count - 1
        return value
    end
    return tableCreate(0, 8)
end

function Util.releaseTable(pool, value)
    if not value then
        return
    end
    wipe(value)
    local count = (pool.count or 0) + 1
    pool[count] = value
    pool.count = count
end

function Util.createStepGateCurve(thresholdPercent)
    local cCurveUtil = api.C_CurveUtil or _G.C_CurveUtil
    if not cCurveUtil or type(cCurveUtil.CreateCurve) ~= "function" then
        return nil
    end
    local ok, curve = pcall(cCurveUtil.CreateCurve)
    if not ok or not curve or type(curve.AddPoint) ~= "function" then
        return nil
    end
    local curveType = api.LuaCurveType or (_G.Enum and _G.Enum.LuaCurveType)
    if curveType and curveType.Step and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, curveType.Step)
    end
    local th = math.max(0.01, math.min(0.99, tonumber(thresholdPercent) or 0.2))
    pcall(curve.AddPoint, curve, 0.0, 1.0)
    pcall(curve.AddPoint, curve, th, 1.0)
    pcall(curve.AddPoint, curve, math.min(1.0, th + 0.0001), 0.0)
    pcall(curve.AddPoint, curve, 1.0, 0.0)
    return curve
end

function Util.createColorStepGateCurve(thresholdPercent, activeColor, inactiveColor)
    local cCurveUtil = api.C_CurveUtil or _G.C_CurveUtil
    if not cCurveUtil or type(cCurveUtil.CreateColorCurve) ~= "function" then
        return nil
    end
    local ok, curve = pcall(cCurveUtil.CreateColorCurve)
    if not ok or not curve or type(curve.AddPoint) ~= "function" then
        return nil
    end
    local curveType = api.LuaCurveType or (_G.Enum and _G.Enum.LuaCurveType)
    if curveType and curveType.Step and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, curveType.Step)
    end
    local act = activeColor or (_G.CreateColor and _G.CreateColor(1, 0, 0, 1)) or { 1, 0, 0, 1 }
    local inact = inactiveColor or (_G.CreateColor and _G.CreateColor(0, 0, 0, 0)) or { 0, 0, 0, 0 }
    local th = math.max(0.01, math.min(0.99, tonumber(thresholdPercent) or 0.2))
    pcall(curve.AddPoint, curve, 0.0, act)
    pcall(curve.AddPoint, curve, th, act)
    pcall(curve.AddPoint, curve, 1.0, inact)
    return curve
end

function Util.createBandPassCurve(minThreshold, maxThreshold)
    local cCurveUtil = api.C_CurveUtil or _G.C_CurveUtil
    if not cCurveUtil or type(cCurveUtil.CreateCurve) ~= "function" then
        return nil
    end
    local ok, curve = pcall(cCurveUtil.CreateCurve)
    if not ok or not curve or type(curve.AddPoint) ~= "function" then
        return nil
    end
    local curveType = api.LuaCurveType or (_G.Enum and _G.Enum.LuaCurveType)
    if curveType and curveType.Step and type(curve.SetType) == "function" then
        pcall(curve.SetType, curve, curveType.Step)
    end
    local minTh = math.max(0.0, math.min(0.99, tonumber(minThreshold) or 0.2))
    local maxTh = math.max(minTh + 0.01, math.min(1.0, tonumber(maxThreshold) or 0.35))
    if minTh > 0.0001 then
        pcall(curve.AddPoint, curve, 0.0, 0.0)
        pcall(curve.AddPoint, curve, math.max(0.0, minTh - 0.0001), 0.0)
    end
    pcall(curve.AddPoint, curve, minTh, 1.0)
    pcall(curve.AddPoint, curve, maxTh, 1.0)
    if maxTh < 0.9999 then
        pcall(curve.AddPoint, curve, math.min(1.0, maxTh + 0.0001), 0.0)
        pcall(curve.AddPoint, curve, 1.0, 0.0)
    end
    return curve
end

-- ============================================================================
-- 12.1.5 Native Utility Acceleration & Frame Creation Helpers
-- ============================================================================

local nativeMathClamp = math.clamp
local nativeMathSaturate = math.saturate
local nativeMathRound = math.round
local nativeMathLerp = math.lerp
local nativeMathNormalize = math.normalize
local nativeMathSign = math.sign
local nativeMathRemap = math.remap
local nativeMathWrap = math.wrap
local nativeMathIsFinite = math.isfinite
local nativeMathIsNaN = math.isnan
local nativeMathIsInf = math.isinf

function Util.clamp(value, minVal, maxVal)
    if nativeMathClamp then
        return nativeMathClamp(value, minVal, maxVal)
    end
    if value < minVal then return minVal end
    if value > maxVal then return maxVal end
    return value
end

function Util.saturate(value)
    if nativeMathSaturate then
        return nativeMathSaturate(value)
    end
    return Util.clamp(value, 0, 1)
end

function Util.round(value)
    if nativeMathRound then
        return nativeMathRound(value)
    end
    if not value then return 0 end
    return math.floor(value + 0.5)
end

function Util.lerp(a, b, t)
    if nativeMathLerp then
        return nativeMathLerp(a, b, t)
    end
    return a + (b - a) * t
end

function Util.normalize(value, minVal, maxVal)
    if maxVal == minVal then return 0 end
    if nativeMathNormalize then
        return nativeMathNormalize(value, minVal, maxVal)
    end
    return (value - minVal) / (maxVal - minVal)
end

function Util.sign(value)
    if nativeMathSign then
        return nativeMathSign(value)
    end
    if not value or value == 0 then return 0 end
    return value > 0 and 1 or -1
end

function Util.remap(value, inMin, inMax, outMin, outMax)
    if inMax == inMin then return outMin end
    if nativeMathRemap then
        return nativeMathRemap(value, inMin, inMax, outMin, outMax)
    end
    return outMin + (value - inMin) / (inMax - inMin) * (outMax - outMin)
end

function Util.wrap(value, minVal, maxVal)
    local range = maxVal - minVal
    if range == 0 then return minVal end
    if nativeMathWrap then
        return nativeMathWrap(value, minVal, maxVal)
    end
    return minVal + ((value - minVal) % range)
end

function Util.isfinite(value)
    if nativeMathIsFinite then
        return nativeMathIsFinite(value)
    end
    return type(value) == "number" and value == value and value ~= mathHuge and value ~= -mathHuge
end

function Util.isnan(value)
    if nativeMathIsNaN then
        return nativeMathIsNaN(value)
    end
    return type(value) == "number" and value ~= value
end

function Util.isinf(value)
    if nativeMathIsInf then
        return nativeMathIsInf(value)
    end
    return value == mathHuge or value == -mathHuge
end

-- String Utilities
local nativeStringContains = string.contains
local nativeStringLtrim = string.ltrim
local nativeStringRtrim = string.rtrim
local nativeStringStartsWith = string.startswith
local nativeStringEndsWith = string.endswith

function Util.stringContains(str, substr)
    if not str or not substr then return false end
    if nativeStringContains then
        return nativeStringContains(str, substr)
    end
    return string.find(str, substr, 1, true) ~= nil
end

function Util.stringLtrim(str)
    if not str then return "" end
    if nativeStringLtrim then
        return nativeStringLtrim(str)
    end
    return (string.gsub(str, "^%s+", ""))
end

function Util.stringRtrim(str)
    if not str then return "" end
    if nativeStringRtrim then
        return nativeStringRtrim(str)
    end
    return (string.gsub(str, "%s+$", ""))
end

function Util.stringStartsWith(str, prefix)
    if not str or not prefix then return false end
    if nativeStringStartsWith then
        return nativeStringStartsWith(str, prefix)
    end
    return string.find(str, prefix, 1, true) == 1
end

function Util.stringEndsWith(str, suffix)
    if not str or not suffix then return false end
    if nativeStringEndsWith then
        return nativeStringEndsWith(str, suffix)
    end
    if suffix == "" then return true end
    local strLen = string.len(str)
    local suffixLen = string.len(suffix)
    if suffixLen > strLen then return false end
    return string.sub(str, strLen - suffixLen + 1) == suffix
end

Util.contains = Util.stringContains
Util.ltrim = Util.stringLtrim
Util.rtrim = Util.stringRtrim
Util.startswith = Util.stringStartsWith
Util.endswith = Util.stringEndsWith

-- 12.1.5 Unicode-aware case folding / lowercase
local cIntl = (api and api.C_Intl) or _G.C_Intl
local nativeFoldCase = cIntl and cIntl.FoldCase
local nativeIntlToLower = cIntl and cIntl.ToLower

function Util.foldCase(str)
    if not str then return "" end
    if nativeFoldCase then
        local ok, res = pcall(nativeFoldCase, str)
        if ok and res then return res end
    end
    if nativeIntlToLower then
        local ok, res = pcall(nativeIntlToLower, str)
        if ok and res then return res end
    end
    return string.lower(str)
end

Util.foldcase = Util.foldCase

-- Table Utilities
local nativeTableIsEmpty = table.isempty
local nativeTableContains = table.contains
local nativeTableIndexOf = table.indexof
local nativeTableRemoveUnordered = table.removeunordered
local nativeTableRemoveValue = table.removevalue
local nativeTableKeys = table.keys
local nativeTableValues = table.values

function Util.tableIsEmpty(tbl)
    if not tbl or type(tbl) ~= "table" then return true end
    if nativeTableIsEmpty then
        return nativeTableIsEmpty(tbl)
    end
    return next(tbl) == nil
end

function Util.tableContains(tbl, val)
    if not tbl or type(tbl) ~= "table" then return false end
    if nativeTableContains then
        return nativeTableContains(tbl, val)
    end
    for _, v in pairs(tbl) do
        if v == val then return true end
    end
    return false
end

function Util.tableIndexOf(tbl, val)
    if not tbl or type(tbl) ~= "table" then return nil end
    if nativeTableIndexOf then
        return nativeTableIndexOf(tbl, val)
    end
    for i, v in ipairs(tbl) do
        if v == val then return i end
    end
    return nil
end

function Util.tableRemoveUnordered(tbl, index)
    if not tbl or type(tbl) ~= "table" or not index then return nil end
    local len = #tbl
    if index < 1 or index > len then return nil end
    local val = tbl[index]
    tbl[index] = tbl[len]
    tbl[len] = nil
    return val
end

function Util.tableRemoveValue(tbl, val)
    if not tbl or type(tbl) ~= "table" then return false end
    for i = 1, #tbl do
        if tbl[i] == val then
            table.remove(tbl, i)
            return true
        end
    end
    return false
end

function Util.tableKeys(tbl)
    if not tbl or type(tbl) ~= "table" then return {} end
    if nativeTableKeys then
        return nativeTableKeys(tbl)
    end
    local keys = {}
    for k in pairs(tbl) do
        keys[#keys + 1] = k
    end
    return keys
end

function Util.tableValues(tbl)
    if not tbl or type(tbl) ~= "table" then return {} end
    if nativeTableValues then
        return nativeTableValues(tbl)
    end
    local values = {}
    for _, v in pairs(tbl) do
        values[#values + 1] = v
    end
    return values
end

Util.isempty = Util.tableIsEmpty

-- Frame creation helper (uses 12.1.5 CreateFrameWithOptions when available)
function Util.createFrame(frameType, frameName, parent, template, id, extraOptions)
    local eamAPI = EAM.API or api
    local cfo = (eamAPI and eamAPI.CreateFrameWithOptions) or _G.CreateFrameWithOptions

    local inheritsTable = nil
    if type(template) == "string" and template ~= "" then
        inheritsTable = { template }
    elseif type(template) == "table" then
        inheritsTable = template
    end

    local isHidden = (extraOptions and extraOptions.hidden == true) or false

    if cfo and type(cfo) == "function" then
        local options = {
            frameType = frameType or "Frame",
            name = frameName,
            parent = parent,
            inherits = inheritsTable,
            id = id,
            hidden = isHidden,
        }
        if extraOptions and type(extraOptions) == "table" then
            for k, v in pairs(extraOptions) do
                if options[k] == nil then
                    options[k] = v
                end
            end
        end
        local ok, f = pcall(cfo, options)
        if ok and f then
            if isHidden and f.Hide and f.IsShown and f:IsShown() then
                f:Hide()
            end
            return f
        end
    end
    local cf = (eamAPI and eamAPI.CreateFrame) or _G.CreateFrame
    if cf and type(cf) == "function" then
        local templateStr = (type(template) == "string") and template or nil
        if not templateStr and type(template) == "table" and #template > 0 then
            templateStr = table.concat(template, ", ")
        end
        local f = cf(frameType or "Frame", frameName, parent, templateStr, id)
        if f and isHidden and f.Hide then
            f:Hide()
        end
        return f
    end
    return nil
end

-- Native pixel rounding helper (uses 12.1.5 SetRoundLayoutToNearestPixelRecursively and SetRoundLayoutToNearestPixel)
function Util.snapToPixels(region)
    if not region then return false end
    local pu = (EAM.API and EAM.API.PixelUtil) or _G.PixelUtil
    if pu and type(pu.SetRoundLayoutToNearestPixelRecursively) == "function" then
        local ok = pcall(pu.SetRoundLayoutToNearestPixelRecursively, region)
        if ok then return true end
    end
    if pu and type(pu.SetRoundLayoutToNearestPixel) == "function" then
        local ok = pcall(pu.SetRoundLayoutToNearestPixel, region, true)
        if ok then return true end
    end
    local ok, func = pcall(function() return region.SetRoundLayoutToNearestPixel end)
    if ok and type(func) == "function" then
        pcall(func, region, true)
        return true
    end
    return false
end

-- ============================================================================
-- Retail 12.1+ Native Encoding & Compression Helpers (C_EncodingUtil)
-- ============================================================================

local function fallbackDeflate(str)
    local len = #str
    if len == 0 then
        return string.char(1, 0, 0, 255, 255)
    end
    local parts = {}
    local pos = 1
    while pos <= len do
        local chunkLen = math.min(65535, len - pos + 1)
        local isFinal = (pos + chunkLen > len) and 1 or 0
        local chunk = string.sub(str, pos, pos + chunkLen - 1)
        local nlen = 65535 - chunkLen
        local b1 = chunkLen % 256
        local b2 = math.floor(chunkLen / 256)
        local nb1 = nlen % 256
        local nb2 = math.floor(nlen / 256)
        parts[#parts + 1] = string.char(isFinal, b1, b2, nb1, nb2) .. chunk
        pos = pos + chunkLen
    end
    return table.concat(parts)
end

local function fallbackInflate(str)
    local pos = 1
    local totalLen = #str
    local parts = {}
    while pos <= totalLen do
        if pos + 4 > totalLen then break end
        local header = string.byte(str, pos)
        local isFinal = (header % 2 == 1)
        local btype = math.floor((header % 8) / 2)
        if btype ~= 0 then
            return nil, "unsupportedDeflateBlock"
        end
        local b1 = string.byte(str, pos + 1)
        local b2 = string.byte(str, pos + 2)
        local nb1 = string.byte(str, pos + 3)
        local nb2 = string.byte(str, pos + 4)
        local chunkLen = b1 + b2 * 256
        local nlen = nb1 + nb2 * 256
        if chunkLen + nlen ~= 65535 then
            return nil, "corruptDeflateBlock"
        end
        pos = pos + 5
        if pos + chunkLen - 1 > totalLen then
            return nil, "truncatedDeflateBlock"
        end
        parts[#parts + 1] = string.sub(str, pos, pos + chunkLen - 1)
        pos = pos + chunkLen
        if isFinal then
            return table.concat(parts)
        end
    end
    return table.concat(parts)
end

function Util.compressString(str, method, level)
    if type(str) ~= "string" then return nil, "invalidInput" end
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding then
        if type(encoding.CompressString) == "function" then
            local compMethod = method or (Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate or 1)
            local ok, compressed
            if level ~= nil then
                ok, compressed = pcall(encoding.CompressString, str, compMethod, level)
            else
                ok, compressed = pcall(encoding.CompressString, str, compMethod)
            end
            if ok and type(compressed) == "string" then
                return compressed, "native"
            end
        elseif type(encoding.Deflate) == "function" then
            local ok, compressed = pcall(encoding.Deflate, str)
            if ok and type(compressed) == "string" then
                return compressed, "native"
            end
        end
    end
    return fallbackDeflate(str), "fallback"
end

function Util.decompressString(str, method)
    if type(str) ~= "string" then return nil, "invalidInput" end
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding then
        if type(encoding.DecompressString) == "function" then
            local compMethod = method or (Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate or 1)
            local ok, decompressed = pcall(encoding.DecompressString, str, compMethod)
            if ok and type(decompressed) == "string" then
                return decompressed, "native"
            end
        elseif type(encoding.Inflate) == "function" then
            local ok, decompressed = pcall(encoding.Inflate, str)
            if ok and type(decompressed) == "string" then
                return decompressed, "native"
            end
        end
    end
    local decomp, err = fallbackInflate(str)
    if decomp then
        return decomp, "fallback"
    end
    return nil, err or "decompressFailed"
end

function Util.serializeJSON(value)
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding and type(encoding.SerializeJSON) == "function" then
        local ok, result = pcall(encoding.SerializeJSON, value)
        if ok and type(result) == "string" then
            return result, "native"
        end
    end
    return nil, "unavailable"
end

function Util.deserializeJSON(str)
    if type(str) ~= "string" then return nil, "invalidInput" end
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding and type(encoding.DeserializeJSON) == "function" then
        local ok, result = pcall(encoding.DeserializeJSON, str)
        if ok and type(result) == "table" then
            return result, "native"
        end
    end
    return nil, "unavailable"
end

function Util.serializeCBOR(value)
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding and type(encoding.SerializeCBOR) == "function" then
        local ok, result = pcall(encoding.SerializeCBOR, value)
        if ok and type(result) == "string" then
            return result, "native"
        end
    end
    return nil, "unavailable"
end

function Util.deserializeCBOR(str)
    if type(str) ~= "string" then return nil, "invalidInput" end
    local encoding = rawget(_G, "C_EncodingUtil")
    if encoding and type(encoding.DeserializeCBOR) == "function" then
        local ok, result = pcall(encoding.DeserializeCBOR, str)
        if ok and result ~= nil then
            return result, "native"
        end
    end
    return nil, "unavailable"
end

-- ============================================================================
-- Retail 12.1+ Secret Boolean Piercing & Color Evaluation (C_CurveUtil)
-- ============================================================================

function Util.evaluateColorFromBoolean(boolValue, colorIfTrue, colorIfFalse)
    local curve = rawget(_G, "C_CurveUtil")
    if curve and type(curve.EvaluateColorFromBoolean) == "function" then
        local ok, res = pcall(curve.EvaluateColorFromBoolean, boolValue, colorIfTrue, colorIfFalse)
        if ok and res ~= nil then
            return res
        end
    end
    if Util.isSecretValue and Util.isSecretValue(boolValue) then
        return colorIfTrue or colorIfFalse
    end
    if boolValue then
        return colorIfTrue
    else
        return colorIfFalse
    end
end

function Util.evaluateColorValueFromBoolean(boolValue, valIfTrue, valIfFalse)
    local curve = rawget(_G, "C_CurveUtil")
    if curve and type(curve.EvaluateColorValueFromBoolean) == "function" then
        local ok, res = pcall(curve.EvaluateColorValueFromBoolean, boolValue, valIfTrue, valIfFalse)
        if ok and res ~= nil then
            return res
        end
    end
    if Util.isSecretValue and Util.isSecretValue(boolValue) then
        return valIfTrue or valIfFalse
    end
    if boolValue then
        return valIfTrue
    else
        return valIfFalse
    end
end

