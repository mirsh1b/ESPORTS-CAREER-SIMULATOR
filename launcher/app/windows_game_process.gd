extends RefCounted
const Practice = preload("res://practice_handoff.gd")
const Worker = preload("res://windows_worker.gd")
const U = preload("res://updater.gd")
# Godot's Windows process map only tracks children created by OS.create_process.
# Keep a supervisor alive until its exact game process exits.
# Never use the unregistered game's PID with OS.is_process_running().
# Static source only. A warm supervisor knows no installation, account,
# command line or launch options. Its first stdin message is data, never code.
static func supervisor_script() -> String:
	var script := """
$ErrorActionPreference='Stop'
$env:NR_CUDA_MODE='off'
$env:FTL_DM_ONCE=$null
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
    # Initialize the provider while the launcher is painting the home page.
    # No file is opened before the authenticated request arrives.
    $sha=$null
    try { $sha=[Security.Cryptography.SHA256Cng]::new() } catch {}
    $request=[Console]::ReadLine()
    if (!$request) { exit 1 }
    $job=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($request)) | ConvertFrom-Json
    $exe=$job.exe
    $working=[IO.Path]::GetDirectoryName($exe)
    $log=$job.log
    $arguments=$job.arguments
    $headless=$job.headless
    $env:ECS_APARTMENTS=if ($job.apartments) { '1' } else { '0' }
    $state=$job.session+'.started'
    $end=$job.session+'.ended'
    $cancel=$job.session+'.cancel'
    $reply=$job.session+'.reply'
    $readyFile=$job.session+'.ready'
    $health=$job.session+'.health'
    $stdout=$job.session+'.stdout'
    $stderr=$job.session+'.stderr'
    # Report the full SHA-256 of every launch input to the launcher. Keep
    # read-only sharing until process creation, including the approval wait.
    $files=@()
    $digests=@()
    try {
        if ($null -eq $sha) { throw 'portable' }
        try {
            # Avoid a managed/native transition for every tiny stream read.
            $buffer=[byte[]]::new(1048576)
            foreach ($path in @($exe,$job.pack)) {
                if (!$path) { continue }
                $stream=[IO.FileStream]::new($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read,65536,[IO.FileOptions]::SequentialScan)
                $files+=$stream
                $sha.Initialize()
                while (($count=$stream.Read($buffer,0,$buffer.Length)) -gt 0) {
                    $null=$sha.TransformBlock($buffer,0,$count,$null,0)
                }
                $null=$sha.TransformFinalBlock($buffer,0,0)
                $digests+=[BitConverter]::ToString($sha.Hash).Replace('-','').ToLowerInvariant()
            }
        } finally { $sha.Dispose() }
        [Console]::WriteLine('sha256|'+($digests -join '|'))
    } catch { [Console]::WriteLine('portable') }
    $approval=[Console]::ReadLine()
    if ($approval -ceq 'verified-continue') { $arguments+=' -- --ecs-continue-last' }
    elseif ($approval -cne 'verified') { exit 1 }
    $processName=[IO.Path]::GetFileNameWithoutExtension($exe)
    $legacyHealth=[IO.Path]::Combine($env:APPDATA,'Godot/app_userdata/NEXT ROUND/logs/startup-health.txt')
    $currentHealth=[IO.Path]::Combine($env:APPDATA,'Godot/app_userdata/From FACEIT to Legend/logs/startup-health.txt')
    $exclusive=[Diagnostics.Process]::GetProcessesByName($processName).Length -eq 0
    $env:NR_GAME_STARTUP_REPORT=$health
    $since=[DateTime]::UtcNow
    $params=@{FilePath=$exe;WorkingDirectory=$working;ArgumentList=$arguments;PassThru=$true}
    if ($headless) {
        # The direct Windows control uses a normal headless launch. Redirect
        # inherited hidden-console handles to real files for diagnosis.
        $params.RedirectStandardOutput=$stdout
        $params.RedirectStandardError=$stderr
    } else { $params.WindowStyle='Normal' }
    if ($job.practice -and !$headless) {
        %s
    }
    $p=Start-Process @params
    # Retain the native handle before a short-lived child exits on Windows PowerShell.
    try { $null=$p.Handle } catch {}
    foreach ($file in $files) { $file.Dispose() }
    Record $state @{pid=$p.Id}
    if ($job.practice -and !$headless) {
        %s
    }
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
                        $active=[Diagnostics.Process]::GetProcessesByName($processName)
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
        $wait=if ($isReady -or $startup.ElapsedMilliseconds -gt 15000) { 250 } elseif ($startup.ElapsedMilliseconds -lt 2000) { 20 } else { 60 }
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
	return script % [Practice.prepare(OS.get_process_id()),Practice.ISSUE,Practice.RETIRE]

static func warm(practice: bool=false) -> Dictionary:
	# Practice grants are bound to the identity of the PowerShell parent.
	if not practice:
		var worker:=Worker.start("launch")
		if not worker.is_empty():
			worker["native"]=true
			return worker
	return _powershell()

static func _powershell() -> Dictionary:
	var shell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(shell): return {}
	var encoded:=Marshalls.raw_to_base64(supervisor_script().to_utf16_buffer())
	return OS.execute_with_pipe(shell,PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-EncodedCommand",encoded]),false)

static func game_args(log_path: String,pack: String,headless: bool,compatibility: bool) -> PackedStringArray:
	var args:=PackedStringArray(["--log-file",log_path])
	if not pack.is_empty(): args.append_array(["--main-pack",pack])
	if headless: args.append_array(["--headless","--audio-driver","Dummy","--max-fps","60"])
	elif compatibility: args.append_array(["--rendering-method","gl_compatibility","--rendering-driver","opengl3"])
	return args

static func command(path: String,log_path: String,standalone: bool,headless: bool,session: String,practice_pid: int=0,compatibility: bool=false,pack_path: String="") -> Dictionary:
	var native_log:=log_path.replace("/", "\\")
	var pack:=""
	if not standalone:
		pack=(pack_path if not pack_path.is_empty() else path.get_basename()+".pck").replace("/", "\\")
	# Only the supervisors take a single Windows command line.
	var args:=game_args('"'+native_log+'"','"'+pack+'"' if not pack.is_empty() else "",headless,compatibility)
	return {"exe":path.replace("/","\\"),"pack":pack,"log":native_log,"arguments":" ".join(args),
		"headless":headless,"practice":practice_pid==OS.get_process_id() and not headless,
		"session":session,"apartments":true}

static func _check(process: Dictionary, request: Dictionary) -> String:
	var pipe: FileAccess=process.get("stdio")
	var pid:=int(process.get("pid",-1))
	if pipe==null or pid<=0 or not OS.is_process_running(pid): return ""
	if process.get("native",false):
		if request.practice: return ""
		var lines:=PackedStringArray()
		for key in ["exe","pack","arguments","session","log"]:
			var value:=str(request[key])
			lines.append("" if value.is_empty() else Marshalls.raw_to_base64(value.to_utf16_buffer()))
		lines.append("%d%d"%[int(request.headless),int(request.apartments)])
		if not pipe.store_line("\n".join(lines)): return ""
	elif not pipe.store_line(Marshalls.raw_to_base64(JSON.stringify(request).to_utf8_buffer())): return ""
	var data:=PackedByteArray()
	var until:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<until and OS.is_process_running(pid):
		var count:=pipe.get_length()
		if count>0:
			if count+data.size()>160: return ""
			data.append_array(pipe.get_buffer(count))
			if data.has(10): return data.get_string_from_ascii().strip_edges()
		OS.delay_msec(5)
	return ""

# Only the caller supplies the approved manifest. No hash is reused across
# clicks. A failed native provider falls back to the full portable check.
static func prepare_launch(manifest: Dictionary, log_path: String, headless: bool, session: String, practice_pid: int, compatibility: bool, standby: Dictionary={}) -> Dictionary:
	var paths:=U.launch_paths(manifest)
	if paths.is_empty():
		discard(standby)
		return {"verdict":"missing"}
	var process: Dictionary={}
	var reply:=""
	if not session.is_empty() and DirAccess.make_dir_recursive_absolute(session.get_base_dir())==OK:
		var probe:=FileAccess.open(session+".probe",FileAccess.WRITE)
		if probe!=null:
			probe.close()
			DirAccess.remove_absolute(session+".probe")
			process=warm(practice_pid>0) if standby.is_empty() else standby
			var pack: String=paths.get("NextRound.pck","")
			var request:=command(paths["NextRound.exe"],log_path,pack.is_empty(),headless,session,practice_pid,compatibility,pack)
			reply=_check(process,request)
			if process.get("native",false) and reply in ["","unavailable"]:
				discard(process)
				process=_powershell()
				reply=_check(process,request)
	if reply.is_empty():
		discard(standby if process.is_empty() else process)
		process={}
	var accepted:=false
	if reply in ["","portable"]:
		accepted=U.launch_hashes_match(manifest,paths)
	else:
		var expected:="sha256"
		for name in U.FILES:
			if paths.has(name): expected+="|"+str(manifest["files"][name]["sha256"])
		accepted=reply==expected
	if not accepted:
		discard(process)
		return {"verdict":"corrupt"}
	var prepared:={"verdict":"ok","path":paths["NextRound.exe"],"process":process,"locked":reply.begins_with("sha256|")}
	# No approval was sent. Only a fresh full portable hash check can reach
	# this branch. Keep the exact PCK alias checked above, even on legacy installs.
	if process.is_empty():
		prepared["fallback_args"]=game_args(log_path,paths.get("NextRound.pck",""),headless,compatibility)
	return prepared

static func discard(process: Dictionary) -> void:
	var pid := int(process.get("pid",-1))
	if pid>0 and OS.is_process_running(pid): OS.kill(pid)

static func create_tracked(path: String,args: PackedStringArray,health: String) -> int:
	# Unlike shell_open, a tracked child inherits our CPU-only environment.
	# A practice grant can only be issued by the supervisor.
	OS.unset_environment("FTL_DM_ONCE")
	OS.set_environment("NR_GAME_STARTUP_REPORT",health)
	var pid:=OS.create_process(path,args)
	OS.unset_environment("NR_GAME_STARTUP_REPORT")
	return pid

static func start(process: Dictionary,resume: bool=false) -> int:
	var pid := int(process.get("pid",-1))
	var pipe: FileAccess = process.get("stdio")
	if pid<=0 or pipe==null or not OS.is_process_running(pid) or not pipe.store_line("verified-continue" if resume else "verified"):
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
