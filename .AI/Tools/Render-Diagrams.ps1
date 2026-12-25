[CmdletBinding()]
param(
  [string]$RootDir = "",
  [switch]$VerifyOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($RootDir)) {
  $scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
  $aiDir = Split-Path -Parent $scriptDir
  $RootDir = Split-Path -Parent $aiDir
} else {
  $aiDir = Join-Path $RootDir ".AI"
}

function Resolve-RelPath {
  param([string]$Rel)
  $cleanRel = ($Rel -replace '^\./', '').Replace("/", "\")
  return (Join-Path $RootDir $cleanRel)
}

function Get-SvgDimensions {
  param([xml]$SvgXml)
  $root = $SvgXml.DocumentElement
  $w = 1200
  $h = 800
  if ($root.HasAttribute("width") -and $root.HasAttribute("height")) {
    $parsedW = 0
    $parsedH = 0
    if ([int]::TryParse(($root.GetAttribute("width") -replace '[^\d]', ''), [ref]$parsedW) -and
        [int]::TryParse(($root.GetAttribute("height") -replace '[^\d]', ''), [ref]$parsedH) -and
        $parsedW -gt 0 -and $parsedH -gt 0) {
      return @($parsedW, $parsedH)
    }
  }
  if ($root.HasAttribute("viewBox")) {
    $parts = ($root.GetAttribute("viewBox").Trim() -split '\s+')
    if ($parts.Count -eq 4) {
      $w = [int][math]::Ceiling([double]$parts[2])
      $h = [int][math]::Ceiling([double]$parts[3])
    }
  }
  return @($w, $h)
}

function Test-PngMagicBytes {
  param([string]$PngPath)
  if (-not (Test-Path -Path $PngPath -PathType Leaf)) { return $false }
  $bytes = [System.IO.File]::ReadAllBytes($PngPath)
  return ($bytes.Length -gt 8 -and $bytes[0] -eq 0x89 -and $bytes[1] -eq 0x50 -and $bytes[2] -eq 0x4E -and $bytes[3] -eq 0x47)
}

$diagramsJsonPath = Join-Path $aiDir "Diagrams\diagrams.json"
$constXmlPath = Join-Path $aiDir "Constitution\CONSTITUTION.xml"

$renderedDirRel = "./.AI/Diagrams/rendered"
$renderManifestRel = "./.AI/Diagrams/rendered/render-manifest.json"
$blueprints = [System.Collections.Generic.List[object]]::new()

if (Test-Path -Path $diagramsJsonPath -PathType Leaf) {
  $cfg = Get-Content -Raw -Encoding UTF8 $diagramsJsonPath | ConvertFrom-Json
  if ($cfg.PSObject.Properties.Name -contains "renderedDir" -and -not [string]::IsNullOrWhiteSpace([string]$cfg.renderedDir)) {
    $renderedDirRel = [string]$cfg.renderedDir
  }
  if ($cfg.PSObject.Properties.Name -contains "renderManifest" -and -not [string]::IsNullOrWhiteSpace([string]$cfg.renderManifest)) {
    $renderManifestRel = [string]$cfg.renderManifest
  }
  foreach ($d in @($cfg.diagrams)) {
    $reqIds = @()
    if ($d.PSObject.Properties.Name -contains "requiredGroupIds" -and $null -ne $d.requiredGroupIds) {
      $reqIds = @($d.requiredGroupIds | ForEach-Object { [string]$_ })
    }
    $pngRelVal = if ($d.PSObject.Properties.Name -contains "renderedImage" -and -not [string]::IsNullOrWhiteSpace([string]$d.renderedImage)) {
      [string]$d.renderedImage
    } else {
      ""
    }
    $blueprints.Add([ordered]@{
      id = [string]$d.id
      path = [string]$d.path
      renderedImage = $pngRelVal
      requiredGroupIds = $reqIds
    })
  }
} elseif (Test-Path -Path $constXmlPath -PathType Leaf) {
  [xml]$doc = Get-Content -Raw -Encoding UTF8 $constXmlPath
  $docNs = $doc.DocumentElement.NamespaceURI
  if ([string]::IsNullOrWhiteSpace($docNs)) { $docNs = "urn:governance:constitution:v1" }
  $nsMgr = [System.Xml.XmlNamespaceManager]::new($doc.NameTable)
  $nsMgr.AddNamespace("c", $docNs)
  $svgGroupNode = $doc.SelectSingleNode("//c:governanceArtifacts/c:svgBlueprints", $nsMgr)
  if ($null -ne $svgGroupNode) {
    if ($svgGroupNode.HasAttribute("renderedDir")) { $renderedDirRel = $svgGroupNode.GetAttribute("renderedDir") }
    if ($svgGroupNode.HasAttribute("renderManifest")) { $renderManifestRel = $svgGroupNode.GetAttribute("renderManifest") }
  }
  foreach ($svgNode in $doc.SelectNodes("//c:governanceArtifacts/c:svgBlueprints/c:blueprint", $nsMgr)) {
    $reqIds = @($svgNode.SelectNodes("c:requiredGroupId", $nsMgr) | ForEach-Object { $_.InnerText.Trim() })
    $blueprints.Add([ordered]@{
      id = $svgNode.GetAttribute("id")
      path = $svgNode.GetAttribute("path")
      renderedImage = $svgNode.GetAttribute("renderedImage")
      requiredGroupIds = $reqIds
    })
  }
} else {
  throw "Neither $diagramsJsonPath nor $constXmlPath exists."
}

if ($blueprints.Count -eq 0) {
  throw "No SVG blueprints configured."
}

$manifestPath = Resolve-RelPath $renderManifestRel

if ($VerifyOnly) {
  if (-not (Test-Path -Path $manifestPath -PathType Leaf)) {
    throw "Missing render manifest: $manifestPath"
  }
  $manifest = Get-Content -Raw -Encoding UTF8 $manifestPath | ConvertFrom-Json
  $manifestMap = @{}
  foreach ($entry in @($manifest.diagrams)) {
    if ($entry.id) { $manifestMap[[string]$entry.id] = $entry }
  }

  foreach ($bp in $blueprints) {
    $sid = $bp.id
    $svgFullPath = Resolve-RelPath $bp.path
    if (-not (Test-Path -Path $svgFullPath -PathType Leaf)) {
      throw "Missing SVG blueprint ($sid): $svgFullPath"
    }
    $svgRaw = Get-Content -Raw -Encoding UTF8 $svgFullPath
    [xml]$svgXml = $svgRaw
    if ($svgXml.DocumentElement.LocalName -ne "svg") {
      throw "Invalid SVG root element in $($bp.path)"
    }
    $sanitizedSvg = $svgRaw -replace 'http://www\.w3\.org/(2000/svg|1999/xlink|2001/XMLSchema-instance)', ''
    if ([regex]::IsMatch($sanitizedSvg, '(?i)https?://')) {
      throw "External network URL detected in SVG: $($bp.path)"
    }
    foreach ($gid in $bp.requiredGroupIds) {
      if ($null -eq $svgXml.SelectSingleNode("//*[@id='$gid']")) {
        throw "Missing required semantic group '$gid' in $($bp.path)"
      }
    }

    $pngRel = if (-not [string]::IsNullOrWhiteSpace($bp.renderedImage)) {
      $bp.renderedImage
    } else {
      $baseName = [System.IO.Path]::GetFileNameWithoutExtension($svgFullPath)
      "$renderedDirRel/$baseName.png"
    }
    $pngFullPath = Resolve-RelPath $pngRel
    if (-not (Test-PngMagicBytes -PngPath $pngFullPath)) {
      throw "Missing or invalid PNG image ($sid): $pngFullPath"
    }
    if (-not $manifestMap.ContainsKey($sid)) {
      throw "Missing manifest entry for blueprint: $sid"
    }
    $entry = $manifestMap[$sid]
    $liveSvgHash = (Get-FileHash -LiteralPath $svgFullPath -Algorithm SHA256).Hash
    $livePngHash = (Get-FileHash -LiteralPath $pngFullPath -Algorithm SHA256).Hash
    if ($entry.svgSha256 -ne $liveSvgHash -or $entry.pngSha256 -ne $livePngHash) {
      throw "Hash mismatch for $sid (run Render-Diagrams.ps1 to resync)."
    }
    Write-Output "[PASS] Verified $sid (XML, 0 external links, $($bp.requiredGroupIds.Count) layers, SVG+PNG SHA-256 synced)"
  }
  Write-Output "DUAL_TRACK_SVG_VERIFIED count=$($blueprints.Count)"
  exit 0
}

$browserCandidates = @(
  "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
  "C:\Program Files\Microsoft\Edge\Application\msedge.exe",
  "C:\Program Files\Google\Chrome\Application\chrome.exe",
  "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
)

$browserPath = $null
foreach ($candidate in $browserCandidates) {
  if (Test-Path -Path $candidate -PathType Leaf) {
    $browserPath = $candidate
    break
  }
}

if (-not $browserPath) {
  throw "No Chromium-based browser (Edge/Chrome) found for offline headless SVG rendering."
}

$renderedDir = Resolve-RelPath $renderedDirRel
if (-not (Test-Path -Path $renderedDir -PathType Container)) {
  $null = New-Item -ItemType Directory -Path $renderedDir -Force
}

$tmpProfile = Join-Path ([System.IO.Path]::GetTempPath()) ("eam-svg-render-" + [System.Guid]::NewGuid().ToString("N").Substring(0, 8))
$null = New-Item -ItemType Directory -Path $tmpProfile -Force

$records = [System.Collections.Generic.List[object]]::new()

try {
  foreach ($bp in $blueprints) {
    $sid = $bp.id
    $svgRel = $bp.path
    $svgFullPath = Resolve-RelPath $svgRel
    if (-not (Test-Path -Path $svgFullPath -PathType Leaf)) {
      throw "Missing SVG blueprint ($sid): $svgFullPath"
    }

    $svgRaw = Get-Content -Raw -Encoding UTF8 $svgFullPath
    [xml]$svgXml = $svgRaw
    if ($svgXml.DocumentElement.LocalName -ne "svg") {
      throw "Invalid SVG root element in $svgRel"
    }
    $sanitizedSvg = $svgRaw -replace 'http://www\.w3\.org/(2000/svg|1999/xlink|2001/XMLSchema-instance)', ''
    if ([regex]::IsMatch($sanitizedSvg, '(?i)https?://')) {
      throw "External network URL detected in SVG: $svgRel"
    }
    foreach ($gid in $bp.requiredGroupIds) {
      if ($null -eq $svgXml.SelectSingleNode("//*[@id='$gid']")) {
        throw "Missing required semantic group '$gid' in $svgRel"
      }
    }

    $pngRel = if (-not [string]::IsNullOrWhiteSpace($bp.renderedImage)) {
      $bp.renderedImage
    } else {
      $baseName = [System.IO.Path]::GetFileNameWithoutExtension($svgFullPath)
      "$renderedDirRel/$baseName.png"
    }
    $pngFullPath = Resolve-RelPath $pngRel
    $pngParent = Split-Path -Parent $pngFullPath
    if (-not (Test-Path -Path $pngParent -PathType Container)) {
      $null = New-Item -ItemType Directory -Path $pngParent -Force
    }

    $dims = Get-SvgDimensions -SvgXml $svgXml
    $w = [int]$dims[0]
    $h = [int]$dims[1]

    $fileUri = ([System.Uri]::new($svgFullPath)).AbsoluteUri
    if (Test-Path -LiteralPath $pngFullPath) {
      Remove-Item -LiteralPath $pngFullPath -Force
    }

    $proc = Start-Process -FilePath $browserPath -ArgumentList @(
      "--headless=new",
      "--no-sandbox",
      "--disable-gpu",
      "--hide-scrollbars",
      "--user-data-dir=$tmpProfile",
      "--force-device-scale-factor=1",
      "--window-size=$w,$h",
      "--screenshot=$pngFullPath",
      $fileUri
    ) -Wait -PassThru

    if ($proc.ExitCode -ne 0 -or -not (Test-PngMagicBytes -PngPath $pngFullPath)) {
      throw "Failed to render SVG $sid -> $pngFullPath (ExitCode=$($proc.ExitCode))"
    }

    $pngItem = Get-Item -LiteralPath $pngFullPath
    $svgHash = (Get-FileHash -LiteralPath $svgFullPath -Algorithm SHA256).Hash
    $pngHash = (Get-FileHash -LiteralPath $pngFullPath -Algorithm SHA256).Hash

    $records.Add([ordered]@{
      id = $sid
      svgPath = $svgRel
      pngPath = $pngRel
      width = $w
      height = $h
      svgSha256 = $svgHash
      pngSha256 = $pngHash
      pngBytes = [int64]$pngItem.Length
    })

    Write-Output "[PASS] Rendered $sid -> $pngRel (${w}x${h}, $($pngItem.Length) bytes, PNG SHA-256: $pngHash)"
  }
} finally {
  if (Test-Path -LiteralPath $tmpProfile) {
    Remove-Item -LiteralPath $tmpProfile -Recurse -Force -ErrorAction SilentlyContinue
  }
}

$manifestObj = [ordered]@{
  schema = "governance.diagramRenderManifest.v1"
  renderedAt = (Get-Date).ToString("o")
  renderer = [System.IO.Path]::GetFileNameWithoutExtension($browserPath).ToLowerInvariant()
  diagrams = $records
}

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$jsonText = ($manifestObj | ConvertTo-Json -Depth 6) + "`n"
[System.IO.File]::WriteAllText($manifestPath, $jsonText, $utf8NoBom)

Write-Output "[PASS] Manifest written -> $renderManifestRel ($($records.Count) diagrams)"
exit 0
