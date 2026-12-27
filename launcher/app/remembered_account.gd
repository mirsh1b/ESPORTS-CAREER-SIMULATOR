extends RefCounted
const Auth = preload("res://account_auth.gd")
const Worker = preload("res://windows_worker.gd")
const U = preload("res://updater.gd")
const STATE := "user://remembered-account.json"
const MAX_BLOB := 8192
# DPAPI CurrentUser binds encrypted credentials to the Windows profile.
# The static helper source is passed on the command line; secrets are sent
# only through an anonymous stdin pipe, never in arguments or plaintext files.
# Reuse the DPAPI process for Windows' native PBKDF2. Only a derived key and
# optionally the encrypted blob come back on the fast path. On older Windows
# the portable verifier can still use the original DPAPI result.
const WINDOWS_LOGIN := """
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
try {
    $mode,$rounds,$salt64,$data=[Console]::ReadLine().Split('|')
    $password=[Convert]::FromBase64String($data)
    $protected=''
    if ($mode -ne 'verify') {
        Add-Type -AssemblyName System.Security
        $entropy=[Text.Encoding]::UTF8.GetBytes('FTL.Launcher.RememberedAccount.v1')
        $scope=[Security.Cryptography.DataProtectionScope]::CurrentUser
        if ($mode -eq 'restore') {
            $password=[Security.Cryptography.ProtectedData]::Unprotect($password,$entropy,$scope)
        } elseif ($mode -eq 'save') {
            $protected=[Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect($password,$entropy,$scope))
        }
    }
    $utf8=[Text.UTF8Encoding]::new($false,$true)
    if (!$password.Length -or [Text.Encoding]::UTF32.GetByteCount($utf8.GetString($password)) -gt 512) { throw 'length' }
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $buffers=[System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions]
        $provider=[Windows.Security.Cryptography.Core.KeyDerivationAlgorithmProvider,Windows.Security.Cryptography.Core,ContentType=WindowsRuntime]::OpenAlgorithm('PBKDF2_SHA256')
        $engine=[Windows.Security.Cryptography.Core.CryptographicEngine,Windows.Security.Cryptography.Core,ContentType=WindowsRuntime]
        $salt=$buffers::AsBuffer([Convert]::FromBase64String($salt64))
        $params=[Windows.Security.Cryptography.Core.KeyDerivationParameters,Windows.Security.Cryptography.Core,ContentType=WindowsRuntime]::BuildForPbkdf2($salt,[uint32]$rounds)
        $key=$provider.CreateKey($buffers::AsBuffer($password))
        $bytes=$engine::DeriveKeyMaterial($key,$params,32)
        # Windows PowerShell 5.1 cannot bind a projected IBuffer directly.
        $buf=[Windows.Security.Cryptography.CryptographicBuffer,Windows.Security.Cryptography,ContentType=WindowsRuntime]
        $answer='key|'+$buf.GetMethod('EncodeToHexString').Invoke($null,@($bytes))+'|'+$protected
    } catch {
        $answer='portable|'+[Convert]::ToBase64String($password)+'|'+$protected
    }
} catch { $answer='failed' }
[Console]::WriteLine($answer)
# Keep the pipe open until its reader has consumed the complete line.
$null=[Console]::ReadLine()
"""

static func supported() -> bool:
	return Worker.available() or (OS.get_name()=="Windows" and FileAccess.file_exists(_powershell()))

static func _powershell() -> String:
	return OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")

static func read_state() -> Dictionary:
	if not FileAccess.file_exists(STATE): return {}
	var file:=FileAccess.open(STATE,FileAccess.READ)
	if file==null or file.get_length()>16384: return {}
	var parsed: Variant=JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or parsed.get("version")!=1: return {}
	if not str(parsed.get("account","")) in Auth.ACCOUNTS: return {}
	return parsed

static func clear() -> bool:
	var ok:=true
	for path in [STATE,STATE+".tmp"]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK: ok=false
	return ok

static func _exchange(input: String) -> String:
	var worker:=Worker.start("login")
	if not worker.is_empty():
		var answer:=_send(worker,input)
		if answer.begins_with("key|"): return answer
	if not FileAccess.file_exists(_powershell()): return ""
	return _send(OS.execute_with_pipe(_powershell(),PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-Command",WINDOWS_LOGIN]),false),input)

static func _send(process: Dictionary,input: String) -> String:
	if process.is_empty(): return ""
	var pid:=int(process.get("pid",-1))
	var pipe: FileAccess=process.get("stdio")
	if pid<=0 or pipe==null:
		if pid>0: OS.kill(pid)
		return ""
	if not pipe.store_line(input):
		OS.kill(pid)
		return ""
	var output:=PackedByteArray()
	var deadline:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<deadline and OS.is_process_running(pid):
		var available:=pipe.get_length()
		if available>0:
			if output.size()+available>MAX_BLOB+1024:
				OS.kill(pid)
				return ""
			output.append_array(pipe.get_buffer(available))
			if output.has(10):
				pipe.store_line("done")
				while Time.get_ticks_msec()<deadline and OS.is_process_running(pid): OS.delay_msec(5)
				if not OS.is_process_running(pid) and OS.get_process_exit_code(pid)==0:
					return output.get_string_from_utf8().strip_edges()
				break
		OS.delay_msec(5)
	if OS.is_process_running(pid): OS.kill(pid)
	return ""

static func _windows_check(account: String, data: String, mode: String) -> Dictionary:
	if not supported() or account not in Auth.ACCOUNTS or data.is_empty() or data.length()>MAX_BLOB: return {}
	if data.contains("|") or data.contains("\n") or data.contains("\r"): return {}
	var salt:=str(Auth.VERIFIERS[account].get("salt","")).hex_decode()
	if salt.size()!=32: return {}
	var reply:=_exchange("%s|%d|%s|%s"%[mode,Auth.ROUNDS,Marshalls.raw_to_base64(salt),data]).split("|")
	if reply.size()!=3 or reply[2].length()>MAX_BLOB: return {}
	var accepted:=false
	if reply[0]=="key" and U.hex(reply[1],64):
		accepted=Auth.matches(account,reply[1].hex_decode())
	elif reply[0]=="portable":
		accepted=Auth.verify(account,Marshalls.base64_to_raw(reply[1]).get_string_from_utf8())
	else: return {}
	return {"accepted":accepted,"protected":reply[2] if accepted else ""}

# Called only from the login worker, after a real password check.
static func authenticate(account: String, password: String, remember: bool) -> Dictionary:
	if account not in Auth.ACCOUNTS or password.is_empty() or password.length()>128: return {"accepted":false}
	var result:=_windows_check(account,Marshalls.raw_to_base64(password.to_utf8_buffer()),"save" if remember else "verify")
	var accepted:=Auth.verify(account,password) if result.is_empty() else bool(result["accepted"])
	if not accepted: return {"accepted":false}
	# Never retain a previous account credential when the new login succeeds.
	if not clear(): return {"accepted":true,"saved":false}
	var state: Dictionary={"version":1,"account":account}
	if remember and not str(result.get("protected","")).is_empty(): state["protected"]=result["protected"]
	var written:=U.atomic_write(STATE,state)
	if not written: clear()
	return {"accepted":true,"saved":written and (not remember or state.has("protected"))}

# Decrypt only for the current Windows user, then recheck the actual password
# against the current build's embedded verifier. No login-name-only bypass.
static func restore(expected: String="") -> String:
	if not supported(): return ""
	var state:=read_state()
	var account:=str(state.get("account",""))
	if not expected.is_empty() and account!=expected: return ""
	var blob:=str(state.get("protected",""))
	if not account in Auth.ACCOUNTS or blob.is_empty(): return ""
	if _windows_check(account,blob,"restore").get("accepted",false): return account
	# Password changes, foreign Windows profiles, and damaged ciphertext all
	# fall back to normal sign-in. Keep only the harmless username.
	clear()
	U.atomic_write(STATE,{"version":1,"account":account})
	return ""
