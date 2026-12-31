param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string] $SourceFile,
    [Parameter(Mandatory = $true, Position = 1)]
    [string] $RevisionConstantName
)

$ErrorActionPreference = 'Stop'

try {
    if ($RevisionConstantName -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
        throw 'Revision constant name must be an UnrealScript identifier.'
    }

    $bytes = [System.IO.File]::ReadAllBytes($SourceFile)
    $hasUtf8Bom = $bytes.Length -ge 3 -and
        $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and
        $bytes[2] -eq 0xBF
    $byteOffset = if ($hasUtf8Bom) { 3 } else { 0 }
    $encoding = [System.Text.UTF8Encoding]::new($false, $true)
    $text = $encoding.GetString($bytes, $byteOffset, $bytes.Length - $byteOffset)

    $escapedConstantName = [System.Text.RegularExpressions.Regex]::Escape($RevisionConstantName)
    $pattern = '(?m)^(?<prefix>[ \t]*const ' + $escapedConstantName + '[ \t]*=[ \t]*)(?<revision>[0-9]+)(?<suffix>;[ \t]*\r?)$'
    $matches = [System.Text.RegularExpressions.Regex]::Matches($text, $pattern)
    if ($matches.Count -ne 1) {
        throw ("Expected exactly one {0} constant." -f $RevisionConstantName)
    }

    $match = $matches[0]
    $revision = [Int64]::Parse(
        $match.Groups['revision'].Value,
        [System.Globalization.CultureInfo]::InvariantCulture
    )
    if ($revision -ge [Int32]::MaxValue) {
        throw ("{0} is too large to increment." -f $RevisionConstantName)
    }

    $nextRevision = $revision + 1
    $replacement = $match.Groups['prefix'].Value +
        $nextRevision +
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

    [System.IO.File]::WriteAllBytes($SourceFile, $outputBytes)
    Write-Output ("{0} {1} -> {2}" -f $RevisionConstantName, $revision, $nextRevision)
} catch {
    [System.Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
