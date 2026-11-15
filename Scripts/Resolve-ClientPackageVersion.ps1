param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string] $VersionFile,
    [Parameter(Mandatory = $true, Position = 1)]
    [string] $ClassesDirectory
)

$ErrorActionPreference = 'Stop'

try {
    $version = [System.IO.File]::ReadAllText($VersionFile).Trim()
    if ($version -notmatch '^[A-Za-z0-9]+$') {
        throw 'Client package version must contain only letters and digits.'
    }

    if (-not (Test-Path -LiteralPath $ClassesDirectory -PathType Container)) {
        throw "Server classes staging directory not found: $ClassesDirectory"
    }

    $token = '@CLIENT_PACKAGE_VERSION@'
    $encoding = [System.Text.UTF8Encoding]::new($false, $true)
    $resolvedReferences = 0

    foreach ($file in Get-ChildItem -LiteralPath $ClassesDirectory -File -Recurse) {
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
        if (-not [System.Text.Encoding]::ASCII.GetString($bytes).Contains($token)) {
            continue
        }

        $hasUtf8Bom = $bytes.Length -ge 3 -and
            $bytes[0] -eq 0xEF -and
            $bytes[1] -eq 0xBB -and
            $bytes[2] -eq 0xBF
        $byteOffset = if ($hasUtf8Bom) { 3 } else { 0 }
        $text = $encoding.GetString($bytes, $byteOffset, $bytes.Length - $byteOffset)
        $resolvedReferences += [System.Text.RegularExpressions.Regex]::Matches(
            $text,
            [System.Text.RegularExpressions.Regex]::Escape($token)
        ).Count
        $updatedText = $text.Replace($token, $version)
        $updatedBytes = $encoding.GetBytes($updatedText)

        if ($hasUtf8Bom) {
            $outputBytes = [byte[]]::new($updatedBytes.Length + 3)
            $outputBytes[0] = 0xEF
            $outputBytes[1] = 0xBB
            $outputBytes[2] = 0xBF
            [System.Array]::Copy($updatedBytes, 0, $outputBytes, 3, $updatedBytes.Length)
        } else {
            $outputBytes = $updatedBytes
        }

        [System.IO.File]::WriteAllBytes($file.FullName, $outputBytes)
    }

    Write-Output ("Resolved {0} client package reference(s) to ClientBTimes{1}." -f $resolvedReferences, $version)
} catch {
    [System.Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
