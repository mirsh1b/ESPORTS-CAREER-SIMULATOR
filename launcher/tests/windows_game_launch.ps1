param([Parameter(Mandatory=$true)][string]$Launcher)
$ErrorActionPreference = 'Stop'
$env:NR_LAUNCHER_TEST = '1'
$source = (Resolve-Path $Launcher).Path
# Use an actual published, Windows-smoke-tested build, not a fake process driver.
$fixture = Join-Path $env:RUNNER_TEMP ('NR real game launch ' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $fixture | Out-Null
$tag = gh api "repos/$env:GH_REPO/releases/latest" --jq .tag_name
if ($LASTEXITCODE -ne 0 -or $tag -notmatch '^nr-game-[a-f0-9]{40}$') { throw 'No stable game release' }
gh release download $tag --repo $env:GH_REPO --pattern manifest.json --pattern NextRound.exe --dir $fixture
if ($LASTEXITCODE -ne 0) { throw 'Game download failed' }
$m = Get-Content (Join-Path $fixture 'manifest.json') -Raw | ConvertFrom-Json
if ($m.channel -ne 'windows-smoke-tested' -or $tag -ne "nr-game-$($m.commit)") { throw 'Invalid standalone manifest' }
$exe = Join-Path $fixture 'NextRound.exe'
if ((Get-FileHash $exe -Algorithm SHA256).Hash.ToLowerInvariant() -ne $m.files.'NextRound.exe'.sha256) { throw 'Wrong downloaded EXE' }
# All launcher receipts, game data and process logs below belong only to
# this fresh fixture, including on a persistent Windows runner.
$env:APPDATA = Join-Path $fixture 'Roaming'
$data = Join-Path $env:APPDATA 'Godot/app_userdata/NEXT ROUND Launcher'
$version = Join-Path $data "versions/$($m.commit)"
New-Item -ItemType Directory -Force $version | Out-Null
Copy-Item $exe (Join-Path $version 'NextRound.exe') -Force
# Deliberately omit the redundant external pack.
Remove-Item (Join-Path $version 'NextRound.pck') -ErrorAction SilentlyContinue
Copy-Item (Join-Path $fixture 'manifest.json') (Join-Path $data 'current.json') -Force
$log = Join-Path $data 'game-startup.log'
Remove-Item $log -ErrorAction SilentlyContinue
# Control: verify this exact release can reach the menu when started directly.
$controlLog = Join-Path $fixture 'direct-game.log'
$control = Start-Process -FilePath $exe -ArgumentList @('--headless','--max-fps','60','--quit-after','300','--log-file',('"' + $controlLog + '"')) -WorkingDirectory $fixture -PassThru
if (!$control.WaitForExit(60000)) { $control.Kill(); throw 'Direct control game timed out' }
if ($control.ExitCode -ne 0 -or !(Test-Path $controlLog) -or !(Select-String -Path $controlLog -Pattern 'MENU READY:' -Quiet)) { throw 'Direct game control failed' }
Write-Host 'PASS: direct Windows control reached MENU READY'
# Run from a different working directory; the install must be anchored to the
# launcher executable, including spaces in its parent path.
$portableLauncher = Join-Path $fixture 'NextRoundLauncher.exe'
Copy-Item $source $portableLauncher -Force
# This integration script receives a separate non-published fixture export
# with a synthetic embedded verifier. No external credential file is used.
$portableRoot = Join-Path $fixture 'From FACEIT to Legend'
$oldPortableRoot = Join-Path $fixture 'NextRound'
if ((Test-Path $oldPortableRoot) -and !(Test-Path (Join-Path $portableRoot 'current.json'))) { $portableRoot = $oldPortableRoot }
$installedName = if ($m.brand_assets -eq $true -and $portableRoot -ne $oldPortableRoot) { 'From-FACEIT-to-Legend.exe' } else { 'NextRound.exe' }
$installedExe = Join-Path $portableRoot "$($m.commit)/$installedName"
$legacyInstalledExe = Join-Path $portableRoot "$($m.commit)/NextRound.exe"
if (!(Test-Path $installedExe) -and (Test-Path $legacyInstalledExe)) { $installedExe = $legacyInstalledExe }
# Model the pre-retention cache in this fresh portable installation. No
# extra game download: tiny inert bytes and their exact test receipts.
$utf8 = [Text.UTF8Encoding]::new($false)
$cacheProofs = @{}
function Make-CachePair([string]$key,[string]$baseName='NextRound') {
    $dir = Join-Path $portableRoot ($key * 40)
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $proof = ''
    foreach ($ext in 'exe','pck') {
        $path = Join-Path $dir "$baseName.$ext"
        [IO.File]::WriteAllText($path,"fixture-$ext",$utf8)
        $proof += (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $cacheProofs[($key * 40)] = $proof
    return $dir
}
$old = Make-CachePair 'a'
$backup = @{ commit=('a' * 40); stable_number=1; channel='windows-smoke-tested'; files=@{
    'NextRound.exe'=@{size=11;sha256=$cacheProofs[('a' * 40)].Substring(0,64)}
    'NextRound.pck'=@{size=11;sha256=$cacheProofs[('a' * 40)].Substring(64)}
}}
$cacheProofs.Remove(('a' * 40))
$backupPath = Join-Path $portableRoot 'current.bak'
[IO.File]::WriteAllText($backupPath,($backup | ConvertTo-Json -Depth 6 -Compress),$utf8)
$backupHash = (Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash
$custom = Make-CachePair 'b'
[IO.File]::WriteAllText((Join-Path $custom 'save.json'),'not a launcher file',$utf8)
$different = Make-CachePair 'c'
[IO.File]::WriteAllText((Join-Path $different 'NextRound.pck'),'changed',$utf8)
$unowned = Make-CachePair 'd'
$cacheProofs.Remove(('d' * 40))
$linked = Make-CachePair 'e'
New-Item -ItemType HardLink -Path (Join-Path $fixture 'linked.bin') -Target (Join-Path $linked 'NextRound.exe') | Out-Null
$busyDir = Make-CachePair '1'
$outside = Make-CachePair '2'
$junction = Join-Path $portableRoot ('3' * 40)
Move-Item -LiteralPath $outside -Destination (Join-Path $fixture 'outside')
New-Item -ItemType Junction -Path $junction -Target (Join-Path $fixture 'outside') | Out-Null
$cacheProofs[('3' * 40)] = $cacheProofs[('2' * 40)]
$oldBranded = Make-CachePair 'f' 'From-FACEIT-to-Legend'
[IO.File]::WriteAllText((Join-Path $data 'settings.json'),(@{verified_game_pairs_v1=$cacheProofs} | ConvertTo-Json -Depth 5 -Compress),$utf8)
$launcherLog = Join-Path $fixture "launcher-start.log"
$diagnostic = Join-Path $data 'downloads.log'
# The runner is disposable. Remove ONLY prior diagnostic files to prevent a
# successful direct control or earlier test from satisfying the real launch.
$health = Join-Path $env:APPDATA 'Godot/app_userdata/NEXT ROUND/logs/startup-health.txt'
$currentHealth = Join-Path $env:APPDATA 'Godot/app_userdata/From FACEIT to Legend/logs/startup-health.txt'
$sessions = Join-Path $data 'launch_sessions'
Remove-Item $health,$currentHealth,$diagnostic -ErrorAction SilentlyContinue
# Do not delete other native sessions, especially on local runners.
$previousSessions = @{}
Get-ChildItem -LiteralPath $sessions -Filter '*.started' -File -ErrorAction SilentlyContinue | ForEach-Object { $previousSessions[$_.FullName] = $true }
function Read-SharedText([string]$path) {
    if (![IO.File]::Exists($path)) { return '' }
    try {
        $stream = [IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        try {
            $reader = [IO.StreamReader]::new($stream,[Text.Encoding]::UTF8)
            try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
        } finally { $stream.Dispose() }
    } catch { return '' }
}
function Read-SessionRecord([string]$path) {
    $raw = Read-SharedText $path
    if (!$raw) { return $null }
    try { return ($raw | ConvertFrom-Json -ErrorAction Stop) } catch { return $null }
}
function Find-ReadySession {
    foreach ($started in @(Get-ChildItem -LiteralPath $sessions -Filter '*.started' -File -ErrorAction SilentlyContinue)) {
        if ($previousSessions.ContainsKey($started.FullName) -or $started.LastWriteTimeUtc -lt $launchTime) { continue }
        $prefix = $started.FullName.Substring(0,$started.FullName.Length - '.started'.Length)
        $startRecord = Read-SessionRecord $started.FullName
        $readyRecord = Read-SessionRecord "$prefix.ready"
        if (!$startRecord -or !$readyRecord -or [int]$startRecord.pid -le 0 -or [int]$startRecord.pid -ne [int]$readyRecord.pid) { continue }
        $gamePid = [int]$startRecord.pid
        $process = Get-Process -Id $gamePid -ErrorAction SilentlyContinue
        if (!$process -or $process.HasExited -or $process.Path -ne $installedExe) { continue }
        $report = Read-SharedText "$prefix.health"
        $stdout = Read-SharedText "$prefix.stdout"
        $pidMatches = $report -match ("(?m)^PID: " + $gamePid + "\r?$")
        $reportReady = $pidMatches -and $report -match '(?m)^Stage: Menu ready\r?$'
        $outputReady = $stdout -match '(?m)^MENU READY:'
        $engineReady = (Test-Path -LiteralPath $log) -and ((Get-Item -LiteralPath $log).LastWriteTimeUtc -ge $launchTime) -and ((Read-SharedText $log) -match '(?m)^MENU READY:')
        if ($reportReady -or $outputReady -or $engineReady) {
            return @{ prefix=$prefix; pid=$gamePid; report=$report; stdout=$stdout }
        }
    }
    return $null
}
$busyHandle = [IO.File]::Open((Join-Path $busyDir 'NextRound.pck'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
$launchTime = [DateTime]::UtcNow
$env:NR_LAUNCHER_LOGIN_PASSWORD = 'launcher-ci-fixture-only'
$p = Start-Process -FilePath $portableLauncher -ArgumentList @('--headless','--log-file',('"' + $launcherLog + '"'),'--','--play-installed') -WorkingDirectory $env:RUNNER_TEMP -PassThru
Remove-Item Env:NR_LAUNCHER_LOGIN_PASSWORD -ErrorAction SilentlyContinue
try {
    $ready = $false
    $session = $null
    for ($i=0; $i -lt 180; $i++) {
        if ($p.HasExited) { throw "Launcher exited unexpectedly: $($p.ExitCode)" }
        # Require the launcher to recognize readiness, backed by an independent
        # game-originated record (engine log OR its explicit startup-health report).
        $tracked = (Read-SharedText $diagnostic).Contains('Запуск: MENU READY')
        $session = Find-ReadySession
        if ($tracked -and $session) { $ready=$true; break }
        Start-Sleep -Milliseconds 500
    }
    if ($session) {
        $session.stdout | Tee-Object -FilePath launcher-game-startup.log
        $session.report | Tee-Object -FilePath launcher-game-health.log
        Write-Host "Verified native session PID $($session.pid) at $($session.prefix)"
    } elseif (Test-Path $log) { Get-Content $log | Tee-Object -FilePath launcher-game-startup.log }
    if (!$session -and (Test-Path $health)) { Get-Content $health | Tee-Object -FilePath launcher-game-health.log }
    if (!$ready) {
        if (Test-Path $launcherLog) { Get-Content $launcherLog }
        if (Test-Path (Join-Path $data 'downloads.log')) { Get-Content -Encoding UTF8 (Join-Path $data 'downloads.log') -Tail 30 }
        Write-Host "Expected portable game: $installedExe; exists: $(Test-Path $installedExe)"
        Get-CimInstance Win32_Process -Filter "Name='$installedName' OR Name='NextRound.exe'" | Select-Object ProcessId,ExecutablePath,CommandLine | Format-List
        $defaultLog = Join-Path $env:APPDATA "Godot/app_userdata/NEXT ROUND/logs/godot.log"
        if (Test-Path $defaultLog) { Get-Content $defaultLog -Tail 80 }
        if (Test-Path $health) { Get-Content $health | Tee-Object -FilePath launcher-game-health.log }
        Get-ChildItem (Join-Path $data 'launch_sessions') -File -ErrorAction SilentlyContinue | ForEach-Object {
            Write-Host "Native session $($_.Name)"
            Get-Content $_.FullName -Tail 60 -ErrorAction SilentlyContinue
        }
        throw 'Installed game never reached MENU READY through launcher'
    }
    if ((Test-Path $log) -and (Select-String -Path $log -Pattern 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script')) { throw 'Game startup error' }
    if ((Test-Path $health) -and (Select-String -Path $health -Pattern 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script')) { throw 'Game startup health error' }
    $errorPattern = 'SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script'
    if ($session.report -match $errorPattern -or $session.stdout -match $errorPattern -or (Read-SharedText "$($session.prefix).stderr") -match $errorPattern) { throw 'Native session startup error' }
    $child = Get-Process -Id $session.pid -ErrorAction SilentlyContinue
    if (!$child -or $child.HasExited -or $child.Path -ne $installedExe) { throw 'Game process not running from portable path' }
    # The launcher must track the actual lifecycle, not merely have produced a PID.
    $diagnostic = Join-Path $data 'downloads.log'
    $tracked = $false
    for ($i=0; $i -lt 40; $i++) {
        if ((Test-Path $diagnostic) -and (Select-String -Encoding UTF8 -Path $diagnostic -Pattern 'Запуск: MENU READY' -Quiet)) { $tracked=$true; break }
        Start-Sleep -Milliseconds 500
    }
    if (!$tracked) { throw 'Launcher did not recognize MENU READY; process tracking is broken' }
    if (!(Select-String -Encoding UTF8 -Path $diagnostic -Pattern 'Windows создала игру PID' -Quiet)) { throw 'No native game PID acknowledgement' }
    if (!(Test-Path (Join-Path $portableRoot 'current.json'))) { throw 'Portable manifest absent' }
    if (!(Test-Path (Join-Path $version 'NextRound.exe'))) { throw 'Legacy install unexpectedly deleted' }
    if ((Get-FileHash $installedExe -Algorithm SHA256).Hash.ToLowerInvariant() -ne $m.files.'NextRound.exe'.sha256) { throw 'Portable EXE hash mismatch' }
    for ($i=0; $i -lt 80 -and ((Test-Path -LiteralPath $old) -or (Test-Path -LiteralPath $oldBranded)); $i++) {
        Start-Sleep -Milliseconds 250
    }
    if ((Test-Path -LiteralPath $old) -or (Test-Path -LiteralPath $oldBranded)) { throw 'Authenticated launcher did not retire both obsolete verified pairs' }
    foreach ($kept in $custom,$different,$unowned,$linked,$busyDir,$junction) {
        foreach ($ext in 'exe','pck') {
            if (!(Test-Path -LiteralPath (Join-Path $kept "NextRound.$ext"))) { throw "Cache sweep changed protected entry: $kept" }
        }
    }
    if (!(Test-Path -LiteralPath (Join-Path $custom 'save.json'))) { throw 'Unowned contents changed' }
    if ((Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash -ne $backupHash) { throw 'Rollback pointer changed' }
    Write-Host "PASS: verified old EXE/PCK pairs reclaimed; locked, altered, unknown, hardlinked, junction and save-bearing entries preserved"
    # Close only this disposable test game and verify that the supervisor reports exit.
    $child | Stop-Process -Force
    if (!$child.WaitForExit(10000)) { throw 'Game process did not exit' }
    $ended = $false
    for ($i=0; $i -lt 40; $i++) {
        if (Select-String -Encoding UTF8 -Path $diagnostic -Pattern 'Windows завершила игру' -Quiet) { $ended=$true; break }
        Start-Sleep -Milliseconds 500
    }
    Get-Content -Encoding UTF8 $diagnostic -Tail 30
    if (!$ended) { throw 'Launcher failed to observe actual game exit' }
    Write-Host "PASS: real exported launcher started installed Windows game to MENU READY without external PCK or game download"
    Write-Host "PASS: registered native supervisor tracked startup and actual game exit"
} finally {
    $busyHandle.Dispose()
    if (!$p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $installedExe } | Stop-Process -Force -ErrorAction SilentlyContinue
}
