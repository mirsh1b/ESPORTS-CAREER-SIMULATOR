extends Node

# Local-only capability, not anti-cheat. The owner of a modified client can
# change their UI. The practice scene itself must therefore have no way to
# persist an outcome. No credential, grant or account name goes into a save.
signal granted
const HINT := "FTL_DM_ONCE"
const SHELL := "C:/Windows/System32/WindowsPowerShell/v1.0/powershell.exe"
const VERIFIED := 73
var _allowed := false
var _worker: Thread
var _lock := Mutex.new()
var _closing := false
var _finished := false

func available() -> bool:
	return _allowed

func _ready() -> void:
	set_process(false)
	var marker := OS.get_environment(HINT)
	if marker.is_empty(): return
	if OS.get_name()!="Windows" or OS.has_feature("editor") or DisplayServer.get_name()=="headless" or OS.has_environment("NR_LAUNCHER_TEST") or marker.length()!=64 or not marker.is_valid_hex_number(false) or not FileAccess.file_exists(SHELL):
		OS.unset_environment(HINT)
		return
	# A fixed probe; no interpolated commandline, account, path or marker.
	# Boot is never blocked waiting for the launcher or for Windows services.
	_worker=Thread.new()
	if _worker.start(_check)!=OK:
		_worker=null
		OS.unset_environment(HINT)
		return
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(true)

func _check() -> bool:
	var allowed: bool = _verify()
	_lock.lock()
	_finished=true
	_lock.unlock()
	return allowed

func _verify() -> bool:
	var encoded := Marshalls.raw_to_base64(PROBE.to_utf16_buffer())
	var pid := OS.create_process(SHELL,PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-EncodedCommand",encoded]))
	if pid<=0: return false
	var deadline := Time.get_ticks_msec()+8500
	while OS.is_process_running(pid):
		_lock.lock()
		var stop := _closing
		_lock.unlock()
		if stop or Time.get_ticks_msec()>=deadline:
			if OS.is_process_running(pid): OS.kill(pid)
			return false
		OS.delay_msec(20)
	return OS.get_process_exit_code(pid)==VERIFIED

func _process(_delta: float) -> void:
	if _worker==null: return
	_lock.lock()
	var done: bool = _finished
	_lock.unlock()
	if not done or _worker.is_alive(): return
	set_process(false)
	_allowed=bool(_worker.wait_to_finish())
	_worker=null
	OS.unset_environment(HINT)
	if _allowed: granted.emit()

func _exit_tree() -> void:
	_allowed=false
	if _worker==null: return
	_lock.lock()
	_closing=true
	_lock.unlock()
	if _worker.is_started(): _worker.wait_to_finish()
	OS.unset_environment(HINT)

# Validate the actual parent chain of this fixed verifier, not a PID supplied
# by the game. The environment value only locates a one-use rendezvous. A
# missing/replayed grant, stale birth time, wrong user, inaccessible process,
# missing launcher or server refusal never grants access. Do not log errors.
const PROBE := """
$ErrorActionPreference='Stop'
function ParentOf([int]$child) {
    $one=Get-CimInstance -ClassName Win32_Process -Filter ('ProcessId='+$child) -Property ParentProcessId
    if ($null -eq $one -or $one.ParentProcessId -le 0) { throw 'unavailable' }
    return (Get-Process -Id $one.ParentProcessId)
}
try {
    $hint=$env:FTL_DM_ONCE
    if ($hint -cnotmatch '^[0-9A-F]{64}$') { exit 1 }
    $name='Local\\FTL.Measure.'+$hint
    $until=[DateTime]::UtcNow.AddSeconds(3)
    do {
        try { $signal=[Threading.EventWaitHandle]::OpenExisting($name+'.ready') } catch { Start-Sleep -Milliseconds 50 }
    } while ($null -eq $signal -and [DateTime]::UtcNow -lt $until)
    if ($null -eq $signal -or -not $signal.WaitOne(0)) { exit 1 }
    $map=[IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting($name,[IO.MemoryMappedFiles.MemoryMappedFileRights]::Read)
    $reader=[IO.BinaryReader]::new($map.CreateViewStream(0,4096,[IO.MemoryMappedFiles.MemoryMappedFileAccess]::Read))
    $length=$reader.ReadInt32()
    if ($length -lt 1 -or $length -gt 4092) { exit 1 }
    $cipher=$reader.ReadBytes($length)
    $reader.Dispose()
    $map.Dispose()
    $signal.Dispose()
    $game=ParentOf $PID
    $bridge=ParentOf $game.Id
    $launcher=ParentOf $bridge.Id
    if ($bridge.Path -ine [IO.Path]::Combine([Environment]::SystemDirectory,'WindowsPowerShell\\v1.0\\powershell.exe')) { exit 1 }
    if ($launcher.SessionId -ne $bridge.SessionId -or $game.SessionId -ne $bridge.SessionId) { exit 1 }
    if ($launcher.StartTime -gt $bridge.StartTime -or $bridge.StartTime -gt $game.StartTime) { exit 1 }
    $product=$launcher.MainModule.FileVersionInfo.ProductName
    if ($product -ceq 'ESPORTS CAREER SIMULATOR Launcher') { $prefix='ESPORTS CAREER SIMULATOR — demon2 · ' }
    elseif ($product -ceq 'From FACEIT to Legend Launcher') { $prefix='From FACEIT to Legend — demon2 · ' }
    else { exit 1 }
    if (-not $launcher.MainWindowTitle.StartsWith($prefix,[StringComparison]::Ordinal)) { exit 1 }
    $scope='ftl:dm:1|{0}|{1}|{2}|{3}|{4}|{5}' -f $launcher.Id,$launcher.StartTime.ToUniversalTime().Ticks,$bridge.Id,$bridge.StartTime.ToUniversalTime().Ticks,$game.Id,$game.StartTime.ToUniversalTime().Ticks
    Add-Type -AssemblyName System.Security
    $bytes=[Security.Cryptography.ProtectedData]::Unprotect($cipher,[Text.Encoding]::UTF8.GetBytes($scope),[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $fields=[Text.Encoding]::UTF8.GetString($bytes).Split('|')
    if ($fields.Length -ne 3 -or $fields[0] -cne 'practice:demon2' -or $fields[2] -cnotmatch '^[0-9a-f]{32}$') { exit 1 }
    $expires=[long]$fields[1]
    if ($expires -le [DateTime]::UtcNow.Ticks -or $expires -gt [DateTime]::UtcNow.AddSeconds(60).Ticks) { exit 1 }
    $sha=[Security.Cryptography.SHA256]::Create()
    $actual=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($fields[2]))).Replace('-','')
    if ($actual -cne $hint -or $launcher.HasExited -or $bridge.HasExited) { exit 1 }
    exit 73
} catch { exit 1 }
"""
