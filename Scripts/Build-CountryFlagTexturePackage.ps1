param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDirectory,
    [Parameter(Mandatory = $true)]
    [string]$SystemDirectory,
    [Parameter(Mandatory = $true)]
    [string]$OutputPackagePath
)

$ErrorActionPreference = "Stop"

$SourceDirectory = (Resolve-Path -LiteralPath $SourceDirectory).Path
$SystemDirectory = (Resolve-Path -LiteralPath $SystemDirectory).Path
$OutputPackagePath = [System.IO.Path]::GetFullPath($OutputPackagePath)
$OutputDirectory = Split-Path -Parent $OutputPackagePath
$PackageName = "BTClientCountryFlags"
$PackageSourceDirectory = Join-Path (Split-Path -Parent $SystemDirectory) $PackageName
$BuildResourcesDirectory = Join-Path $PackageSourceDirectory "Resources\CountryFlags"
$BuildClassesDirectory = Join-Path $PackageSourceDirectory "Classes"
$BuildIniPath = Join-Path $PackageSourceDirectory "make.ini"
$SystemPackagePath = Join-Path $SystemDirectory "$PackageName.u"
$LicensePath = Join-Path $SourceDirectory "LICENSE"
$FingerprintPath = "$OutputPackagePath.sha256"
$TemporaryPackagePath = "$OutputPackagePath.$PID.tmp"

if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
}

$SourceFiles = @(Get-ChildItem -LiteralPath $SourceDirectory -Filter "*.tga" -File | Sort-Object Name)
if ($SourceFiles.Count -eq 0) {
    throw "No country flag TGA files found in '$SourceDirectory'."
}
if (-not (Test-Path -LiteralPath $LicensePath -PathType Leaf)) {
    throw "Country flag license file not found: '$LicensePath'."
}

$Manifest = New-Object System.Text.StringBuilder
[void]$Manifest.Append("BTClientCountryFlags import format 3`n")
$FileHasher = [System.Security.Cryptography.SHA256]::Create()
try {
    $LicenseStream = [System.IO.File]::OpenRead($LicensePath)
    try {
        $LicenseHash = ([System.BitConverter]::ToString($FileHasher.ComputeHash($LicenseStream))).Replace("-", "").ToLowerInvariant()
    } finally {
        $LicenseStream.Dispose()
    }
    [void]$Manifest.Append("LICENSE=$LicenseHash`n")

    foreach ($SourceFile in $SourceFiles) {
        $SourceStream = [System.IO.File]::OpenRead($SourceFile.FullName)
        try {
            $FileHash = ([System.BitConverter]::ToString($FileHasher.ComputeHash($SourceStream))).Replace("-", "").ToLowerInvariant()
        } finally {
            $SourceStream.Dispose()
        }
        [void]$Manifest.Append("$($SourceFile.Name)=$FileHash`n")
    }
} finally {
    $FileHasher.Dispose()
}

$Hasher = [System.Security.Cryptography.SHA256]::Create()
try {
    $ManifestBytes = [System.Text.Encoding]::UTF8.GetBytes($Manifest.ToString())
    $Fingerprint = ([System.BitConverter]::ToString($Hasher.ComputeHash($ManifestBytes))).Replace("-", "").ToLowerInvariant()
} finally {
    $Hasher.Dispose()
}

$PreviousFingerprint = ""
if (Test-Path -LiteralPath $FingerprintPath -PathType Leaf) {
    $PreviousFingerprint = (Get-Content -LiteralPath $FingerprintPath -Raw).Trim()
}

if ((Test-Path -LiteralPath $OutputPackagePath -PathType Leaf) -and $PreviousFingerprint -eq $Fingerprint) {
    Write-Host "Country flag texture package is unchanged; reusing '$OutputPackagePath'."
    exit 0
}

$UccPath = Join-Path $SystemDirectory "ucc.exe"
if (-not (Test-Path -LiteralPath $UccPath -PathType Leaf)) {
    throw "UT2004 compiler not found: '$UccPath'."
}

Write-Host "Country flag textures changed; rebuilding '$PackageName.utx'."
New-Item -ItemType Directory -Force -Path $BuildResourcesDirectory, $BuildClassesDirectory | Out-Null
Get-ChildItem -LiteralPath $BuildResourcesDirectory -Filter "*.tga" -File -ErrorAction SilentlyContinue | Remove-Item -Force
foreach ($SourceFile in $SourceFiles) {
    Copy-Item -LiteralPath $SourceFile.FullName -Destination (Join-Path $BuildResourcesDirectory $SourceFile.Name) -Force
}

$ClassLines = New-Object 'System.Collections.Generic.List[string]'
$ClassLines.Add("// Copyright 2026 Eliot Van Uytfanghe. All Rights Reserved.")
$ClassLines.Add("/*")
$ClassLines.Add("Third-party flag assets from lipis/flag-icons 7.6.0")
$ClassLines.Add("Copyright (c) 2013 Panayiotis Lipiridis")
$ClassLines.Add("")
foreach ($LicenseLine in Get-Content -LiteralPath $LicensePath) {
    $ClassLines.Add($LicenseLine)
}
$ClassLines.Add("*/")
$ClassLines.Add("")
$ClassLines.Add("class BTClientCountryFlagResources extends Engine.Resource;")
$ClassLines.Add("")
foreach ($SourceFile in $SourceFiles) {
    $ClassLines.Add("#exec texture import name=$($SourceFile.BaseName) file=`"Resources/CountryFlags/$($SourceFile.Name)`" mips=off DXT=1 LODSet=5")
}
$ClassLines.Add("")
$ClassLines.Add("defaultproperties")
$ClassLines.Add("{")
$ClassLines.Add("}")
[System.IO.File]::WriteAllLines(
    (Join-Path $BuildClassesDirectory "BTClientCountryFlagResources.uc"),
    $ClassLines.ToArray(),
    [System.Text.Encoding]::ASCII
)

$MakeIni = @"
[Engine.Engine]
EditorEngine=Editor.EditorEngine

[Core.System]
CacheRecordPath=../System/*.ucl
Paths=../System/*.u
Paths=../Textures/*.utx
Paths=../Sounds/*.uax
Paths=../Music/*.umx
Paths=../StaticMeshes/*.usx
Paths=../Animations/*.ukx

[Editor.EditorEngine]
EditPackages=Core
EditPackages=Engine
EditPackages=$PackageName
"@
[System.IO.File]::WriteAllText($BuildIniPath, $MakeIni, [System.Text.Encoding]::ASCII)

if (Test-Path -LiteralPath $SystemPackagePath -PathType Leaf) {
    Remove-Item -LiteralPath $SystemPackagePath -Force
}

Push-Location $SystemDirectory
try {
    & $UccPath MakeCommandlet "-ini=$BuildIniPath"
    if ($LASTEXITCODE -ne 0) {
        throw "UCC failed to compile the country flag resource package (exit code $LASTEXITCODE)."
    }
} finally {
    Pop-Location
}

if (-not (Test-Path -LiteralPath $SystemPackagePath -PathType Leaf)) {
    throw "UCC did not produce '$SystemPackagePath'."
}

try {
    Copy-Item -LiteralPath $SystemPackagePath -Destination $TemporaryPackagePath -Force
    Move-Item -LiteralPath $TemporaryPackagePath -Destination $OutputPackagePath -Force
    [System.IO.File]::WriteAllText($FingerprintPath, $Fingerprint + [Environment]::NewLine, [System.Text.Encoding]::ASCII)
} finally {
    if (Test-Path -LiteralPath $TemporaryPackagePath -PathType Leaf) {
        Remove-Item -LiteralPath $TemporaryPackagePath -Force
    }
}

Remove-Item -LiteralPath $SystemPackagePath -Force
foreach ($GeneratedSidecar in @("$PackageName.ucl", "$PackageName.int")) {
    $GeneratedSidecarPath = Join-Path $SystemDirectory $GeneratedSidecar
    if (Test-Path -LiteralPath $GeneratedSidecarPath -PathType Leaf) {
        Remove-Item -LiteralPath $GeneratedSidecarPath -Force
    }
}

Write-Host "Built $($SourceFiles.Count) compressed country flag textures into '$OutputPackagePath'."
