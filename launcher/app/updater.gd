extends RefCounted
const REPOSITORY := "mirsh1b/ESPORTS-CAREER-SIMULATOR"
const BASE := "https://github.com/"+REPOSITORY+"/releases/"
# Distribution policy only. Login, installation roots and account rights are separate.
const STABLE_ACCOUNTS := ["artem666","soul"]
const LEGACY_ROOT := "user://versions"
static var active_account := ""
# Wire identifiers are immutable for old launchers and signed-off release manifests.
const FILES := ["NextRound.exe", "NextRound.pck"]
const PRODUCT_NAME := "ESPORTS CAREER SIMULATOR"
const PREVIOUS_NAME := "From FACEIT to Legend"
const ECS_FILES := {"NextRound.exe":"ESPORTS-CAREER-SIMULATOR.exe","NextRound.pck":"ESPORTS-CAREER-SIMULATOR.pck"}
const BRAND_FILES := {"NextRound.exe":"From-FACEIT-to-Legend.exe","NextRound.pck":"From-FACEIT-to-Legend.pck"}
const PatchData = preload("res://patch_data.gd")

static func asset_name(m: Dictionary, name: String) -> String:
	if m.get("ecs_assets")==true: return str(ECS_FILES.get(name,name))
	return str(BRAND_FILES.get(name,name)) if m.get("brand_assets")==true else name

# Previously downloaded or paused legacy files remain usable. Never rename
# a live executable or duplicate a career merely to change a display name.
static func file_path(folder: String, m: Dictionary, name: String) -> String:
	var preferred := asset_name(m,name)
	var install := folder.get_base_dir().get_file()
	if install=="NextRound":
		preferred=name
	elif install==PREVIOUS_NAME or install.begins_with(PREVIOUS_NAME+" - "):
		# Keep the previous launcher able to start this installation.
		preferred=str(BRAND_FILES.get(name,name)) if m.get("brand_assets")==true else name
	for file: String in [preferred,BRAND_FILES.get(name,name),name,ECS_FILES.get(name,name)]:
		var path := folder.path_join(file)
		if FileAccess.file_exists(path) or FileAccess.file_exists(path+".part"): return path
	return folder.path_join(preferred)

static func hex(value: String, length: int) -> bool:
	if value.length() != length: return false
	for c in value:
		if not c in "0123456789abcdef": return false
	return true

static func valid(m: Variant) -> bool:
	if not m is Dictionary: return false
	if not hex(str(m.get("commit", "")),40): return false
	if not m.get("files") is Dictionary: return false
	for n in FILES:
		var f = m["files"].get(n)
		if not f is Dictionary: return false
		if not hex(str(f.get("sha256", "")),64): return false
		var size = f.get("size")
		if not (size is int or size is float) or not is_finite(float(size)) or float(size) <= 0 or float(size) > 4000000000 or float(size) != floor(float(size)): return false
	if m.has("patch_chunks") and (str(m.get("channel",""))!="windows-smoke-tested" or not PatchData.valid(m["patch_chunks"],int(m["files"]["NextRound.exe"]["size"]))): return false
	return true

# The automatic player channel only accepts a published Windows Stable.
# A local install, pending patch or compatibility manifest is not a grant.
static func windows_stable(m: Dictionary) -> bool:
	if not valid(m) or m.get("channel")!="windows-smoke-tested": return false
	var number: Variant=m.get("stable_number")
	if not (number is int or number is float): return false
	return is_finite(float(number)) and float(number)>0 and float(number)==floor(float(number))

# Portable installation is anchored to the running launcher, never its CWD.
# The editor keeps using isolated user data; CI may opt into a temporary root.
static func account_path(name: String) -> String:
	if active_account in ["artem666","soul"]: return ("user://accounts/"+active_account).path_join(name)
	return "user://".path_join(name)

static func portable_root(parent: String, account: String) -> String:
	# Never merge the private per-account roots with the shared installation.
	var suffix := " - "+account if account in STABLE_ACCOUNTS else ""
	var current := parent.path_join(PRODUCT_NAME+suffix)
	var previous := parent.path_join(PREVIOUS_NAME+suffix)
	# A player may have created an empty folder under the new name. Prefer
	# actual receipts (including a paused install) over an empty directory.
	for marker in ["current.json","current.bak","pending-update.json","legacy-migrated.json"]:
		if FileAccess.file_exists(current.path_join(marker)): return current
	if suffix.is_empty():
		var legacy := parent.path_join("NextRound")
		# Preserve the previous launcher's precedence if both roots exist.
		if DirAccess.dir_exists_absolute(legacy) and not FileAccess.file_exists(previous.path_join("current.json")):
			return legacy
	return previous if DirAccess.dir_exists_absolute(previous) else current

static func root() -> String:
	if active_account in ["artem666","soul"]:
		if OS.get_name()=="Windows" and not OS.has_feature("editor"):
			return portable_root(OS.get_executable_path().get_base_dir(),active_account)
		return account_path("versions")
	if OS.has_environment("NR_LAUNCHER_TEST") and not OS.get_environment("NR_TEST_INSTALL_ROOT").is_empty():
		return OS.get_environment("NR_TEST_INSTALL_ROOT")
	if OS.get_name()=="Windows" and not OS.has_feature("editor"):
		return portable_root(OS.get_executable_path().get_base_dir(),active_account)
	return LEGACY_ROOT

static func state_path(name: String) -> String:
	return ("user://" if root()==LEGACY_ROOT else root()).path_join(name)

static func directory(m: Dictionary) -> String:
	return root().path_join(str(m["commit"]))

static func legacy_directory(m: Dictionary) -> String:
	return LEGACY_ROOT.path_join(str(m["commit"]))

static func matches(path: String, entry: Dictionary) -> bool:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()!=int(entry["size"]): return false
	f.close()
	return FileAccess.get_sha256(path)==str(entry["sha256"])

# Never delete the old install. Copy to a temporary file, verify, then commit.
# A standalone executable is sufficient even if its redundant PCK is absent.
static func migrate_version(m: Dictionary) -> bool:
	if not valid(m): return false
	var source_folder := legacy_directory(m)
	var target_folder := directory(m)
	if DirAccess.make_dir_recursive_absolute(target_folder)!=OK: return false
	for name in FILES:
		var entry: Dictionary=m["files"][name]
		var target := file_path(target_folder,m,name)
		if matches(target,entry): continue
		var source := file_path(source_folder,m,name)
		if not matches(source,entry):
			if name=="NextRound.pck" and standalone(m): continue
			return false
		var temp := target+".migration"
		if DirAccess.copy_absolute(source,temp)!=OK or not matches(temp,entry) or DirAccess.rename_absolute(temp,target)!=OK:
			DirAccess.remove_absolute(temp)
			return false
	return verify_launch(m)

static func migration_needed() -> bool:
	return active_account not in ["artem666","soul"] and root()!=LEGACY_ROOT and not FileAccess.file_exists(state_path("legacy-migrated.json")) and not FileAccess.file_exists(state_path("current.json")) and (valid(read("user://current.json")) or valid(read("user://current.bak")) or valid(read("user://pending-update.json")))

static func migrate_legacy() -> Dictionary:
	if not migration_needed(): return {"ok":true,"migrated":false}
	if DirAccess.make_dir_recursive_absolute(root())!=OK:
		return {"ok":false,"error":"Нет доступа на запись рядом с лаунчером"}
	var previous := read("user://current.bak")
	var current := read("user://current.json")
	if valid(current) and not migrate_version(current):
		if not valid(previous) or not migrate_version(previous):
			return {"ok":false,"error":"Не удалось скопировать установленную игру; старая папка сохранена"}
		current=previous
	elif not valid(current) and valid(previous):
		if not migrate_version(previous): return {"ok":false,"error":"Не удалось скопировать резервную версию"}
		current=previous
	# Preserve a rollback version if available. Do not lose a usable active game
	# if the old backup itself was incomplete.
	if valid(previous) and previous.get("commit")!=current.get("commit") and migrate_version(previous):
		if not atomic_write(state_path("current.bak"),previous):
			return {"ok":false,"error":"Не удалось записать резервную версию"}
	var pending := read("user://pending-update.json")
	if valid(pending) and pending.has("patch_chunks") and pending.get("commit")!=current.get("commit"):
		var folder := directory(pending)
		if DirAccess.make_dir_recursive_absolute(folder)!=OK:
			return {"ok":false,"error":"Не удалось перенести незавершённый патч"}
		for name: String in ["NextRound.exe","NextRound.pck","NextRound.exe.part","NextRound.pck.part"]:
			var base_name: String = name.trim_suffix(".part")
			var suffix := ".part" if name.ends_with(".part") else ""
			var source := file_path(legacy_directory(pending),pending,base_name)+suffix
			var target := file_path(folder,pending,base_name)+suffix
			if not FileAccess.file_exists(source) or FileAccess.file_exists(target): continue
			var temp := target+".migration"
			if DirAccess.copy_absolute(source,temp)!=OK or DirAccess.rename_absolute(temp,target)!=OK:
				DirAccess.remove_absolute(temp)
				return {"ok":false,"error":"Не удалось перенести скачанные части патча"}
		# The incremental updater rechecks all staged bytes before reuse.
		if not atomic_write(state_path("pending-update.json"),pending):
			return {"ok":false,"error":"Не удалось сохранить выбранный патч"}
	if valid(current) and not atomic_write(state_path("current.json"),current):
		return {"ok":false,"error":"Не удалось записать установленную версию"}
	if not atomic_write(state_path("legacy-migrated.json"),{"completed":true}):
		return {"ok":false,"error":"Не удалось записать отметку переноса"}
	return {"ok":true,"migrated":true}

static func source(m: Dictionary, name: String) -> String:
	return BASE + "download/nr-game-" + str(m["commit"]) + "/" + asset_name(m,name)

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var result = JSON.parse_string(FileAccess.get_file_as_string(path))
	return result if result is Dictionary else {}

static func write(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data))
	f.flush()
	return f.get_error() == OK

static func atomic_write(path: String, data: Dictionary) -> bool:
	var temp := path + ".tmp"
	if not write(temp,data): return false
	return DirAccess.rename_absolute(temp,path)==OK

static func installed() -> Dictionary:
	for path in [state_path("current.json"),state_path("current.bak")]:
		var m := read(path)
		if valid(m) and (active_account not in STABLE_ACCOUNTS or windows_stable(m)): return m
	return {}

static func present(m: Dictionary) -> bool:
	if not valid(m): return false
	for n in FILES:
		var f := FileAccess.open(file_path(directory(m),m,n),FileAccess.READ)
		if f == null or f.get_length() != int(m["files"][n]["size"]): return false
	return true

# Stable releases are byte-identical to the standalone Windows smoke-tested
# executable. The external PCK is a compatibility asset, not a launch dependency.
static func standalone(m: Dictionary) -> bool:
	return str(m.get("channel",""))=="windows-smoke-tested" or bool(m.get("standalone",false))

static func launch_present(m: Dictionary) -> bool:
	return not launch_paths(m).is_empty()

# Resolve legacy aliases once. Hash the exact paths passed to Windows, even
# when a folder contains several generations of the EXE/PCK names.
static func launch_paths(m: Dictionary) -> Dictionary:
	if not valid(m): return {}
	var paths := {}
	var folder := directory(m)
	for name in FILES:
		if name=="NextRound.pck" and standalone(m): continue
		var path := ProjectSettings.globalize_path(file_path(folder,m,name))
		var file := FileAccess.open(path,FileAccess.READ)
		if file==null or file.get_length()!=int(m["files"][name]["size"]): return {}
		file.close()
		paths[name]=path
	return paths

static func launch_hashes_match(m: Dictionary, paths: Dictionary) -> bool:
	for name in FILES:
		if name=="NextRound.pck" and standalone(m): continue
		if not paths.has(name) or FileAccess.get_sha256(paths[name])!=str(m["files"][name]["sha256"]): return false
	return true

# Preserve the complete SHA-256 check; report missing bytes separately so
# the UI can perform even the initial disk access on its launch worker.
static func launch_verdict(m: Dictionary) -> String:
	var paths := launch_paths(m)
	if paths.is_empty(): return "missing"
	return "ok" if launch_hashes_match(m,paths) else "corrupt"

static func verify_launch(m: Dictionary) -> bool:
	return launch_verdict(m)=="ok"

static func verify(m: Dictionary, folder: String = "") -> bool:
	if not valid(m): return false
	var path := directory(m) if folder.is_empty() else folder
	for n in FILES:
		var full := file_path(path,m,n)
		var f := FileAccess.open(full,FileAccess.READ)
		if f == null or f.get_length() != int(m["files"][n]["size"]): return false
		f.close()
		if FileAccess.get_sha256(full) != str(m["files"][n]["sha256"]): return false
	return true

static func prepare_activation(m: Dictionary) -> Dictionary:
	if not verify(m): return {"ok":false}
	var old:=installed()
	var backup: Dictionary={}
	if valid(old) and old["commit"]!=m["commit"] and verify(old):
		backup=old
	return {"ok":true,"backup":backup}

# Only the already verified manifest is committed; no expensive hash pass
# between the Stable channel check and current.json activation.
static func commit_activation(m: Dictionary, prepared: Dictionary) -> bool:
	if not prepared.get("ok",false) or not valid(m): return false
	var backup: Dictionary=prepared.get("backup",{})
	if not backup.is_empty() and not atomic_write(state_path("current.bak"),backup): return false
	return atomic_write(state_path("current.json"),m)

static func activate(m: Dictionary) -> bool:
	return commit_activation(m,prepare_activation(m))

# Godot standalone footer: little-endian uint64 pack length, then GDPC.
# The separate package must match its published manifest before activation.
static func extract_pack(exe: String, target: String, size: int, digest: String) -> bool:
	var input := FileAccess.open(exe,FileAccess.READ)
	if input==null or size<4 or input.get_length()<size+13: return false
	input.seek(input.get_length()-12)
	if input.get_64()!=size or input.get_buffer(4).get_string_from_ascii()!="GDPC": return false
	var first := input.get_length()-12-size
	input.seek(first)
	if input.get_buffer(4).get_string_from_ascii()!="GDPC": return false
	input.seek(first)
	var output := FileAccess.open(target,FileAccess.WRITE)
	if output==null: return false
	var remaining := size
	while remaining>0:
		var data := input.get_buffer(mini(4194304,remaining))
		if data.is_empty():
			output.close()
			return false
		output.store_buffer(data)
		if output.get_error()!=OK:
			output.close()
			return false
		remaining -= data.size()
	output.close()
	input.close()
	return FileAccess.get_sha256(target)==digest
