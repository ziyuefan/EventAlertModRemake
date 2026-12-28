--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: .AI/Tests/FlowValidationHarness
檔案: .AI\Tests\FlowValidationHarness.lua

理念:
- 在 Lua 5.1 離線環境直接載入正式模組，執行與實機相同的流程案例。
- 使用最小 WoW API mock 驗證 EventRouter、Scheduler、SavedVariables 與報告閉環。

責任:
- 建立 deterministic 時間與 Frame mock。
- 執行指定 suite、推進 Scheduler、輸出 JSON 並以 exit code 表示結果。

邊界:
- 本檔不列入 EventAlertMod.toc，不得宣稱 Mock 等於 Retail/PTR 實機驗證。
- 不連網、不讀 WTF、不載入 LegacyReference。
]]
local suite = "all"
local outputPath = nil

local index = 1
while index <= #arg do
    if arg[index] == "--suite" then
        suite = arg[index + 1] or suite
        index = index + 2
    elseif arg[index] == "--output" then
        outputPath = arg[index + 1]
        index = index + 2
    else
        index = index + 1
    end
end

if not outputPath then
    io.stderr:write("Missing --output <path>\n")
    os.exit(2)
end

local currentTime = 100
local createdFrames = {}

local function noOperation()
end

local frameMethods = {}

function frameMethods:SetScript(name, callback)
    self.scripts[name] = callback
end

function frameMethods:GetScript(name)
    return self.scripts[name]
end

function frameMethods:RegisterEvent(event)
    self.events[event] = true
end

function frameMethods:UnregisterEvent(event)
    self.events[event] = nil
end

function frameMethods:Hide()
    self.shown = false
end

function frameMethods:Show()
    self.shown = true
end

function frameMethods:IsShown()
    return self.shown == true
end

function frameMethods:ClearAllPoints()
    self.points = {}
end

function frameMethods:SetPoint(point, relativeTo, relativePoint, x, y)
    self.points = (type(self.points) == "table") and self.points or {}
    self.points[#self.points + 1] = {
        point = point or "CENTER",
        relativeTo = relativeTo,
        relativePoint = relativePoint or point or "CENTER",
        x = x or 0,
        y = y or 0,
    }
end

function frameMethods:SetAllPoints(relativeTo)
    self.points = (type(self.points) == "table") and self.points or {}
    self.points[1] = {
        point = "TOPLEFT",
        relativeTo = relativeTo,
        relativePoint = "TOPLEFT",
        x = 0,
        y = 0,
    }
end

function frameMethods:GetNumPoints()
    return (type(self.points) == "table") and #self.points or 0
end

function frameMethods:GetPoint(index)
    index = index or 1
    local p = (type(self.points) == "table") and self.points[index] or nil
    if p then
        return p.point, p.relativeTo, p.relativePoint, p.x, p.y
    end
    return nil
end

function frameMethods:GetCenter()
    if self._customCenterX and self._customCenterY then
        return self._customCenterX, self._customCenterY
    end
    return 500, 400
end

function frameMethods:StopMovingOrSizing()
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

function frameMethods:SetAlpha(value)
    self.alpha = value
end

function frameMethods:GetAlpha()
    return self.alpha or 1.0
end

function frameMethods:CreateFontString()
    local fontString = {
        ClearText = noOperation,
    }
    setmetatable(fontString, {
        __index = function(_, key)
            return frameMethods[key] or noOperation
        end,
    })
    return fontString
end

function frameMethods:CreateTexture()
    local texture = {}
    setmetatable(texture, {
        __index = function(_, key)
            return frameMethods[key] or noOperation
        end,
    })
    return texture
end

function frameMethods:CreateAnimationGroup()
    local group = {
        CreateAnimation = function()
            local anim = {}
            setmetatable(anim, {
                __index = function(_, key)
                    return frameMethods[key] or noOperation
                end,
            })
            return anim
        end,
    }
    setmetatable(group, {
        __index = function(_, key)
            return frameMethods[key] or noOperation
        end,
    })
    return group
end

local function createFrame()
    local frame = {
        scripts = {},
        events = {},
        shown = false,
    }
    setmetatable(frame, {
        __index = function(_, key)
            return frameMethods[key] or noOperation
        end,
    })
    createdFrames[#createdFrames + 1] = frame
    return frame
end

CreateFrame = createFrame
GetTime = function()
    return currentTime
end
InCombatLockdown = function()
    return false
end
GetFramerate = function()
    return 120
end
GetBuildInfo = function()
    return "12.0.7", "mock-build", "2026-06-21", 120007
end
GetLocale = function()
    return "enUS"
end
UnitClass = function()
    return "Mage", "MAGE", 8
end
UnitGUID = function()
    return "Player-Mock"
end
UnitExists = function()
    return true
end
UnitIsUnit = function(left, right)
    return left == right
end
UnitPower = function()
    return 0
end
debugprofilestop = function()
    return currentTime * 1000
end
canaccesstable = function(value)
    return type(value) == "table"
end
canaccessvalue = function()
    return true
end
issecretvalue = function()
    return false
end
issecrettable = function()
    return false
end
hasanysecretvalues = function()
    return false
end
wipe = function(value)
    for key in pairs(value) do
        value[key] = nil
    end
    return value
end

table.create = table.create or function()
    return {}
end
table.freeze = table.freeze or function(value)
    return value
end
table.isfrozen = table.isfrozen or function()
    return false
end

Enum = {
    PowerType = {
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
    },
    LuaCurveType = {
        Linear = 0,
        Step = 1,
        Cosine = 2,
        Cubic = 3,
    },
    DurationTextBindingProperty = {
        RemainingDuration = 0,
        RemainingPercent = 1,
        ElapsedDuration = 2,
        ElapsedPercent = 3,
        TotalDuration = 4,
    },
    StatusBarRenderMode = {
        Linear = 0,
        Radial = 1,
    },
    StatusBarFillStyle = {
        Standard = 0,
        Center = 1,
        Reverse = 2,
    },
    UnitAuraSortRule = {
        Unsorted = 0,
        Default = 1,
        BigDefensive = 2,
        Expiration = 3,
        ExpirationOnly = 4,
        Name = 5,
    },
    UnitAuraSortDirection = {
        Normal = 0,
        Reverse = 1,
    },
    CustomAuraButtonDispelTypeStealableFilter = {
        Stealable = 1,
        NotStealable = 2,
    },
    SpellBookSpellBank = {
        Player = 0,
        Pet = 1,
    },
    SpellBookItemType = {
        None = 0,
        Spell = 1,
        FutureSpell = 2,
        PetAction = 3,
        Flyout = 4,
    },
    ItemQuality = {
        Poor = 0,
        Common = 1,
        Uncommon = 2,
        Rare = 3,
        Epic = 4,
        Legendary = 5,
        Artifact = 6,
        Heirloom = 7,
        WowToken = 8,
    },
    CooldownViewerCategory = {
        Essential = 0,
        Utility = 1,
        TrackedBuff = 2,
        TrackedBar = 3,
        GroupBuff = 4,
        SpecAgnosticEssential = 5,
    },
}

C_Spell = {
    GetSpellCooldown = noOperation,
    GetSpellCharges = noOperation,
    GetSpellInfo = noOperation,
}
C_Item = {
    GetItemCooldown = noOperation,
}
GetInventoryItemCooldown = GetInventoryItemCooldown or function(unit, slot) return 0, 0, 1 end
GetInventoryItemID = GetInventoryItemID or function(unit, slot) return nil end
GetInventoryItemTexture = GetInventoryItemTexture or function(unit, slot) return nil end
GetInventoryItemLink = GetInventoryItemLink or function(unit, slot) return nil end
C_UnitAuras = {
    GetAuraDataByIndex = noOperation,
    GetAuraDataByAuraInstanceID = noOperation,
}
C_TooltipInfo = {}
C_DurationUtil = {}
C_UIFileAsset = {}
C_AddOns = {}
C_Secrets = {}
C_CurveUtil = {}
UIParent = createFrame()
UISpecialFrames = {}

local flowMock = nil
if suite == "aura121" or suite == "boundary" or suite == "all" then
    flowMock = dofile(".AI/Tests/Mocks/WoW121AuraMock.lua")
    flowMock.install(120100)
end

local EAM = {
    FlowTestEnvironment = "offline-mock",
    FlowTestMock = flowMock,
    FlowTestAdvanceTime = function(delta)
        if type(delta) == "number" then
            currentTime = currentTime + delta
        end
        return currentTime
    end,
}

local function loadModule(path)
    local chunk, errorMessage = loadfile(path)
    if not chunk then
        error(errorMessage)
    end
    return chunk("EventAlertMod", EAM)
end

loadModule("EventAlertMod/Core/Env.lua")
EAM.FlowTestEnvironment = "offline-mock"
loadModule("EventAlertMod/Core/Util.lua")
loadModule("EventAlertMod/Core/Constants.lua")
loadModule("EventAlertMod/Data/PlayerResourceCatalog.lua")
loadModule("EventAlertMod/Data/Forever/ForeverCatalog.lua")
loadModule("EventAlertMod/Data/SpellHeuristics.lua")
loadModule("EventAlertMod/Core/DurationAdapter.lua")
loadModule("EventAlertMod/Core/EventRouter.lua")
loadModule("EventAlertMod/Core/Scheduler.lua")
loadModule("EventAlertMod/Core/SavedVariables.lua")
loadModule("EventAlertMod/Core/ModuleController.lua")
loadModule("EventAlertMod/Core/ProfileCodec.lua")
loadModule("EventAlertMod/Core/Performance.lua")
loadModule("EventAlertMod/Locale/Common.lua")
loadModule("EventAlertMod/Locale/enUS.lua")
loadModule("EventAlertMod/Locale/zhTW.lua")
loadModule("EventAlertMod/Locale/zhCN.lua")
loadModule("EventAlertMod/Locale/koKR.lua")
loadModule("EventAlertMod/Locale/ruRU.lua")
loadModule("EventAlertMod/Debug/ValidationEnvironment.lua")
EAM.Modules.SavedVariables.initialize()
EAM.Modules.ModuleController.initialize()
loadModule("EventAlertMod/Data/SpellArray.lua")
EAM.Modules.Main = {
    initialized = true,
}
loadModule("EventAlertMod/UI/Theme.lua")
loadModule("EventAlertMod/UI/ContextMenu.lua")
loadModule("EventAlertMod/UI/ContextMenuBuilders.lua")
loadModule("EventAlertMod/UI/ColorPickerHelper.lua")
loadModule("EventAlertMod/UI/TooltipMonitorMenu.lua")
loadModule("EventAlertMod/Services/SpellInfoService.lua")
loadModule("EventAlertMod/Services/SpellRankService.lua")
loadModule("EventAlertMod/Services/LegacyDiscoveryService.lua")
loadModule("EventAlertMod/Services/AuraCapabilityService.lua")
loadModule("EventAlertMod/Managers/AuraRuleCompiler.lua")
loadModule("EventAlertMod/Managers/AlertManager.lua")
loadModule("EventAlertMod/UI/TextPlacement.lua")
loadModule("EventAlertMod/UI/AlertBorderStyles.lua")
loadModule("EventAlertMod/UI/IconPool.lua")
loadModule("EventAlertMod/UI/NativeAuraRenderer.lua")
loadModule("EventAlertMod/UI/Renderer.lua")
loadModule("EventAlertMod/UI/PowerRenderer.lua")
loadModule("EventAlertMod/Services/AuraSoundService.lua")
loadModule("EventAlertMod/Services/AuraService.lua")
loadModule("EventAlertMod/Services/AuraContainerService.lua")
loadModule("EventAlertMod/Services/CooldownService.lua")
loadModule("EventAlertMod/Services/ItemCooldownService.lua")
loadModule("EventAlertMod/Services/GroundEffectService.lua")
loadModule("EventAlertMod/Services/TotemService.lua")
loadModule("EventAlertMod/Services/WeaponEnchantService.lua")
loadModule("EventAlertMod/Services/StanceService.lua")
loadModule("EventAlertMod/Services/ExecuteAlertService.lua")
loadModule("EventAlertMod/Services/GroupCapAuraService.lua")
loadModule("EventAlertMod/Services/SynergyFocusService.lua")
loadModule("EventAlertMod/Services/PlayerResourceCapability.lua")
loadModule("EventAlertMod/Services/PlayerResourceService.lua")
loadModule("EventAlertMod/Services/ClassPowerService.lua")
loadModule("EventAlertMod/Services/TooltipMonitorService.lua")
loadModule("EventAlertMod/UI/AboutPanel.lua")
loadModule("EventAlertMod/UI/ModulePanel.lua")
loadModule("EventAlertMod/UI/PlayerResourcePanel.lua")
loadModule("EventAlertMod/UI/PreviewPanel.lua")
loadModule("EventAlertMod/UI/ProfileCodecPanel.lua")
loadModule("EventAlertMod/UI/SynergyFocusPanel.lua")
loadModule("EventAlertMod/UI/GroupCapAuraPanel.lua")
loadModule("EventAlertMod/UI/InvalidAlertCleanup.lua")
loadModule("EventAlertMod/UI/Options.lua")
loadModule("EventAlertMod/UI/ShowcaseStudio.lua")
if flowMock then
    local notifyConfigChanged = EAM.UI.Options.notifyConfigChanged
    EAM.UI.Options.notifyConfigChanged = function(...)
        flowMock.recordConfigNotification()
        return notifyConfigChanged(...)
    end
end
EAM.UI.TooltipMonitorMenu.initialize()
EAM.UI.Renderer.initialize()
EAM.UI.PowerRenderer.initialize()
EAM.Services.LegacyDiscoveryService.initialize()
EAM.Services.AuraCapabilityService.initialize()
EAM.Services.AuraService.initialize()
EAM.Services.AuraContainerService.initialize()
EAM.Services.TooltipMonitorService.initialize()
EAM.Services.StanceService.initialize()
EAM.Services.ExecuteAlertService.initialize()
EAM.Services.GroupCapAuraService.initialize()
EAM.Services.SynergyFocusService.initialize()
loadModule("EventAlertMod/Debug/RuntimeProbe.lua")
loadModule("EventAlertMod/Debug/CooldownTrace.lua")
loadModule("EventAlertMod/Debug/FlowTestRunner.lua")
loadModule("EventAlertMod/Debug/PlayerResourceProbe.lua")
loadModule("EventAlertMod/Debug/UnitPowerCapabilityProbe.lua")
loadModule("EventAlertMod/Debug/SVGCapabilityProbe.lua")
loadModule("EventAlertMod/Debug/LiveTestSession.lua")

local completedReport = nil
local completedJSON = nil
local started, reason = EAM.Debug.FlowTestRunner.runSuite(suite, function(report, reportJSON)
    completedReport = report
    completedJSON = reportJSON
end)

if not started then
    io.stderr:write("Flow suite did not start: " .. tostring(reason) .. "\n")
    os.exit(3)
end

local scheduler = EAM.Modules.Scheduler
local iterations = 0
while scheduler.count > 0 and iterations < 20 do
    iterations = iterations + 1
    currentTime = currentTime + 0.05
    local onUpdate = scheduler.frame and scheduler.frame:GetScript("OnUpdate")
    if onUpdate then
        onUpdate()
    else
        break
    end
end

if not completedReport or not completedJSON then
    io.stderr:write("Flow suite did not complete\n")
    os.exit(4)
end

local output, openError = io.open(outputPath, "wb")
if not output then
    io.stderr:write("Cannot write report: " .. tostring(openError) .. "\n")
    os.exit(5)
end
output:write(completedJSON)
output:write("\n")
output:close()

local summary = completedReport.summary or {}
io.write(string.format(
    "FLOW_VALIDATION suite=%s total=%d passed=%d failed=%d skipped=%d pending=%d output=%s\n",
    tostring(suite),
    summary.total or 0,
    summary.passed or 0,
    summary.failed or 0,
    summary.skipped or 0,
    summary.pending or 0,
    outputPath
))

if completedReport.status ~= "pass"
    or (summary.failed or 0) > 0
    or (summary.skipped or 0) > 0
    or (summary.pending or 0) > 0
    or #(completedReport.boundaryWarnings or {}) > 0
then
    os.exit(1)
end
