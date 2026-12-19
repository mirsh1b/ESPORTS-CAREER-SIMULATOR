extends RefCounted
const U = preload("res://updater.gd")
const BUILD = preload("res://build_version.gd")
const Cleanup = preload("res://self_update_cleanup.gd")
const JOBS := "user://launcher_updates"
# Stable compatibility URL: released v1 clients already request this path.
# The displayed product version may change; do not rename this pointer.
const POINTER := "download/nr-launcher-v1/launcher-manifest.json"

static func product_label(m: Dictionary) -> String:
	# Optional display metadata only: old manifests still validate and update.
	var major: Variant=m.get("product_major")
	if not positive_int(major,999): return ""
	var label_text := "v%d"%int(major)
	var minor: Variant=m.get("product_minor")
	if (minor is int or minor is float) and is_finite(float(minor)) and float(minor)>=0.0 and float(minor)<=999.0 and floor(float(minor))==float(minor):
		if not m.get("product_edition") in ["ACCS Edition","Final Beta"] or int(minor)!=0:
			label_text+=".%d"%int(minor)
		if m.get("product_edition")=="CUDA Edition": label_text+=" (CUDA Edition)"
		if m.get("product_edition") in ["ACCS Edition","Final Beta"]: label_text+=" - "+str(m["product_edition"])
	return label_text

static func valid(m: Variant) -> bool:
	if not m is Dictionary: return false
	var n = m.get("number")
	var a = m.get("attempt")
	var size = m.get("size")
	if not positive_int(n,2147483647) or not positive_int(a,2147483647) or not positive_int(size,500000000): return false
	if not U.hex(str(m.get("commit","")),40) or not U.hex(str(m.get("sha256","")),64): return false
	return str(m.get("tag","")) == "nr-launcher-build-%d-%d" % [int(n),int(a)]

static func positive_int(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>0 and float(value)<=maximum and floor(float(value))==float(value)

static func asset(base: String, m: Dictionary) -> String:
	var filename := "From-FACEIT-to-Legend-Launcher.exe" if m.get("brand_asset")==true else "NextRoundLauncher.exe"
	if m.get("ecs_asset")==true: filename="ESPORTS-CAREER-SIMULATOR-Launcher.exe"
	return base + "download/" + str(m["tag"]) + "/" + filename

static func verified(path: String, m: Dictionary) -> bool:
	if not valid(m): return false
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length()!=int(m["size"]): return false
	f.close()
	return FileAccess.get_sha256(path)==str(m["sha256"])

# Optional compressed transport; older manifests still use the raw EXE.
static func has_compressed(m: Dictionary) -> bool:
	return valid(m) and positive_int(m.get("compressed_size"),int(m["size"])) and U.hex(str(m.get("compressed_sha256","")),64)

static func unpack(packed: String, target: String, m: Dictionary) -> bool:
	if not has_compressed(m): return false
	var f := FileAccess.open(packed,FileAccess.READ)
	if f == null or f.get_length()!=int(m["compressed_size"]): return false
	f.close()
	if FileAccess.get_sha256(packed)!=str(m["compressed_sha256"]): return false
	var data := FileAccess.get_file_as_bytes(packed).decompress(int(m["size"]),FileAccess.COMPRESSION_GZIP)
	if data.size()!=int(m["size"]): return false
	f = FileAccess.open(target,FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(data)
	f.close()
	return verified(target,m)

static func job_path(token: String) -> String:
	return JOBS.path_join(token+".json")

static func confirmation(token: String) -> String:
	return JOBS.path_join(token+".ready")

static func result_path(token: String) -> String:
	return JOBS.path_join(token+".result.json")

static func staged(target: String, token: String) -> String:
	return target + "." + token + ".part"

static func backup(target: String, token: String) -> String:
	return target + "." + token + ".previous.exe"

static func make_token() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func confirm(token: String) -> void:
	if not U.hex(token,32): return
	var j := U.read(job_path(token))
	if str(j.get("target","")).replace("\\","/").simplify_path().to_lower()!=OS.get_executable_path().replace("\\","/").simplify_path().to_lower(): return
	if not verified(OS.get_executable_path(),j.get("manifest",{})): return
	U.atomic_write(confirmation(token),{"pid":OS.get_process_id(),"sha256":j["manifest"]["sha256"]})

static func launch_helper(target: String, token: String, m: Dictionary, view: Dictionary={}) -> int:
	if OS.get_name()!="Windows" or OS.has_feature("editor") or not U.hex(token,32) or not verified(staged(target,token),m): return -1
	if DirAccess.make_dir_recursive_absolute(JOBS)!=OK: return -1
	var helper_path := ProjectSettings.globalize_path(JOBS.path_join(token+".exe"))
	if DirAccess.copy_absolute(target,helper_path)!=OK: return -1
	var j := {"target":target,"parent":OS.get_process_id(),"old_sha":FileAccess.get_sha256(target),"manifest":m,"headless":DisplayServer.get_name()=="headless","view":view}
	if not U.atomic_write(job_path(token),j):
		DirAccess.remove_absolute(helper_path)
		return -1
	var pid := OS.create_process(helper_path,PackedStringArray(["--headless","--","--apply-launcher-update",token]))
	if pid<=0: DirAccess.remove_absolute(helper_path)
	return pid

static func finish(token: String, ok: bool, message: String) -> int:
	U.atomic_write(result_path(token),{"ok":ok,"message":message})
	print("LAUNCHER UPDATE: ",message)
	return 0 if ok else 1

static func start_target(target: String, headless: bool, token: String = "") -> int:
	var args := PackedStringArray()
	if headless: args.append("--headless")
	if not token.is_empty(): args.append_array(["--","--confirm-launcher-update",token])
	return OS.create_process(target,args)

# The previous launcher is our parent, not a Godot-created child.
# OS.is_process_running only tracks children on Windows. Wait-Process opens
# a native process handle, and never terminates the previous process.
static func wait_parent(pid: int) -> bool:
	var ps := OS.get_environment("SystemRoot").replace("\\","/").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(ps): return false
	var command := "try { Wait-Process -Id %d -Timeout 30 -ErrorAction Stop } catch { if (Get-Process -Id %d -ErrorAction SilentlyContinue) { exit 1 } }; exit 0" % [pid,pid]
	return OS.execute(ps,PackedStringArray(["-NoProfile","-NonInteractive","-Command",command]))==0

static func wait_exit(pid: int, timeout: int) -> bool:
	var end := Time.get_ticks_msec()+timeout
	while OS.is_process_running(pid) and Time.get_ticks_msec()<end:
		OS.delay_msec(100)
	return not OS.is_process_running(pid)

# Global launcher rollback marker, not a game-account setting. Retain the
# legacy location so rollback into older launchers is still safe.
static func failed_number() -> int:
	return int(U.read("user://settings.json").get("self_failed_number",0))

static func clear_failed() -> void:
	var settings:=U.read("user://settings.json")
	if settings.has("self_failed_number"):
		settings.erase("self_failed_number")
		U.atomic_write("user://settings.json",settings)

static func mark_failed(m: Dictionary) -> void:
	var settings := U.read("user://settings.json")
	settings["self_failed_number"] = int(m.get("number",0))
	U.atomic_write("user://settings.json",settings)

static func restore(target: String, previous: String, headless: bool) -> bool:
	# Keep the old binary if the new process is still locking its file.
	if FileAccess.file_exists(target):
		if DirAccess.remove_absolute(target)!=OK: return false
	if DirAccess.rename_absolute(previous,target)!=OK: return false
	start_target(target,headless)
	return true

static func apply(token: String) -> int:
	if not U.hex(token,32): return 1
	var j := U.read(job_path(token))
	var target := str(j.get("target","")).replace("\\","/")
	var m: Dictionary = j.get("manifest",{}) if j.get("manifest") is Dictionary else {}
	var parent := int(j.get("parent",0))
	var headless := bool(j.get("headless",false))
	if OS.get_name()!="Windows" or not target.is_absolute_path() or target.get_extension().to_lower()!="exe" or target.to_lower()==OS.get_executable_path().replace("\\","/").to_lower() or parent<=0 or not U.hex(str(j.get("old_sha","")),64) or not valid(m):
		return finish(token,false,"Invalid update job")
	var part := staged(target,token)
	var previous := backup(target,token)
	if not verified(part,m) or FileAccess.file_exists(previous):
		return finish(token,false,"Staged file rejected; original unchanged")
	if not wait_parent(parent):
		return finish(token,false,"Original launcher is still running; retry")
	if FileAccess.get_sha256(target)!=str(j["old_sha"]):
		return finish(token,false,"Original changed; retry update")
	if DirAccess.rename_absolute(target,previous)!=OK:
		mark_failed(m)
		start_target(target,headless)
		return finish(token,false,"Cannot move original; check folder permissions")
	if DirAccess.rename_absolute(part,target)!=OK:
		mark_failed(m)
		var recovered := false if FileAccess.file_exists(target) else restore(target,previous,headless)
		return finish(token,false,"Replacement failed; original restored" if recovered else "Replacement failed; backup retained: "+previous)
	# The new executable must confirm its own hash after building the UI.
	var pid := start_target(target,headless,token)
	var deadline := Time.get_ticks_msec()+30000
	while pid>0 and OS.is_process_running(pid) and Time.get_ticks_msec()<deadline:
		var ack := U.read(confirmation(token))
		if int(ack.get("pid",0))==pid and str(ack.get("sha256",""))==str(m["sha256"]):
			var result := finish(token,true,"New launcher started; confirmed, cleanup enabled")
			# Retain the rollback copy until the replacement confirms its own
			# hash and a durable successful result is present. If Windows locks
			# a file, the running launcher retries completed-job cleanup later.
			Cleanup.job(target,token,JOBS,int(m["number"]))
			return result
		OS.delay_msec(100)
	if pid>0 and OS.is_process_running(pid):
		OS.kill(pid)
		wait_exit(pid,5000)
	mark_failed(m)
	var recovered := restore(target,previous,headless)
	return finish(token,false,"New launcher failed; original restored" if recovered else "New launcher failed; backup retained: "+previous)
