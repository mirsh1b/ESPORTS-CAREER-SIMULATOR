extends RefCounted

# A retired version is a *pair of known bytes*, not merely a SHA-shaped
# directory. The old launcher wrote no per-version receipts, so the migration
# table covers historical releases. New verified activations keep only 128
# characters per installed version in this account's existing settings.
const U = preload("res://updater.gd")
const Legacy = preload("res://legacy_game_hashes.gd")
const RECEIPTS := "verified_game_pairs_v1"
var _next: Dictionary = {}
var _running := false
var _drain := false

static func enabled() -> bool:
	return OS.get_name()=="Windows" and not OS.has_feature("editor") and U.active_account in ["demon2","artem666","soul"] and not OS.has_environment("NR_TEST_INSTALL_ROOT")

static func pair(m: Dictionary) -> String:
	return str(m["files"]["NextRound.exe"]["sha256"])+str(m["files"]["NextRound.pck"]["sha256"])

# Called after activation only. Keep proof across locked-file retries and
# current.bak rotation, without turning settings into an unbounded history.
static func remember(settings: Dictionary, m: Dictionary) -> bool:
	if not U.windows_stable(m): return false
	var live: Dictionary={}
	var old: Variant=settings.get(RECEIPTS,{})
	if old is Dictionary:
		for key: Variant in old:
			if key is String and U.hex(key,40) and old[key] is String and U.hex(old[key],128) and DirAccess.dir_exists_absolute(U.root().path_join(key)):
				live[key]=old[key]
	var backup:=U.state_path("current.bak")
	var dir:=DirAccess.open(U.root())
	if dir!=null and not dir.is_link("current.bak") and FileAccess.file_exists(backup):
		var prev:=U.read(backup)
		if U.windows_stable(prev) and not Legacy.PAIRS.has(prev["commit"]) and DirAccess.dir_exists_absolute(U.directory(prev)):
			live[prev["commit"]]=pair(prev)
	if not Legacy.PAIRS.has(m["commit"]): live[m["commit"]]=pair(m)
	if live==old: return false
	settings[RECEIPTS]=live
	return true

func request(tree: SceneTree, m: Dictionary, pinned: String, settings: Dictionary) -> void:
	if not enabled() or not U.windows_stable(m) or _drain: return
	_next={"root":U.root(),"commit":str(m["commit"]),"hashes":pair(m),"pin":pinned,"known":settings.get(RECEIPTS,{})}
	if _running: return
	_running=true
	while not _next.is_empty() and not _drain:
		var plan:=_next
		_next={}
		await _sweep(tree,plan)
	_running=false

# Never contend with the user restoring the prior version.
func before_rollback(tree: SceneTree) -> void:
	_next={}
	_drain=true
	while _running: await tree.create_timer(0.1).timeout
	_drain=false

func _sweep(tree: SceneTree, plan: Dictionary) -> void:
	var folder:String=plan["root"]
	var active:String=plan["commit"]
	var shell:=OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(shell) or not folder.is_absolute_path() or folder.begins_with("//"): return
	var dir:=DirAccess.open(folder)
	if dir==null or dir.is_link("current.json") or dir.is_link(active) or dir.file_exists("pending-update.json"): return
	var allowed:Dictionary=plan["known"].duplicate() if plan["known"] is Dictionary else {}
	var jobs:=PackedStringArray()
	var children:=dir.get_directories()
	if children.size()<=1: return
	if dir.file_exists("current.bak") and not dir.is_link("current.bak"):
		var previous:=U.read(folder.path_join("current.bak"))
		if U.windows_stable(previous): allowed[previous["commit"]]=pair(previous)
	for name in children:
		if name==active or name==plan["pin"] or not U.hex(name,40) or dir.is_link(name): continue
		var expected:Variant=Legacy.PAIRS.get(name,allowed.get(name,""))
		if expected is String and U.hex(expected,128): jobs.append(name+expected)
	if jobs.is_empty(): return
	# A missing/corrupt pointer must NOT make installed()'s fallback eligible
	# for cleanup. Pin the exact bytes and validate them again before each delete.
	var raw:=FileAccess.get_file_as_string(folder.path_join("current.json"))
	var current:Variant=JSON.parse_string(raw)
	if not current is Dictionary or not U.windows_stable(current) or current["commit"]!=active or pair(current)!=plan["hashes"]: return
	var prefix:="$ErrorActionPreference='Stop'; try { $worker=[Diagnostics.Process]::GetCurrentProcess(); $worker.PriorityClass='BelowNormal' } catch {}; Add-Type -TypeDefinition @'\n"+GUARD+"\n'@\n"
	var directory_arg:=Marshalls.raw_to_base64(folder.replace("/","\\").to_utf16_buffer())
	prefix+="[FtlCache]::Sweep([Text.Encoding]::Unicode.GetString([Convert]::FromBase64String('"+directory_arg+"')),'"+active+"','"+raw.sha256_text()+"','"+str(plan["hashes"])+"','"
	# One low-priority worker at a time; batching only bounds the Win32
	# command line, never the number of releases eventually reclaimed.
	for start in range(0,jobs.size(),16):
		if _drain or not _next.is_empty() or folder!=U.root() or dir.file_exists("pending-update.json"): return
		var code:=prefix+",".join(jobs.slice(start,start+16))+"',"+str(OS.get_process_id())+")"
		var encoded:=Marshalls.raw_to_base64(code.to_utf16_buffer())
		if encoded.length()>30000: return
		var pid:=OS.create_process(shell,PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-WindowStyle","Hidden","-EncodedCommand",encoded]))
		if pid<=0: return
		while OS.is_process_running(pid): await tree.create_timer(0.25).timeout
		if OS.get_process_exit_code(pid)!=0: return

# A GDScript path check followed by a recursive directory delete is unsafe
# for portable Windows installs. Pin non-reparse ancestors, inspect hard link
# counts, lock both files, hash those handles and delete ONLY those handles.
# If native code is unavailable under local policy, leave the cache intact.
const GUARD := """
using System;
using System.IO;
using System.Diagnostics;
using System.Collections.Generic;
using System.Security.Cryptography;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

public static class FtlCache {
    [StructLayout(LayoutKind.Sequential)]
    struct Info {
        public FileAttributes Attr;
        public System.Runtime.InteropServices.ComTypes.FILETIME Created, Access, Written;
        public uint Volume, High, Low, Links, IdHigh, IdLow;
    }

    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)]
    static extern SafeFileHandle CreateFileW(string path, uint access, uint share,
        IntPtr sa, uint open, uint flags, IntPtr template);
    [DllImport("kernel32.dll", ExactSpelling=true)]
    static extern bool GetFileInformationByHandle(SafeFileHandle h, out Info i);
    [DllImport("kernel32.dll", ExactSpelling=true)]
    static extern bool SetFileInformationByHandle(SafeFileHandle h, int kind, ref int value, uint size);

    // Non-recursive. Do not follow even a junction substituted during the scan.
    // Pin ancestors against rename, and require exclusive access to both payloads.
    static SafeFileHandle Open(string path, bool directory, bool obsolete) {
        uint access = directory ? 0x80u : 0x80000000u; // attributes or GENERIC_READ
        if (obsolete) access |= 0x10000u; // DELETE
        uint share = directory ? 3u : (obsolete ? 0u : 1u);
        var h = CreateFileW(path, access, share, IntPtr.Zero, 3u,
            0x00200000u | (directory ? 0x02000000u : 0u), IntPtr.Zero);
        Info i;
        if (h.IsInvalid || !GetFileInformationByHandle(h, out i) ||
            (i.Attr & FileAttributes.ReparsePoint) != 0 ||
            ((i.Attr & FileAttributes.Directory) != 0) != directory ||
            (!directory && i.Links != 1) ||
            (obsolete && (i.Attr & FileAttributes.ReadOnly) != 0)) {
            h.Dispose();
            throw new IOException();
        }
        return h;
    }

    static string Hash(FileStream stream) {
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
    }

    static FileStream Read(string path, bool obsolete) {
        return new FileStream(Open(path, false, obsolete), FileAccess.Read, 1048576, false);
    }

    static bool Mark(SafeFileHandle h, int value) {
        // FileDispositionInfo: apply to the exact file we verified, not a path.
        return SetFileInformationByHandle(h, 4, ref value, 4u);
    }

    static bool IsRunning(string stem) {
        foreach (var proc in Process.GetProcessesByName(Path.GetFileName(stem))) {
            using (proc) {
                try {
                    if (String.Equals(proc.MainModule.FileName, stem + ".exe", StringComparison.OrdinalIgnoreCase)) return true;
                } catch { return true; } // cannot prove this copy is idle
            }
        }
        return false;
    }

    static bool RemovePair(string folder, string hashes, string pointer, string digest) {
        using (var dir = Open(folder, true, true)) {
            var names = Directory.GetFileSystemEntries(folder);
            if (names.Length != 2) return false;
            string stem = Path.Combine(folder, "NextRound");
            if (!File.Exists(stem + ".exe")) stem = Path.Combine(folder, "From-FACEIT-to-Legend");
            if (!File.Exists(stem + ".exe")) stem = Path.Combine(folder, "ESPORTS-CAREER-SIMULATOR");
            if (Array.IndexOf(names,stem + ".exe") < 0 ||
                Array.IndexOf(names,stem + ".pck") < 0 || IsRunning(stem)) return false;
            using (var exe = Read(stem + ".exe", true))
            using (var pck = Read(stem + ".pck", true)) {
                if (Hash(exe) + Hash(pck) != hashes) return false;
                // Keep the pointer read-only only for the final commit, never
                // for a multi-gigabyte scan. A newer activation wins the race.
                using (var state = Read(pointer, false)) {
                    string pending = Path.Combine(Path.GetDirectoryName(pointer),"pending-update.json");
                    if (Hash(state) != digest || File.Exists(pointer + ".tmp") ||
                        File.Exists(pending) || File.Exists(pending + ".tmp") ||
                        Directory.GetFileSystemEntries(folder).Length != 2)
                        return false;
                    if (!Mark(exe.SafeFileHandle, 1)) return false;
                    if (!Mark(pck.SafeFileHandle, 1)) {
                        Mark(exe.SafeFileHandle, 0);
                        return false;
                    }
                }
            }
            return Mark(dir, 1); // only succeeds on an empty directory
        }
    }

    public static void Sweep(string root, string active, string digest, string currentHashes,
                             string list, int launcher) {
        var pins = new List<SafeFileHandle>();
        try {
            var stack = new Stack<string>();
            for (var p = new DirectoryInfo(root); p.Parent != null; p = p.Parent)
                stack.Push(p.FullName);
            while (stack.Count > 0) pins.Add(Open(stack.Pop(), true, false));
            string pointer = Path.Combine(root, "current.json");
            string pending = Path.Combine(root, "pending-update.json");
            string game = Path.Combine(root, active);
            using (var dir = Open(game, true, false)) {
                string exe = Path.Combine(game, "ESPORTS-CAREER-SIMULATOR.exe");
                if (!File.Exists(exe)) exe = Path.Combine(game, "From-FACEIT-to-Legend.exe");
                if (!File.Exists(exe)) exe = Path.Combine(game, "NextRound.exe");
                using (var current = Read(exe, false)) {
                    if (Hash(current) != currentHashes.Substring(0,64)) return;
                }
                // A migrated standalone EXE is valid without an external PCK.
                string pack = Path.ChangeExtension(exe,".pck");
                if (File.Exists(pack)) {
                    using (var data = Read(pack, false))
                        if (Hash(data) != currentHashes.Substring(64)) return;
                }
            }
            foreach (var row in list.Split(',')) {
                if (row.Length != 168 || row.Substring(0,40) == active) continue;
                if (File.Exists(pending) || File.Exists(pending + ".tmp")) return;
                using (var owner = Process.GetProcessById(launcher)) if (owner.HasExited) return;
                try {
                    RemovePair(Path.Combine(root,row.Substring(0,40)),row.Substring(40),pointer,digest);
                } catch (IOException) {
                    // A locked, modified or partial copy is left for the next sweep.
                } catch (UnauthorizedAccessException) {}
            }
        } finally {
            foreach (var h in pins) h.Dispose();
        }
    }
}
"""
