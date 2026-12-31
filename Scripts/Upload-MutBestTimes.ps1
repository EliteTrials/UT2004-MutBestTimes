[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$All,
    [switch]$Help,
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$TargetNames
)

$ErrorActionPreference = 'Stop'

function Show-Usage {
    Write-Output 'Usage: upload-ftp.bat [-DryRun] [-All | <target-name> ...]'
    Write-Output 'Without target names, the script shows a menu. -All uploads to every configured target.'
    Write-Output 'Targets are read from upload-ftp.json; start with upload-ftp.example.json.'
    Write-Output 'Uploads published out\System, out\Textures, and out\Web while preserving their layout.'
    Write-Output 'FTP/FTPS uses curl.exe. SFTP password targets use WinSCP.com and require a verified hostKey fingerprint.'
    Write-Output 'Existing remote files with matching paths are replaced.'
}

function Quote-WinScpValue([string]$value) {
    return '"' + $value.Replace('"', '""') + '"'
}

if ($Help) {
    Show-Usage
    exit 0
}

$projectRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $projectRoot 'upload-ftp.json'
$examplePath = Join-Path $projectRoot 'upload-ftp.example.json'
if (!(Test-Path -LiteralPath $configPath -PathType Leaf)) {
    Write-Error "FTP config not found: $configPath. Copy $examplePath to upload-ftp.json and fill in your destinations."
    exit 2
}

try {
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
} catch {
    Write-Error "Could not read FTP config '$configPath': $($_.Exception.Message)"
    exit 2
}
if (!$config.targets -or $config.targets.Count -eq 0) {
    Write-Error "No targets are configured in $configPath."
    exit 2
}

$configuredTargets = @()
$knownNames = @{}
foreach ($target in $config.targets) {
    if ([string]::IsNullOrWhiteSpace($target.name) -or [string]::IsNullOrWhiteSpace($target.url)) {
        Write-Error 'Every FTP target must have a name and URL.'
        exit 2
    }
    if ($knownNames.ContainsKey($target.name)) {
        Write-Error "Duplicate FTP target name '$($target.name)'."
        exit 2
    }
    $knownNames[$target.name] = $true

    $parsedTarget = $null
    if (![Uri]::TryCreate([string]$target.url, [UriKind]::Absolute, [ref]$parsedTarget) -or
        $parsedTarget.Scheme -notin @('ftp', 'ftps', 'sftp') -or
        $parsedTarget.UserInfo -ne '' -or
        $parsedTarget.Query -ne '' -or
        $parsedTarget.Fragment -ne '') {
        Write-Error "Target '$($target.name)' has an invalid URL. Use ftp:// or ftps:// without credentials, query, or fragment."
        exit 2
    }

    $tls = if ([string]::IsNullOrWhiteSpace($target.tls)) {
        if ($parsedTarget.Scheme -eq 'ftps') { 'implicit' } else { 'none' }
    } else {
        ([string]$target.tls).ToLowerInvariant()
    }
    if ($tls -notin @('none', 'explicit', 'implicit')) {
        Write-Error "Target '$($target.name)' has unsupported tls mode '$tls'. Use none, explicit, or implicit."
        exit 2
    }
    if (($parsedTarget.Scheme -eq 'ftps' -and $tls -ne 'implicit') -or
        ($parsedTarget.Scheme -eq 'ftp' -and $tls -eq 'implicit') -or
        ($parsedTarget.Scheme -eq 'sftp' -and $tls -ne 'none')) {
        Write-Error "Target '$($target.name)' has a tls mode that does not match its URL scheme. Use ftp:// with tls 'explicit' or 'none', ftps:// with tls 'implicit', and omit tls for sftp://."
        exit 2
    }
    $tlsVersion = if ([string]::IsNullOrWhiteSpace($target.tlsVersion)) { '' } else { ([string]$target.tlsVersion).Trim() }
    if ($tlsVersion -notin @('', '1.2', '1.3')) {
        Write-Error "Target '$($target.name)' has unsupported tlsVersion '$tlsVersion'. Use 1.2, 1.3, or leave it empty to negotiate."
        exit 2
    }
    if ($tls -eq 'none' -and $tlsVersion -ne '') {
        Write-Error "Target '$($target.name)' sets tlsVersion without enabling TLS. Set tls to explicit or implicit."
        exit 2
    }
    if ($parsedTarget.Scheme -eq 'sftp' -and $tlsVersion -ne '') {
        Write-Error "Target '$($target.name)' uses SFTP, which is SSH and does not use a TLS version. Remove tlsVersion."
        exit 2
    }

    $username = [string]$target.username
    $password = [string]$target.password
    if (($username.Length -eq 0) -ne ($password.Length -eq 0)) {
        Write-Error "Target '$($target.name)' must provide both username and password, or leave both empty for anonymous FTP."
        exit 2
    }
    if ($username -match '[\r\n]' -or $password -match '[\r\n]') {
        Write-Error "Target '$($target.name)' credentials cannot contain line breaks."
        exit 2
    }
    $hostKeyFingerprint = [string]$target.hostKeyFingerprint
    if ($parsedTarget.Scheme -eq 'sftp' -and [string]::IsNullOrWhiteSpace($hostKeyFingerprint)) {
        Write-Error "SFTP target '$($target.name)' must include a verified hostKeyFingerprint."
        exit 2
    }
    $remotePath = [Uri]::UnescapeDataString($parsedTarget.AbsolutePath).TrimEnd('/')
    if ($remotePath.Length -eq 0) {
        $remotePath = '/'
    }

    $configuredTargets += [PSCustomObject]@{
        Name = [string]$target.name
        Url = $parsedTarget.AbsoluteUri.TrimEnd('/') + '/'
        Host = $parsedTarget.Host
        Protocol = $parsedTarget.Scheme
        RemotePath = $remotePath
        Username = $username
        Password = $password
        Tls = $tls
        TlsVersion = $tlsVersion
        HostKeyFingerprint = $hostKeyFingerprint
    }
}

if ($All -and $TargetNames.Count -gt 0) {
    Write-Error 'Use either -All or target names, not both.'
    exit 2
}
if ($All) {
    $selectedTargets = $configuredTargets
} elseif ($TargetNames.Count -gt 0) {
    $selectedTargets = @()
    foreach ($name in $TargetNames) {
        $matches = @($configuredTargets | Where-Object { $_.Name -ieq $name })
        if ($matches.Count -eq 0) {
            Write-Error "Unknown FTP target '$name'. Run upload-ftp.bat -Help or check $configPath."
            exit 2
        }
        $selectedTargets += $matches[0]
    }
} else {
    Write-Output 'Select FTP destinations:'
    for ($i = 0; $i -lt $configuredTargets.Count; $i++) {
        Write-Output ("  {0}. {1} ({2})" -f ($i + 1), $configuredTargets[$i].Name, $configuredTargets[$i].Url)
    }
    Write-Output 'Enter numbers separated by commas, A for all, or Q to cancel.'
    $selection = (Read-Host 'Destinations').Trim()
    if ($selection -ieq 'q' -or $selection.Length -eq 0) {
        Write-Output 'Upload cancelled.'
        exit 0
    }
    if ($selection -ieq 'a') {
        $selectedTargets = $configuredTargets
    } else {
        $selectedTargets = @()
        foreach ($choice in ($selection -split ',')) {
            $index = 0
            if (![int]::TryParse($choice.Trim(), [ref]$index) -or $index -lt 1 -or $index -gt $configuredTargets.Count) {
                Write-Error "Invalid selection '$choice'."
                exit 2
            }
            $selectedTargets += $configuredTargets[$index - 1]
        }
    }
}

$outputRoot = Join-Path $projectRoot 'out'
$outputFolders = @('System', 'Textures', 'Web')
$files = @()
foreach ($folder in $outputFolders) {
    $folderPath = Join-Path $outputRoot $folder
    if (!(Test-Path -LiteralPath $folderPath -PathType Container)) {
        Write-Error "Published output folder is missing: $folderPath. Run publish.bat first."
        exit 2
    }
    $files += Get-ChildItem -LiteralPath $folderPath -File -Recurse
}
if ($files.Count -eq 0) {
    Write-Error "No files found under $outputRoot. Run publish.bat first."
    exit 2
}

$needsCurl = @($selectedTargets | Where-Object { $_.Protocol -in @('ftp', 'ftps') }).Count -gt 0
$needsWinScp = @($selectedTargets | Where-Object { $_.Protocol -eq 'sftp' }).Count -gt 0
$curl = Get-Command curl.exe -ErrorAction SilentlyContinue
if (!$DryRun -and $needsCurl -and $curl -eq $null) {
    Write-Error 'curl.exe was not found. Install or enable the Windows curl command, then retry.'
    exit 2
}
$winScp = Get-Command WinSCP.com -ErrorAction SilentlyContinue
$winScpPath = if ($winScp -ne $null) {
    $winScp.Source
} else {
    $null
}
if ($winScp -eq $null) {
    $winScpCandidates = @(
        (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WinSCP\WinSCP.com'),
        (Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'WinSCP\WinSCP.com')
    )
    foreach ($candidate in $winScpCandidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            $winScp = Get-Item -LiteralPath $candidate
            $winScpPath = $winScp.FullName
            break
        }
    }
}
if (!$DryRun -and $needsWinScp -and $winScp -eq $null) {
    Write-Error 'SFTP targets require WinSCP.com. Install WinSCP or add WinSCP.com to PATH, then retry.'
    exit 2
}

$failures = 0
foreach ($target in $selectedTargets) {
    $targetSuccesses = 0
    $netrcPath = $null
    $winScpScriptPath = $null
    $winScpPasswordPath = $null
    try {
        if ($target.Protocol -eq 'sftp') {
            if ($DryRun) {
                Write-Output "Would sync $($files.Count) files to $($target.Name) ($($target.Url)) using SFTP."
                $targetSuccesses = $files.Count
                Write-Output "Finished $($target.Name) ($targetSuccesses/$($files.Count) files listed)."
                continue
            }

            $winScpScriptPath = Join-Path $env:TEMP ("MutBestTimesUpload-" + [Guid]::NewGuid().ToString('N') + '.txt')
            $openCommand = 'open {0} -username={1} -hostkey={2}' -f `
                (Quote-WinScpValue $target.Url), (Quote-WinScpValue $target.Username), (Quote-WinScpValue $target.HostKeyFingerprint)
            if ($target.Password.Length -gt 0) {
                $winScpPasswordPath = Join-Path $env:TEMP ("MutBestTimesUpload-" + [Guid]::NewGuid().ToString('N') + '.password')
                $utf8 = New-Object System.Text.UTF8Encoding($false)
                [IO.File]::WriteAllText($winScpPasswordPath, $target.Password, $utf8)
                $openCommand += ' -password={0} -passwordsfromfiles' -f (Quote-WinScpValue $winScpPasswordPath)
            }
            $syncCommand = 'synchronize remote {0} {1}' -f `
                (Quote-WinScpValue $outputRoot), (Quote-WinScpValue $target.RemotePath)
            $winScpCommands = @('option batch abort', 'option confirm off', $openCommand, $syncCommand, 'exit')
            [IO.File]::WriteAllLines($winScpScriptPath, $winScpCommands, (New-Object System.Text.UTF8Encoding($false)))
            Write-Output "Uploading published output to $($target.Name) ($($target.Url)) using SFTP"
            & $winScpPath '/ini=nul' "/script=$winScpScriptPath"
            if ($LASTEXITCODE -eq 0) {
                $targetSuccesses = $files.Count
            } else {
                Write-Error "SFTP upload failed for $($target.Name) (WinSCP exit $LASTEXITCODE)" -ErrorAction Continue
                $failures++
            }
            Write-Output "Finished $($target.Name) ($targetSuccesses/$($files.Count) files uploaded)."
            continue
        }

        if (!$DryRun -and $target.Username.Length -gt 0) {
            $netrcPath = Join-Path $env:TEMP ("MutBestTimesUpload-" + [Guid]::NewGuid().ToString('N') + '.netrc')
            $escapedUser = $target.Username.Replace('\', '\\').Replace('"', '\"')
            $escapedPassword = $target.Password.Replace('\', '\\').Replace('"', '\"')
            $netrcLine = 'machine "{0}" login "{1}" password "{2}"' -f $target.Host, $escapedUser, $escapedPassword
            $utf8 = New-Object System.Text.UTF8Encoding($false)
            [IO.File]::WriteAllText($netrcPath, $netrcLine, $utf8)
        }

        Write-Output "Uploading $($files.Count) files to $($target.Name) ($($target.Url))"
        foreach ($file in $files) {
            $relativePath = $file.FullName.Substring($outputRoot.Length).TrimStart('\', '/') -replace '\\', '/'
            $encodedPath = (($relativePath -split '/') | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/'
            $remoteUri = $target.Url + $encodedPath

            if ($DryRun) {
                Write-Output "  $relativePath -> $remoteUri"
                $targetSuccesses++
                continue
            }

            $curlArgs = @('--silent', '--show-error', '--fail', '--ftp-create-dirs', '--upload-file', $file.FullName)
            if ($netrcPath) {
                $curlArgs += @('--netrc-file', $netrcPath)
            }
            if ($target.Tls -eq 'explicit') {
                $curlArgs += '--ssl-reqd'
            }
            if ($target.TlsVersion -eq '1.2') {
                $curlArgs += '--tlsv1.2'
            } elseif ($target.TlsVersion -eq '1.3') {
                $curlArgs += '--tlsv1.3'
            }
            $curlArgs += $remoteUri
            & $curl.Source @curlArgs
            if ($LASTEXITCODE -eq 0) {
                $targetSuccesses++
            } else {
                Write-Error "Upload failed: $relativePath -> $remoteUri (curl exit $LASTEXITCODE)" -ErrorAction Continue
                $failures++
            }
        }
        Write-Output "Finished $($target.Name) ($targetSuccesses/$($files.Count) files uploaded or listed)."
    } finally {
        if ($netrcPath -and (Test-Path -LiteralPath $netrcPath)) {
            Remove-Item -LiteralPath $netrcPath -Force
        }
        if ($winScpScriptPath -and (Test-Path -LiteralPath $winScpScriptPath)) {
            Remove-Item -LiteralPath $winScpScriptPath -Force
        }
        if ($winScpPasswordPath -and (Test-Path -LiteralPath $winScpPasswordPath)) {
            Remove-Item -LiteralPath $winScpPasswordPath -Force
        }
    }
}

if ($DryRun) {
    Write-Output 'Dry run complete; no files were uploaded.'
} elseif ($failures -gt 0) {
    Write-Error "$failures file upload(s) failed." -ErrorAction Continue
    exit 1
} else {
    Write-Output 'All selected FTP destinations received the published output.'
}
