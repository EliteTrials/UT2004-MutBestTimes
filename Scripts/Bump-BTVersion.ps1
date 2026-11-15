param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string] $VersionFile
)

$ErrorActionPreference = 'Stop'

try {
    $bytes = [System.IO.File]::ReadAllBytes($VersionFile)
    $hasUtf8Bom = $bytes.Length -ge 3 -and
        $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and
        $bytes[2] -eq 0xBF
    $byteOffset = if ($hasUtf8Bom) { 3 } else { 0 }
    $encoding = [System.Text.UTF8Encoding]::new($false, $true)
    $text = $encoding.GetString($bytes, $byteOffset, $bytes.Length - $byteOffset)

    $pattern = '(?m)^(?<prefix>[ \t]*const BTVersion[ \t]*=[ \t]*")(?<major>[0-9]+)\.(?<minor>[0-9]+)\.(?<build>[0-9]+)\.(?<revision>[0-9]+)(?<suffix>";[ \t]*\r?)$'
    $matches = [System.Text.RegularExpressions.Regex]::Matches($text, $pattern)
    if ($matches.Count -ne 1) {
        throw 'Expected exactly one four-part BTVersion constant.'
    }

    $match = $matches[0]
    $revision = [UInt64]::Parse(
        $match.Groups['revision'].Value,
        [System.Globalization.CultureInfo]::InvariantCulture
    )
    if ($revision -eq [UInt64]::MaxValue) {
        throw 'BTVersion revision is too large to increment.'
    }

    $nextVersion = '{0}.{1}.{2}.{3}' -f `
        $match.Groups['major'].Value, `
        $match.Groups['minor'].Value, `
        $match.Groups['build'].Value, `
        ($revision + 1)
    $replacement = $match.Groups['prefix'].Value +
        $nextVersion +
        $match.Groups['suffix'].Value
    $updatedText = $text.Substring(0, $match.Index) +
        $replacement +
        $text.Substring($match.Index + $match.Length)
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

    [System.IO.File]::WriteAllBytes($VersionFile, $outputBytes)
    $currentVersion = '{0}.{1}.{2}.{3}' -f `
        $match.Groups['major'].Value, `
        $match.Groups['minor'].Value, `
        $match.Groups['build'].Value, `
        $match.Groups['revision'].Value
    Write-Output ("BTVersion {0} -> {1}" -f $currentVersion, $nextVersion)
} catch {
    [System.Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
