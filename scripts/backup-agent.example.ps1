# Example: daily backup of the agent's Docker volume, sanitized from the script this homelab runs.
#
# Pauses the agent briefly, archives the volume, reads the archive back, then encrypts a copy with
# age and sends it to a NAS. Old backups are removed only after a new one has been verified.
#
# Archives contain secrets. Keep the local folder private.
# The recipient is a PUBLIC key: it can encrypt but not decrypt. Keep the private key off this machine.
#
# Exit codes: 0 = all good, 1 = local backup failed, 2 = local backup good but a NAS step failed.
# -RetentionDryRun lists what would be deleted, without backing up or deleting.
#Requires -Version 7
param(
    [Parameter(Mandatory)][string]$BackupFolder,   # local folder for archives
    [Parameter(Mandatory)][string]$ComposeFile,    # copied next to each archive
    [Parameter(Mandatory)][string]$NasHost,        # NAS name, checked on the SMB port
    [Parameter(Mandatory)][string]$NasFolder,      # for example \\<nas>\<backup-share>
    [Parameter(Mandatory)][string]$Recipient,      # age public key
    [string]$Volume    = 'hermes-data',
    [string]$Container = 'hermes',
    [string]$Image     = 'nousresearch/hermes-agent:stable',
    [string]$AgeExe    = 'age',
    [int]$KeepDays     = 30,
    [switch]$RetentionDryRun
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$docker = 'docker'
$dockerWaitSeconds = 600
$nasWaitSeconds = 60

New-Item -ItemType Directory -Force $BackupFolder | Out-Null
$log   = Join-Path $BackupFolder 'backup.log'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$name  = "hermes-data-$stamp.tar.gz"
$paused = $false
$code = 0

function Write-Log($message) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $message"
    Add-Content $log $line
    $line
}

# Returns files in backup sets older than $Days. Age comes from the timestamp in the file name.
# Files with any other name are ignored, and the newest archive's set is never returned.
function Get-ExpiredBackup([string]$Folder, [int]$Days, [datetime]$Now = (Get-Date)) {
    $pattern = '^(?:hermes-data-(\d{8}-\d{6})\.tar\.gz(?:\.sha256|\.age)?|docker-compose-(\d{8}-\d{6})\.yml)$'
    $files = foreach ($f in Get-ChildItem -LiteralPath $Folder -File) {
        if ($f.Name -match $pattern) {
            $s = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
            $when = [datetime]::MinValue
            if ([datetime]::TryParseExact($s, 'yyyyMMdd-HHmmss', [cultureinfo]::InvariantCulture, 'None', [ref]$when)) {
                [pscustomobject]@{ File = $f; Stamp = $s; When = $when }
            }
        }
    }
    $newest = $files | Where-Object { $_.File.Name -match '\.tar\.gz(\.age)?$' } | Sort-Object Stamp | Select-Object -Last 1
    if (-not $newest) { return }
    $files | Where-Object { $_.Stamp -ne $newest.Stamp -and $_.When -lt $Now.AddDays(-$Days) } |
        Sort-Object Stamp | ForEach-Object { $_.File }
}

# After a reboot a missed backup can start before Docker is ready, so give it time.
function Wait-Docker([string]$Exe, [int]$Seconds, [int]$PollSeconds = 10) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $waited = $false
    while ($true) {
        & $Exe info --format '{{.ServerVersion}}' *> $null
        if ($LASTEXITCODE -eq 0) {
            if ($waited) { $null = Write-Log "Docker was ready after $([int]$clock.Elapsed.TotalSeconds)s." }
            return
        }
        if ($clock.Elapsed.TotalSeconds -ge $Seconds) { throw "Docker was not ready after $([int]$clock.Elapsed.TotalSeconds)s." }
        if (-not $waited) { $null = Write-Log "Docker is not ready. Waiting up to ${Seconds}s."; $waited = $true }
        Start-Sleep $PollSeconds
    }
}

# Encrypts one archive and copies it to the NAS. Throws on any problem. Only ever removes its own temporary files.
function Copy-EncryptedToNas([string]$Archive, [string]$Server, [string]$Folder, [string]$Exe, [string]$Key, [int]$WaitSeconds) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ($true) {
        $tcp = [Net.Sockets.TcpClient]::new()
        try { $up = $tcp.ConnectAsync($Server, 445).Wait(5000) } catch { $up = $false } finally { $tcp.Dispose() }
        if ($up) { break }
        if ($clock.Elapsed.TotalSeconds -ge $WaitSeconds) { throw "NAS $Server was not reachable after $([int]$clock.Elapsed.TotalSeconds)s." }
        Start-Sleep 5
    }
    $leaf    = "$(Split-Path $Archive -Leaf).age"
    $local   = "$Archive.age.partial"
    $partial = Join-Path $Folder "$leaf.partial"
    $final   = Join-Path $Folder $leaf
    $started = $false
    try {
        $output = & $Exe -r $Key -o $local $Archive 2>&1
        if ($LASTEXITCODE -ne 0) { throw "age failed with exit code ${LASTEXITCODE}: $output" }
        $hash = (Get-FileHash -LiteralPath $local).Hash
        if ([IO.File]::Exists($final)) { throw "$leaf already exists on the NAS." }
        $started = $true
        [IO.File]::Copy($local, $partial, $false)
        if ((Get-FileHash -LiteralPath $partial).Hash -ne $hash) { throw 'The NAS copy does not match the encrypted file.' }
        [IO.File]::Move($partial, $final)
        $started = $false
        [pscustomobject]@{ Name = $leaf; Size = ([IO.FileInfo]$final).Length; Hash = $hash.ToLower() }
    }
    finally {
        if ([IO.File]::Exists($local)) { [IO.File]::Delete($local) }
        if ($started) { try { [IO.File]::Delete($partial) } catch { } }
    }
}

if ($RetentionDryRun) {
    $expired = @(Get-ExpiredBackup $BackupFolder $KeepDays)
    "DRY RUN: $($expired.Count) file(s) older than $KeepDays days would be deleted from $BackupFolder"
    $expired | ForEach-Object { "  $($_.Name)" }
    try {
        $expired = @(Get-ExpiredBackup $NasFolder $KeepDays)
        "DRY RUN: $($expired.Count) file(s) older than $KeepDays days would be deleted from $NasFolder"
        $expired | ForEach-Object { "  $($_.Name)" }
    }
    catch { "DRY RUN: could not read ${NasFolder}: $($_.Exception.Message)"; exit 2 }
    exit 0
}

try {
    Wait-Docker $docker $dockerWaitSeconds
    # Check first: mounting a missing volume would silently create an empty one.
    & $docker volume inspect $Volume *> $null
    if ($LASTEXITCODE -ne 0) { throw "Volume $Volume was not found." }

    $state = & $docker inspect $Container --format '{{.State.Status}}' 2>$null
    $timer = [Diagnostics.Stopwatch]::StartNew()
    try {
        if ($state -eq 'running') {
            & $docker pause $Container *> $null
            if ($LASTEXITCODE -ne 0) { throw 'Could not pause the agent.' }
            $paused = $true
        }
        $output = & $docker run --rm --pull never --network none --user 0 --entrypoint tar `
            -v "${Volume}:/src:ro" -v "${BackupFolder}:/backup" $Image `
            -C /src --numeric-owner -cpzf "/backup/$name.partial" . 2>&1
        $tarCode = $LASTEXITCODE
    }
    finally {
        if ($paused) {
            & $docker unpause $Container *> $null
            if ($LASTEXITCODE -ne 0) { Write-Log "ERROR could not resume the agent. Run: docker unpause $Container" ; $code = 1 }
        }
    }
    $pauseSeconds = [math]::Round($timer.Elapsed.TotalSeconds, 1)
    if ($tarCode -ne 0) { throw "tar failed with exit code ${tarCode}: $output" }

    # Read the whole archive back before calling it a good backup.
    $entries = & $docker run --rm --pull never --network none --user 0 --entrypoint tar `
        -v "${BackupFolder}:/backup:ro" $Image -tzf "/backup/$name.partial"
    if ($LASTEXITCODE -ne 0) { throw 'The archive could not be read back.' }
    foreach ($required in './config.yaml', './auth.json', './state.db') {
        if ($entries -notcontains $required) { throw "The archive is missing $required." }
    }

    Rename-Item (Join-Path $BackupFolder "$name.partial") $name
    Copy-Item $ComposeFile (Join-Path $BackupFolder "docker-compose-$stamp.yml")
    $file = Get-Item (Join-Path $BackupFolder $name)
    $hash = (Get-FileHash $file.FullName).Hash.ToLower()
    Set-Content (Join-Path $BackupFolder "$name.sha256") "$hash  $name"
    Write-Log ("OK {0} {1:N1} MB, {2} entries, paused {3}s, sha256 {4}" -f $name, ($file.Length / 1MB), $entries.Count, $pauseSeconds, $hash)

    # Second copy. Has its own error handling so a NAS or age problem cannot fail the local backup.
    $nasFailed = $false
    try {
        $copy = Copy-EncryptedToNas $file.FullName $NasHost $NasFolder $AgeExe $Recipient $nasWaitSeconds
        Write-Log ("NAS OK {0} {1:N1} MB, sha256 {2}" -f $copy.Name, ($copy.Size / 1MB), $copy.Hash)
    }
    catch {
        $nasFailed = $true
        Write-Log "NAS FAILED $(($_.Exception.GetBaseException()).Message) The local backup is good and was kept."
    }

    # Reached only after a verified NAS copy.
    if (-not $nasFailed) {
        try {
            foreach ($old in @(Get-ExpiredBackup $NasFolder $KeepDays)) {
                Remove-Item -LiteralPath $old.FullName
                Write-Log "NAS DELETED $($old.Name) (older than $KeepDays days)"
            }
        }
        catch {
            $nasFailed = $true
            Write-Log "NAS RETENTION FAILED $($_.Exception.Message) The new NAS copy is good."
        }
    }

    # Reached only after a verified backup.
    if ($code -eq 0) {
        foreach ($old in @(Get-ExpiredBackup $BackupFolder $KeepDays)) {
            Remove-Item -LiteralPath $old.FullName
            Write-Log "DELETED $($old.Name) (older than $KeepDays days)"
        }
    }
    if ($nasFailed -and $code -eq 0) { $code = 2 }
}
catch {
    Write-Log "FAILED $($_.Exception.Message)"
    $code = 1
}
exit $code
