extends RefCounted
const Practice = preload("res://practice_handoff.gd")
const U = preload("res://updater.gd")
# Godot's Windows process map only tracks children created by OS.create_process.
# Keep a native PowerShell supervisor alive until its exact game process exits.
# Never use the unregistered game's PID with OS.is_process_running().
static func literal(value: String) -> String:
	return "'"+value.replace("'","''")+"'"

static func command(path: String,log_path: String,standalone: bool,headless: bool,session: String,practice_pid: int=0,compatibility: bool=false,pack_path: String="") -> String:
	# Native Windows paths also avoid ambiguity in Win32 argument parsing.
	var native_path := path.replace("/", "\\")
	var native_log := log_path.replace("/", "\\")
	var args := '--log-file "'+native_log+'"'
	if not standalone:
		var pack := pack_path if not pack_path.is_empty() else path.get_basename()+".pck"
		args+=' --main-pack "'+pack.replace("/", "\\")+'"'
	if headless: args+=" --headless --max-fps 60"
	elif compatibility: args+=" --rendering-method gl_compatibility --rendering-driver opengl3"
	var prefix := "$ErrorActionPreference='Stop'; $state="+literal(session+".started")+"; $end="+literal(session+".ended")+"; $cancel="+literal(session+".cancel")+"; $reply="+literal(session+".reply")+"; $log="+literal(native_log)+"; $readyFile="+literal(session+".ready")+"; $health="+literal(session+".health")+"; $stdout="+literal(session+".stdout")+"; $stderr="+literal(session+".stderr")+"; $headless="+("$true" if headless else "$false")+"; "
	# Explicit per-child mode. Never inherit auto-CUDA in the CPU selection.
	prefix += "$env:NR_CUDA_MODE="+literal("off")+"; "
	var offer: bool = practice_pid>0 and not headless
	prefix += "$env:FTL_DM_ONCE=$null; "
	var script := """
function Record($file,$value) {
    try { [IO.File]::WriteAllText($file,($value | ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false)) } catch {}
}
# Read a live file even while Godot has it open; never confuse a stale report
# from a previous launch with readiness of this exact native process.
function ReadText($file) {
    if (-not [IO.File]::Exists($file)) { return '' }
    try {
        $fs=[IO.File]::Open($file,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
        try { $reader=[IO.StreamReader]::new($fs); try { return $reader.ReadToEnd() } finally { $reader.Dispose() } } finally { $fs.Dispose() }
    } catch { return '' }
}
function FreshText($file,$since) {
    if ([IO.File]::Exists($file) -and [IO.File]::GetLastWriteTimeUtc($file) -ge $since) { return (ReadText $file) }
    return ''
}
try {
    $exe=%s
    $working=%s
    $arguments=%s
    $processName=[IO.Path]::GetFileNameWithoutExtension($exe)
    $legacyHealth=Join-Path $env:APPDATA 'Godot/app_userdata/NEXT ROUND/logs/startup-health.txt'
    $currentHealth=Join-Path $env:APPDATA 'Godot/app_userdata/From FACEIT to Legend/logs/startup-health.txt'
    # Startup overlaps the launcher hash pass. EOF, an invalid file, or
    # closing the launcher before approval must never start the game.
    if ([Console]::ReadLine() -cne 'verified') { exit 1 }
    $exclusive=@(Get-Process -Name $processName -ErrorAction SilentlyContinue).Count -eq 0
    $env:NR_GAME_STARTUP_REPORT=$health
    $since=[DateTime]::UtcNow
    $params=@{FilePath=$exe;WorkingDirectory=$working;ArgumentList=$arguments;PassThru=$true}
    if ($headless) {
        # The direct Windows control uses a normal headless launch. Redirect
        # inherited hidden-console handles to real files for diagnosis.
        $params.RedirectStandardOutput=$stdout
        $params.RedirectStandardError=$stderr
    } else { $params.WindowStyle='Normal' }
    %s
    $p=Start-Process @params
    Record $state @{pid=$p.Id}
    %s
    $cancelled=$false
    $isReady=$false
    $startup=[Diagnostics.Stopwatch]::StartNew()
    $nextFallback=0
    while (-not $p.HasExited) {
        %s
        if (-not $isReady) {
            $source=''
            $report=ReadText $health
            if ($report.Contains("PID: $($p.Id)" + [char]10) -and $report.Contains('Stage: Menu ready')) { $source='session-health' }
            elseif ($startup.ElapsedMilliseconds -ge $nextFallback) {
                $nextFallback=$startup.ElapsedMilliseconds+250
                if ((FreshText $stdout $since).Contains('MENU READY:')) { $source='stdout' }
                elseif ($exclusive) {
                    if ((FreshText $log $since).Contains('MENU READY:')) { $source='game-log' }
                    elseif ((FreshText $currentHealth $since).Contains('Stage: Menu ready')) { $source='current-health' }
                    elseif ((FreshText $legacyHealth $since).Contains('Stage: Menu ready')) { $source='legacy-health' }
                    if ($source) {
                        $active=@(Get-Process -Name $processName -ErrorAction SilentlyContinue)
                        if ($active.Count -ne 1 -or $active[0].Id -ne $p.Id) { $source='' }
                    }
                }
            }
            if ($source) { $isReady=$true; Record $readyFile @{pid=$p.Id;source=$source} }
        }
        if ([IO.File]::Exists($cancel)) {
            Remove-Item -LiteralPath $cancel -ErrorAction SilentlyContinue
            try {
                if ($isReady -or (ReadText $health).Contains('Stage: Menu ready') -or (FreshText $stdout $since).Contains('MENU READY:') -or (FreshText $log $since).Contains('MENU READY:')) { Record $reply @{ready=$true} }
                else { $p.Kill(); $p.WaitForExit(); $cancelled=$true; break }
            } catch { Record $reply @{error=$_.Exception.Message} }
        }
        $wait=if ($isReady -or $startup.ElapsedMilliseconds -gt 15000) { 250 } else { 60 }
        if ($p.WaitForExit($wait)) { break }
        $p.Refresh()
    }
    $p.WaitForExit()
    Record $end @{code=$p.ExitCode;cancelled=$cancelled}
    exit 0
} catch {
    Record $end @{error=$_.Exception.Message;cancelled=$false}
    exit 1
}
"""
	return prefix + (script % [literal(native_path),literal(native_path.get_base_dir().replace("/", "\\")),literal(args),
		Practice.prepare(practice_pid) if offer else "",Practice.ISSUE if offer else "",Practice.RETIRE if offer else ""])

static func _prepare(paths: Dictionary,log_path: String,headless: bool,session: String,practice_pid: int,compatibility: bool) -> Dictionary:
	var shell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(shell): return {}
	if DirAccess.make_dir_recursive_absolute(session.get_base_dir())!=OK: return {}
	var probe := FileAccess.open(session+".probe",FileAccess.WRITE)
	if probe==null: return {}
	probe.close()
	DirAccess.remove_absolute(session+".probe")
	var path: String=paths["NextRound.exe"]
	var pack: String=paths.get("NextRound.pck","")
	var encoded := Marshalls.raw_to_base64(command(path,log_path,pack.is_empty(),headless,session,practice_pid,compatibility,pack).to_utf16_buffer())
	# A long native path must not make an otherwise valid launch fail.
	if practice_pid>0 and encoded.length()>30000:
		encoded=Marshalls.raw_to_base64(command(path,log_path,pack.is_empty(),headless,session,0,compatibility,pack).to_utf16_buffer())
	return OS.execute_with_pipe(shell,PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-EncodedCommand",encoded]),false)

# Worker only. The supervisor can load PowerShell in parallel with SHA-256,
# but it cannot create a child until the main thread approves this exact path.
static func prepare_launch(manifest: Dictionary, log_path: String, headless: bool, session: String, practice_pid: int, compatibility: bool) -> Dictionary:
	var paths := U.launch_paths(manifest)
	if paths.is_empty(): return {"verdict":"missing"}
	var process := {} if session.is_empty() else _prepare(paths,log_path,headless,session,practice_pid,compatibility)
	if not U.launch_hashes_match(manifest,paths):
		discard(process)
		return {"verdict":"corrupt"}
	return {"verdict":"ok","path":paths["NextRound.exe"],"process":process}

static func discard(process: Dictionary) -> void:
	var pid := int(process.get("pid",-1))
	if pid>0 and OS.is_process_running(pid): OS.kill(pid)

static func start(process: Dictionary) -> int:
	var pid := int(process.get("pid",-1))
	var pipe: FileAccess = process.get("stdio")
	if pid<=0 or pipe==null or not OS.is_process_running(pid) or not pipe.store_line("verified"):
		discard(process)
		return -1
	return pid

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path))!=OK: return {}
	return json.data if json.data is Dictionary else {}

static func cancel(session: String) -> int:
	DirAccess.remove_absolute(session+".reply")
	var file := FileAccess.open(session+".cancel",FileAccess.WRITE)
	if file==null: return FileAccess.get_open_error()
	file.store_string("cancel")
	file.flush()
	return file.get_error()

static func cleanup(session: String) -> void:
	if session.is_empty(): return
	for suffix in [".started",".ended",".cancel",".reply",".probe",".ready",".health",".stdout",".stderr"]:
		DirAccess.remove_absolute(session+suffix)
