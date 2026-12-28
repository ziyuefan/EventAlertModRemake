--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/Options
檔案: UI\Options.lua

理念:
- 保留 EAM 經典簡潔設定體驗，不使用 any XML 模板，100% Pure Lua 實作。
- 提供主設定面版、開闊且不重疊的圖示位置與滑桿面板、滾動法術清單、法術條件彈出視窗。
- 提供固定英文名稱的 Auto Detect 與可保存的多語系下拉選單；選擇後原地刷新 EAM 自有 UI。
- 專注於 profile 資料的讀寫，不直接承擔戰鬥中 alert 狀態的管理與渲染。

責任:
- 建立主設定 frame、滑桿與能量設定 panel、ScrollBox 滾動法術清單、法術條件 sub-frame。
- 讀取與寫入 EAM.db.config 與 EAM.db.alerts，並在變更時呼叫對應 Service 的刷新 API。
- 將語系選擇寫入 SavedVariables，透過穩定 EAM.L identity 與文字綁定立即刷新既有 UI。
- 戰鬥中防 taint 安全保護：戰鬥中限制開啟與 UI 的重構，於 PLAYER_REGEN_ENABLED 時安全延遲載入。
- 將物品冷卻監控獨立為單獨的第 5 個 UI 設定分類，行與列進行了無縫重塑與防重疊調整。

資料所有權:
- 擁有所有設定 UI 的 frame 與 widgets 生命週期與 state。

可變狀態:
- 讀寫 `EAM.db.config` 的 checkbox、slider 與 class powers 狀態。
- 讀寫 `EAM.db.alerts` 裡各類別提醒的 spellID 與 itemID 項目。

邊界:
- 整合 12.x C_Spell 與 C_Item API。
- 在技能/物品冷卻設定條件下隱藏 Value 1~4 光環細部數值勾選。
- 排版進行了大範圍重塑，Sliders 與文字標籤擁有充足的縱向間距，100% 告別擁擠。
- 支援 12 種經典 EAM 聲音與 FileDataID、自訂 ShaolinFootball MP3 音樂 PATH，極致簡潔播放！

]]
local _, EAM = ...

local Options = {
    frame = nil,
    posFrame = nil,
    listFrame = nil,
    condFrame = nil,
    soundDropdown = nil,
    languageDropdown = nil,
    languageMenu = nil,
    themeDropdown = nil,
    themeMenu = nil,
    fontDropdown = nil,
    fontMenu = nil,
    chargeBarDropdown = nil,
    chargeBarMenu = nil,
    chargeBarOptions = nil,
    specDropdown = nil,
    columnsSlider = nil,
    columnsValText = nil,
    currentSpecFilterName = nil,
    addEditBox = nil,
    batchFrame = nil,
    batchScrollFrame = nil,
    batchEditBox = nil,
    batchStatusText = nil,
    batchCategory = nil,
    currentCategory = 1,
    pendingOpen = false,
    currentEditingAlert = nil,
}
EAM.UI.Options = Options

local api = EAM.API
local function isCombatLocked()
    return (api.InCombatLockdown and api.InCombatLockdown() == true)
        or (_G.InCombatLockdown and _G.InCombatLockdown() == true)
        or false
end
local Theme = EAM.Theme
local Locale = EAM.Locale
local Util = EAM.Util
local mathFloor = math.floor
local foldCase = (Util and Util.foldCase) or string.lower
Options.foldCase = foldCase

local COOLDOWN_BEHAVIOR_OPTIONS = {
    {
        field = "cooldownRemoveAura",
        labelKey = "EAM_OPT_COND_CD_REMOVE",
        labelFallback = "完成後移除",
    },
    {
        field = "showSCDOutsideCombat",
        labelKey = "EAM_OPT_COND_CD_OUTSIDE",
        labelFallback = "非戰鬥顯示",
    },
    {
        field = "glowSCDWhenUsable",
        labelKey = "EAM_OPT_COND_CD_GLOW",
        labelFallback = "可用時高亮",
    },
    {
        field = "cooldownPreRender",
        labelKey = "EAM_OPT_PRERENDER_PLACEHOLDER",
        labelFallback = "預渲染佔位",
    },
}

local INVENTORY_SLOTS = {
    { id = 1, token = "HEAD", labelKey = "INVTYPE_HEAD", defaultName = "頭部 (Head)" },
    { id = 2, token = "NECK", labelKey = "INVTYPE_NECK", defaultName = "頸部 (Neck)" },
    { id = 3, token = "SHOULDER", labelKey = "INVTYPE_SHOULDER", defaultName = "肩部 (Shoulders)" },
    { id = 4, token = "BODY", labelKey = "INVTYPE_BODY", defaultName = "襯衣 (Shirt)" },
    { id = 5, token = "CHEST", labelKey = "INVTYPE_CHEST", defaultName = "胸部 (Chest)" },
    { id = 6, token = "WAIST", labelKey = "INVTYPE_WAIST", defaultName = "腰帶 (Waist)" },
    { id = 7, token = "LEGS", labelKey = "INVTYPE_LEGS", defaultName = "腿部 (Legs)" },
    { id = 8, token = "FEET", labelKey = "INVTYPE_FEET", defaultName = "腳部 (Feet)" },
    { id = 9, token = "WRIST", labelKey = "INVTYPE_WRIST", defaultName = "手腕 (Wrist)" },
    { id = 10, token = "HAND", labelKey = "INVTYPE_HAND", defaultName = "手套 (Hands)" },
    { id = 11, token = "FINGER1", labelKey = "INVTYPE_FINGER", defaultName = "手指 1 (Finger 1)" },
    { id = 12, token = "FINGER2", labelKey = "INVTYPE_FINGER", defaultName = "手指 2 (Finger 2)" },
    { id = 13, token = "TRINKET1", labelKey = "INVTYPE_TRINKET", defaultName = "飾品 1 (Trinket 1)" },
    { id = 14, token = "TRINKET2", labelKey = "INVTYPE_TRINKET", defaultName = "飾品 2 (Trinket 2)" },
    { id = 15, token = "BACK", labelKey = "INVTYPE_CLOAK", defaultName = "背部/披風 (Back)" },
    { id = 16, token = "MAINHAND", labelKey = "INVTYPE_WEAPONMAINHAND", defaultName = "主手武器 (Main Hand)" },
    { id = 17, token = "OFFHAND", labelKey = "INVTYPE_WEAPONOFFHAND", defaultName = "副手裝備 (Off Hand)" },
    { id = 18, token = "RANGED", labelKey = "INVTYPE_RANGED", defaultName = "遠程 (Ranged)" },
    { id = 19, token = "TABARD", labelKey = "INVTYPE_TABARD", defaultName = "公會外袍 (Tabard)" },
}

local function getInventorySlotDef(slotID)
    slotID = tonumber(slotID)
    if not slotID then return nil end
    for index = 1, #INVENTORY_SLOTS do
        if INVENTORY_SLOTS[index].id == slotID then
            return INVENTORY_SLOTS[index]
        end
    end
    return nil
end

local function getInventorySlotDisplayName(slotID)
    local def = getInventorySlotDef(slotID)
    if not def then return string.format((EAM.L and EAM.L.EAM_SLOT_FORMAT) or "裝備欄位 %d", slotID) end
    local locName = def.labelKey and _G[def.labelKey]
    if not locName and EAM.L then
        locName = EAM.L[def.labelKey]
    end
    if locName then
        if def.id == 11 then return locName .. " 1" end
        if def.id == 12 then return locName .. " 2" end
        if def.id == 13 then return locName .. " 1" end
        if def.id == 14 then return locName .. " 2" end
        return locName
    end
    return def.defaultName
end

local function getEquippedSlotInfo(slotID)
    slotID = tonumber(slotID)
    if not slotID then return nil, nil, "Interface\\Icons\\INV_Misc_QuestionMark" end
    local getInvID = api.GetInventoryItemID or _G.GetInventoryItemID
    local getInvTex = api.GetInventoryItemTexture or _G.GetInventoryItemTexture
    local getInvLink = api.GetInventoryItemLink or _G.GetInventoryItemLink

    local eqID = getInvID and getInvID("player", slotID)
    local itemLink = getInvLink and getInvLink("player", slotID)
    if (not eqID or eqID == 0) and itemLink and api.C_Item and api.C_Item.GetItemInfoInstant then
        local instantID = api.C_Item.GetItemInfoInstant(itemLink)
        if instantID and instantID > 0 then
            eqID = instantID
        end
    end
    if (not eqID or eqID == 0) and _G.ItemLocation and _G.ItemLocation.CreateFromEquipmentSlot and api.C_Item and api.C_Item.GetItemID then
        local itemLoc = _G.ItemLocation:CreateFromEquipmentSlot(slotID)
        if itemLoc and api.C_Item.DoesItemExist and api.C_Item.DoesItemExist(itemLoc) then
            eqID = api.C_Item.GetItemID(itemLoc)
        end
    end

    local eqName = nil
    if eqID and eqID > 0 and api.C_Item then
        if api.C_Item.GetItemNameByID then
            eqName = api.C_Item.GetItemNameByID(eqID)
        end
        if not eqName and api.C_Item.GetItemInfo then
            eqName = api.C_Item.GetItemInfo(eqID)
        end
    end

    local eqTex = getInvTex and getInvTex("player", slotID)
    if not eqTex and eqID and eqID > 0 and api.C_Item and api.C_Item.GetItemIconByID then
        eqTex = api.C_Item.GetItemIconByID(eqID)
    end
    if not eqTex then
        eqTex = "Interface\\Icons\\INV_Misc_QuestionMark"
    end

    return eqID, eqName, eqTex
end

local function cooldownBehaviorStateLabel(value, isBinary)
    if isBinary then
        if value == true then
            return (EAM.L and EAM.L.EAM_OPT_COND_CD_OVERRIDE_ON) or "覆寫：開"
        else
            return (EAM.L and EAM.L.EAM_OPT_COND_CD_OVERRIDE_OFF) or "覆寫：關"
        end
    end
    if value == true then
        return (EAM.L and EAM.L.EAM_OPT_COND_CD_OVERRIDE_ON) or "覆寫：開"
    elseif value == false then
        return (EAM.L and EAM.L.EAM_OPT_COND_CD_OVERRIDE_OFF) or "覆寫：關"
    end
    return (EAM.L and EAM.L.EAM_OPT_COND_CD_GLOBAL) or "全域"
end

local function bindText(target, key, fallback)
    if Locale and type(Locale.bindText) == "function" then
        return Locale.bindText(target, key, fallback)
    end
    if target and type(target.SetText) == "function" then
        target:SetText((EAM.L and EAM.L[key]) or fallback or key)
        return true
    end
    return false
end

local function unbindText(target)
    if Locale and type(Locale.unbindText) == "function" then
        return Locale.unbindText(target)
    end
    return false
end

local function resolveText(value)
    if not value then return nil end
    if type(value) == "table" and value.eamLocaleKey then
        return (EAM.L and EAM.L[value.eamLocaleKey]) or value.fallback or value.eamLocaleKey
    end
    if type(value) == "string" and EAM.L and EAM.L[value] then
        return EAM.L[value]
    end
    return tostring(value)
end

local localizedMt = {
    __tostring = function(t)
        return resolveText(t) or ""
    end,
    __concat = function(a, b)
        return tostring(a) .. tostring(b)
    end,
}

local function localized(key, fallback)
    local obj = {
        eamLocaleKey = key,
        fallback = fallback,
    }
    return setmetatable(obj, localizedMt)
end

local function setWidgetText(target, value)
    if type(value) == "table" and type(value.eamLocaleKey) == "string" then
        return bindText(target, value.eamLocaleKey, value.fallback)
    end
    unbindText(target)
    if target and type(target.SetText) == "function" then
        target:SetText(value)
        return true
    end
    return false
end

local function setTooltip(widget, tooltipText, tooltipTitle)
    if not widget or not tooltipText then return end
    
    local origOnEnter = widget:GetScript("OnEnter")
    local origOnLeave = widget:GetScript("OnLeave")
    
    widget:SetScript("OnEnter", function(self, ...)
        if origOnEnter then origOnEnter(self, ...) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local title = resolveText(tooltipTitle)
        if title and title ~= "" then
            GameTooltip:AddLine(title, 0.95, 0.85, 0.4)
        end
        local desc = resolveText(tooltipText)
        if desc and desc ~= "" then
            GameTooltip:AddLine(desc, 1.0, 1.0, 1.0, true)
        end
        GameTooltip:Show()
    end)
    
    widget:SetScript("OnLeave", function(self, ...)
        if origOnLeave then origOnLeave(self, ...) end
        GameTooltip:Hide()
    end)
end
EAM.UI.setTooltip = setTooltip

local MINIMAP_FALLBACK_TEXTURE = "Interface\\Icons\\Trade_Engineering"

-- 12 種經典音效的 FileDataID 與自訂 PATH
local soundAssets = {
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

local soundNames = {
    "ShayBell",
    "FluteRun",
    "Netherwind",
    "PolyMorphCow",
    "RockBiter",
    "YarrrrImpact",
    "BrokenHeart",
    "MillhouseReady",
    "MillhousePyro",
    "SatyrePissed",
    "MortarTeamPissed",
    "ShaolinFootball",
}

local function isAuraSoundAvailable()
    local service = EAM.Services and EAM.Services.AuraCapabilityService
    local snapshot = service and service.getSnapshot and service.getSnapshot() or nil
    return snapshot ~= nil and snapshot.hasAuraSound == true and snapshot.hasAuraSoundEnum == true
end

local function createAuraSoundEntry(asset)
    if type(asset) == "number" then
        return { soundFileID = asset }
    end
    if type(asset) == "string" then
        return { soundFileName = asset }
    end
    return nil
end

function Options.buildAuraSoundConfig(soundName, added, applicationsIncreased, removed, throttleSeconds)
    if not added and not applicationsIncreased and not removed then
        return nil
    end
    local MediaService = EAM.Services and EAM.Services.MediaService
    local asset = (MediaService and MediaService.getSoundPath(soundName))
        or soundAssets[soundName]
        or soundAssets.ShayBell
    local sound = {}
    local throttle = nil
    if throttleSeconds ~= nil and tonumber(throttleSeconds) then
        throttle = math.max(0.05, math.min(5.0, tonumber(throttleSeconds)))
    elseif EAM.db and EAM.db.config and tonumber(EAM.db.config.audioThrottle) then
        throttle = math.max(0.05, math.min(5.0, tonumber(EAM.db.config.audioThrottle)))
    end
    if throttle then
        sound.throttleSeconds = throttle
    end
    if added then
        sound.added = createAuraSoundEntry(asset)
        if throttle then sound.added.throttleSeconds = throttle end
    end
    if applicationsIncreased then
        sound.applicationsIncreased = createAuraSoundEntry(asset)
        if throttle then sound.applicationsIncreased.throttleSeconds = throttle end
    end
    if removed then
        sound.removed = createAuraSoundEntry(asset)
        if throttle then sound.removed.throttleSeconds = throttle end
    end
    return sound
end

function Options.resolveAuraSoundName(sound)
    if type(sound) ~= "table" then
        return nil
    end
    local entry = sound.added or sound.applicationsIncreased or sound.removed
    if type(entry) ~= "table" then
        return nil
    end
    local asset = entry.soundFileID or entry.soundFileName
    local MediaService = EAM.Services and EAM.Services.MediaService
    if MediaService and MediaService.getMediaList then
        local soundList = MediaService.getMediaList("sound")
        for _, item in ipairs(soundList) do
            if item.path == asset or item.value == asset then
                return item.value
            end
        end
    end
    for index = 1, #soundNames do
        local soundName = soundNames[index]
        if soundAssets[soundName] == asset then
            return soundName
        end
    end
end
-- Texture:SetSVG 在 12.1 實機可接受呼叫但不保證繪製；小地圖固定使用經典齒輪避免空白或問號。
function Options.applyMinimapTexture(texture)
    if not texture or type(texture.SetTexture) ~= "function" then
        return "unavailable"
    end

    texture:SetTexture(MINIMAP_FALLBACK_TEXTURE)
    return "fallback"
end


-- Native Aura 結構只能在重建窗口套用；一般設定先標記待套用。
local function markAuraSettingsDirty(reason)
    local service = EAM.Services and EAM.Services.AuraContainerService
    if service and service.markSettingsDirty then
        service.markSettingsDirty(reason or "OPTIONS_CONFIG_CHANGED")
        return true
    end
    if service and service.requestRebuild then
        service.requestRebuild(reason or "OPTIONS_CONFIG_CHANGED")
        return true
    end
    return false
end

function Options.notifyConfigChanged(rebuildNative)
    if rebuildNative ~= false then
        markAuraSettingsDirty("OPTIONS_CONFIG_CHANGED")
        if Options.refreshAuraBackendStatus then
            Options.refreshAuraBackendStatus()
        end
    end
    if EAM.Services.AuraService and EAM.Services.AuraService.refreshAll then
        EAM.Services.AuraService.refreshAll("OPTIONS_CONFIG_CHANGED")
    end
    if EAM.Services.CooldownService and EAM.Services.CooldownService.refreshAll then
        EAM.Services.CooldownService.refreshAll("OPTIONS_CONFIG_CHANGED")
    end
    if EAM.Services.ItemCooldownService and EAM.Services.ItemCooldownService.refreshAll then
        EAM.Services.ItemCooldownService.refreshAll("OPTIONS_CONFIG_CHANGED")
    end
    if EAM.Services.GroundEffectService and EAM.Services.GroundEffectService.refreshAll then
        EAM.Services.GroundEffectService.refreshAll("OPTIONS_CONFIG_CHANGED")
    end
    -- 立即更新 UI 版面配置
    if EAM.UI.Renderer and EAM.UI.Renderer.requestLayout then
        EAM.UI.Renderer.requestLayout()
    end
    if EAM.UI.Renderer and EAM.UI.Renderer.applyCooldownStyle then
        EAM.UI.Renderer.applyCooldownStyle()
    end
    if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
        EAM.UI.Renderer.refreshPreviewLayout()
    end
    if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.refresh then
        EAM.UI.PreviewPanel.refresh()
    end
end

local function triggerSafeRebuild(reason)
    local inCombat = EAM.API and EAM.API.InCombatLockdown and EAM.API.InCombatLockdown()
    if not inCombat then
        local containerService = EAM.Services and EAM.Services.AuraContainerService
        if containerService and containerService.requestRebuild then
            containerService.requestRebuild(reason or "OPTIONS_UI_MUTATION")
        end
    end
    Options.refreshAuraBackendStatus()
end

function Options.notifyTextLayoutChanged(reapplyNative)
    if EAM.UI.Renderer and EAM.UI.Renderer.applyTextLayout then
        EAM.UI.Renderer.applyTextLayout()
    end
    if EAM.UI.NativeAuraRenderer and EAM.UI.NativeAuraRenderer.updateButtonFonts then
        EAM.UI.NativeAuraRenderer.updateButtonFonts()
    end
    if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
        EAM.UI.Renderer.refreshPreviewLayout()
    end
    if EAM.Services and EAM.Services.AuraService and EAM.Services.AuraService.refreshAll then
        EAM.Services.AuraService.refreshAll("OPTIONS_TEXT_LAYOUT_CHANGED")
    end
    if EAM.Services and EAM.Services.CooldownService and EAM.Services.CooldownService.refreshAll then
        EAM.Services.CooldownService.refreshAll("OPTIONS_TEXT_LAYOUT_CHANGED")
    end
    if EAM.Services and EAM.Services.ItemCooldownService and EAM.Services.ItemCooldownService.refreshAll then
        EAM.Services.ItemCooldownService.refreshAll("OPTIONS_TEXT_LAYOUT_CHANGED")
    end
    if EAM.Services and EAM.Services.PlayerResourceService then
        local prs = EAM.Services.PlayerResourceService
        if prs.refreshVisualState then
            prs.refreshVisualState("OPTIONS_TEXT_LAYOUT_CHANGED")
        elseif prs.refreshActiveResources then
            prs.refreshActiveResources("OPTIONS_TEXT_LAYOUT_CHANGED")
        end
    end
    if EAM.Services and EAM.Services.PlayerStatService then
        local pss = EAM.Services.PlayerStatService
        if pss.update then
            pss.update()
        elseif pss.updateDisplay then
            pss.updateDisplay()
        end
    end
    if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.refresh then
        EAM.UI.PreviewPanel.refresh()
    end
    if reapplyNative then
        markAuraSettingsDirty("OPTIONS_NATIVE_TEXT_LAYOUT_CHANGED")
        Options.refreshAuraBackendStatus()
    end
end

local function notifyGroundEffectConfigChanged()
    local service = EAM.Services.GroundEffectService
    if service and service.onConfigChanged then
        service.onConfigChanged()
    end
end

local function notifyAuraSoundChanged()
    local router = EAM.Modules and EAM.Modules.EventRouter
    if router and router.fire then
        local revision = EAM.db and EAM.db.revision or 0
        router.fire("EAM_AURA_SOUND_CHANGED", revision)
        return true
    end
    return false
end

function Options.refreshLanguageDropdown()
    if not Options.languageDropdown then
        return
    end

    local locale = EAM.Locale
    local selection = locale and locale.getSelection and locale.getSelection() or "auto"
    local label = locale and locale.getOptionLabel and locale.getOptionLabel(selection) or "Auto Detect"
    Options.languageDropdown:SetText((EAM.L.EAM_OPT_LANGUAGE_PREFIX or "Language: ") .. label)
end

function Options.refreshThemeDropdown()
    if not Options.themeDropdown then
        return
    end
    local theme = EAM.Theme
    local selection = theme and theme.getSelection and theme.getSelection() or "eam"
    local label = theme and theme.getOptionLabel and theme.getOptionLabel(selection) or "EAM"
    Options.themeDropdown:SetText((EAM.L.EAM_OPT_THEME_PREFIX or "Theme: ") .. label)
end

function Options.refreshFontDropdown()
    if not Options.fontDropdown then
        return
    end
    local config = EAM.db and EAM.db.config or nil
    local textPlacement = EAM.UI and EAM.UI.TextPlacement
    local family = textPlacement and textPlacement.getFontFamily and textPlacement.getFontFamily(config)
        or (config and config.fontFamily)
        or "STANDARD"
    local label = family
    local MediaService = EAM.Services and EAM.Services.MediaService
    local mediaList = MediaService and MediaService.getMediaList("font")
    if mediaList then
        for _, item in ipairs(mediaList) do
            if item.value == family then
                label = item.text or item.value
                break
            end
        end
    else
        local options = EAM.Constants and EAM.Constants.FONT_FAMILY_OPTIONS or {}
        for index = 1, #options do
            local option = options[index]
            if option.value == family then
                label = (EAM.L and EAM.L[option.labelKey]) or option.labelKey or option.value
                break
            end
        end
    end
    Options.fontDropdown:SetText((EAM.L.EAM_OPT_FONT_PREFIX or "Font: ") .. label)
end

function Options.refreshChargeBarDropdown()
    if not Options.chargeBarDropdown or type(Options.chargeBarOptions) ~= "table" then
        return
    end
    local selection = EAM.db and EAM.db.config and EAM.db.config.chargeBarLayout or "BOTTOM"
    local label = selection
    for index = 1, #Options.chargeBarOptions do
        local option = Options.chargeBarOptions[index]
        if option.value == selection then
            label = (EAM.L and EAM.L[option.labelKey]) or option.fallback
            break
        end
    end
    setWidgetText(Options.chargeBarDropdown, label)
end

function Options.refreshAuraBackendStatus()
    if not Options.nativeAuraStatusLabel then
        return
    end
    local service = EAM.Services.AuraContainerService
    local status = service and service.getStatus and service.getStatus() or nil
    local backend = status and status.backend or EAM.Constants.AURA_BACKEND_UNSUPPORTED
    local suffix = ""
    if status and status.reloadRequired then
        suffix = " (/reload)"
    elseif status and status.settingsDirty then
        suffix = EAM.L.EAM_OPT_AURA_SETTINGS_DIRTY or "（待套用）"
    elseif status and status.pending then
        suffix = EAM.L.EAM_OPT_AURA_PENDING or "（等待脫戰）"
    end
    Options.nativeAuraStatusLabel:SetText(
        (EAM.L.EAM_OPT_AURA_BACKEND or "Aura 後端: ") .. tostring(backend) .. suffix
    )
end

function Options.refreshSoundDropdown()
    if not Options.soundDropdown then
        return
    end
    local soundName = EAM.db and EAM.db.config and EAM.db.config.soundName or "ShayBell"
    local label = soundName
    local MediaService = EAM.Services and EAM.Services.MediaService
    if MediaService and MediaService.getMediaList then
        local soundList = MediaService.getMediaList("sound")
        for _, item in ipairs(soundList) do
            if item.value == soundName then
                label = item.text or item.value
                break
            end
        end
    end
    Options.soundDropdown:SetText((EAM.L.EAM_OPT_SOUND_PREFIX or "音效: ") .. label)
end

function Options.refreshSpecDropdown()
    if not Options.specDropdown then
        return
    end
    local filterName
    if Options.currentSpecFilter == nil then
        filterName = EAM.L.EAM_OPT_FILTER_ALL_VAL or "全部法術"
    elseif Options.currentSpecFilter == 0 then
        filterName = EAM.L.EAM_OPT_FILTER_GENERAL or "通用技能/自訂"
    else
        filterName = Options.currentSpecFilterName or tostring(Options.currentSpecFilter)
    end
    Options.specDropdown:SetText((EAM.L.EAM_OPT_FILTER_PREFIX or "篩選: ") .. filterName)
end

function Options.refreshColumnsControl()
    if not Options.columnsSlider then
        return
    end
    local categoryFrameMap = {
        [1] = "selfAura",
        [2] = "selfAura",
        [3] = "targetAura",
        [4] = "spellCooldown",
        [5] = "itemCooldown",
        [6] = "groundEffect",
    }
    local frameName = categoryFrameMap[Options.currentCategory]
    if not frameName then
        Options.columnsSlider:Hide()
        return
    end

    Options.columnsSlider:Show()
    local dbFrames = EAM.db and EAM.db.layout and EAM.db.layout.frames
    local fConfig = dbFrames and dbFrames[frameName]
    local cols = fConfig and fConfig.columns or 8
    if type(cols) ~= "number" or cols < 1 then cols = 8 end
    if cols > 20 then cols = 20 end

    Options.columnsSlider.currentFrameName = frameName
    Options.columnsSlider.isRefreshing = true
    Options.columnsSlider:SetValue(cols)
    if Options.columnsValText then
        Options.columnsValText:SetText(tostring(mathFloor(cols)))
    end
    Options.columnsSlider.isRefreshing = false
end

function Options.refreshCooldownBehaviorControls()
    local cf = Options.condFrame
    if not cf or type(cf.cooldownBehaviorButtons) ~= "table" then
        return
    end
    for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
        local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
        local button = cf.cooldownBehaviorButtons[definition.field]
        if button then
            local label = (EAM.L and EAM.L[definition.labelKey]) or definition.labelFallback
            button:SetText(label .. ": " .. cooldownBehaviorStateLabel(button.eamValue, definition.isBinary))
        end
    end
end

local SELF_DEBUFF_MODE_ORDER = {
    "ALL",
    "TYPED_DISPEL",
    "PLAYER_DISPELLABLE",
    "BOSS_OR_PRIORITY",
    "OFF",
}

local function getSelfDebuffModeLabel(mode)
    if mode == "TYPED_DISPEL" then
        return localized("EAM_OPT_SELF_DEBUFF_MODE_TYPED_DISPEL", "魔法/詛咒/疾病/中毒")
    elseif mode == "PLAYER_DISPELLABLE" then
        return localized("EAM_OPT_SELF_DEBUFF_MODE_PLAYER_DISPEL", "僅自身可驅散")
    elseif mode == "BOSS_OR_PRIORITY" then
        return localized("EAM_OPT_SELF_DEBUFF_MODE_BOSS", "僅首領/重要減益")
    elseif mode == "OFF" then
        return localized("EAM_OPT_SELF_DEBUFF_MODE_OFF", "關閉")
    end
    return localized("EAM_OPT_SELF_DEBUFF_MODE_ALL", "全部減益")
end

local function auraPolarityStateLabel(value)
    if value == "HELPFUL" then
        return localized("EAM_OPT_COND_AURA_POLARITY_BUFF", "增益 (Buff)")
    elseif value == "HARMFUL" then
        return localized("EAM_OPT_COND_AURA_POLARITY_DEBUFF", "減益 (Debuff)")
    end
    return localized("EAM_OPT_COND_AURA_POLARITY_AUTO", "預設")
end

function Options.refreshSelfDebuffControls()
    local btn = Options.selfDebuffModeBtn
    if not btn then
        return
    end
    local mode = (EAM.db and EAM.db.config and EAM.db.config.selfDebuffGroupMode) or "ALL"
    local prefix = localized("EAM_OPT_SELF_DEBUFF_MODE_PREFIX", "自身減益預渲染: ")
    btn:SetText(prefix .. getSelfDebuffModeLabel(mode))
end

function Options.refreshAuraBehaviorControls()
    local condFrame = Options.condFrame
    if not condFrame then
        return
    end
    if condFrame.auraHideOutsideBtn then
        condFrame.auraHideOutsideBtn:SetText(((EAM.L and EAM.L.EAM_OPT_COND_AURA_HIDE_OUTSIDE) or "脫戰後消失") .. ": " .. cooldownBehaviorStateLabel(condFrame.auraHideOutsideBtn.eamValue, false))
    end
    if condFrame.auraPolarityBtn then
        condFrame.auraPolarityBtn:SetText(((EAM.L and EAM.L.EAM_OPT_COND_AURA_POLARITY) or "光環極性") .. ": " .. auraPolarityStateLabel(condFrame.auraPolarityBtn.eamValue))
    end
    if condFrame.unitScopeBtn then
        local scopeVal = condFrame.unitScopeBtn.eamValue or "PLAYER_AND_PET"
        local scopeLabel
        if scopeVal == "PLAYER_ONLY" then
            scopeLabel = (EAM.L and EAM.L.EAM_UNIT_SCOPE_PLAYER) or "僅玩家"
        elseif scopeVal == "PET_ONLY" then
            scopeLabel = (EAM.L and EAM.L.EAM_UNIT_SCOPE_PET) or "僅寵物"
        else
            scopeLabel = (EAM.L and EAM.L.EAM_UNIT_SCOPE_BOTH) or "僅玩家及寵物"
        end
        condFrame.unitScopeBtn:SetText(((EAM.L and EAM.L.EAM_UNIT_SCOPE_LABEL) or "單位對象範圍") .. ": " .. scopeLabel)
    end
end

function Options.refreshItemTypeControls()
    local cf = Options.condFrame
    local data = Options.currentEditingAlert
    if not cf or not data then return end

    local isSlot = cf.selectedItemType == "SLOT"
    if isSlot then
        if cf.itemTypeSlotBtn and Theme and Theme.applyAccentToButton then
            Theme.applyAccentToButton(cf.itemTypeSlotBtn, true)
        end
        if cf.itemTypeItemBtn and Theme and Theme.applyAccentToButton then
            Theme.applyAccentToButton(cf.itemTypeItemBtn, false)
        end
        local slotID = cf.selectedSlotID or 13
        local slotName = getInventorySlotDisplayName(slotID)
        local equippedID, equippedName, equippedTex = getEquippedSlotInfo(slotID)

        cf.itemSlotDropdown:SetText(string.format("%d: %s", slotID, slotName))
        cf.itemSlotDropdown:Enable()
        cf.itemSlotDropdown:SetAlpha(1.0)

        cf.icon:SetTexture(cf.customIcon and (tonumber(cf.customIcon) or cf.customIcon) or equippedTex)
        if equippedName then
            cf.nameText:SetText(string.format("%s (%s)", slotName, equippedName))
        else
            cf.nameText:SetText(string.format("%s (%s)", slotName, (EAM.L and EAM.L.EAM_SLOT_EMPTY) or "未穿戴"))
        end
        cf.idText:SetText(string.format((EAM.L and EAM.L.EAM_SLOT_FORMAT) or "裝備欄位: %d (%s)", slotID, slotName))
    else
        if cf.itemTypeSlotBtn and Theme and Theme.applyAccentToButton then
            Theme.applyAccentToButton(cf.itemTypeSlotBtn, false)
        end
        if cf.itemTypeItemBtn and Theme and Theme.applyAccentToButton then
            Theme.applyAccentToButton(cf.itemTypeItemBtn, true)
        end
        cf.itemSlotDropdown:SetText((EAM.L and EAM.L.EAM_OPT_COND_TYPE_ITEM_SELECT) or "(物品模式)")
        cf.itemSlotDropdown:Disable()
        cf.itemSlotDropdown:SetAlpha(0.5)

        local itemID = data.itemID or 0
        local itemTex = C_Item.GetItemIconByID(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark"
        local itemName = C_Item.GetItemNameByID(itemID) or (((EAM.L and EAM.L.EAM_ITEM_PREFIX) or "物品 ") .. itemID)
        cf.icon:SetTexture(cf.customIcon and (tonumber(cf.customIcon) or cf.customIcon) or itemTex)
        cf.nameText:SetText(itemName)
        cf.idText:SetText(string.format((EAM.L and EAM.L.EAM_OPT_COND_ITEM_ID_FORMAT) or "Item ID: %d", itemID))
    end
end

function Options.refreshConditionsLocalizedText()
    local cf = Options.condFrame
    local data = Options.currentEditingAlert
    if not cf or not data then
        return
    end

    local id = data.itemID or data.spellID
    if data.slotID or (cf.selectedItemType == "SLOT") then
        local slotID = cf.selectedSlotID or data.slotID or 13
        local slotName = getInventorySlotDisplayName(slotID)
        cf.idText:SetText(string.format((EAM.L and EAM.L.EAM_SLOT_FORMAT) or "裝備欄位: %d (%s)", slotID, slotName))
    elseif data.kind == "itemCooldown" or (data.itemID and not data.spellID) then
        cf.idText:SetText(id and string.format((EAM.L and EAM.L.EAM_OPT_COND_ITEM_ID_FORMAT) or "Item ID: %d", id) or "")
    elseif data.spellID then
        cf.idText:SetText(string.format((EAM.L and EAM.L.EAM_OPT_COND_SPELL_ID_FORMAT) or "Spell ID: %d", data.spellID))
    else
        cf.idText:SetText("")
    end

    local auraSoundName = Options.resolveAuraSoundName(type(data.sound) == "table" and data.sound or nil)
        or (EAM.db and EAM.db.config and EAM.db.config.soundName)
        or "ShayBell"
    if cf.auraSoundDropdown then
        cf.auraSoundDropdown:SetText(((EAM.L and EAM.L.EAM_OPT_SOUND_PREFIX) or "Sound: ") .. auraSoundName)
    end
    Options.refreshCooldownBehaviorControls()
    if cf.selectedItemType then
        Options.refreshItemTypeControls()
    end
end


function Options.refreshPlayerResourceSummary()
    if not Options.playerResourceStatusLabel then
        return
    end
    local service = EAM.Services.PlayerResourceService
    local count = service and service.getTrackedResourceCount
        and service.getTrackedResourceCount()
        or 0
    if not EAM.Util.isSafeNonNegativeNumber(count) then
        count = 0
    end
    Options.playerResourceStatusLabel:SetText(
        string.format(
            EAM.L.EAM_RESOURCE_OPTIONS_STATUS or "目前追蹤 %d 種玩家資源。",
            count
        )
    )
end

function Options.refreshLocalizedText()
    Options.refreshSoundDropdown()
    Options.refreshLanguageDropdown()
    Options.refreshThemeDropdown()
    Options.refreshFontDropdown()
    Options.refreshChargeBarDropdown()
    Options.refreshAuraBackendStatus()
    if Options.refreshSelfDebuffControls then
        Options.refreshSelfDebuffControls()
    end
    Options.refreshPlayerResourceSummary()
    if Options.rebuildSpecMenu then
        Options.rebuildSpecMenu()
    end
    Options.refreshSpecDropdown()
    Options.refreshConditionsLocalizedText()
    if Options.refreshAuraBehaviorControls then
        Options.refreshAuraBehaviorControls()
    end
    Options.refreshList()
end

if Locale and type(Locale.registerRefresh) == "function" then
    Locale.registerRefresh(Options.refreshLocalizedText)
end

-- 取得指定類別對應的 alert list；player 自身與跨職業共用同一 SavedVariables list，由 catalogScope 分流。
function Options.getCategoryList(category)
    local saved = EAM.Modules.SavedVariables
    if not saved or not EAM.db then return {} end

    if category == 1 or category == 2 then
        return saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "player") or {}
    elseif category == 3 then
        return saved.getAlertList(EAM.Constants.ALERT_KIND_AURA, "target") or {}
    elseif category == 4 then
        return saved.getAlertList(EAM.Constants.ALERT_KIND_SPELL_COOLDOWN, "player") or {}
    elseif category == 5 then
        return saved.getAlertList(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) or {}
    elseif category == 6 then
        return saved.getAlertList("groundEffect") or {}
    end
    return {}
end

function Options.getCurrentCategoryList()
    return Options.getCategoryList(Options.currentCategory)
end
Options.currentSpecFilter = nil

local function getSpellSpec(spellID)
    if not spellID then return nil end
    local classToken = select(2, UnitClass("player"))
    if EAM.isForever and EAM.Data and EAM.Data.ForeverCatalog and type(EAM.Data.ForeverCatalog.GetDefaultAlerts) == "function" then
        local foreverAlerts = EAM.Data.ForeverCatalog.GetDefaultAlerts(classToken)
        for i = 1, #foreverAlerts do
            local sp = foreverAlerts[i]
            if sp and sp.id == spellID then
                return sp.spec or 0
            end
        end
        return nil
    end
    local classData = EAM.Data.SpellArray and EAM.Data.SpellArray[classToken]
    if not classData then return nil end

    if classData.general then
        for _, sp in ipairs(classData.general) do
            if sp.id == spellID then return 0 end
        end
    end

    for specIdx = 1, 4 do
        if classData[specIdx] then
            for _, sp in ipairs(classData[specIdx]) do
                if sp.id == spellID then return specIdx end
            end
        end
    end
    return nil
end

local function getSafeSpellInfo(spellID)
    if type(spellID) ~= "number" or spellID % 1 ~= 0 or spellID <= 0 then
        return nil
    end
    local service = EAM.Services and EAM.Services.SpellInfoService
    if not service or type(service.getSpellInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(service.getSpellInfo, spellID)
    if not ok
        or type(info) ~= "table"
        or info.factsSafe ~= true
        or type(info.name) ~= "string"
        or info.name == "" then
        return nil
    end
    return info
end

local function isExistingSpell(spellID)
    return getSafeSpellInfo(spellID) ~= nil
end

local function isCurrentClassSpell(spellID)
    if getSpellSpec(spellID) ~= nil then
        return true
    end
    local spellBook = api and api.C_SpellBook
    if not spellBook or type(spellBook.IsSpellInSpellBook) ~= "function" then
        return false
    end
    if api.InCombatLockdown and api.InCombatLockdown() then
        return false
    end
    local spellBank = api.SpellBookSpellBank and api.SpellBookSpellBank.Player
    local ok, result
    if spellBank ~= nil then
        ok, result = pcall(spellBook.IsSpellInSpellBook, spellID, spellBank, true)
    else
        ok, result = pcall(spellBook.IsSpellInSpellBook, spellID)
    end
    return ok
        and EAM.Util
        and EAM.Util.isSafeBoolean(result)
        and result == true
end

local function resolveAuraCatalogScope(alertOrSpellID)
    if type(alertOrSpellID) == "table" then
        local scope = alertOrSpellID.catalogScope
        if scope == EAM.Constants.AURA_CATALOG_SCOPE_SELF
            or scope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS then
            return scope
        end
        alertOrSpellID = alertOrSpellID.spellID
    end
    if isCurrentClassSpell(alertOrSpellID) then
        return EAM.Constants.AURA_CATALOG_SCOPE_SELF
    end
    return EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
end

local function alertMatchesCategory(alert, category)
    if category == 1 then
        return resolveAuraCatalogScope(alert) == EAM.Constants.AURA_CATALOG_SCOPE_SELF
    end
    if category == 2 then
        return resolveAuraCatalogScope(alert) == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
    end
    return category >= 3 and category <= 6
end

local function isAlertDisplayable(alert)
    if type(alert) ~= "table" then
        return false
    end
    if alert.slotID ~= nil then
        return type(alert.slotID) == "number" and alert.slotID % 1 == 0 and alert.slotID > 0 and alert.slotID <= 32
    end
    if alert.itemID ~= nil then
        return type(alert.itemID) == "number" and alert.itemID % 1 == 0 and alert.itemID > 0
    end
    if alert.spellID ~= nil then
        if alert.spellID == 19306 or alert.spellID == 19036 or alert.spellID == 343292 then
            return false
        end
        return type(alert.spellID) == "number" and alert.spellID % 1 == 0 and alert.spellID > 0
    end
    return false
end

local function migratePlayerAuraCatalogScopes(rawList)
    if type(rawList) ~= "table" then
        return false
    end
    local changed = false
    for _, alert in pairs(rawList) do
        if type(alert) == "table" and isExistingSpell(alert.spellID) then
            if alert.catalogScope == nil then
                local scope = resolveAuraCatalogScope(alert.spellID)
                alert.catalogScope = scope
                changed = true
                if scope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
                    and alert.fromPlayer ~= nil then
                    alert.fromPlayer = nil
                end
            end
        end
    end
    if changed then
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.commitAlertBatch then
            saved.commitAlertBatch(EAM.Constants.ALERT_KIND_AURA, true)
        end
        Options.notifyConfigChanged()
    end
    return changed
end

local function addAlertToCategory(category, id, deferCommit, force)
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    if not saved then
        return false, nil, "savedVariablesUnavailable"
    end
    id = tonumber(id)
    if type(id) ~= "number" or id % 1 ~= 0 or id <= 0 then
        return false, nil, "invalidID"
    end
    if category ~= 5 and not isExistingSpell(id) then
        return false, nil, "spellNotFound"
    end

    local options = deferCommit and { deferCommit = true } or {}
    local reclassified = false
    local ok, alertID, status
    if category == 1 then
        if type(saved.addAuraAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        local scope = (force == true) and EAM.Constants.AURA_CATALOG_SCOPE_SELF or resolveAuraCatalogScope(id)
        options.catalogScope = scope
        options.fromPlayer = false
        reclassified = (not force) and (scope == EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS)
        ok, alertID, status = saved.addAuraAlert("player", id, options)
    elseif category == 2 then
        if type(saved.addAuraAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        options.catalogScope = EAM.Constants.AURA_CATALOG_SCOPE_CROSS_CLASS
        options.fromPlayer = false
        ok, alertID, status = saved.addAuraAlert("player", id, options)
    elseif category == 3 then
        if type(saved.addAuraAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        options.catalogScope = resolveAuraCatalogScope(id)
        options.fromPlayer = false
        ok, alertID, status = saved.addAuraAlert("target", id, options)
    elseif category == 4 then
        if type(saved.addSpellCooldownAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        ok, alertID, status = saved.addSpellCooldownAlert(id, options)
    elseif category == 5 then
        if type(saved.addItemCooldownAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        ok, alertID, status = saved.addItemCooldownAlert(id, options)
    elseif category == 6 then
        if type(saved.addGroundEffectAlert) ~= "function" then
            return false, nil, "savedVariablesMethodUnavailable"
        end
        ok, alertID, status = saved.addGroundEffectAlert(id, options)
    else
        return false, nil, "invalidCategory"
    end
    return ok, alertID, status, reclassified
end

Options.addAlertToCategory = addAlertToCategory

local function isAlertSelected(alert)
    if not alert or not Options.selectedAlert then return false end
    if alert == Options.selectedAlert then return true end
    if alert.id and Options.selectedAlert.id and alert.id == Options.selectedAlert.id then
        return true
    end
    local idA = alert.spellID or alert.itemID
    local idB = Options.selectedAlert.spellID or Options.selectedAlert.itemID
    if idA and idB and idA == idB and (not alert.kind or not Options.selectedAlert.kind or alert.kind == Options.selectedAlert.kind) then
        return true
    end
    return false
end

Options.isAlertSelected = isAlertSelected

-- 刷新滾動列表
function Options.refreshList(selectedAlert, scrollToIdx)
    if not Options.listFrame or not Options.listFrame:IsShown() then return end
    
    local saved = EAM.Modules.SavedVariables
    if not saved then return end
    
    if selectedAlert ~= nil then
        Options.selectedAlert = selectedAlert
    end

    local listData = {}
    local rawList = Options.getCurrentCategoryList()
    
    if Options.currentCategory == 1 or Options.currentCategory == 2 then
        migratePlayerAuraCatalogScopes(rawList)
    end

    for _, alert in pairs(rawList) do
        if alertMatchesCategory(alert, Options.currentCategory) and isAlertDisplayable(alert) then
            local passSpec = true
            if Options.currentSpecFilter ~= nil then
                local specOfSpell = getSpellSpec(alert.spellID)
                if Options.currentSpecFilter == 0 then
                    passSpec = specOfSpell == 0 or specOfSpell == nil
                else
                    passSpec = specOfSpell == Options.currentSpecFilter
                end
            end
            if passSpec then
                listData[#listData + 1] = alert
            end
        end
    end
    table.sort(listData, function(a, b)
        local orderA = a.order or 9999
        local orderB = b.order or 9999
        if orderA ~= orderB then
            return orderA < orderB
        end
        local idA = a.spellID or a.itemID or 0
        local idB = b.spellID or b.itemID or 0
        return idA < idB
    end)
    
    local orderChanged = false
    local resolvedScrollIdx = scrollToIdx
    for idx = 1, #listData do
        local item = listData[idx]
        if item.order ~= idx then
            item.order = idx
            orderChanged = true
        end
        if isAlertSelected(item) then
            Options.selectedAlert = item
            if not resolvedScrollIdx then
                resolvedScrollIdx = idx
            end
        end
    end
    if orderChanged then
        if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
            EAM.Modules.SavedVariables.markRevisionChanged()
        end
        Options.notifyConfigChanged()
        if Options.currentCategory == 6 then
            notifyGroundEffectConfigChanged()
        end
    end

    local dataProvider = CreateDataProvider()
    for _, alert in ipairs(listData) do
        dataProvider:Insert(alert)
    end

    if Options.scrollBox then
        local retainScroll = (ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition) or true
        if Options.scrollBox.SetDataProvider then
            Options.scrollBox:SetDataProvider(dataProvider, retainScroll)
        end
        
        -- 強制原生 WowScrollBox 進行重新佈局與可見元件重繪，100% 解決新增刪除不即時更新的官方 BUG！
        if Options.scrollBox.FullUpdate then
            Options.scrollBox:FullUpdate()
        elseif Options.scrollBox.Rebuild then
            Options.scrollBox:Rebuild()
        end

        if resolvedScrollIdx and type(resolvedScrollIdx) == "number" then
            local alignMode = ScrollBoxConstants and (ScrollBoxConstants.AlignNearest or ScrollBoxConstants.AlignCenter) or 2
            if Options.scrollBox.ScrollToElementDataIndex then
                pcall(Options.scrollBox.ScrollToElementDataIndex, Options.scrollBox, resolvedScrollIdx, alignMode)
            elseif Options.scrollBox.ScrollToElementData and Options.selectedAlert then
                pcall(Options.scrollBox.ScrollToElementData, Options.scrollBox, Options.selectedAlert, alignMode)
            end
        end
    end
    if Options.refreshColumnsControl then
        Options.refreshColumnsControl()
    end
    if Options.refreshBottomControls then
        Options.refreshBottomControls()
    end
end

local function repositionAlertOrder(targetAlert, newOrder)
    if not targetAlert or type(newOrder) ~= "number" then return end
    local rawList = Options.getCurrentCategoryList()
    if not rawList then return end

    local listData = {}
    for _, alert in pairs(rawList) do
        if alertMatchesCategory(alert, Options.currentCategory) and isAlertDisplayable(alert) then
            listData[#listData + 1] = alert
        end
    end
    table.sort(listData, function(a, b)
        local orderA = a.order or 9999
        local orderB = b.order or 9999
        if orderA ~= orderB then return orderA < orderB end
        local idA = a.spellID or a.itemID or 0
        local idB = b.spellID or b.itemID or 0
        return idA < idB
    end)

    local targetIdx = nil
    for idx = 1, #listData do
        if listData[idx] == targetAlert or (listData[idx].id and listData[idx].id == targetAlert.id) then
            targetIdx = idx
            break
        end
    end
    if not targetIdx then return end

    local destIdx = math.floor(newOrder)
    if destIdx < 1 then destIdx = 1 end
    if destIdx > #listData then destIdx = #listData end

    if destIdx == targetIdx then
        for idx = 1, #listData do
            listData[idx].order = idx
        end
        Options.refreshList(targetAlert, destIdx)
        return
    end

    local item = table.remove(listData, targetIdx)
    table.insert(listData, destIdx, item)

    for idx = 1, #listData do
        listData[idx].order = idx
    end

    if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
        EAM.Modules.SavedVariables.markRevisionChanged()
    end
    Options.notifyConfigChanged()
    if Options.currentCategory == 6 then
        notifyGroundEffectConfigChanged()
    end
    Options.refreshList(item, destIdx)
end

local function moveAlertInCurrentList(targetAlert, delta)
    if not targetAlert then return end
    local rawList = Options.getCurrentCategoryList()
    if not rawList then return end
    
    local listData = {}
    for _, alert in pairs(rawList) do
        if alertMatchesCategory(alert, Options.currentCategory) and isAlertDisplayable(alert) then
            listData[#listData + 1] = alert
        end
    end
    table.sort(listData, function(a, b)
        local orderA = a.order or 9999
        local orderB = b.order or 9999
        if orderA ~= orderB then return orderA < orderB end
        local idA = a.spellID or a.itemID or 0
        local idB = b.spellID or b.itemID or 0
        return idA < idB
    end)
    
    local targetIdx = nil
    for idx = 1, #listData do
        if listData[idx] == targetAlert or (listData[idx].id and listData[idx].id == targetAlert.id) then
            targetIdx = idx
            break
        end
    end
    if not targetIdx then return end
    
    local destIdx = targetIdx + delta
    if destIdx < 1 or destIdx > #listData then return end
    
    local item = table.remove(listData, targetIdx)
    table.insert(listData, destIdx, item)
    
    for idx = 1, #listData do
        listData[idx].order = idx
    end
    
    if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
        EAM.Modules.SavedVariables.markRevisionChanged()
    end
    Options.notifyConfigChanged()
    if Options.currentCategory == 6 then
        notifyGroundEffectConfigChanged()
    end
    Options.refreshList(item, destIdx)
end

local function swapAlertsInCurrentList(alertA, alertB)
    if not alertA or not alertB or alertA == alertB then return end
    local rawList = Options.getCurrentCategoryList()
    if not rawList then return end
    
    local listData = {}
    for _, alert in pairs(rawList) do
        if alertMatchesCategory(alert, Options.currentCategory) and isAlertDisplayable(alert) then
            listData[#listData + 1] = alert
        end
    end
    table.sort(listData, function(a, b)
        local orderA = a.order or 9999
        local orderB = b.order or 9999
        if orderA ~= orderB then return orderA < orderB end
        local idA = a.spellID or a.itemID or 0
        local idB = b.spellID or b.itemID or 0
        return idA < idB
    end)
    
    local idxA, idxB
    for idx = 1, #listData do
        if listData[idx] == alertA or (listData[idx].id and listData[idx].id == alertA.id) then
            idxA = idx
        end
        if listData[idx] == alertB or (listData[idx].id and listData[idx].id == alertB.id) then
            idxB = idx
        end
    end
    if not idxA or not idxB then return end
    
    local item = table.remove(listData, idxA)
    table.insert(listData, idxB, item)
    
    for idx = 1, #listData do
        listData[idx].order = idx
    end
    
    if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
        EAM.Modules.SavedVariables.markRevisionChanged()
    end
    Options.notifyConfigChanged()
    if Options.currentCategory == 6 then
        notifyGroundEffectConfigChanged()
    end
    Options.refreshList(alertA, idxB)
end

-- 批次操作 (Select All, Deselect All, Delete All)
local function batchOperation(action)
    local saved = EAM.Modules.SavedVariables
    if not saved then return end
    
    local rawList = Options.getCurrentCategoryList()
    for id, alert in pairs(rawList) do
        if alertMatchesCategory(alert, Options.currentCategory) then
            if action == "select" then
                alert.enabled = true
            elseif action == "deselect" then
                alert.enabled = false
            elseif action == "delete" then
                rawList[id] = nil
            end
        end
    end
    if action == "delete" then
        Options.selectedAlert = nil
    end
    if EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
        EAM.Modules.SavedVariables.markRevisionChanged()
    end
    Options.notifyConfigChanged()
    if Options.currentCategory == 6 then
        notifyGroundEffectConfigChanged()
    end
    Options.refreshList()
end

-- 新增單個提醒
function Options.addAlertToCurrentCategory(id, force)
    id = tonumber(id)
    if not id or id <= 0 then
        print(string.format(EAM.L.EAM_OPT_ADD_FAIL or "|cff00ff96EAM|r 新增監控提醒失敗: %s", "invalidID"))
        return false, "invalidID"
    end

    if Options.currentCategory ~= 5 and not isExistingSpell(id) then
        print(string.format(
            EAM.L.EAM_OPT_ERR_SPELL_NOT_FOUND
                or "|cff00ff96EAM|r 找不到 SpellID %s；未加入且不會顯示。",
            tostring(id)
        ))
        return false, "spellNotFound"
    end

    -- 自身光環若非當前職業專屬法術，彈窗確認防誤加
    if not force and Options.currentCategory == 1 and not isCurrentClassSpell(id) then
        if Options.showNonClassSpellConfirmDialog then
            Options.showNonClassSpellConfirmDialog(id)
            return false, "awaitingConfirmation"
        end
    end

    local ok, alertID, status, reclassified = addAlertToCategory(Options.currentCategory, id, false, force)
    if ok then
        if status ~= "unchanged" then
            Options.notifyConfigChanged()
            if Options.currentCategory == 6 then
                notifyGroundEffectConfigChanged()
            end
        end
        local newSel = { id = alertID, spellID = id }
        Options.refreshList(newSel)
        if reclassified then
            print(string.format(
                EAM.L.EAM_OPT_ADD_RECLASSIFIED
                    or "|cff00ff96EAM|r [ID: %s] 不屬於目前職業，已加入跨職業增減益清單。",
                id
            ))
        else
            print(string.format(EAM.L.EAM_OPT_ADD_SUCCESS or "|cff00ff96EAM|r 成功新增監控提醒 [ID: %s]", id))
        end
        return true, status, reclassified
    end

    if status == "spellNotFound" then
        print(string.format(
            EAM.L.EAM_OPT_ERR_SPELL_NOT_FOUND
                or "|cff00ff96EAM|r 找不到 SpellID %s；未加入且不會顯示。",
            tostring(id)
        ))
    else
        print(string.format(EAM.L.EAM_OPT_ADD_FAIL or "|cff00ff96EAM|r 新增監控提醒失敗: %s", tostring(status or alertID)))
    end
    return false, status
end

function Options.addInventorySlotAlert(slotID)
    slotID = tonumber(slotID)
    if not slotID or slotID < 1 or slotID > 32 then
        print("|cff00ff96EAM|r " .. ((EAM.L and EAM.L.EAM_OPT_ERR_INVALID_SLOT) or "請輸入有效的裝備欄位代號 (1~19)！"))
        return false, "invalidSlotID"
    end
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    if not saved or type(saved.addInventorySlotCooldownAlert) ~= "function" then
        return false, "savedVariablesMethodUnavailable"
    end
    local ok, alertID, status = saved.addInventorySlotCooldownAlert(slotID)
    if ok then
        Options.notifyConfigChanged()
        local newSel = { id = alertID, slotID = slotID, kind = EAM.Constants.ALERT_KIND_ITEM_COOLDOWN }
        Options.refreshList(newSel)
        local slotName = getInventorySlotDisplayName(slotID)
        print(string.format((EAM.L and EAM.L.EAM_OPT_ADD_SLOT_SUCCESS) or "|cff00ff96EAM|r 成功新增裝備欄位監控 [%s, 代號: %d]", slotName, slotID))
        return true, status
    else
        print(string.format(EAM.L.EAM_OPT_ADD_FAIL or "|cff00ff96EAM|r 新增監控提醒失敗: %s", tostring(status or alertID)))
        return false, status
    end
end
local function getCategoryAlertKind(category)
    if category == 1 or category == 2 or category == 3 then
        return EAM.Constants.ALERT_KIND_AURA
    elseif category == 4 then
        return EAM.Constants.ALERT_KIND_SPELL_COOLDOWN
    elseif category == 5 then
        return EAM.Constants.ALERT_KIND_ITEM_COOLDOWN
    elseif category == 6 then
        return EAM.Constants.ALERT_KIND_GROUND_EFFECT
    end
    return nil
end

function Options.parseBatchIDs(value)
    local ids = {}
    local seen = {}
    local invalid = 0
    value = type(value) == "string" and value:gsub("；", ";") or ""
    for token in value:gmatch("[^%s;,]+") do
        local id = tonumber(token)
        if type(id) == "number" and id % 1 == 0 and id > 0 then
            if not seen[id] then
                seen[id] = true
                ids[#ids + 1] = id
            end
        else
            invalid = invalid + 1
        end
    end
    table.sort(ids)
    return ids, invalid
end

function Options.buildCurrentCategoryIDText(category)
    local rawList = Options.getCategoryList(category)
    local ids = {}
    for _, alert in pairs(rawList) do
        if alertMatchesCategory(alert, category) and isAlertDisplayable(alert) then
            local id = alert.spellID or alert.itemID
            if type(id) == "number" and id % 1 == 0 and id > 0 then
                ids[#ids + 1] = id
            end
        end
    end
    table.sort(ids)
    local values = {}
    for index = 1, #ids do
        values[index] = tostring(ids[index])
    end
    return table.concat(values, "; ")
end

function Options.applyBatchIDs(category, value)
    local ids, invalid = Options.parseBatchIDs(value)
    local report = {
        total = #ids,
        added = 0,
        updated = 0,
        unchanged = 0,
        invalid = invalid,
        reclassified = 0,
    }
    local kind = getCategoryAlertKind(category)
    if not kind or #ids == 0 then
        return false, report, kind and "empty" or "invalidCategory"
    end

    local changed = false
    for index = 1, #ids do
        local ok, _, status, reclassified = addAlertToCategory(category, ids[index], true)
        if ok then
            if status == "added" then
                report.added = report.added + 1
                changed = true
            elseif status == "updated" then
                report.updated = report.updated + 1
                changed = true
            else
                report.unchanged = report.unchanged + 1
            end
            if reclassified then
                report.reclassified = report.reclassified + 1
            end
        else
            report.invalid = report.invalid + 1
        end
    end

    local saved = EAM.Modules and EAM.Modules.SavedVariables
    if saved and saved.commitAlertBatch then
        saved.commitAlertBatch(kind, changed)
    end
    if changed then
        Options.notifyConfigChanged()
        if category == 6 then
            notifyGroundEffectConfigChanged()
        end
    end
    if category == Options.currentCategory then
        Options.refreshList()
    end
    return true, report, changed and "updated" or "unchanged"
end

local function makeTitleCloseButton(parent, onClick)
    local btn = api.CreateFrame("Button", nil, parent, "UIPanelCloseButton")
    btn:SetSize(28, 28)
    btn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -4)
    btn:SetScript("OnClick", function()
        if type(onClick) == "function" then
            onClick()
        else
            parent:Hide()
        end
    end)
    return btn
end

local function safeClosePanel(panel)
    if not panel then return end
    if type(panel.close) == "function" then
        panel.close()
    elseif type(panel.hide) == "function" then
        panel.hide()
    elseif panel.frame and panel.frame.Hide then
        panel.frame:Hide()
    end
end

function Options.closeAllSidePanels(except)
    if EAM.UI and EAM.UI.showcaseActive then
        return
    end
    if except ~= "list" and Options.listFrame then
        Options.listFrame:Hide()
        if Options.condFrame then Options.condFrame:Hide() end
        if Options.batchFrame then Options.batchFrame:Hide() end
        if EAM.UI and EAM.UI.InvalidAlertCleanup and EAM.UI.InvalidAlertCleanup.close then
            EAM.UI.InvalidAlertCleanup.close()
        end
    end
    if except ~= "pos" and Options.posFrame then
        Options.posFrame:Hide()
    end
    if except ~= "resource" then
        safeClosePanel(EAM.UI and EAM.UI.PlayerResourcePanel)
    end
    if except ~= "stat" then
        safeClosePanel(EAM.UI and EAM.UI.PlayerStatPanel)
    end
    if except ~= "debug" then
        safeClosePanel(EAM.UI and EAM.UI.DebugCenterPanel)
    end
    if except ~= "profile" then
        safeClosePanel(EAM.UI and EAM.UI.ProfileCodecPanel)
    end
    if except ~= "module" then
        safeClosePanel(EAM.UI and EAM.UI.ModulePanel)
    end
    if except ~= "about" then
        safeClosePanel(EAM.UI and EAM.UI.AboutPanel)
    end
    if except ~= "group" then
        safeClosePanel(EAM.UI and EAM.UI.GroupManagerPanel)
    end
    if except ~= "catalog" then
        safeClosePanel(EAM.UI and EAM.UI.SpellCatalogTreePanel)
    end
    if except ~= "weaponEnchant" then
        safeClosePanel(EAM.UI and EAM.UI.WeaponEnchantPanel)
    end
    if except ~= "totem" then
        safeClosePanel(EAM.UI and EAM.UI.TotemPanel)
    end
    if except ~= "synergyFocus" then
        safeClosePanel(EAM.UI and EAM.UI.SynergyFocusPanel)
    end
    if except ~= "groupCapAura" then
        safeClosePanel(EAM.UI and EAM.UI.GroupCapAuraPanel)
    end
    if not except and EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
        EAM.UI.Renderer.setActiveAnchors(nil)
    end
end
EAM.UI = EAM.UI or {}
EAM.UI.closeAllSidePanels = Options.closeAllSidePanels

-- 刪除單個提醒
function Options.removeAlertFromCurrentCategory(id)
    local saved = EAM.Modules.SavedVariables
    if not saved then return end
    
    if Options.selectedAlert then
        local selID = Options.selectedAlert.spellID or Options.selectedAlert.itemID or Options.selectedAlert.id
        if selID == id or tostring(selID) == tostring(id) then
            Options.selectedAlert = nil
        end
    end
    
    local ok, alertID, status
    if Options.currentCategory == 1 or Options.currentCategory == 2 then
        ok, alertID, status = saved.removeAuraAlert("player", id)
    elseif Options.currentCategory == 3 then
        ok, alertID, status = saved.removeAuraAlert("target", id)
    elseif Options.currentCategory == 4 then
        ok, alertID, status = saved.removeSpellCooldownAlert(id)
    elseif Options.currentCategory == 5 then
        local numID = tonumber(id)
        if numID and numID <= 32 and type(saved.removeInventorySlotCooldownAlert) == "function" then
            local slotAlertID = saved.buildAlertID and saved.buildAlertID(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, nil, numID)
            local list = saved.getAlertList and saved.getAlertList(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil)
            if list and slotAlertID and list[slotAlertID] then
                ok, alertID, status = saved.removeInventorySlotCooldownAlert(numID)
            else
                ok, alertID, status = saved.removeItemCooldownAlert(id)
            end
        else
            ok, alertID, status = saved.removeItemCooldownAlert(id)
        end
    elseif Options.currentCategory == 6 then
        ok, alertID, status = saved.removeGroundEffectAlert(id)
    end
    
    if ok then
        Options.notifyConfigChanged()
        if Options.currentCategory == 6 then
            notifyGroundEffectConfigChanged()
        end
        Options.refreshList()
        print(string.format(EAM.L.EAM_OPT_DEL_SUCCESS or "|cff00ff96EAM|r 成功移除監控提醒 [ID: %s]", id))
    else
        print(string.format(EAM.L.EAM_OPT_DEL_FAIL or "|cff00ff96EAM|r 移除監控提醒失敗: %s", tostring(status or alertID)))
    end
end

-- 建立通用 Checkbox
local function createCheckbox(parent, text, key, x, y, onChange, tooltipText, tooltipTitle)
    local cb = api.CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 4, 1)
    setWidgetText(cb.text, text)
    
    cb:SetScript("OnShow", function(self)
        if EAM.db and EAM.db.config then
            self:SetChecked(EAM.db.config[key])
        end
    end)
    
    cb:SetScript("OnClick", function(self)
        if EAM.db and EAM.db.config then
            EAM.db.config[key] = self:GetChecked()
            if EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
                EAM.Modules.SavedVariables.markRevisionChanged()
            end
            local rebuildNative = true
            if onChange and onChange(self:GetChecked()) == false then
                rebuildNative = false
            end
            if key == "showSpellName" or key == "showTimeVal" or key == "showCasterName" then
                Options.notifyTextLayoutChanged(rebuildNative)
            else
                Options.notifyConfigChanged(rebuildNative)
            end
        end
    end)
    if tooltipText then
        setTooltip(cb, tooltipText, tooltipTitle or text)
    end
    return cb
end

-- 建立由 Theme 統一控制底色、狀態色與邊框的 EAM 按鈕。
local function createThemedButton(parent, text, x, y, width, height, onClick, tooltipText, tooltipTitle)
    local btn = api.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width or 120, height or 24)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    setWidgetText(btn, text)
    if Theme and Theme.registerButton then Theme.registerButton(btn) end

    btn:SetScript("OnClick", onClick)
    if tooltipText then
        setTooltip(btn, tooltipText, tooltipTitle or text)
    end
    return btn
end

local DROPDOWN_TEXTURE = "Interface\\Buttons\\WHITE8X8"

local function getFrameLevel(frame)
    if not frame or type(frame.GetFrameLevel) ~= "function" then
        return 0
    end
    local ok, level = pcall(frame.GetFrameLevel, frame)
    if ok and type(level) == "number" then
        return level
    end
    return 0
end

-- 自製下拉選單必須同時套用主題、提高層級，避免 backdrop 蓋住列文字。
local function registerDropdownMenu(menu, anchor)
    if not menu then
        return
    end
    local parent = type(menu.GetParent) == "function" and menu:GetParent() or nil
    if type(menu.SetFrameLevel) == "function" then
        menu:SetFrameLevel(math.max(getFrameLevel(parent), getFrameLevel(anchor)) + 10)
    end
    if type(menu.SetFrameStrata) == "function" then
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
    end
    if Theme and Theme.registerFrame then
        Theme.registerFrame(menu, "menu")
    end
end

-- 裸 Button 沒有 normal/pushed 材質；先建立材質再註冊 Theme，當前主題才能立即著色。
local function finalizeDropdownMenuButton(button, label, menu)
    if not button then
        return
    end
    button:SetNormalTexture(DROPDOWN_TEXTURE)
    button:SetPushedTexture(DROPDOWN_TEXTURE)
    button:SetDisabledTexture(DROPDOWN_TEXTURE)
    button:SetHighlightTexture(DROPDOWN_TEXTURE)
    if type(button.SetFrameLevel) == "function" then
        button:SetFrameLevel(getFrameLevel(menu) + 1)
    end
    if Theme and Theme.registerButton then
        Theme.registerButton(button)
    end
    if label and Theme and Theme.registerText then
        Theme.registerText(label, "button")
    end
end

local function buildScrollableDropdownMenu(menuFrame, parentButton, getListFunc, onSelectFunc, menuWidth, maxVisibleItems)
    menuWidth = menuWidth or 200
    maxVisibleItems = maxVisibleItems or 10
    local itemHeight = 22
    local scrollFrame = menuFrame.scrollFrame
    local scrollChild = menuFrame.scrollChild
    local buttons = menuFrame.buttons or {}
    menuFrame.buttons = buttons

    if not scrollFrame then
        scrollFrame = api.CreateFrame("ScrollFrame", nil, menuFrame, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", menuFrame, "TOPLEFT", 4, -4)
        scrollFrame:SetPoint("BOTTOMRIGHT", menuFrame, "BOTTOMRIGHT", -24, 4)
        scrollFrame:EnableMouseWheel(true)
        scrollFrame:SetScript("OnMouseWheel", function(self, delta)
            local current = self:GetVerticalScroll() or 0
            local maxScroll = self:GetVerticalScrollRange() or 0
            local step = itemHeight * 2
            local target = math.max(0, math.min(maxScroll, current - delta * step))
            self:SetVerticalScroll(target)
        end)
        scrollChild = api.CreateFrame("Frame", nil, scrollFrame)
        scrollChild:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
        scrollFrame:SetScrollChild(scrollChild)
        menuFrame.scrollFrame = scrollFrame
        menuFrame.scrollChild = scrollChild
    end

    local list = getListFunc() or {}
    local total = #list
    local visibleCount = math.min(total, maxVisibleItems)
    local menuHeight = math.max(30, (visibleCount * itemHeight) + 8)

    local buttonWidth = total > maxVisibleItems and (menuWidth - 30) or (menuWidth - 8)
    menuFrame:SetSize(menuWidth, menuHeight)
    scrollChild:SetSize(buttonWidth, math.max(1, total * itemHeight))
    if total <= maxVisibleItems then
        scrollFrame:SetPoint("BOTTOMRIGHT", menuFrame, "BOTTOMRIGHT", -4, 4)
        local scrollBar = scrollFrame.ScrollBar or (scrollFrame.GetName and _G[scrollFrame:GetName() .. "ScrollBar"])
        if scrollBar then scrollBar:Hide() end
    else
        scrollFrame:SetPoint("BOTTOMRIGHT", menuFrame, "BOTTOMRIGHT", -24, 4)
        local scrollBar = scrollFrame.ScrollBar or (scrollFrame.GetName and _G[scrollFrame:GetName() .. "ScrollBar"])
        if scrollBar then scrollBar:Show() end
    end
    scrollFrame:SetVerticalScroll(0)

    for i = 1, #buttons do
        buttons[i]:Hide()
    end

    for index = 1, total do
        local item = list[index]
        local btn = buttons[index]
        if not btn then
            btn = api.CreateFrame("Button", nil, scrollChild)
            btn:SetSize(buttonWidth, 20)
            local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btnText:SetPoint("LEFT", btn, "LEFT", 6, 0)
            btn.text = btnText
            finalizeDropdownMenuButton(btn, btnText, menuFrame)
            buttons[index] = btn
        end
        btn:SetSize(buttonWidth, 20)
        btn:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 2, -2 - (index - 1) * itemHeight)
        btn.text:SetText(item.text or item.value)
        btn:SetScript("OnClick", function()
            onSelectFunc(item)
            menuFrame:Hide()
        end)
        btn:Show()
    end
end

-- 建立通用 Slider
local function createSlider(parent, text, key, minVal, maxVal, step, x, y, width, isPercent, isFloat, tooltipText, tooltipTitle)
    local slider = api.CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetSize(width or 160, 16)

    local valText = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valText:SetPoint("BOTTOMRIGHT", slider, "TOPRIGHT", 0, 5)
    valText:SetJustifyH("RIGHT")

    local sliderText = slider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sliderText:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 5)
    sliderText:SetPoint("RIGHT", valText, "LEFT", -4, 0)
    sliderText:SetJustifyH("LEFT")
    sliderText:SetWordWrap(false)
    setWidgetText(sliderText, text)

    local function updateText(val)
        if isPercent then
            valText:SetText(math.floor(val * 100) .. "%")
        elseif isFloat then
            valText:SetText(string.format("%.1f", val))
        else
            valText:SetText(math.floor(val))
        end
    end

    local isTextLayoutSlider = key == "fontSizeSpellName"
        or key == "fontSizeTimeVal"
        or key == "fontSizeStack"
    local isNativeStructureSlider = key == "iconSize" or key == "iconSpacing"
    local isNativeVisualSlider = key == "cooldownSwipeAlpha" or key == "iconAlpha"
    local isChargeBarSlider = key == "chargeBarLengthPercent" or key == "chargeBarThickness"
    local function commitNativeChange()
        if not slider.eamNativeChangeDirty then
            return
        end
        slider.eamNativeChangeDirty = false
        if isTextLayoutSlider then
            Options.notifyTextLayoutChanged(true)
        elseif isChargeBarSlider then
            Options.notifyConfigChanged(false)
        elseif isNativeStructureSlider or isNativeVisualSlider then
            markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
            Options.refreshAuraBackendStatus()
            triggerSafeRebuild("OPTIONS_NATIVE_SLIDER_COMMITTED")
        end
    end

    slider:SetScript("OnShow", function(self)
        if EAM.db and EAM.db.config then
            local val = EAM.db.config[key]
            if val == nil then
                val = minVal
            elseif type(val) == "boolean" then
                val = val and maxVal or minVal
            elseif type(val) ~= "number" then
                val = tonumber(val) or minVal
            end
            if val < minVal then val = minVal end
            if val > maxVal then val = maxVal end
            self:SetValue(val)
            updateText(val)
        end
    end)

    slider:SetScript("OnValueChanged", function(self, val)
        if not EAM.db or not EAM.db.config then
            return
        end

        updateText(val)
        local changed = false
        local savedVariables = EAM.Modules and EAM.Modules.SavedVariables
        if key == "fontSizeTimeVal" and savedVariables and savedVariables.updateTextLayout then
            local ok, state = savedVariables.updateTextLayout("timer", nil, val)
            changed = ok == true and state == "updated"
        elseif key == "fontSizeStack" and savedVariables and savedVariables.updateTextLayout then
            local ok, state = savedVariables.updateTextLayout("applications", nil, val)
            changed = ok == true and state == "updated"
        elseif key == "fontSizeSpellName" and savedVariables and savedVariables.updateTextLayout then
            local ok, state = savedVariables.updateTextLayout("spellName", nil, val)
            changed = ok == true and state == "updated"
        elseif (key == "cooldownSwipeAlpha"
            or key == "iconAlpha"
            or key == "chargeBarLengthPercent"
            or key == "chargeBarThickness")
            and savedVariables and savedVariables.updateConfigNumber
        then
            local ok, state = savedVariables.updateConfigNumber(key, val)
            changed = ok == true and state == "updated"
        elseif EAM.db.config[key] ~= val then
            EAM.db.config[key] = val
            changed = true
            if savedVariables and savedVariables.markRevisionChanged then
                savedVariables.markRevisionChanged()
            end
        end

        if changed then
            if isTextLayoutSlider then
                self.eamNativeChangeDirty = true
                Options.notifyTextLayoutChanged(false)
            elseif isNativeStructureSlider or isNativeVisualSlider or isChargeBarSlider then
                self.eamNativeChangeDirty = true
                Options.notifyConfigChanged(false)
            else
                Options.notifyConfigChanged()
            end
            if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                EAM.UI.Renderer.refreshPreviewLayout()
            end
            if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.refresh then
                EAM.UI.PreviewPanel.refresh()
            end
        end
    end)
    if isTextLayoutSlider or isNativeStructureSlider or isNativeVisualSlider or isChargeBarSlider then
        slider:HookScript("OnMouseUp", commitNativeChange)
        slider:HookScript("OnHide", commitNativeChange)
    end

    if tooltipText then
        setTooltip(slider, tooltipText, tooltipTitle or text)
    end

    return slider
end

-- 建立 UI 主流程
local function createFrame()
    if Options.frame then
        return Options.frame
    end

    if api.InCombatLockdown and api.InCombatLockdown() then
        return nil
    end

    if Theme and EAM.db and EAM.db.config then
        Theme.setSelection(EAM.db.config.theme)
    end

    -- ==========================================
    -- 1. Main Options Frame (Left Panel, 380x476)
    -- ==========================================
    local frame = api.CreateFrame("Frame", "EAM_MainOptionsFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetSize(380, 528)
    frame:SetPoint("LEFT", UIParent, "LEFT", 100, 0)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 }
    })
    frame:SetBackdropColor(0.12, 0.08, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(frame, "window") end
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOP", frame, "TOP", 0, -14)
    title:SetTextColor(0.95, 0.85, 0.4, 1.0)
    title:SetText("EventAlertMod")
    if Theme and Theme.registerText then Theme.registerText(title, "title") end
    local moduleButton = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(moduleButton) end
    moduleButton:SetSize(72, 22)
    moduleButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -13)
    bindText(moduleButton, "EAM_OPT_MODULES_BTN", "功能模組")
    setTooltip(moduleButton, "開啟或關閉各項獨立功能模組（自身、目標、冷卻、物品、地面、資源、屬性等）", "功能模組")
    moduleButton:SetScript("OnClick", function()
        Options.closeAllSidePanels("module")
        local modulePanel = EAM.UI and EAM.UI.ModulePanel or nil
        if modulePanel and type(modulePanel.open) == "function" then
            modulePanel.open()
        end
    end)

    local aboutButton = api.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(aboutButton) end
    aboutButton:SetSize(56, 22)
    aboutButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -34, -13)
    bindText(aboutButton, "EAM_OPT_ABOUT_BTN", "關於")
    setTooltip(aboutButton, "查看插件版本資訊、作者、更新日誌與技術架構說明", "關於 EventAlertMod")
    aboutButton:SetScript("OnClick", function()
        Options.closeAllSidePanels("about")
        local aboutPanel = EAM.UI and EAM.UI.AboutPanel or nil
        if aboutPanel and type(aboutPanel.open) == "function" then
            aboutPanel.open()
        end
    end)
    makeTitleCloseButton(frame, function()
        frame:Hide()
    end)
    frame:SetScript("OnHide", function()
        if EAM.UI and EAM.UI.showcaseActive then
            return
        end
        Options.closeAllSidePanels()
        if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.hide then
            EAM.UI.PreviewPanel.hide()
        end
        triggerSafeRebuild("OPTIONS_CLOSED")
    end)

    -- 內邊框
    local inner = api.CreateFrame("Frame", nil, frame, "BackdropTemplate")
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -40)
    inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    inner:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    inner:SetBackdropColor(0.08, 0.05, 0.03, 0.8)
    inner:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(inner, "panel") end

    -- 14 個主要功能大按鈕（職業資源第 7、角色屬性第 8、武器附魔第 9、圖騰監控第 10、聯動焦點第 11、群組管理第 12、全量法術庫第 13、設定第 14）
    local categories = {
        { key = "EAM_OPT_CAT_SELF", fallback = "自身增益/減益提醒 (Self)", tip = "設定玩家自身身上觸發的 Buff 與 Debuff 告警清單" },
        { key = "EAM_OPT_CAT_CLASS", fallback = "跨職業增益/減益提醒 (Class)", tip = "設定所有其他職業之通用或重要光環監控" },
        { key = "EAM_OPT_CAT_TARGET", fallback = "目標增益/減益提醒 (Target)", tip = "設定當前選取目標身上的 Buff/Debuff（如斬殺、流血、易傷等）" },
        { key = "EAM_OPT_CAT_SPELL_CD", fallback = "技能冷卻監控設定 (Spell CD)", tip = "設定主要技能的冷卻時間、充能層數與可用高亮提醒" },
        { key = "EAM_OPT_CAT_ITEM_CD", fallback = "物品冷卻監控設定 (Item CD)", tip = "設定飾品、藥水、主動使用裝備之冷卻時間監控" },
        { key = "EAM_OPT_CAT_GROUND", fallback = "地面技能與效果設定 (Ground Effect)", tip = "設定死亡凋零、奉獻等無目標地面法術之持續時間提醒" },
        { key = "EAM_OPT_CAT_RESOURCE", fallback = localized("EAM_RESOURCE_OPEN", "★ 玩家職業資源設定 (Player Resource)"), tip = "設定連擊點、聖能、符文、真氣、魂片、奧術充能等能量條與數值" },
        { key = "EAM_OPT_CAT_STAT", fallback = localized("EAM_STAT_OPEN", "★ 角色屬性與吸收量監控 (Player Stats)"), tip = "設定力量/敏捷/致命/加速/精通/跑速/飛龍騎術/護甲/吸收盾等即時監控" },
        { key = "EAM_OPT_CAT_WEAPON_ENCHANT", fallback = localized("EAM_WEAPON_ENCHANT_OPEN", "★ 武器臨時附魔監控 (Weapon Enchant)"), tip = "設定主副手與遠程武器臨時附魔之位置、角落附魔小圖示、作用中/未附魔高亮與到期倒數" },
        { key = "EAM_OPT_CAT_TOTEM", fallback = localized("EAM_TOTEM_OPEN", "★ 圖騰狀態監控設定 (Totem)"), tip = "設定薩滿四系圖騰（火／地／水／風）或通用召喚圖騰之位置、發光高亮、到期警示與預覽" },
        { key = "EAM_OPT_CAT_SYNERGY", fallback = localized("EAM_SYNERGY_OPEN", "★ 聯動焦點監控 (Focus Synergy)"), tip = "將光環、技能冷卻、物品冷卻、武器附魔與圖騰自由聚光配對（角落／側邊／外環／燈號細條）" },
        { key = "EAM_OPT_CAT_GROUP_CAP_AURA", fallback = localized("EAM_GROUP_CAP_OPEN", "★ 隊友定額光環追蹤 (Group Cap)"), tip = "追蹤全隊僅限 1~2 個（最高 4 個）的關鍵友善光環（如生命之花、癒合禱言、信標、大地之盾）" },
        { key = "EAM_OPT_CAT_GROUP", fallback = localized("EAM_GROUP_OPEN", "★ 群組分類與標籤管理 (Group Management)"), tip = "管理戰術分類與自訂標籤群組，支援多對多法術複選與情境過濾" },
        { key = "EAM_OPT_CAT_CATALOG", fallback = localized("EAM_CATALOG_OPEN", "★ 全量法術庫與智慧預設 (Spell Catalog)"), tip = "以階層樹狀檢視全職業核心技能，支援三態勾選與依天賦智慧同步" },
        { key = "EAM_OPT_CAT_LAYOUT", fallback = "設定 (Settings)", tip = "全域核心開關、排版、字型、冷卻充能與視覺警示設定" },
    }
    Options.categoryDefinitions = categories

    local categoryFrameMap = {
        [1] = "selfAura",
        [2] = "selfAura",
        [3] = "targetAura",
        [4] = "spellCooldown",
        [5] = "itemCooldown",
        [6] = "groundEffect",
        [7] = "classPower",
        [8] = "playerStat",
        [9] = "weaponEnchant",
        [10] = "totem",
        [11] = nil,
        [12] = nil,
        [13] = nil,
    }

    for idx, category in ipairs(categories) do
        local function onCategoryLeftClick()
            if idx <= 6 then
                Options.closeAllSidePanels("list")
                Options.currentCategory = idx
                Options.selectedAlert = nil
                Options.listFrame:Show()
                if Options.listTitleText then
                    bindText(Options.listTitleText, category.key, category.fallback)
                end
                if Options.refreshBottomControls then
                    Options.refreshBottomControls()
                end
                Options.refreshList()
                if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
                    EAM.UI.Renderer.setActiveAnchors(categoryFrameMap[idx])
                end
            elseif idx == 7 then
                Options.closeAllSidePanels("resource")
                local panel = EAM.UI and EAM.UI.PlayerResourcePanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
                if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
                    EAM.UI.Renderer.setActiveAnchors("classPower")
                end
            elseif idx == 8 then
                Options.closeAllSidePanels("stat")
                local panel = EAM.UI and EAM.UI.PlayerStatPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
                if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
                    EAM.UI.Renderer.setActiveAnchors("playerStat")
                end
            elseif idx == 9 then
                Options.closeAllSidePanels("weaponEnchant")
                local panel = EAM.UI and EAM.UI.WeaponEnchantPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            elseif idx == 10 then
                Options.closeAllSidePanels("totem")
                local panel = EAM.UI and EAM.UI.TotemPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            elseif idx == 11 then
                Options.closeAllSidePanels("synergyFocus")
                local panel = EAM.UI and EAM.UI.SynergyFocusPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            elseif idx == 12 then
                Options.closeAllSidePanels("groupCapAura")
                local panel = EAM.UI and EAM.UI.GroupCapAuraPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            elseif idx == 13 then
                Options.closeAllSidePanels("group")
                local panel = EAM.UI and EAM.UI.GroupManagerPanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            elseif idx == 14 then
                Options.closeAllSidePanels("catalog")
                local panel = EAM.UI and EAM.UI.SpellCatalogTreePanel
                if panel and type(panel.open) == "function" then
                    panel.open()
                end
            else
                Options.closeAllSidePanels("pos")
                if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
                    EAM.UI.Renderer.setActiveAnchors(nil)
                end
                if Options.posFrame then
                    Options.posFrame:Show()
                end
            end
        end
        local catBtn = createThemedButton(inner, localized(category.key, category.fallback), 12, -14 - (idx - 1) * 26, 332, 22, onCategoryLeftClick, category.tip, category.fallback)
        catBtn.eamMenuContext = idx
        Options.categoryButtons = Options.categoryButtons or {}
        Options.categoryButtons[idx] = catBtn
        if EAM.UI.ContextMenu and EAM.UI.ContextMenu.bindRightClick then
            EAM.UI.ContextMenu.bindRightClick(catBtn, {
                isButton = true,
                onLeftClick = onCategoryLeftClick,
                onRightClick = function(self, catIndex)
                    local builders = EAM.UI and EAM.UI.ContextMenuBuilders
                    if builders and builders.openCategoryMenu then
                        builders.openCategoryMenu(self, catIndex)
                    end
                end,
            })
        end
    end

    -- 底部操作按鈕：Profile 匯入/匯出、整合診斷中心與關閉按鈕
    createThemedButton(inner, localized("EAM_OPT_PROFILE_BTN", "Profile 匯入／匯出"), 12, -412, 162, 22, function()
        Options.closeAllSidePanels("profile")
        local profilePanel = EAM.UI and EAM.UI.ProfileCodecPanel
        if profilePanel and type(profilePanel.open) == "function" then
            profilePanel.open()
        else
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_PROFILE_CODEC_STATUS_UNAVAILABLE or "Profile codec 尚未載入。"))
        end
    end, "將當前職業設定匯出為 JSON/Base64 字串，或從其他玩家字串匯入", "Profile 匯入／匯出")

    createThemedButton(inner, localized("EAM_OPT_DEBUG_CENTER_BTN", "除錯與測試診斷中心"), 182, -412, 162, 22, function()
        Options.closeAllSidePanels("debug")
        local debugCenter = EAM.UI and EAM.UI.DebugCenterPanel
        if debugCenter and type(debugCenter.open) == "function" then
            debugCenter.open()
        elseif EAM.Debug and EAM.Debug.PromptExport and EAM.Debug.PromptExport.openWindow then
            EAM.Debug.PromptExport.openWindow()
        else
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_DEBUG_NOT_LOADED or "除錯診斷模組尚未載入！"))
        end
    end, "執行流程自動化驗證、實機回報、運行探針與 AI 診斷報告輸出", "除錯與測試診斷中心")

    createThemedButton(inner, localized("EAM_OPT_CLOSE_BTN", "關閉設定 (Close)"), 12, -440, 80, 24, function()
        frame:Hide()
    end, "關閉主設定面板與所有二級子視窗", "關閉設定")

    createThemedButton(inner, localized("EAM_DIAG_BTN_SHORT", "系統診斷"), 96, -440, 80, 24, function()
        if EAM.Diagnostics and EAM.Diagnostics.showReportDialog then
            EAM.Diagnostics.showReportDialog()
        elseif EAM.UI and EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.showDiagnosticDialog then
            EAM.UI.PreviewPanel.showDiagnosticDialog()
        end
    end, "採集並開啟外掛目前運行狀態之診斷報告，方便一鍵複製回報", "系統診斷報告")

    createThemedButton(inner, localized("EAM_PREVIEW_BTN", "效果預覽"), 180, -440, 80, 24, function()
        if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.toggle then
            EAM.UI.PreviewPanel.toggle(1)
        end
    end, "開啟或關閉各設定畫面的即時獨立效果預覽小視窗", "效果預覽")

    createThemedButton(inner, localized("EAM_SHOWCASE_BTN", "展示截圖"), 264, -440, 80, 24, function()
        local studio = EAM.UI and EAM.UI.ShowcaseStudio
        if studio and studio.open then
            studio.open("core")
        end
    end, localized("EAM_SHOWCASE_BTN_TIP", "開啟一鍵全螢幕展示截圖攝影棚（含洋紅 AI 裁切框與全套連拍）"), localized("EAM_SHOWCASE_BTN", "展示截圖"))

    Options.frame = frame


    -- ===================================================
    -- 2. Position & Energy Frame (Right Sliding Panel with 4 Tabs)
    -- ===================================================
    local posFrame = api.CreateFrame("Frame", "EAM_PositionOptionsFrame", frame, "BackdropTemplate")
    posFrame:SetFrameStrata("DIALOG")
    posFrame:SetSize(620, 668)
    posFrame:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
    posFrame:EnableMouse(true)
    posFrame:RegisterForDrag("LeftButton")
    posFrame:SetScript("OnDragStart", function() frame:StartMoving() end)
    posFrame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    posFrame:SetScript("OnHide", function()
        if EAM.UI and EAM.UI.showcaseActive then
            return
        end
        if not posFrame.suppressAnchorClear and EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
            EAM.UI.Renderer.setActiveAnchors(nil)
        end
    end)
    posFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 }
    })
    posFrame:SetBackdropColor(0.12, 0.08, 0.06, 0.96)
    posFrame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(posFrame, "window") end
    posFrame:Hide()
    makeTitleCloseButton(posFrame, function() posFrame:Hide() end)

    local previewBtn = api.CreateFrame("Button", nil, posFrame, "UIPanelButtonTemplate")
    previewBtn:SetSize(80, 22)
    previewBtn:SetPoint("TOPLEFT", posFrame, "TOPLEFT", 16, -10)
    bindText(previewBtn, "EAM_PREVIEW_BTN", "效果預覽")
    setTooltip(previewBtn, "開啟或關閉獨立的即時效果預覽小視窗", "效果預覽")
    previewBtn:SetScript("OnClick", function()
        if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.toggle then
            EAM.UI.PreviewPanel.toggle(1)
        end
    end)
    if Theme and Theme.registerButton then Theme.registerButton(previewBtn) end

    local posTitle = posFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    posTitle:SetPoint("TOP", posFrame, "TOP", 0, -12)
    posTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(posTitle, "EAM_OPT_POS_AND_POWER_BTN", "設定")

    local posInner = api.CreateFrame("Frame", nil, posFrame, "BackdropTemplate")
    posInner:SetPoint("TOPLEFT", posFrame, "TOPLEFT", 12, -64)
    posInner:SetPoint("BOTTOMRIGHT", posFrame, "BOTTOMRIGHT", -12, 12)
    posInner:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    posInner:SetBackdropColor(0.08, 0.05, 0.03, 0.8)
    posInner:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(posInner, "panel") end

    -- Tab System Setup
    local tabPages = {}
    local tabButtons = {}
    local tabMenus = {}
    local currentTab = 1

    local function registerTabMenu(menu)
        if menu then
            tabMenus[#tabMenus + 1] = menu
        end
    end

    local function closeTabMenus()
        for _, menu in ipairs(tabMenus) do
            if menu and menu.Hide and menu:IsShown() then
                menu:Hide()
            end
        end
    end

    local function selectTab(tabIdx)
        currentTab = tabIdx
        closeTabMenus()
        for idx = 1, 5 do
            local page = tabPages[idx]
            local btn = tabButtons[idx]
            if page then
                if idx == tabIdx then
                    page:Show()
                else
                    page:Hide()
                end
            end
            if btn then
                if idx == tabIdx then
                    btn:SetAlpha(1.0)
                    if btn.tabText then
                        btn.tabText:SetTextColor(1.0, 0.85, 0.2, 1.0)
                    end
                else
                    btn:SetAlpha(0.65)
                    if btn.tabText then
                        btn.tabText:SetTextColor(0.75, 0.75, 0.75, 1.0)
                    end
                end
            end
        end
    end

    local tabDefs = {
        { key = "EAM_TAB_GENERAL", fallback = "一般設定" },
        { key = "EAM_TAB_LAYOUT", fallback = "框架排版" },
        { key = "EAM_TAB_TEXT", fallback = "字型與文字" },
        { key = "EAM_TAB_COOLDOWN", fallback = "冷卻與充能" },
        { key = "EAM_TAB_EFFECTS", fallback = "視覺與警示" },
    }

    local tabStartX = 13
    local tabWidth = 114
    local tabGap = 6
    for idx, def in ipairs(tabDefs) do
        local btn = api.CreateFrame("Button", nil, posFrame, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(btn) end
        btn:SetSize(tabWidth, 24)
        btn:SetPoint("TOPLEFT", posFrame, "TOPLEFT", tabStartX + (idx - 1) * (tabWidth + tabGap), -36)

        local tabText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        tabText:SetPoint("CENTER", btn, "CENTER", 0, 0)
        bindText(tabText, def.key, def.fallback)
        btn.tabText = tabText

        btn:SetScript("OnClick", function()
            selectTab(idx)
        end)
        tabButtons[idx] = btn

        local page = api.CreateFrame("Frame", nil, posInner)
        page:SetAllPoints(posInner)
        page:Hide()
        tabPages[idx] = page
    end

    -- ===================================================
    -- 【Tab 1：一般設定 (General)】
    -- ===================================================
    do -- 作用域隔離：避免 createFrame 超過 Lua 5.1 200 區域變數上限
    local pageGeneral = tabPages[1]

    -- 1. 介面佈局主題
    local themeLabel = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    themeLabel:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 16, -14)
    themeLabel:SetTextColor(0.85, 0.75, 0.65, 1)
    bindText(themeLabel, "EAM_OPT_THEME_TITLE", "介面佈局主題：")

    local themeDropdown = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(themeDropdown) end
    themeDropdown:SetSize(250, 22)
    themeDropdown:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 16, -32)
    setTooltip(themeDropdown, "切換 EAM 設定介面之邊框與按鈕主題外觀風格", "介面佈局主題")
    Options.themeDropdown = themeDropdown

    local themeMenu = api.CreateFrame("Frame", nil, pageGeneral, "BackdropTemplate")
    themeMenu:SetSize(250, (#(Theme and Theme.ThemeOptions or {}) * 22) + 8)
    themeMenu:SetPoint("TOPLEFT", themeDropdown, "BOTTOMLEFT", 0, -2)
    themeMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    themeMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    themeMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    themeMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(themeMenu, themeDropdown)
    registerTabMenu(themeMenu)
    themeMenu:Hide()
    Options.themeMenu = themeMenu

    local themeOptions = Theme and Theme.ThemeOptions or {}
    for index = 1, #themeOptions do
        local option = themeOptions[index]
        local menuButton = api.CreateFrame("Button", nil, themeMenu)
        menuButton:SetSize(244, 20)
        menuButton:SetPoint("TOPLEFT", themeMenu, "TOPLEFT", 3, -3 - (index - 1) * 22)
        local menuButtonText = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        menuButtonText:SetPoint("LEFT", menuButton, "LEFT", 6, 0)
        bindText(menuButtonText, option.labelKey, option.label)
        finalizeDropdownMenuButton(menuButton, menuButtonText, themeMenu)
        menuButton:SetScript("OnClick", function()
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            if saved and saved.updateTheme then
                local ok, status = saved.updateTheme(option.value)
                if ok and Theme and Theme.setSelection then
                    local applied, applyStatus = Theme.setSelection(option.value)
                    Theme.flushPending()
                    Options.refreshThemeDropdown()
                    if status == "updated" and applied then
                        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_THEME_CHANGED or "Theme applied."))
                    elseif applyStatus == "combatDeferred" then
                        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_THEME_COMBAT or "Theme will apply after combat."))
                    end
                end
            end
            themeMenu:Hide()
        end)
    end
    themeDropdown:SetScript("OnClick", function()
        if themeMenu:IsShown() then
            themeMenu:Hide()
        else
            closeTabMenus()
            themeMenu:Show()
        end
    end)
    Options.refreshThemeDropdown()

    -- 2. 插件語言 (Language)
    local langLabel = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langLabel:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 300, -14)
    langLabel:SetTextColor(0.85, 0.75, 0.65, 1)
    bindText(langLabel, "EAM_OPT_LANG_TITLE", "插件語言 (Language)：")

    local languageDropdown = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(languageDropdown) end
    languageDropdown:SetSize(275, 22)
    languageDropdown:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 300, -32)
    setTooltip(languageDropdown, "切換插件顯示之語系（繁體中文/簡體中文/英文/韓文/俄文/自動偵測）", "插件語言")
    Options.languageDropdown = languageDropdown

    local languageMenu = api.CreateFrame("Frame", nil, pageGeneral, "BackdropTemplate")
    languageMenu:SetSize(275, 138)
    languageMenu:SetPoint("TOPLEFT", languageDropdown, "BOTTOMLEFT", 0, -2)
    languageMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    languageMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    languageMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    languageMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(languageMenu, languageDropdown)
    registerTabMenu(languageMenu)
    languageMenu:Hide()
    Options.languageMenu = languageMenu

    local languageOptions = EAM.Locale and EAM.Locale.LanguageOptions or {}
    for index = 1, #languageOptions do
        local option = languageOptions[index]
        local menuButton = api.CreateFrame("Button", nil, languageMenu)
        menuButton:SetSize(269, 20)
        menuButton:SetPoint("TOPLEFT", languageMenu, "TOPLEFT", 3, -3 - (index - 1) * 22)

        local menuButtonText = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        menuButtonText:SetPoint("LEFT", menuButton, "LEFT", 6, 0)
        menuButtonText:SetText(option.label)
        finalizeDropdownMenuButton(menuButton, menuButtonText, languageMenu)

        menuButton:SetScript("OnClick", function()
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            if saved and saved.updateLanguage then
                local ok, status = saved.updateLanguage(option.value)
                if ok then
                    Options.refreshLanguageDropdown()
                    if status == "updated" then
                        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_LANGUAGE_RELOAD or "Language applied immediately and saved."))
                    end
                end
            end
            languageMenu:Hide()
        end)
    end

    languageDropdown:SetScript("OnClick", function()
        if languageMenu:IsShown() then
            languageMenu:Hide()
        else
            closeTabMenus()
            languageMenu:Show()
        end
    end)
    Options.refreshLanguageDropdown()

    -- 3. 預設警告音效
    createCheckbox(
        pageGeneral,
        localized("EAM_OPT_SHOW_SOUND", "啟用音效警告"),
        "showSound",
        16,
        -74,
        function()
            notifyAuraSoundChanged()
            return false
        end,
        "當新提醒觸發時播放對應警示音效",
        "啟用音效警告"
    )

    local soundDropdown = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(soundDropdown) end
    soundDropdown:SetSize(192, 22)
    soundDropdown:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 16, -104)
    soundDropdown:SetText((EAM.L.EAM_OPT_SOUND_PREFIX or "音效: ") .. "ShayBell")
    setTooltip(soundDropdown, "選擇觸發提醒時播放的預設音效", "音效警告")
    Options.soundDropdown = soundDropdown

    local playSoundBtn = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(playSoundBtn) end
    playSoundBtn:SetSize(52, 22)
    playSoundBtn:SetPoint("LEFT", soundDropdown, "RIGHT", 6, 0)
    bindText(playSoundBtn, "EAM_OPT_TEST_BTN", "測試")
    setTooltip(playSoundBtn, "播放當前選擇的音效檔案進行試聽", "測試音效")

    local soundMenu = api.CreateFrame("Frame", nil, pageGeneral, "BackdropTemplate")
    soundMenu:SetSize(250, 228)
    soundMenu:SetPoint("TOPLEFT", soundDropdown, "BOTTOMLEFT", 0, -2)
    soundMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    soundMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    soundMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    soundMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(soundMenu, soundDropdown)
    registerTabMenu(soundMenu)
    soundMenu:Hide()

    local function populateSoundMenu()
        buildScrollableDropdownMenu(
            soundMenu,
            soundDropdown,
            function()
                local MediaService = EAM.Services and EAM.Services.MediaService
                if MediaService and MediaService.getMediaList then
                    return MediaService.getMediaList("sound", true)
                end
                local list = {}
                for _, sName in ipairs(soundNames) do
                    list[#list + 1] = { value = sName, text = sName }
                end
                return list
            end,
            function(item)
                if EAM.db and EAM.db.config then
                    EAM.db.config.soundName = item.value
                    if EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
                        EAM.Modules.SavedVariables.markRevisionChanged()
                    end
                    Options.refreshSoundDropdown()
                    notifyAuraSoundChanged()
                    Options.notifyConfigChanged(false)
                    local MediaService = EAM.Services and EAM.Services.MediaService
                    if MediaService and MediaService.playSound then
                        MediaService.playSound(item.value)
                    end
                end
            end,
            250,
            10
        )
        for _, btn in ipairs(soundMenu.buttons or {}) do
            finalizeDropdownMenuButton(btn, btn.text, soundMenu)
        end
    end

    soundDropdown:SetScript("OnClick", function()
        if soundMenu:IsShown() then
            soundMenu:Hide()
        else
            closeTabMenus()
            populateSoundMenu()
            soundMenu:Show()
        end
    end)

    playSoundBtn:SetScript("OnClick", function()
        local sName = (EAM.db and EAM.db.config and EAM.db.config.soundName) or "ShayBell"
        local MediaService = EAM.Services and EAM.Services.MediaService
        if MediaService and MediaService.playSound then
            MediaService.playSound(sName)
        else
            local asset = soundAssets[sName] or 568154
            PlaySoundFile(asset, "Master")
        end
    end)

    -- 4. 暴雪 12.1 Native Aura 原生引擎
    local nativeAuraHeader = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nativeAuraHeader:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 300, -78)
    nativeAuraHeader:SetTextColor(0.85, 0.75, 0.65, 1)
    bindText(nativeAuraHeader, "EAM_OPT_AURA_HEADER", "Native Aura 引擎狀態：")

    local nativeAuraStatusLabel = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nativeAuraStatusLabel:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 300, -102)
    nativeAuraStatusLabel:SetWidth(150)
    nativeAuraStatusLabel:SetJustifyH("LEFT")
    Options.nativeAuraStatusLabel = nativeAuraStatusLabel

    local nativeAuraRebuildButton = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(nativeAuraRebuildButton) end
    nativeAuraRebuildButton:SetSize(56, 22)
    nativeAuraRebuildButton:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 452, -100)
    bindText(nativeAuraRebuildButton, "EAM_OPT_AURA_APPLY", "套用")
    setTooltip(nativeAuraRebuildButton, "立即手動重建暴雪底層 Native Aura 結構以套用最新光環設定", "套用 Native Aura")
    nativeAuraRebuildButton:SetScript("OnClick", function()
        local service = EAM.Services.AuraContainerService
        local ok, reason = false, "unavailable"
        if service and service.requestRebuild then
            ok, reason = service.requestRebuild("OPTIONS_MANUAL_REBUILD")
        end
        if service and service.applyContainerPositions then
            service.applyContainerPositions()
        end
        Options.refreshAuraBackendStatus()
        if ok then
            if print then
                print("|cff00ff00[EAM]|r " .. tostring(localized("EAM_OPT_AURA_APPLIED_SUCCESS", "已成功套用最新 Native Aura 光環結構與位置。")) .. " |cffffcc00(若未即時反應請點擊 [/reload])|r")
            end
        else
            local reasonText = reason or "failed"
            if reason == "combatDeferred" then
                reasonText = (EAM.L and EAM.L.EAM_OPT_AURA_PENDING) or "（等待脫戰）"
            elseif reason == "nativeReloadRequired" then
                reasonText = "(/reload)"
            end
            if print then
                print("|cffff8000[EAM]|r " .. tostring(localized("EAM_OPT_AURA_APPLY_FAILED", "Native Aura 套用結果：")) .. tostring(reasonText) .. " |cffffcc00(請點擊 [/reload] 重新載入介面)|r")
            end
        end
    end)

    local nativeAuraReloadButton = api.CreateFrame("Button", nil, pageGeneral, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(nativeAuraReloadButton) end
    nativeAuraReloadButton:SetSize(60, 22)
    nativeAuraReloadButton:SetPoint("LEFT", nativeAuraRebuildButton, "RIGHT", 4, 0)
    nativeAuraReloadButton:SetText("/reload")
    setTooltip(nativeAuraReloadButton, "重新載入遊戲介面 (Reload UI)，確保暴雪 Native Aura 光環容器徹底重建生效", "重新載入介面")
    nativeAuraReloadButton:SetScript("OnClick", function()
        if ReloadUI then
            ReloadUI()
        elseif SlashCmdList and SlashCmdList["RELOAD"] then
            SlashCmdList["RELOAD"]("")
        end
    end)

    local nativeAuraNotice = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nativeAuraNotice:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 300, -127)
    nativeAuraNotice:SetWidth(275)
    nativeAuraNotice:SetJustifyH("LEFT")
    nativeAuraNotice:SetTextColor(1.0, 0.82, 0.2, 1.0)
    nativeAuraNotice:SetText("※ 提醒：光環類若未即時反應，請點套用或 /reload。")

    Options.refreshAuraBackendStatus()

    -- 5. 核心設定開關 (Core Toggles)
    local coreTitle = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    coreTitle:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 16, -155)
    coreTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(coreTitle, "EAM_OPT_CORE_TITLE", "核心功能開關 (Core System)")

    createCheckbox(pageGeneral, localized("EAM_OPT_ENABLE_FRAME", "啟用提醒框架"), "showFrame", 16, -182, function(checked)
        if EAM.UI.Renderer then
            if checked then
                if EAM.UI.Renderer.unsuppressAlerts then
                    EAM.UI.Renderer.unsuppressAlerts("SHOW_FRAME_ENABLED")
                end
            else
                if EAM.UI.Renderer.suppressAlerts then
                    EAM.UI.Renderer.suppressAlerts("SHOW_FRAME_DISABLED")
                end
            end
        end
    end, "總開關：開啟或暫停所有畫面中央告警框架的顯示", "啟用提醒框架")
    local escCb = createCheckbox(pageGeneral, localized("EAM_OPT_ALLOW_ESC", "ESC 關閉提示圖示"), "allowEscCancel", 300, -182, function(checked)
        if EAM.UI.Renderer and EAM.UI.Renderer.checkEscFrameState then
            if not checked and EAM.UI.Renderer.unsuppressAlerts then
                EAM.UI.Renderer.unsuppressAlerts("CONFIG_CHANGED")
            end
            EAM.UI.Renderer.checkEscFrameState()
        end
    end, localized("EAM_OPT_ALLOW_ESC_TIP", "在遊戲中按 ESC 鍵可快速隱藏畫面中央的所有提醒圖示（採用無損純透明度，不破壞冷卻預渲染，進入戰鬥或觸發新提示時自動恢復）"), localized("EAM_OPT_ALLOW_ESC", "ESC 關閉提示圖示"))
    bindText(escCb.text, "EAM_OPT_ALLOW_ESC", "ESC 關閉提示圖示")

    createCheckbox(pageGeneral, localized("EAM_OPT_SHOW_EXTRA_ALERT", "顯示額外輔助提醒"), "showExtraAlert", 16, -214, nil, "啟用特異光環與特殊職業機制的輔助提示", "顯示額外輔助提醒")

    local hideAuraOutsideCb = createCheckbox(pageGeneral, localized("EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT", "脫戰後隱藏光環 (脫戰消失)"), "hideAuraOutsideCombat", 300, -214, function(checked)
        if EAM.db then EAM.db.revision = (EAM.db.revision or 0) + 1 end
        local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
        if router and router.fire then
            router.fire("EAM_AURA_CONFIG_CHANGED", {
                reason = "optionsHideAuraOutsideCombat",
                value = checked == true,
                revision = EAM.db and EAM.db.revision or 0,
            })
        end
        if EAM.Services and EAM.Services.AuraService and EAM.Services.AuraService.refreshAll then
            EAM.Services.AuraService.refreshAll("OPTIONS_HIDE_AURA_OUTSIDE_COMBAT")
        end
        if EAM.UI and EAM.UI.NativeAuraRenderer and EAM.UI.NativeAuraRenderer.updateCombatVisibility then
            EAM.UI.NativeAuraRenderer.updateCombatVisibility()
        end
        triggerSafeRebuild("OPTIONS_HIDE_AURA_OUTSIDE_COMBAT")
        if Options.refreshAuraBehaviorControls then
            Options.refreshAuraBehaviorControls()
        end
    end, localized("EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT_TIP", "勾選後，非戰鬥狀態下將自動隱藏已觸發的光環圖示（各技能可於條件設定中個別覆寫此規則）。"), "脫戰後隱藏光環 (脫戰消失)")
    bindText(hideAuraOutsideCb.text, "EAM_OPT_HIDE_AURA_OUTSIDE_COMBAT", "脫戰後隱藏光環 (脫戰消失)")

    local selfDebuffModeBtn = createThemedButton(pageGeneral, "", 16, -246, 265, 22, function(_, mouseButton)
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local currentMode = (EAM.db and EAM.db.config and EAM.db.config.selfDebuffGroupMode) or "ALL"
        local currentIndex = 1
        for i = 1, #SELF_DEBUFF_MODE_ORDER do
            if SELF_DEBUFF_MODE_ORDER[i] == currentMode then
                currentIndex = i
                break
            end
        end
        local step = (mouseButton == "RightButton") and -1 or 1
        local nextIndex = ((currentIndex - 1 + step) % #SELF_DEBUFF_MODE_ORDER) + 1
        local nextMode = SELF_DEBUFF_MODE_ORDER[nextIndex]
        if saved and saved.updateSelfDebuffGroupMode then
            saved.updateSelfDebuffGroupMode(nextMode)
        elseif EAM.db and EAM.db.config then
            EAM.db.config.selfDebuffGroupMode = nextMode
        end
        Options.refreshSelfDebuffControls()
        triggerSafeRebuild("OPTIONS_SELF_DEBUFF_MODE")
    end, localized("EAM_OPT_SELF_DEBUFF_MODE_TIP", "永恆 1.60.1 與正式服 12.1+ 原生光環禁止對玩家自身減益依 SpellID 做精準點名過濾。\nEAM 在脫戰時預渲染 8~10 顆原生減益槽位並交由暴雪引擎自動填入所有戰鬥/副本/首領減益。\n• 左鍵：依序切換過濾模式\n• 右鍵：反向切換"), localized("EAM_OPT_SELF_DEBUFF_MODE_TITLE", "自身減益預渲染群組"))
    if type(selfDebuffModeBtn.RegisterForClicks) == "function" then
        selfDebuffModeBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end
    Options.selfDebuffModeBtn = selfDebuffModeBtn
    Options.refreshSelfDebuffControls()

    local selfDebuffNewLineCb = createCheckbox(pageGeneral, localized("EAM_OPT_SELF_DEBUFF_NEWLINE", "自身減益獨立換行顯示"), "selfDebuffNewLine", 300, -246, function(checked)
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.updateConfigBoolean then
            saved.updateConfigBoolean("selfDebuffNewLine", checked == true)
        elseif EAM.db then
            EAM.db.revision = (EAM.db.revision or 0) + 1
            local router = (EAM.Core and EAM.Core.EventRouter) or (EAM.Modules and EAM.Modules.EventRouter)
            if router and router.fire then
                router.fire("EAM_AURA_CONFIG_CHANGED", {
                    reason = "optionsSelfDebuffNewLine",
                    value = checked == true,
                    revision = EAM.db.revision,
                })
            end
        end
        triggerSafeRebuild("OPTIONS_SELF_DEBUFF_NEWLINE")
    end, localized("EAM_OPT_SELF_DEBUFF_NEWLINE_TIP", "勾選後，自身減益預渲染群組將排列於自身增益下方獨立一列（共用自身光環錨點）。"), localized("EAM_OPT_SELF_DEBUFF_NEWLINE", "自身減益獨立換行顯示"))
    bindText(selfDebuffNewLineCb.text, "EAM_OPT_SELF_DEBUFF_NEWLINE", "自身減益獨立換行顯示")

    local generalDesc = pageGeneral:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    generalDesc:SetPoint("TOPLEFT", pageGeneral, "TOPLEFT", 16, -278)
    generalDesc:SetWidth(560)
    generalDesc:SetJustifyH("LEFT")
    generalDesc:SetText("所有設定項即時生效並自動儲存至 SavedVariables。切換主題或語系會自動刷新介面文字與外觀。")
    end

    -- ===================================================
    -- 【Tab 2：框架排版 (Layout)】
    -- ===================================================
    do -- 作用域隔離：Tab 2 框架排版
    local pageLayout = tabPages[2]

    -- 左側：圖示尺寸、間距與透明度滑桿
    createSlider(pageLayout, localized("EAM_OPT_SLIDER_ICON_SIZE", "圖示大小 (Icon Size)"), "iconSize", 20, 100, 1, 16, -20, 250, nil, nil, "調整自身、目標、技能冷卻等所有告警圖示的寬高像素尺寸", "圖示大小")
    createSlider(pageLayout, localized("EAM_OPT_SLIDER_ICON_SPACING", "水平間距 (Horizontal Spacing)"), "iconSpacing", -200, 200, 1, 16, -75, 250, nil, nil, "調整相鄰告警圖示之間的水平間距像素距離", "水平間距")
    createSlider(pageLayout, localized("EAM_OPT_SLIDER_VERT_SPACING", "垂直間距 (Vertical Spacing)"), "verticalSpacing", -200, 200, 1, 16, -130, 250, nil, nil, "調整圖示換行或垂直成長時的垂直間距像素距離", "垂直間距")
    createSlider(pageLayout, localized("EA_XGRPALERT_ICONALPHA", "圖示透明度 (Icon Alpha)"), "iconAlpha", 0.1, 1.0, 0.05, 16, -185, 250, true, nil, "調整自身、目標、冷卻等所有告警圖示的整體透明度 (10%~100%)", "圖示透明度")

    local layoutHint = pageLayout:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    layoutHint:SetPoint("TOPLEFT", pageLayout, "TOPLEFT", 16, -245)
    layoutHint:SetWidth(250)
    layoutHint:SetJustifyH("LEFT")
    layoutHint:SetTextColor(0.8, 0.75, 0.7, 1)
    layoutHint:SetText("調整所有告警圖示的尺寸、透明度與行列間距。點擊下方「移動提醒框架」可直接在遊戲畫面中拖曳位置。")

    -- 右側：7 大告警框架成長方向
    local dirTitle = pageLayout:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dirTitle:SetPoint("TOPLEFT", pageLayout, "TOPLEFT", 300, -15)
    dirTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(dirTitle, "EAM_OPT_DIR_TITLE", "告警框架圖示成長方向設定")

    local function createDirectionDropdown(parent, labelText, frameName, x, y)
        local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        label:SetTextColor(0.85, 0.75, 0.65, 1)
        setWidgetText(label, labelText)

        local btn = api.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(btn) end
        btn:SetSize(130, 20)
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 14)
        setTooltip(btn, "選擇此模組多個告警圖示出現時的排列延伸方向（向右/向左/向上/向下）", labelText)

        local directions = {
            localized("EAM_OPT_DIR_RIGHT", "往右 (→)"),
            localized("EAM_OPT_DIR_LEFT", "往左 (←)"),
            localized("EAM_OPT_DIR_UP", "往上 (↑)"),
            localized("EAM_OPT_DIR_DOWN", "往下 (↓)"),
        }

        local function updateBtnText()
            if EAM.db and EAM.db.layout and EAM.db.layout.frames and EAM.db.layout.frames[frameName] then
                local dirIdx = EAM.db.layout.frames[frameName].growDirection or 1
                setWidgetText(btn, directions[dirIdx] or directions[1])
            end
        end

        btn:SetScript("OnShow", updateBtnText)

        local menu = api.CreateFrame("Frame", nil, parent, "BackdropTemplate")
        menu:SetSize(130, 84)
        menu:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 12, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        menu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
        menu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
        registerDropdownMenu(menu, btn)
        registerTabMenu(menu)
        menu:Hide()

        for idx, direction in ipairs(directions) do
            local menuBtn = api.CreateFrame("Button", nil, menu)
            menuBtn:SetSize(124, 18)
            menuBtn:SetPoint("TOPLEFT", menu, "TOPLEFT", 3, -3 - (idx - 1) * 20)

            local menuBtnText = menuBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            menuBtnText:SetPoint("LEFT", menuBtn, "LEFT", 6, 0)
            setWidgetText(menuBtnText, direction)
            finalizeDropdownMenuButton(menuBtn, menuBtnText, menu)

            menuBtn:SetScript("OnClick", function()
                if EAM.db and EAM.db.layout and EAM.db.layout.frames and EAM.db.layout.frames[frameName] then
                    EAM.db.layout.frames[frameName].growDirection = idx
                    updateBtnText()
                    if EAM.UI.Renderer and EAM.UI.Renderer.requestLayout then
                        EAM.UI.Renderer.requestLayout(frameName)
                    end
                    if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                        EAM.UI.Renderer.refreshPreviewLayout()
                    end
                end
                menu:Hide()
            end)
        end

        btn:SetScript("OnClick", function()
            if menu:IsShown() then
                menu:Hide()
            else
                closeTabMenus()
                menu:Show()
            end
        end)

        return btn
    end

    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_SELF_AURA", "自身光環成長"), "selfAura", 300, -38)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_TARGET_AURA", "目標光環成長"), "targetAura", 445, -38)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_SPELL_COOLDOWN", "技能冷卻成長"), "spellCooldown", 300, -88)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_ITEM_COOLDOWN", "物品冷卻成長"), "itemCooldown", 445, -88)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_GROUND_EFFECT", "地面效果成長"), "groundEffect", 300, -138)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_TOTEM", "圖騰監控成長"), "totem", 445, -138)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_CLASS_POWER", "職業能量成長"), "classPower", 300, -188)
    createDirectionDropdown(pageLayout, localized("EAM_OPT_GROW_PET_ALERT", "寵物監控成長"), "petAlert", 445, -188)

    -- 底部兩大操作按鈕（對稱排列）
    createThemedButton(pageLayout, localized("EAM_OPT_MOVE_FRAME_BTN", "移動提醒框架"), 16, -385, 250, 32, function()
        posFrame.suppressAnchorClear = true
        posFrame:Hide()
        posFrame.suppressAnchorClear = false
        if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
            EAM.UI.Renderer.setActiveAnchors("all")
        else
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_MOVE_MODE_ON_PRINT or "移動模式已啟動（請使用 /eam 拖曳）"))
        end
    end, "在畫面上亮起半透明移動錨點框，方便使用滑鼠直觀拖曳調整在畫面上的定位", "移動提醒框架")

    createThemedButton(pageLayout, localized("EAM_OPT_RESET_FRAME_BTN", "重設所有圖示與位置"), 300, -385, 275, 32, function()
        if EAM.db and EAM.db.layout then
            EAM.db.layout.iconSize = 40
            EAM.db.layout.spacing = 6
            EAM.db.layout.fontSize = 12
            EAM.db.config.fontSizeSpellName = 12
            EAM.db.config.fontSizeTimeVal = 12
            EAM.db.config.fontSizeStack = 12
            EAM.db.config.selfDebuffRed = 0.5
            EAM.db.config.targetDebuffGreen = 0.5
            EAM.db.config.cooldownShadow = true
            EAM.db.config.showAuraCooldownSwipe = true
            EAM.db.config.showCooldownSwipe = true
            EAM.db.config.cooldownSwipeAlpha = 0.5
            EAM.db.config.cooldownSwipeColor = { r = 0.0, g = 0.0, b = 0.0 }
            EAM.db.config.showCooldownEdge = false
            EAM.db.config.cooldownEdgeColor = { r = 1.0, g = 0.82, b = 0.0 }
            EAM.db.config.showCasterName = false
            EAM.db.config.tooltipShowAuraCasterNames = false
            local tmsReset = EAM.Services and EAM.Services.TooltipMonitorService
            if tmsReset and type(tmsReset.applyAuraCasterNameCVar) == "function" then
                pcall(tmsReset.applyAuraCasterNameCVar, false)
            end
            EAM.db.config.bossExecuteThreshold = 0.2
            EAM.db.config.enableBossExecute = false
            EAM.db.config.reverseExecuteThreshold = 0.80
            EAM.db.config.enableReverseExecute = false
            EAM.db.config.executeOnlyEliteOrBoss = false
            EAM.db.config.executeFlash = false
            EAM.db.config.reverseExecuteFlash = false
            if EAM.Services and EAM.Services.ExecuteAlertService and EAM.Services.ExecuteAlertService.refreshConfig then
                EAM.Services.ExecuteAlertService.refreshConfig()
            end
            EAM.db.config.lowHealthThreshold = 0.35
            EAM.db.config.lowHealthFlash = true
            EAM.db.config.cooldownProgressCurve = "LINEAR"
            EAM.db.config.chargeBarPosition = "BOTTOM"
            EAM.db.config.chargeBarLengthPercent = 100
            EAM.db.config.chargeBarThickness = 8
            EAM.db.config.auraStackBar = true
            EAM.db.config.minApplications = 1
            EAM.db.config.overdriveGlow = true
            local defaults = EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.defaults
            if defaults and defaults.config and defaults.config.timerColorCurve then
                local defTcc = defaults.config.timerColorCurve
                local s1 = (defTcc.stages and defTcc.stages[1]) or { threshold = 3, color = { 1.0, 0.15, 0.15, 1.0 } }
                local s2 = (defTcc.stages and defTcc.stages[2]) or { threshold = 5, color = { 1.0, 0.82, 0.0, 1.0 } }
                local nc = defTcc.normalColor or { 1.0, 1.0, 1.0, 1.0 }
                EAM.db.config.timerColorCurve = {
                    enabled = defTcc.enabled == true,
                    stages = {
                        { threshold = s1.threshold, color = { s1.color[1], s1.color[2], s1.color[3], s1.color[4] or 1.0 } },
                        { threshold = s2.threshold, color = { s2.color[1], s2.color[2], s2.color[3], s2.color[4] or 1.0 } },
                    },
                    normalColor = { nc[1], nc[2], nc[3], nc[4] or 1.0 },
                }
                if EAM.Modules.EventRouter then
                    EAM.Modules.EventRouter.fire("EAM_TIMER_COLOR_CHANGED", EAM.db.config.timerColorCurve)
                end
            end
            if Options.refreshTimerColorControls then
                Options.refreshTimerColorControls()
            end
            if Options.refreshChargeBarDropdown then
                Options.refreshChargeBarDropdown()
            end
            if Options.refreshCurveDropdown then
                Options.refreshCurveDropdown()
            end
            if Options.refreshSwipeColorButton then
                Options.refreshSwipeColorButton()
            end
            if Options.refreshEdgeColorButton then
                Options.refreshEdgeColorButton()
            end
            if Options.showAuraSwipeCb and Options.showAuraSwipeCb.SetChecked then
                Options.showAuraSwipeCb:SetChecked(true)
            end
            if Options.showCooldownSwipeCb and Options.showCooldownSwipeCb.SetChecked then
                Options.showCooldownSwipeCb:SetChecked(true)
            end
            if Options.showCooldownEdgeCb and Options.showCooldownEdgeCb.SetChecked then
                Options.showCooldownEdgeCb:SetChecked(false)
            end
            if Options.showCasterNameCb and Options.showCasterNameCb.SetChecked then
                Options.showCasterNameCb:SetChecked(false)
            end
            if Options.tooltipShowAuraCasterNamesCb and Options.tooltipShowAuraCasterNamesCb.SetChecked then
                Options.tooltipShowAuraCasterNamesCb:SetChecked(false)
            end
            
            local defaults = EAM.Modules.SavedVariables.defaults
            if defaults and defaults.layout and defaults.layout.frames then
                EAM.db.layout.frames = {}
                for fName, fDef in pairs(defaults.layout.frames) do
                    EAM.db.layout.frames[fName] = {
                        growDirection = fDef.growDirection,
                        x = fDef.x,
                        y = fDef.y,
                        point = fDef.point,
                    }
                end
            end
            
            Options.notifyConfigChanged()
            
            -- 即時將畫面上的所有框架物理坐標還原至預設位置
            if EAM.UI.Renderer and EAM.UI.Renderer.applyFramePositions then
                EAM.UI.Renderer.applyFramePositions()
            end
            if EAM.Services and EAM.Services.PlayerStatService and EAM.Services.PlayerStatService.applyFramePositions then
                EAM.Services.PlayerStatService.applyFramePositions()
            end

            -- 重置 7 個告警框架 Layout
            if EAM.UI.Renderer and EAM.UI.Renderer.requestLayout then
                for fName in pairs(EAM.Constants.ALERT_FRAME_TYPES) do
                    EAM.UI.Renderer.requestLayout(fName)
                end
            end
            if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                EAM.UI.Renderer.refreshPreviewLayout()
            end
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_RESET_FRAME_SUCCESS or "已將所有告警框架位置與成長方向重設為預設配置。"))
        end
    end, "將所有告警模組之框架位置、成長方向、圖示尺寸與間距全部恢復為系統預設值", "重設所有圖示與位置")
    end

    -- ===================================================
    -- 【Tab 3：字型與文字 (Fonts & Text)】
    -- ===================================================
    do -- 作用域隔離：Tab 3 字型與文字
    local pageText = tabPages[3]

    createCheckbox(pageText, localized("EAM_OPT_SHOW_SPELL_NAME", "顯示法術名稱"), "showSpellName", 16, -12, nil, "在告警圖示上方或下方顯示技能與物品名稱", "顯示法術名稱")
    createCheckbox(pageText, localized("EAM_OPT_SHOW_TIME_VAL", "顯示倒數秒數"), "showTimeVal", 16, -36, nil, "在告警圖示上即時顯示剩餘持續時間或冷卻秒數", "顯示倒數秒數")
    Options.showCasterNameCb = createCheckbox(
        pageText,
        localized("EAM_OPT_SHOW_CASTER_NAME", "顯示目標光環施法者名稱"),
        "showCasterName",
        16,
        -60,
        function()
            markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
            triggerSafeRebuild("OPTIONS_CASTER_NAME_TOGGLED")
            if EAM.db and EAM.db.config and EAM.db.config.showCasterName == true then
                EAM.db.config.tooltipShowAuraCasterNames = true
                if Options.tooltipShowAuraCasterNamesCb and Options.tooltipShowAuraCasterNamesCb.SetChecked then
                    Options.tooltipShowAuraCasterNamesCb:SetChecked(true)
                end
                local tms = EAM.Services and EAM.Services.TooltipMonitorService
                if tms and type(tms.applyAuraCasterNameCVar) == "function" then
                    pcall(tms.applyAuraCasterNameCVar, true)
                end
            end
        end,
        localized("EAM_OPT_SHOW_CASTER_NAME_TIP", "開啟後於目標光環圖示上方顯示施法者角色名稱（預設關閉，適用於正式服 12.1.5+ 與永恆 1.60.1 原生光環）"),
        localized("EAM_OPT_SHOW_CASTER_NAME", "顯示目標光環施法者名稱")
    )

    Options.tooltipShowAuraCasterNamesCb = createCheckbox(
        pageText,
        localized("EAM_OPT_TOOLTIP_CASTER_NAME", "光環提示顯示施法者 (原生 CVar)"),
        "tooltipShowAuraCasterNames",
        16,
        -84,
        function()
            local tms = EAM.Services and EAM.Services.TooltipMonitorService
            if tms and type(tms.applyAuraCasterNameCVar) == "function" then
                local enabled = EAM.db and EAM.db.config and EAM.db.config.tooltipShowAuraCasterNames == true
                pcall(tms.applyAuraCasterNameCVar, enabled)
            end
        end,
        localized("EAM_OPT_TOOLTIP_CASTER_NAME_TIP", "啟用暴雪原生 tooltipShowAuraCasterNames CVar，戰鬥中滑鼠懸停光環提示仍可安全顯示施法者名稱（無 taint，適用於支援該 CVar 的客戶端）"),
        localized("EAM_OPT_TOOLTIP_CASTER_NAME", "光環提示顯示施法者 (原生 CVar)")
    )

    createSlider(pageText, localized("EAM_OPT_SLIDER_FONT_SPELL", "法術名稱字型 (Spell Font)"), "fontSizeSpellName", 8, 32, 1, 16, -124, 250, nil, nil, "調整顯示在圖示上方之法術與物品名稱的文字大小", "法術名稱字型")
    createSlider(pageText, localized("EAM_OPT_SLIDER_FONT_CD", "秒數倒數字型 (CD Font)"), "fontSizeTimeVal", 8, 32, 1, 16, -170, 250, nil, nil, "調整顯示在圖示上之剩餘秒數倒數計時數字大小", "秒數倒數字型")
    createSlider(pageText, localized("EAM_OPT_SLIDER_FONT_STACK", "堆疊層數字型 (Stack Font)"), "fontSizeStack", 8, 32, 1, 16, -216, 250, nil, nil, "調整顯示在圖示上之 Buff/Debuff 堆疊層數數字大小", "堆疊層數字型")

    local fontLabel = pageText:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fontLabel:SetPoint("TOPLEFT", pageText, "TOPLEFT", 300, -16)
    fontLabel:SetTextColor(0.85, 0.75, 0.65, 1)
    bindText(fontLabel, "EAM_OPT_FONT_PREFIX", "字型：")

    local fontDropdown = api.CreateFrame("Button", nil, pageText, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(fontDropdown) end
    fontDropdown:SetSize(275, 22)
    fontDropdown:SetPoint("TOPLEFT", pageText, "TOPLEFT", 300, -32)
    setTooltip(fontDropdown, "切換所有告警文字與數字所使用的全局字型", "全域字型選擇")
    Options.fontDropdown = fontDropdown

    local fontMenu = api.CreateFrame("Frame", nil, pageText, "BackdropTemplate")
    fontMenu:SetSize(275, 100)
    fontMenu:SetPoint("TOPLEFT", fontDropdown, "BOTTOMLEFT", 0, -2)
    fontMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    fontMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    fontMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    fontMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(fontMenu, fontDropdown)
    registerTabMenu(fontMenu)
    fontMenu:Hide()
    Options.fontMenu = fontMenu
    Options.fontMenuItems = {}

    local function populateFontMenu()
        buildScrollableDropdownMenu(
            fontMenu,
            fontDropdown,
            function()
                local MediaService = EAM.Services and EAM.Services.MediaService
                if MediaService and MediaService.getMediaList then
                    return MediaService.getMediaList("font", true)
                end
                local fontOptions = EAM.Constants and EAM.Constants.FONT_FAMILY_OPTIONS or {}
                local list = {}
                for _, opt in ipairs(fontOptions) do
                    list[#list + 1] = { value = opt.value, text = (EAM.L and EAM.L[opt.labelKey]) or opt.value }
                end
                return list
            end,
            function(item)
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.updateFontFamily then
                    local ok, status = saved.updateFontFamily(item.value)
                    if ok and status == "updated" then
                        Options.refreshFontDropdown()
                        Options.notifyTextLayoutChanged(true)
                        triggerSafeRebuild("OPTIONS_FONT_FAMILY_CHANGED")
                    elseif ok then
                        Options.refreshFontDropdown()
                    end
                end
            end,
            275,
            10
        )
        for _, btn in ipairs(fontMenu.buttons or {}) do
            finalizeDropdownMenuButton(btn, btn.text, fontMenu)
        end
    end

    fontDropdown:SetScript("OnClick", function()
        if fontMenu:IsShown() then
            fontMenu:Hide()
        else
            closeTabMenus()
            populateFontMenu()
            fontMenu:Show()
        end
    end)
    Options.refreshFontDropdown()

    local function createTextPlacementDropdown(parent, labelText, kind, x, y)
        local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        label:SetTextColor(0.85, 0.75, 0.65, 1)
        setWidgetText(label, labelText)

        local btn = api.CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(btn) end
        btn:SetSize(130, 20)
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 14)
        setTooltip(btn, "選擇文字或數字在圖示上的相對錨點位置（正中央、上方、下方、角落等）", labelText)

        local function updateBtnText()
            if EAM.db and EAM.db.config then
                local placement = EAM.UI.TextPlacement.getPlacement(EAM.db.config, kind)
                bindText(btn, "EAM_PLACEMENT_" .. placement, placement)
            end
        end

        btn:SetScript("OnShow", updateBtnText)

        local menu = api.CreateFrame("Frame", nil, parent, "BackdropTemplate")
        menu:SetSize(236, 226)
        menu:SetPoint("BOTTOMLEFT", btn, "TOPLEFT", 0, 2)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 12, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        menu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
        menu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
        registerDropdownMenu(menu, btn)
        registerTabMenu(menu)
        menu:Hide()

        local options = EAM.UI.TextPlacement.orderedPlacements
        for index = 1, #options do
            local placement = options[index]
            local column = math.floor((index - 1) / 11)
            local row = (index - 1) % 11
            local menuButton = api.CreateFrame("Button", nil, menu)
            menuButton:SetSize(112, 18)
            menuButton:SetPoint("TOPLEFT", menu, "TOPLEFT", 3 + column * 116, -3 - row * 20)

            local menuButtonText = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            menuButtonText:SetPoint("LEFT", menuButton, "LEFT", 5, 0)
            bindText(menuButtonText, "EAM_PLACEMENT_" .. placement, placement)
            finalizeDropdownMenuButton(menuButton, menuButtonText, menu)

            menuButton:SetScript("OnClick", function()
                local savedVariables = EAM.Modules.SavedVariables
                if savedVariables and savedVariables.updateTextLayout then
                    local ok, state = savedVariables.updateTextLayout(kind, placement, nil)
                    if ok and state == "updated" then
                        updateBtnText()
                        Options.notifyTextLayoutChanged(true)
                        triggerSafeRebuild("OPTIONS_TEXT_PLACEMENT_CHANGED")
                    end
                end
                menu:Hide()
            end)
        end

        btn:SetScript("OnClick", function()
            if menu:IsShown() then
                menu:Hide()
            else
                closeTabMenus()
                menu:Show()
            end
        end)
    end

    createTextPlacementDropdown(pageText, localized("EAM_OPT_TIMER_ALIGN", "秒數倒數位置"), "timer", 300, -85)
    createTextPlacementDropdown(pageText, localized("EAM_OPT_APPLICATIONS_ALIGN", "堆疊層數位置"), "applications", 445, -85)
    createTextPlacementDropdown(pageText, localized("EAM_OPT_NAME_ALIGN", "法術名稱位置"), "spellName", 300, -145)

    local function createTextColorButton(parent, labelKey, fallbackLabel, kind, x, y, defaultColor, tooltipText)
        local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        label:SetTextColor(0.85, 0.75, 0.65, 1)
        bindText(label, labelKey, fallbackLabel)

        local colorBtn = EAM.UI.createColorSwatchButton(parent, 20, 20, function(btn)
            local cur = btn.currentColor or defaultColor
            EAM.UI.openColorPicker({
                r = cur[1],
                g = cur[2],
                b = cur[3],
                a = cur[4] or 1.0,
                onColorChanged = function(r, g, b, a)
                    btn:SetColor(r, g, b, a)
                    btn.currentColor = { r, g, b, a }
                    local saved = EAM.Modules and EAM.Modules.SavedVariables
                    if saved and saved.updateTextColor then
                        saved.updateTextColor(kind, { r, g, b, a })
                    end
                    Options.notifyTextLayoutChanged(true)
                    triggerSafeRebuild("OPTIONS_TEXT_COLOR_CHANGED")
                end,
                onCancel = function(prevR, prevG, prevB, prevA)
                    btn:SetColor(prevR, prevG, prevB, prevA or 1.0)
                    btn.currentColor = { prevR, prevG, prevB, prevA or 1.0 }
                    local saved = EAM.Modules and EAM.Modules.SavedVariables
                    if saved and saved.updateTextColor then
                        saved.updateTextColor(kind, { prevR, prevG, prevB, prevA or 1.0 })
                    end
                    Options.notifyTextLayoutChanged(true)
                    triggerSafeRebuild("OPTIONS_TEXT_COLOR_CHANGED")
                end,
            })
        end)
        colorBtn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 16)
        setTooltip(colorBtn, tooltipText or ("自訂" .. fallbackLabel), fallbackLabel)

        local function refreshColor()
            local TextPlacement = EAM.UI and EAM.UI.TextPlacement
            local color = TextPlacement and TextPlacement.getColor and TextPlacement.getColor(EAM.db and EAM.db.config, kind) or defaultColor
            colorBtn:SetColor(color[1], color[2], color[3], color[4] or 1.0)
            colorBtn.currentColor = { color[1], color[2], color[3], color[4] or 1.0 }
        end
        colorBtn:SetScript("OnShow", refreshColor)
        refreshColor()
        return colorBtn
    end

    createTextColorButton(pageText, "EAM_OPT_TIMER_COLOR", "倒數文字顏色", "timer", 300, -195, { 1.0, 1.0, 1.0, 1.0 }, "自訂倒數計時文字的基準顏色（未進入變色警戒時顯示）")
    createTextColorButton(pageText, "EAM_OPT_APPLICATIONS_COLOR", "堆疊層數顏色", "applications", 410, -195, { 1.0, 1.0, 1.0, 1.0 }, "自訂 Buff / Debuff 堆疊層數數字的顏色")
    createTextColorButton(pageText, "EAM_OPT_NAME_COLOR", "法術名稱顏色", "spellName", 520, -195, { 1.0, 0.95, 0.5, 1.0 }, "自訂技能與物品名稱文字的顏色")

    -- 倒數文字變色曲線 (Color Curve)
    local colorCurveTitle = pageText:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    colorCurveTitle:SetPoint("TOPLEFT", pageText, "TOPLEFT", 16, -255)
    colorCurveTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(colorCurveTitle, "EAM_OPT_TIMER_COLOR_TITLE", "倒數文字變色 (Color Curve)")

    local function notifyTimerColorLivePreview()
        if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.refresh then
            EAM.UI.PreviewPanel.refresh()
        end
        if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
            EAM.UI.Renderer.refreshPreviewLayout()
        end
    end

    local colorCurveCb = api.CreateFrame("CheckButton", nil, pageText, "UICheckButtonTemplate")
    colorCurveCb:SetPoint("TOPLEFT", pageText, "TOPLEFT", 16, -276)
    colorCurveCb.text = colorCurveCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colorCurveCb.text:SetPoint("LEFT", colorCurveCb, "RIGHT", 4, 1)
    bindText(colorCurveCb.text, "EAM_OPT_TIMER_COLOR_ENABLE", "啟用剩餘秒數動態變色")
    setTooltip(colorCurveCb, "啟用依據剩餘秒數自動套用不同顏色的階段變色曲線（支援 12.0.7 原生 SetTextColorCurve 零分配染色）", "倒數動態變色")
    colorCurveCb:SetScript("OnClick", function(self)
        local enabled = self:GetChecked()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.setTimerColorCurveEnabled then
            saved.setTimerColorCurveEnabled(enabled)
        end
        notifyTimerColorLivePreview()
    end)

    local stage1Slider = api.CreateFrame("Slider", nil, pageText, "OptionsSliderTemplate")
    stage1Slider:SetPoint("TOPLEFT", pageText, "TOPLEFT", 16, -330)
    stage1Slider:SetMinMaxValues(1, 10)
    stage1Slider:SetValueStep(1)
    stage1Slider:SetObeyStepOnDrag(true)
    stage1Slider:SetSize(200, 16)
    setTooltip(stage1Slider, "剩餘秒數小於等於此數值時顯示第 1 階段顏色（緊急警戒）", "緊急警戒門檻")
    local stage1Val = stage1Slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    stage1Val:SetPoint("BOTTOMRIGHT", stage1Slider, "TOPRIGHT", 0, 5)
    stage1Val:SetJustifyH("RIGHT")
    local stage1Label = stage1Slider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stage1Label:SetPoint("BOTTOMLEFT", stage1Slider, "TOPLEFT", 0, 5)
    stage1Label:SetPoint("RIGHT", stage1Val, "LEFT", -4, 0)
    stage1Label:SetJustifyH("LEFT")
    stage1Label:SetWordWrap(false)
    bindText(stage1Label, "EAM_OPT_TIMER_COLOR_STAGE1", "緊急警戒 (<= 秒數)")
    stage1Slider:SetScript("OnValueChanged", function(self, val)
        stage1Val:SetText(mathFloor(val))
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.setTimerColorCurveStage then
            saved.setTimerColorCurveStage(1, mathFloor(val), nil)
        end
        notifyTimerColorLivePreview()
    end)

    local stage1ColorBtn = EAM.UI.createColorSwatchButton(pageText, 20, 20, function(btn)
        local currentColor = btn.currentColor or { 1.0, 0.15, 0.15, 1.0 }
        EAM.UI.openColorPicker({
            r = currentColor[1],
            g = currentColor[2],
            b = currentColor[3],
            a = currentColor[4] or 1.0,
            onColorChanged = function(r, g, b, a)
                btn:SetColor(r, g, b, a)
                btn.currentColor = { r, g, b, a }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveStage then
                    saved.setTimerColorCurveStage(1, nil, { r, g, b, a })
                end
                notifyTimerColorLivePreview()
            end,
            onCancel = function(prevR, prevG, prevB, prevA)
                btn:SetColor(prevR, prevG, prevB, prevA or 1.0)
                btn.currentColor = { prevR, prevG, prevB, prevA or 1.0 }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveStage then
                    saved.setTimerColorCurveStage(1, nil, { prevR, prevG, prevB, prevA or 1.0 })
                end
                notifyTimerColorLivePreview()
            end,
        })
    end)
    stage1ColorBtn:SetPoint("LEFT", stage1Slider, "RIGHT", 10, -2)
    setTooltip(stage1ColorBtn, "點擊開啟調色盤，自訂緊急警戒狀態的文字顏色（預設紅色）", "緊急警戒顏色")

    local stage2Slider = api.CreateFrame("Slider", nil, pageText, "OptionsSliderTemplate")
    stage2Slider:SetPoint("TOPLEFT", pageText, "TOPLEFT", 300, -330)
    stage2Slider:SetMinMaxValues(1, 20)
    stage2Slider:SetValueStep(1)
    stage2Slider:SetObeyStepOnDrag(true)
    stage2Slider:SetSize(200, 16)
    setTooltip(stage2Slider, "剩餘秒數小於等於此數值時顯示第 2 階段顏色（預警提示）", "預警提示門檻")
    local stage2Val = stage2Slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    stage2Val:SetPoint("BOTTOMRIGHT", stage2Slider, "TOPRIGHT", 0, 5)
    stage2Val:SetJustifyH("RIGHT")
    local stage2Label = stage2Slider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stage2Label:SetPoint("BOTTOMLEFT", stage2Slider, "TOPLEFT", 0, 5)
    stage2Label:SetPoint("RIGHT", stage2Val, "LEFT", -4, 0)
    stage2Label:SetJustifyH("LEFT")
    stage2Label:SetWordWrap(false)
    bindText(stage2Label, "EAM_OPT_TIMER_COLOR_STAGE2", "預警提示 (<= 秒數)")
    stage2Slider:SetScript("OnValueChanged", function(self, val)
        stage2Val:SetText(mathFloor(val))
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.setTimerColorCurveStage then
            saved.setTimerColorCurveStage(2, mathFloor(val), nil)
        end
        notifyTimerColorLivePreview()
    end)

    local stage2ColorBtn = EAM.UI.createColorSwatchButton(pageText, 20, 20, function(btn)
        local currentColor = btn.currentColor or { 1.0, 0.82, 0.0, 1.0 }
        EAM.UI.openColorPicker({
            r = currentColor[1],
            g = currentColor[2],
            b = currentColor[3],
            a = currentColor[4] or 1.0,
            onColorChanged = function(r, g, b, a)
                btn:SetColor(r, g, b, a)
                btn.currentColor = { r, g, b, a }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveStage then
                    saved.setTimerColorCurveStage(2, nil, { r, g, b, a })
                end
                notifyTimerColorLivePreview()
            end,
            onCancel = function(prevR, prevG, prevB, prevA)
                btn:SetColor(prevR, prevG, prevB, prevA or 1.0)
                btn.currentColor = { prevR, prevG, prevB, prevA or 1.0 }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveStage then
                    saved.setTimerColorCurveStage(2, nil, { prevR, prevG, prevB, prevA or 1.0 })
                end
                notifyTimerColorLivePreview()
            end,
        })
    end)
    stage2ColorBtn:SetPoint("LEFT", stage2Slider, "RIGHT", 10, -2)
    setTooltip(stage2ColorBtn, "點擊開啟調色盤，自訂預警提示狀態的文字顏色（預設黃色）", "預警提示顏色")

    local normalColorLabel = pageText:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    normalColorLabel:SetPoint("TOPLEFT", pageText, "TOPLEFT", 16, -375)
    bindText(normalColorLabel, "EAM_OPT_TIMER_COLOR_NORMAL", "正常倒數文字顏色:")

    local normalColorBtn = EAM.UI.createColorSwatchButton(pageText, 20, 20, function(btn)
        local currentColor = btn.currentColor or { 1.0, 1.0, 1.0, 1.0 }
        EAM.UI.openColorPicker({
            r = currentColor[1],
            g = currentColor[2],
            b = currentColor[3],
            a = currentColor[4] or 1.0,
            onColorChanged = function(r, g, b, a)
                btn:SetColor(r, g, b, a)
                btn.currentColor = { r, g, b, a }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveNormalColor then
                    saved.setTimerColorCurveNormalColor({ r, g, b, a })
                end
                notifyTimerColorLivePreview()
            end,
            onCancel = function(prevR, prevG, prevB, prevA)
                btn:SetColor(prevR, prevG, prevB, prevA or 1.0)
                btn.currentColor = { prevR, prevG, prevB, prevA or 1.0 }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setTimerColorCurveNormalColor then
                    saved.setTimerColorCurveNormalColor({ prevR, prevG, prevB, prevA or 1.0 })
                end
                notifyTimerColorLivePreview()
            end,
        })
    end)
    normalColorBtn:SetPoint("LEFT", normalColorLabel, "RIGHT", 8, 0)
    setTooltip(normalColorBtn, "點擊開啟調色盤，自訂剩餘秒數充足時的正常倒數文字顏色（預設白色）", "正常倒數文字顏色")

    local colorCurveHint = pageText:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    colorCurveHint:SetPoint("TOPLEFT", pageText, "TOPLEFT", 16, -405)
    colorCurveHint:SetWidth(560)
    colorCurveHint:SetJustifyH("LEFT")
    bindText(colorCurveHint, "EAM_OPT_TIMER_COLOR_DESC", "支援 12.0.7 原生 SetTextColorCurve 零分配硬體染色；超過階段 2 秒數則顯示正常顏色。")

    local function refreshTimerColorControls()
        local tcc = (EAM.db and EAM.db.config and EAM.db.config.timerColorCurve)
        if not tcc then return end
        colorCurveCb:SetChecked(tcc.enabled == true)
        if tcc.normalColor then
            normalColorBtn.currentColor = tcc.normalColor
            normalColorBtn:SetColor(tcc.normalColor[1], tcc.normalColor[2], tcc.normalColor[3], tcc.normalColor[4])
        end
        if tcc.stages and tcc.stages[1] then
            local th1 = tcc.stages[1].threshold or 3
            stage1Slider:SetValue(th1)
            stage1Val:SetText(mathFloor(th1))
            local c1 = tcc.stages[1].color or { 1.0, 0.15, 0.15, 1.0 }
            stage1ColorBtn.currentColor = c1
            stage1ColorBtn:SetColor(c1[1], c1[2], c1[3], c1[4])
        end
        if tcc.stages and tcc.stages[2] then
            local th2 = tcc.stages[2].threshold or 5
            stage2Slider:SetValue(th2)
            stage2Val:SetText(mathFloor(th2))
            local c2 = tcc.stages[2].color or { 1.0, 0.82, 0.0, 1.0 }
            stage2ColorBtn.currentColor = c2
            stage2ColorBtn:SetColor(c2[1], c2[2], c2[3], c2[4])
        end
    end
    Options.refreshTimerColorControls = refreshTimerColorControls
    end

    -- ===================================================
    -- 【Tab 4：冷卻與充能 (Cooldown & Charge)】
    -- ===================================================
    do -- 作用域隔離：Tab 4 冷卻與充能
    local pageCooldown = tabPages[4]

    -- 上方：冷卻行為開關
    createCheckbox(pageCooldown, localized("EAM_OPT_SHOW_SCD_OUTSIDE", "非戰鬥顯示技能冷卻"), "showSCDOutsideCombat", 16, -14, nil, "脫離戰鬥後仍持續顯示技能冷卻倒數", "非戰鬥顯示技能冷卻")
    createCheckbox(pageCooldown, localized("EAM_OPT_COOLDOWN_REMOVE", "冷卻完成移除圖示"), "cooldownRemoveAura", 205, -14, nil, "技能或物品冷卻結束時自動隱藏圖示，不留常駐圖示", "冷卻完成移除圖示")
    createCheckbox(pageCooldown, localized("EAM_OPT_GLOW_SCD", "可用時高亮技能冷卻"), "glowSCDWhenUsable", 395, -14, nil, "技能冷卻完畢且可用時，圖示外框發出流光動畫提示", "可用時高亮技能冷卻")

    local chargeBarTitle = pageCooldown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    chargeBarTitle:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 16, -50)
    bindText(chargeBarTitle, "EAM_CHARGE_BAR_TITLE", "充能技能剩餘次數列")

    local chargeBarOptions = {
        { value = "BOTTOM", labelKey = "EAM_CHARGE_BAR_BOTTOM", fallback = "圖示下方" },
        { value = "TOP", labelKey = "EAM_CHARGE_BAR_TOP", fallback = "圖示上方" },
        { value = "LEFT", labelKey = "EAM_CHARGE_BAR_LEFT", fallback = "圖示左側（直向）" },
        { value = "RIGHT", labelKey = "EAM_CHARGE_BAR_RIGHT", fallback = "圖示右側（直向）" },
        { value = "RING", labelKey = "EAM_CHARGE_BAR_RING", fallback = "環形" },
    }
    Options.chargeBarOptions = chargeBarOptions

    local chargeBarDropdown = api.CreateFrame("Button", nil, pageCooldown, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(chargeBarDropdown) end
    chargeBarDropdown:SetSize(250, 22)
    chargeBarDropdown:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 16, -72)
    setTooltip(chargeBarDropdown, "選擇技能充能次數條的顯示樣式（圖示下方、上方、左側、右側、環形）", "充能技能剩餘次數列")
    Options.chargeBarDropdown = chargeBarDropdown

    local chargeBarMenu = api.CreateFrame("Frame", nil, pageCooldown, "BackdropTemplate")
    chargeBarMenu:SetSize(250, 112)
    chargeBarMenu:SetPoint("TOPLEFT", chargeBarDropdown, "BOTTOMLEFT", 0, -2)
    chargeBarMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    chargeBarMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    chargeBarMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    chargeBarMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(chargeBarMenu, chargeBarDropdown)
    registerTabMenu(chargeBarMenu)
    chargeBarMenu:Hide()
    Options.chargeBarMenu = chargeBarMenu

    for index = 1, #chargeBarOptions do
        local option = chargeBarOptions[index]
        local menuButton = api.CreateFrame("Button", nil, chargeBarMenu)
        menuButton:SetSize(244, 20)
        menuButton:SetPoint("TOPLEFT", chargeBarMenu, "TOPLEFT", 3, -3 - (index - 1) * 21)
        local menuText = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        menuText:SetPoint("LEFT", menuButton, "LEFT", 6, 0)
        bindText(menuText, option.labelKey, option.fallback)
        finalizeDropdownMenuButton(menuButton, menuText, chargeBarMenu)
        menuButton:SetScript("OnClick", function()
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            if saved and saved.updateChargeBarLayout then
                local ok, state = saved.updateChargeBarLayout(option.value)
                if ok then
                    Options.refreshChargeBarDropdown()
                    if state == "updated" then
                        Options.notifyConfigChanged(false)
                    end
                end
            end
            chargeBarMenu:Hide()
        end)
    end
    chargeBarDropdown:SetScript("OnClick", function()
        if chargeBarMenu:IsShown() then
            chargeBarMenu:Hide()
        else
            closeTabMenus()
            chargeBarMenu:Show()
        end
    end)
    Options.refreshChargeBarDropdown()

    createSlider(
        pageCooldown,
        localized("EAM_CHARGE_BAR_LENGTH", "長度／環徑（圖示 %）"),
        "chargeBarLengthPercent",
        100, 250, 5, 16, -120, 250, nil, nil, "調整充能條長度佔圖示寬度的百分比", "充能條長度"
    )
    createSlider(
        pageCooldown,
        localized("EAM_CHARGE_BAR_THICKNESS", "厚度（px）"),
        "chargeBarThickness",
        4, 16, 1, 16, -175, 250, nil, nil, "調整充能條本身的粗細像素高度", "充能條粗細"
    )

    local chargeBarHint = pageCooldown:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chargeBarHint:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 16, -230)
    chargeBarHint:SetWidth(250)
    chargeBarHint:SetJustifyH("LEFT")
    bindText(
        chargeBarHint,
        "EAM_CHARGE_BAR_HINT",
        "分段代表剩餘可用次數；恢復時間只顯示於冷卻轉圈。"
    )

    local curveTitle = pageCooldown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    curveTitle:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 300, -50)
    bindText(curveTitle, "EAM_OPT_PROGRESS_CURVE_TITLE", "冷卻進度曲線模式")

    local curveOptions = {
        { value = "LINEAR", labelKey = "EAM_OPT_PROGRESS_CURVE_LINEAR", fallback = "線性均勻 (Linear)" },
        { value = "CUBIC", labelKey = "EAM_OPT_PROGRESS_CURVE_CUBIC", fallback = "三次加速衝刺 (Cubic)" },
        { value = "COSINE", labelKey = "EAM_OPT_PROGRESS_CURVE_COSINE", fallback = "餘弦平滑過渡 (Cosine)" },
    }

    local curveDropdown = api.CreateFrame("Button", nil, pageCooldown, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(curveDropdown) end
    curveDropdown:SetSize(275, 22)
    curveDropdown:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 300, -72)
    setTooltip(curveDropdown, "調整技能冷卻轉圈動畫之進度插值曲線（線性/三次加速衝刺/餘弦平滑）", "冷卻進度曲線")
    Options.curveDropdown = curveDropdown

    local curveMenu = api.CreateFrame("Frame", nil, pageCooldown, "BackdropTemplate")
    curveMenu:SetSize(275, 72)
    curveMenu:SetPoint("TOPLEFT", curveDropdown, "BOTTOMLEFT", 0, -2)
    curveMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    curveMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    curveMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    curveMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(curveMenu, curveDropdown)
    registerTabMenu(curveMenu)
    curveMenu:Hide()
    Options.curveMenu = curveMenu

    local function refreshCurveDropdown()
        local current = EAM.db and EAM.db.config and EAM.db.config.cooldownProgressCurve or "LINEAR"
        for _, opt in ipairs(curveOptions) do
            if opt.value == current then
                setWidgetText(curveDropdown, (EAM.L and EAM.L[opt.labelKey]) or opt.fallback)
                break
            end
        end
    end
    Options.refreshCurveDropdown = refreshCurveDropdown

    for index = 1, #curveOptions do
        local option = curveOptions[index]
        local menuButton = api.CreateFrame("Button", nil, curveMenu)
        menuButton:SetSize(269, 20)
        menuButton:SetPoint("TOPLEFT", curveMenu, "TOPLEFT", 3, -3 - (index - 1) * 21)
        local menuText = menuButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        menuText:SetPoint("LEFT", menuButton, "LEFT", 6, 0)
        bindText(menuText, option.labelKey, option.fallback)
        finalizeDropdownMenuButton(menuButton, menuText, curveMenu)
        menuButton:SetScript("OnClick", function()
            if EAM.db and EAM.db.config then
                EAM.db.config.cooldownProgressCurve = option.value
                refreshCurveDropdown()
                Options.notifyConfigChanged(false)
            end
            curveMenu:Hide()
        end)
    end
    curveDropdown:SetScript("OnClick", function()
        if curveMenu:IsShown() then
            curveMenu:Hide()
        else
            closeTabMenus()
            curveMenu:Show()
        end
    end)
    refreshCurveDropdown()

    Options.showAuraSwipeCb = createCheckbox(
        pageCooldown,
        localized("EAM_OPT_SHOW_AURA_SWIPE", "顯示光環倒數陰影"),
        "showAuraCooldownSwipe",
        300,
        -104,
        function()
            markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
            triggerSafeRebuild("OPTIONS_AURA_SWIPE_TOGGLED")
        end,
        localized("EAM_OPT_SHOW_AURA_SWIPE_TIP", "控制自身光環、目標光環、跨職業光環與寵物光環是否顯示倒數扇形陰影遮罩（關閉後不顯示陰影與掃描指針）"),
        localized("EAM_OPT_SHOW_AURA_SWIPE", "顯示光環倒數陰影")
    )

    Options.showCooldownSwipeCb = createCheckbox(
        pageCooldown,
        localized("EAM_OPT_SHOW_COOLDOWN_SWIPE", "顯示冷卻倒數陰影"),
        "showCooldownSwipe",
        300,
        -130,
        function()
            return false
        end,
        localized("EAM_OPT_SHOW_COOLDOWN_SWIPE_TIP", "控制技能冷卻、物品冷卻與地面效果是否顯示倒數扇形陰影遮罩（圖騰模組請於圖騰設定中獨立調整）"),
        localized("EAM_OPT_SHOW_COOLDOWN_SWIPE", "顯示冷卻倒數陰影")
    )

    Options.showCooldownEdgeCb = createCheckbox(
        pageCooldown,
        localized("EAM_OPT_SHOW_COOLDOWN_EDGE", "顯示倒數掃描指針"),
        "showCooldownEdge",
        300,
        -156,
        function()
            markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
            triggerSafeRebuild("OPTIONS_COOLDOWN_EDGE_TOGGLED")
        end,
        localized("EAM_OPT_SHOW_COOLDOWN_EDGE_TIP", "在光環與冷卻圖示的扇形倒數邊緣顯示旋轉亮光指針（關閉時僅保留純淨陰影；可搭配下方調色盤自訂指針顏色）"),
        localized("EAM_OPT_SHOW_COOLDOWN_EDGE", "顯示倒數掃描指針")
    )

    local swipeSlider = createSlider(pageCooldown, localized("EAM_OPT_SLIDER_SHADOW_ALPHA", "倒數陰影透明度 (Shadow Alpha)"), "cooldownSwipeAlpha", 0, 1, 0.05, 300, -208, 275, true, nil, "調整光環與技能冷卻圖示倒數扇形陰影遮罩的透明度 (0~100%)", "倒數陰影透明度")

    local swipeColorLabel = pageCooldown:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    swipeColorLabel:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 300, -246)
    bindText(swipeColorLabel, "EAM_OPT_SWIPE_COLOR", "扇形顏色")

    local swipeColorBtn = EAM.UI.createColorSwatchButton(pageCooldown, 20, 20, function(btn)
        local curColor = btn.currentColor or (EAM.db and EAM.db.config and EAM.db.config.cooldownSwipeColor) or { r = 0, g = 0, b = 0 }
        EAM.UI.openColorPicker({
            r = curColor.r or 0,
            g = curColor.g or 0,
            b = curColor.b or 0,
            hasOpacity = false,
            onColorChanged = function(r, g, b)
                btn:SetColor(r, g, b, 1.0)
                btn.currentColor = { r = r, g = g, b = b }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setCooldownSwipeColor then
                    saved.setCooldownSwipeColor({ r = r, g = g, b = b })
                elseif EAM.db and EAM.db.config then
                    EAM.db.config.cooldownSwipeColor = { r = r, g = g, b = b }
                end
                markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
                Options.notifyConfigChanged(false)
                triggerSafeRebuild("OPTIONS_SWIPE_COLOR_CHANGED")
                if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                    EAM.UI.Renderer.refreshPreviewLayout()
                end
            end,
            onCancel = function(prevR, prevG, prevB)
                btn:SetColor(prevR, prevG, prevB, 1.0)
                btn.currentColor = { r = prevR, g = prevG, b = prevB }
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if saved and saved.setCooldownSwipeColor then
                    saved.setCooldownSwipeColor({ r = prevR, g = prevG, b = prevB })
                elseif EAM.db and EAM.db.config then
                    EAM.db.config.cooldownSwipeColor = { r = prevR, g = prevG, b = prevB }
                end
                markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
                Options.notifyConfigChanged(false)
                triggerSafeRebuild("OPTIONS_SWIPE_COLOR_CHANGED")
                if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                    EAM.UI.Renderer.refreshPreviewLayout()
                end
            end,
        })
    end)
    swipeColorBtn:SetPoint("LEFT", swipeColorLabel, "RIGHT", 8, 0)
    setTooltip(swipeColorBtn, localized("EAM_OPT_SWIPE_COLOR_TIP", "點擊開啟調色盤，自訂光環與冷卻圖示倒數扇形陰影遮罩的顏色（預設經典黑色陰影）"), localized("EAM_OPT_SWIPE_COLOR", "扇形顏色"))

    local function refreshSwipeColorButton()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local color = (saved and saved.getCooldownSwipeColor and saved.getCooldownSwipeColor())
            or (EAM.db and EAM.db.config and EAM.db.config.cooldownSwipeColor)
            or { r = 0, g = 0, b = 0 }
        swipeColorBtn:SetColor(color.r or 0, color.g or 0, color.b or 0, 1.0)
        swipeColorBtn.currentColor = color
    end
    Options.refreshSwipeColorButton = refreshSwipeColorButton
    swipeColorBtn:SetScript("OnShow", refreshSwipeColorButton)
    refreshSwipeColorButton()

    local edgeColorLabel = pageCooldown:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    edgeColorLabel:SetPoint("TOPLEFT", pageCooldown, "TOPLEFT", 435, -246)
    bindText(edgeColorLabel, "EAM_OPT_EDGE_COLOR", "指針顏色")

    local edgeColorBtn = EAM.UI.createColorSwatchButton(pageCooldown, 20, 20, function(btn)
        local curColor = btn.currentColor or (EAM.db and EAM.db.config and EAM.db.config.cooldownEdgeColor) or { r = 1.0, g = 0.82, b = 0.0 }
        local function applyEdgeColor(r, g, b)
            btn:SetColor(r, g, b, 1.0)
            btn.currentColor = { r = r, g = g, b = b }
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            if saved and saved.setCooldownEdgeColor then
                saved.setCooldownEdgeColor({ r = r, g = g, b = b })
            elseif EAM.db and EAM.db.config then
                EAM.db.config.cooldownEdgeColor = { r = r, g = g, b = b }
            end
            markAuraSettingsDirty("OPTIONS_NATIVE_STRUCTURE_CHANGED")
            Options.notifyConfigChanged(false)
            triggerSafeRebuild("OPTIONS_EDGE_COLOR_CHANGED")
            if EAM.UI.Renderer and EAM.UI.Renderer.refreshPreviewLayout then
                EAM.UI.Renderer.refreshPreviewLayout()
            end
        end
        EAM.UI.openColorPicker({
            r = curColor.r or 1.0,
            g = curColor.g or 0.82,
            b = curColor.b or 0.0,
            hasOpacity = false,
            onColorChanged = applyEdgeColor,
            onCancel = applyEdgeColor,
        })
    end)
    edgeColorBtn:SetPoint("LEFT", edgeColorLabel, "RIGHT", 8, 0)
    setTooltip(edgeColorBtn, localized("EAM_OPT_EDGE_COLOR_TIP", "點擊開啟調色盤，自訂光環與冷卻圖示倒數掃描指針的顏色（預設經典金色；設為純白可還原暴雪原始亮光）"), localized("EAM_OPT_EDGE_COLOR", "指針顏色"))

    local function refreshEdgeColorButton()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local color = (saved and saved.getCooldownEdgeColor and saved.getCooldownEdgeColor())
            or (EAM.db and EAM.db.config and EAM.db.config.cooldownEdgeColor)
            or { r = 1.0, g = 0.82, b = 0.0 }
        edgeColorBtn:SetColor(color.r or 1.0, color.g or 0.82, color.b or 0.0, 1.0)
        edgeColorBtn.currentColor = color
    end
    Options.refreshEdgeColorButton = refreshEdgeColorButton
    edgeColorBtn:SetScript("OnShow", refreshEdgeColorButton)
    refreshEdgeColorButton()

    createCheckbox(pageCooldown, localized("EAM_OPT_RADIAL_GAUGE", "啟用 12.1 原生圓形光環倒數光圈"), "showRadialGauge", 300, -280, nil, "在光環與冷卻圖示周圍繪製 12.1 原生向量平滑消退光圈與斬殺期高亮", "原生圓形進度光圈")
    end

    -- ===================================================
    -- 【Tab 5：視覺與警示 (Visual Alerts & FX)】
    -- ===================================================
    do -- 作用域隔離：Tab 5 視覺與警示及 posFrame Show 回呼
    local pageFX = tabPages[5]

    -- 左側：光環分段層數條 (Application Bar)、持續時間條與斬殺線
    createCheckbox(pageFX, localized("EAM_OPT_AURA_STACK_BAR", "啟用光環分段層數條"), "auraStackBar", 16, -14, function(val)
        if EAM.db and EAM.db.config then
            EAM.db.config.showApplicationBar = val
        end
        triggerSafeRebuild("APPLICATION_BAR_CHANGED")
    end, "為具有堆疊層數的光環圖示顯示分段刻度層數條 (Application Bar)", "啟用光環分段層數條")

    createSlider(pageFX, localized("EAM_OPT_APPLICATION_BAR_MAX", "層數進度條上限 (applicationBarMax)"), "applicationBarMax", 1, 20, 1, 16, -58, 250, false, function(val)
        triggerSafeRebuild("APPLICATION_BAR_MAX_CHANGED")
    end, "設定光環層數進度條的最大刻度上限 (1~20)", "層數進度條上限")

    createSlider(pageFX, localized("EAM_OPT_MIN_APPLICATIONS", "最低顯示層數門檻 (minApplications)"), "minApplications", 1, 10, 1, 16, -112, 250, false, function(val)
        if EAM.db and EAM.db.config then
            EAM.db.config.applicationBarMin = val
        end
        triggerSafeRebuild("APPLICATION_BAR_MIN_CHANGED")
    end, "光環層數達到或超過此門檻時才顯示分段條，低於此層數靜默隱藏", "最低顯示層數門檻")

    createCheckbox(pageFX, localized("EAM_OPT_AURA_DURATION_BAR", "啟用光環持續時間條 (Duration Bar)"), "showDurationBar", 16, -165, function(val)
        triggerSafeRebuild("DURATION_BAR_CHANGED")
    end, localized("EAM_OPT_AURA_DURATION_BAR_TIP", "在光環圖示下方渲染 12.1.5 原生持續時間條，與頂部層數條雙軌並行"), "啟用光環持續時間條")

    createCheckbox(pageFX, localized("EAM_OPT_OVERDRIVE_GLOW", "啟用滿層過曝炫光 (ADD Overdrive)"), "overdriveGlow", 16, -195, nil, "當光環堆疊至滿層或爆發狀態時，啟用純 GPU 加法過曝炫光與 FrameLevel 圖層提權", "滿層過曝炫光")

    createCheckbox(pageFX, localized("EAM_OPT_ENABLE_EXECUTE", "啟用斬殺線"), "enableBossExecute", 16, -230, function()
        if EAM.Services and EAM.Services.ExecuteAlertService and EAM.Services.ExecuteAlertService.refreshConfig then
            EAM.Services.ExecuteAlertService.refreshConfig()
        end
    end, "啟用目標進入斬殺血量時之高亮提示與警示外框", "啟用斬殺線")
    createSlider(pageFX, localized("EAM_OPT_SLIDER_EXECUTE_LIMIT", "斬殺血量閾值 (Execute Limit)"), "bossExecuteThreshold", 0.0, 1.0, 0.05, 16, -265, 250, true, function()
        if EAM.Services and EAM.Services.ExecuteAlertService and EAM.Services.ExecuteAlertService.refreshConfig then
            EAM.Services.ExecuteAlertService.refreshConfig()
        end
    end, "設定目標斬殺血量比例門檻（例如 20% 或 35%）", "斬殺血量閾值")

    -- 右側：全螢幕閃爍、瀕死動態呼吸紅框與減益著色
    createCheckbox(pageFX, localized("EAM_OPT_SHOW_FLASH", "啟用全螢幕閃爍"), "showFlash", 300, -14, nil, "當特定重大光環觸發或進入戰鬥時，全螢幕邊緣閃爍紅框", "啟用全螢幕閃爍")

    local testFlashBtn = api.CreateFrame("Button", nil, pageFX, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(testFlashBtn) end
    testFlashBtn:SetSize(80, 22)
    testFlashBtn:SetPoint("TOPLEFT", pageFX, "TOPLEFT", 495, -12)
    bindText(testFlashBtn, "EAM_OPT_TEST_FLASH", "測試閃爍")
    setTooltip(testFlashBtn, "立即測試全螢幕邊緣閃爍紅框動畫效果", "測試閃爍")
    testFlashBtn:SetScript("OnClick", function()
        if EAM.UI.CombatFlash and EAM.UI.CombatFlash.trigger then
            EAM.UI.CombatFlash.trigger()
        end
    end)

    createCheckbox(pageFX, localized("EAM_OPT_LOW_HEALTH_FLASH", "啟用瀕死動態呼吸紅框"), "lowHealthFlash", 300, -52, nil, "血量危急時全螢幕邊緣動態呼吸閃爍，血量越低越顯著", "啟用瀕死動態呼吸紅框")
    createSlider(pageFX, localized("EAM_OPT_SLIDER_LOW_HEALTH", "瀕死危急閾值 (Low Health)"), "lowHealthThreshold", 0.1, 0.6, 0.05, 300, -95, 275, true, nil, "瀕死危急狀態之血量比例門檻（例如 35%）", "瀕死危急閾值")

    createSlider(pageFX, localized("EAM_OPT_SLIDER_DEBUFF_RED", "自身減益色度 (Self Debuff Red)"), "selfDebuffRed", 0.0, 1.0, 0.05, 300, -148, 275, true, nil, "自身受到減益效果 (Debuff) 時圖示邊框的紅色著色程度", "自身減益色度")
    createSlider(pageFX, localized("EAM_OPT_SLIDER_DEBUFF_GREEN", "目標減益色度 (Target Debuff Green)"), "targetDebuffGreen", 0.0, 1.0, 0.05, 300, -200, 275, true, nil, "目標身上為減益效果時圖示邊框的綠色著色程度", "目標減益色度")

    createCheckbox(pageFX, localized("EAM_OPT_RESOURCE_DYNAMIC_COLOR", "資源條動態色彩曲線"), "resourceDynamicColor", 300, -248, nil, "依據目前能量/怒氣百分比，透過暴雪 ColorCurveObject 動態平滑渲染顏色", "資源條動態色彩曲線")

    createSlider(pageFX, localized("EAM_OPT_AUDIO_THROTTLE", "音訊警報防洪節流 (秒)"), "audioThrottle", 0.05, 3.0, 0.05, 300, -280, 275, true, function(val)
        notifyAuraSoundChanged()
    end, localized("EAM_OPT_AUDIO_THROTTLE_TIP", "限制同一光環在指定秒數內重複觸發音效的頻率，避免高速疊層或多目標 DoT 頻繁刷新引發音效連發轟炸 (0.05s~5.0s，預設 0.3s)"), "音訊防洪節流")

    -- ---------------------------------------------------
    -- 圖示類型外框與自訂邊框色彩 (Alert Border Styles & Colors)
    -- ---------------------------------------------------
    local borderTitle = pageFX:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    borderTitle:SetPoint("TOPLEFT", pageFX, "TOPLEFT", 16, -315)
    bindText(borderTitle, "EAM_OPT_BORDER_SECTION_TITLE", "圖示類型外框與邊框色彩設定")

    local masterBorderCb = createCheckbox(
        pageFX,
        localized("EAM_OPT_SHOW_BORDER", "啟用圖示類型外框 (取消勾選則全模組無邊框)"),
        "showBorder",
        16,
        -335,
        function(val)
            if EAM.UI.AlertBorderStyles and EAM.UI.AlertBorderStyles.refreshAll then
                EAM.UI.AlertBorderStyles.refreshAll()
            end
            triggerSafeRebuild("BORDER_SETTINGS_CHANGED")
        end,
        localized("EAM_OPT_SHOW_BORDER_TIP", "為各模組告警圖示顯示區分增益、減益與冷卻類型的彩色邊框；若取消勾選則所有圖示採無邊框風格顯示"),
        "啟用圖示類型外框"
    )

    local borderItems = {
        { key = "selfHelpful", labelKey = "EAM_OPT_BORDER_SELF_HELPFUL", fallback = "自身增益邊框", col = 1, row = 1 },
        { key = "selfHarmful", labelKey = "EAM_OPT_BORDER_SELF_HARMFUL", fallback = "自身減益邊框", col = 1, row = 2 },
        { key = "targetHelpful", labelKey = "EAM_OPT_BORDER_TARGET_HELPFUL", fallback = "目標增益邊框", col = 1, row = 3 },
        { key = "targetHarmful", labelKey = "EAM_OPT_BORDER_TARGET_HARMFUL", fallback = "目標減益邊框", col = 1, row = 4 },
        { key = "spellCooldown", labelKey = "EAM_OPT_BORDER_SPELL_COOLDOWN", fallback = "技能冷卻邊框", col = 2, row = 1 },
        { key = "itemCooldown", labelKey = "EAM_OPT_BORDER_ITEM_COOLDOWN", fallback = "物品冷卻邊框", col = 2, row = 2 },
        { key = "groundEffect", labelKey = "EAM_OPT_BORDER_GROUND_EFFECT", fallback = "地面效果邊框", col = 2, row = 3 },
        { key = "petAlert", labelKey = "EAM_OPT_BORDER_PET_ALERT", fallback = "寵物告警邊框", col = 2, row = 4 },
    }

    local borderWidgets = {}
    for i = 1, #borderItems do
        local item = borderItems[i]
        local colX = (item.col == 1) and 16 or 300
        local rowY = -338 - (item.row * 26)

        local itemCb = api.CreateFrame("CheckButton", nil, pageFX, "UICheckButtonTemplate")
        itemCb:SetPoint("TOPLEFT", pageFX, "TOPLEFT", colX, rowY)
        itemCb:SetSize(22, 22)
        setTooltip(itemCb, "勾選啟用此模組之彩色邊框，取消勾選則為無邊框風格", item.fallback)
        itemCb:SetScript("OnClick", function(self)
            local en = self:GetChecked()
            local saved = EAM.Modules and EAM.Modules.SavedVariables
            if saved and saved.updateBorderEnabled then
                saved.updateBorderEnabled(item.key, en)
            elseif EAM.db and EAM.db.config then
                EAM.db.config.borderEnabled = EAM.db.config.borderEnabled or {}
                EAM.db.config.borderEnabled[item.key] = en
            end
            if EAM.UI.AlertBorderStyles and EAM.UI.AlertBorderStyles.refreshAll then
                EAM.UI.AlertBorderStyles.refreshAll()
            end
            triggerSafeRebuild("BORDER_SETTINGS_CHANGED")
        end)

        local swatch = EAM.UI.createColorSwatchButton(pageFX, 18, 18, function(btn)
            local cur = btn.currentColor or { 1, 1, 1, 1 }
            EAM.UI.openColorPicker({
                r = cur[1],
                g = cur[2],
                b = cur[3],
                a = cur[4] or 1.0,
                hasOpacity = true,
                onColorChanged = function(r, g, b, a)
                    btn:SetColor(r, g, b, a)
                    btn.currentColor = { r, g, b, a }
                    local saved = EAM.Modules and EAM.Modules.SavedVariables
                    if saved and saved.updateBorderColor then
                        saved.updateBorderColor(item.key, { r, g, b, a })
                    elseif EAM.db and EAM.db.config then
                        EAM.db.config.borderColors = EAM.db.config.borderColors or {}
                        EAM.db.config.borderColors[item.key] = { r, g, b, a }
                    end
                    if EAM.UI.AlertBorderStyles and EAM.UI.AlertBorderStyles.refreshAll then
                        EAM.UI.AlertBorderStyles.refreshAll()
                    end
                    triggerSafeRebuild("BORDER_SETTINGS_CHANGED")
                end,
                onCancel = function(pr, pg, pb, pa)
                    btn:SetColor(pr, pg, pb, pa or 1.0)
                    btn.currentColor = { pr, pg, pb, pa or 1.0 }
                    local saved = EAM.Modules and EAM.Modules.SavedVariables
                    if saved and saved.updateBorderColor then
                        saved.updateBorderColor(item.key, { pr, pg, pb, pa or 1.0 })
                    elseif EAM.db and EAM.db.config then
                        EAM.db.config.borderColors = EAM.db.config.borderColors or {}
                        EAM.db.config.borderColors[item.key] = { pr, pg, pb, pa or 1.0 }
                    end
                    if EAM.UI.AlertBorderStyles and EAM.UI.AlertBorderStyles.refreshAll then
                        EAM.UI.AlertBorderStyles.refreshAll()
                    end
                    triggerSafeRebuild("BORDER_SETTINGS_CHANGED")
                end,
            })
        end)
        swatch:SetPoint("LEFT", itemCb, "RIGHT", 4, 0)
        setTooltip(swatch, "點擊選擇此模組的外框色彩與透明度", item.fallback)

        local label = pageFX:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", swatch, "RIGHT", 6, 0)
        bindText(label, item.labelKey, item.fallback)

        borderWidgets[#borderWidgets + 1] = {
            key = item.key,
            cb = itemCb,
            swatch = swatch,
        }
    end

    local function refreshBorderControls()
        local styles = EAM.UI and EAM.UI.AlertBorderStyles
        if masterBorderCb and EAM.db and EAM.db.config then
            masterBorderCb:SetChecked(EAM.db.config.showBorder ~= false)
        end
        for _, w in ipairs(borderWidgets) do
            if w.cb and EAM.db and EAM.db.config then
                local be = EAM.db.config.borderEnabled
                w.cb:SetChecked(not be or be[w.key] ~= false)
            end
            if w.swatch and styles and styles.getColor then
                local col = styles.getColor(w.key)
                if col then
                    w.swatch:SetColor(col[1], col[2], col[3], col[4] or 1.0)
                    w.swatch.currentColor = { col[1], col[2], col[3], col[4] or 1.0 }
                end
            end
        end
    end

    local resetBorderBtn = api.CreateFrame("Button", nil, pageFX, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(resetBorderBtn) end
    resetBorderBtn:SetSize(130, 22)
    resetBorderBtn:SetPoint("TOPLEFT", pageFX, "TOPLEFT", 16, -468)
    bindText(resetBorderBtn, "EAM_OPT_BORDER_RESET_BTN", "重設邊框色彩")
    setTooltip(resetBorderBtn, "將所有圖示模組的邊框顏色恢復至系統預設值", "重設邊框色彩")
    resetBorderBtn:SetScript("OnClick", function()
        local saved = EAM.Modules and EAM.Modules.SavedVariables
        if saved and saved.resetBorderColors then
            saved.resetBorderColors()
        end
        refreshBorderControls()
        if EAM.UI.AlertBorderStyles and EAM.UI.AlertBorderStyles.refreshAll then
            EAM.UI.AlertBorderStyles.refreshAll()
        end
        triggerSafeRebuild("BORDER_SETTINGS_CHANGED")
    end)

    -- ---------------------------------------------------
    -- 斬殺／反斬殺三軌警示與全螢幕閃爍 (Execute & Reverse Execute)
    -- ---------------------------------------------------
    do
        local function refreshExecuteSvc()
            local svc = EAM.Services and EAM.Services.ExecuteAlertService
            if svc and svc.refreshConfig then
                svc.refreshConfig()
            end
            return false
        end

        createCheckbox(pageFX, localized("EAM_OPT_ENABLE_REVERSE_EXECUTE", "啟用反斬殺線"), "enableReverseExecute", 16, -496, refreshExecuteSvc, "啟用目標高血量進入反斬殺區間時的警示提醒", "啟用反斬殺線")
        createCheckbox(pageFX, localized("EAM_OPT_EXECUTE_ELITE_ONLY", "僅限首領／菁英目標"), "executeOnlyEliteOrBoss", 300, -496, refreshExecuteSvc, "僅在目標為首領或菁英單位時觸發斬殺／反斬殺警示", "僅限首領／菁英")
        createSlider(pageFX, localized("EAM_OPT_SLIDER_REVERSE_EXECUTE", "反斬殺血量閾值 (目標 >= Y%)"), "reverseExecuteThreshold", 0.50, 0.99, 0.05, 16, -536, 250, true, refreshExecuteSvc, "設定目標反斬殺血量比例門檻（例如 80%）", "反斬殺血量閾值")
        createCheckbox(pageFX, localized("EAM_OPT_EXECUTE_FLASH", "斬殺全螢幕紅金邊框"), "executeFlash", 300, -524, refreshExecuteSvc, "目標進入斬殺血量時顯示全螢幕紅金呼吸邊框", "斬殺全螢幕邊框")
        createCheckbox(pageFX, localized("EAM_OPT_REVERSE_EXECUTE_FLASH", "反斬殺全螢幕藍金邊框"), "reverseExecuteFlash", 300, -550, refreshExecuteSvc, "目標處於反斬殺血量時顯示全螢幕藍金呼吸邊框", "反斬殺全螢幕邊框")

        local moveExecBtn = api.CreateFrame("Button", nil, pageFX, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(moveExecBtn) end
        moveExecBtn:SetSize(125, 22)
        moveExecBtn:SetPoint("TOPLEFT", pageFX, "TOPLEFT", 16, -578)
        setWidgetText(moveExecBtn, "移動斬殺錨點")
        setTooltip(moveExecBtn, "切換斬殺／反斬殺獨立警示視窗的拖曳錨點 (/eam execute move)", "移動斬殺錨點")
        moveExecBtn:SetScript("OnClick", function()
            local svc = EAM.Services and EAM.Services.ExecuteAlertService
            if svc and svc.setActiveAnchors then
                local ok, reason = svc.setActiveAnchors(not svc.isMoving)
                if not ok and reason == "combatDeferred" then
                    printError("戰鬥中無法切換斬殺錨點。")
                end
            end
        end)

        local testExecBtn = api.CreateFrame("Button", nil, pageFX, "UIPanelButtonTemplate")
        if Theme and Theme.registerButton then Theme.registerButton(testExecBtn) end
        testExecBtn:SetSize(125, 22)
        testExecBtn:SetPoint("TOPLEFT", pageFX, "TOPLEFT", 150, -578)
        setWidgetText(testExecBtn, "測試斬殺預覽")
        setTooltip(testExecBtn, "立即啟動 10 秒斬殺／反斬殺視覺預覽 (/eam execute test)", "測試斬殺預覽")
        testExecBtn:SetScript("OnClick", function()
            local svc = EAM.Services and EAM.Services.ExecuteAlertService
            if svc and svc.triggerTestPreview then
                local ok, reason = svc.triggerTestPreview(10)
                if not ok and reason == "combatDeferred" then
                    printError("戰鬥中無法啟動斬殺預覽。")
                end
            end
        end)
    end

    -- 初始化分頁選取
    selectTab(1)
    Options.selectSettingsTab = selectTab

    local function onPosFrameShow()
        selectTab(currentTab or 1)
        if Options.refreshThemeDropdown then
            Options.refreshThemeDropdown()
        end
        if Options.refreshLanguageDropdown then
            Options.refreshLanguageDropdown()
        end
        if Options.refreshSoundDropdown then
            Options.refreshSoundDropdown()
        end
        if Options.refreshAuraBackendStatus then
            Options.refreshAuraBackendStatus()
        end
        if Options.refreshTimerColorControls then
            Options.refreshTimerColorControls()
        end
        if Options.refreshFontDropdown then
            Options.refreshFontDropdown()
        end
        if Options.refreshChargeBarDropdown then
            Options.refreshChargeBarDropdown()
        end
        if Options.refreshCurveDropdown then
            Options.refreshCurveDropdown()
        end
        if refreshBorderControls then
            refreshBorderControls()
        end
    end
    posFrame:HookScript("OnShow", onPosFrameShow)

    Options.posFrame = posFrame
    end


    -- ===================================================
    -- 3. Spell/Item List Frame (Right Scrolling List)
    -- ===================================================
    do -- 作用域隔離：法術與物品清單視窗
    local listFrame = api.CreateFrame("Frame", "EAM_SpellListOptionsFrame", frame, "BackdropTemplate")
    listFrame:SetFrameStrata("DIALOG")
    listFrame:SetSize(400, 600)
    listFrame:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
    listFrame:EnableMouse(true)
    listFrame:RegisterForDrag("LeftButton")
    listFrame:SetScript("OnDragStart", function() frame:StartMoving() end)
    listFrame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    listFrame:SetScript("OnHide", function()
        if EAM.UI and EAM.UI.showcaseActive then
            return
        end
        if Options.condFrame then Options.condFrame:Hide() end
        if Options.batchFrame then Options.batchFrame:Hide() end
        if EAM.UI and EAM.UI.InvalidAlertCleanup and EAM.UI.InvalidAlertCleanup.close then
            EAM.UI.InvalidAlertCleanup.close()
        end
        if EAM.UI.Renderer and EAM.UI.Renderer.setActiveAnchors then
            EAM.UI.Renderer.setActiveAnchors(nil)
        end
    end)
    listFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 }
    })
    listFrame:SetBackdropColor(0.12, 0.08, 0.06, 0.96)
    listFrame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(listFrame, "window") end
    listFrame:Hide()
    makeTitleCloseButton(listFrame, function() listFrame:Hide() end)

    local listTitle = listFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    listTitle:SetPoint("TOP", listFrame, "TOP", 0, -14)
    listTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(listTitle, "EAM_OPT_LIST_TITLE", "法術提醒清單設定")
    Options.listTitleText = listTitle

    local listInner = api.CreateFrame("Frame", nil, listFrame, "BackdropTemplate")
    listInner:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 12, -40)
    listInner:SetPoint("BOTTOMRIGHT", listFrame, "BOTTOMRIGHT", -12, 12)
    listInner:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    listInner:SetBackdropColor(0.08, 0.05, 0.03, 0.8)
    listInner:SetBackdropBorderColor(0.5, 0.35, 0.2, 0.8)
    if Theme and Theme.registerFrame then Theme.registerFrame(listInner, "panel") end

    -- 頂部批次 Action 按鈕
    local selectAllBtn = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(selectAllBtn) end
    selectAllBtn:SetSize(68, 22)
    selectAllBtn:SetPoint("TOPLEFT", listInner, "TOPLEFT", 8, -8)
    bindText(selectAllBtn, "EAM_OPT_SELECT_ALL", "全部選擇")
    setTooltip(selectAllBtn, "一鍵勾選啟用清單中的所有監控項目", "全部選擇")
    selectAllBtn:SetScript("OnClick", function() batchOperation("select") end)

    local deselectAllBtn = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(deselectAllBtn) end
    deselectAllBtn:SetSize(68, 22)
    deselectAllBtn:SetPoint("LEFT", selectAllBtn, "RIGHT", 3, 0)
    bindText(deselectAllBtn, "EAM_OPT_DESELECT_ALL", "全部取消")
    setTooltip(deselectAllBtn, "一鍵取消勾選清單中的所有監控項目", "全部取消")
    deselectAllBtn:SetScript("OnClick", function() batchOperation("deselect") end)

    local defaultsBtn = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(defaultsBtn) end
    defaultsBtn:SetSize(60, 22)
    defaultsBtn:SetPoint("LEFT", deselectAllBtn, "RIGHT", 3, 0)
    bindText(defaultsBtn, "EAM_OPT_DEFAULTS_BTN", "預設值")
    setTooltip(defaultsBtn, "自動載入當前職業之推薦常用法術監控清單", "載入預設值")
    defaultsBtn:SetScript("OnClick", function()
        if Options.currentCategory == 2 then
            print("|cff00ff96EAM|r " .. (
                EAM.L.EAM_OPT_DEFAULTS_CROSS_EMPTY
                    or "跨職業增減益不自動灌入目前職業法術；請用批次輸入加入已確認的 SpellID。"
            ))
            return
        end

        local classToken = select(2, UnitClass("player"))
        local changed = false
        local accepted = 0
        local function loadDefaultList(sourceList)
            if not sourceList then return end
            for index = 1, #sourceList do
                local spell = sourceList[index]
                local matches = (Options.currentCategory == 1 and spell.type == "aura" and spell.unit == "player")
                    or (Options.currentCategory == 3 and spell.type == "aura" and spell.unit == "target")
                    or (Options.currentCategory == 4 and spell.type == "spellCooldown")
                    or (Options.currentCategory == 6 and spell.type == "groundEffect")
                if matches then
                    local ok, _, status = addAlertToCategory(Options.currentCategory, spell.id, true)
                    if ok then
                        accepted = accepted + 1
                        if status == "added" or status == "updated" then
                            changed = true
                        end
                    end
                end
            end
        end

        if EAM.isForever and EAM.Data and EAM.Data.ForeverCatalog and type(EAM.Data.ForeverCatalog.GetDefaultAlerts) == "function" then
            loadDefaultList(EAM.Data.ForeverCatalog.GetDefaultAlerts(classToken))
        else
            local classData = EAM.Data.SpellArray and EAM.Data.SpellArray[classToken]
            if not classData then
                print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_DEFAULTS_FAIL or "未找到當前職業的預設法術配置。"))
                return
            end
            loadDefaultList(classData.general)
            for index = 1, 4 do
                loadDefaultList(classData[index])
            end
        end

        local saved = EAM.Modules and EAM.Modules.SavedVariables
        local kind = getCategoryAlertKind(Options.currentCategory)
        if saved and saved.commitAlertBatch and kind then
            saved.commitAlertBatch(kind, changed)
        end
        if changed then
            Options.notifyConfigChanged()
        end
        Options.refreshList()
        if accepted > 0 then
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_DEFAULTS_SUCCESS or "成功載入目前職業的常用預設法術。"))
        else
            print("|cff00ff96EAM|r " .. (
                EAM.L.EAM_OPT_DEFAULTS_EMPTY_CATEGORY
                    or "這個分類沒有可驗證的職業預設法術。"
            ))
        end
    end)
    local cleanupInvalidBtn = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(cleanupInvalidBtn) end
    cleanupInvalidBtn:SetSize(82, 22)
    cleanupInvalidBtn:SetPoint("LEFT", defaultsBtn, "RIGHT", 3, 0)
    bindText(cleanupInvalidBtn, "EAM_OPT_CLEANUP_INVALID", "清理無效")
    setTooltip(cleanupInvalidBtn, EAM.L.EAM_OPT_CLEANUP_INVALID_TIP or "掃描並預覽不存在或說明文字為空的無效法術／物品，確認後批次刪除", "清理無效法術")
    cleanupInvalidBtn:SetScript("OnClick", function()
        local cleanup = EAM.UI and EAM.UI.InvalidAlertCleanup
        if cleanup and type(cleanup.openForCategory) == "function" then
            cleanup.openForCategory(Options.currentCategory)
        end
    end)

    local deleteAllBtn = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(deleteAllBtn) end
    deleteAllBtn:SetSize(72, 22)
    deleteAllBtn:SetPoint("LEFT", cleanupInvalidBtn, "RIGHT", 3, 0)
    bindText(deleteAllBtn, "EAM_OPT_DELETE_ALL", "全部刪除")
    setTooltip(deleteAllBtn, "清空當前分類下的所有法術與物品監控項目", "全部刪除")
    deleteAllBtn:SetScript("OnClick", function() batchOperation("delete") end)

    -- 專精篩選下拉選單按鈕
    local specDropdown = api.CreateFrame("Button", nil, listInner, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(specDropdown) end
    specDropdown:SetSize(160, 22)
    specDropdown:SetPoint("TOPLEFT", listInner, "TOPLEFT", 8, -36)
    setTooltip(specDropdown, "依當前職業天賦專精過濾顯示專屬推薦技能清單", "天賦專精過濾")
    Options.specDropdown = specDropdown
    Options.refreshSpecDropdown()

    -- 每列欄數 (Columns per Row) 滑桿
    local columnsSlider = api.CreateFrame("Slider", nil, listInner, "OptionsSliderTemplate")
    columnsSlider:SetSize(168, 16)
    columnsSlider:SetPoint("TOPLEFT", listInner, "TOPLEFT", 180, -44)
    columnsSlider:SetMinMaxValues(1, 20)
    columnsSlider:SetValueStep(1)
    columnsSlider:SetObeyStepOnDrag(true)

    if columnsSlider.Low then columnsSlider.Low:SetText("") end
    if columnsSlider.High then columnsSlider.High:SetText("") end
    if columnsSlider.Text then columnsSlider.Text:SetText("") end

    local colValText = columnsSlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colValText:SetPoint("BOTTOMRIGHT", columnsSlider, "TOPRIGHT", 0, 3)
    colValText:SetJustifyH("RIGHT")

    local colLabel = columnsSlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    colLabel:SetPoint("BOTTOMLEFT", columnsSlider, "TOPLEFT", 0, 3)
    colLabel:SetPoint("RIGHT", colValText, "LEFT", -4, 0)
    colLabel:SetJustifyH("LEFT")
    colLabel:SetWordWrap(false)
    bindText(colLabel, "EAM_OPT_COLUMNS", "每列欄數")

    setTooltip(columnsSlider, "EAM_OPT_COLUMNS_TIP", "EAM_OPT_COLUMNS")

    columnsSlider:SetScript("OnValueChanged", function(self, val)
        val = mathFloor(val + 0.5)
        if val < 1 then val = 1 elseif val > 20 then val = 20 end
        if Options.columnsValText then
            Options.columnsValText:SetText(tostring(val))
        end
        if self.isRefreshing then return end

        local frameName = self.currentFrameName
        if not frameName then return end

        if EAM.db and EAM.db.layout then
            if not EAM.db.layout.frames then EAM.db.layout.frames = {} end
            if not EAM.db.layout.frames[frameName] then EAM.db.layout.frames[frameName] = {} end
            if EAM.db.layout.frames[frameName].columns ~= val then
                EAM.db.layout.frames[frameName].columns = val
                if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.markRevisionChanged then
                    EAM.Modules.SavedVariables.markRevisionChanged()
                end
                if EAM.UI.Renderer and EAM.UI.Renderer.requestLayout then
                    EAM.UI.Renderer.requestLayout(frameName)
                end
            end
        end
    end)

    columnsSlider:SetScript("OnShow", function()
        if Options.refreshColumnsControl then
            Options.refreshColumnsControl()
        end
    end)

    Options.columnsSlider = columnsSlider
    Options.columnsValText = colValText
    Options.refreshColumnsControl()

    local specMenu = api.CreateFrame("Frame", nil, listInner, "BackdropTemplate")
    specMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    specMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    specMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.96)
    specMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(specMenu, specDropdown)
    specMenu:Hide()

    local CLASS_TOKEN_TO_ID = {
        WARRIOR = 1,
        PALADIN = 2,
        HUNTER = 3,
        ROGUE = 4,
        PRIEST = 5,
        DEATHKNIGHT = 6,
        SHAMAN = 7,
        MAGE = 8,
        WARLOCK = 9,
        MONK = 10,
        DRUID = 11,
        DEMONHUNTER = 12,
        EVOKER = 13,
    }

    local function rebuildSpecMenu()
        if specMenu.buttons then
            for _, b in ipairs(specMenu.buttons) do b:Hide() end
        end
        specMenu.buttons = {}

        local classToken = select(2, UnitClass("player"))
        local menuItems = {
            { name = EAM.L.EAM_OPT_FILTER_ALL_VAL or "全部法術", val = nil },
            { name = EAM.L.EAM_OPT_FILTER_GENERAL or "通用技能/自訂", val = 0 }
        }
        if EAM.isForever and EAM.Data and EAM.Data.ForeverCatalog and type(EAM.Data.ForeverCatalog.GetClassSpecs) == "function" then
            local foreverSpecs = EAM.Data.ForeverCatalog.GetClassSpecs(classToken)
            if type(foreverSpecs) == "table" then
                for idx = 1, #foreverSpecs do
                    table.insert(menuItems, { name = foreverSpecs[idx], val = idx })
                end
            end
        else
            local classData = EAM.Data.SpellArray and EAM.Data.SpellArray[classToken]
            if classData and classData.specs then
                local classID = CLASS_TOKEN_TO_ID[classToken]
                for idx, specName in ipairs(classData.specs) do
                    local localizedSpecName
                    if classID and GetSpecializationInfoForClassID then
                        local _, name = GetSpecializationInfoForClassID(classID, idx)
                        if name then
                            localizedSpecName = name
                        end
                    end
                    localizedSpecName = localizedSpecName or specName
                    table.insert(menuItems, { name = localizedSpecName, val = idx })
                end
            end
        end

        local selectedName = menuItems[1] and menuItems[1].name or ""
        for index = 1, #menuItems do
            if menuItems[index].val == Options.currentSpecFilter then
                selectedName = menuItems[index].name
                break
            end
        end
        Options.currentSpecFilterName = selectedName

        local menuHeight = #menuItems * 22 + 6
        specMenu:SetSize(160, menuHeight)

        for idx, item in ipairs(menuItems) do
            local menuBtn = api.CreateFrame("Button", nil, specMenu)
            menuBtn:SetSize(154, 20)
            menuBtn:SetPoint("TOPLEFT", specMenu, "TOPLEFT", 3, -3 - (idx - 1) * 22)

            local btnText = menuBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btnText:SetPoint("LEFT", menuBtn, "LEFT", 6, 0)
            btnText:SetText(item.name)
            finalizeDropdownMenuButton(menuBtn, btnText, specMenu)

            menuBtn:SetScript("OnClick", function()
                Options.currentSpecFilter = item.val
                Options.currentSpecFilterName = item.name
                Options.refreshSpecDropdown()
                specMenu:Hide()
                Options.refreshList()
            end)
            table.insert(specMenu.buttons, menuBtn)
        end
    end

    Options.rebuildSpecMenu = rebuildSpecMenu

    specDropdown:SetScript("OnClick", function()
        if specMenu:IsShown() then
            specMenu:Hide()
        else
            rebuildSpecMenu()
            specMenu:SetPoint("TOPLEFT", specDropdown, "BOTTOMLEFT", 0, -2)
            specMenu:Show()
        end
    end)

    -- Scrolling List (適配物品與法術雙模式)
    local scrollBox = api.CreateFrame("Frame", nil, listInner, "WowScrollBoxList")
    scrollBox:SetSize(340, 360)
    scrollBox:SetPoint("TOPLEFT", listInner, "TOPLEFT", 8, -66)

    local scrollBar = api.CreateFrame("EventFrame", nil, listInner, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)

    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(32)
    view:SetElementInitializer("Frame", function(itemFrame, data)
        itemFrame:SetSize(340, 32)
        itemFrame.data = data
        
        local function updateRowHighlight(isHovered)
            local isSelected = isAlertSelected(itemFrame.data)
            if isSelected then
                if isHovered then
                    itemFrame.bg:SetColorTexture(0.22, 0.52, 0.90, 0.38)
                else
                    itemFrame.bg:SetColorTexture(0.18, 0.45, 0.80, 0.28)
                end
            else
                if isHovered then
                    itemFrame.bg:SetColorTexture(1, 1, 1, 0.08)
                else
                    itemFrame.bg:SetColorTexture(1, 1, 1, 0.02)
                end
            end
        end
        itemFrame.updateHighlight = updateRowHighlight

        if not itemFrame.initialized then
            itemFrame.initialized = true
            
            -- 半透明背景
            itemFrame.bg = itemFrame:CreateTexture(nil, "BACKGROUND")
            itemFrame.bg:SetAllPoints(itemFrame)
            itemFrame.bg:SetColorTexture(1, 1, 1, 0.02)
            
            -- Icon
            itemFrame.icon = itemFrame:CreateTexture(nil, "ARTWORK")
            itemFrame.icon:SetSize(24, 24)
            itemFrame.icon:SetPoint("LEFT", itemFrame, "LEFT", 6, 0)
            
            -- Checkbox
            itemFrame.checkbox = api.CreateFrame("CheckButton", nil, itemFrame, "UICheckButtonTemplate")
            itemFrame.checkbox:SetSize(22, 22)
            itemFrame.checkbox:SetPoint("LEFT", itemFrame.icon, "RIGHT", 6, 0)
            
            -- Spell ID Text (右側緊鄰 orderBox，絕不重疊)
            itemFrame.idText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            itemFrame.idText:SetJustifyH("RIGHT")

            -- Spell Name Text (左起 checkbox，右貼 idText，寬度動態自適應)
            itemFrame.nameText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            itemFrame.nameText:SetPoint("LEFT", itemFrame.checkbox, "RIGHT", 6, 0)
            itemFrame.nameText:SetJustifyH("LEFT")
            itemFrame.nameText:SetWordWrap(false)

            -- Red "X" Quick Delete Button
            itemFrame.delBtn = api.CreateFrame("Button", nil, itemFrame)
            itemFrame.delBtn:SetSize(16, 16)
            itemFrame.delBtn:SetPoint("RIGHT", itemFrame, "RIGHT", -6, 0)
            setTooltip(itemFrame.delBtn, "從監控清單中移除此法術/物品", "刪除監控")
            
            local delText = itemFrame.delBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            delText:SetPoint("CENTER", itemFrame.delBtn, "CENTER", 0, 0)
            delText:SetTextColor(1.0, 0.2, 0.2, 1.0)
            delText:SetText("X")
            itemFrame.delBtn.text = delText
            
            itemFrame.delBtn:SetScript("OnEnter", function(self)
                delText:SetTextColor(1.0, 0.5, 0.5, 1.0)
            end)
            itemFrame.delBtn:SetScript("OnLeave", function(self)
                delText:SetTextColor(1.0, 0.2, 0.2, 1.0)
            end)
            
            -- White Gear Button
            itemFrame.gearBtn = api.CreateFrame("Button", nil, itemFrame)
            itemFrame.gearBtn:SetSize(16, 16)
            itemFrame.gearBtn:SetPoint("RIGHT", itemFrame.delBtn, "LEFT", -4, 0)
            itemFrame.gearBtn:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
            setTooltip(itemFrame.gearBtn, "開啟此法術之進階條件（倒數、堆疊、自訂替代圖示、音效警示、冷卻覆寫等）", "條件設定")
            local gTex = itemFrame.gearBtn:GetNormalTexture()
            if gTex then
                gTex:SetVertexColor(1, 1, 1, 0.95)
            end

            -- PreRender Quick Toggle Button (預渲染快速開關按鈕)
            local prerenderBtn = api.CreateFrame("Button", nil, itemFrame, "BackdropTemplate")
            prerenderBtn:SetSize(22, 18)
            prerenderBtn:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = false, tileSize = 0, edgeSize = 8,
                insets = { left = 1, right = 1, top = 1, bottom = 1 }
            })
            local preText = prerenderBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            preText:SetPoint("CENTER", prerenderBtn, "CENTER", 0, 0)
            prerenderBtn.text = preText
            itemFrame.prerenderBtn = prerenderBtn

            -- Down Button (▼)
            itemFrame.downBtn = api.CreateFrame("Button", nil, itemFrame)
            itemFrame.downBtn:SetSize(16, 16)
            itemFrame.downBtn:SetPoint("RIGHT", itemFrame.gearBtn, "LEFT", -4, 0)
            local downText = itemFrame.downBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            downText:SetPoint("CENTER", itemFrame.downBtn, "CENTER", 0, 0)
            downText:SetText("▼")
            downText:SetTextColor(0.7, 0.8, 0.9, 1.0)
            itemFrame.downBtn.text = downText
            setTooltip(itemFrame.downBtn, EAM.L.EAM_OPT_MOVE_DOWN or "下移順位", "下移")
            itemFrame.downBtn:SetScript("OnEnter", function(self)
                downText:SetTextColor(1.0, 1.0, 1.0, 1.0)
            end)
            itemFrame.downBtn:SetScript("OnLeave", function(self)
                downText:SetTextColor(0.7, 0.8, 0.9, 1.0)
            end)

            -- Up Button (▲)
            itemFrame.upBtn = api.CreateFrame("Button", nil, itemFrame)
            itemFrame.upBtn:SetSize(16, 16)
            itemFrame.upBtn:SetPoint("RIGHT", itemFrame.downBtn, "LEFT", -4, 0)
            local upText = itemFrame.upBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            upText:SetPoint("CENTER", itemFrame.upBtn, "CENTER", 0, 0)
            upText:SetText("▲")
            upText:SetTextColor(0.7, 0.8, 0.9, 1.0)
            itemFrame.upBtn.text = upText
            setTooltip(itemFrame.upBtn, EAM.L.EAM_OPT_MOVE_UP or "上移順位", "上移")
            itemFrame.upBtn:SetScript("OnEnter", function(self)
                upText:SetTextColor(1.0, 1.0, 1.0, 1.0)
            end)
            itemFrame.upBtn:SetScript("OnLeave", function(self)
                upText:SetTextColor(0.7, 0.8, 0.9, 1.0)
            end)

            -- Location Order Input Box (自然數排序輸入/顯示框)
            local orderBox = api.CreateFrame("EditBox", nil, itemFrame)
            orderBox:SetSize(22, 18)
            orderBox:SetPoint("RIGHT", itemFrame.upBtn, "LEFT", -4, 0)
            orderBox:SetAutoFocus(false)
            orderBox:SetNumeric(true)
            orderBox:SetMaxLetters(3)
            orderBox:SetFontObject("GameFontHighlightSmall")
            orderBox:SetJustifyH("CENTER")
            
            local obBg = orderBox:CreateTexture(nil, "BACKGROUND")
            obBg:SetAllPoints(orderBox)
            obBg:SetColorTexture(0.12, 0.14, 0.18, 0.7)
            orderBox.bg = obBg

            orderBox:SetScript("OnEditFocusGained", function(self)
                obBg:SetColorTexture(0.2, 0.45, 0.7, 0.9)
                self:HighlightText()
            end)
            orderBox:SetScript("OnEditFocusLost", function(self)
                obBg:SetColorTexture(0.12, 0.14, 0.18, 0.7)
                self:HighlightText(0, 0)
            end)
            
            setTooltip(orderBox, EAM.L.EAM_OPT_LOCATION_ORDER_TIP or "在畫面排版中的順序槽位（唯一自然數 1..N）。可透過上下箭頭調整，或直接輸入數字修改。", EAM.L.EAM_OPT_LOCATION_ORDER or "排序位置")
            itemFrame.orderBox = orderBox

            -- 錨定 idText 於 orderBox 左側，nameText 於 idText 左側，徹底杜絕文字與序號重疊
            itemFrame.idText:SetPoint("RIGHT", orderBox, "LEFT", -4, 0)
            itemFrame.nameText:SetPoint("RIGHT", itemFrame.idText, "LEFT", -4, 0)
        end
        
        updateRowHighlight(false)

        -- 取得圖示與名稱
        local texture
        local name = EAM.L.EAM_OPT_UNKNOWN or "Unknown"
        local isSlotAlert = (data.slotID ~= nil) or (data.itemType == "SLOT")

        if isSlotAlert then
            local slotID = data.slotID
            local slotName = getInventorySlotDisplayName(slotID)
            local eqItemID, eqName, eqTex = getEquippedSlotInfo(slotID)
            texture = eqTex
            if eqName then
                name = slotName .. ": " .. eqName
            else
                name = slotName .. " (" .. ((EAM.L and EAM.L.EAM_SLOT_EMPTY) or "未穿戴") .. ")"
            end
        elseif data.kind == "itemCooldown" or (data.itemID and not data.spellID) then
            texture = C_Item.GetItemIconByID(data.itemID)
            name = C_Item.GetItemNameByID(data.itemID) or ((EAM.L.EAM_ITEM_PREFIX or "物品 ") .. data.itemID)
        elseif data.spellID then
            texture = C_Spell.GetSpellTexture(data.spellID)
            local spellInfo = C_Spell.GetSpellInfo(data.spellID)
            name = spellInfo and spellInfo.name or ((EAM.L.EAM_OPT_COND_SPELL_NAME or "法術 ") .. data.spellID)
            if EAM.isForever and spellInfo and spellInfo.subName and spellInfo.subName ~= "" then
                name = string.format("%s (%s)", name, spellInfo.subName)
            elseif EAM.isForever and C_Spell and C_Spell.GetSpellSubtext then
                local sub = C_Spell.GetSpellSubtext(data.spellID)
                if sub and sub ~= "" then
                    name = string.format("%s (%s)", name, sub)
                end
            end
        end
        itemFrame.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        
        -- Checkbox
        itemFrame.checkbox:SetChecked(data.enabled)
        setTooltip(itemFrame.checkbox, "勾選以啟用此項目在畫面上的告警提示", "啟用/停用")
        itemFrame.checkbox:SetScript("OnClick", function(self)
            data.enabled = self:GetChecked()
            Options.selectedAlert = data
            if Options.scrollBox and Options.scrollBox.ForEachFrame then
                Options.scrollBox:ForEachFrame(function(f)
                    if f.updateHighlight then f:updateHighlight(false) end
                end)
            end
            Options.notifyConfigChanged()
            
            local idVal = data.slotID or data.spellID or data.itemID
            if idVal and Options.addEditBox then
                Options.addEditBox:SetText(tostring(idVal))
            end
        end)
        
        if data.customName and data.customName ~= "" then
            name = string.format("%s (|cff00ff96%s|r)", name, data.customName)
        end
        itemFrame.nameText:SetText(name)
        
        -- ID
        if isSlotAlert then
            itemFrame.idText:SetText("[" .. ((EAM.L and EAM.L.EAM_SLOT_LABEL_SHORT) or "裝備:") .. " " .. data.slotID .. "]")
        else
            local showID = data.spellID or data.itemID or 0
            itemFrame.idText:SetText("[" .. showID .. "]")
        end

        -- Location Order
        itemFrame.orderBox:SetText(tostring(data.order or 1))
        itemFrame.orderBox:SetScript("OnEnterPressed", function(self)
            local num = tonumber(self:GetText())
            if num and num > 0 then
                repositionAlertOrder(data, num)
            else
                self:SetText(tostring(data.order or 1))
            end
            self:ClearFocus()
        end)
        itemFrame.orderBox:SetScript("OnEscapePressed", function(self)
            self:SetText(tostring(data.order or 1))
            self:ClearFocus()
        end)
        
        -- Del click
        itemFrame.delBtn:SetScript("OnClick", function()
            local idVal = data.slotID or data.spellID or data.itemID
            if idVal then
                Options.removeAlertFromCurrentCategory(idVal)
            end
        end)

        -- Gear click
        itemFrame.gearBtn:SetScript("OnClick", function()
            Options.selectedAlert = data
            if Options.scrollBox and Options.scrollBox.ForEachFrame then
                Options.scrollBox:ForEachFrame(function(f)
                    if f.updateHighlight then f:updateHighlight(false) end
                end)
            end
            Options.openConditionsFrame(data)
        end)

        -- 預渲染快速開關 (冷卻模組與地面效果顯示)
        local isPreRenderCategory = (Options.currentCategory == 4 or Options.currentCategory == 5 or Options.currentCategory == 6 or data.kind == "groundEffect")
        if isPreRenderCategory and itemFrame.prerenderBtn then
            itemFrame.prerenderBtn:Show()
            itemFrame.prerenderBtn:ClearAllPoints()
            itemFrame.prerenderBtn:SetPoint("RIGHT", itemFrame.gearBtn, "LEFT", -4, 0)

            itemFrame.downBtn:ClearAllPoints()
            itemFrame.downBtn:SetPoint("RIGHT", itemFrame.prerenderBtn, "LEFT", -4, 0)

            local function isPreRenderActive()
                if type(data.groundEffectPreRender) == "boolean" then
                    return data.groundEffectPreRender
                end
                if type(data.cooldownPreRender) == "boolean" then
                    return data.cooldownPreRender
                end
                local cfg = EAM.db and EAM.db.config
                if Options.currentCategory == 6 or data.kind == "groundEffect" then
                    if cfg and type(cfg.groundEffectPreRender) == "boolean" then
                        return cfg.groundEffectPreRender
                    end
                else
                    if cfg and type(cfg.cooldownPreRender) == "boolean" then
                        return cfg.cooldownPreRender
                    end
                end
                return true
            end

            local function updatePrerenderVisual(isActive)
                if isActive then
                    itemFrame.prerenderBtn:SetBackdropColor(0.08, 0.42, 0.16, 0.85)
                    itemFrame.prerenderBtn:SetBackdropBorderColor(0.25, 1.0, 0.45, 0.95)
                    itemFrame.prerenderBtn.text:SetText("|cff33ff66預|r")
                    setTooltip(itemFrame.prerenderBtn, EAM.L.EAM_OPT_PRERENDER_QUICK_TIP_ON or "預渲染佔位：已開啟（點擊切換為關閉）\n在技能或物品就緒/無冷卻時，依然在畫面上保持圖示佔位預覽。", EAM.L.EAM_OPT_PRERENDER_QUICK_TITLE or "預渲染快速開關")
                else
                    itemFrame.prerenderBtn:SetBackdropColor(0.12, 0.12, 0.12, 0.65)
                    itemFrame.prerenderBtn:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.6)
                    itemFrame.prerenderBtn.text:SetText("|cff888888預|r")
                    setTooltip(itemFrame.prerenderBtn, EAM.L.EAM_OPT_PRERENDER_QUICK_TIP_OFF or "預渲染佔位：已關閉（點擊切換為開啟）\n僅在技能或物品進入冷卻倒數時，才在畫面上顯示圖示。", EAM.L.EAM_OPT_PRERENDER_QUICK_TITLE or "預渲染快速開關")
                end
            end

            updatePrerenderVisual(isPreRenderActive())

            itemFrame.prerenderBtn:SetScript("OnClick", function()
                local nextVal = not isPreRenderActive()
                data.cooldownPreRender = nextVal
                data.groundEffectPreRender = nextVal
                local saved = EAM.Modules and EAM.Modules.SavedVariables
                if data.kind == "groundEffect" or Options.currentCategory == 6 then
                    if saved and saved.updateGroundEffectBehavior then
                        saved.updateGroundEffectBehavior(data.spellID, "groundEffectPreRender", nextVal)
                    end
                elseif data.kind == "spellCooldown" or Options.currentCategory == 4 then
                    if saved and saved.updateCooldownBehavior then
                        saved.updateCooldownBehavior(data.spellID, "cooldownPreRender", nextVal)
                    end
                elseif data.kind == "itemCooldown" or Options.currentCategory == 5 then
                    if saved and saved.updateItemCooldownBehavior then
                        local identifier = data.slotID or data.itemID or data.id
                        saved.updateItemCooldownBehavior(identifier, "cooldownPreRender", nextVal)
                    end
                end
                Options.notifyConfigChanged()
                updatePrerenderVisual(nextVal)
            end)
        elseif itemFrame.prerenderBtn then
            itemFrame.prerenderBtn:Hide()
            itemFrame.downBtn:ClearAllPoints()
            itemFrame.downBtn:SetPoint("RIGHT", itemFrame.gearBtn, "LEFT", -4, 0)
        end

        -- Up / Down click
        itemFrame.upBtn:SetScript("OnClick", function()
            moveAlertInCurrentList(data, -1)
        end)
        itemFrame.downBtn:SetScript("OnClick", function()
            moveAlertInCurrentList(data, 1)
        end)

        -- Drag and drop reordering (static handlers bound once per pooled row to eliminate closure churn)
        itemFrame.eamAlertData = data
        if not itemFrame.eamRowHandlersBound then
            itemFrame.eamRowHandlersBound = true
            itemFrame:RegisterForDrag("LeftButton")
            itemFrame:SetScript("OnDragStart", function(self)
                Options.draggingAlert = self.eamAlertData
            end)
            itemFrame:SetScript("OnReceiveDrag", function(self)
                local targetData = self.eamAlertData
                if Options.draggingAlert and targetData and Options.draggingAlert ~= targetData then
                    swapAlertsInCurrentList(Options.draggingAlert, targetData)
                    Options.draggingAlert = nil
                end
            end)
            itemFrame:SetScript("OnMouseUp", function(self, button)
                local targetData = self.eamAlertData
                if button == "RightButton" then
                    if not Options.draggingAlert and targetData then
                        local builders = EAM.UI and EAM.UI.ContextMenuBuilders
                        if builders and builders.openAlertRowMenu then
                            builders.openAlertRowMenu(self, targetData, Options.currentCategory)
                        end
                    end
                    Options.draggingAlert = nil
                    return
                end
                if Options.draggingAlert and targetData and Options.draggingAlert ~= targetData then
                    swapAlertsInCurrentList(Options.draggingAlert, targetData)
                    Options.draggingAlert = nil
                end
            end)
            -- Click row item to auto-populate Spell ID ONLY on LeftButton
            itemFrame:SetScript("OnMouseDown", function(self, button)
                if button ~= "LeftButton" then
                    return
                end
                local targetData = self.eamAlertData
                if not targetData then return end
                Options.selectedAlert = targetData
                if Options.scrollBox and Options.scrollBox.ForEachFrame then
                    Options.scrollBox:ForEachFrame(function(f)
                        if f.updateHighlight then f:updateHighlight(false) end
                    end)
                end
                local idVal = targetData.slotID or targetData.spellID or targetData.itemID
                if idVal and Options.addEditBox then
                    Options.addEditBox:SetText(tostring(idVal))
                end
            end)
        end

        -- Tooltip Hover
        itemFrame:SetScript("OnEnter", function(self)
            if self.updateHighlight then
                self:updateHighlight(true)
            else
                itemFrame.bg:SetColorTexture(1, 1, 1, 0.08)
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if isSlotAlert then
                local eqID = getEquippedSlotInfo(data.slotID)
                if eqID and eqID > 0 then
                    local ok = pcall(function() GameTooltip:SetInventoryItem("player", data.slotID) end)
                    if not ok then
                        GameTooltip:SetItemByID(eqID)
                    end
                else
                    local slotName = getInventorySlotDisplayName(data.slotID)
                    GameTooltip:SetText(slotName, 1, 0.82, 0)
                    local tipFmt = (EAM.L and EAM.L.EAM_SLOT_TIP_DESC) or "裝備欄位代碼: %d\n目前該部位未穿戴裝備。"
                    GameTooltip:AddLine(string.format(tipFmt, data.slotID), 0.8, 0.8, 0.8, true)
                end
            elseif data.kind == "itemCooldown" or (data.itemID and not data.spellID) then
                GameTooltip:SetItemByID(data.itemID)
            elseif data.spellID then
                GameTooltip:SetSpellByID(data.spellID)
            end
            GameTooltip:Show()
        end)
        itemFrame:SetScript("OnLeave", function(self)
            if self.updateHighlight then
                self:updateHighlight(false)
            else
                itemFrame.bg:SetColorTexture(1, 1, 1, 0.02)
            end
            GameTooltip:Hide()
        end)
    end)

    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
    Options.scrollBox = scrollBox

    -- 底部輸入框與 Add/Delete 按鈕 (等高、緊湊排版)
    local addEditBox = api.CreateFrame("EditBox", nil, listInner, "InputBoxTemplate")
    addEditBox:SetSize(140, 24)
    addEditBox:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 12, 38)
    addEditBox:SetAutoFocus(false)
    addEditBox:SetNumeric(true)
    setTooltip(addEditBox, "輸入要加入或刪除的法術 ID (Spell ID) 或物品 ID (Item ID)", "輸入法術/物品 ID")
    Options.addEditBox = addEditBox

    local equipSlotMenu = api.CreateFrame("Frame", "EAM_EquipSlotDropdownMenu", listInner, "BackdropTemplate")
    equipSlotMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    equipSlotMenu:SetSize(240, 260)
    equipSlotMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    equipSlotMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
    equipSlotMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(equipSlotMenu, nil)
    equipSlotMenu:Hide()

    local addBtn = createThemedButton(listInner, localized("EAM_OPT_ADD_BTN", "新增"), 158, 0, 60, 24, function()
        local idVal = tonumber(addEditBox:GetText())
        if not idVal or idVal <= 0 then
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_ERR_INVALID_ID or "請輸入正確的 ID！"))
            return
        end
        local ok, status = Options.addAlertToCurrentCategory(idVal)
        if ok or status ~= "awaitingConfirmation" then
            addEditBox:SetText("")
        end
    end, "將輸入框中的 ID 加入當前分類之監控清單", "新增監控")
    addBtn:ClearAllPoints()
    addBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 158, 38)

    local addEquipBtn
    local function populateEquipSlotMenu()
        buildScrollableDropdownMenu(
            equipSlotMenu,
            addEquipBtn,
            function()
                local list = {}
                for index = 1, #INVENTORY_SLOTS do
                    local slot = INVENTORY_SLOTS[index]
                    local slotName = getInventorySlotDisplayName(slot.id)
                    local getInvID = api.GetInventoryItemID or _G.GetInventoryItemID
                    local eqID = getInvID and getInvID("player", slot.id)
                    local eqName = nil
                    if eqID and eqID > 0 and api.C_Item and api.C_Item.GetItemInfo then
                        eqName = api.C_Item.GetItemInfo(eqID)
                    end
                    local label = string.format("[%d] %s", slot.id, slotName)
                    if eqName then
                        label = label .. " - " .. eqName
                    end
                    list[#list + 1] = {
                        value = slot.id,
                        text = label,
                    }
                end
                return list
            end,
            function(item)
                Options.addInventorySlotAlert(item.value)
                if addEditBox then addEditBox:SetText("") end
                equipSlotMenu:Hide()
            end,
            240,
            12
        )
        for _, btn in ipairs(equipSlotMenu.buttons or {}) do
            finalizeDropdownMenuButton(btn, btn.text, equipSlotMenu)
        end
    end

    addEquipBtn = createThemedButton(listInner, localized("EAM_OPT_ADD_EQUIP_BTN", "新增到裝備"), 166, 0, 82, 24, function(self)
        local idVal = tonumber(addEditBox:GetText())
        if idVal and idVal >= 1 and idVal <= 19 then
            Options.addInventorySlotAlert(idVal)
            addEditBox:SetText("")
            if equipSlotMenu:IsShown() then equipSlotMenu:Hide() end
        else
            if equipSlotMenu:IsShown() then
                equipSlotMenu:Hide()
            else
                populateEquipSlotMenu()
                equipSlotMenu:ClearAllPoints()
                equipSlotMenu:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 4)
                equipSlotMenu:Show()
                equipSlotMenu:Raise()
            end
        end
    end, "輸入 1~19 裝備欄位代號或點擊選擇部位，新增為動態穿戴物品冷卻監控", "新增到裝備")
    addEquipBtn:ClearAllPoints()
    addEquipBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 166, 38)
    Options.addEquipBtn = addEquipBtn

    local delBtn = createThemedButton(listInner, localized("EAM_OPT_DEL_BTN", "刪除"), 224, 0, 60, 24, function()
        local idVal = tonumber(addEditBox:GetText())
        if not idVal or idVal <= 0 then
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_ERR_INVALID_ID or "請輸入正確的 ID！"))
            return
        end
        Options.removeAlertFromCurrentCategory(idVal)
        addEditBox:SetText("")
    end, "將輸入框中的 ID 從當前分類中移除", "刪除監控")
    delBtn:ClearAllPoints()
    delBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 224, 38)

    local batchBtn = createThemedButton(listInner, localized("EAM_OPT_BATCH_OPEN", "批次輸入"), 290, 0, 72, 24, function()
        if Options.openBatchFrame then
            Options.openBatchFrame()
        end
    end, "開啟多行文字方塊，一次匯入、備份或管理多個法術 ID", "批次輸入")
    batchBtn:ClearAllPoints()
    batchBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 290, 38)

    addEditBox:SetScript("OnEnterPressed", function(self)
        local idVal = tonumber(self:GetText())
        if idVal and idVal > 0 then
            local ok, status = Options.addAlertToCurrentCategory(idVal)
            if ok or status ~= "awaitingConfirmation" then
                self:SetText("")
            end
        else
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_ERR_INVALID_ID or "請輸入正確的 ID！"))
        end
        self:ClearFocus()
    end)

    local descText = listInner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    descText:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 12, 12)
    descText:SetTextColor(0.8, 0.8, 0.8, 1)
    bindText(descText, "EAM_OPT_ADD_DEL_DESC", "請輸入 SpellID 或 ItemID 並點擊新增 / 刪除。")

    function Options.refreshBottomControls()
        local isItemCategory = (Options.currentCategory == 5)
        if isItemCategory then
            addEditBox:SetSize(100, 24)
            addEditBox:ClearAllPoints()
            addEditBox:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 10, 38)

            addBtn:SetSize(48, 24)
            addBtn:ClearAllPoints()
            addBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 114, 38)

            addEquipBtn:Show()
            addEquipBtn:SetSize(82, 24)
            addEquipBtn:ClearAllPoints()
            addEquipBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 166, 38)

            delBtn:SetSize(48, 24)
            delBtn:ClearAllPoints()
            delBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 252, 38)

            batchBtn:SetSize(66, 24)
            batchBtn:ClearAllPoints()
            batchBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 304, 38)

            bindText(descText, "EAM_OPT_ADD_DEL_DESC_ITEM", "輸入 ItemID 按新增；或輸入部位代號 1~19 按新增到裝備。")
        else
            if addEquipBtn then addEquipBtn:Hide() end
            if equipSlotMenu then equipSlotMenu:Hide() end

            addEditBox:SetSize(140, 24)
            addEditBox:ClearAllPoints()
            addEditBox:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 12, 38)

            addBtn:SetSize(60, 24)
            addBtn:ClearAllPoints()
            addBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 158, 38)

            delBtn:SetSize(60, 24)
            delBtn:ClearAllPoints()
            delBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 224, 38)

            batchBtn:SetSize(72, 24)
            batchBtn:ClearAllPoints()
            batchBtn:SetPoint("BOTTOMLEFT", listInner, "BOTTOMLEFT", 290, 38)

            local isAuraCategory = (Options.currentCategory <= 3)
            if isAuraCategory then
                descText:SetTextColor(1.0, 0.82, 0.2, 1.0)
                descText:SetText("※ 提醒：光環若未即時生效，請至主設定點「套用」或輸入 /reload")
            else
                descText:SetTextColor(0.8, 0.8, 0.8, 1)
                bindText(descText, "EAM_OPT_ADD_DEL_DESC", "請輸入 SpellID 或 ItemID 並點擊新增 / 刪除。")
            end
        end
    end
    Options.refreshBottomControls()

    local batchFrame = api.CreateFrame("Frame", "EAM_AlertBatchFrame", UIParent, "BackdropTemplate")
    batchFrame:SetSize(620, 460)
    batchFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    batchFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    batchFrame:SetMovable(true)
    batchFrame:EnableMouse(true)
    batchFrame:RegisterForDrag("LeftButton")
    batchFrame:SetScript("OnDragStart", function()
        if frame and frame:IsShown() then
            frame:StartMoving()
        else
            batchFrame:StartMoving()
        end
    end)
    batchFrame:SetScript("OnDragStop", function()
        if frame and frame:IsShown() then
            frame:StopMovingOrSizing()
        else
            batchFrame:StopMovingOrSizing()
        end
    end)
    batchFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    batchFrame:SetBackdropColor(0.08, 0.06, 0.05, 0.98)
    batchFrame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(batchFrame, "window") end
    makeTitleCloseButton(batchFrame, function()
        batchFrame:Hide()
    end)

    local batchTitle = batchFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    batchTitle:SetPoint("TOP", batchFrame, "TOP", 0, -16)
    bindText(batchTitle, "EAM_OPT_BATCH_TITLE", "EAM 批次法術／物品 ID")
    if Theme and Theme.registerText then Theme.registerText(batchTitle, "title") end

    local batchDescription = batchFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    batchDescription:SetPoint("TOPLEFT", batchFrame, "TOPLEFT", 18, -42)
    batchDescription:SetPoint("TOPRIGHT", batchFrame, "TOPRIGHT", -18, -42)
    batchDescription:SetJustifyH("LEFT")
    bindText(
        batchDescription,
        "EAM_OPT_BATCH_DESC",
        "每行或以分號分隔一個 ID；先載入目前清單以複製，或貼上後一鍵加入目前分類。"
    )
    if Theme and Theme.registerText then Theme.registerText(batchDescription, "body") end

    local batchScrollFrame = api.CreateFrame(
        "ScrollFrame",
        "EAM_AlertBatchScrollFrame",
        batchFrame,
        "UIPanelScrollFrameTemplate"
    )
    batchScrollFrame:SetPoint("TOPLEFT", batchFrame, "TOPLEFT", 18, -70)
    batchScrollFrame:SetPoint("BOTTOMRIGHT", batchFrame, "BOTTOMRIGHT", -40, 104)
    batchScrollFrame:EnableMouseWheel(true)
    local batchScrollBar = batchScrollFrame.ScrollBar or _G.EAM_AlertBatchScrollFrameScrollBar
    if batchScrollBar then
        batchScrollBar.scrollStep = 39
    end

    local batchEditBox = api.CreateFrame("EditBox", nil, batchScrollFrame)
    batchEditBox:SetMultiLine(true)
    batchEditBox:SetMaxLetters(65535)
    batchEditBox:SetAutoFocus(false)
    batchEditBox:SetFontObject("ChatFontNormal")
    batchEditBox:SetPoint("TOPLEFT", batchScrollFrame, "TOPLEFT", 0, 0)
    batchEditBox:SetWidth(554)
    batchEditBox:SetHeight(1)
    batchScrollFrame:SetScrollChild(batchEditBox)
    batchEditBox:SetScript("OnTextChanged", function(self)
        local fontString = type(self.GetFontString) == "function" and self:GetFontString() or nil
        local textHeight = fontString and type(fontString.GetStringHeight) == "function"
            and fontString:GetStringHeight()
            or 1
        local viewportHeight = type(batchScrollFrame.GetHeight) == "function"
            and batchScrollFrame:GetHeight()
            or 1
        self:SetHeight(math.max(viewportHeight, textHeight + 12))
        batchScrollFrame:UpdateScrollChildRect()
    end)
    batchEditBox:SetScript("OnCursorChanged", function(_, _, y, _, height)
        if type(y) ~= "number" or type(height) ~= "number" then return end
        local current = batchScrollFrame:GetVerticalScroll() or 0
        local viewportHeight = batchScrollFrame:GetHeight() or 0
        local cursorTop = -y
        local cursorBottom = cursorTop + height
        local target = current
        if cursorTop < current then
            target = cursorTop
        elseif cursorBottom > current + viewportHeight then
            target = cursorBottom - viewportHeight
        end
        local maximum = batchScrollFrame:GetVerticalScrollRange() or 0
        target = math.max(0, math.min(maximum, target))
        if target ~= current then
            batchScrollFrame:SetVerticalScroll(target)
        end
    end)
    batchEditBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        batchFrame:Hide()
    end)

    local batchStatusText = batchFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    batchStatusText:SetPoint("BOTTOMLEFT", batchFrame, "BOTTOMLEFT", 18, 72)
    batchStatusText:SetPoint("BOTTOMRIGHT", batchFrame, "BOTTOMRIGHT", -18, 72)
    batchStatusText:SetJustifyH("LEFT")
    if Theme and Theme.registerText then Theme.registerText(batchStatusText, "body") end

    local function setBatchStatus(key, fallback, ...)
        local formatValue = (EAM.L and EAM.L[key]) or fallback
        batchStatusText:SetText(string.format(formatValue, ...))
    end

    local function loadBatchCurrent()
        local category = Options.batchCategory or Options.currentCategory
        batchEditBox:SetText(Options.buildCurrentCategoryIDText(category))
        batchScrollFrame:SetVerticalScroll(0)
        setBatchStatus("EAM_OPT_BATCH_LOADED", "已載入目前清單，可按全選複製。")
    end

    local function makeBatchButton(key, fallback, width, point, handler, tooltipText, tooltipTitle)
        local button = api.CreateFrame("Button", nil, batchFrame, "UIPanelButtonTemplate")
        button:SetSize(width, 26)
        button:SetPoint(unpack(point))
        bindText(button, key, fallback)
        button:SetScript("OnClick", handler)
        if tooltipText then
            setTooltip(button, tooltipText, tooltipTitle or fallback)
        end
        if Theme and Theme.registerButton then Theme.registerButton(button) end
        return button
    end

    makeBatchButton(
        "EAM_OPT_BATCH_LOAD",
        "載入目前清單",
        108,
        { "BOTTOMLEFT", batchFrame, "BOTTOMLEFT", 18, 24 },
        loadBatchCurrent,
        "讀取當前分類已啟用的所有法術 ID 至多行文字框中",
        "載入目前清單"
    )
    makeBatchButton(
        "EAM_OPT_BATCH_SELECT",
        "全選複製",
        90,
        { "LEFT", batchFrame, "BOTTOMLEFT", 132, 24 },
        function()
            local ok = EAM.Util and EAM.Util.prepareEditBoxManualCopy
                and EAM.Util.prepareEditBoxManualCopy(batchEditBox)
            if not ok then
                setBatchStatus("EAM_OPT_BATCH_COPY_FAILED", "無法自動選取，請按 Ctrl+A、Ctrl+C。")
            end
        end,
        "全選輸入框中的所有文字以便按 Ctrl+C 複製分享",
        "全選複製"
    )
    makeBatchButton(
        "EAM_OPT_BATCH_ADD",
        "一鍵加入",
        90,
        { "LEFT", batchFrame, "BOTTOMLEFT", 228, 24 },
        function()
            local ok, report = Options.applyBatchIDs(
                Options.batchCategory or Options.currentCategory,
                batchEditBox:GetText()
            )
            if not ok then
                setBatchStatus("EAM_OPT_BATCH_EMPTY", "沒有可加入的有效 ID。")
                return
            end
            setBatchStatus(
                "EAM_OPT_BATCH_RESULT",
                "完成：新增 %d、更新 %d、未變更 %d、無效 %d、移至跨職業 %d。",
                report.added,
                report.updated,
                report.unchanged,
                report.invalid,
                report.reclassified
            )
        end,
        "解析並將輸入框中的所有 ID 批次新增至當前分類",
        "一鍵加入"
    )
    makeBatchButton(
        "EAM_OPT_BATCH_CLEAR",
        "清空",
        70,
        { "LEFT", batchFrame, "BOTTOMLEFT", 324, 24 },
        function()
            batchEditBox:SetText("")
            batchStatusText:SetText("")
        end,
        "清空多行輸入框中的所有文字",
        "清空"
    )
    makeBatchButton(
        "EAM_OPT_BATCH_CLOSE",
        "關閉",
        70,
        { "BOTTOMRIGHT", batchFrame, "BOTTOMRIGHT", -18, 24 },
        function()
            batchEditBox:ClearFocus()
            batchFrame:Hide()
        end,
        "關閉批次輸入視窗",
        "關閉"
    )

    function Options.openBatchFrame()
        if api.InCombatLockdown and api.InCombatLockdown() then
            print("|cff00ff96EAM|r " .. (
                EAM.L.EAM_OPT_BATCH_COMBAT
                    or "戰鬥中不開啟批次輸入視窗。"
            ))
            return false, "combatBlocked"
        end
        Options.batchCategory = Options.currentCategory
        loadBatchCurrent()
        if listFrame and listFrame:IsShown() then
            batchFrame:ClearAllPoints()
            batchFrame:SetPoint("TOPLEFT", listFrame, "TOPRIGHT", 2, 0)
        else
            batchFrame:ClearAllPoints()
            batchFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
        batchFrame:Show()
        batchFrame:Raise()
        return true
    end

    if type(UISpecialFrames) == "table" then
        UISpecialFrames[#UISpecialFrames + 1] = "EAM_AlertBatchFrame"
    end
    batchFrame:Hide()
    Options.batchFrame = batchFrame
    Options.batchScrollFrame = batchScrollFrame
    Options.batchEditBox = batchEditBox
    Options.batchStatusText = batchStatusText
    Options.listFrame = listFrame
    end

    -- ===================================================
    -- 3.5 Non-Class Spell Confirm Dialog (Popup Sub-Window)
    -- ===================================================
    do -- 作用域隔離：非本職業法術確認彈窗
    local confirmNonClassFrame = api.CreateFrame("Frame", "EAM_ConfirmNonClassSpellFrame", UIParent, "BackdropTemplate")
    confirmNonClassFrame:SetSize(420, 165)
    confirmNonClassFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    confirmNonClassFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    confirmNonClassFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    confirmNonClassFrame:SetBackdropColor(0.12, 0.08, 0.06, 0.98)
    confirmNonClassFrame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(confirmNonClassFrame, "window") end
    confirmNonClassFrame:Hide()
    confirmNonClassFrame:SetMovable(true)
    confirmNonClassFrame:EnableMouse(true)
    confirmNonClassFrame:RegisterForDrag("LeftButton")
    confirmNonClassFrame:SetScript("OnDragStart", function()
        confirmNonClassFrame:StartMoving()
    end)
    confirmNonClassFrame:SetScript("OnDragStop", function()
        confirmNonClassFrame:StopMovingOrSizing()
    end)
    makeTitleCloseButton(confirmNonClassFrame, function()
        confirmNonClassFrame:Hide()
    end)

    local confirmTitle = confirmNonClassFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    confirmTitle:SetPoint("TOP", confirmNonClassFrame, "TOP", 0, -16)
    bindText(confirmTitle, "EAM_OPT_CONFIRM_TITLE", "跨職業法術確認")
    if Theme and Theme.registerText then Theme.registerText(confirmTitle, "title") end

    local confirmIcon = confirmNonClassFrame:CreateTexture(nil, "ARTWORK")
    confirmIcon:SetSize(36, 36)
    confirmIcon:SetPoint("TOPLEFT", confirmNonClassFrame, "TOPLEFT", 24, -46)
    confirmNonClassFrame.icon = confirmIcon

    local confirmNameText = confirmNonClassFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    confirmNameText:SetPoint("TOPLEFT", confirmIcon, "TOPRIGHT", 12, 0)
    confirmNameText:SetPoint("RIGHT", confirmNonClassFrame, "RIGHT", -24, 0)
    confirmNameText:SetJustifyH("LEFT")
    confirmNonClassFrame.nameText = confirmNameText

    local confirmIDText = confirmNonClassFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    confirmIDText:SetPoint("TOPLEFT", confirmNameText, "BOTTOMLEFT", 0, -4)
    confirmIDText:SetJustifyH("LEFT")
    confirmNonClassFrame.idText = confirmIDText

    local confirmPromptText = confirmNonClassFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    confirmPromptText:SetPoint("TOPLEFT", confirmIcon, "BOTTOMLEFT", 0, -14)
    confirmPromptText:SetPoint("RIGHT", confirmNonClassFrame, "RIGHT", -24, 0)
    confirmPromptText:SetJustifyH("LEFT")
    confirmPromptText:SetWordWrap(true)
    bindText(confirmPromptText, "EAM_OPT_CONFIRM_NON_CLASS_SPELL", "這個 SPELL ID 可能不是你的職業專屬，你仍要加入嗎？")
    if Theme and Theme.registerText then Theme.registerText(confirmPromptText, "body") end
    confirmNonClassFrame.promptText = confirmPromptText

    local pendingSpellID = nil

    confirmNonClassFrame:SetScript("OnHide", function()
        pendingSpellID = nil
    end)

    local confirmBtn = createThemedButton(
        confirmNonClassFrame,
        localized("EAM_OPT_CONFIRM_BTN", "確定"),
        0,
        0,
        100,
        24,
        function()
            if pendingSpellID then
                local targetID = pendingSpellID
                pendingSpellID = nil
                confirmNonClassFrame:Hide()
                Options.addAlertToCurrentCategory(targetID, true)
                if Options.addEditBox then
                    Options.addEditBox:SetText("")
                end
            else
                confirmNonClassFrame:Hide()
            end
        end,
        "確認將此非本職業法術強制加入目前清單",
        "確認加入"
    )
    confirmBtn:ClearAllPoints()
    confirmBtn:SetPoint("BOTTOMRIGHT", confirmNonClassFrame, "BOTTOM", -15, 18)

    local cancelBtn = createThemedButton(
        confirmNonClassFrame,
        localized("EAM_OPT_CANCEL_BTN", "取消"),
        0,
        0,
        100,
        24,
        function()
            pendingSpellID = nil
            confirmNonClassFrame:Hide()
        end,
        "取消加入此法術",
        "取消"
    )
    cancelBtn:ClearAllPoints()
    cancelBtn:SetPoint("BOTTOMLEFT", confirmNonClassFrame, "BOTTOM", 15, 18)

    function confirmNonClassFrame.showDialog(spellID)
        spellID = tonumber(spellID)
        if not spellID or spellID <= 0 then return end

        pendingSpellID = spellID

        local spellInfo = getSafeSpellInfo(spellID)
        if not spellInfo and api and api.C_Spell and type(api.C_Spell.GetSpellInfo) == "function" then
            local ok, sInfo = pcall(api.C_Spell.GetSpellInfo, spellID)
            if ok and type(sInfo) == "table" then
                spellInfo = sInfo
            end
        end

        local icon = (spellInfo and (spellInfo.iconID or spellInfo.originalIconID))
        if not icon and api and api.C_Spell and type(api.C_Spell.GetSpellTexture) == "function" then
            local ok, tex = pcall(api.C_Spell.GetSpellTexture, spellID)
            if ok and tex then
                icon = tex
            end
        end
        confirmIcon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")

        local name = (spellInfo and spellInfo.name) or (tostring(spellID))
        if EAM.isForever and spellInfo and spellInfo.subName and spellInfo.subName ~= "" then
            name = string.format("%s (%s)", name, spellInfo.subName)
        elseif EAM.isForever and api and api.C_Spell and api.C_Spell.GetSpellSubtext then
            local sub = api.C_Spell.GetSpellSubtext(spellID)
            if sub and sub ~= "" then
                name = string.format("%s (%s)", name, sub)
            end
        end
        confirmNameText:SetText(name)

        local idStr = string.format(EAM.L.EAM_OPT_COND_SPELL_ID_FORMAT or "Spell ID: %d", spellID)
        confirmIDText:SetText(idStr)

        confirmNonClassFrame:Show()
        confirmNonClassFrame:Raise()
    end

    if type(UISpecialFrames) == "table" then
        UISpecialFrames[#UISpecialFrames + 1] = "EAM_ConfirmNonClassSpellFrame"
    end
    Options.confirmNonClassFrame = confirmNonClassFrame
    end

    -- ===================================================
    -- 4. Spell Conditions Frame (Popup Sub-Window)
    -- ===================================================
    do -- 作用域隔離：進階法術條件設定視窗
    local condFrame = api.CreateFrame("Frame", "EAM_SpellConditionsFrame", UIParent, "BackdropTemplate")
    condFrame:SetSize(360, 680)
    condFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    condFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    condFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 }
    })
    condFrame:SetBackdropColor(0.15, 0.1, 0.08, 0.98)
    condFrame:SetBackdropBorderColor(0.8, 0.6, 0.4, 1)
    if Theme and Theme.registerFrame then Theme.registerFrame(condFrame, "window") end
    condFrame:Hide()
    condFrame:SetMovable(true)
    condFrame:EnableMouse(true)
    condFrame:RegisterForDrag("LeftButton")
    condFrame:SetScript("OnDragStart", function()
        if frame and frame:IsShown() then
            frame:StartMoving()
        else
            condFrame:StartMoving()
        end
    end)
    condFrame:SetScript("OnDragStop", function()
        if frame and frame:IsShown() then
            frame:StopMovingOrSizing()
        else
            condFrame:StopMovingOrSizing()
        end
    end)
    makeTitleCloseButton(condFrame, function()
        if condFrame.groupMenu then condFrame.groupMenu:Hide() end
        if condFrame.itemSlotMenu then condFrame.itemSlotMenu:Hide() end
        if condFrame.auraSoundMenu then condFrame.auraSoundMenu:Hide() end
        condFrame:Hide()
    end)

    -- Spell Icon 大圖標
    local condIcon = condFrame:CreateTexture(nil, "ARTWORK")
    condIcon:SetSize(48, 48)
    condIcon:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -20)
    condFrame.icon = condIcon

    -- Spell Name Plate
    local condNameFrame = api.CreateFrame("Frame", nil, condFrame, "BackdropTemplate")
    condNameFrame:SetSize(232, 24)
    condNameFrame:SetPoint("LEFT", condIcon, "RIGHT", 10, 10)
    condNameFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    condNameFrame:SetBackdropColor(0.6, 0.1, 0.1, 0.8)
    condNameFrame:SetBackdropBorderColor(0.8, 0.4, 0.4, 1)

    local condNameText = condNameFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    condNameText:SetPoint("LEFT", condNameFrame, "LEFT", 8, 0)
    condNameText:SetText(EAM.L.EAM_OPT_COND_SPELL_NAME or "法術名稱")
    condFrame.nameText = condNameText

    local condIDText = condFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    condIDText:SetPoint("TOPLEFT", condNameFrame, "BOTTOMLEFT", 2, -4)
    condIDText:SetText(string.format(EAM.L.EAM_OPT_COND_SPELL_ID_FORMAT or "Spell ID: %d", 0))
    condFrame.idText = condIDText

    -- 所屬群組多選下拉選單 (Group Multi-select Dropdown)
    local groupSelectLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    groupSelectLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -70)
    bindText(groupSelectLabel, "EAM_GROUP_ASSIGN_LABEL", "所屬群組 (可複選):")
    condFrame.groupSelectLabel = groupSelectLabel

    local groupDropdown = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(groupDropdown) end
    groupDropdown:SetSize(315, 22)
    groupDropdown:SetPoint("TOPLEFT", groupSelectLabel, "BOTTOMLEFT", 0, -3)
    setTooltip(groupDropdown, "點擊展開選單，為此技能複選歸屬戰術群組或自訂群組", "所屬群組")
    condFrame.groupDropdown = groupDropdown

    local groupMenu = api.CreateFrame("Frame", "EAM_CondGroupDropdownMenu", condFrame, "BackdropTemplate")
    groupMenu:SetPoint("TOPLEFT", groupDropdown, "BOTTOMLEFT", 0, -2)
    groupMenu:SetSize(315, 160)
    groupMenu:SetFrameStrata("TOOLTIP")
    groupMenu:SetClampedToScreen(true)
    groupMenu:Hide()
    if Theme and Theme.applyContainerBackground then
        Theme.applyContainerBackground(groupMenu, true)
    else
        groupMenu:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 12, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        groupMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
        groupMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    end
    registerDropdownMenu(groupMenu, groupDropdown)
    condFrame.groupMenu = groupMenu

    local function updateGroupDropdownText(alertData)
        if not alertData or not groupDropdown then return end
        local GroupService = EAM.Services and EAM.Services.GroupService
        local groups = GroupService and GroupService.getGroups and GroupService.getGroups() or {}
        local selectedNames = {}
        if type(alertData.groups) == "table" and #alertData.groups > 0 then
            for _, g in ipairs(groups) do
                for _, gid in ipairs(alertData.groups) do
                    if gid == g.id then
                        local gName = g.nameKey and EAM.L and EAM.L[g.nameKey] or g.name or g.id
                        selectedNames[#selectedNames + 1] = tostring(gName)
                        break
                    end
                end
            end
        end
        local noneText = (EAM.L and EAM.L.EAM_GROUP_NONE) or "(未指定群組)"
        local selectedFmt = (EAM.L and EAM.L.EAM_GROUP_SELECTED_COUNT) or "已選 %d 個群組"
        if #selectedNames == 0 then
            groupDropdown:SetText(tostring(noneText))
        elseif #selectedNames <= 2 then
            groupDropdown:SetText(table.concat(selectedNames, ", "))
        else
            groupDropdown:SetText(string.format(selectedFmt, #selectedNames))
        end
    end
    condFrame.updateGroupDropdownText = updateGroupDropdownText

    local function populateGroupMenu(alertData)
        if not alertData then return end
        local GroupService = EAM.Services and EAM.Services.GroupService
        local groups = GroupService and GroupService.getGroups and GroupService.getGroups() or {}
        
        local menuWidth = 315
        local itemHeight = 22
        local maxVisible = 7
        local visibleCount = math.min(#groups, maxVisible)
        groupMenu:SetSize(menuWidth, math.max(30, visibleCount * itemHeight + 8))

        local buttons = groupMenu.buttons or {}
        groupMenu.buttons = buttons

        for i = 1, #buttons do
            buttons[i]:Hide()
        end

        for idx, g in ipairs(groups) do
            local btn = buttons[idx]
            if not btn then
                btn = api.CreateFrame("Button", nil, groupMenu)
                btn:SetSize(menuWidth - 10, itemHeight)
                
                local icon = btn:CreateTexture(nil, "ARTWORK")
                icon:SetSize(16, 16)
                icon:SetPoint("LEFT", btn, "LEFT", 6, 0)
                icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                btn.icon = icon

                local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                text:SetPoint("RIGHT", btn, "RIGHT", -30, 0)
                text:SetJustifyH("LEFT")
                btn.text = text

                local cb = api.CreateFrame("CheckButton", nil, btn, "UICheckButtonTemplate")
                cb:SetSize(18, 18)
                cb:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
                btn.cb = cb

                finalizeDropdownMenuButton(btn, text, groupMenu)
                buttons[idx] = btn
            end

            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", groupMenu, "TOPLEFT", 5, -4 - (idx - 1) * itemHeight)
            btn.icon:SetTexture(g.icon or 134400)
            local gName = g.nameKey and EAM.L and EAM.L[g.nameKey] or g.name or g.id
            btn.text:SetText(gName)

            local isSelected = false
            if type(alertData.groups) == "table" then
                for _, gid in ipairs(alertData.groups) do
                    if gid == g.id then
                        isSelected = true
                        break
                    end
                end
            end
            btn.cb:SetChecked(isSelected)

            local function toggle()
                if GroupService and GroupService.toggleSpellGroup then
                    GroupService.toggleSpellGroup(alertData, g.id)
                end
                populateGroupMenu(alertData)
                updateGroupDropdownText(alertData)
            end

            btn:SetScript("OnClick", toggle)
            btn.cb:SetScript("OnClick", toggle)
            btn:Show()
        end
    end

    groupDropdown:SetScript("OnClick", function()
        if groupMenu:IsShown() then
            groupMenu:Hide()
        else
            if condFrame.auraSoundMenu then condFrame.auraSoundMenu:Hide() end
            populateGroupMenu(Options.currentEditingAlert)
            groupMenu:Show()
        end
    end)

    -- Sliders (左側排版，Label 偏上 5px 防重疊，雙錨點拘束)
    local stackSlider = api.CreateFrame("Slider", nil, condFrame, "OptionsSliderTemplate")
    stackSlider:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -135)
    stackSlider:SetMinMaxValues(0, 10)
    stackSlider:SetValueStep(1)
    stackSlider:SetObeyStepOnDrag(true)
    stackSlider:SetSize(130, 16)
    setTooltip(stackSlider, "當光環堆疊層數達到或超過此數值時才顯示提醒（0 表示無限制）", "堆疊層數閾值")
    local stackVal = stackSlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    stackVal:SetPoint("BOTTOMRIGHT", stackSlider, "TOPRIGHT", 0, 5)
    stackVal:SetJustifyH("RIGHT")
    local stackLabel = stackSlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    stackLabel:SetPoint("BOTTOMLEFT", stackSlider, "TOPLEFT", 0, 5)
    stackLabel:SetPoint("RIGHT", stackVal, "LEFT", -4, 0)
    stackLabel:SetJustifyH("LEFT")
    stackLabel:SetWordWrap(false)
    bindText(stackLabel, "EAM_OPT_COND_STACK", "堆疊層數閾值")
    stackSlider:SetScript("OnValueChanged", function(self, val)
        stackVal:SetText(mathFloor(val))
    end)
    condFrame.stackSlider = stackSlider

    local glowSlider = api.CreateFrame("Slider", nil, condFrame, "OptionsSliderTemplate")
    glowSlider:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -190)
    glowSlider:SetMinMaxValues(0, 10)
    glowSlider:SetValueStep(1)
    glowSlider:SetObeyStepOnDrag(true)
    glowSlider:SetSize(130, 16)
    setTooltip(glowSlider, "當光環堆疊層數達到此數值時觸發外框高亮流光動畫", "堆疊高亮閾值")
    local glowVal = glowSlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    glowVal:SetPoint("BOTTOMRIGHT", glowSlider, "TOPRIGHT", 0, 5)
    glowVal:SetJustifyH("RIGHT")
    local glowLabel = glowSlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    glowLabel:SetPoint("BOTTOMLEFT", glowSlider, "TOPLEFT", 0, 5)
    glowLabel:SetPoint("RIGHT", glowVal, "LEFT", -4, 0)
    glowLabel:SetJustifyH("LEFT")
    glowLabel:SetWordWrap(false)
    bindText(glowLabel, "EAM_OPT_COND_GLOW", "堆疊高亮閾值")
    glowSlider:SetScript("OnValueChanged", function(self, val)
        glowVal:SetText(mathFloor(val))
    end)
    condFrame.glowSlider = glowSlider

    local redLimitSlider = api.CreateFrame("Slider", nil, condFrame, "OptionsSliderTemplate")
    redLimitSlider:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -245)
    redLimitSlider:SetMinMaxValues(0, 10)
    redLimitSlider:SetValueStep(1)
    redLimitSlider:SetObeyStepOnDrag(true)
    redLimitSlider:SetSize(130, 16)
    setTooltip(redLimitSlider, "剩餘秒數低於此數值時倒數數字變為紅色警戒顯示", "倒數紅字限制")
    local redLimitVal = redLimitSlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    redLimitVal:SetPoint("BOTTOMRIGHT", redLimitSlider, "TOPRIGHT", 0, 5)
    redLimitVal:SetJustifyH("RIGHT")
    local redLimitLabel = redLimitSlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    redLimitLabel:SetPoint("BOTTOMLEFT", redLimitSlider, "TOPLEFT", 0, 5)
    redLimitLabel:SetPoint("RIGHT", redLimitVal, "LEFT", -4, 0)
    redLimitLabel:SetJustifyH("LEFT")
    redLimitLabel:SetWordWrap(false)
    bindText(redLimitLabel, "EAM_OPT_COND_RED_LIMIT", "倒數紅字限制 (秒)")
    redLimitSlider:SetScript("OnValueChanged", function(self, val)
        redLimitVal:SetText(mathFloor(val))
    end)
    condFrame.redLimitSlider = redLimitSlider

    local redColorBtn = EAM.UI.createColorSwatchButton(condFrame, 20, 20, function(btn)
        local currentColor = btn.currentColor or { 1.0, 0.15, 0.15, 1.0 }
        EAM.UI.openColorPicker({
            r = currentColor[1],
            g = currentColor[2],
            b = currentColor[3],
            a = currentColor[4] or 1.0,
            onColorChanged = function(r, g, b, a)
                btn:SetColor(r, g, b, a)
                btn.currentColor = { r, g, b, a }
            end,
        })
    end)
    redColorBtn:SetPoint("LEFT", redLimitSlider, "RIGHT", 8, -2)
    setTooltip(redColorBtn, "點擊開啟調色盤，自訂此技能在剩餘秒數低於門檻時的警示字體顏色（預設紅色）", "警戒字體顏色")
    condFrame.redColorBtn = redColorBtn

    local prioritySlider = api.CreateFrame("Slider", nil, condFrame, "OptionsSliderTemplate")
    prioritySlider:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -300)
    prioritySlider:SetMinMaxValues(1, 20)
    prioritySlider:SetValueStep(1)
    prioritySlider:SetObeyStepOnDrag(true)
    prioritySlider:SetSize(130, 16)
    setTooltip(prioritySlider, "決定多個告警圖示並存時的排序優先權重（數值越大越靠前）", "排序優先級")
    local priorityVal = prioritySlider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    priorityVal:SetPoint("BOTTOMRIGHT", prioritySlider, "TOPRIGHT", 0, 5)
    priorityVal:SetJustifyH("RIGHT")
    local priorityLabel = prioritySlider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    priorityLabel:SetPoint("BOTTOMLEFT", prioritySlider, "TOPLEFT", 0, 5)
    priorityLabel:SetPoint("RIGHT", priorityVal, "LEFT", -4, 0)
    priorityLabel:SetJustifyH("LEFT")
    priorityLabel:SetWordWrap(false)
    bindText(priorityLabel, "EAM_OPT_COND_PRIORITY", "排序優先級 (Priority)")
    prioritySlider:SetScript("OnValueChanged", function(self, val)
        priorityVal:SetText(mathFloor(val))
    end)
    condFrame.prioritySlider = prioritySlider

    -- Checkboxes (右側排版)
    local fromPlayerCb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    fromPlayerCb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -131)
    fromPlayerCb.text = fromPlayerCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fromPlayerCb.text:SetPoint("LEFT", fromPlayerCb, "RIGHT", 4, 1)
    bindText(fromPlayerCb.text, "EAM_OPT_COND_PLAYER_ONLY", "僅監控自己施放")
    setTooltip(fromPlayerCb, "勾選時僅監控由玩家自己施放的光環，忽略其他玩家施放的相同技能", "僅監控自己施放")
    condFrame.fromPlayerCb = fromPlayerCb

    local auraPolarityBtn = createThemedButton(condFrame, "", 175, -156, 160, 22, function(self)
        if self.eamValue == nil then
            self.eamValue = "HELPFUL"
        elseif self.eamValue == "HELPFUL" then
            self.eamValue = "HARMFUL"
        else
            self.eamValue = nil
        end
        if Options.refreshAuraBehaviorControls then
            Options.refreshAuraBehaviorControls()
        end
    end, localized("EAM_OPT_COND_AURA_POLARITY_TIP", "切換此單筆光環的過濾極性（預設 / 增益 HELPFUL / 減益 HARMFUL）。\n注意：自身一般戰鬥減益受暴雪政策限制由「自身減益預渲染群組」自動顯示；此處設為減益主要用於目標減益或暴雪豁免之 NeverSecret 自身減益（如疲倦/心滿意足）。"), localized("EAM_OPT_COND_AURA_POLARITY", "光環極性"))
    auraPolarityBtn:Hide()
    condFrame.auraPolarityBtn = auraPolarityBtn

    condFrame.cooldownBehaviorButtons = {}
    for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
        local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
        local button = createThemedButton(
            condFrame,
            "",
            175,
            -131 - (index - 1) * 34,
            160,
            26,
            function(self)
                if definition.isBinary then
                    self.eamValue = not (self.eamValue == true)
                else
                    if self.eamValue == nil then
                        self.eamValue = true
                    elseif self.eamValue == true then
                        self.eamValue = false
                    else
                        self.eamValue = nil
                    end
                end
                Options.refreshCooldownBehaviorControls()
            end,
            "自訂此技能之冷卻狀態判斷行為（預設/強制啟用/強制停用）",
            "冷卻行為覆寫"
        )
        button.eamBehaviorField = definition.field
        button.eamValue = nil
        condFrame.cooldownBehaviorButtons[definition.field] = button
    end

    local valTitle = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    valTitle:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -184)
    valTitle:SetTextColor(0.95, 0.85, 0.4, 1.0)
    bindText(valTitle, "EAM_OPT_COND_VAL_TITLE", "顯示光環細部數值:")
    condFrame.valTitle = valTitle

    local val1Cb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    val1Cb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -200)
    val1Cb.text = val1Cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val1Cb.text:SetPoint("LEFT", val1Cb, "RIGHT", 4, 1)
    bindText(val1Cb.text, "EAM_OPT_COND_VAL1", "顯示數值 1 (Value 1)")
    setTooltip(val1Cb, "在圖示旁顯示暴雪光環數據中的第 1 個附加數值（如護盾吸收量）", "顯示數值 1")
    condFrame.val1Cb = val1Cb

    local val2Cb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    val2Cb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -228)
    val2Cb.text = val2Cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val2Cb.text:SetPoint("LEFT", val2Cb, "RIGHT", 4, 1)
    bindText(val2Cb.text, "EAM_OPT_COND_VAL2", "顯示數值 2 (Value 2)")
    setTooltip(val2Cb, "在圖示旁顯示暴雪光環數據中的第 2 個附加數值", "顯示數值 2")
    condFrame.val2Cb = val2Cb

    local val3Cb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    val3Cb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -256)
    val3Cb.text = val3Cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val3Cb.text:SetPoint("LEFT", val3Cb, "RIGHT", 4, 1)
    bindText(val3Cb.text, "EAM_OPT_COND_VAL3", "顯示數值 3 (Value 3)")
    setTooltip(val3Cb, "在圖示旁顯示暴雪光環數據中的第 3 個附加數值", "顯示數值 3")
    condFrame.val3Cb = val3Cb

    local val4Cb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    val4Cb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -284)
    val4Cb.text = val4Cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    val4Cb.text:SetPoint("LEFT", val4Cb, "RIGHT", 4, 1)
    bindText(val4Cb.text, "EAM_OPT_COND_VAL4", "顯示數值 4 (Value 4)")
    setTooltip(val4Cb, "在圖示旁顯示暴雪光環數據中的第 4 個附加數值", "顯示數值 4")
    condFrame.val4Cb = val4Cb

    local auraHideOutsideBtn = createThemedButton(condFrame, "", 175, -315, 160, 24, function(self)
        if self.eamValue == nil then
            self.eamValue = true
        elseif self.eamValue == true then
            self.eamValue = false
        else
            self.eamValue = nil
        end
        if Options.refreshAuraBehaviorControls then
            Options.refreshAuraBehaviorControls()
        end
    end, localized("EAM_OPT_COND_AURA_HIDE_OUTSIDE_TIP", "切換此光環是否於脫戰後自動隱藏：\n• 預設 (全域)：跟隨一般設定中的「脫戰後隱藏光環」\n• 覆寫：開：無論全域設定為何，脫戰後一律隱藏\n• 覆寫：關：無論全域設定為何，脫戰後仍保持顯示"), localized("EAM_OPT_COND_AURA_HIDE_OUTSIDE", "脫戰後消失"))
    auraHideOutsideBtn:Hide()
    condFrame.auraHideOutsideBtn = auraHideOutsideBtn

    local unitScopeBtn = createThemedButton(condFrame, "", 175, -345, 160, 22, function(self)
        local cur = self.eamValue or "PLAYER_AND_PET"
        if cur == "PLAYER_AND_PET" then
            self.eamValue = "PLAYER_ONLY"
        elseif cur == "PLAYER_ONLY" then
            self.eamValue = "PET_ONLY"
        else
            self.eamValue = "PLAYER_AND_PET"
        end
        if Options.refreshAuraBehaviorControls then
            Options.refreshAuraBehaviorControls()
        end
    end, localized("EAM_UNIT_SCOPE_LABEL", "單位對象範圍"), localized("EAM_UNIT_SCOPE_LABEL", "單位對象範圍"))
    unitScopeBtn:Hide()
    condFrame.unitScopeBtn = unitScopeBtn

    -- 物品冷卻：冷卻目標類型 (物品 ID 或 裝備欄位)
    local itemTargetLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    itemTargetLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -272)
    bindText(itemTargetLabel, "EAM_OPT_COND_TARGET_TYPE", "冷卻目標類型:")
    itemTargetLabel:Hide()
    condFrame.itemTargetLabel = itemTargetLabel

    local itemTypeItemBtn = createThemedButton(condFrame, localized("EAM_OPT_COND_TYPE_ITEM", "物品 (Item)"), 175, -292, 78, 24, function()
        condFrame.selectedItemType = "ITEM"
        Options.refreshItemTypeControls()
    end, "設定為依據物品 ID 監控背包或消耗品冷卻", "物品冷卻")
    itemTypeItemBtn:Hide()
    condFrame.itemTypeItemBtn = itemTypeItemBtn

    local itemTypeSlotBtn = createThemedButton(condFrame, localized("EAM_OPT_COND_TYPE_SLOT", "裝備 (Equip)"), 257, -292, 78, 24, function()
        condFrame.selectedItemType = "SLOT"
        if not condFrame.selectedSlotID then
            condFrame.selectedSlotID = 13
        end
        Options.refreshItemTypeControls()
    end, "設定為依據角色裝備欄位代號監控裝備冷卻（如飾品、手套等，換裝自動適配）", "裝備欄位冷卻")
    itemTypeSlotBtn:Hide()
    condFrame.itemTypeSlotBtn = itemTypeSlotBtn

    local itemSlotDropdown = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(itemSlotDropdown) end
    itemSlotDropdown:SetSize(160, 24)
    itemSlotDropdown:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 175, -322)
    setTooltip(itemSlotDropdown, "點擊選擇要監控的裝備部位欄位（1~19）", "裝備部位選擇")
    itemSlotDropdown:Hide()
    condFrame.itemSlotDropdown = itemSlotDropdown

    local itemSlotMenu = api.CreateFrame("Frame", "EAM_CondSlotDropdownMenu", condFrame, "BackdropTemplate")
    itemSlotMenu:SetPoint("TOPLEFT", itemSlotDropdown, "BOTTOMLEFT", 0, -2)
    itemSlotMenu:SetSize(220, 220)
    itemSlotMenu:SetFrameStrata("TOOLTIP")
    itemSlotMenu:SetClampedToScreen(true)
    itemSlotMenu:Hide()
    if Theme and Theme.applyContainerBackground then
        Theme.applyContainerBackground(itemSlotMenu, true)
    else
        itemSlotMenu:SetBackdrop({
            bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 12, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 }
        })
        itemSlotMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
        itemSlotMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    end
    registerDropdownMenu(itemSlotMenu, itemSlotDropdown)
    condFrame.itemSlotMenu = itemSlotMenu

    local slotScroll = api.CreateFrame("ScrollFrame", "EAM_CondSlotMenuScroll", itemSlotMenu, "UIPanelScrollFrameTemplate")
    slotScroll:SetPoint("TOPLEFT", itemSlotMenu, "TOPLEFT", 4, -4)
    slotScroll:SetPoint("BOTTOMRIGHT", itemSlotMenu, "BOTTOMRIGHT", -22, 4)
    local slotContent = api.CreateFrame("Frame", nil, slotScroll)
    slotContent:SetSize(190, #INVENTORY_SLOTS * 22)
    slotScroll:SetScrollChild(slotContent)

    local condSlotButtons = {}
    for i = 1, #INVENTORY_SLOTS do
        local slotDef = INVENTORY_SLOTS[i]
        local btn = api.CreateFrame("Button", nil, slotContent)
        btn:SetSize(185, 20)
        btn:SetPoint("TOPLEFT", slotContent, "TOPLEFT", 2, -((i - 1) * 22))

        local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(0.3, 0.3, 0.5, 0.4)

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", btn, "LEFT", 2, 0)
        btn.icon = icon

        local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        label:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
        label:SetJustifyH("LEFT")
        btn.label = label

        btn:SetScript("OnClick", function()
            condFrame.selectedSlotID = slotDef.id
            condFrame.selectedItemType = "SLOT"
            itemSlotMenu:Hide()
            Options.refreshItemTypeControls()
        end)
        condSlotButtons[i] = btn
    end
    condFrame.slotButtons = condSlotButtons

    itemSlotDropdown:SetScript("OnClick", function()
        if itemSlotMenu:IsShown() then
            itemSlotMenu:Hide()
        else
            if condFrame.groupMenu then condFrame.groupMenu:Hide() end
            if condFrame.auraSoundMenu then condFrame.auraSoundMenu:Hide() end
            for i = 1, #INVENTORY_SLOTS do
                local slotDef = INVENTORY_SLOTS[i]
                local btn = condSlotButtons[i]
                if btn then
                    local equippedID = GetInventoryItemID and GetInventoryItemID("player", slotDef.id)
                    local equippedTex = GetInventoryItemTexture and GetInventoryItemTexture("player", slotDef.id)
                        or (equippedID and C_Item.GetItemIconByID(equippedID))
                        or "Interface\\Icons\\INV_Misc_QuestionMark"
                    local slotName = getInventorySlotDisplayName(slotDef.id)
                    local equippedName = equippedID and C_Item.GetItemNameByID(equippedID)
                    btn.icon:SetTexture(equippedTex)
                    if equippedName then
                        btn.label:SetText(string.format("%d. %s (|cff80ff80%s|r)", slotDef.id, slotName, equippedName))
                    else
                        btn.label:SetText(string.format("%d. %s (%s)", slotDef.id, slotName, (EAM.L and EAM.L.EAM_SLOT_EMPTY) or "未穿戴"))
                    end
                end
            end
            itemSlotMenu:Show()
        end
    end)

    -- 地面技能專屬控制項
    local groundPreRenderCb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    groundPreRenderCb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -100)
    groundPreRenderCb.text = groundPreRenderCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    groundPreRenderCb.text:SetPoint("LEFT", groundPreRenderCb, "RIGHT", 4, 1)
    bindText(groundPreRenderCb.text, "EAM_OPT_GROUND_PRERENDER", "啟用預渲染佔位 (常駐待命)")
    setTooltip(groundPreRenderCb, "未施放或效果結束時，圖示保持灰階半透明佔位待命；施放時立即點亮，免除動態排版延遲。", "預渲染佔位")
    condFrame.groundPreRenderCb = groundPreRenderCb

    local durationModeCb = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
    durationModeCb:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -135)
    durationModeCb.text = durationModeCb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    durationModeCb.text:SetPoint("LEFT", durationModeCb, "RIGHT", 4, 1)
    bindText(durationModeCb.text, "EAM_OPT_COND_TOOLTIP", "啟用動態 Tooltip 擷取")
    setTooltip(durationModeCb, "自動解析法術說明文字 (Tooltip) 中的秒數作為地面效果持續時間", "動態 Tooltip 擷取")
    condFrame.durationModeCb = durationModeCb

    local durationGroupLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    durationGroupLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -170)
    bindText(durationGroupLabel, "EAM_OPT_GROUND_DURATION_GROUP", "時間組別選取:")
    condFrame.durationGroupLabel = durationGroupLabel

    local durationGroupDropdown = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(durationGroupDropdown) end
    durationGroupDropdown:SetSize(200, 22)
    durationGroupDropdown:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -190)
    setTooltip(durationGroupDropdown, localized("EAM_OPT_GROUND_DURATION_GROUP_TIP", "當技能說明包含多組時間時，自選以第幾組作為地面效果持續時間"), localized("EAM_OPT_GROUND_DURATION_GROUP", "時間組別選取"))
    condFrame.durationGroupDropdown = durationGroupDropdown

    local durationGroupMenu = api.CreateFrame("Frame", nil, condFrame, "BackdropTemplate")
    durationGroupMenu:SetSize(220, 150)
    durationGroupMenu:SetPoint("TOPLEFT", durationGroupDropdown, "BOTTOMLEFT", 0, -2)
    durationGroupMenu:SetFrameStrata("TOOLTIP")
    durationGroupMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    durationGroupMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
    durationGroupMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(durationGroupMenu, durationGroupDropdown)
    durationGroupMenu:Hide()
    condFrame.durationGroupMenu = durationGroupMenu

    local function populateDurationGroupMenu()
        local d = Options.currentEditingAlert
        local spellID = d and d.spellID
        buildScrollableDropdownMenu(
            durationGroupMenu,
            durationGroupDropdown,
            function()
                local service = EAM.Services and EAM.Services.GroundEffectService
                local candidates = (spellID and service and service.scrapeDurationCandidates)
                    and service.scrapeDurationCandidates(spellID) or {}
                if not candidates or #candidates == 0 then
                    return {
                        { value = 1, text = resolveText(localized("EAM_OPT_GROUND_NO_CANDIDATES", "無可用時間組別")), disabled = true }
                    }
                end
                local list = {}
                for i = 1, #candidates do
                    local c = candidates[i]
                    list[#list + 1] = {
                        value = c.index,
                        text = c.label or string.format(
                            resolveText(localized("EAM_OPT_GROUND_GROUP_FORMAT", "第 %d 組: %s 秒")),
                            c.index,
                            tostring(c.seconds)
                        ),
                        seconds = c.seconds,
                    }
                end
                return list
            end,
            function(item)
                if item.disabled then return end
                condFrame.selectedDurationMatchIndex = item.value
                unbindText(durationGroupDropdown)
                durationGroupDropdown:SetText(item.text)
                if item.seconds then
                    manualDurationEditBox:SetText(tostring(item.seconds))
                end
                durationGroupMenu:Hide()
            end,
            220,
            6
        )
        for _, btn in ipairs(durationGroupMenu.buttons or {}) do
            finalizeDropdownMenuButton(btn, btn.text, durationGroupMenu)
        end
    end

    durationGroupDropdown:SetScript("OnClick", function()
        if durationGroupMenu:IsShown() then
            durationGroupMenu:Hide()
        else
            if condFrame.auraSoundMenu then condFrame.auraSoundMenu:Hide() end
            if condFrame.groupMenu then condFrame.groupMenu:Hide() end
            populateDurationGroupMenu()
            durationGroupMenu:Show()
        end
    end)

    local manualDurationLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    manualDurationLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -222)
    bindText(manualDurationLabel, "EAM_OPT_COND_MANUAL_DUR", "手動設定時間 (秒)")
    condFrame.manualDurationLabel = manualDurationLabel

    local manualDurationEditBox = api.CreateFrame("EditBox", nil, condFrame, "InputBoxTemplate")
    manualDurationEditBox:SetSize(80, 20)
    manualDurationEditBox:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -242)
    manualDurationEditBox:SetAutoFocus(false)
    manualDurationEditBox:SetNumeric(false)
    setTooltip(manualDurationEditBox, "若無法自動解析 Tooltip，可手動在此輸入固定持續秒數", "手動設定時間")
    condFrame.manualDurationEditBox = manualDurationEditBox

    local scrapeBtn = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(scrapeBtn) end
    scrapeBtn:SetSize(80, 20)
    scrapeBtn:SetPoint("LEFT", manualDurationEditBox, "RIGHT", 10, 0)
    bindText(scrapeBtn, "EAM_OPT_COND_SCRAPE_BTN", "一鍵擷取")
    setTooltip(scrapeBtn, "立即解析當前法術說明文字並填入持續秒數", "一鍵擷取")
    scrapeBtn:SetScript("OnClick", function()
        local d = Options.currentEditingAlert
        if d and d.spellID then
            local service = EAM.Services and EAM.Services.GroundEffectService
            if service and service.scrapeDurationCandidates then
                local candidates = service.scrapeDurationCandidates(d.spellID)
                if candidates and #candidates > 0 then
                    local chosenIdx = condFrame.selectedDurationMatchIndex or d.durationMatchIndex or 1
                    if chosenIdx > #candidates then
                        chosenIdx = 1
                    end
                    condFrame.selectedDurationMatchIndex = chosenIdx
                    local chosen = candidates[chosenIdx] or candidates[1]
                    unbindText(durationGroupDropdown)
                    durationGroupDropdown:SetText(chosen.label or string.format(
                        resolveText(localized("EAM_OPT_GROUND_GROUP_FORMAT", "第 %d 組: %s 秒")),
                        chosen.index,
                        tostring(chosen.seconds)
                    ))
                    manualDurationEditBox:SetText(tostring(chosen.seconds))
                    print(string.format(
                        resolveText(localized("EAM_OPT_SCRAPE_MULTI_SUCCESS", "成功解析 %d 組時間，已選取第 %d 組: %s 秒")),
                        #candidates,
                        chosen.index,
                        tostring(chosen.seconds)
                    ))
                else
                    setWidgetText(durationGroupDropdown, localized("EAM_OPT_GROUND_NO_CANDIDATES", "無可用時間組別"))
                    print("|cff00ff96EAM|r " .. resolveText(localized("EAM_OPT_SCRAPE_FAIL", "未能在說明中解析出秒數，請手動輸入。")))
                end
            end
        end
    end)
    condFrame.scrapeBtn = scrapeBtn

    -- 12.1 AuraSound：使用 SavedVariables 的普通 Spell ID 與素材，不讀取 AuraData。
    local auraSoundTitle = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    auraSoundTitle:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -345)
    bindText(auraSoundTitle, "EAM_OPT_AURA_SOUND_TITLE", "12.1 光環事件音效")
    condFrame.auraSoundTitle = auraSoundTitle

    local auraSoundDropdown = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(auraSoundDropdown) end
    auraSoundDropdown:SetSize(160, 22)
    auraSoundDropdown:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -365)
    setTooltip(auraSoundDropdown, "選擇此法術專屬觸發時播放的音效", "光環專屬音效")
    condFrame.auraSoundDropdown = auraSoundDropdown

    local auraSoundMenu = api.CreateFrame("Frame", nil, condFrame, "BackdropTemplate")
    auraSoundMenu:SetSize(220, 228)
    auraSoundMenu:SetPoint("TOPLEFT", auraSoundDropdown, "BOTTOMLEFT", 0, -2)
    auraSoundMenu:SetFrameStrata("TOOLTIP")
    auraSoundMenu:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 12, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 }
    })
    auraSoundMenu:SetBackdropColor(0.05, 0.05, 0.05, 0.98)
    auraSoundMenu:SetBackdropBorderColor(0.6, 0.4, 0.2, 1)
    registerDropdownMenu(auraSoundMenu, auraSoundDropdown)
    auraSoundMenu:Hide()
    condFrame.auraSoundMenu = auraSoundMenu

    local function populateAuraSoundMenu()
        buildScrollableDropdownMenu(
            auraSoundMenu,
            auraSoundDropdown,
            function()
                local MediaService = EAM.Services and EAM.Services.MediaService
                if MediaService and MediaService.getMediaList then
                    return MediaService.getMediaList("sound", true)
                end
                local list = {}
                for _, sName in ipairs(soundNames) do
                    list[#list + 1] = { value = sName, text = sName }
                end
                return list
            end,
            function(item)
                condFrame.auraSoundName = item.value
                auraSoundDropdown:SetText((EAM.L.EAM_OPT_SOUND_PREFIX or "音效: ") .. (item.text or item.value))
                local MediaService = EAM.Services and EAM.Services.MediaService
                if MediaService and MediaService.playSound then
                    MediaService.playSound(item.value)
                end
            end,
            220,
            10
        )
        for _, btn in ipairs(auraSoundMenu.buttons or {}) do
            finalizeDropdownMenuButton(btn, btn.text, auraSoundMenu)
        end
    end

    auraSoundDropdown:SetScript("OnClick", function()
        if not isAuraSoundAvailable() then
            return
        end
        if auraSoundMenu:IsShown() then
            auraSoundMenu:Hide()
        else
            if condFrame.groupMenu then condFrame.groupMenu:Hide() end
            populateAuraSoundMenu()
            auraSoundMenu:Show()
        end
    end)

    local auraSoundTestButton = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(auraSoundTestButton) end
    auraSoundTestButton:SetSize(80, 22)
    auraSoundTestButton:SetPoint("LEFT", auraSoundDropdown, "RIGHT", 8, 0)
    bindText(auraSoundTestButton, "EAM_OPT_AURA_SOUND_TEST_ASSET_ONLY", "試聽素材")
    setTooltip(auraSoundTestButton, "試聽目前選擇的光環專屬音效", "試聽素材")
    auraSoundTestButton:SetScript("OnClick", function()
        if not isAuraSoundAvailable() then
            return
        end
        local sName = condFrame.auraSoundName or (EAM.db and EAM.db.config and EAM.db.config.soundName) or "ShayBell"
        local MediaService = EAM.Services and EAM.Services.MediaService
        if MediaService and MediaService.playSound then
            MediaService.playSound(sName)
        else
            local asset = soundAssets[sName] or soundAssets.ShayBell
            PlaySoundFile(asset, "Master")
        end
    end)
    condFrame.auraSoundTestButton = auraSoundTestButton

    local function createAuraSoundCheckbox(key, fallback, x, y, tipText)
        local checkbox = api.CreateFrame("CheckButton", nil, condFrame, "UICheckButtonTemplate")
        checkbox:SetPoint("TOPLEFT", condFrame, "TOPLEFT", x, y)
        checkbox.text = checkbox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        checkbox.text:SetPoint("LEFT", checkbox, "RIGHT", 4, 1)
        bindText(checkbox.text, key, fallback)
        if tipText then
            setTooltip(checkbox, tipText, fallback)
        end
        return checkbox
    end

    condFrame.auraSoundAddedCb = createAuraSoundCheckbox(
        "EAM_OPT_AURA_SOUND_ADDED", "光環新增", 20, -395, "獲得此光環時播放音效"
    )
    condFrame.auraSoundApplicationsCb = createAuraSoundCheckbox(
        "EAM_OPT_AURA_SOUND_APPLICATIONS_INCREASED", "層數增加", 175, -395, "光環堆疊層數增加時播放音效"
    )
    condFrame.auraSoundRemovedCb = createAuraSoundCheckbox(
        "EAM_OPT_AURA_SOUND_REMOVED", "光環移除", 20, -425, "光環結束消失時播放音效"
    )

    local auraSoundHint = condFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    auraSoundHint:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -450)
    auraSoundHint:SetWidth(320)
    auraSoundHint:SetJustifyH("LEFT")
    bindText(auraSoundHint, "EAM_OPT_AURA_SOUND_INHERIT", "三項皆未勾選時沿用全域音效；實際觸發需 PTR 真人驗證。")
    condFrame.auraSoundHint = auraSoundHint

    -- 自訂顯示名稱 (簡稱)
    local customNameLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    customNameLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -462)
    bindText(customNameLabel, "EAM_OPT_CUSTOM_NAME_LABEL", "自訂顯示名稱 (簡稱):")
    condFrame.customNameLabel = customNameLabel

    local customNameEditBox = api.CreateFrame("EditBox", nil, condFrame, "InputBoxTemplate")
    customNameEditBox:SetSize(250, 20)
    customNameEditBox:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 24, -480)
    customNameEditBox:SetAutoFocus(false)
    setTooltip(customNameEditBox, localized("EAM_OPT_CUSTOM_NAME_TIP", "自訂此項目的圖示文字名稱（如：盾、斬）。留空使用預設名稱，可防止多個圖示間距緊湊時文字互相遮擋。"), localized("EAM_OPT_CUSTOM_NAME_LABEL", "自訂顯示名稱 (簡稱)"))
    condFrame.customNameEditBox = customNameEditBox

    -- 自訂替代圖示 (代碼或材質路徑)
    local customIconLabel = condFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    customIconLabel:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -508)
    bindText(customIconLabel, "EAM_OPT_CUSTOM_ICON_LABEL", "自訂替代圖示 (代碼或材質路徑):")
    condFrame.customIconLabel = customIconLabel

    local customIconEditBox = api.CreateFrame("EditBox", nil, condFrame, "InputBoxTemplate")
    customIconEditBox:SetSize(250, 20)
    customIconEditBox:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 24, -526)
    customIconEditBox:SetAutoFocus(false)
    setTooltip(customIconEditBox, "輸入替代圖示的 FileDataID 數字代碼或材質路徑（留空使用技能預設圖示）", "自訂替代圖示")
    condFrame.customIconEditBox = customIconEditBox

    local customIconPreview = condFrame:CreateTexture(nil, "OVERLAY")
    customIconPreview:SetSize(22, 22)
    customIconPreview:SetPoint("LEFT", customIconEditBox, "RIGHT", 6, 0)
    customIconPreview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    condFrame.customIconPreview = customIconPreview

    customIconEditBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText()
        if txt and txt ~= "" then
            local iconTex = tonumber(txt) or txt
            customIconPreview:SetTexture(iconTex)
            customIconPreview:Show()
        else
            customIconPreview:SetTexture(condFrame.icon:GetTexture() or 134400)
        end
    end)

    local customIconHint = condFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    customIconHint:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 20, -552)
    customIconHint:SetText("可在 WoW.tools / Wago Tools 查詢圖示代碼與路徑:")
    condFrame.customIconHint = customIconHint

    local customIconUrl = api.CreateFrame("EditBox", nil, condFrame, "InputBoxTemplate")
    customIconUrl:SetSize(285, 18)
    customIconUrl:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 24, -568)
    customIconUrl:SetAutoFocus(false)
    customIconUrl:SetText("https://wago.tools/icons")
    setTooltip(customIconUrl, "點擊反白複製網址前往 Wago Tools 查詢圖示代碼", "圖示查詢網站")
    customIconUrl:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    condFrame.customIconUrl = customIconUrl

    -- 底部按鈕
    createThemedButton(condFrame, localized("EAM_OPT_COND_SAVE_BTN", "儲存設定 (Save)"), 20, -606, 130, 26, function()
        local d = Options.currentEditingAlert
        if d then
            local customIconText = condFrame.customIconEditBox:GetText()
            if customIconText then
                customIconText = customIconText:gsub("^%s*(.-)%s*$", "%1")
                if customIconText == "" then customIconText = nil end
                if customIconText and tonumber(customIconText) then customIconText = tonumber(customIconText) end
            end
            d.customIcon = customIconText

            local customNameText = condFrame.customNameEditBox:GetText()
            if customNameText then
                customNameText = customNameText:gsub("^%s*(.-)%s*$", "%1")
                if customNameText == "" then customNameText = nil end
            end
            d.customName = customNameText

            if d.kind == "groundEffect" then
                local savedVariables = EAM.Modules.SavedVariables
                local chosenMatchIdx = condFrame.selectedDurationMatchIndex or 1
                if savedVariables and savedVariables.updateGroundEffectAlert then
                    savedVariables.updateGroundEffectAlert(
                        d.spellID,
                        condFrame.durationModeCb:GetChecked() and "AUTO" or "MANUAL",
                        condFrame.manualDurationEditBox:GetText(),
                        condFrame.groundPreRenderCb:GetChecked(),
                        chosenMatchIdx
                    )
                end
                d.durationMatchIndex = (chosenMatchIdx > 1) and chosenMatchIdx or nil
                if savedVariables and savedVariables.updateAlertCustomName then
                    savedVariables.updateAlertCustomName("groundEffect", nil, d.spellID, nil, customNameText)
                end
            elseif d.kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN then
                local savedVariables = EAM.Modules.SavedVariables
                for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
                    local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
                    local button = condFrame.cooldownBehaviorButtons[definition.field]
                    local value
                    if button then
                        value = button.eamValue
                    end
                    if savedVariables and savedVariables.updateCooldownBehavior then
                        local ok = savedVariables.updateCooldownBehavior(
                            d.spellID,
                            definition.field,
                            value
                        )
                        if ok then
                            d[definition.field] = value
                        end
                    else
                        d[definition.field] = value
                    end
                end
                local priority = condFrame.prioritySlider:GetValue()
                if savedVariables and savedVariables.updateAlertPriority then
                    savedVariables.updateAlertPriority(d.kind, "player", d.spellID, nil, priority)
                end
                d.priority = priority
                d.countdownRedLimit = condFrame.redLimitSlider:GetValue()
                if condFrame.redColorBtn and condFrame.redColorBtn.currentColor then
                    d.countdownRedColor = condFrame.redColorBtn.currentColor
                end
                if savedVariables and savedVariables.updateAlertCustomName then
                    savedVariables.updateAlertCustomName(d.kind, "player", d.spellID, nil, customNameText)
                end
            elseif d.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN then
                local savedVariables = EAM.Modules.SavedVariables
                local targetSlotID = (condFrame.selectedItemType == "SLOT") and condFrame.selectedSlotID or nil
                local targetItemType = targetSlotID and "SLOT" or "ITEM"
                local oldSlotID = d.slotID
                local oldItemID = d.itemID
                local typeOrSlotChanged = (d.itemType ~= targetItemType) or (targetSlotID and oldSlotID ~= targetSlotID)

                for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
                    local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
                    local button = condFrame.cooldownBehaviorButtons[definition.field]
                    local value
                    if button then
                        value = button.eamValue
                    end
                    d[definition.field] = value
                end

                if typeOrSlotChanged and savedVariables then
                    savedVariables.removeAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, oldItemID, oldSlotID)
                    local opts = {
                        customIcon = d.customIcon,
                        customName = d.customName,
                        priority = condFrame.prioritySlider:GetValue(),
                        countdownRedLimit = condFrame.redLimitSlider:GetValue(),
                        countdownRedColor = condFrame.redColorBtn and condFrame.redColorBtn.currentColor,
                        cooldownRemoveAura = d.cooldownRemoveAura,
                        showSCDOutsideCombat = d.showSCDOutsideCombat,
                        glowSCDWhenUsable = d.glowSCDWhenUsable,
                        cooldownPreRender = d.cooldownPreRender,
                    }
                    if targetItemType == "SLOT" and targetSlotID then
                        savedVariables.addInventorySlotCooldownAlert(targetSlotID, opts)
                        d.slotID = targetSlotID
                        d.itemType = "SLOT"
                        d.itemID = nil
                        d.id = "itemCooldown:slot:" .. targetSlotID
                    else
                        local fallbackItemID = oldItemID or 5512
                        savedVariables.addAlert(EAM.Constants.ALERT_KIND_ITEM_COOLDOWN, nil, nil, fallbackItemID, opts)
                        d.slotID = nil
                        d.itemType = "ITEM"
                        d.itemID = fallbackItemID
                        d.id = "itemCooldown:item:" .. fallbackItemID
                    end
                else
                    local identifier = d.slotID or d.itemID or d.id
                    if savedVariables and savedVariables.updateItemCooldownBehavior then
                        for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
                            local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
                            savedVariables.updateItemCooldownBehavior(identifier, definition.field, d[definition.field])
                        end
                    end
                    local priority = condFrame.prioritySlider:GetValue()
                    if savedVariables and savedVariables.updateAlertPriority then
                        savedVariables.updateAlertPriority(
                            d.kind,
                            nil,
                            nil,
                            d.itemID,
                            priority,
                            d.slotID
                        )
                    end
                    d.priority = priority
                    d.countdownRedLimit = condFrame.redLimitSlider:GetValue()
                    if condFrame.redColorBtn and condFrame.redColorBtn.currentColor then
                        d.countdownRedColor = condFrame.redColorBtn.currentColor
                    end
                    if savedVariables and savedVariables.updateAlertCustomName then
                        savedVariables.updateAlertCustomName(d.kind, nil, nil, d.itemID, customNameText, d.slotID)
                    end
                end
            else
                local savedVariables = EAM.Modules.SavedVariables
                local isAura = d.kind == EAM.Constants.ALERT_KIND_AURA
                local detailsChanged = false
                local function assignDetail(field, value)
                    if d[field] ~= value then
                        d[field] = value
                        detailsChanged = true
                    end
                end

                assignDetail("customName", customNameText)
                if savedVariables and savedVariables.updateAlertCustomName then
                    savedVariables.updateAlertCustomName(d.kind, d.unit, d.spellID, d.itemID, customNameText, d.slotID)
                end
                assignDetail("stackThreshold", condFrame.stackSlider:GetValue())
                assignDetail("stackGlowThreshold", condFrame.glowSlider:GetValue())
                assignDetail("countdownRedLimit", condFrame.redLimitSlider:GetValue())
                if condFrame.redColorBtn and condFrame.redColorBtn.currentColor then
                    assignDetail("countdownRedColor", condFrame.redColorBtn.currentColor)
                end
                local priority = condFrame.prioritySlider:GetValue()
                local priorityUpdated = false
                if isAura then
                    assignDetail("priority", priority)
                elseif savedVariables and savedVariables.updateAlertPriority then
                    priorityUpdated = savedVariables.updateAlertPriority(
                        d.kind,
                        d.unit,
                        d.spellID,
                        d.itemID,
                        priority
                    ) == true
                end
                if not isAura and not priorityUpdated then
                    d.priority = priority
                end

                assignDetail("fromPlayer", condFrame.fromPlayerCb:GetChecked())
                if isAura and condFrame.unitScopeBtn and condFrame.unitScopeBtn:IsShown() then
                    assignDetail("unitScope", condFrame.unitScopeBtn.eamValue or "PLAYER_AND_PET")
                end
                assignDetail("showValue1", condFrame.val1Cb:GetChecked())
                assignDetail("showValue2", condFrame.val2Cb:GetChecked())
                assignDetail("showValue3", condFrame.val3Cb:GetChecked())
                assignDetail("showValue4", condFrame.val4Cb:GetChecked())

                local soundUpdated = false
                if isAura
                    and isAuraSoundAvailable()
                    and savedVariables
                    and savedVariables.updateAuraSound
                then
                    local soundOK, soundState = savedVariables.updateAuraSound(
                        d.unit,
                        d.spellID,
                        Options.buildAuraSoundConfig(
                            condFrame.auraSoundName,
                            condFrame.auraSoundAddedCb:GetChecked(),
                            condFrame.auraSoundApplicationsCb:GetChecked(),
                            condFrame.auraSoundRemovedCb:GetChecked()
                        )
                    )
                    soundUpdated = soundOK and soundState == "updated"
                end

                if isAura and condFrame.auraPolarityBtn and savedVariables and savedVariables.updateAuraBehavior then
                    local desiredPolarity = condFrame.auraPolarityBtn.eamValue
                    local okPolarity, statusPolarity = savedVariables.updateAuraBehavior(d.unit, d.spellID, "auraFilter", desiredPolarity)
                    if not okPolarity then
                        printError("儲存光環極性設定失敗: " .. tostring(statusPolarity))
                        return
                    end
                    d.auraFilter = desiredPolarity
                    if statusPolarity == "updated" then
                        detailsChanged = true
                        if EAM.Services and EAM.Services.AuraService and EAM.Services.AuraService.refreshAll then
                            EAM.Services.AuraService.refreshAll("OPTIONS_COND_AURA_POLARITY")
                        end
                    end
                end

                if isAura and condFrame.auraHideOutsideBtn and savedVariables and savedVariables.updateAuraBehavior then
                    local desiredHideOutside = condFrame.auraHideOutsideBtn.eamValue
                    local okHide, statusHide = savedVariables.updateAuraBehavior(d.unit, d.spellID, "hideAuraOutsideCombat", desiredHideOutside)
                    if not okHide then
                        printError("儲存光環脫戰消失設定失敗: " .. tostring(statusHide))
                        return
                    end
                    d.hideAuraOutsideCombat = desiredHideOutside
                    if statusHide == "updated" then
                        detailsChanged = true
                        if EAM.Services and EAM.Services.AuraService and EAM.Services.AuraService.refreshAll then
                            EAM.Services.AuraService.refreshAll("OPTIONS_COND_AURA_BEHAVIOR")
                        end
                        if EAM.UI and EAM.UI.NativeAuraRenderer and EAM.UI.NativeAuraRenderer.updateCombatVisibility then
                            EAM.UI.NativeAuraRenderer.updateCombatVisibility()
                        end
                    end
                end

                if isAura and detailsChanged and not soundUpdated then
                    if savedVariables and savedVariables.markRevisionChanged then
                        savedVariables.markRevisionChanged()
                    end
                    local router = EAM.Modules and EAM.Modules.EventRouter
                    if router and router.fire then
                        router.fire("EAM_AURA_CONFIG_CHANGED", EAM.db and EAM.db.revision or 0)
                    end
                end
            end

            local GroupService = EAM.Services and EAM.Services.GroupService
            if GroupService and GroupService.refreshCache then
                GroupService.refreshCache()
            end
            local savedVariables = EAM.Modules.SavedVariables
            if savedVariables and savedVariables.markRevisionChanged then
                savedVariables.markRevisionChanged()
            end

            Options.notifyConfigChanged(true)
            if d.kind == "groundEffect" then
                notifyGroundEffectConfigChanged()
            end
            if condFrame.groupMenu then condFrame.groupMenu:Hide() end
            if condFrame.itemSlotMenu then condFrame.itemSlotMenu:Hide() end
            condFrame.auraSoundMenu:Hide()
            condFrame:Hide()
            Options.refreshList()
            print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_COND_SAVE_SUCCESS or "條件已儲存。"))
        end
    end, "儲存並套用當前法術的所有進階條件與替代圖示設定", "儲存設定")

    local cancelBtn = api.CreateFrame("Button", nil, condFrame, "UIPanelButtonTemplate")
    if Theme and Theme.registerButton then Theme.registerButton(cancelBtn) end
    cancelBtn:SetSize(130, 26)
    cancelBtn:SetPoint("TOPLEFT", condFrame, "TOPLEFT", 190, -606)
    bindText(cancelBtn, "EAM_OPT_COND_CANCEL_BTN", "取消關閉 (Cancel)")
    setTooltip(cancelBtn, "放棄變更並關閉條件設定視窗", "取消關閉")
    cancelBtn:SetScript("OnClick", function()
        condFrame:Hide()
    end)

    condFrame:SetScript("OnHide", function()
        if condFrame.groupMenu then condFrame.groupMenu:Hide() end
        if condFrame.itemSlotMenu then condFrame.itemSlotMenu:Hide() end
        if condFrame.auraSoundMenu then condFrame.auraSoundMenu:Hide() end
        if condFrame.durationGroupMenu then condFrame.durationGroupMenu:Hide() end
    end)

    Options.condFrame = condFrame
    end

    _G["EAM_MainOptionsFrame"] = frame
    tinsert(UISpecialFrames, "EAM_MainOptionsFrame")

    return frame
end

function Options.ensureCreated()
    if Options.frame then
        return true, "existing"
    end
    if isCombatLocked() then
        return false, "combatBlocked"
    end
    createFrame()
    return Options.frame ~= nil, Options.frame and "created" or "unavailable"
end

function Options.openCategory(catIdx)
    if isCombatLocked() then
        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_COMBAT_WARNING or "少年欸！戰鬥中暫不開啟設定視窗，脫離戰鬥後會自動為你開啟。"))
        return false, "combatBlocked"
    end
    local ok = Options.ensureCreated()
    if not ok or not Options.frame then
        return false, "frameUnavailable"
    end
    Options.frame:Show()
    if EAM.UI.Renderer and EAM.UI.Renderer.unsuppressAlerts then
        EAM.UI.Renderer.unsuppressAlerts("OPTIONS_OPEN")
    end
    local btn = Options.categoryButtons and Options.categoryButtons[catIdx]
    local leftFn = btn and btn.eamBindOpts and btn.eamBindOpts.onLeftClick
    if type(leftFn) == "function" then
        leftFn(btn, "LeftButton")
    end
    Options.refreshLocalizedText()
    return true, "opened"
end

function Options.moveAlertOrder(data, modeOrDelta)
    if not data then return end
    if modeOrDelta == "top" then
        repositionAlertOrder(data, 1)
    elseif modeOrDelta == "bottom" then
        repositionAlertOrder(data, 999)
    elseif type(modeOrDelta) == "number" then
        moveAlertInCurrentList(data, modeOrDelta)
    end
end

function Options.focusAddEditBox(idVal)
    if not idVal or not Options.addEditBox then return false end
    Options.addEditBox:SetText(tostring(idVal))
    if EAM.Util and EAM.Util.prepareEditBoxManualCopy then
        return EAM.Util.prepareEditBoxManualCopy(Options.addEditBox)
    end
    if Options.addEditBox.SetFocus and Options.addEditBox.HighlightText then
        pcall(Options.addEditBox.SetFocus, Options.addEditBox)
        pcall(Options.addEditBox.HighlightText, Options.addEditBox)
        return true
    end
    return false
end

-- 開啟 Spell Conditions 子編輯框
function Options.openConditionsFrame(data)
    if isCombatLocked() then
        print("|cff00ff96EAM|r " .. (EAM.L.EAM_CTX_COMBAT_BLOCKED or "戰鬥中無法開啟條件設定。"))
        return false, "combatBlocked"
    end
    Options.ensureCreated()
    local cf = Options.condFrame
    if not cf then return false, "frameUnavailable" end

    Options.currentEditingAlert = data

    -- 獲取法術/物品名稱與圖標
    local texture
    local name = EAM.L.EAM_OPT_UNKNOWN or "Unknown"
    local idStr = ""
    local isSlotAlert = (data.kind == "itemCooldown" or data.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN) and (data.slotID ~= nil or data.itemType == "SLOT")
    if isSlotAlert then
        local slotID = data.slotID or 13
        local slotName = getInventorySlotDisplayName(slotID)
        local equippedItemID, equippedName, equippedTex = getEquippedSlotInfo(slotID)
        texture = equippedTex
        if equippedName then
            name = string.format("%s (%s)", slotName, equippedName)
        else
            name = string.format("%s (%s)", slotName, (EAM.L and EAM.L.EAM_SLOT_EMPTY) or "未穿戴")
        end
        idStr = string.format((EAM.L and EAM.L.EAM_SLOT_FORMAT) or "裝備欄位: %d (%s)", slotID, slotName)
    elseif data.kind == "itemCooldown" or (data.itemID and not data.spellID) then
        texture = C_Item.GetItemIconByID(data.itemID)
        name = C_Item.GetItemNameByID(data.itemID) or (((EAM.L and EAM.L.EAM_ITEM_PREFIX) or "物品 ") .. data.itemID)
        idStr = string.format(EAM.L.EAM_OPT_COND_ITEM_ID_FORMAT or "Item ID: %d", data.itemID)
    elseif data.spellID then
        texture = C_Spell.GetSpellTexture(data.spellID)
        local spellInfo = C_Spell.GetSpellInfo(data.spellID)
        name = spellInfo and spellInfo.name or ((EAM.L.EAM_OPT_COND_SPELL_NAME or "法術 ") .. data.spellID)
        if EAM.isForever and spellInfo and spellInfo.subName and spellInfo.subName ~= "" then
            name = string.format("%s (%s)", name, spellInfo.subName)
        elseif EAM.isForever and C_Spell and C_Spell.GetSpellSubtext then
            local sub = C_Spell.GetSpellSubtext(data.spellID)
            if sub and sub ~= "" then
                name = string.format("%s (%s)", name, sub)
            end
        end
        idStr = string.format(EAM.L.EAM_OPT_COND_SPELL_ID_FORMAT or "Spell ID: %d", data.spellID)
    end

    cf.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    cf.nameText:SetText(name)
    cf.idText:SetText(idStr)

    -- 判斷是否為地面技能效果、技能冷卻或物品冷卻。
    local isGround = (data.kind == "groundEffect")
    local isSpellCooldown = data.kind == EAM.Constants.ALERT_KIND_SPELL_COOLDOWN
    local isCooldown = isSpellCooldown or data.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN
    local isAura = data.kind == EAM.Constants.ALERT_KIND_AURA
    local auraSoundAvailable = isAura and isAuraSoundAvailable()
    local auraSound = type(data.sound) == "table" and data.sound or nil
    local auraSoundName = Options.resolveAuraSoundName(auraSound)
        or (EAM.db and EAM.db.config and EAM.db.config.soundName)
        or "ShayBell"
    cf.auraSoundName = auraSoundName
    cf.auraSoundDropdown:SetText((EAM.L.EAM_OPT_SOUND_PREFIX or "音效: ") .. auraSoundName)
    cf.auraSoundAddedCb:SetChecked(auraSound and auraSound.added ~= nil)
    cf.auraSoundApplicationsCb:SetChecked(auraSound and auraSound.applicationsIncreased ~= nil)
    cf.auraSoundRemovedCb:SetChecked(auraSound and auraSound.removed ~= nil)
    cf.auraSoundMenu:Hide()
    if cf.groupMenu then cf.groupMenu:Hide() end
    if cf.updateGroupDropdownText then cf.updateGroupDropdownText(data) end

    local auraSoundWidgets = {
        cf.auraSoundTitle,
        cf.auraSoundDropdown,
        cf.auraSoundTestButton,
        cf.auraSoundAddedCb,
        cf.auraSoundApplicationsCb,
        cf.auraSoundRemovedCb,
        cf.auraSoundHint,
    }
    for index = 1, #auraSoundWidgets do
        if isAura then
            auraSoundWidgets[index]:Show()
        else
            auraSoundWidgets[index]:Hide()
        end
    end
    cf.auraSoundDropdown:SetEnabled(auraSoundAvailable)
    cf.auraSoundTestButton:SetEnabled(auraSoundAvailable)
    cf.auraSoundAddedCb:SetEnabled(auraSoundAvailable)
    cf.auraSoundApplicationsCb:SetEnabled(auraSoundAvailable)
    cf.auraSoundRemovedCb:SetEnabled(auraSoundAvailable)
    local auraSoundAlpha = auraSoundAvailable and 1 or 0.45
    cf.auraSoundDropdown:SetAlpha(auraSoundAlpha)
    cf.auraSoundTestButton:SetAlpha(auraSoundAlpha)
    cf.auraSoundAddedCb:SetAlpha(auraSoundAlpha)
    cf.auraSoundApplicationsCb:SetAlpha(auraSoundAlpha)
    cf.auraSoundRemovedCb:SetAlpha(auraSoundAlpha)
    if auraSoundAvailable then
        bindText(cf.auraSoundHint, "EAM_OPT_AURA_SOUND_INHERIT", "三項皆未勾選時沿用全域音效；實際觸發需 PTR 真人驗證。")
    else
        bindText(cf.auraSoundHint, "EAM_OPT_AURA_SOUND_DISABLED", "此客戶端不支援 12.1 AuraSound；現有設定不會被改寫。")
    end

    if isGround then
        -- 顯示地面效果專屬控制項
        if cf.groundPreRenderCb then
            cf.groundPreRenderCb:Show()
            local isPreRender = true
            if type(data.groundEffectPreRender) == "boolean" then
                isPreRender = data.groundEffectPreRender
            elseif type(data.cooldownPreRender) == "boolean" then
                isPreRender = data.cooldownPreRender
            elseif EAM.db and EAM.db.config and type(EAM.db.config.groundEffectPreRender) == "boolean" then
                isPreRender = EAM.db.config.groundEffectPreRender
            end
            cf.groundPreRenderCb:SetChecked(isPreRender)
        end
        cf.durationModeCb:Show()
        if cf.durationGroupLabel then cf.durationGroupLabel:Show() end
        if cf.durationGroupDropdown then cf.durationGroupDropdown:Show() end
        if cf.durationGroupMenu then cf.durationGroupMenu:Hide() end
        cf.manualDurationLabel:Show()
        cf.manualDurationEditBox:Show()
        cf.scrapeBtn:Show()

        cf.durationModeCb:SetChecked(data.durationMode == "AUTO" or data.durationMode == "TOOLTIP" or data.durationMode == nil)
        cf.manualDurationEditBox:SetText(tostring(data.manualDuration or 8))

        local matchIndex = (type(data.durationMatchIndex) == "number" and data.durationMatchIndex >= 1) and data.durationMatchIndex or 1
        cf.selectedDurationMatchIndex = matchIndex

        local service = EAM.Services and EAM.Services.GroundEffectService
        local candidates = (service and service.scrapeDurationCandidates and data.spellID)
            and service.scrapeDurationCandidates(data.spellID) or {}
        if candidates and #candidates > 0 then
            local chosen = candidates[matchIndex] or candidates[1]
            if cf.durationGroupDropdown then
                unbindText(cf.durationGroupDropdown)
                cf.durationGroupDropdown:SetText(chosen.label or string.format(
                    resolveText(localized("EAM_OPT_GROUND_GROUP_FORMAT", "第 %d 組: %s 秒")),
                    chosen.index,
                    tostring(chosen.seconds)
                ))
            end
        else
            if cf.durationGroupDropdown then
                setWidgetText(cf.durationGroupDropdown, localized("EAM_OPT_GROUND_NO_CANDIDATES", "無可用時間組別"))
            end
        end

        -- 隱藏一般的 sliders
        cf.stackSlider:Hide()
        cf.glowSlider:Hide()
        cf.redLimitSlider:Hide()
        if cf.redColorBtn then cf.redColorBtn:Hide() end
        cf.prioritySlider:Hide()
        cf.fromPlayerCb:Hide()
        if cf.valTitle then cf.valTitle:Hide() end
        cf.val1Cb:Hide()
        cf.val2Cb:Hide()
        cf.val3Cb:Hide()
        cf.val4Cb:Hide()
        for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
            local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
            cf.cooldownBehaviorButtons[definition.field]:Hide()
        end

        if cf.auraPolarityBtn then
            cf.auraPolarityBtn.eamValue = nil
            cf.auraPolarityBtn:Hide()
        end
        if cf.auraHideOutsideBtn then
            cf.auraHideOutsideBtn.eamValue = nil
            cf.auraHideOutsideBtn:Hide()
        end
        -- 隱藏物品冷卻專屬控制項 (地面效果絕不關聯物品或裝備)
        cf.selectedItemType = nil
        cf.selectedSlotID = nil
        if cf.itemTargetLabel then cf.itemTargetLabel:Hide() end
        if cf.itemTypeItemBtn then cf.itemTypeItemBtn:Hide() end
        if cf.itemTypeSlotBtn then cf.itemTypeSlotBtn:Hide() end
        if cf.itemSlotDropdown then cf.itemSlotDropdown:Hide() end
        if cf.itemSlotMenu then cf.itemSlotMenu:Hide() end
    else
        -- 隱藏地面效果專屬控制項
        if cf.groundPreRenderCb then cf.groundPreRenderCb:Hide() end
        cf.durationModeCb:Hide()
        if cf.durationGroupLabel then cf.durationGroupLabel:Hide() end
        if cf.durationGroupDropdown then cf.durationGroupDropdown:Hide() end
        if cf.durationGroupMenu then cf.durationGroupMenu:Hide() end
        cf.manualDurationLabel:Hide()
        cf.manualDurationEditBox:Hide()
        cf.scrapeBtn:Hide()

        -- 顯示一般的 sliders
        if isCooldown then
            cf.stackSlider:Hide()
            cf.glowSlider:Hide()
        else
            cf.stackSlider:Show()
            cf.glowSlider:Show()
        end
        cf.redLimitSlider:Show()
        if cf.redColorBtn then
            local rColor = data.countdownRedColor or { 1.0, 0.15, 0.15, 1.0 }
            cf.redColorBtn.currentColor = rColor
            cf.redColorBtn:SetColor(rColor[1], rColor[2], rColor[3], rColor[4])
            cf.redColorBtn:Show()
        end
        cf.prioritySlider:Show()
        if isAura then
            cf.fromPlayerCb:Show()
        else
            cf.fromPlayerCb:Hide()
        end

        for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS do
            local definition = COOLDOWN_BEHAVIOR_OPTIONS[index]
            local button = cf.cooldownBehaviorButtons[definition.field]
            if isCooldown then
                if definition.isBinary then
                    button.eamValue = (data[definition.field] == true)
                else
                    button.eamValue = data[definition.field]
                end
                button:Show()
            else
                button.eamValue = nil
                button:Hide()
            end
        end
        Options.refreshCooldownBehaviorControls()

        if cf.auraPolarityBtn then
            if isAura then
                cf.auraPolarityBtn.eamValue = (data.auraFilter == "HELPFUL" or data.auraFilter == "HARMFUL") and data.auraFilter or nil
                cf.auraPolarityBtn:Show()
            else
                cf.auraPolarityBtn.eamValue = nil
                cf.auraPolarityBtn:Hide()
            end
        end
        if cf.auraHideOutsideBtn then
            if isAura then
                cf.auraHideOutsideBtn.eamValue = type(data.hideAuraOutsideCombat) == "boolean" and data.hideAuraOutsideCombat or nil
                cf.auraHideOutsideBtn:Show()
                if Options.refreshAuraBehaviorControls then
                    Options.refreshAuraBehaviorControls()
                end
            else
                cf.auraHideOutsideBtn.eamValue = nil
                cf.auraHideOutsideBtn:Hide()
            end
        end
        if cf.unitScopeBtn then
            if isAura and (data.unit == "player" or Options.currentCategory <= 2) then
                cf.unitScopeBtn.eamValue = data.unitScope or "PLAYER_AND_PET"
                cf.unitScopeBtn:Show()
                if Options.refreshAuraBehaviorControls then
                    Options.refreshAuraBehaviorControls()
                end
            else
                cf.unitScopeBtn.eamValue = nil
                cf.unitScopeBtn:Hide()
            end
        end

        local isItemCooldown = (data.kind == EAM.Constants.ALERT_KIND_ITEM_COOLDOWN or data.kind == "itemCooldown")
        if isItemCooldown then
            cf.selectedItemType = isSlotAlert and "SLOT" or "ITEM"
            cf.selectedSlotID = data.slotID or 13
            if cf.itemTargetLabel then cf.itemTargetLabel:Show() end
            if cf.itemTypeItemBtn then cf.itemTypeItemBtn:Show() end
            if cf.itemTypeSlotBtn then cf.itemTypeSlotBtn:Show() end
            if cf.itemSlotDropdown then cf.itemSlotDropdown:Show() end
            Options.refreshItemTypeControls()
        else
            cf.selectedItemType = nil
            cf.selectedSlotID = nil
            if cf.itemTargetLabel then cf.itemTargetLabel:Hide() end
            if cf.itemTypeItemBtn then cf.itemTypeItemBtn:Hide() end
            if cf.itemTypeSlotBtn then cf.itemTypeSlotBtn:Hide() end
            if cf.itemSlotDropdown then cf.itemSlotDropdown:Hide() end
            if cf.itemSlotMenu then cf.itemSlotMenu:Hide() end
        end

        cf.stackSlider:SetValue(data.stackThreshold or 0)
        cf.glowSlider:SetValue(data.stackGlowThreshold or 0)
        cf.redLimitSlider:SetValue(data.countdownRedLimit or 0)
        if cf.redColorBtn then
            local rColor = data.countdownRedColor or { 1.0, 0.15, 0.15, 1.0 }
            cf.redColorBtn.currentColor = rColor
            cf.redColorBtn:SetColor(rColor[1], rColor[2], rColor[3], rColor[4])
        end
        cf.prioritySlider:SetValue(data.priority or 10)
        cf.fromPlayerCb:SetChecked(data.fromPlayer == true)

        cf.val1Cb:SetChecked(data.showValue1 == true)
        cf.val2Cb:SetChecked(data.showValue2 == true)
        cf.val3Cb:SetChecked(data.showValue3 == true)
        cf.val4Cb:SetChecked(data.showValue4 == true)

        -- 技能與物品冷卻監控模組均不用顯示數值1~4
        -- isCooldown 已於上方依資料種類判定。
        if isCooldown then
            if cf.valTitle then cf.valTitle:Hide() end
            cf.val1Cb:Hide()
            cf.val2Cb:Hide()
            cf.val3Cb:Hide()
            cf.val4Cb:Hide()
        else
            if cf.valTitle then cf.valTitle:Show() end
            cf.val1Cb:Show()
            cf.val2Cb:Show()
            cf.val3Cb:Show()
            cf.val4Cb:Show()
        end
    end

    if cf.customNameEditBox then
        cf.customNameEditBox:SetText(data.customName or "")
    end

    if cf.customIconEditBox then
        cf.customIconEditBox:SetText(data.customIcon and tostring(data.customIcon) or "")
        local previewTex = data.customIcon and (tonumber(data.customIcon) or data.customIcon) or (texture or "Interface\\Icons\\INV_Misc_QuestionMark")
        cf.customIconPreview:SetTexture(previewTex)
    end

    if Options.listFrame and Options.listFrame:IsShown() then
        cf:ClearAllPoints()
        cf:SetPoint("TOPLEFT", Options.listFrame, "TOPRIGHT", 2, 0)
    else
        cf:ClearAllPoints()
        cf:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    cf:Show()
    cf:Raise()
end

-- 顯示非本職業專屬法術新增防誤加確認對話框
function Options.showNonClassSpellConfirmDialog(spellID)
    if not Options.confirmNonClassFrame then
        createFrame()
    end
    if Options.confirmNonClassFrame and Options.confirmNonClassFrame.showDialog then
        return Options.confirmNonClassFrame.showDialog(spellID)
    end
    return false
end

-- Slash 命令外部唯一呼叫介面
function Options.open()
    if api.InCombatLockdown and api.InCombatLockdown() then
        Options.pendingOpen = true
        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_COMBAT_WARNING or "少年欸！戰鬥中暫不開啟設定視窗，脫離戰鬥後會自動為你開啟。"))
        return
    end

    local frame = createFrame()
    if not frame then
        return
    end

    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
        if EAM.UI.Renderer and EAM.UI.Renderer.unsuppressAlerts then
            EAM.UI.Renderer.unsuppressAlerts("OPTIONS_OPEN")
        end
        if Options.posFrame then Options.posFrame:Hide() end
        if Options.listFrame then Options.listFrame:Hide() end
        
        -- 低頻刷新所有由多段語系字串組合而成的控制項。
        Options.refreshLocalizedText()
    end
end

-- 將主視窗重置回螢幕正中央
function Options.resetPosition()
    if api.InCombatLockdown and api.InCombatLockdown() then
        print("|cff00ff96EAM|r " .. (EAM.L.EAM_OPT_COMBAT_WARNING or "少年欸！戰鬥中暫不開啟設定視窗，脫離戰鬥後會自動為你開啟。"))
        return
    end

    local frame = createFrame()
    if not frame then
        return
    end

    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetClampedToScreen(true)
    frame:Show()
    frame:Raise()

    if Options.posFrame then Options.posFrame:Hide() end
    if Options.listFrame then Options.listFrame:Hide() end
    Options.closeAllSidePanels()
    Options.refreshLocalizedText()

    print("|cff00ff96EAM|r " .. (EAM.L.EAM_SLASH_RESET_POS_SUCCESS or "已將 EAM 主視窗重置回螢幕中央。"))
end

local function createMinimapButton()
    if EAM.db and EAM.db.config and EAM.db.config.showMinimapButton == false then
        if EAM.UI.MinimapButton then EAM.UI.MinimapButton:Hide() end
        return
    end

    if EAM.UI.MinimapButton then
        EAM.UI.MinimapButton:Show()
        return
    end

    local btn = api.CreateFrame("Button", "EAM_MinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetPoint("CENTER", Minimap, "CENTER", 80, 80)
    btn:SetMovable(true)
    btn:RegisterForClicks("AnyUp")

    -- MiniMap-TrackingBorder 是 53x53 複合材質；內層圖示需依 Blizzard/LibDBIcon 幾何偏移，不能與按鈕置中。
    local background = btn:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", btn, "TOPLEFT", 7, -5)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 7, -6)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    Options.applyMinimapTexture(icon)
    btn.icon = icon

    -- 邊框
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.border = border

    -- 點擊效果
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local function updatePosition(angle)
        local rad = math.rad(angle)
        local x = math.cos(rad) * 80
        local y = math.sin(rad) * 80
        btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end

    btn:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function(s)
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            local angle = math.deg(math.atan2(py - my, px - mx))
            if angle < 0 then angle = angle + 360 end
            if EAM.db and EAM.db.config then
                EAM.db.config.minimapAngle = angle
            end
            updatePosition(angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)

    btn:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            if IsShiftKeyDown() then
                Options.resetPosition()
            else
                Options.open()
            end
        elseif button == "RightButton" then
            if IsShiftKeyDown() then
                Options.resetPosition()
            else
                local builders = EAM.UI and EAM.UI.ContextMenuBuilders
                if builders and builders.openMinimapMenu then
                    builders.openMinimapMenu(self)
                elseif EAM.Debug.PromptExport and EAM.Debug.PromptExport.openWindow then
                    EAM.Debug.PromptExport.openWindow()
                end
            end
        elseif button == "MiddleButton" then
            Options.resetPosition()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("EventAlertMod", 0.95, 0.85, 0.4)
        GameTooltip:AddLine(EAM.L.EAM_OPT_MINIMAP_LCLICK or "左鍵點擊: 開啟/關閉設定面板", 1, 1, 1)
        GameTooltip:AddLine(EAM.L.EAM_OPT_MINIMAP_RCLICK or "右鍵點擊: 開啟快捷功能選單", 1, 1, 1)
        GameTooltip:AddLine(EAM.L.EAM_OPT_MINIMAP_MCLICK or "中鍵 / Shift+點擊: 重置主視窗至螢幕中央", 0.2, 1, 0.2)
        GameTooltip:AddLine(EAM.L.EAM_OPT_MINIMAP_DRAG or "拖曳小圖示可移動位置", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
    end)

    btn:RegisterForDrag("LeftButton")

    -- 初始化位置
    local initAngle = (EAM.db and EAM.db.config and EAM.db.config.minimapAngle) or 45
    updatePosition(initAngle)

    EAM.UI.MinimapButton = btn
end

EAM.UI.createMinimapButton = createMinimapButton

-- Taint 延遲載入監聽 Frame
local eventFrame = api.CreateFrame("Frame", nil, nil)
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        createMinimapButton()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if EAM.Theme and EAM.Theme.flushPending then
            EAM.Theme.flushPending()
        end
        if Options.pendingOpen then
            Options.pendingOpen = false
            Options.open()
        end
    end
end)
