<# EAM_FILE_COMMENTARY
EventAlertMod Retail Rewrite
檔案: Tools\Test-ValidationContracts.ps1

理念:
- 使用 JSON Schema 驗證標準資料，再交叉比對 WoW 執行期 Lua 靜態映射。
- 離線 fixture 永遠只能證明契約，不得成為 PTR／XPTR／正式服實機證據。

邊界:
- 不啟動或操作 WoW，不讀 WTF，不輸入遊戲行為，不修改來源檔案。
- 匯入器反例只在系統暫存目錄建立合成 JSON 與輸出，不得列為實機證據。
#>
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$FlowReport
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "Resolve-EAMProject.ps1")
$eamPaths = Get-EAMProjectPaths
$projectRoot = $eamPaths.ProjectRoot
$governanceRoot = $eamPaths.GovernanceRoot
$root = $eamPaths.AddonRoot
$testResultsRoot = $eamPaths.TestResultsRoot
$failures = [System.Collections.Generic.List[string]]::new()
$passed = 0

function Assert-Contract {
    param(
        [bool]$Condition,
        [string]$Label,
        [string]$Detail = ""
    )
    if ($Condition) {
        $script:passed++
        Write-Host "PASS $Label"
        return
    }
    $message = if ($Detail) { "$Label - $Detail" } else { $Label }
    $script:failures.Add($message)
    Write-Host "FAIL $message"
}

function Assert-JsonSchema {
    param(
        [string]$DataPath,
        [string]$SchemaPath,
        [string]$Label
    )
    try {
        $valid = Test-Json -LiteralPath $DataPath -SchemaFile $SchemaPath -ErrorAction Stop
        Assert-Contract ($valid -eq $true) $Label
    }
    catch {
        Assert-Contract $false $Label $_.Exception.Message
    }
}

function Test-IsJsonSchemaValidationError {
    param(
        [AllowNull()][System.Management.Automation.ErrorRecord]$ErrorRecord
    )
    if ($null -eq $ErrorRecord) {
        return $false
    }
    return $ErrorRecord.CategoryInfo.Category -eq [System.Management.Automation.ErrorCategory]::InvalidData -and
        $ErrorRecord.FullyQualifiedErrorId -like "InvalidJsonAgainstSchema*,Microsoft.PowerShell.Commands.TestJsonCommand"
}

function Get-JsonSchemaRejectionResult {
    param(
        [string]$DataPath,
        [string]$SchemaPath
    )
    try {
        $valid = Test-Json -LiteralPath $DataPath -SchemaFile $SchemaPath -ErrorAction Stop
        if ($valid -eq $true) {
            return [pscustomobject]@{
                ExpectedRejection = $false
                InfrastructureError = $false
                Detail = "Schema unexpectedly accepted the fixture."
            }
        }
        return [pscustomobject]@{
            ExpectedRejection = $true
            InfrastructureError = $false
            Detail = ""
        }
    }
    catch {
        $expectedRejection = Test-IsJsonSchemaValidationError -ErrorRecord $_
        $detail = if ($expectedRejection) {
            ""
        } else {
            "Unexpected Test-Json error: id=$($_.FullyQualifiedErrorId), category=$($_.CategoryInfo.Category), message=$($_.Exception.Message)"
        }
        return [pscustomobject]@{
            ExpectedRejection = $expectedRejection
            InfrastructureError = -not $expectedRejection
            Detail = $detail
        }
    }
}

function Assert-JsonSchemaRejected {
    param(
        [string]$DataPath,
        [string]$SchemaPath,
        [string]$Label
    )
    $result = Get-JsonSchemaRejectionResult -DataPath $DataPath -SchemaPath $SchemaPath
    Assert-Contract $result.ExpectedRejection $Label $result.Detail
}

function Read-Json {
    param([string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
}

function Write-JsonFixture {
    param(
        [string]$Path,
        [object]$Value,
        [ValidateRange(1, 100)]
        [int]$Depth = 30
    )
    $json = $Value | ConvertTo-Json -Depth $Depth
    [System.IO.File]::WriteAllText(
        $Path,
        $json + [Environment]::NewLine,
        [System.Text.UTF8Encoding]::new($false)
    )
}

function Copy-JsonValue {
    param([object]$Value)
    return ($Value | ConvertTo-Json -Depth 30 | ConvertFrom-Json)
}

function Invoke-ImporterContract {
    param(
        [string]$ImporterPath,
        [string]$DataPath,
        [ValidateSet("Flow", "Live", "SVG")]
        [string]$ReportType,
        [string]$OutputDirectory,
        [int]$ExpectedExitCode,
        [string]$Label,
        [string]$ExpectedText = ""
    )

    $hostExecutable = Join-Path $PSHOME "pwsh.exe"
    if (-not (Test-Path -LiteralPath $hostExecutable)) {
        $hostExecutable = Join-Path $PSHOME "powershell.exe"
    }
    if (-not (Test-Path -LiteralPath $hostExecutable)) {
        $hostExecutable = (Get-Process -Id $PID).Path
    }
    $argsList = @("-NoProfile", "-File", $ImporterPath, "-Path", $DataPath, "-ReportType", $ReportType, "-OutputDirectory", $OutputDirectory)
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $hostExecutable
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    if ($startInfo.PSObject.Properties['ArgumentList']) {
        foreach ($arg in $argsList) {
            [void]$startInfo.ArgumentList.Add($arg)
        }
    } else {
        $startInfo.Arguments = ($argsList | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join " "
    }

    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    [void]$process.Start()
    $standardOutput = $process.StandardOutput.ReadToEndAsync()
    $standardError = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $output = $standardOutput.GetAwaiter().GetResult() + $standardError.GetAwaiter().GetResult()
    Assert-Contract ($process.ExitCode -eq $ExpectedExitCode) $Label $output.Trim()
    if ($ExpectedText) {
        Assert-Contract ($output.Contains($ExpectedText)) ("$Label message") $output.Trim()
    }
    $process.Dispose()
}

function Invoke-ValidationScriptContract {
    param(
        [string]$ScriptPath,
        [string]$Label,
        [string[]]$RequiredOutput = @()
    )

    $hostExecutable = Join-Path $PSHOME "pwsh.exe"
    if (-not (Test-Path -LiteralPath $hostExecutable)) {
        $hostExecutable = Join-Path $PSHOME "powershell.exe"
    }
    if (-not (Test-Path -LiteralPath $hostExecutable)) {
        $hostExecutable = (Get-Process -Id $PID).Path
    }
    $argsList = @("-NoProfile", "-File", $ScriptPath)
    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $hostExecutable
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    if ($startInfo.PSObject.Properties['ArgumentList']) {
        foreach ($arg in $argsList) {
            [void]$startInfo.ArgumentList.Add($arg)
        }
    } else {
        $startInfo.Arguments = ($argsList | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join " "
    }

    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    [void]$process.Start()
    $standardOutput = $process.StandardOutput.ReadToEndAsync()
    $standardError = $process.StandardError.ReadToEndAsync()
    $process.WaitForExit()
    $output = $standardOutput.GetAwaiter().GetResult() + $standardError.GetAwaiter().GetResult()
    Assert-Contract ($process.ExitCode -eq 0) ("$Label exit code") $output.Trim()
    foreach ($requiredText in $RequiredOutput) {
        Assert-Contract ($output.Contains($requiredText)) ("$Label output: $requiredText") $output.Trim()
    }
    $process.Dispose()
}

$paths = @{
    PlacementData = Join-Path $governanceRoot "Data\TextPlacementContract.json"
    PlacementSchema = Join-Path $governanceRoot "Schemas\EAM_TextPlacementContract.schema.json"
    MatrixData = Join-Path $governanceRoot "Data\LiveValidationMatrix.json"
    MatrixSchema = Join-Path $governanceRoot "Schemas\EAM_LiveValidationMatrix.schema.json"
    ContinuityData = Join-Path $governanceRoot "Data\ProjectContinuity.json"
    ContinuitySchema = Join-Path $governanceRoot "Schemas\EAM_ProjectContinuity.schema.json"
    ContinuityDoc = Join-Path $governanceRoot "Docs\28_PROJECT_CONTINUITY.md"
    IssueLog = Join-Path $governanceRoot "Docs\15_DEVELOPMENT_ISSUE_LOG.md"
    Agents = Join-Path $governanceRoot "AGENTS.md"
    Context = Join-Path $governanceRoot "Docs\00_AI_CONTEXT.md"
    LiveFixture = Join-Path $governanceRoot "Tests\Fixtures\EAM_LiveValidationReport.incomplete.json"
    LiveSchema = Join-Path $governanceRoot "Schemas\EAM_LiveValidationReport.schema.json"
    FlowSchema = Join-Path $governanceRoot "Schemas\EAM_FlowValidationReport.schema.json"
    PlacementLua = Join-Path $root "UI\TextPlacement.lua"
    BorderStylesLua = Join-Path $root "UI\AlertBorderStyles.lua"
    IconPoolLua = Join-Path $root "UI\IconPool.lua"
    AboutPanelLua = Join-Path $root "UI\AboutPanel.lua"
    AuraServiceLua = Join-Path $root "Services\AuraService.lua"
    FlowPanelLua = Join-Path $root "Debug\FlowTestPanel.lua"
    LivePanelLua = Join-Path $root "Debug\LiveTestPanel.lua"
    PromptExportLua = Join-Path $root "Debug\PromptExport.lua"
    HarnessLua = Join-Path $governanceRoot "Tests\FlowValidationHarness.lua"
    SessionLua = Join-Path $root "Debug\LiveTestSession.lua"
    FlowLua = Join-Path $root "Debug\FlowTestRunner.lua"
    ConstantsLua = Join-Path $root "Core\Constants.lua"
    OptionsLua = Join-Path $root "UI\Options.lua"
    ThemeLua = Join-Path $root "UI\Theme.lua"
    SavedVariablesLua = Join-Path $root "Core\SavedVariables.lua"
    RendererLua = Join-Path $root "UI\Renderer.lua"
    NativeRendererLua = Join-Path $root "UI\NativeAuraRenderer.lua"
    UnitPowerProbeLua = Join-Path $root "Debug\UnitPowerCapabilityProbe.lua"
    SVGProbeLua = Join-Path $root "Debug\SVGCapabilityProbe.lua"
    SVGSchema = Join-Path $governanceRoot "Schemas\EAM_SVGCapabilityReport.schema.json"
    SVGFixture = Join-Path $governanceRoot "Tests\Fixtures\EAM_SVGCapabilityReport.incomplete.json"
    SVGObservedFixture = Join-Path $governanceRoot "Tests\Fixtures\EAM_SVGCapabilityReport.ptr69189-observed.json"
    SVGAsset = Join-Path $root "Media\SVG\eam-svg-probe.svg"

    AuraContainerLua = Join-Path $root "Services\AuraContainerService.lua"
    AuraCompilerLua = Join-Path $root "Managers\AuraRuleCompiler.lua"
    Importer = Join-Path $governanceRoot "Tools\Import-EAMFlowReport.ps1"
    Toc = Join-Path $root "EventAlertMod.toc"
    LibStubLua = Join-Path $root "Lib\LibStub.lua"
    LibButtonGlowLua = Join-Path $root "Lib\LibButtonGlow-1.0.lua"
}

foreach ($jsonPath in @($paths.PlacementData, $paths.MatrixData, $paths.ContinuityData, $paths.LiveFixture, $paths.PlacementSchema, $paths.MatrixSchema, $paths.ContinuitySchema, $paths.LiveSchema, $paths.FlowSchema, $paths.SVGSchema, $paths.SVGFixture, $paths.SVGObservedFixture)) {
    try {
        [void](Read-Json $jsonPath)
        Assert-Contract $true ("JSON parse: " + [System.IO.Path]::GetFileName($jsonPath))
    }
    catch {
        Assert-Contract $false ("JSON parse: " + [System.IO.Path]::GetFileName($jsonPath)) $_.Exception.Message
    }
}

Assert-JsonSchema $paths.PlacementData $paths.PlacementSchema "Text placement JSON schema"
Assert-JsonSchema $paths.MatrixData $paths.MatrixSchema "Live matrix JSON schema"
Assert-JsonSchema $paths.ContinuityData $paths.ContinuitySchema "Project continuity JSON schema"
Assert-JsonSchema $paths.LiveFixture $paths.LiveSchema "Incomplete live fixture JSON schema"
Assert-JsonSchema $paths.SVGFixture $paths.SVGSchema "Incomplete SVG capability fixture JSON schema"
Assert-JsonSchema $paths.SVGObservedFixture $paths.SVGSchema "PTR 69189 observed SVG capability fixture JSON schema"

if (-not $FlowReport) {
    $latestFlow = Get-ChildItem -LiteralPath (Join-Path $testResultsRoot ".") -Filter "EAM_FlowValidation_all_*.json" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
    if ($latestFlow) {
        $FlowReport = $latestFlow.FullName
    }
}
Assert-Contract (-not [string]::IsNullOrWhiteSpace($FlowReport) -and (Test-Path -LiteralPath $FlowReport)) "Flow report available"
if ($FlowReport -and (Test-Path -LiteralPath $FlowReport)) {
    Assert-JsonSchema $FlowReport $paths.FlowSchema "Flow report JSON schema 2"
}

$placement = Read-Json $paths.PlacementData
$placementLua = [System.IO.File]::ReadAllText($paths.PlacementLua)
$definitionPattern = '(?m)^\s+(?<id>(?:INSIDE|OUTSIDE)_[A-Z_]+)\s*=\s*anchor\("(?<point>[A-Z]+)",\s*"(?<relative>[A-Z]+)",\s*(?<x>-?\d+),\s*(?<y>-?\d+)\),\s*$'
$definitionMatches = [regex]::Matches($placementLua, $definitionPattern)
$definitionMap = @{}
foreach ($match in $definitionMatches) {
    $definitionMap[$match.Groups["id"].Value] = $match
}
$orderedBlock = [regex]::Match($placementLua, '(?s)local orderedPlacements = freeze\(\{(?<body>.*?)\}\)')
$orderedIDs = @([regex]::Matches($orderedBlock.Groups["body"].Value, '"(?<id>(?:INSIDE|OUTSIDE)_[A-Z_]+)"') | ForEach-Object { $_.Groups["id"].Value })
$jsonPlacementIDs = @($placement.placements | ForEach-Object { [string]$_.id })
Assert-Contract ($definitionMap.Count -eq 21) "Lua placement definition count"
Assert-Contract (($orderedIDs -join "|") -eq ($jsonPlacementIDs -join "|")) "Placement order matches JSON"
foreach ($item in $placement.placements) {
    $match = $definitionMap[[string]$item.id]
    $same = $null -ne $match -and
        $match.Groups["point"].Value -eq [string]$item.point -and
        $match.Groups["relative"].Value -eq [string]$item.relativePoint -and
        [int]$match.Groups["x"].Value -eq [int]$item.x -and
        [int]$match.Groups["y"].Value -eq [int]$item.y
    Assert-Contract $same ("Placement tuple: " + $item.id)
}

$constantsLua = [System.IO.File]::ReadAllText($paths.ConstantsLua)
$timerDefaultPattern = 'TEXT_PLACEMENT_TIMER_DEFAULT\s*=\s*"' + [regex]::Escape($placement.defaultTimer) + '"'
$applicationsDefaultPattern = 'TEXT_PLACEMENT_APPLICATIONS_DEFAULT\s*=\s*"' + [regex]::Escape($placement.defaultApplications) + '"'
Assert-Contract ($constantsLua -match $timerDefaultPattern) "Timer default matches Constants"
Assert-Contract ($constantsLua -match $applicationsDefaultPattern) "Applications default matches Constants"
Assert-Contract ($constantsLua -match ("TEXT_FONT_SIZE_MIN\s*=\s*" + [int]$placement.fontSize.minimum + "\b")) "Minimum font matches Constants"
Assert-Contract ($constantsLua -match ("TEXT_FONT_SIZE_MAX\s*=\s*" + [int]$placement.fontSize.maximum + "\b")) "Maximum font matches Constants"

$optionsLua = [System.IO.File]::ReadAllText($paths.OptionsLua)
$sliderBlock = [regex]::Match(
    $optionsLua,
    '(?s)local function createSlider\(.*?\n\s*return slider\s*\nend'
)
Assert-Contract $sliderBlock.Success "Text slider implementation found"
Assert-Contract (
    $sliderBlock.Value.Contains('Options.notifyTextLayoutChanged(false)')
) "Text slider previews without Native rebuild"
Assert-Contract (
    $sliderBlock.Value.Contains('slider:HookScript("OnMouseUp", commitNativeChange)') -and
    $sliderBlock.Value.Contains('slider:HookScript("OnHide", commitNativeChange)') -and
    $sliderBlock.Value.Contains('Options.notifyTextLayoutChanged(true)')
) "Text slider commits one deferred Native rebuild"
Assert-Contract (
    $sliderBlock.Value.Contains('local isNativeStructureSlider = key == "iconSize" or key == "iconSpacing"') -and
    $sliderBlock.Value.Contains('Options.notifyConfigChanged(false)') -and
    $sliderBlock.Value.Contains('"OPTIONS_NATIVE_STRUCTURE_CHANGED"')
) "Native structure sliders preview without repeated rebuild"
Assert-Contract (
    $optionsLua.Contains('function Options.notifyTextLayoutChanged(reapplyNative)') -and
    $optionsLua.Contains('markAuraSettingsDirty("OPTIONS_NATIVE_TEXT_LAYOUT_CHANGED")') -and
    -not $optionsLua.Contains('EAM.Services.AuraContainerService.requestRebuild("OPTIONS_NATIVE_TEXT_LAYOUT_CHANGED")')
) "Text layout route rebuilds Native container only on commit"

$rendererLua = [System.IO.File]::ReadAllText($paths.RendererLua)
$nativeRendererLua = [System.IO.File]::ReadAllText($paths.NativeRendererLua)
$unitPowerProbeLua = [System.IO.File]::ReadAllText($paths.UnitPowerProbeLua)
$svgProbeLua = [System.IO.File]::ReadAllText($paths.SVGProbeLua)
$themeLua = [System.IO.File]::ReadAllText($paths.ThemeLua)
$savedVariablesLua = [System.IO.File]::ReadAllText($paths.SavedVariablesLua)
$svgAssetText = [System.IO.File]::ReadAllText($paths.SVGAsset)

$auraContainerLua = [System.IO.File]::ReadAllText($paths.AuraContainerLua)
$auraCompilerLua = [System.IO.File]::ReadAllText($paths.AuraCompilerLua)
$borderStylesLua = [System.IO.File]::ReadAllText($paths.BorderStylesLua)
$iconPoolLua = [System.IO.File]::ReadAllText($paths.IconPoolLua)
$aboutPanelLua = [System.IO.File]::ReadAllText($paths.AboutPanelLua)
$auraServiceLua = [System.IO.File]::ReadAllText($paths.AuraServiceLua)
$flowPanelLua = [System.IO.File]::ReadAllText($paths.FlowPanelLua)
$livePanelLua = [System.IO.File]::ReadAllText($paths.LivePanelLua)
$promptExportLua = [System.IO.File]::ReadAllText($paths.PromptExportLua)
$harnessLua = [System.IO.File]::ReadAllText($paths.HarnessLua)
Assert-Contract (
    $rendererLua.Contains('return false, "combatDeferred"') -and
    $rendererLua.Contains('Renderer.textLayoutPending = true')
) "General Renderer defers structural layout in combat"
Assert-Contract (
    $nativeRendererLua.Contains('function NativeAuraRenderer.createInitializer(rule, container, slotIndex)') -and
    $nativeRendererLua.Contains('initializeButton(auraButton, rule, container, slotIndex, style)') -and
    $nativeRendererLua.Contains('return false, "nativeRebuildRequired"') -and
    $nativeRendererLua.Contains('return true, "noPostInitializationMutation"') -and
    -not $nativeRendererLua.Contains('local registeredButtons = setmetatable')
) "Native text regions are initialization-only"
Assert-Contract (
    $unitPowerProbeLua.Contains('local ok, percent = pcall(api.UnitPowerPercent') -and
    $unitPowerProbeLua.Contains('if ok then') -and
    -not $unitPowerProbeLua.Contains('if ok and percent then') -and
    $unitPowerProbeLua.Contains('rawValuesCollected = false')
) "UnitPowerPercent bypasses Lua boolean tests and raw export"
Assert-Contract (
    $svgProbeLua.Contains('pcall(viewport.CreateVectorGraphics') -and
    $svgProbeLua.Contains('pcall(target.SetSVG, target, SVG_ASSET)') -and
    $svgProbeLua.Contains('pcall(target.ClearSVG, target)') -and
    $svgProbeLua.Contains('rawFileIDsCollected = false') -and
    $svgProbeLua.Contains('"svg.vector_graphics.set_svg"') -and
    $svgProbeLua.Contains('"svg.texture.set_svg"')
) "SVG probe A/B lifecycle and no raw fileID export"
Assert-Contract (
    $svgAssetText.Contains('<svg ') -and
    $svgAssetText.Contains('<path ') -and
    -not $svgAssetText.Contains('<script') -and
    -not $svgAssetText.Contains('href=') -and
    -not $svgAssetText.Contains('data:')
) "SVG probe asset is static and self-contained"
$minimapTextureBlock = [regex]::Match(
    $optionsLua,
    '(?s)function Options\.applyMinimapTexture\(texture\).*?\r?\nend'
)
Assert-Contract $minimapTextureBlock.Success "Minimap texture fallback implementation found"
Assert-Contract (
    $optionsLua.Contains('MINIMAP_FALLBACK_TEXTURE = "Interface\\Icons\\Trade_Engineering"') -and
    $minimapTextureBlock.Value.Contains('texture:SetTexture(MINIMAP_FALLBACK_TEXTURE)') -and
    -not $optionsLua.Contains('MINIMAP_SVG_ASSET') -and
    -not [regex]::IsMatch($optionsLua, '(?m)\btexture\s*:\s*SetSVG\s*\(') -and
    -not [regex]::IsMatch($optionsLua, '(?m)\btexture\s*\.\s*SetSVG\b') -and
    -not $minimapTextureBlock.Value.Contains('568154') -and
    -not $minimapTextureBlock.Value.Contains('soundAssets')
) "Minimap uses legacy gear fallback without SVG or sound FileDataID reuse"
$minimapButtonBlock = [regex]::Match(
    $optionsLua,
    '(?s)local function createMinimapButton\(\).*?EAM\.UI\.MinimapButton = btn\r?\nend'
)
Assert-Contract $minimapButtonBlock.Success "Minimap button implementation found"
Assert-Contract (
    $minimapButtonBlock.Value.Contains('background:SetSize(20, 20)') -and
    $minimapButtonBlock.Value.Contains('background:SetPoint("TOPLEFT", btn, "TOPLEFT", 7, -5)') -and
    $minimapButtonBlock.Value.Contains('icon:SetSize(17, 17)') -and
    $minimapButtonBlock.Value.Contains('icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 7, -6)') -and
    $minimapButtonBlock.Value.Contains('icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)') -and
    $minimapButtonBlock.Value.Contains('border:SetSize(53, 53)') -and
    $minimapButtonBlock.Value.Contains('border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)') -and
    -not $minimapButtonBlock.Value.Contains('border:SetPoint("CENTER"')
) "Minimap gear is inset inside the Blizzard tracking ring"
Assert-Contract (
    $flowPanelLua.Contains('EAM_FLOW_BUTTON_SVG') -and
    $flowPanelLua.Contains('EAM.Debug.SVGCapabilityProbe')
) "Flow panel exposes player-operated SVG probe"
Assert-Contract (
    $auraContainerLua.Contains('maxCreatedContainerCount = 18') -and
    $auraContainerLua.Contains('"nativeReloadRequired"')
) "Native container creation has a per-load hard bound"
Assert-Contract (
    -not $auraCompilerLua.Contains('tostring(plan.revision)') -and
    $auraCompilerLua.Contains('tostring(plan.layout.elementWidth)')
) "Aura fingerprint ignores unrelated revision and includes structure"

Assert-Contract (
    $constantsLua.Contains('API_BASELINE_LABEL = "12.1.0 PTR 8"') -and
    $constantsLua.Contains('API_BASELINE_BUILD = "69189"') -and
    $constantsLua.Contains('PROJECT_AUTHOR = "ziyuefan死鬥"') -and
    $constantsLua.Contains('PROJECT_REPOSITORY_URL = "https://github.com/ziyuefan/EventAlertModRemake"') -and
    $constantsLua.Contains('PROJECT_PAGES_URL = "https://ziyuefan.github.io/EventAlertModRemake/"')
) "About metadata constants"
$borderStyleKeys = @("selfHelpful", "selfHarmful", "targetHelpful", "targetHarmful", "spellCooldown", "itemCooldown", "groundEffect")
$missingBorderKeys = @($borderStyleKeys | Where-Object {
    -not $constantsLua.Contains("$_ = freeze({") -or -not $borderStylesLua.Contains("keys.$_")
})
Assert-Contract ($missingBorderKeys.Count -eq 0) "Seven fixed border styles" ($missingBorderKeys -join ", ")
Assert-Contract (
    $borderStylesLua.Contains('string.find(auraFilter, "HARMFUL", 1, true) == 1') -and
    $borderStylesLua.Contains('return unit == "target" and "HARMFUL" or "HELPFUL"') -and
    $iconPoolLua.Contains('function IconPool.applyTypeBorder(icon, alertState, frameName)') -and
    $rendererLua.Contains('IconPool.applyTypeBorder(icon, alertState, frameName)') -and
    $nativeRendererLua.Contains('borderStyleKey = AlertBorderStyles.resolveAura') -and
    $nativeRendererLua.Contains('AlertBorderStyles.apply(typeBorder, style.borderStyleKey)')
) "Legacy and Native fixed border routes"
Assert-Contract (
    $borderStylesLua.Contains('local BORDER_TEXTURE_PADDING = 3') -and
    $borderStylesLua.Contains('function AlertBorderStyles.anchorTexture') -and
    $iconPoolLua.Contains('CreateTexture(nil, "BORDER")') -and
    $iconPoolLua.Contains('Interface\\Buttons\\WHITE8X8') -and
    $iconPoolLua.Contains('AlertBorderStyles.anchorTexture(typeBorder, button)') -and
    $nativeRendererLua.Contains('AlertBorderStyles.anchorTexture(typeBorder, auraButton)')
) "Type border fully covers icon with deterministic 3px outer frame"
Assert-Contract (
    $auraServiceLua.Contains('state.auraFilter = nil') -and
    $auraServiceLua.Contains('state.auraFilter = auraFilter')
) "Legacy Aura state keeps static polarity"
Assert-Contract (
    $optionsLua.Contains('EAM_OPT_ABOUT_BTN') -and
    $optionsLua.Contains('aboutPanel.open()') -and
    $aboutPanelLua.Contains('function AboutPanel.getInformation()') -and
    $aboutPanelLua.Contains('function AboutPanel.formatInformation(info)') -and
    $aboutPanelLua.Contains('return false, "combatBlocked"')
) "About button, metadata, and combat guard"
$copyPanelViolations = @()
foreach ($entry in @(
    @{ Name = "FlowTestPanel"; Text = $flowPanelLua },
    @{ Name = "LiveTestPanel"; Text = $livePanelLua },
    @{ Name = "PromptExport"; Text = $promptExportLua }
)) {
    if ($entry.Text -match '(?m):\s*Copy\s*\(' -or -not $entry.Text.Contains('prepareEditBoxManualCopy')) {
        $copyPanelViolations += $entry.Name
    }
}
Assert-Contract ($copyPanelViolations.Count -eq 0) "Panels use manual Ctrl+C selection without EditBox:Copy" ($copyPanelViolations -join ", ")

$importerText = [System.IO.File]::ReadAllText($paths.Importer)
$buildFlagFunctionCount = [regex]::Matches(
    $importerText,
    '(?m)^\s*function\s+Get-RecomputedBuildFlags\s*\{'
).Count
$flowSchemaStageCount = [regex]::Matches(
    $importerText,
    '(?m)^\s*\$flowSchemaPath\s*=\s*Join-Path\b'
).Count
$rawBuildFlagStageCount = [regex]::Matches(
    $importerText,
    '(?m)^\s*\$rawBuildFlags\s*=\s*Get-RecomputedBuildFlags\b'
).Count
Assert-Contract (
    $buildFlagFunctionCount -eq 1 -and
    $flowSchemaStageCount -eq 1 -and
    $rawBuildFlagStageCount -eq 1
) "Importer validation stages are unique" (
    "buildFlagFunction=$buildFlagFunctionCount, flowSchema=$flowSchemaStageCount, rawBuildFlags=$rawBuildFlagStageCount"
)
Assert-Contract (
    $importerText.Contains('[ValidateSet("Auto", "Flow", "Live", "UnitPower", "SVG")]') -and
    $importerText.Contains('EAM_SVG_CAPABILITY_REPORT_JSON') -and
    $importerText.Contains('Schemas\EAM_SVGCapabilityReport.schema.json') -and
    $importerText.Contains('SVG status mismatch:') -and
    $importerText.Contains('SVG report must not collect raw file IDs.')
) "Importer accepts and revalidates SVG SavedVariables reports"
Assert-Contract (
    $importerText.Contains('@("svg.vector_graphics.set_svg", "svg.texture.set_svg")') -and
    $importerText.Contains('$vectorFileIDClasses = @("positive-number", "zero", "negative-number")') -and
    $importerText.Contains('$textureHasStates = @("unavailable", "true")') -and
    $importerText.Contains('$report.capabilities.textureClearSVG -ne $true') -and
    $importerText.Contains('$report.capabilities.interfaceRequired -ne $interfaceRequired')
) "Importer recomputes asymmetric SVG lifecycle and interface requirement"

$matrix = Read-Json $paths.MatrixData
$sessionLua = [System.IO.File]::ReadAllText($paths.SessionLua)
$caseMatches = [regex]::Matches($sessionLua, 'freeze\(\{\s*id\s*=\s*"(?<id>live\.[^"]+)",\s*category\s*=\s*"(?<category>[^"]+)"')
$luaCaseMap = @{}
foreach ($match in $caseMatches) {
    $luaCaseMap[$match.Groups["id"].Value] = $match.Groups["category"].Value
}
Assert-Contract ($luaCaseMap.Count -eq $matrix.cases.Count) "Lua live case count"
foreach ($case in $matrix.cases) {
    Assert-Contract ($luaCaseMap[[string]$case.id] -eq [string]$case.category) ("Live case mapping: " + $case.id)
}
Assert-Contract ($sessionLua.Contains("local MATRIX_VERSION = `"$($matrix.matrixVersion)`"")) "Live session matrix version"
$procedureViolations = @()
foreach ($case in $matrix.cases) {
    $expectedProcedure = '["' + [string]$case.id + '"] = [=[' + [string]$case.procedure + ']=],'
    if (-not $sessionLua.Contains($expectedProcedure)) {
        $procedureViolations += [string]$case.id
    }
}
Assert-Contract ($procedureViolations.Count -eq 0) "Live procedure text synchronized from JSON" ($procedureViolations -join ", ")
$flowLua = [System.IO.File]::ReadAllText($paths.FlowLua)
Assert-Contract ($flowLua.Contains("matrixVersion = `"$($matrix.matrixVersion)`"")) "Flow report matrix version"

$continuity = Read-Json $paths.ContinuityData
$continuityRaw = [System.IO.File]::ReadAllText($paths.ContinuityData)
$continuityDoc = [System.IO.File]::ReadAllText($paths.ContinuityDoc)
$issueLog = [System.IO.File]::ReadAllText($paths.IssueLog)
$agentsText = [System.IO.File]::ReadAllText($paths.Agents)
$contextText = [System.IO.File]::ReadAllText($paths.Context)
Assert-Contract ($continuityDoc.Contains([string]$continuity.snapshotVersion)) "Continuity document snapshot version"
Assert-Contract ($agentsText.Contains("Docs/28_PROJECT_CONTINUITY.md") -and $agentsText.Contains("Data/ProjectContinuity.json")) "AGENTS continuity routes"
Assert-Contract ($contextText.Contains("Docs/28_PROJECT_CONTINUITY.md") -and $contextText.Contains("Data/ProjectContinuity.json")) "AI context continuity routes"
Assert-Contract ([string]$continuity.current.liveValidation.matrixVersion -eq [string]$matrix.matrixVersion) "Continuity live matrix version"
Assert-Contract ([int]$continuity.current.liveValidation.required -eq $matrix.cases.Count) "Continuity live case count"
$offlineTotal = [int]$continuity.current.offlineValidation.passed +
    [int]$continuity.current.offlineValidation.failed +
    [int]$continuity.current.offlineValidation.skipped +
    [int]$continuity.current.offlineValidation.pending
Assert-Contract ($offlineTotal -eq [int]$continuity.current.offlineValidation.total) "Continuity offline summary arithmetic"
Assert-Contract (-not [regex]::IsMatch($continuityRaw, '(?i)[A-Z]:[\\/]')) "Continuity excludes absolute drive paths"
Assert-Contract (-not [regex]::IsMatch($continuityRaw, '(?i)\\\\')) "Continuity excludes UNC paths"
Assert-Contract (-not [regex]::IsMatch($continuityRaw, '(?i)\b(?:WTF|Account|SavedVariables)\b')) "Continuity excludes private game data terms"

$factIds = @{}
foreach ($fact in $continuity.facts) {
    $factID = [string]$fact.id
    Assert-Contract (-not $factIds.ContainsKey($factID)) ("Continuity unique fact: " + $factID)
    $factIds[$factID] = $true
}
$inferenceIds = @{}
foreach ($inference in $continuity.inferences) {
    $inferenceID = [string]$inference.id
    Assert-Contract (-not $inferenceIds.ContainsKey($inferenceID)) ("Continuity unique inference: " + $inferenceID)
    $inferenceIds[$inferenceID] = $true
    foreach ($factID in $inference.basedOnFactIds) {
        Assert-Contract ($factIds.ContainsKey([string]$factID)) ("Continuity inference fact reference: " + $inferenceID + " -> " + $factID)
    }
}
$workIds = @{}
$issueIds = @{}
foreach ($workItem in $continuity.workItems) {
    $workID = [string]$workItem.id
    $issueID = [string]$workItem.issueId
    Assert-Contract (-not $workIds.ContainsKey($workID)) ("Continuity unique work item: " + $workID)
    Assert-Contract (-not $issueIds.ContainsKey($issueID)) ("Continuity unique work issue: " + $issueID)
    $workIds[$workID] = $true
    $issueIds[$issueID] = $true
    $headingPattern = '(?m)^### [^\r\n]*' + [regex]::Escape($issueID) + '：'
    Assert-Contract ([regex]::Matches($issueLog, $headingPattern).Count -eq 1) ("Continuity issue heading: " + $issueID)
    foreach ($clientField in @("ptr", "xptr", "retail")) {
        if ([string]$workItem.validation.$clientField -eq "pass") {
            $hasLiveEvidence = @($workItem.evidenceRefs | Where-Object { [string]$_ -like "live:*" }).Count -gt 0
            Assert-Contract $hasLiveEvidence ("Continuity live pass evidence: " + $workID + "/" + $clientField)
        }
    }
}
$trialIds = @{}
foreach ($trial in $continuity.trials) {
    $trialID = [string]$trial.id
    Assert-Contract (-not $trialIds.ContainsKey($trialID)) ("Continuity unique trial: " + $trialID)
    Assert-Contract ($issueIds.ContainsKey([string]$trial.issueId)) ("Continuity trial issue reference: " + $trialID)
    $trialIds[$trialID] = $true
}
$unverifiedIds = @{}
foreach ($item in $continuity.unverified) {
    $itemID = [string]$item.id
    Assert-Contract (-not $unverifiedIds.ContainsKey($itemID)) ("Continuity unique unverified item: " + $itemID)
    $unverifiedIds[$itemID] = $true
}

$temporaryRoot = Join-Path (
    [System.IO.Path]::GetTempPath()
) ("EAM_ValidationContracts_" + [guid]::NewGuid().ToString("N"))
[void][System.IO.Directory]::CreateDirectory($temporaryRoot)
$temporaryImportOutput = Join-Path $temporaryRoot "Imported"

Invoke-ImporterContract -ImporterPath $paths.Importer -DataPath $paths.SVGObservedFixture -ReportType SVG -OutputDirectory $temporaryImportOutput -ExpectedExitCode 1 -Label "Importer preserves PTR 69189 Alpha 3 SVG observation as incomplete evidence"

$syntheticSVGPass = Copy-JsonValue (Read-Json $paths.SVGObservedFixture)
$syntheticSVGPass.status = "pass"
$syntheticSVGPass.boundaryWarnings = @()
$syntheticSVGPass.cases[1].clearReload = "pass"
$syntheticSVGPassPath = Join-Path $temporaryRoot "svg-pass-asymmetric.json"
Write-JsonFixture $syntheticSVGPassPath $syntheticSVGPass
Assert-JsonSchema $syntheticSVGPassPath $paths.SVGSchema "Synthetic asymmetric SVG pass JSON schema"
Invoke-ImporterContract -ImporterPath $paths.Importer -DataPath $syntheticSVGPassPath -ReportType SVG -OutputDirectory $temporaryImportOutput -ExpectedExitCode 0 -Label "Importer accepts Vector zero and Texture unavailable introspection"

$svgVectorMissingHas = Copy-JsonValue $syntheticSVGPass
$svgVectorMissingHas.capabilities.vectorHasSVG = $false
$svgVectorMissingHas.cases[0].hasSVG = "unavailable"
$svgVectorMissingHasPath = Join-Path $temporaryRoot "svg-pass-vector-missing-has.json"
Write-JsonFixture $svgVectorMissingHasPath $svgVectorMissingHas
Assert-JsonSchemaRejected $svgVectorMissingHasPath $paths.SVGSchema "Schema rejects SVG pass without Vector HasSVG"
Invoke-ImporterContract -ImporterPath $paths.Importer -DataPath $svgVectorMissingHasPath -ReportType SVG -OutputDirectory $temporaryImportOutput -ExpectedExitCode 1 -Label "Importer rejects SVG pass without Vector HasSVG"

$svgTextureLifecycleMissing = Copy-JsonValue $syntheticSVGPass
$svgTextureLifecycleMissing.cases[1].clearReload = "unavailable"
$svgTextureLifecycleMissingPath = Join-Path $temporaryRoot "svg-pass-texture-lifecycle-missing.json"
Write-JsonFixture $svgTextureLifecycleMissingPath $svgTextureLifecycleMissing
Assert-JsonSchemaRejected $svgTextureLifecycleMissingPath $paths.SVGSchema "Schema rejects SVG pass without Texture lifecycle"
Invoke-ImporterContract -ImporterPath $paths.Importer -DataPath $svgTextureLifecycleMissingPath -ReportType SVG -OutputDirectory $temporaryImportOutput -ExpectedExitCode 1 -Label "Importer rejects SVG pass without Texture lifecycle"

$svgTextureInvalidState = Copy-JsonValue $syntheticSVGPass
$svgTextureInvalidState.cases[1].hasSVG = "false"
$svgTextureInvalidStatePath = Join-Path $temporaryRoot "svg-pass-texture-invalid-state.json"
Write-JsonFixture $svgTextureInvalidStatePath $svgTextureInvalidState
Assert-JsonSchemaRejected $svgTextureInvalidStatePath $paths.SVGSchema "Schema rejects SVG pass with invalid Texture introspection state"
Invoke-ImporterContract -ImporterPath $paths.Importer -DataPath $svgTextureInvalidStatePath -ReportType SVG -OutputDirectory $temporaryImportOutput -ExpectedExitCode 1 -Label "Importer rejects SVG pass with invalid Texture introspection state"

$missingDataPath = Join-Path $temporaryRoot "schema-probe-missing.json"
$missingDataResult = Get-JsonSchemaRejectionResult `
    -DataPath $missingDataPath `
    -SchemaPath $paths.LiveSchema
Assert-Contract (
    $missingDataResult.ExpectedRejection -eq $false -and
    $missingDataResult.InfrastructureError -eq $true
) "Schema rejection classifier refuses missing-file infrastructure errors" $missingDataResult.Detail

$malformedSchemaPath = Join-Path $temporaryRoot "malformed-schema.json"
[System.IO.File]::WriteAllText(
    $malformedSchemaPath,
    '{"type":',
    [System.Text.UTF8Encoding]::new($false)
)
$malformedSchemaResult = Get-JsonSchemaRejectionResult `
    -DataPath $paths.LiveFixture `
    -SchemaPath $malformedSchemaPath
Assert-Contract (
    $malformedSchemaResult.ExpectedRejection -eq $false -and
    $malformedSchemaResult.InfrastructureError -eq $true
) "Schema rejection classifier refuses malformed-schema infrastructure errors" $malformedSchemaResult.Detail

if ($FlowReport -and (Test-Path -LiteralPath $FlowReport)) {
    Invoke-ImporterContract `
        -ImporterPath $paths.Importer `
        -DataPath $FlowReport `
        -ReportType Flow `
        -OutputDirectory $temporaryImportOutput `
        -ExpectedExitCode 0 `
        -Label "Importer accepts schema 2 Flow contract" `
        -ExpectedText "IMPORTED_VALIDATION_STATUS=pass"

    $flowRawFlagMismatch = Copy-JsonValue (Read-Json $FlowReport)
    $flowRawFlagMismatch.environment.buildFlags.isPublicTestClient = $false
    $flowRawFlagMismatch.environment.buildFlags.isTestBuild = $false
    $flowRawFlagMismatch.environment.buildFlags.isBetaBuild = $false
    $flowRawFlagMismatchPath = Join-Path $temporaryRoot "flow-schema2-raw-flag-mismatch.json"
    Write-JsonFixture $flowRawFlagMismatchPath $flowRawFlagMismatch
    Assert-JsonSchema `
        $flowRawFlagMismatchPath `
        $paths.FlowSchema `
        "Flow raw-flag mismatch remains structurally valid"
    Invoke-ImporterContract `
        -ImporterPath $paths.Importer `
        -DataPath $flowRawFlagMismatchPath `
        -ReportType Flow `
        -OutputDirectory $temporaryImportOutput `
        -ExpectedExitCode 1 `
        -Label "Importer rejects schema 2 Flow raw-flag mismatch" `
        -ExpectedText "Build flag aggregate mismatch"
}
$syntheticCases = @(
    foreach ($definition in $matrix.cases) {
        [ordered]@{
            id = [string]$definition.id
            category = [string]$definition.category
            required = $true
            status = "pass"
            note = "synthetic contract only"
        }
    }
)
$syntheticLivePass = [ordered]@{
    schema = 1
    type = "EAM_LIVE_VALIDATION_REPORT"
    purpose = "rqa-signoff"
    matrixVersion = [string]$matrix.matrixVersion
    status = "pass"
    session = [ordered]@{
        id = "EAM-RQA-SYNTHETIC-CONTRACT-NOT-LIVE"
        phase = "complete"
        reloadSequence = 1
        resumedAfterReload = $true
        humanObserved = $true
    }
    environment = [ordered]@{
        product = "wow_retail"
        executionSource = "client"
        clientChannel = "PTR"
        declaredInstallation = "_ptr_"
        declaredInstallationEvidence = "user-asserted"
        patch = "12.1.0"
        build = "synthetic-not-live"
        buildDate = "synthetic"
        interface = 120100
        targetInterface = 120100
        projectID = 1
        isTestBuild = $true
        isTestBuildKnown = $true
        buildFlags = [ordered]@{
            isPublicTestClient = $true
            isTestBuild = $true
            isBetaBuild = $false
        }
        locale = "zhTW"
        source = "ptr-live-manual"
        channelValidation = "pass"
    }
    automation = [ordered]@{
        gameInputAutomated = $false
        reloadUIAutomated = $false
        playerOperated = $true
    }
    capabilities = [ordered]@{
        syntheticContract = $true
    }
    summary = [ordered]@{
        total = $matrix.cases.Count
        required = $matrix.cases.Count
        passed = $matrix.cases.Count
        failed = 0
        blocked = 0
        pending = 0
    }
    cases = $syntheticCases
    boundaryWarnings = @()
}

$syntheticPassPath = Join-Path $temporaryRoot "live-pass-synthetic.json"
Write-JsonFixture $syntheticPassPath $syntheticLivePass
Assert-JsonSchema $syntheticPassPath $paths.LiveSchema "Synthetic complete Live pass JSON schema"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $syntheticPassPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects synthetic Live contract" `
    -ExpectedText "Synthetic or mock Live payload cannot be imported as player evidence."

$noReload = Copy-JsonValue $syntheticLivePass
$noReload.session.reloadSequence = 0
$noReload.session.resumedAfterReload = $false
$noReloadPath = Join-Path $temporaryRoot "live-pass-without-reload.json"
Write-JsonFixture $noReloadPath $noReload
Assert-JsonSchemaRejected $noReloadPath $paths.LiveSchema "Schema rejects Live pass without reload evidence"
$noReloadRejectionResult = Get-JsonSchemaRejectionResult `
    -DataPath $noReloadPath `
    -SchemaPath $paths.LiveSchema
Assert-Contract (
    $noReloadRejectionResult.ExpectedRejection -eq $true -and
    $noReloadRejectionResult.InfrastructureError -eq $false
) "Schema rejection classifier accepts validation failures only" $noReloadRejectionResult.Detail
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $noReloadPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects Live pass without reload evidence" `
    -ExpectedText "schema validation failed"

$unknownIdentity = Copy-JsonValue $syntheticLivePass
$unknownIdentity.environment.isTestBuild = $false
$unknownIdentity.environment.isTestBuildKnown = $false
$unknownIdentity.environment.buildFlags.isPublicTestClient = "unknown"
$unknownIdentity.environment.buildFlags.isTestBuild = "unknown"
$unknownIdentity.environment.buildFlags.isBetaBuild = "unknown"
$unknownIdentityPath = Join-Path $temporaryRoot "live-pass-unknown-build-identity.json"
Write-JsonFixture $unknownIdentityPath $unknownIdentity
Assert-JsonSchemaRejected $unknownIdentityPath $paths.LiveSchema "Schema rejects Live pass with unknown build identity"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $unknownIdentityPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects Live pass with unknown build identity" `
    -ExpectedText "schema validation failed"

$rawUnknownAggregate = Copy-JsonValue $syntheticLivePass
$rawUnknownAggregate.environment.buildFlags.isPublicTestClient = "unknown"
$rawUnknownAggregate.environment.buildFlags.isTestBuild = "unknown"
$rawUnknownAggregate.environment.buildFlags.isBetaBuild = "unknown"
$rawUnknownAggregatePath = Join-Path $temporaryRoot "live-pass-raw-unknown-aggregate-known.json"
Write-JsonFixture $rawUnknownAggregatePath $rawUnknownAggregate
Assert-JsonSchemaRejected $rawUnknownAggregatePath $paths.LiveSchema "Schema rejects Live pass whose raw build flags are all unknown"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $rawUnknownAggregatePath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects raw-unknown aggregate-known Live report" `
    -ExpectedText "schema validation failed"

$rawFalseAggregateTrue = Copy-JsonValue $syntheticLivePass
$rawFalseAggregateTrue.environment.buildFlags.isPublicTestClient = $false
$rawFalseAggregateTrue.environment.buildFlags.isTestBuild = $false
$rawFalseAggregateTrue.environment.buildFlags.isBetaBuild = $false
$rawFalseAggregateTruePath = Join-Path $temporaryRoot "live-pass-raw-false-aggregate-true.json"
Write-JsonFixture $rawFalseAggregateTruePath $rawFalseAggregateTrue
Assert-JsonSchema $rawFalseAggregateTruePath $paths.LiveSchema "Raw-false aggregate-true fixture remains structurally valid"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $rawFalseAggregateTruePath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects raw-false aggregate-true Live report" `
    -ExpectedText "Build flag aggregate mismatch"

$rawTrueAggregateFalse = Copy-JsonValue $syntheticLivePass
$rawTrueAggregateFalse.environment.isTestBuild = $false
$rawTrueAggregateFalse.environment.buildFlags.isPublicTestClient = $true
$rawTrueAggregateFalse.environment.buildFlags.isTestBuild = $false
$rawTrueAggregateFalse.environment.buildFlags.isBetaBuild = $false
$rawTrueAggregateFalsePath = Join-Path $temporaryRoot "live-pass-raw-true-aggregate-false.json"
Write-JsonFixture $rawTrueAggregateFalsePath $rawTrueAggregateFalse
Assert-JsonSchema $rawTrueAggregateFalsePath $paths.LiveSchema "Raw-true aggregate-false fixture remains structurally valid"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $rawTrueAggregateFalsePath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects raw-true aggregate-false Live report" `
    -ExpectedText "Build flag aggregate mismatch"

$privacyFixture = Copy-JsonValue $syntheticLivePass
$privacyFixture.status = "incomplete"
$privacyFixture.session.phase = "active"
$privacyFixture.boundaryWarnings = @("syntheticPrivacyFixture")
$privacyFixture.cases[0].note = "D:\World of Warcraft\_ptr_\WTF\Account\PRIVATE"
$privacyPath = Join-Path $temporaryRoot "live-private-path.json"
Write-JsonFixture $privacyPath $privacyFixture
Assert-JsonSchema $privacyPath $paths.LiveSchema "Privacy fixture remains structurally valid"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $privacyPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects private path values" `
    -ExpectedText "Forbidden privacy value"

$deepPrivacyFixture = Copy-JsonValue $syntheticLivePass
$deepCapabilities = [ordered]@{}
$deepCursor = $deepCapabilities
for ($depth = 1; $depth -le 31; $depth++) {
    $nextLevel = [ordered]@{}
    $deepCursor["level$depth"] = $nextLevel
    $deepCursor = $nextLevel
}
$deepCursor["privatePath"] = "D:\World of Warcraft\_ptr_\WTF\Account\PRIVATE"
$deepPrivacyFixture.capabilities = $deepCapabilities
$deepPrivacyPath = Join-Path $temporaryRoot "live-private-path-over-depth-limit.json"
Write-JsonFixture $deepPrivacyPath $deepPrivacyFixture -Depth 100
Assert-JsonSchema $deepPrivacyPath $paths.LiveSchema "Deep privacy fixture remains structurally valid"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $deepPrivacyPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects payloads beyond privacy scan depth" `
    -ExpectedText "Privacy scan depth exceeded"

$summaryMismatch = Copy-JsonValue $syntheticLivePass
$summaryMismatch.status = "incomplete"
$summaryMismatch.session.phase = "active"
$summaryMismatch.boundaryWarnings = @("syntheticSummaryFixture")
$summaryMismatch.summary.passed = 17
$summaryMismatch.summary.pending = 1
$summaryMismatchPath = Join-Path $temporaryRoot "live-summary-mismatch.json"
Write-JsonFixture $summaryMismatchPath $summaryMismatch
Assert-JsonSchema $summaryMismatchPath $paths.LiveSchema "Summary mismatch fixture remains structurally valid"
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $summaryMismatchPath `
    -ReportType Live `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer rejects recomputed summary mismatch" `
    -ExpectedText "Summary mismatch"

$legacyFlow = [ordered]@{
    schema = 1
    type = "EAM_FLOW_VALIDATION_REPORT"
    status = "pass"
    suite = "all"
    generatedAtSessionMs = 0
    environment = [ordered]@{
        source = "retail-client"
        declaredInstallation = "_retail_"
        patch = "12.0.7"
        build = "synthetic-not-live"
        interface = 120007
    }
    cases = @(
        [ordered]@{
            id = "synthetic.legacy"
            suite = "core"
            status = "pass"
            completed = $true
            durationMs = 0
            message = "synthetic contract only"
        }
    )
    boundaryWarnings = @()
    summary = [ordered]@{
        total = 1
        passed = 1
        failed = 0
        skipped = 0
        pending = 0
    }
}
$legacyFlowPath = Join-Path $temporaryRoot "flow-schema1-legacy.json"
Write-JsonFixture $legacyFlowPath $legacyFlow
Invoke-ImporterContract `
    -ImporterPath $paths.Importer `
    -DataPath $legacyFlowPath `
    -ReportType Flow `
    -OutputDirectory $temporaryImportOutput `
    -ExpectedExitCode 1 `
    -Label "Importer refuses schema 1 Flow signoff" `
    -ExpectedText "IMPORTED_VALIDATION_SOURCE=legacy-unverified"

$featureLocaleKeys = @(
    "EAM_OPT_LANGUAGE_PREFIX",
    "EAM_OPT_LANGUAGE_RELOAD",
    "EAM_FLOW_BUTTON_COPY",
    "EAM_FLOW_STATUS_COPIED",
    "EAM_LIVE_COPY",
    "EAM_LIVE_COPIED",
    "EAM_COPY_SELECTION_FAILED",
    "EAM_PROMPT_COPY_SELECT",
    "EAM_PROMPT_COPY_SELECTED",
    "EAM_LIVE_CASE_PROCEDURE",
    "EAM_OPT_ABOUT_BTN",
    "EAM_ABOUT_TITLE",
    "EAM_ABOUT_ADDON_VERSION",
    "EAM_ABOUT_AUTHOR",
    "EAM_ABOUT_API_BASELINE",
    "EAM_ABOUT_COMPATIBILITY",
    "EAM_ABOUT_CLIENT_FORMAT",
    "EAM_ABOUT_REPOSITORY",
    "EAM_ABOUT_PAGES",
    "EAM_ABOUT_CLOSE",
    "EAM_ABOUT_COMBAT_BLOCKED",
    "EAM_ABOUT_CHANNEL_UNCONFIRMED",
    "EAM_ABOUT_UNKNOWN",    "EAM_LIVE_CASE_AURA_SINGLE_COUNTDOWN",
    "EAM_LIVE_CASE_AURA_DUAL_COUNTDOWN",
    "EAM_LIVE_CASE_SPELL_COOLDOWN",
    "EAM_LIVE_CASE_ITEM_COOLDOWN",
    "EAM_LIVE_CASE_GROUND_AUTO",
    "EAM_LIVE_CASE_GROUND_FALLBACK",
    "EAM_LIVE_CASE_SWIPE_ALPHA",
    "EAM_LIVE_CASE_TARGET_AURA_TRANSITION",
    "EAM_LIVE_CASE_NATIVE_BORDER",
    "EAM_LIVE_CASE_UNITPOWER_SECONDARY",
    "EAM_LIVE_CASE_UNITPOWER_PRIMARY",
    "EAM_FLOW_BUTTON_DUAL_COUNTDOWN",
    "EAM_FLOW_BUTTON_DUAL_COUNTDOWN_OFF",
    "EAM_FLOW_DUAL_COUNTDOWN_UNAVAILABLE",
    "EAM_FLOW_DUAL_COUNTDOWN_RELOAD",
    "EAM_FLOW_DUAL_COUNTDOWN_ENABLED",
    "EAM_FLOW_DUAL_COUNTDOWN_DISABLED",
    "EAM_OPT_AURA_SOUND_TITLE",
    "EAM_OPT_AURA_SOUND_ADDED",
    "EAM_OPT_AURA_SOUND_APPLICATIONS_INCREASED",
    "EAM_OPT_AURA_SOUND_REMOVED",
    "EAM_OPT_AURA_SOUND_INHERIT",
    "EAM_OPT_AURA_SOUND_DISABLED",
    "EAM_OPT_AURA_SOUND_TEST_ASSET_ONLY",
    "EAM_LIVE_CASE_AURA_SOUND_ADDED",
    "EAM_LIVE_CASE_AURA_SOUND_APPLICATIONS",
    "EAM_LIVE_CASE_AURA_SOUND_REMOVED",
    "EAM_FLOW_BUTTON_UNIT_POWER",
    "EAM_FLOW_BUTTON_UNIT_POWER_STOP",
    "EAM_UNIT_POWER_PROBE_UNAVAILABLE",
    "EAM_UNIT_POWER_PROBE_START_FAILED",
    "EAM_UNIT_POWER_PROBE_RUNNING",
    "EAM_UNIT_POWER_PROBE_STOPPED",
    "EAM_UNIT_POWER_PROBE_TITLE",
    "EAM_UNIT_POWER_PROBE_PRIMARY",
    "EAM_UNIT_POWER_PROBE_SELECTED",
    "EAM_UNIT_POWER_PROBE_PASS",
    "EAM_UNIT_POWER_PROBE_FAIL",
    "EAM_UNIT_POWER_PROBE_BLOCKED",
    "EAM_FLOW_BUTTON_SVG",
    "EAM_FLOW_BUTTON_SVG_STOP",
    "EAM_SVG_CLIENT_REQUIRED",
    "EAM_SVG_PROBE_UNAVAILABLE",
    "EAM_SVG_PROBE_START_FAILED",
    "EAM_SVG_PROBE_RUNNING",
    "EAM_SVG_PROBE_STOPPED",
    "EAM_SVG_PROBE_TITLE",
    "EAM_SVG_PROBE_DESC",
    "EAM_SVG_PROBE_VECTOR",
    "EAM_SVG_PROBE_TEXTURE",
    "EAM_SVG_PROBE_PASS",
    "EAM_SVG_PROBE_FAIL",
    "EAM_SVG_PROBE_BLOCKED",
    "EAM_SVG_PROBE_FINISH",
    "EAM_OPT_THEME_PREFIX",
    "EAM_OPT_THEME_CHANGED",
    "EAM_OPT_THEME_COMBAT",
    "EAM_OPT_POWER_FRENZY",
    "EAM_OPT_POWER_PET_ENERGY"
)

foreach ($locale in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $localeText = [System.IO.File]::ReadAllText((Join-Path $root ("Locale\$locale.lua")))
    $missing = @($jsonPlacementIDs | Where-Object { -not $localeText.Contains("EAM_PLACEMENT_$_") })
    Assert-Contract ($missing.Count -eq 0) ("Locale placement keys: $locale") ($missing -join ", ")

    $featureViolations = @()
    foreach ($featureKey in $featureLocaleKeys) {
        $pattern = "(?m)^\s*L\." + [regex]::Escape($featureKey) + "\s*="
        $count = [regex]::Matches($localeText, $pattern).Count
        if ($count -ne 1) {
            $featureViolations += "$featureKey=$count"
        }
    }
    Assert-Contract ($featureViolations.Count -eq 0) ("Locale feature keys exactly once: $locale") ($featureViolations -join ", ")
}

$localeNames = @("enUS", "zhTW", "zhCN", "koKR", "ruRU")
$localeKeySets = @{}
foreach ($localeName in $localeNames) {
    $localePath = Join-Path $root ("Locale\" + $localeName + ".lua")
    $localeContent = [System.IO.File]::ReadAllText($localePath)
    $localeKeySets[$localeName] = @(
        [regex]::Matches($localeContent, "(?m)^\s*L\.([A-Za-z_][A-Za-z0-9_]*)\s*=") |
            ForEach-Object { $_.Groups[1].Value } |
            Sort-Object -Unique
    )
}
$missingRussianKeys = @($localeKeySets["enUS"] | Where-Object { $_ -notin $localeKeySets["ruRU"] })
Assert-Contract ($missingRussianKeys.Count -eq 0) "Russian locale mirrors enUS L keys" ($missingRussianKeys -join ", ")
$forbiddenLocalePhraseViolations = @()
foreach ($localeName in $localeNames) {
    $localePath = Join-Path $root ("Locale\" + $localeName + ".lua")
    $localeContent = [System.IO.File]::ReadAllText($localePath)
    if ($localeContent.Contains("自端")) {
        $forbiddenLocalePhraseViolations += $localeName
    }
}
Assert-Contract (
    $forbiddenLocalePhraseViolations.Count -eq 0
) "Five supported locales exclude the invalid phrase 自端" ($forbiddenLocalePhraseViolations -join ", ")

$commonLocale = [System.IO.File]::ReadAllText((Join-Path $root "Locale\Common.lua"))
$autoDetectLabelCount = [regex]::Matches($commonLocale, 'label\s*=\s*"Auto Detect"').Count
Assert-Contract ($autoDetectLabelCount -eq 1) "Auto Detect label is a single fixed English option" ("count=$autoDetectLabelCount")
$languageValues = @("auto", "enUS", "zhTW", "zhCN", "koKR", "ruRU")
$missingLanguageValues = @($languageValues | Where-Object { -not $commonLocale.Contains(('value = "' + $_ + '"')) })
Assert-Contract ($missingLanguageValues.Count -eq 0) "Locale catalog contains all language selections" ($missingLanguageValues -join ", ")
Assert-Contract ($commonLocale.Contains('requested = "auto"')) "Auto Detect is the default locale selection"
$expectedThemeValues = @("eam", "ff7", "winxp", "win7", "win10", "win31", "borland", "doscrt", "eten", "redalert", "aqua")
$missingThemeValues = @($expectedThemeValues | Where-Object { -not $themeLua.Contains(('value = "' + $_ + '"')) })
$missingSavedThemeValues = @($expectedThemeValues | Where-Object { -not $savedVariablesLua.Contains(('value == "' + $_ + '"')) })
$themeOptionCount = [regex]::Matches($themeLua, '\{ value = "(?:eam|ff7|winxp|win7|win10|win31|borland|doscrt|eten|redalert|aqua)"').Count
Assert-Contract (
    $missingThemeValues.Count -eq 0 -and
    $missingSavedThemeValues.Count -eq 0 -and
    $themeOptionCount -eq $expectedThemeValues.Count -and
    $themeLua.Contains('label = "Borland C++ IDE"') -and
    $themeLua.Contains('label = "倚天中文"') -and
    $themeLua.Contains('label = "Red Alert"')
) "Theme catalog and SavedVariables contain eleven allowed themes" (
    "themeMissing=" + ($missingThemeValues -join ",") + "; savedMissing=" + ($missingSavedThemeValues -join ",") + "; options=$themeOptionCount"
)
$themeLocaleKeys = @(
    "EAM_THEME_EAM", "EAM_THEME_FF7", "EAM_THEME_WINXP", "EAM_THEME_WIN7",
    "EAM_THEME_WIN10", "EAM_THEME_WIN31", "EAM_THEME_BORLAND", "EAM_THEME_DOSCRT",
    "EAM_THEME_ETEN", "EAM_THEME_REDALERT", "EAM_THEME_AQUA"
)
$missingThemeLocaleKeys = @()
foreach ($localeName in $localeNames) {
    $localePath = Join-Path $root ("Locale\" + $localeName + ".lua")
    $localeContent = [System.IO.File]::ReadAllText($localePath)
    foreach ($themeLocaleKey in $themeLocaleKeys) {
        if (-not $localeContent.Contains("L.$themeLocaleKey")) {
            $missingThemeLocaleKeys += ($localeName + ":" + $themeLocaleKey)
        }
    }
}
Assert-Contract ($missingThemeLocaleKeys.Count -eq 0) "Five locales cover all eleven theme labels" ($missingThemeLocaleKeys -join ", ")

$confirmLocaleKeys = @(
    "EAM_OPT_CONFIRM_NON_CLASS_SPELL",
    "EAM_OPT_CONFIRM_TITLE",
    "EAM_OPT_CONFIRM_BTN",
    "EAM_OPT_CANCEL_BTN"
)
$missingConfirmLocaleKeys = @()
foreach ($localeName in $localeNames) {
    $localePath = Join-Path $root ("Locale\" + $localeName + ".lua")
    $localeContent = [System.IO.File]::ReadAllText($localePath)
    foreach ($confirmLocaleKey in $confirmLocaleKeys) {
        if (-not $localeContent.Contains("L.$confirmLocaleKey")) {
            $missingConfirmLocaleKeys += ($localeName + ":" + $confirmLocaleKey)
        }
    }
}
Assert-Contract ($missingConfirmLocaleKeys.Count -eq 0) "Five locales cover all non-class spell confirmation dialog keys" ($missingConfirmLocaleKeys -join ", ")

$resourceLocaleReference = [System.IO.File]::ReadAllText((Join-Path $root "Locale\enUS.lua"))
$resourceLocaleKeys = @(
    [regex]::Matches($resourceLocaleReference, '(?m)^L\.(EAM_RESOURCE_[A-Z0-9_]+)\s*=') |
    ForEach-Object { $_.Groups[1].Value } |
    Sort-Object -Unique
)
$missingResourceLocaleKeys = @()
foreach ($localeName in $localeNames) {
    $localePath = Join-Path $root ("Locale\" + $localeName + ".lua")
    $localeContent = [System.IO.File]::ReadAllText($localePath)
    foreach ($resourceLocaleKey in $resourceLocaleKeys) {
        $assignmentCount = [regex]::Matches(
            $localeContent,
            '(?m)^L\.' + [regex]::Escape($resourceLocaleKey) + '\s*='
        ).Count
        if ($assignmentCount -ne 1) {
            $missingResourceLocaleKeys += ($localeName + ":" + $resourceLocaleKey + ":" + $assignmentCount)
        }
    }
}
Assert-Contract (
    $resourceLocaleKeys.Count -ge 50 -and
    $missingResourceLocaleKeys.Count -eq 0
) "Five locales cover every player resource panel and resource-name key exactly once" ($missingResourceLocaleKeys -join ", ")
Assert-Contract (
    $savedVariablesLua.Contains('theme = "eam"') -and
    $savedVariablesLua.Contains('function SavedVariables.updateTheme') -and
    $savedVariablesLua.Contains('function SavedVariables.updateAlertPriority') -and
    $savedVariablesLua.Contains('invalidThemeDefaulted')
) "SavedVariables owns theme default, normalization, theme updates, and Aura priority updates"


$savedVariablesSource = [System.IO.File]::ReadAllText((Join-Path $root "Core\SavedVariables.lua"))
Assert-Contract ($savedVariablesSource.Contains('language = "auto"')) "SavedVariables language default is auto"
Assert-Contract ($savedVariablesSource.Contains("function SavedVariables.updateLanguage")) "SavedVariables owns language updates"

$optionsSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\Options.lua"))
Assert-Contract ($optionsSource.Contains("EAM.Locale.LanguageOptions")) "Options exposes language dropdown choices"
Assert-Contract ($optionsSource.Contains("saved.updateLanguage(option.value)")) "Language dropdown writes through SavedVariables"
$languageOptionsIndex = $optionsSource.IndexOf("local languageOptions = EAM.Locale and EAM.Locale.LanguageOptions or {}")
$languageOptionsSlice = ""
if ($languageOptionsIndex -ge 0) {
    $languageOptionsLength = [Math]::Min(1800, $optionsSource.Length - $languageOptionsIndex)
    $languageOptionsSlice = $optionsSource.Substring($languageOptionsIndex, $languageOptionsLength)
}
Assert-Contract (
    $languageOptionsIndex -ge 0 -and
    $languageOptionsSlice.Contains("menuButtonText:SetText(option.label)") -and
    -not $languageOptionsSlice.Contains("bindText(menuButtonText, option.labelKey, option.label)")
) "Language dropdown rows use visible native labels without a missing labelKey"
Assert-Contract (
    $optionsSource.Contains('function Options.parseBatchIDs(value)') -and
    $optionsSource.Contains('value:gsub("；", ";")') -and
    $optionsSource.Contains('value:gmatch("[^%s;,]+")')
) "Batch ID parser accepts semicolon and whitespace/newline separators"
Assert-Contract (
    $optionsSource.Contains('"EAM_AlertBatchScrollFrame"') -and
    $optionsSource.Contains('"UIPanelScrollFrameTemplate"') -and
    $optionsSource.Contains('batchScrollFrame:SetScrollChild(batchEditBox)')
) "Batch ID panel uses a multiline ScrollFrame"
Assert-Contract (
    $optionsSource.Contains('"EAM_OPT_BATCH_LOAD"') -and
    $optionsSource.Contains('Options.buildCurrentCategoryIDText(category)') -and
    $optionsSource.Contains('"EAM_OPT_BATCH_SELECT"') -and
    $optionsSource.Contains('prepareEditBoxManualCopy(batchEditBox)') -and
    $optionsSource.Contains('"EAM_OPT_BATCH_ADD"') -and
    $optionsSource.Contains('Options.applyBatchIDs(')
) "Batch ID panel exposes load-current, select-copy, and add-all actions"

Assert-Contract (
    $optionsSource.Contains('if isCurrentClassSpell(alertOrSpellID) then') -and
    $optionsSource.Contains('return EAM.Constants.AURA_CATALOG_SCOPE_SELF') -and
    [regex]::IsMatch(
        $optionsSource,
        '(?s)options\.catalogScope = scope\s*options\.fromPlayer = false\s*.*?saved\.addAuraAlert\("player", id, options\)'
    ) -and
    [regex]::IsMatch(
        $optionsSource,
        '(?s)options\.catalogScope = EAM\.Constants\.AURA_CATALOG_SCOPE_CROSS_CLASS\s*options\.fromPlayer = false\s*.*?saved\.addAuraAlert\("player", id, options\)'
    ) -and
    [regex]::IsMatch(
        $optionsSource,
        '(?s)options\.catalogScope = resolveAuraCatalogScope\(id\)\s*options\.fromPlayer = false\s*.*?saved\.addAuraAlert\("target", id, options\)'
    )
) "Aura category defaults use fromPlayer=false for self, target, and cross-class"
Assert-Contract (
    $optionsSource.Contains('local function isExistingSpell(spellID)') -and
    [regex]::IsMatch(
        $optionsSource,
        '(?s)if category ~= 5 and not isExistingSpell\(id\) then\s*return false, nil, "spellNotFound"'
    )
) "Missing SpellIDs are rejected through isExistingSpell"

Assert-Contract (
    $optionsSource.Contains('Options.showNonClassSpellConfirmDialog') -and
    $optionsSource.Contains('"EAM_ConfirmNonClassSpellFrame"') -and
    $optionsSource.Contains('EAM_OPT_CONFIRM_NON_CLASS_SPELL') -and
    $optionsSource.Contains('Options.addAlertToCurrentCategory(targetID, true)') -and
    $optionsSource.Contains('(force == true) and EAM.Constants.AURA_CATALOG_SCOPE_SELF or resolveAuraCatalogScope(id)') -and
    [regex]::IsMatch(
        $optionsSource,
        '(?s)if not force and Options\.currentCategory == 1 and not isCurrentClassSpell\(id\) then'
    )
) "Non-class spell add triggers interactive confirmation dialog and force-adds to current category"

$profilePanelSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\ProfileCodecPanel.lua"))
Assert-Contract (
    $profilePanelSource.Contains('"EAM_ProfileCodecScrollFrame"') -and
    $profilePanelSource.Contains('"UIPanelScrollFrameTemplate"') -and
    $profilePanelSource.Contains('scrollFrame:SetScrollChild(editBox)')
) "Profile panel uses a multiline ScrollFrame"
Assert-Contract (
    $optionsSource.Contains('"EAM_OPT_PROFILE_BTN"') -and
    $optionsSource.Contains('EAM.UI and EAM.UI.ProfileCodecPanel') -and
    $optionsSource.Contains('profilePanel.open()')
) "Options exposes the Profile panel entry"

$mainSource = [System.IO.File]::ReadAllText((Join-Path $root "Core\Main.lua"))
$flowRunnerSource = [System.IO.File]::ReadAllText((Join-Path $root "Debug\FlowTestRunner.lua"))
$cooldownServiceSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\CooldownService.lua"))
$wow121MockSource = [System.IO.File]::ReadAllText((Join-Path $governanceRoot "Tests\Mocks\WoW121AuraMock.lua"))
$libStubSource = [System.IO.File]::ReadAllText($paths.LibStubLua)
$libButtonGlowSource = [System.IO.File]::ReadAllText($paths.LibButtonGlowLua)
$profileCodecSource = [System.IO.File]::ReadAllText((Join-Path $root "Core\ProfileCodec.lua"))
Assert-Contract (
    $cooldownServiceSource.Contains('activatedAlerts = {}') -and
    $cooldownServiceSource.Contains('activationSpellIDs = {}') -and
    $cooldownServiceSource.Contains('chargeSpentObserved = {}') -and
    $cooldownServiceSource.Contains('router.register("UNIT_SPELLCAST_SUCCEEDED", CooldownService.onSpellcastSucceeded)') -and
    $cooldownServiceSource.Contains('eventName ~= "UNIT_SPELLCAST_SUCCEEDED" or unit ~= "player"') -and
    $cooldownServiceSource.Contains('function CooldownService.activateSpell') -and
    $cooldownServiceSource.Contains('function CooldownService.onVisualTimerExpired') -and
    $cooldownServiceSource.Contains('function CooldownService.onCombatEvent')
) "Cooldown activation is gated by exact player cast and service-owned timer refresh"
Assert-Contract (
    $cooldownServiceSource.Contains('local behaviorRemove = resolveBehavior(alert, "cooldownRemoveAura")') -and
    $cooldownServiceSource.Contains('local behaviorOutside = resolveBehavior(alert, "showSCDOutsideCombat")') -and
    $cooldownServiceSource.Contains('local behaviorGlow = resolveBehavior(alert, "glowSCDWhenUsable")') -and
    $cooldownServiceSource.Contains('state.usableGlow = state.completed and behaviorGlow or false') -and
    $rendererLua.Contains('cooldownService.onVisualTimerExpired(token.alertID)') -and
    $rendererLua.Contains('alertState.usableGlow')
) "Cooldown visibility, completion removal, and usable glow route through service state"
Assert-Contract (
    $cooldownServiceSource.Contains('state.isChargeBased = isChargeBased') -and
    $cooldownServiceSource.Contains('state.displayMaxValue = isChargeBased and maxCharges or nil') -and
    $cooldownServiceSource.Contains('state.chargeFullSafe = chargeFullSafe') -and
    $cooldownServiceSource.Contains('state.chargeSpentObserved = chargeSpentObserved') -and
    $cooldownServiceSource.Contains('state.chargeCompletionDeferred = chargeCompletionDeferred') -and
    $cooldownServiceSource.Contains('C_Spell.GetSpellCharges') -and
    $rendererLua.Contains('formatChargeText(alertState)') -and
    $iconPoolLua.Contains('function IconPool.setGlow') -and
    $iconPoolLua.Contains('SetDrawEdge') -and
    $iconPoolLua.Contains('CreateAnimationGroup') -and
    $flowRunnerSource.Contains('id = "cooldown.charges_contract"')
) "Charge state, cooldown edge suppression, and animated glow are covered"
Assert-Contract (
    $cooldownServiceSource.Contains('local function readChargeField(source, key, warnings, warningCode)') -and
    $cooldownServiceSource.Contains('not Util.canAccessTable(source)') -and
    $cooldownServiceSource.Contains('return Util.readSafeScalar(source[key]') -and
    $cooldownServiceSource.Contains('local active, activeSafe = readChargeField(') -and
    $cooldownServiceSource.Contains('state.chargeActiveSafe = chargeActiveSafe')
) "SpellChargeInfo uses field-level Secret validation and preserves safe isActive/maxCharges"
Assert-Contract (
    $cooldownServiceSource.Contains('cSpell.GetBaseSpell') -and
    $cooldownServiceSource.Contains('cSpell.GetOverrideSpell') -and
    $cooldownServiceSource.Contains('alertMatchesSpellFamily(index, spellID, baseSpellID, overrideSpellID)') -and
    $cooldownServiceSource.Contains('CooldownService.activationSpellIDs[alert.id] = spellID') -and
    $cooldownServiceSource.Contains('getSpellChargesInfo(cSpell, spellID, preferredSpellID)') -and
    $flowRunnerSource.Contains('service.onSpellcastSucceeded(') -and
    $flowRunnerSource.Contains('"charge-cast"') -and
    $flowRunnerSource.Contains('60211')
) "Charge activation remains player-cast gated while matching base and override spell IDs"
Assert-Contract (
    $cooldownServiceSource.Contains('function CooldownService.applyChargeStatusBar(spellID, statusBar, preferredSpellID)') -and
    $cooldownServiceSource.Contains('pcall(setMinMaxValues, statusBar, 0, maximumCharges)') -and
    $cooldownServiceSource.Contains('pcall(setValue, statusBar, currentCharges)') -and
    $iconPoolLua.Contains('function IconPool.applyChargeProgress(icon, alertState)') -and
    $iconPoolLua.Contains('createChargeVisual(overlay, "HORIZONTAL")') -and
    $iconPoolLua.Contains('createChargeVisual(overlay, "VERTICAL")') -and
    $iconPoolLua.Contains('createChargeVisual(overlay, "RING")') -and
    $iconPoolLua.Contains('Enum.StatusBarRenderMode.Radial') -and
    $iconPoolLua.Contains('effectiveMode == renderMode') -and
    $iconPoolLua.Contains('accepted == true') -and
    $iconPoolLua.Contains('Media\\Images\\eam-charge-ring.tga') -and
    -not $iconPoolLua.Contains('Media\\SVG\\eam-charge-ring.svg') -and
    $iconPoolLua.Contains('MAX_CHARGE_DIVIDERS = 19') -and
    $rendererLua.Contains('IconPool.applyChargeProgress(icon, alertState)') -and
    $wow121MockSource.Contains('function frame:SetStatusBarTexture(asset)') -and
    $wow121MockSource.Contains('function frame:SetRenderMode(renderMode)') -and
    $wow121MockSource.Contains('function frame:GetRenderMode()') -and
    $flowRunnerSource.Contains('id = "ui.cooldown_charge_statusbar"') -and
    $flowRunnerSource.Contains('mock.trace.statusBarTimerDurationCalls == timerCallsBefore')
) "Charge count uses segmented linear/vertical/radial StatusBar SetValue sinks, never recharge duration"
$chargeRingAsset = Join-Path $root "Media\Images\eam-charge-ring.tga"
$chargeRingBytes = if (Test-Path -LiteralPath $chargeRingAsset -PathType Leaf) {
    [System.IO.File]::ReadAllBytes($chargeRingAsset)
} else {
    [byte[]]@()
}
Assert-Contract (
    $chargeRingBytes.Length -eq 65554 -and
    $chargeRingBytes[2] -eq 2 -and
    $chargeRingBytes[12] -eq 128 -and
    $chargeRingBytes[13] -eq 0 -and
    $chargeRingBytes[14] -eq 128 -and
    $chargeRingBytes[15] -eq 0 -and
    $chargeRingBytes[16] -eq 32 -and
    (($chargeRingBytes[17] -band 8) -eq 8)
) "Charge ring asset is a packaged 128x128 32-bit TGA with alpha"
Assert-Contract (
    $savedVariablesSource.Contains('chargeBarLayout = "BOTTOM"') -and
    $savedVariablesSource.Contains('chargeBarLengthPercent = 150') -and
    $savedVariablesSource.Contains('chargeBarThickness = 8') -and
    $savedVariablesSource.Contains('function SavedVariables.updateChargeBarLayout(layout)') -and
    $optionsSource.Contains('{ value = "RING", labelKey = "EAM_CHARGE_BAR_RING"') -and
    $optionsSource.Contains('"chargeBarLengthPercent"') -and
    $optionsSource.Contains('"chargeBarThickness"')
) "Charge bar defaults and immediate top/bottom/left/right/ring controls are persisted"
Assert-Contract (
    [regex]::IsMatch(
        $optionsSource,
        '(?s)if isAura then\s*cf\.fromPlayerCb:Show\(\)\s*else\s*cf\.fromPlayerCb:Hide\(\)\s*end\s*\n\s*for index = 1, #COOLDOWN_BEHAVIOR_OPTIONS'
    )
) "Cooldown detail hides aura-only fromPlayer control before behavior buttons"
Assert-Contract (
    $flowRunnerSource.Contains('local secretCurrent = mock.createSecretScalar()') -and
    $flowRunnerSource.Contains('mock.trace.secretScalarOperations == secretOperationsBefore') -and
    $flowRunnerSource.Contains('service.onCooldownEvent("SPELL_UPDATE_CHARGES")')
) "Flow covers mixed Secret SpellChargeInfo without Lua Secret operations"
Assert-Contract (
    $cooldownServiceSource.Contains('local chargeSpentObserved = CooldownService.chargeSpentObserved[alertID] == true') -and
    $cooldownServiceSource.Contains('local chargeSpentNow = chargesSafe and currentCharges < maxCharges') -and
    $cooldownServiceSource.Contains('if chargeSpentObserved and chargeFullSafe then') -and
    $cooldownServiceSource.Contains('chargeCompletionDeferred = chargeFullSafe and chargeFull') -and
    $flowRunnerSource.Contains('id = "cooldown.charge_completion_lifecycle"') -and
    $flowRunnerSource.Contains('phase = "staleFull"') -and
    $flowRunnerSource.Contains('phase = "spent"') -and
    $flowRunnerSource.Contains('phase = "full"')
) "Charge completion requires a spent observation before remove-on-complete"
Assert-Contract (
    $libStubSource.Contains('LIBSTUB_MAJOR') -and
    $libButtonGlowSource.Contains('LibButtonGlow-1.0') -and
    $iconPoolLua.Contains('local function tryLibraryGlow(icon, enabled)') -and
    $iconPoolLua.Contains('return true, "fallbackShown"')
) "Embedded libraries and EAM Glow fallback are present"
Assert-Contract (
    $savedVariablesSource.Contains('local COOLDOWN_BEHAVIOR_FIELDS') -and
    $savedVariablesSource.Contains('function SavedVariables.updateCooldownBehavior') -and
    $savedVariablesSource.Contains('EAM_COOLDOWN_CONFIG_CHANGED') -and
    $savedVariablesSource.Contains('if type(options[field]) == "boolean"') -and
    $savedVariablesSource.Contains('if record[field] ~= nil then')
) "Cooldown behavior mutation and profile records preserve explicit false"
Assert-Contract (
    $profileCodecSource.Contains('allowed[COOLDOWN_BEHAVIOR_FIELDS[index]] = true') -and
    $profileCodecSource.Contains('if type(record[field]) ~= "boolean"') -and
    $profileCodecSource.Contains('if type(alert[field]) == "boolean"')
) "Profile codec uses an explicit cooldown behavior whitelist"
Assert-Contract (
    $optionsSource.Contains('function Options.refreshCooldownBehaviorControls') -and
    $optionsSource.Contains('savedVariables.updateCooldownBehavior') -and
    $optionsSource.Contains('self.eamValue = nil') -and
    $optionsSource.Contains('EAM_OPT_COND_CD_OVERRIDE_OFF')
) "Options exposes tri-state cooldown behavior controls"
Assert-Contract (
    $flowRunnerSource.Contains('id = "cooldown.combat_heal_regen_no_bulk_render"') -and
    $flowRunnerSource.Contains('service.onSpellcastSucceeded("UNIT_SPELLCAST_SUCCEEDED", "player"') -and
    $flowRunnerSource.Contains('service.onCombatEvent("PLAYER_REGEN_ENABLED")')
) "Flow covers exact-cast activation and no bulk render after heal/regen"
Assert-Contract (
    $cooldownServiceSource.Contains('local visibleNow = behaviorOutside or isInCombat()') -and
    $cooldownServiceSource.Contains('state.cooldownPreRender = isPreRender') -and
    $rendererLua.Contains('isCooldownFrame and not inCombat() and alertState.rawAlert and alertState.rawAlert.enabled ~= false') -and
    $rendererLua.Contains('if icon.SetAlpha then pcall(icon.SetAlpha, icon, 0) end') -and
    $flowRunnerSource.Contains('id = "cooldown.prerender_combat_visibility"')
) "Cooldown pre-render visibility respects showSCDOutsideCombat via alpha 0 hidden outside combat"
Assert-Contract (
    $commonLocale.Contains("EAM.L = EAM.L or {}") -and
    $commonLocale.Contains("function Locale.bindText") -and
    $commonLocale.Contains("function Locale.refreshBindings") -and
    $commonLocale.Contains("clearValues(EAM.L)") -and
    $commonLocale.Contains('register("EAM_LANGUAGE_CHANGED"')
) "Locale preserves EAM.L identity and refreshes registered text bindings"
Assert-Contract (
    $savedVariablesSource.Contains('router.fire("EAM_LANGUAGE_CHANGED"') -and
    $mainSource.Contains("EAM.Locale.setSelection, EAM.db.config.language") -and
    $optionsSource.Contains("Locale.registerRefresh(Options.refreshLocalizedText)")
) "SavedVariables event, post-database selection, and Options refresh are wired"

$dynamicLocaleSurfaceFiles = @(
    "UI\Options.lua",
    "UI\AboutPanel.lua",
    "UI\ModulePanel.lua",
    "UI\PlayerResourcePanel.lua",
    "UI\TooltipMonitorMenu.lua",
    "Debug\PromptExport.lua",
    "Debug\FlowTestPanel.lua",
    "Debug\LiveTestPanel.lua",
    "Debug\UnitPowerCapabilityProbe.lua",
    "Debug\SVGCapabilityProbe.lua"
)
$missingDynamicLocaleBindings = @()
foreach ($surfaceFile in $dynamicLocaleSurfaceFiles) {
    $surfaceSource = [System.IO.File]::ReadAllText((Join-Path $root $surfaceFile))
    if (-not ($surfaceSource.Contains("Locale.bindText") -or $surfaceSource.Contains("Locale.registerRefresh"))) {
        $missingDynamicLocaleBindings += $surfaceFile
    }
}
Assert-Contract ($missingDynamicLocaleBindings.Count -eq 0) "EAM UI surfaces register dynamic locale bindings" ($missingDynamicLocaleBindings -join ", ")
Assert-Contract ($flowRunnerSource.Contains('id = "locale.dynamic_switch"')) "Flow covers immediate locale switch and stable EAM.L identity"
Assert-Contract ($flowRunnerSource.Contains('id = "ui.text_layout.font_family"')) "Flow covers font family selection and path mapping"
Assert-Contract (
    $optionsSource.Contains('themeDropdown') -and
    $optionsSource.Contains('saved.updateTheme(option.value)') -and
    $optionsSource.Contains('Theme.setSelection(option.value)') -and
    $optionsSource.Contains('Theme.flushPending()')
) "Options exposes theme selector and combat-deferred apply"

$compilerSource = [System.IO.File]::ReadAllText((Join-Path $root "Managers\AuraRuleCompiler.lua"))
Assert-Contract (
    $compilerSource.Contains('priority = normalizePriority(alert.priority)') -and
    $compilerSource.Contains('return left.priority > right.priority') -and
    $compilerSource.Contains('tostring(rule.priority or 10)')
) "Aura compiler honors saved priority and fingerprints it"

$containerSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\AuraContainerService.lua"))
Assert-Contract ($containerSource.Contains("SetFlowLayoutPadding") -and $containerSource.Contains("slotPadding")) "Aura container separates fixed slots from flow groups"

$auraSoundSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\AuraSoundService.lua"))
Assert-Contract (
    $savedVariablesSource.Contains("function SavedVariables.updateAuraSound") -and
    $savedVariablesSource.Contains("normalizeAuraSoundEntry") -and
    $savedVariablesSource.Contains('EAM.Modules.EventRouter.fire("EAM_AURA_SOUND_CHANGED"')
) "SavedVariables owns AuraSound normalization, no-op mutation, and change event"
Assert-Contract (
    $optionsSource.Contains("function Options.buildAuraSoundConfig") -and
    $optionsSource.Contains("EAM_OPT_AURA_SOUND_APPLICATIONS_INCREASED") -and
    $optionsSource.Contains("detailsChanged and not soundUpdated") -and
    $optionsSource.Contains("isAuraSoundAvailable()")
) "Aura detail UI exposes three triggers with capability gate and single commit"
Assert-Contract (
    $compilerSource.Contains("local function buildContainerFingerprint") -and
    $compilerSource.Contains("local function buildSoundFingerprint") -and
    $compilerSource.Contains("config.showSound ~= true") -and
    $compilerSource.Contains("nativeAuraSoundFilterUnsupported")
) "Aura compiler separates visual and sound fingerprints under master gate"
Assert-Contract (
    $auraSoundSource.Contains("local candidate = {}") -and
    $auraSoundSource.Contains("retainRetiredEntry") -and
    $auraSoundSource.Contains("not capability.hasAuraSoundEnum") -and
    $auraSoundSource.Contains('return true, removed and "auraSoundUnavailable"')
) "AuraSound registry is transactional and optional to Native Aura visuals"
Assert-Contract (
    $flowRunnerSource.Contains('id = "aura121.sound.saved_variables_roundtrip"') -and
    $flowRunnerSource.Contains('id = "aura121.sound.compiler_fingerprints"') -and
    $flowRunnerSource.Contains('id = "aura121.sound.container_unchanged"') -and
    $flowRunnerSource.Contains('id = "aura121.sound.failure_rollback"') -and
    $flowRunnerSource.Contains("mock.trace.addAuraSoundCalls == 0") -and
    $flowRunnerSource.Contains("mock.trace.removeAuraSoundCalls == 0")
) "Flow covers AuraSound lifecycle, rollback, zero rebuild, and 12.0.7 zero calls"

Assert-Contract (
    $optionsSource.Contains('savedVariablesMethodUnavailable') -and
    $optionsSource.Contains('type(saved.addSpellCooldownAlert) ~= "function"')
) "Options fails closed when SavedVariables alert methods are unavailable"
$coreEnvSource = [System.IO.File]::ReadAllText((Join-Path $root "Core\Env.lua"))
$groundEffectServiceSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\GroundEffectService.lua"))
$resourceCatalogSource = [System.IO.File]::ReadAllText((Join-Path $root "Data\PlayerResourceCatalog.lua"))
$playerResourceServiceSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\PlayerResourceService.lua"))
$powerRendererSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\PowerRenderer.lua"))
$playerResourcePanelSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\PlayerResourcePanel.lua"))
$playerResourceProbeSource = [System.IO.File]::ReadAllText((Join-Path $root "Debug\PlayerResourceProbe.lua"))
$tooltipMonitorSource = [System.IO.File]::ReadAllText((Join-Path $root "Services\TooltipMonitorService.lua"))
$slashSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\Slash.lua"))
$tooltipMenuSource = [System.IO.File]::ReadAllText((Join-Path $root "UI\TooltipMonitorMenu.lua"))
$unitPowerProbeSource = [System.IO.File]::ReadAllText((Join-Path $root "Debug\UnitPowerCapabilityProbe.lua"))
$flowHarnessSource = [System.IO.File]::ReadAllText($paths.HarnessLua)
$playerResourceTocSource = [System.IO.File]::ReadAllText($paths.Toc)
$foregroundRefreshBody = ([regex]::Match($playerResourceServiceSource, '(?s)local function refreshForegroundState.*?-- 設定面板開關只觸發視覺復原')).Value
Assert-Contract (
    $tooltipMonitorSource.Contains("auraCallbackCount") -and
    $tooltipMonitorSource.Contains("lastAuraCandidateAt") -and
    $tooltipMonitorSource.Contains("lastTryOpenReason") -and
    $tooltipMonitorSource.Contains("lastModifierKey") -and
    $tooltipMonitorSource.Contains("auraCVarReadResult") -and
    $tooltipMonitorSource.Contains("auraCVarSetResult") -and
    $tooltipMonitorSource.Contains("openManualTargetAuraMenu") -and
    -not $tooltipMonitorSource.Contains("GetMouseFocus") -and
    -not $tooltipMonitorSource.Contains("GetChildren")
) "Target Aura diagnostics are anonymous and avoid frame traversal"

Assert-Contract (
    $slashSource.Contains('string.match(input, "^%s*add%s+target%s*$")') -and
    $slashSource.Contains("openManualTargetAuraMenu") -and
    $tooltipMenuSource.Contains('source.kind == "aura"') -and
    $tooltipMenuSource.Contains("ACTION_AURA_TARGET")
) "Explicit manual target aura popup route is reachable"

Assert-Contract (
    $flowRunnerSource.Contains("auraDiagnosticsValid") -and
    $flowRunnerSource.Contains("manualTargetRouteValid") -and
    $flowRunnerSource.Contains("slashTargetRouteValid") -and
    $flowRunnerSource.Contains("expiredHeartbeatStatus.lastTryOpenReason")
) "Flow covers Target Aura diagnostics, manual route, slash route, and expiry metadata"
Assert-Contract (
    $groundEffectServiceSource.Contains("configuredSpellIDByEventID = {}") -and
    $groundEffectServiceSource.Contains("ambiguousEventSpellIDs = {}") -and
    $groundEffectServiceSource.Contains("local function resolveSpellIdentifier") -and
    $groundEffectServiceSource.Contains("cSpell.GetBaseSpell") -and
    $groundEffectServiceSource.Contains("cSpell.GetOverrideSpell") -and
    $groundEffectServiceSource.Contains("if GroundEffectService.alertsBySpellID[spellID] then") -and
    $groundEffectServiceSource.Contains('return false, "activationSpellRestricted"') -and
    $groundEffectServiceSource.Contains('router.register("SPELLS_CHANGED"') -and
    $groundEffectServiceSource.Contains('router.register("PLAYER_TALENT_UPDATE"') -and
    $groundEffectServiceSource.Contains("pendingCompile = true") -and
    $flowRunnerSource.Contains('id = "ground.spell_family_activation"') -and
    $flowRunnerSource.Contains("canonicalStateAfterExact == nil") -and
    $flowRunnerSource.Contains("mock.trace.secretKeyTableOperations == 0")
) "Ground effects compile safe Base/Override families with exact-ID precedence and Secret fail-closed activation"
$resourceDefinitionCount = [regex]::Matches($resourceCatalogSource, '(?m)^local [A-Z_]+ = define\("').Count
$resourceSpecScenarioCount = [regex]::Matches($resourceCatalogSource, '\[\d+\]\s*=\s*keys\(').Count
Assert-Contract (
    $resourceCatalogSource.Contains('legacyKey = legacyConfigKey') -and
    $resourceCatalogSource.Contains('defaultOrder = #definitions + 1') -and
    $resourceCatalogSource.Contains('local PAIN = define("PAIN", 18, "PAIN", "powerPain"') -and
    $savedVariablesSource.Contains('local PLAYER_RESOURCE_DEFINITIONS = Catalog and Catalog.Definitions or {}') -and
    $savedVariablesSource.Contains('local PLAYER_RESOURCE_BY_KEY = Catalog and Catalog.ByKey or {}') -and
    $savedVariablesSource.Contains('local PLAYER_RESOURCE_BY_POWER_TYPE = Catalog and Catalog.ByPowerType or {}') -and
    -not $savedVariablesSource.Contains('PLAYER_RESOURCE_BY_KEY[definition.key] = definition') -and
    -not $savedVariablesSource.Contains('local PLAYER_RESOURCE_DEFINITIONS = {') -and
    $savedVariablesSource.Contains('"powerPain"')
) "Player resource catalog and SavedVariables use unique resource keys without duplicate definitions"

Assert-Contract (
    $resourceDefinitionCount -eq 17 -and
    $resourceCatalogSource.Contains('Catalog.ResourceCount = #definitions') -and
    $resourceCatalogSource.Contains('DRUID = keys(MANA, RAGE, ENERGY, COMBO, LUNAR)') -and
    $resourceCatalogSource.Contains('[102] = keys(MANA, RAGE, ENERGY, COMBO, LUNAR)') -and
    $resourceCatalogSource.Contains('[103] = keys(MANA, RAGE, ENERGY, COMBO, LUNAR)') -and
    $resourceCatalogSource.Contains('[104] = keys(MANA, RAGE, ENERGY, COMBO, LUNAR)') -and
    $resourceCatalogSource.Contains('[105] = keys(MANA, RAGE, ENERGY, COMBO, LUNAR)') -and
    $resourceSpecScenarioCount -eq 40
) "Player resource catalog covers 17 resources, 40 class/spec scenarios, and all five Druid resources"

Assert-Contract (
    $playerResourceServiceSource.Contains('local function applyResourceConfigChange') -and
    $playerResourceServiceSource.Contains('local percent = node.secretSource') -and
    $playerResourceServiceSource.Contains('local currentValue, maximumValue = node.numericSource') -and
    $playerResourceServiceSource.Contains('local applied, result = applyResourceConfigChange') -and
    $playerResourceServiceSource.Contains('local function refreshForegroundState') -and
    $playerResourceServiceSource.Contains('return refreshForegroundState("foregroundUpdated")') -and
    $foregroundRefreshBody.Contains('applyNodeVisualState(node)') -and
    -not $foregroundRefreshBody.Contains('updateNode(node)') -and
    -not $playerResourceServiceSource.Contains('local rendered = refreshNodeCapability(node, true)')
) "Player resource service preserves Secret fail-closed reads and single-resource immediate config updates"
Assert-Contract (
    $playerResourceServiceSource.Contains('function PlayerResourceService.refreshVisualState') -and
    $playerResourcePanelSource.Contains('service.refreshVisualState("resourcePanelOpened")') -and
    $playerResourcePanelSource.Contains('service.refreshVisualState("resourcePanelClosed")') -and
    $flowRunnerSource.Contains('local nonCombatRestored = restoredUpdated == true')
) "Player resource panel lifecycle restores visual state without topology reset"
Assert-Contract (
    $playerResourceServiceSource.Contains('registryByToken[powerToken]') -and
    $playerResourceServiceSource.Contains('eventName == "UNIT_POWER_FREQUENT"') -and
    $playerResourceServiceSource.Contains('eventName == "RUNE_POWER_UPDATE"') -and
    $playerResourceServiceSource.Contains('eventName == "UPDATE_SHAPESHIFT_FORM"') -and
    $playerResourceServiceSource.Contains('return refreshForegroundState("formForegroundUpdated")') -and
    $playerResourceServiceSource.Contains('return refreshForegroundState("combatEndedForegroundRefreshed")') -and
    -not $playerResourceServiceSource.Contains('SetScript("OnUpdate"')
) "Player resource dispatch is O(1), event-driven, rune-aware, and form-refreshable"
Assert-Contract (
    $coreEnvSource.Contains("GetRuneCount = GetRuneCount") -and
    $coreEnvSource.Contains("GetRuneCooldown = GetRuneCooldown") -and
    $playerResourceServiceSource.Contains("local function readRuneSlot") -and
    $playerResourceServiceSource.Contains("local function syncRuneState") -and
    $playerResourceServiceSource.Contains("local function applyRuneEvent") -and
    $playerResourceServiceSource.Contains('node.capabilityReason = "runeSlotAPI"') -and
    $playerResourceServiceSource.Contains("if Util.isSafeBoolean(added) then") -and
    -not $playerResourceServiceSource.Contains("local ready = Util.isSafeBoolean(added) and added or nil") -and
    $playerResourceServiceSource.Contains("runeReadyCount = PlayerResourceService.runeReadyCount") -and
    $wow121MockSource.Contains("GetRuneCount = function(runeIndex)") -and
    $wow121MockSource.Contains("GetRuneCooldown = function(runeIndex)") -and
    $flowRunnerSource.Contains('id = "unitpower.runes_event_driven_segments"') -and
    $flowRunnerSource.Contains("mock.trace.unitPowerReads == 0") -and
    $flowRunnerSource.Contains("mock.trace.runeCountReads == 0")
) "DK Runes use six safe slot APIs and false-preserving RUNE_POWER_UPDATE payloads without generic UnitPower reads"

Assert-Contract (
    $playerResourceServiceSource.Contains("api.UnitPowerPercent") -and
    $playerResourceServiceSource.Contains("draw.applySecretPercent") -and
    $playerResourceServiceSource.Contains("percent = nil") -and
    $powerRendererSource.Contains("pcall(frame.statusBar.SetValue, frame.statusBar, percent)") -and
    $powerRendererSource.Contains("pcall(frame.statusBar.SetValue, frame.statusBar, 0)") -and
    -not $powerRendererSource.Contains("GetValue(") -and
    -not $powerRendererSource.Contains("GetMinMaxValues(") -and
    -not $powerRendererSource.Contains('SetScript("OnUpdate"')
) "Secret player resources use dedicated write-only native sinks without readback or polling"
Assert-Contract (
    $promptExportLua.Contains('EAM.Services.PlayerResourceService') -and
    $promptExportLua.Contains('powerStatus.resources') -and
    $promptExportLua.Contains('"trackedResourceCount"') -and
    $promptExportLua.Contains('"resources"') -and
    $promptExportLua.Contains('"rawValuesExposed": false') -and
    -not $promptExportLua.Contains('powerStatus.selectedFrom') -and
    -not $promptExportLua.Contains('powerStatus.predicateAvailable') -and
    -not $promptExportLua.Contains('powerStatus.safeUpdateCount') -and
    -not $promptExportLua.Contains('powerStatus.secretUpdateCount')
) "Prompt export reports multi-resource safe metadata without raw power values"

Assert-Contract (
    $playerResourceProbeSource.Contains('type = "EAM_PLAYER_RESOURCE_PROBE_REPORT"') -and
    $playerResourceProbeSource.Contains('rawValuesCollected = false') -and
    $playerResourceProbeSource.Contains('key = source.key') -and
    $playerResourceProbeSource.Contains('powerType = source.powerType') -and
    $playerResourceProbeSource.Contains('tracked = source.tracked == true') -and
    $playerResourceProbeSource.Contains('available = source.available == true') -and
    $playerResourceProbeSource.Contains('foreground = source.foreground == true') -and
    $playerResourceProbeSource.Contains('background = source.background == true') -and
    $playerResourceProbeSource.Contains('capability = source.capability') -and
    $playerResourceProbeSource.Contains('sinkAvailable = sinkAvailable(source.capability)') -and
    $playerResourceProbeSource.Contains('eventObserved = eventObservationCount > 0') -and
    $playerResourceProbeSource.Contains('eventObservationCount = eventObservationCount') -and
    $playerResourceProbeSource.Contains('observedEvents = buildCountEntries') -and
    $playerResourceProbeSource.Contains('observedPowerTokens = buildCountEntries') -and
    $playerResourceProbeSource.Contains('observedEventNames = buildCountEntries(PlayerResourceProbe.observedByEvent') -and
    $playerResourceProbeSource.Contains('missingCheckDelay = 0.75') -and
    $playerResourceProbeSource.Contains('scheduleMissingEventCheck()') -and
    $playerResourceProbeSource.Contains('markForegroundTracked(status,eventName)') -and
    -not $playerResourceProbeSource.Contains('api.UnitPower(') -and
    -not $playerResourceProbeSource.Contains('api.UnitPowerMax(') -and
    -not $playerResourceProbeSource.Contains('api.UnitPowerPercent(') -and
    -not $playerResourceProbeSource.Contains('SetScript("OnUpdate"')
) "Player resource probe exports safe per-resource metadata without raw Secret values or polling"
Assert-Contract (
    $playerResourceProbeSource.Contains('router.register("UNIT_POWER_UPDATE"') -and
    $playerResourceProbeSource.Contains('router.unregister("UNIT_POWER_UPDATE"') -and
    $playerResourceProbeSource.Contains('router.register("UPDATE_SHAPESHIFT_FORM"') -and
    $playerResourceProbeSource.Contains('router.unregister("UPDATE_SHAPESHIFT_FORM"') -and
    $unitPowerProbeSource.Contains('resourceProbe.start()') -and
    $unitPowerProbeSource.Contains('resourceProbe.stop()') -and
    $playerResourceTocSource.Contains('Debug\PlayerResourceProbe.lua') -and
    $flowHarnessSource.Contains('loadModule("EventAlertMod/Debug/PlayerResourceProbe.lua")')
) "Player resource probe follows player-operated start-stop event lifecycle and load order"
Assert-Contract (
    $flowRunnerSource.Contains('id = "unitpower.resource_probe_safe_metadata"') -and
    $flowRunnerSource.Contains('report.schema == 2') -and
    $flowRunnerSource.Contains('report.rawValuesCollected == false') -and
    $flowRunnerSource.Contains('rage.eventObservationCount == 1') -and
    $flowRunnerSource.Contains('observedPowerTokens[1].token == "RAGE"') -and
    $flowRunnerSource.Contains('rage.eventObserved == true') -and
    $flowRunnerSource.Contains('mock.trace.unitPowerReads == 0')
) "Flow covers resource probe metadata, observed event, lifecycle, and zero raw reads"
Assert-Contract (
    $playerResourceProbeSource.Contains('function PlayerResourceProbe.markBackgroundEventMissing(resourceKey)') -and
    $playerResourceProbeSource.Contains('function runMissingEventCheck(owner)') -and
    $playerResourceProbeSource.Contains('missingCheckExecutedCount = 0') -and
    $playerResourceProbeSource.Contains('scheduler.after(') -and
    $playerResourceProbeSource.Contains('service.setBackgroundSamplingRequired(resourceKey, true)') -and
    $playerResourceProbeSource.Contains('backgroundSamplingRequired = source.backgroundSamplingRequired == true') -and
    $playerResourceServiceSource.Contains('return true, "unchanged"') -and
    [regex]::Matches($playerResourceServiceSource, 'Scheduler\.after\(').Count -eq 1 -and
    -not $playerResourceServiceSource.Contains('SetScript("OnUpdate"') -and
    -not $playerResourceServiceSource.Contains('pcall(api.UnitPower,') -and
    -not $playerResourceServiceSource.Contains('pcall(api.UnitPowerMax,') -and
    $powerRendererSource.Contains('numericTextSink = setNumericTextFormatted') -and
    $powerRendererSource.Contains('frame.valueText:SetFormattedText') -and
    -not $powerRendererSource.Contains('string.format') -and
    $flowRunnerSource.Contains('id = "unitpower.background_sampler_gate"') -and
    $flowRunnerSource.Contains('generationTaskCount') -and
    $flowRunnerSource.Contains('local autoCheckValid = autoCheckReport.events.missingEventCheckExecutedCount == 1') -and
    $flowRunnerSource.Contains('local restarted = probe.start()') -and
    $flowRunnerSource.Contains('and autoCheckValid == true') -and
    $flowRunnerSource.Contains('deferredReason == "combatSamplerDeferred"') -and
    $flowRunnerSource.Contains('mock.trace.unitPowerReads == 0') -and
    $flowRunnerSource.Contains('mock.trace.secretScalarOperations == 0')
) "Probe-gated background sampler has one shared Scheduler path, combat and stale-generation Flow, and zero raw Secret reads"
Assert-Contract (
    $constantsLua.Contains("PLAYER_RESOURCE_SCHEMA_VERSION = 4") -and
    $savedVariablesSource.Contains("normalizePlayerResourceSetting") -and
    $savedVariablesSource.Contains("showPercent = true") -and
    $savedVariablesSource.Contains("fullGlow = true") -and
    $savedVariablesSource.Contains("function SavedVariables.updatePlayerResourceConfig") -and
    $savedVariablesSource.Contains("valueFontSize = 14") -and
    $savedVariablesSource.Contains("valueOffsetX = 0") -and
    $savedVariablesSource.Contains("valueOffsetY = 0") -and
    $savedVariablesSource.Contains('field == "resetToClass"') -and
    $savedVariablesSource.Contains('"EAM_PLAYER_RESOURCE_CONFIG_CHANGED"') -and
    $playerResourceServiceSource.Contains('eventName == "EAM_PLAYER_RESOURCE_CONFIG_CHANGED"') -and
    $playerResourceServiceSource.Contains('"configChanged"') -and
    $playerResourceServiceSource.Contains('"combatRebuildDeferred"') -and
    $playerResourceServiceSource.Contains('規格例外') -and
    $playerResourceServiceSource.Contains('fail-closed')
) "SavedVariables owns schema 4 per-resource settings and the immediate/deferred change lifecycle"

Assert-Contract (
    $playerResourcePanelSource.Contains('field = "fontSize"') -and
    $playerResourcePanelSource.Contains('cycleOrientation') -and
    $playerResourcePanelSource.Contains('cycleFontFamily') -and
    $playerResourcePanelSource.Contains('Panel.orientationButton') -and
    $playerResourcePanelSource.Contains('Panel.fontFamilyButton')
) "Player resource panel exposes font size, font family, and orientation controls"
Assert-Contract (
    $playerResourcePanelSource.Contains('SETTING_FIELDS = freeze({') -and
    $playerResourcePanelSource.Contains('"showForeground"') -and
    $playerResourcePanelSource.Contains('"showBackground"') -and
    $playerResourcePanelSource.Contains('"showValue"') -and
    $playerResourcePanelSource.Contains('"showPercent"') -and
    $playerResourcePanelSource.Contains('"fullGlow"') -and
    $playerResourcePanelSource.Contains('"valueFontSize"') -and
    $playerResourcePanelSource.Contains('"valueOffsetX"') -and
    $playerResourcePanelSource.Contains('"valueOffsetY"') -and
    $playerResourcePanelSource.Contains('EAM_RESOURCE_VALUE_FONT_SIZE') -and
    $playerResourcePanelSource.Contains("Capability.classify(definition)") -and
    $optionsSource.Contains('localized("EAM_RESOURCE_OPEN"') -and
    $playerResourceTocSource.Contains("UI\PlayerResourcePanel.lua")
) "Options exposes capability-aware independent player resource settings"
Assert-Contract (
    $playerResourceServiceSource.Contains('showPercent = saved and saved.showPercent == true or false') -and
    $playerResourceServiceSource.Contains('valueFontSize = boundedNumber') -and
    $playerResourceServiceSource.Contains('valueOffsetX = boundedNumber') -and
    $playerResourceServiceSource.Contains('valueOffsetY = boundedNumber') -and
    $playerResourceServiceSource.Contains('node.config.fullGlow') -and
    $powerRendererSource.Contains('local TextPlacement = EAM.UI.TextPlacement') -and
    $powerRendererSource.Contains('function PowerRenderer.applyNumeric(resourceKey, powerType, currentValue, maximumValue, percent, showValue, showPercent, fullGlow, threshold)') -and
    $powerRendererSource.Contains('frame.glow:Hide()') -and
    $powerRendererSource.Contains('valueFontSize') -and
    $powerRendererSource.Contains('valueOffsetX') -and
    $powerRendererSource.Contains('valueOffsetY') -and
    $powerRendererSource.Contains('frame.valueText:SetPoint("CENTER", frame.icon')
) "Player resource config fields reach the renderer without reload"

Assert-Contract (
    $savedVariablesSource.Contains('local PLAYER_RESOURCE_ANCHOR_POINTS = freeze({') -and
    $savedVariablesSource.Contains('"anchor",') -and
    $savedVariablesSource.Contains('"position",') -and
    $savedVariablesSource.Contains('anchor = "TOPLEFT"') -and
    $savedVariablesSource.Contains('position = "TOPLEFT"') -and
    $savedVariablesSource.Contains('field == "anchor" or field == "position"') -and
    $playerResourcePanelSource.Contains('local POINT_OPTIONS = freeze({') -and
    $playerResourcePanelSource.Contains('cyclePoint("anchor")') -and
    $playerResourcePanelSource.Contains('cyclePoint("position")') -and
    $playerResourceServiceSource.Contains('anchor = saved and saved.anchor or "TOPLEFT"') -and
    $playerResourceServiceSource.Contains('position = saved and saved.position or "TOPLEFT"') -and
    $powerRendererSource.Contains('local position = config and VALID_ANCHOR_POINTS[config.position]') -and
    $powerRendererSource.Contains('local anchorPoint = config and VALID_ANCHOR_POINTS[config.anchor]') -and
    $flowRunnerSource.Contains('energyClass.anchor == "TOPRIGHT"') -and
    $flowRunnerSource.Contains('energySpec.anchor == "CENTER"') -and
    $flowRunnerSource.Contains('comboAfterClass.anchor == comboBefore.anchor')
) "Per-resource anchor and position use schema inheritance, independent UI controls, renderer application, and isolation Flow"
Assert-Contract (
    $flowRunnerSource.Contains('id = "unitpower.renderer_ownership_energy_combo"') -and
    $flowRunnerSource.Contains('moonkinRefreshed') -and
    $flowRunnerSource.Contains('probeStoppedByService') -and
    $slashSource.Contains('handleUnitPower(input)') -and
    $slashSource.Contains('markBackgroundEventMissing(resourceKey)')
) "Flow and slash command cover resource ownership, Druid form matrix, probe stop, and background sampler entry"
Assert-Contract (
    $flowRunnerSource.Contains('id = "unitpower.combat_native_sink_no_raw_reads"') -and
    $flowRunnerSource.Contains('id = "unitpower.secondary_and_secret_sink"') -and
    $flowRunnerSource.Contains('id = "unitpower.catalog_and_class_matrix"') -and
    $flowRunnerSource.Contains('id = "unitpower.saved_variables_scope_roundtrip"')
) "Flow covers combat native sinks, independent resources, and the class/spec catalog"

Assert-Contract (
    $playerResourcePanelSource.Contains('"threshold"') -and
    $playerResourcePanelSource.Contains('EAM_RESOURCE_THRESHOLD') -and
    $playerResourcePanelSource.Contains('Panel.controls.threshold:SetEnabled(numericCapability)')
) "Player resource panel exposes a numeric-only threshold control"

Assert-Contract (
    $playerResourceServiceSource.Contains('function PlayerResourceService.getForegroundPowerType()') -and
    $playerResourceServiceSource.Contains('function PlayerResourceService.getForegroundToken()') -and
    $playerResourceServiceSource.Contains('foregroundPowerType = PlayerResourceService.foregroundPowerType') -and
    $playerResourceServiceSource.Contains('tracked = true') -and
    $resourceCatalogSource.Contains('Catalog.ClassResourceKeys')
) "Player resource topology keeps tracked candidates independent from foreground metadata"

Assert-Contract (
    $promptExportLua.Contains('"foregroundPowerType"') -and
    $promptExportLua.Contains('"foregroundToken"')
) "Player resource reports expose foreground metadata without changing raw-value boundary"

Assert-Contract (
    $flowRunnerSource.Contains('id = "unitpower.config_immediate_lifecycle"') -and
    $flowRunnerSource.Contains('disabledFrame.config.valueFontSize == 20') -and
    $flowRunnerSource.Contains('disabledFrame.config.valueOffsetX == 11') -and
    $flowRunnerSource.Contains('disabledFrame.config.valueOffsetY == -7')
) "Flow covers immediate noncombat resource config and one combat-deferred rebuild"
$buttonThemeFiles = @(
    "UI\Options.lua",
    "UI\AboutPanel.lua",
    "UI\TooltipMonitorMenu.lua",
    "Debug\FlowTestPanel.lua",
    "Debug\LiveTestPanel.lua",
    "Debug\SVGCapabilityProbe.lua",
    "Debug\UnitPowerCapabilityProbe.lua",
    "Debug\PromptExport.lua"
)
$buttonThemeViolations = @()
foreach ($buttonThemeFile in $buttonThemeFiles) {
    $buttonThemeSource = [System.IO.File]::ReadAllText((Join-Path $root $buttonThemeFile))
    if (-not $buttonThemeSource.Contains("Theme.registerButton")) {
        $buttonThemeViolations += $buttonThemeFile
    }
}
$legacyButtonColorViolations = @()
foreach ($buttonThemeFile in @("UI\Options.lua", "Debug\PromptExport.lua")) {
    $buttonThemeSource = [System.IO.File]::ReadAllText((Join-Path $root $buttonThemeFile))
    if ($buttonThemeSource -match 'SetVertexColor\(0\.8,\s*0\.2,\s*0\.2,\s*1\)' -or
        $buttonThemeSource -match 'SetVertexColor\(0\.6,\s*0\.1,\s*0\.1,\s*1\)') {
        $legacyButtonColorViolations += $buttonThemeFile
    }
}
Assert-Contract (
    $themeLua.Contains("function Theme.applyButton") -and
    $themeLua.Contains('local BUTTON_TEXTURE = "Interface\\Buttons\\WHITE8X8"') -and
    $themeLua.Contains("local function ensureButtonChrome(button)") -and
    $themeLua.Contains("local function createButtonBorder") -and
    $themeLua.Contains("local borderColor = palette.buttonBorder or palette.border") -and
    $themeLua.Contains("buttonHighlightBlend") -and
    $optionsSource.Contains("local function createThemedButton") -and
    -not $optionsSource.Contains("createRedButton") -and
    $legacyButtonColorViolations.Count -eq 0 -and
    $buttonThemeViolations.Count -eq 0 -and
    $flowRunnerSource.Contains('id = "theme.button.chrome"')
) "EAM button backgrounds, states, and four-side borders use the active theme palette" (
    "legacyColor=" + ($legacyButtonColorViolations -join ",") + "; missingRegistration=" + ($buttonThemeViolations -join ",")
)
$dropdownMenuRegistrationCount = [regex]::Matches(
    $optionsSource,
    '(?m)^\s*registerDropdownMenu\('
).Count
$dropdownRowFinalizationCount = [regex]::Matches(
    $optionsSource,
    '(?m)^\s*finalizeDropdownMenuButton\('
).Count
Assert-Contract (
    $optionsSource.Contains('local function registerDropdownMenu(menu, anchor)') -and
    $optionsSource.Contains('menu:SetFrameLevel(math.max(getFrameLevel(parent), getFrameLevel(anchor)) + 10)') -and
    $optionsSource.Contains('Theme.registerFrame(menu, "menu")') -and
    $dropdownMenuRegistrationCount -ge 8
) "Custom dropdown menus use themed elevated containers"
Assert-Contract (
    $optionsSource.Contains('local function finalizeDropdownMenuButton(button, label, menu)') -and
    $optionsSource.Contains('button:SetNormalTexture(DROPDOWN_TEXTURE)') -and
    $optionsSource.Contains('button:SetPushedTexture(DROPDOWN_TEXTURE)') -and
    $optionsSource.Contains('button:SetHighlightTexture(DROPDOWN_TEXTURE)') -and
    $optionsSource.Contains('button:SetFrameLevel(getFrameLevel(menu) + 1)') -and
    $optionsSource.Contains('Theme.registerButton(button)') -and
    $optionsSource.Contains('Theme.registerText(label, "button")') -and
    $dropdownRowFinalizationCount -ge 8
) "Custom dropdown rows provide normal, pushed, highlight, level, and Theme contracts"
$toc = [System.IO.File]::ReadAllText($paths.Toc)
$libStubIndex = $toc.IndexOf("Lib\LibStub.lua")
$libButtonGlowIndex = $toc.IndexOf("Lib\LibButtonGlow-1.0.lua")
$coreEnvIndex = $toc.IndexOf("Core\Env.lua")
$themeIndex = $toc.IndexOf("UI\Theme.lua")
$textPlacementIndex = $toc.IndexOf("UI\TextPlacement.lua")
$borderStylesIndex = $toc.IndexOf("UI\AlertBorderStyles.lua")
$iconPoolIndex = $toc.IndexOf("UI\IconPool.lua")
$aboutPanelIndex = $toc.IndexOf("UI\AboutPanel.lua")
$optionsIndex = $toc.IndexOf("UI\Options.lua")
$nativeRendererIndex = $toc.IndexOf("UI\NativeAuraRenderer.lua")
$rendererIndex = $toc.IndexOf("UI\Renderer.lua")
$validationEnvironmentIndex = $toc.IndexOf("Debug\ValidationEnvironment.lua")
$svgProbeIndex = $toc.IndexOf("Debug\SVGCapabilityProbe.lua")
$liveSessionIndex = $toc.IndexOf("Debug\LiveTestSession.lua")
$livePanelIndex = $toc.IndexOf("Debug\LiveTestPanel.lua")
Assert-Contract ($toc.Contains("Lib\LibStub.lua") -and $toc.Contains("Lib\LibButtonGlow-1.0.lua") -and $libStubIndex -ge 0 -and $libButtonGlowIndex -gt $libStubIndex -and $coreEnvIndex -gt $libButtonGlowIndex) "TOC library load order"
Assert-Contract ($themeIndex -ge 0 -and $themeIndex -lt $textPlacementIndex) "TOC theme load order"
Assert-Contract ($textPlacementIndex -ge 0 -and $textPlacementIndex -lt $nativeRendererIndex -and $textPlacementIndex -lt $rendererIndex) "TOC text placement load order"
Assert-Contract ($validationEnvironmentIndex -ge 0 -and $validationEnvironmentIndex -lt $liveSessionIndex -and $liveSessionIndex -lt $livePanelIndex) "TOC live validation load order"
Assert-Contract ($borderStylesIndex -gt $textPlacementIndex -and $borderStylesIndex -lt $iconPoolIndex -and $borderStylesIndex -lt $nativeRendererIndex) "TOC border style load order"
Assert-Contract ($aboutPanelIndex -ge 0 -and $aboutPanelIndex -lt $optionsIndex) "TOC About panel load order"
Assert-Contract (
    $harnessLua.IndexOf('loadModule("EventAlertMod/UI/AlertBorderStyles.lua")') -lt $harnessLua.IndexOf('loadModule("EventAlertMod/UI/IconPool.lua")') -and
    $harnessLua.IndexOf('loadModule("EventAlertMod/UI/AboutPanel.lua")') -lt $harnessLua.IndexOf('loadModule("EventAlertMod/UI/Options.lua")')
) "Flow harness UI module load order"
Assert-Contract (
    $harnessLua.IndexOf('loadModule("EventAlertMod/UI/Theme.lua")') -lt $harnessLua.IndexOf('loadModule("EventAlertMod/UI/TooltipMonitorMenu.lua")') -and
    $harnessLua.IndexOf('loadModule("EventAlertMod/UI/Theme.lua")') -lt $harnessLua.IndexOf('loadModule("EventAlertMod/UI/Options.lua")')
) "Flow harness theme module load order"
Assert-Contract (
    $svgProbeIndex -ge 0 -and
    $toc.Contains("EAM_SVG_CAPABILITY_REPORT_JSON") -and
    $harnessLua.Contains('loadModule("EventAlertMod/Debug/SVGCapabilityProbe.lua")')
) "TOC and Flow harness load SVG capability probe"

$packageScriptPath = Join-Path $projectRoot "Deploy\Build-Package.ps1"
$packageScriptText = [System.IO.File]::ReadAllText($packageScriptPath)
$packageUsesExactAddonRoot = $packageScriptText.Contains('$addonRoot = Join-Path $projectRoot "EventAlertMod"') -and
    $packageScriptText.Contains('Get-ChildItem -LiteralPath $addonRoot -Recurse -Force -File') -and
    -not $packageScriptText.Contains('$sourceDirs')
Assert-Contract $packageUsesExactAddonRoot "Package uses complete EventAlertMod source tree"
Assert-Contract (
$packageScriptText.Contains('Managers\AlertManager.lua') -and
$packageScriptText.Contains('Managers\AuraRuleCompiler.lua')
) "Package requires Managers modules"
Assert-Contract (
$packageScriptText.Contains('README.md') -and
$packageScriptText.Contains('changelog.txt')
) "Package requires synchronized README and changelog"
Assert-Contract (
$packageScriptText.Contains('EventAlertMod/Media/SVG') -or
$packageScriptText.Contains('Media\SVG\eam-svg-probe.svg') -or
(Test-Path -LiteralPath $paths.SVGAsset)
) "Package source includes SVG probe asset"
Assert-Contract (
    $packageScriptText.Contains('"EventAlertMod_MN_Forever_"') -and
    $packageScriptText.Contains('$PackageLabel -match ''^(?i)PTR''')
) "Package archive filename includes MN_Forever dual-flavor marker while keeping PTR packages isolated"
$publishGhScriptPath = Join-Path $projectRoot "Deploy\Publish-GitHubRelease.ps1"
$publishGhScriptText = [System.IO.File]::ReadAllText($publishGhScriptPath)
Assert-Contract (
    $publishGhScriptText.Contains('EventAlertMod_MN_Forever_${releaseTimestamp}')
) "GitHub Release archive filename includes MN_Forever dual-flavor marker"

$sourcePackageScriptPath = Join-Path $projectRoot "Deploy\Build-SourcePackage.ps1"
$sourcePackageScriptText = [System.IO.File]::ReadAllText($sourcePackageScriptPath)
Assert-Contract (
    $sourcePackageScriptText.Contains('$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot ".."))') -and
    $sourcePackageScriptText.Contains('"Dist"') -and
    $sourcePackageScriptText.Contains('"patch-temp"') -and
    $sourcePackageScriptText.Contains('$leaf -in @(".git", "backup", "TestResults", "cache"') -and
    $sourcePackageScriptText.Contains('$leaf -like ".trash_*"') -and
    $sourcePackageScriptText.Contains('".git"') -and
    $sourcePackageScriptText.Contains('".codex-remote-attachments"') -and
    -not $sourcePackageScriptText.Contains('".vscode"') -and
    -not $sourcePackageScriptText.Contains('".codex"') -and
    $sourcePackageScriptText.Contains('EAMSourcePackage_') -and
    $sourcePackageScriptText.Contains('拒絕清理非預期暫存路徑')
) "Source package keeps project settings and excludes only local derivatives"

$deployScriptPath = Join-Path $projectRoot "Deploy\Deploy-EventAlertMod.ps1"
$deployScriptText = [System.IO.File]::ReadAllText($deployScriptPath)
Assert-Contract (
    $deployScriptText.Contains('function Get-RegistryWowCandidates') -and
    $deployScriptText.Contains('[Microsoft.Win32.RegistryView]::Registry64') -and
    $deployScriptText.Contains('[Microsoft.Win32.RegistryView]::Registry32') -and
    $deployScriptText.Contains('DeploymentTargets.json 後備') -and
    $deployScriptText.Contains('Enter 接受；輸入 C 自訂其他主目錄')
) "Deployment discovers Registry root with explicit user override"
Assert-Contract (
    $deployScriptText.Contains('是否同時包含 Retail') -and
    $deployScriptText.Contains('if ($Action -ne "Menu")') -and
    $deployScriptText.Contains('本次候選通道（全部先執行前檢）') -and
    $deployScriptText.Contains('ProductVersion={2}')
) "Deployment confirms PTR or XPTR Retail inclusion and all selected versions"
Assert-Contract (
    $deployScriptText.Contains('Assert-ExactChildPath -Parent $State.addonsRoot -Child $normalizedStage') -and
    $deployScriptText.Contains('拒絕清理非預期部署暫存路徑')
) "Deployment revalidates staging path before recursive cleanup"
Assert-Contract (
    $deployScriptText.Contains('function Get-WtfRelatedFiles') -and
    $deployScriptText.Contains('function Invoke-WtfBackup') -and
    $deployScriptText.Contains('function Read-WtfBackupManifest') -and
    $deployScriptText.Contains('function Invoke-WtfRestore') -and
    $deployScriptText.Contains('relativePath = $relative.Replace') -and
    $deployScriptText.Contains('manifest.json') -and
    $deployScriptText.Contains('Assert-ExactChildPath -Parent $packagePath')
) "Deployment WTF backup preserves relative paths with manifest"
Assert-Contract (
    -not $deployScriptText.Contains('Test-WowIsRunning') -and
    -not $deployScriptText.Contains('Get-Process -Name "Wow"') -and
    $deployScriptText.Contains('"Backup", "Restore"') -and
    $deployScriptText.Contains('[string]$WtfBackupPath') -and
    $deployScriptText.Contains('還原前會先建立 rollback 備份')
) "Deployment removes WoW process gate and exposes backup/restore actions"

$addonLuaFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter "*.lua")
$deprecatedSpellInfoCalls = @()
$deprecatedItemInfoCalls = @()
$deprecatedSpellCooldownCalls = @()

foreach ($luaFile in $addonLuaFiles) {
    $relativePath = $luaFile.FullName.Substring($root.Length + 1)
    if ($relativePath.StartsWith("Debug\") -or $relativePath.StartsWith("Lib\")) {
        continue
    }
    $lines = [System.IO.File]::ReadAllLines($luaFile.FullName, [System.Text.Encoding]::UTF8)
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]
        $trimmed = $line.Trim()
        if ($trimmed.StartsWith("--")) { continue }
        if ($line -match '(?<![C_Spell|api|\.])\bGetSpellInfo\s*\(' -and -not ($line -match 'GetSpellInfo\s*and') -and -not ($line -match 'pcall\s*\(\s*GetSpellInfo') -and -not ($line -match 'function\s+.*GetSpellInfo')) {
            $deprecatedSpellInfoCalls += ($relativePath + ":" + ($i + 1))
        }
        if ($line -match '(?<![C_Item|api|\.])\bGetItemInfo\s*\(' -and -not ($line -match 'GetItemInfo\s*and') -and -not ($line -match 'pcall\s*\(\s*GetItemInfo') -and -not ($line -match 'function\s+.*GetItemInfo')) {
            $deprecatedItemInfoCalls += ($relativePath + ":" + ($i + 1))
        }
        if ($line -match '(?<![C_Spell|api|\.])\bGetSpellCooldown\s*\(' -and -not ($line -match 'GetSpellCooldown\s*and') -and -not ($line -match 'pcall\s*\(\s*GetSpellCooldown') -and -not ($line -match 'function\s+.*GetSpellCooldown')) {
            $deprecatedSpellCooldownCalls += ($relativePath + ":" + ($i + 1))
        }
    }
}

Assert-Contract ($deprecatedSpellInfoCalls.Count -eq 0) "Zero deprecated GetSpellInfo calls in production Lua" ($deprecatedSpellInfoCalls -join ", ")
Assert-Contract ($deprecatedItemInfoCalls.Count -eq 0) "Zero deprecated GetItemInfo calls in production Lua" ($deprecatedItemInfoCalls -join ", ")
Assert-Contract ($deprecatedSpellCooldownCalls.Count -eq 0) "Zero deprecated GetSpellCooldown calls in production Lua" ($deprecatedSpellCooldownCalls -join ", ")

$deprecatedBlizzardCalls = @()
foreach ($luaFile in $addonLuaFiles) {
    $relativePath = $luaFile.FullName.Substring($root.Length + 1)
    if ($relativePath.StartsWith("Debug\") -or $relativePath.StartsWith("Lib\")) {
        continue
    }
    $lines = [System.IO.File]::ReadAllLines($luaFile.FullName, [System.Text.Encoding]::UTF8)
    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]
        $trimmed = $line.Trim()
        if ($trimmed.StartsWith("--")) { continue }
        if ($line -match 'Blizzard_Deprecated') {
            $deprecatedBlizzardCalls += ($relativePath + ":" + ($i + 1))
        }
    }
}
Assert-Contract ($deprecatedBlizzardCalls.Count -eq 0) "Zero Blizzard_Deprecated references in production Lua" ($deprecatedBlizzardCalls -join ", ")

$tocFile = Join-Path $root "EventAlertMod.toc"
$tocContent = [System.IO.File]::ReadAllText($tocFile, [System.Text.Encoding]::UTF8)
Assert-Contract ($tocContent -match '##\s*Interface:\s*.*120105') "TOC Interface includes 120105"
Assert-Contract ($tocContent -match '##\s*Interface:\s*.*120107') "TOC Interface includes 120107"
Assert-Contract ($tocContent -match '##\s*Interface:\s*.*16001') "TOC Interface includes 16001"
Assert-Contract (
    $tocContent.Contains('UI\ContextMenu.lua') -and
    $tocContent.Contains('UI\ContextMenuBuilders.lua') -and
    $tocContent.IndexOf('UI\Theme.lua') -lt $tocContent.IndexOf('UI\ContextMenu.lua') -and
    $tocContent.IndexOf('UI\ContextMenu.lua') -lt $tocContent.IndexOf('UI\ContextMenuBuilders.lua')
) "TOC loads ContextMenu and ContextMenuBuilders after Theme"
$harnessContent = [System.IO.File]::ReadAllText((Join-Path $projectRoot ".AI\Tests\FlowValidationHarness.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $harnessContent.Contains('EventAlertMod/UI/ContextMenu.lua') -and
    $harnessContent.Contains('EventAlertMod/UI/ContextMenuBuilders.lua')
) "FlowValidationHarness loads ContextMenu and ContextMenuBuilders"
$ctxLocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_MODULE_WEAPON_ENCHANT", "EAM_CTX_COMBAT_BLOCKED", "EAM_CTX_THEME", "EAM_CTX_MODULES", "EAM_CTX_PROMPT_EXPORT") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $ctxLocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($ctxLocaleMissing.Count -eq 0) "Five locales include ContextMenu and weaponEnchant module keys" ($ctxLocaleMissing -join ", ")

Assert-Contract (
    $tocContent.Contains('UI\InvalidAlertCleanup.lua') -and
    $tocContent.IndexOf('UI\InvalidAlertCleanup.lua') -lt $tocContent.IndexOf('UI\Options.lua')
) "TOC loads InvalidAlertCleanup before Options"
Assert-Contract (
    $harnessContent.Contains('EventAlertMod/UI/InvalidAlertCleanup.lua') -and
    $harnessContent.IndexOf('EventAlertMod/UI/InvalidAlertCleanup.lua') -lt $harnessContent.IndexOf('EventAlertMod/UI/Options.lua')
) "FlowValidationHarness loads InvalidAlertCleanup before Options"
$p1LocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_POPUP_ADD_AURA_CROSS", "EAM_OPT_CLEANUP_INVALID", "EAM_CLEANUP_TITLE", "EAM_CLEANUP_STATUS_MISSING", "EAM_CLEANUP_STATUS_EMPTY_DESC", "EAM_CTX_CLEANUP_CATEGORY") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $p1LocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($p1LocaleMissing.Count -eq 0) "Five locales include Phase 1 CTRL+ALT cross-class and InvalidAlertCleanup keys" ($p1LocaleMissing -join ", ")

$shContent = [System.IO.File]::ReadAllText((Join-Path $root "Data\SpellHeuristics.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    -not $shContent.Contains('1229376') -and
    -not $shContent.Contains('[1446]') -and
    -not $shContent.Contains('[1451]') -and
    $shContent.Contains('[1480]')
) "SpellHeuristics excludes 1229376/starter specs and includes DH Devourer 1480"
$fcContent = [System.IO.File]::ReadAllText((Join-Path $root "Data\Forever\ForeverCatalog.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $fcContent.Contains('function ForeverCatalog.GetCatalogTree(') -and
    $fcContent.Contains('function ForeverCatalog.GetClassSpecs(')
) "ForeverCatalog exports GetCatalogTree and GetClassSpecs"
$svContent = [System.IO.File]::ReadAllText((Join-Path $root "Core\SavedVariables.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $svContent.Contains('EAM.Data.ForeverCatalog.GetDefaultAlerts')
) "SavedVariables routes Forever default seeding to ForeverCatalog.GetDefaultAlerts"

Assert-Contract (
    $tocContent.Contains('Services\SynergyFocusService.lua') -and
    $tocContent.Contains('UI\SynergyFocusPanel.lua') -and
    $tocContent.IndexOf('Services\SynergyFocusService.lua') -lt $tocContent.IndexOf('UI\SynergyFocusPanel.lua') -and
    $tocContent.IndexOf('UI\SynergyFocusPanel.lua') -lt $tocContent.IndexOf('UI\Options.lua')
) "TOC loads SynergyFocusService and SynergyFocusPanel before Options"
Assert-Contract (
    $harnessContent.Contains('EventAlertMod/Services/SynergyFocusService.lua') -and
    $harnessContent.Contains('EventAlertMod/UI/SynergyFocusPanel.lua')
) "FlowValidationHarness loads SynergyFocusService and SynergyFocusPanel"
$p3LocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_MODULE_SYNERGY_FOCUS", "EAM_OPT_CAT_SYNERGY", "EAM_SYNERGY_MODE_CORNER", "EAM_SYNERGY_MODE_SIDE", "EAM_SYNERGY_MODE_RING", "EAM_SYNERGY_MODE_LED", "EAM_CTX_ADD_SYNERGY", "EAM_SYNERGY_SRC_RESOURCE", "EAM_SYNERGY_SRC_STAT", "EAM_SYNERGY_ADD_LINKED", "EAM_SYNERGY_DEL_LINKED", "EAM_CTX_ADD_SYNERGY_APPEND") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $p3LocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($p3LocaleMissing.Count -eq 0) "Five locales include Phase 3 SynergyFocus keys" ($p3LocaleMissing -join ", ")
$sfsContent = [System.IO.File]::ReadAllText((Join-Path $root "Services\SynergyFocusService.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $sfsContent.Contains('function Service.addLinkedItem') -and
    $sfsContent.Contains('function Service.removeLinkedItem') -and
    $sfsContent.Contains('function Service.addFromResource') -and
    $sfsContent.Contains('function Service.addFromStat')
) "SynergyFocusService exports multi-linked CRUD and resource/stat enrollment helpers"
$tmsContent = [System.IO.File]::ReadAllText((Join-Path $root "Services\TooltipMonitorService.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $tmsContent.Contains('function Service.applyAuraCasterNameCVar') -and
    $tmsContent.Contains('tooltipShowAuraCasterNames') -and
    $tmsContent.Contains('combatDeferred')
) "TooltipMonitorService integrates tooltipShowAuraCasterNames with combat deferral"
$casterCvarLocMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_OPT_TOOLTIP_CASTER_NAME", "EAM_OPT_TOOLTIP_CASTER_NAME_TIP") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $casterCvarLocMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($casterCvarLocMissing.Count -eq 0) "Five locales include tooltipShowAuraCasterNames keys" ($casterCvarLocMissing -join ", ")

Assert-Contract (
    $tocContent.Contains('Services\StanceService.lua') -and
    $tocContent.Contains('Services\ExecuteAlertService.lua') -and
    $tocContent.Contains('Services\GroupCapAuraService.lua') -and
    $tocContent.Contains('UI\GroupCapAuraPanel.lua') -and
    $tocContent.IndexOf('Services\GroupCapAuraService.lua') -lt $tocContent.IndexOf('UI\GroupCapAuraPanel.lua') -and
    $tocContent.IndexOf('UI\GroupCapAuraPanel.lua') -lt $tocContent.IndexOf('UI\Options.lua')
) "TOC loads Phase 4 services and GroupCapAuraPanel before Options"
Assert-Contract (
    $harnessContent.Contains('EventAlertMod/Services/StanceService.lua') -and
    $harnessContent.Contains('EventAlertMod/Services/ExecuteAlertService.lua') -and
    $harnessContent.Contains('EventAlertMod/Services/GroupCapAuraService.lua') -and
    $harnessContent.Contains('EventAlertMod/UI/GroupCapAuraPanel.lua')
) "FlowValidationHarness loads Phase 4 services and GroupCapAuraPanel"
Assert-Contract (
    $constantsLua.Contains('AURA_UNIT_SCOPES') -and
    $constantsLua.Contains('AURA_UNIT_SCOPE_DEFAULT = "PLAYER_AND_PET"') -and
    $constantsLua.Contains('executeAlert = "executeAlert"') -and
    $constantsLua.Contains('groupCapAura = "groupCapAura"')
) "Constants defines Phase 4 AURA_UNIT_SCOPES and module keys"
$p4LocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_MODULE_EXECUTE_ALERT", "EAM_MODULE_GROUP_CAP_AURA", "EAM_UNIT_SCOPE_LABEL", "EAM_UNIT_SCOPE_PLAYER", "EAM_UNIT_SCOPE_PET", "EAM_UNIT_SCOPE_BOTH", "EAM_OPT_ENABLE_REVERSE_EXECUTE", "EAM_OPT_SLIDER_REVERSE_EXECUTE", "EAM_GROUP_CAP_PANEL_TITLE", "EAM_SYNERGY_SRC_STANCE", "EAM_SYNERGY_SRC_TARGET_HEALTH") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $p4LocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($p4LocaleMissing.Count -eq 0) "Five locales include Phase 4 keys" ($p4LocaleMissing -join ", ")

Assert-Contract (
    $tocContent.Contains('UI\ShowcaseStudio.lua') -and
    $tocContent.IndexOf('UI\Options.lua') -lt $tocContent.IndexOf('UI\ShowcaseStudio.lua') -and
    $tocContent.IndexOf('UI\ShowcaseStudio.lua') -lt $tocContent.IndexOf('UI\Slash.lua')
) "TOC loads ShowcaseStudio between Options and Slash"
Assert-Contract (
    $harnessContent.Contains('EventAlertMod/UI/ShowcaseStudio.lua')
) "FlowValidationHarness loads ShowcaseStudio"
$ssContent = [System.IO.File]::ReadAllText((Join-Path $root "UI\ShowcaseStudio.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    -not $ssContent.Contains('EditBox:Copy') -and
    -not $ssContent.Contains(':Copy(') -and
    $ssContent.Contains('Theme.registerFrame') -and
    $ssContent.Contains('Theme.registerButton') -and
    $optionsSource.Contains('EAM.UI.showcaseActive')
) "ShowcaseStudio avoids EditBox:Copy, registers Theme widgets, and guards Options closeAllSidePanels"
$ssLocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_SHOWCASE_BTN", "EAM_SHOWCASE_MENU_ENTRY", "EAM_SHOWCASE_SHOT_BTN", "EAM_SHOWCASE_BATCH_BTN", "EAM_SHOWCASE_JSON_BTN", "EAM_SHOWCASE_EXIT_BTN", "EAM_SLASH_HELP_SHOWCASE") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $ssLocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($ssLocaleMissing.Count -eq 0) "Five locales include ShowcaseStudio keys" ($ssLocaleMissing -join ", ")

Assert-Contract (
    $profilePanelSource.Contains('scrollBG') -and
    $profilePanelSource.Contains('OnMouseWheel') -and
    $profilePanelSource.Contains('OnMouseDown') -and
    -not $profilePanelSource.Contains('"LEFT", frame, "BOTTOMLEFT"')
) "ProfileCodecPanel exposes visible dark scroll container, mousewheel, click-to-focus, and aligned BOTTOMLEFT buttons"
Assert-Contract (
    -not $savedVariablesSource.Contains('EAM.Managers.Renderer') -and
    $savedVariablesSource.Contains('EAM.UI and EAM.UI.Renderer')
) "SavedVariables applyProfileImport routes layout refresh to EAM.UI.Renderer"
$pfLocaleMissing = @()
foreach ($locName in "enUS", "zhTW", "zhCN", "koKR", "ruRU") {
    $locTxt = [System.IO.File]::ReadAllText((Join-Path $root "Locale\$locName.lua"), [System.Text.Encoding]::UTF8)
    foreach ($reqKey in "EAM_PROFILE_CODEC_STATUS_PREVIEW", "EAM_PROFILE_CODEC_STATUS_READY", "EAM_PROFILE_CODEC_PLACEHOLDER", "EAM_PROFILE_BTN_CLEAR", "EAM_SHOWCASE_SCENE_PROFILE") {
        if (-not $locTxt.Contains("L.$reqKey")) {
            $pfLocaleMissing += "${locName}:${reqKey}"
        }
    }
}
Assert-Contract ($pfLocaleMissing.Count -eq 0) "Five locales include ProfileCodec fix and S8 scene keys" ($pfLocaleMissing -join ", ")

$ssCloseIdx = $ssContent.IndexOf('function Studio.close(')
$ssCloseBody = if ($ssCloseIdx -ge 0) { $ssContent.Substring($ssCloseIdx) } else { "" }
$cmContent37 = [System.IO.File]::ReadAllText((Join-Path $root "UI\ContextMenu.lua"), [System.Text.Encoding]::UTF8)
Assert-Contract (
    $ssCloseBody.IndexOf('restoreAllFrames()') -ge 0 -and
    $ssCloseBody.IndexOf('restoreAllFrames()') -lt $ssCloseBody.IndexOf('disableAllHudModes()') -and
    $ssCloseBody.IndexOf('restoreAllFrames()') -lt $ssCloseBody.IndexOf('cm.close') -and
    $ssContent.Contains('existedBeforeStudio') -and
    $ssContent.Contains('hudSnapshots') -and
    $ssContent.Contains('sessionGen') -and
    $ssContent.Contains('currentProfileTab') -and
    $ssCloseBody.Contains('safeCall(Studio.backdropFrame, "EnableMouse", false)') -and
    $ssContent.Contains('ts.previewMode = false') -and
    $ssContent.Contains('EAM_StanceAuraFrame')
) "ShowcaseStudio close restores UI panels before HUD/ContextMenu cleanup, disables backdrop mouse, and guards sessionGen/tabIdx"
Assert-Contract (
    $cmContent37.Contains('safeCall(row, "SetFrameLevel", baseLevel + 1)') -and
    $cmContent37.Contains('safeCall(ContextMenu.rootFrame, "SetFrameLevel", 200)')
) "ContextMenu enforces canonical strata/level on open and syncs row frame level above panel"

$wowheadCandidateScript = Join-Path $PSScriptRoot "Test-WowheadCandidateData.ps1"
$wowheadCandidateExists = Test-Path -LiteralPath $wowheadCandidateScript -PathType Leaf
Assert-Contract $wowheadCandidateExists "Wowhead candidate data validator exists"
$wowheadTokens = $null
$wowheadErrors = $null
if ($wowheadCandidateExists) {
    [void][System.Management.Automation.Language.Parser]::ParseFile(
        $wowheadCandidateScript,
        [ref]$wowheadTokens,
        [ref]$wowheadErrors
    )
}
$wowheadAstValid = $wowheadCandidateExists -and $wowheadErrors.Count -eq 0
Assert-Contract $wowheadAstValid "PowerShell AST: Test-WowheadCandidateData.ps1" (
    ($wowheadErrors | ForEach-Object { $_.Message }) -join "; "
)
if ($wowheadAstValid) {
    Invoke-ValidationScriptContract -ScriptPath $wowheadCandidateScript -Label "Wowhead candidate data validator" -RequiredOutput @("WOWHEAD_CANDIDATE_DATA", "failed=0")
}

foreach ($scriptName in "CheckLuaSyntax.ps1", "Run-FlowValidation.ps1", "Import-EAMFlowReport.ps1", "Test-ValidationContracts.ps1", "Build-CurseForgePackage.ps1") {
    $tokens = $null
    $errors = $null
    $scriptPath = Join-Path $PSScriptRoot $scriptName
    [void][System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors)
    Assert-Contract ($errors.Count -eq 0) ("PowerShell AST: $scriptName") (($errors | ForEach-Object { $_.Message }) -join "; ")
}

foreach ($deployScriptName in "Build-Package.ps1", "Build-SourcePackage.ps1", "Deploy-EventAlertMod.ps1") {
    $tokens = $null
    $errors = $null
    $scriptPath = Join-Path $projectRoot ("Deploy\" + $deployScriptName)
    [void][System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors)
    Assert-Contract ($errors.Count -eq 0) ("PowerShell AST: Deploy/" + $deployScriptName) (($errors | ForEach-Object { $_.Message }) -join "; ")
}

Write-Host "VALIDATION_CONTRACTS passed=$passed failed=$($failures.Count)"
if ($failures.Count -gt 0) {
    foreach ($failure in $failures) {
        Write-Host "CONTRACT_FAILURE=$failure"
    }
    exit 1
}
