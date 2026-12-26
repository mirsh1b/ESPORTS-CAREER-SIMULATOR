extends RefCounted
const U = preload("res://updater.gd")
# Build identity is display-only. Downloads and activation still use full SHA-256
# and commit identity; older manifests remain supported.
# Verified historical export-step completion timestamps for the two published
# releases predating metadata support (Actions runs 48345650201, 48477853870).
const LEGACY := {
	"f1065afa00d45fb6c677eecfdefa6715b4fd5278":{"build_number":259,"built_at":"2026-12-09T16:12:48Z","build_run_id":48345650201},
	"46666e3dcff13fa392283dc1191de84beb2dd796":{"build_number":434,"built_at":"2026-12-10T05:20:02Z","build_run_id":48477853870}
}

static func number(value: Variant) -> int:
	if not (value is int or value is float): return 0
	if not is_finite(float(value)) or float(value)<1 or float(value)>9007199254740991.0 or floor(float(value))!=float(value): return 0
	return int(value)

static func metadata(m: Dictionary) -> Dictionary:
	var old: Dictionary=LEGACY.get(str(m.get("commit","")),{})
	var n:=number(m.get("build_number",m.get("run",0)))
	var timestamp: String=str(m.get("built_at",""))
	# Legacy lookup is keyed by exact full source SHA, not a prefix or newest run.
	if n==0: n=number(old.get("build_number",0))
	if timestamp.is_empty() and n==number(old.get("build_number",0)): timestamp=str(old.get("built_at",""))
	return {"build_number":n,"stable_number":number(m.get("stable_number",0)),"built_at":timestamp}

static func date_text(value: String) -> String:
	if value.length()!=20 or value.substr(4,1)!="-" or value.substr(7,1)!="-" or value.substr(10,1)!="T" or value.substr(13,1)!=":" or value.substr(16,1)!=":" or not value.ends_with("Z"): return "Время сборки неизвестно"
	for i in [0,1,2,3,5,6,8,9,11,12,14,15,17,18]:
		if not value.substr(i,1) in "0123456789": return "Время сборки неизвестно"
	var year:=int(value.substr(0,4))
	var month:=int(value.substr(5,2))
	var day:=int(value.substr(8,2))
	var hour:=int(value.substr(11,2))
	var minute:=int(value.substr(14,2))
	var second:=int(value.substr(17,2))
	if year<2000 or month<1 or month>12 or day<1 or day>31 or hour>23 or minute>59 or second>59: return "Время сборки неизвестно"
	# Store UTC in manifests; display fixed UTC+3 independently of the OS timezone.
	var utc := Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":day,"hour":hour,"minute":minute,"second":second})
	var normalized := Time.get_datetime_dict_from_unix_time(utc)
	if int(normalized["year"])!=year or int(normalized["month"])!=month or int(normalized["day"])!=day: return "Время сборки неизвестно"
	var display := Time.get_datetime_dict_from_unix_time(utc+10800)
	return "%02d.%02d.%04d %02d:%02d:%02d UTC+3"%[display["day"],display["month"],display["year"],display["hour"],display["minute"],display["second"]]

# The stable publisher number is the sole public game version. EXE numbers
# belong to a different CI sequence and must never be substituted for it.
static func title(m: Dictionary) -> String:
	var stable := int(metadata(m)["stable_number"])
	if stable>0: return "Версия №%d"%stable
	var commit := str(m.get("commit",""))
	if commit.length()==40 and commit.is_valid_hex_number(false):
		return "Архивная версия · "+commit.left(7)
	return "Версия неизвестна"

# A legacy local manifest may lack Stable metadata even for the current
# release. Borrow display metadata only for identical source AND payload.
# Never alter activation state, hashes or the installed manifest.
static func installed_display(local: Dictionary, published: Dictionary) -> Dictionary:
	if not U.valid(local) or not U.valid(published): return local
	return installed_display_from_valid(local,published)

# The dashboard has validated both manifests when they were assigned.
# Still require the exact commit, sizes and hashes before sharing metadata.
static func installed_display_from_valid(local: Dictionary, published: Dictionary) -> Dictionary:
	if number(published.get("stable_number",0))==0: return local
	if local["commit"]!=published["commit"]:
		return local
	for name in U.FILES:
		var old: Dictionary=local["files"][name]
		var current: Dictionary=published["files"][name]
		if int(old["size"])!=int(current["size"]) or old["sha256"]!=current["sha256"]:
			return local
	# Preserve known installed export provenance when identical bytes were
	# published from a different run. Only fill missing display metadata.
	# Only top-level display fields are written. Avoid copying every patch chunk.
	var display := published.duplicate()
	var installed_info := metadata(local)
	if int(installed_info["build_number"])>0:
		display["build_number"]=installed_info["build_number"]
		var installed_time := str(installed_info["built_at"])
		if date_text(installed_time)!="Время сборки неизвестно":
			display["built_at"]=installed_time
		elif int(installed_info["build_number"])!=int(metadata(published)["build_number"]):
			display["built_at"]=""
	return display

# Public release and Windows export have independent numbering sequences.
static func exe_caption(m: Dictionary) -> String:
	var n := int(metadata(m)["build_number"])
	return "EXE №%d"%n if n>0 else "EXE: неизвестен"

static func stable_caption(m: Dictionary) -> String:
	var stable := int(metadata(m)["stable_number"])
	var headline := "Stable №%d"%stable if stable>0 else title(m)
	return headline+"\n"+date_text(str(metadata(m)["built_at"]))

static func caption(m: Dictionary) -> String:
	return title(m)+"\n"+date_text(str(metadata(m)["built_at"]))

static func tooltip(m: Dictionary) -> String:
	var info := metadata(m)
	var n := int(info["build_number"])
	var technical := "№%d"%n if n>0 else "неизвестен"
	return stable_caption(m)+"\nКоммит: "+str(m.get("commit",""))+"\nТехническая сборка EXE: "+technical+"\nВремя завершения экспорта (UTC+3). Номер версии игры присваивается при публикации Stable."
