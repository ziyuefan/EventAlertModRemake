--[[ EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
Module: UI/Slash
檔案: UI\Slash.lua

理念:
- /eam 是使用者低成本入口，負責協調模組而非承擔業務邏輯。
- 在 Retail 12.1 安全邊界內恢復經典 EAM 的 list、lookup 與 showcast 使用習慣。

責任:
- 註冊 slash command、解析文字、呼叫 Options/Debug/SavedVariables/service API。

資料所有權:
- 擁有 slash command handler；不保存監控或探索資料。

可變狀態:
- 可觸發其他模組公開 API；不可直接改 service/private tables。

邊界:
- 不做 combat automation，不呼叫 UnitAura，不掃描整個 SpellID 空間。
- 不讀、比較、字串化或索引 secret/protected data。

效能注意:
- Slash 非 hot path；輸出字串只在使用者呼叫時建立。

Retail API 注意:
- SlashCmdList 是 WoW 標準入口；需實機確認 /eam 與 /eventalertmod 註冊。
]]
local _, EAM = ...

local Slash = {}
EAM.UI.Slash = Slash

local api = EAM.API or {}
local Util = EAM.Util
local mathFloor = math.floor
local stringFormat = string.format

local function printLine(text)
    print("|cff00ff96EAM|r " .. text)
end

local function nextToken(input)
    return string.gmatch(input or "", "%S+")
end

local function commandArguments(input)
    return string.match(input or "", "^%s*%S+%s+(.+)%s*$")
end

local function refreshAfterChange(kind, unit, numericID)
    if kind == "aura" and EAM.Services.AuraService then
        EAM.Services.AuraService.refreshUnit(unit or "player", "SLASH_CONFIG")
    elseif kind == "cooldown" and EAM.Services.CooldownService then
        EAM.Services.CooldownService.refreshSpell(numericID, "SLASH_CONFIG")
    elseif kind == "item" and EAM.Services.ItemCooldownService then
        EAM.Services.ItemCooldownService.refreshItem(numericID, "SLASH_CONFIG")
    elseif kind == "ground" and EAM.Services.GroundEffectService then
        if EAM.Services.GroundEffectService.onConfigChanged then
            EAM.Services.GroundEffectService.onConfigChanged()
        end
    end
end

local function printHelp()
    printLine(EAM.L.EAM_SLASH_HELP_OPT or "/eam opt - 開啟或關閉設定視窗")
    printLine(EAM.L.EAM_SLASH_HELP_RESET or "/eam reset (或 /eam center / resetpos) - 將主視窗與圖示重置回螢幕中央")
    printLine(EAM.L.EAM_SLASH_HELP_PREVIEW or "/eam preview (或 /eam p) - 開啟或關閉即時效果預覽浮動視窗")
    printLine(EAM.L.EAM_SLASH_HELP_LIST or "/eam list - 顯示目前職業已啟用的監控清單")
    printLine(EAM.L.EAM_SLASH_HELP_LOOKUP or "/eam lookup <名稱> - 模糊搜尋目前職業可監控的法術")
    printLine(EAM.L.EAM_SLASH_HELP_LOOKUPFULL or "/eam lookupfull <完整名稱> - 精確搜尋目前職業可監控的法術")
    printLine(EAM.L.EAM_SLASH_HELP_SHOWCAST or "/eam showcast - 開始或停止本次登入的玩家成功施法記錄")
    printLine(EAM.L.EAM_SLASH_HELP_SHOW or "/eam show/showtarget - 顯示 Retail 12.1 安全監控替代說明")
    printLine(EAM.L.EAM_SLASH_HELP_DOCTOR or "/eam doctor (或 /eam validate) - 執行 Retail/PTR API 邊界與相容性診斷")
    printLine(EAM.L.EAM_SLASH_HELP_VALIDATE or "/eam validate - 同 /eam doctor")
    printLine(EAM.L.EAM_SLASH_HELP_DIAG or "/eam diag (或 /eam report) - 開啟外掛即時診斷報告視窗並支援一鍵複製")
    printLine(EAM.L.EAM_SLASH_HELP_DEBUG or "/eam debug - 顯示內部模組運作除錯摘要")
    printLine(EAM.L.EAM_SLASH_HELP_RUNE or "/eam rune - 顯示並複製死亡騎士符文即時槽位診斷 JSON")
    printLine(EAM.L.EAM_SLASH_HELP_TRACE or "/eam trace (或 /eam cdtrace) [clear] - 開啟冷卻與法術覆蓋飛行記錄器視窗並支援一鍵複製")
    printLine(EAM.L.EAM_SLASH_HELP_EXPORT or "/eam export - 輸出精簡 AI 除錯與診斷狀態")
    printLine(EAM.L.EAM_SLASH_HELP_PROFILE or "/eam profile [export/import] - 開啟職業設定字串匯出/匯入視窗")
    printLine(EAM.L.EAM_SLASH_HELP_TEST or "/eam test [quick/core/boundary/aura121/all/live] - 執行流程驗證或開啟測試面版")
    printLine(EAM.L.EAM_SLASH_HELP_ADD or "/eam add <法術ID> - 新增自身光環提示")
    printLine(EAM.L.EAM_SLASH_HELP_ADD_TARGET or "/eam add target [法術ID] (或 /eam addt) - 新增目標光環提示；無 ID 開啟手動視窗")
    printLine(EAM.L.EAM_SLASH_HELP_ADD_CD or "/eam add cd <法術ID> (或 /eam addc) - 新增技能冷卻提示")
    printLine(EAM.L.EAM_SLASH_HELP_ADD_ITEM or "/eam add item <物品ID> (或 /eam addi) - 新增物品冷卻提示")
    printLine(EAM.L.EAM_SLASH_HELP_ADD_GROUND or "/eam add ground <法術ID> (或 /eam addg) - 新增地面效果提示")
    printLine(EAM.L.EAM_SLASH_HELP_REMOVE or "/eam remove <spell/target/cd/item/ground> <ID> (或 /eam rem) - 移除指定監控提示")
    printLine(EAM.L.EAM_SLASH_HELP_UNITPOWER or "/eam unitpower background <資源類型> - 標記背景資源缺少事件，啟用共用採樣器")
    printLine(EAM.L.EAM_SLASH_HELP_METRICS or "/eam metrics (或 /eam hotpaths) [reset/save/export] - 檢視高頻路徑呼叫統計與即時頻率")
    printLine(EAM.L.EAM_SLASH_HELP_ENCHANT or "/eam enchant (或 /eam weapon / we) - 開啟或關閉武器臨時附魔位置移動模式")
    printLine(EAM.L.EAM_SLASH_HELP_TOTEM or "/eam totem (或 /eam totems [move/test]) - 開啟圖騰狀態監控獨立設定／移動錨點／測試預覽")
    printLine(EAM.L.EAM_SLASH_HELP_SYNERGY or "/eam synergy (或 /eam focus [move/test]) - 開啟聯動焦點監控獨立設定／移動錨點／15 秒預覽")
    printLine(EAM.L.EAM_SLASH_HELP_EXECUTE or "/eam execute [move/test] - 切換斬殺／反斬殺獨立警示錨點或 10 秒預覽")
    printLine(EAM.L.EAM_SLASH_HELP_GROUP_CAP or "/eam groupaura (或 /eam cap [move/test]) - 開啟隊友定額光環追蹤設定／移動錨點／15 秒預覽")
    printLine(EAM.L.EAM_SLASH_HELP_SHOWCASE or "/eam showcase [0-7/shoot/close] - 開啟全螢幕展示截圖攝影棚（含洋紅 AI 裁切框與一鍵連拍）")
    printLine(EAM.L.EAM_SLASH_HELP_LANG or "/eam lang <auto/zhTW/zhCN/enUS/koKR/ruRU> - 即時切換外掛介面語系")
end

local function parseKindAndID(iterator)
    local kind = "aura"
    local unit = "player"
    local token = iterator()
    if not token then
        return nil
    end

    token = string.lower(token)
    if token == "player" or token == "self" or token == "spell" then
        unit = "player"
        token = iterator()
    elseif token == "target" then
        unit = "target"
        token = iterator()
    elseif token == "cd" or token == "cooldown" or token == "spellcooldown" then
        kind = "cooldown"
        unit = "player"
        token = iterator()
    elseif token == "item" or token == "itemcooldown" then
        kind = "item"
        unit = nil
        token = iterator()
    elseif token == "ground" or token == "groundeffect" or token == "ge" then
        kind = "ground"
        unit = nil
        token = iterator()
    end

    local numericID = tonumber(token)
    if not numericID or numericID <= 0 then
        return nil
    end

    return kind, unit, mathFloor(numericID)
end

local function mutateAlert(action, input, command)
    local savedVariables = EAM.Modules.SavedVariables
    if not savedVariables then
        printLine(EAM.L.EAM_SLASH_NOT_INIT or "SavedVariables 尚未初始化。")
        return
    end

    if (action == "add" and string.match(input, "^%s*add%s+target%s*$"))
        or (command == "addt" and string.match(input, "^%s*addt%s*$"))
    then
        local service = EAM.Services and EAM.Services.TooltipMonitorService
        if service and type(service.openManualTargetAuraMenu) == "function" then
            local opened, reason = service.openManualTargetAuraMenu()
            if opened then
                printLine(EAM.L.EAM_SLASH_TARGET_POPUP_OPENED or "EAM：已開啟目標光環手動加入視窗。")
            else
                printLine((EAM.L.EAM_SLASH_TARGET_POPUP_FAILED or "EAM：無法開啟目標光環手動視窗：") .. tostring(reason))
            end
        else
            printLine(EAM.L.EAM_SLASH_TARGET_POPUP_FAILED or "EAM：目標光環手動視窗尚未載入。")
        end
        return
    end

    local iterator = nextToken(input)
    iterator()
    local kind, unit, numericID
    if command == "addt" or command == "remt" or command == "delt" then
        kind = "aura"
        unit = "target"
        local token = iterator()
        local num = tonumber(token)
        if num and num > 0 then
            numericID = mathFloor(num)
        end
    elseif command == "addc" or command == "remc" or command == "delc" then
        kind = "cooldown"
        unit = "player"
        local token = iterator()
        local num = tonumber(token)
        if num and num > 0 then
            numericID = mathFloor(num)
        end
    elseif command == "addi" or command == "remi" or command == "deli" then
        kind = "item"
        unit = nil
        local token = iterator()
        local num = tonumber(token)
        if num and num > 0 then
            numericID = mathFloor(num)
        end
    elseif command == "addg" or command == "remg" or command == "delg" then
        kind = "ground"
        unit = nil
        local token = iterator()
        local num = tonumber(token)
        if num and num > 0 then
            numericID = mathFloor(num)
        end
    else
        kind, unit, numericID = parseKindAndID(iterator)
    end

    if not kind or not numericID then
        printHelp()
        return
    end

    local ok, id, status
    if kind == "aura" then
        if action == "add" then
            local filterToken = iterator()
            local normalizedFilter = filterToken and string.lower(tostring(filterToken)) or nil
            local addOptions = nil
            if normalizedFilter == "harmful" or normalizedFilter == "debuff" then
                addOptions = { auraFilter = "HARMFUL" }
            elseif normalizedFilter == "helpful" or normalizedFilter == "buff" then
                addOptions = { auraFilter = "HELPFUL" }
            end
            ok, id, status = savedVariables.addAuraAlert(unit, numericID, addOptions)
        else
            ok, id, status = savedVariables.removeAuraAlert(unit, numericID)
        end
    elseif kind == "cooldown" then
        if action == "add" then
            ok, id, status = savedVariables.addSpellCooldownAlert(numericID)
        else
            ok, id, status = savedVariables.removeSpellCooldownAlert(numericID)
        end
    elseif kind == "item" then
        if action == "add" then
            ok, id, status = savedVariables.addItemCooldownAlert(numericID)
        else
            ok, id, status = savedVariables.removeItemCooldownAlert(numericID)
        end
    elseif kind == "ground" then
        if action == "add" then
            ok, id, status = savedVariables.addGroundEffectAlert(numericID, { enabled = true, durationMode = "AUTO" })
        else
            ok, id, status = savedVariables.removeGroundEffectAlert(numericID)
        end
    end

    if ok then
        refreshAfterChange(kind, unit, numericID)
        printLine(status .. ": " .. id)
    else
        printLine((EAM.L.EAM_SLASH_OP_FAIL or "操作失敗: ") .. tostring(status or id))
    end
end

local function getSafeSpellName(spellID)
    local service = EAM.Services and EAM.Services.SpellInfoService
    local info = service and service.getSpellInfo and service.getSpellInfo(spellID)
    if info and info.factsSafe and Util.isSafeString(info.name) then
        return info.name
    end
    return EAM.L.EAM_SLASH_UNKNOWN_NAME or "名稱尚不可用"
end

local function printAlertList(label, list, idField)
    if not Util.isReadableTable(list) then
        return 0
    end
    local count = 0
    for index = 1, #list do
        local alert = list[index]
        if Util.isReadableTable(alert) then
            local numericID = Util.readSafeScalar(alert[idField])
            if Util.isSafePositiveNumber(numericID) then
                numericID = mathFloor(numericID)
                local name = idField == "spellID" and getSafeSpellName(numericID)
                    or (EAM.L.EAM_SLASH_ITEM_LABEL or "Item")
                printLine(stringFormat(
                    EAM.L.EAM_SLASH_LIST_LINE or "%s | %s | ID: %d",
                    label,
                    name,
                    numericID
                ))
                count = count + 1
            end
        end
    end
    return count
end

local function printConfiguredList()
    local saved = EAM.Modules and EAM.Modules.SavedVariables
    if not saved or not saved.getAlertList then
        printLine(EAM.L.EAM_SLASH_NOT_INIT or "SavedVariables 尚未初始化。")
        return
    end

    local classToken = saved.getActiveClassToken and saved.getActiveClassToken() or "UNKNOWN"
    printLine(stringFormat(EAM.L.EAM_SLASH_LIST_HEADER or "%s 目前職業監控清單", classToken))
    local count = 0
    count = count + printAlertList(
        EAM.L.EAM_MODULE_PLAYER_AURA or "玩家光環",
        saved.getAlertList("aura", "player"),
        "spellID"
    )
    count = count + printAlertList(
        EAM.L.EAM_MODULE_TARGET_AURA or "目標光環",
        saved.getAlertList("aura", "target"),
        "spellID"
    )
    count = count + printAlertList(
        EAM.L.EAM_MODULE_SPELL_COOLDOWN or "技能冷卻",
        saved.getAlertList("cooldown"),
        "spellID"
    )
    count = count + printAlertList(
        EAM.L.EAM_MODULE_ITEM_COOLDOWN or "物品冷卻",
        saved.getAlertList("item"),
        "itemID"
    )
    count = count + printAlertList(
        EAM.L.EAM_MODULE_GROUND_EFFECT or "地面效果",
        saved.getAlertList("groundEffect"),
        "spellID"
    )
    if count == 0 then
        printLine(EAM.L.EAM_SLASH_LIST_EMPTY or "目前職業沒有監控項目。")
    end
end

local function printCastList(service)
    local count = service.forEachCastSpell(function(spellID)
        printLine(stringFormat(
            EAM.L.EAM_SLASH_CAST_LINE or "%s | Spell ID: %d",
            getSafeSpellName(spellID),
            spellID
        ))
    end)
    if count == 0 then
        printLine(EAM.L.EAM_SLASH_SHOWCAST_EMPTY or "本次登入尚未記錄到玩家施法。")
    end
end

local function toggleShowCast()
    local service = EAM.Services and EAM.Services.LegacyDiscoveryService
    if not service then
        printLine(EAM.L.EAM_SLASH_DISCOVERY_UNAVAILABLE or "經典探索服務尚未載入。")
        return
    end
    local enabled = not service.isCastCaptureEnabled()
    local ok = service.setCastCaptureEnabled(enabled)
    if not ok then
        printLine(EAM.L.EAM_SLASH_OP_FAIL or "操作失敗。")
        return
    end
    printLine(enabled and (EAM.L.EAM_SLASH_SHOWCAST_ENABLED or "已開始記錄玩家成功施放的法術。")
        or (EAM.L.EAM_SLASH_SHOWCAST_DISABLED or "已停止記錄玩家施法。"))
    printCastList(service)
end

local function runLookup(input, exact)
    local query = commandArguments(input)
    if not query or query == "" then
        printLine(EAM.L.EAM_SLASH_LOOKUP_USAGE or "用法：/eam lookup <法術名稱>")
        return
    end
    local service = EAM.Services and EAM.Services.LegacyDiscoveryService
    if not service then
        printLine(EAM.L.EAM_SLASH_DISCOVERY_UNAVAILABLE or "經典探索服務尚未載入。")
        return
    end

    local count = service.lookup(query, exact, function(spellID, name)
        printLine(stringFormat(
            EAM.L.EAM_SLASH_LOOKUP_LINE or "%s | Spell ID: %d",
            name,
            spellID
        ))
    end)
    if count == 0 then
        printLine(EAM.L.EAM_SLASH_LOOKUP_NONE or "目前職業的有限候選中沒有符合項目。")
    end
end

local function scanUnitAuras(unit)
    unit = unit or "target"
    if api.InCombatLockdown and api.InCombatLockdown() then
        printLine(EAM.L.EAM_SLASH_COMBAT_AURA_SCAN_RESTRICTED
            or "EAM：戰鬥中受暴雪 API 安全限制無法即時掃描光環。請在戰鬥中使用 /eam addt <法術ID>，或脫離戰鬥後使用 /eam showt。")
        return
    end

    if not api.UnitExists or not api.UnitExists(unit) then
        if unit == "target" then
            printLine("EAM: 請先選取一個目標。已開啟手動加入視窗。")
        end
        local service = EAM.Services and EAM.Services.TooltipMonitorService
        if service and type(service.openManualTargetAuraMenu) == "function" then
            service.openManualTargetAuraMenu()
        end
        return
    end
    local unitLabel = (unit == "player") and (EAM.L.EAM_ALERT_GROUP_PLAYER_AURAS or "玩家自身") or (api.UnitName and api.UnitName(unit) or "目標")
    printLine(stringFormat("|cff00ffff[EAM 光環掃描 - %s]|r", unitLabel))
    local cUnitAuras = api.C_UnitAuras or C_UnitAuras
    local found = 0
    if cUnitAuras and type(cUnitAuras.GetAuraDataByIndex) == "function" then
        for i = 1, 40 do
            local ok, aura = pcall(cUnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
            if not ok or not aura then break end
            if aura.spellId then
                found = found + 1
                printLine(stringFormat("  - |cffff4444[減益]|r %s (ID: |cffffff00%d|r)", aura.name or "未知", aura.spellId))
            end
        end
        for i = 1, 40 do
            local ok, aura = pcall(cUnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
            if not ok or not aura then break end
            if aura.spellId then
                found = found + 1
                printLine(stringFormat("  - |cff44ff44[增益]|r %s (ID: |cffffff00%d|r)", aura.name or "未知", aura.spellId))
            end
        end
    end
    if found == 0 then
        printLine("  (身上無可讀取光環)")
    end
    local service = EAM.Services and EAM.Services.TooltipMonitorService
    if service and type(service.openManualTargetAuraMenu) == "function" then
        service.openManualTargetAuraMenu()
    end
end

local function printAuraSafetyGuidance()
    printLine(EAM.L.EAM_SLASH_SHOW_UNSUPPORTED
        or "Retail 12.1 不以舊式 UnitAura 掃描完整光環；請將滑鼠移到光環圖示後按 Ctrl+Alt 加入監控。")
end

local function printAutoAddGuidance()
    printLine(EAM.L.EAM_SLASH_AUTOADD_UNSUPPORTED
        or "Retail 12.1 不自動寫入掃描結果；請以 Tooltip 的 Ctrl+Alt 視窗確認後加入。")
end

local function handleUnitPower(input)
    local iterator = nextToken(input)
    iterator()
    local action = iterator()
    local resourceKey = iterator()
    if string.lower(action or "") ~= "background" or not resourceKey then
        printLine(EAM.L.EAM_SLASH_HELP_UNITPOWER
            or "/eam unitpower background <RESOURCE_KEY>")
        return
    end
    resourceKey = string.upper(resourceKey)
    local probe = EAM.Debug and EAM.Debug.PlayerResourceProbe
    if not probe or type(probe.markBackgroundEventMissing) ~= "function" then
        printLine(EAM.L.EAM_SLASH_RESOURCE_SAMPLER_FAILED or "EAM：資源 Probe 尚未啟動。")
        return
    end
    local ok, reason = probe.markBackgroundEventMissing(resourceKey)
    if ok then
        printLine(stringFormat(
            EAM.L.EAM_SLASH_RESOURCE_SAMPLER_MARKED or "EAM：已為背景資源 %s 啟用共用 sampler。",
            resourceKey
        ))
    else
        printLine((EAM.L.EAM_SLASH_RESOURCE_SAMPLER_FAILED or "EAM：無法啟用資源 sampler：") .. tostring(reason))
    end
end

local function handleSlash(input)
    input = input or ""
    local commandIterator = nextToken(input)
    local command = commandIterator() or "opt"
    command = string.lower(command)

    if command == "debug" or command == "dump" then
        local nextTokenVal = commandIterator()
        if nextTokenVal and string.lower(nextTokenVal) == "ground" then
            local spellIDToken = commandIterator()
            local spellID = tonumber(spellIDToken)
            if spellID then
                local locale = EAM.API.GetLocale and EAM.API.GetLocale() or "enUS"
                printLine(stringFormat(EAM.L.EAM_SLASH_DEBUG_GROUND_START or "正在除錯無光環地面技能 Tooltip 解析 (當前客戶端語系: %s)...", locale))
                if EAM.Services.GroundEffectService then
                    local duration = EAM.Services.GroundEffectService.scrapeDuration(spellID)
                    if duration then
                        printLine(stringFormat(EAM.L.EAM_SLASH_DEBUG_GROUND_SUCCESS or "法術 [%d] 成功解析持續時間: |cff00ff00%s 秒|r", spellID, tostring(duration)))
                    else
                        printLine(stringFormat(EAM.L.EAM_SLASH_DEBUG_GROUND_FAIL or "法術 [%d] Tooltip 解析失敗，將使用預設時間", spellID))
                    end
                else
                    printLine(EAM.L.EAM_SLASH_GROUND_NOT_LOADED or "GroundEffectService 未載入！")
                end
            else
                printLine(EAM.L.EAM_SLASH_SPECIFY_SPELLID or "請指定正確的法術 ID: /eam debug ground <spellID>")
            end
        elseif EAM.Debug.PromptExport then
            EAM.Debug.PromptExport.openWindow()
            printLine(EAM.L.EAM_SLASH_DEBUG_SNAPSHOT_SAVED or "|cff00ff96實機偵錯快照已生成！|r已同步存入 SavedVariables (輸入 |cffffff00/reload|r 即寫入硬碟存檔)。同時已為少年欸開啟複製視窗，可直接按 |cffffff00Ctrl+C|r 複製回報給 Agent。")
        end
    elseif command == "diag" or command == "report" or command == "diagnostic" then
        if EAM.Diagnostics and EAM.Diagnostics.showReportDialog then
            EAM.Diagnostics.showReportDialog()
        elseif EAM.UI and EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.showDiagnosticDialog then
            EAM.UI.PreviewPanel.showDiagnosticDialog()
        else
            printLine("診斷模組尚未載入。")
        end
    elseif (command == "doctor" or command == "validate") and EAM.Debug.RuntimeProbe then
        EAM.Debug.RuntimeProbe.printReport()
    elseif command == "test" and EAM.Debug.FlowTestPanel then
        local suite = commandIterator()
        if suite then
            suite = string.lower(suite)
            if (suite == "live" or suite == "manual") and EAM.Debug.LiveTestPanel then
                EAM.Debug.LiveTestPanel.open(true)
            else
                EAM.Debug.FlowTestPanel.open(true)
                EAM.Debug.FlowTestPanel.runSuite(suite)
            end
        else
            EAM.Debug.FlowTestPanel.open()
        end
    elseif command == "profile" then
        local action = commandIterator()
        local panel = EAM.UI and EAM.UI.ProfileCodecPanel
        if not panel then
            printLine(EAM.L.EAM_PROFILE_CODEC_STATUS_UNAVAILABLE or "Profile codec 尚未載入。")
        elseif action and string.lower(action) == "export" then
            panel.openExport()
        else
            panel.open()
        end
    elseif command == "rune" or command == "runes" or (command == "probe" and commandArguments(input) == "rune") then
        local probe = EAM.Debug and EAM.Debug.PlayerResourceProbe
        if probe and type(probe.buildRuneDiagnostic) == "function" then
            local diagnostic, json = probe.buildRuneDiagnostic()
            printLine(stringFormat(
                "|cff00ffff[DK 符文診斷]|r 專精=%s, 圖示ID=%s, 備妥符文=%d/6",
                tostring(diagnostic.specializationID),
                tostring(diagnostic.runeIcon),
                diagnostic.runeReadyCount or 0
            ))
            if diagnostic.slots then
                for i = 1, #diagnostic.slots do
                    local s = diagnostic.slots[i]
                    local stateStr = s.ready and "|cff00ff00備妥|r" or "|cffffaa00充能中|r"
                    printLine(stringFormat("  - 槽位 %d: %s (剩餘 %.2f 秒, 進度 %d%%)", s.slot, stateStr, s.remainingSeconds or 0, s.progressPercent or 0))
                end
            end
            if EAM.Debug.PromptExport and type(EAM.Debug.PromptExport.openWindow) == "function" then
                EAM.Debug.PromptExport.openWindow(json)
            end
        else
            printLine("EAM：PlayerResourceProbe 模組未載入。")
        end
    elseif command == "unitpower" then
        handleUnitPower(input)
    elseif command == "metrics" or command == "hotpath" or command == "hotpaths" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local perf = EAM.Modules and EAM.Modules.Performance
        if not perf then
            printLine("Performance 模組未載入。")
        elseif subCmd == "reset" or subCmd == "clear" then
            perf.resetMetrics("all")
            printLine(EAM.L.EAM_METRICS_RESET_CONFIRM or "|cff00ff00[EAM HotPath]|r 已重置高頻路徑統計資料。")
        elseif subCmd == "save" then
            if EAM.Modules and EAM.Modules.SavedVariables and EAM.Modules.SavedVariables.saveHotPathMetrics then
                EAM.Modules.SavedVariables.saveHotPathMetrics()
                printLine(EAM.L.EAM_METRICS_SAVED_CONFIRM or "|cff00ff00[EAM HotPath]|r 高頻路徑統計資料已即時寫入 SavedVariables。")
            end
        elseif subCmd == "export" then
            if EAM.Debug and EAM.Debug.PromptExport then
                EAM.Debug.PromptExport.openWindow()
            end
        else
            local snap = perf.getSnapshot()
            printLine(stringFormat(
                "|cff00ffff[EAM 高頻路徑統計 (Hot Path Metrics)]|r 連線時間: %.1f 秒 | 總呼叫數: %d 次 | 平均頻率: %.1f 次/秒",
                snap.sessionDuration or 0,
                snap.totalSessionCalls or 0,
                snap.callsPerSecond or 0
            ))
            local topList = snap.topPaths or {}
            local maxDisplay = math.min(10, #topList)
            if maxDisplay == 0 then
                printLine("  (尚無記錄之高頻呼叫)")
            else
                for i = 1, maxDisplay do
                    local item = topList[i]
                    printLine(stringFormat(
                        "  %d. |cffffff00%s|r: %d 次 (%.1f/s) [累積: %d]",
                        i,
                        tostring(item.key),
                        item.count or 0,
                        item.cps or 0,
                        item.cumulativeCount or item.count or 0
                    ))
                end
            end
            local eng = snap.engineProfiler
            if eng and eng.supported and eng.enabled then
                printLine(stringFormat(
                    "  |cff00ff00[官方引擎計量]|r 近期均值: %.3f ms | 歷史峰值: %.3f ms | 首領戰均值: %.3f ms | 刺波(>1ms/5ms): %d / %d 幀",
                    eng.recentMs or 0,
                    eng.peakMs or 0,
                    eng.encounterMs or 0,
                    eng.over1Ms or 0,
                    eng.over5Ms or 0
                ))
            end
            printLine("提示: 輸入 |cffffff00/eam metrics reset|r 可重設計數；輸入 |cffffff00/eam export|r 可開啟完整 JSON 匯出視窗。")
        end
    elseif command == "trace" or command == "cdtrace" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local cdTrace = EAM.Debug and EAM.Debug.CooldownTrace
        if not cdTrace then
            printLine("CooldownTrace 模組未載入。")
        elseif subCmd == "clear" or subCmd == "reset" then
            cdTrace.clear()
            printLine("|cff00ff00[EAM Trace]|r 冷卻與法術覆蓋記錄已清空。")
        else
            cdTrace.openWindow()
        end
    elseif command == "export" and EAM.Debug.PromptExport then
        EAM.Debug.PromptExport.openWindow()
    elseif command == "add" or command == "addt" or command == "addc" or command == "addi" or command == "addg" then
        mutateAlert("add", input, command)
    elseif command == "remove" or command == "rem" or command == "remt" or command == "remc" or command == "remi" or command == "remg"
        or command == "del" or command == "delt" or command == "delc" or command == "deli" or command == "delg"
    then
        mutateAlert("remove", input, command)
    elseif command == "list" then
        printConfiguredList()
    elseif command == "lookup" or command == "l" then
        runLookup(input, false)
    elseif command == "lookupfull" or command == "lf" then
        runLookup(input, true)
    elseif command == "showcast" or command == "showc" then
        toggleShowCast()
    elseif command == "showtarget" or command == "showt" or command == "target" or command == "t" then
        scanUnitAuras("target")
    elseif command == "show" or command == "shows" then
        scanUnitAuras("player")
    elseif command == "showautoadd" or command == "showa"
        or command == "showenvadd" or command == "showe"
    then
        printAutoAddGuidance()
    elseif command == "preview" or command == "p" then
        if EAM.UI.PreviewPanel and EAM.UI.PreviewPanel.toggle then
            EAM.UI.PreviewPanel.toggle()
        else
            printLine("EAM: PreviewPanel 模組尚未載入。")
        end
    elseif command == "enchant" or command == "weapon" or command == "we" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local WES = EAM.Services and EAM.Services.WeaponEnchantService
        local WEP = EAM.UI and EAM.UI.WeaponEnchantPanel
        if subCmd == "move" or subCmd == "anchor" then
            if WES and WES.setActiveAnchors then
                WES.setActiveAnchors(not WES.isMoving)
            else
                printLine("EAM: WeaponEnchantService 模組尚未載入。")
            end
        elseif WEP and WEP.toggle then
            WEP.toggle()
        elseif WES and WES.setActiveAnchors then
            WES.setActiveAnchors(not WES.isMoving)
        else
            printLine("EAM: WeaponEnchantService 模組尚未載入。")
        end
    elseif command == "totem" or command == "totems" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local TS = EAM.Services and EAM.Services.TotemService
        local TP = EAM.UI and EAM.UI.TotemPanel
        if subCmd == "move" or subCmd == "anchor" then
            if TS and TS.setActiveAnchors then
                TS.setActiveAnchors(not TS.isMoving)
            else
                printLine("EAM: TotemService 模組尚未載入。")
            end
        elseif subCmd == "test" or subCmd == "preview" then
            if TS and TS.triggerTestPreview then
                TS.triggerTestPreview()
            else
                printLine("EAM: TotemService 模組尚未載入。")
            end
        elseif TP and TP.toggle then
            TP.toggle()
        elseif TS and TS.setActiveAnchors then
            TS.setActiveAnchors(not TS.isMoving)
        else
            printLine("EAM: TotemService 模組尚未載入。")
        end
    elseif command == "synergy" or command == "focus" or command == "synergyfocus" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local SFS = EAM.Services and EAM.Services.SynergyFocusService
        local SFP = EAM.UI and EAM.UI.SynergyFocusPanel
        if subCmd == "move" or subCmd == "anchor" then
            if SFS and SFS.setActiveAnchors then
                SFS.setActiveAnchors(not SFS.isMoving)
            else
                printLine("EAM: SynergyFocusService 模組尚未載入。")
            end
        elseif subCmd == "test" or subCmd == "preview" then
            if SFS and SFS.triggerTestPreview then
                SFS.triggerTestPreview(15)
            else
                printLine("EAM: SynergyFocusService 模組尚未載入。")
            end
        elseif SFP and SFP.toggle then
            SFP.toggle()
        else
            printLine("EAM: SynergyFocusPanel 模組尚未載入。")
        end
    elseif command == "execute" or command == "exec" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local EAS = EAM.Services and EAM.Services.ExecuteAlertService
        if subCmd == "move" or subCmd == "anchor" then
            if EAS and EAS.setActiveAnchors then
                EAS.setActiveAnchors(not EAS.isMoving)
            end
        elseif subCmd == "test" or subCmd == "preview" then
            if EAS and EAS.triggerTestPreview then
                EAS.triggerTestPreview(10)
            end
        else
            if EAS and EAS.evaluateTargetHealth then
                EAS.evaluateTargetHealth()
            end
            printLine(EAM.L.EAM_SLASH_HELP_EXECUTE or "/eam execute [move/test] - 切換斬殺／反斬殺錨點或測試預覽")
        end
    elseif command == "groupaura" or command == "cap" or command == "groupcap" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local GCS = EAM.Services and EAM.Services.GroupCapAuraService
        local GCP = EAM.UI and EAM.UI.GroupCapAuraPanel
        if subCmd == "move" or subCmd == "anchor" then
            if GCS and GCS.setActiveAnchors then
                GCS.setActiveAnchors(not GCS.isMoving)
            end
        elseif subCmd == "test" or subCmd == "preview" then
            if GCS and GCS.triggerTestPreview then
                GCS.triggerTestPreview(15)
            end
        else
            if GCP and GCP.toggle then
                GCP.toggle()
            else
                printLine("EAM: GroupCapAuraPanel 模組尚未載入。")
            end
        end
    elseif command == "showcase" or command == "shot" or command == "capture" then
        local subCmd = commandIterator()
        subCmd = subCmd and string.lower(subCmd)
        local studio = EAM.UI and EAM.UI.ShowcaseStudio
        if not studio then
            printLine("ShowcaseStudio 尚未載入。")
        elseif subCmd == "close" or subCmd == "off" or subCmd == "exit" then
            studio.close("slash")
        elseif subCmd == "shoot" or subCmd == "auto" or subCmd == "batch" then
            studio.captureAllScenes()
        elseif subCmd and subCmd ~= "" then
            studio.open(subCmd)
        else
            studio.open("core")
        end
    elseif command == "lang" or command == "language" or command == "locale" then
        local iterator = nextToken(input)
        iterator() -- 跳過 command
        local targetLang = iterator()
        if not targetLang or targetLang == "" then
            printLine(EAM.L.EAM_SLASH_LANG_USAGE or "語系指令用法：/eam lang <auto|zhTW|zhCN|enUS|koKR|ruRU>")
        else
            local savedVariables = EAM.Modules.SavedVariables
            local ok, status
            if savedVariables and savedVariables.updateLanguage then
                ok, status = savedVariables.updateLanguage(targetLang)
            elseif EAM.Locale and EAM.Locale.apply then
                ok, status = EAM.Locale.apply(targetLang)
            end
            if ok then
                local label = (EAM.Locale and EAM.Locale.getOptionLabel and EAM.Locale.getOptionLabel(targetLang)) or targetLang
                local template = EAM.L.EAM_SLASH_LANG_CHANGED or "已切換 EAM 介面語系為：%s"
                printLine(stringFormat(template, label))
            else
                printLine((EAM.L.EAM_SLASH_OP_FAIL or "操作失敗: ") .. tostring(status))
            end
        end
    elseif command == "help" then
        printHelp()
    elseif command == "reset" or command == "resetpos" or command == "center" then
        if EAM.UI.Options and EAM.UI.Options.resetPosition then
            EAM.UI.Options.resetPosition()
        else
            printLine("EAM: Options 模組尚未載入。")
        end
    elseif (command == "opt" or command == "option" or command == "options") and EAM.UI.Options then
        EAM.UI.Options.open()
    elseif command == "" and EAM.UI.Options then
        EAM.UI.Options.open()
    else
        printHelp()
    end
end

Slash.handleSlash = handleSlash

SLASH_EAM1 = "/eam"
SLASH_EAM2 = "/eventalertmod"
SlashCmdList.EAM = handleSlash