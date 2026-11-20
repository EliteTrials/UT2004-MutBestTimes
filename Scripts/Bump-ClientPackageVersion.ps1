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
    $match = [System.Text.RegularExpressions.Regex]::Match(
        $text,
        '\A(?<prefix>V)(?<generation>[0-9]+)(?<letter>[a-z])(?<newline>\r\n|\n|\r)?\z'
    )
    if (-not $match.Success) {
        throw 'Expected a package version in the form V<number><a-z>.'
    }

    $generation = $match.Groups['generation'].Value
    $letter = $match.Groups['letter'].Value
    if ($letter -eq 'z') {
        $generationNumber = [UInt64]::Parse(
            $generation,
            [System.Globalization.CultureInfo]::InvariantCulture
        )
        if ($generationNumber -eq [UInt64]::MaxValue) {
            throw 'Client package version generation is too large to increment.'
        }
        $generation = [string]($generationNumber + 1)
        $letter = 'a'
    } else {
        $letter = [string][char]([int][char]$letter + 1)
    }

    $currentVersion = $match.Groups['prefix'].Value +
        $match.Groups['generation'].Value +
        $match.Groups['letter'].Value
    $nextVersion = 'V' + $generation + $letter
    $updatedText = $nextVersion + $match.Groups['newline'].Value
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
    Write-Output ("Client package version {0} -> {1}" -f $currentVersion, $nextVersion)
} catch {
    [System.Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
