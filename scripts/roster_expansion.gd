extends RefCounted

# Stable append-only identity range. Public participation has sources.
# Elo, roles, ages and goals are simulated, never claims of current real stats.
const FIRST_ID := 900030
const Special = preload("res://scripts/special_npc.gd")
const DATA = (
	preload("res://scripts/roster/900030_900079.gd").DATA
	+ preload("res://scripts/roster/900080_900154.gd").DATA
	+ preload("res://scripts/roster/900155_900229.gd").DATA
	+ preload("res://scripts/roster/900230_900299.gd").DATA
	+ preload("res://scripts/roster/900300_900349.gd").DATA
	+ preload("res://scripts/roster/900350_900354.gd").DATA
	+ preload("res://scripts/roster/900355_900360.gd").DATA
	+ preload("res://scripts/roster/900361_900366.gd").DATA
	+ preload("res://scripts/roster/900367_900372.gd").DATA
	+ preload("res://scripts/roster/900373_900378.gd").DATA
	+ preload("res://scripts/roster/900379_900384.gd").DATA
	+ preload("res://scripts/roster/900385_900390.gd").DATA
	+ preload("res://scripts/roster/900391_900396.gd").DATA
	+ preload("res://scripts/roster/900397_900402.gd").DATA
	+ preload("res://scripts/roster/900403_900408.gd").DATA
	+ preload("res://scripts/roster/900409_900414.gd").DATA
	+ preload("res://scripts/roster/900415_900420.gd").DATA
	+ preload("res://scripts/roster/900421_900426.gd").DATA
	+ preload("res://scripts/roster/900427_900432.gd").DATA
	+ preload("res://scripts/roster/900433_900438.gd").DATA
	+ preload("res://scripts/roster/900439_900444.gd").DATA
	+ preload("res://scripts/roster/900445_900450.gd").DATA
	+ preload("res://scripts/roster/900451_900456.gd").DATA
	+ preload("res://scripts/roster/900457_900462.gd").DATA
	+ preload("res://scripts/roster/900463_900468.gd").DATA
	+ preload("res://scripts/roster/900469_900471.gd").DATA
	+ preload("res://scripts/roster/900472_900494.gd").DATA
	+ [
		{"name":"asap","category":"PRO","talent":"ORDINARY","role":"SUPPORT","base":79,"seed_elo":3100,"rank":0,"role_known":false,
			"source":"https://www.hltv.org/team/12878/bcgame",
			"ru":"asap выступает за BC.Game вместе с s1mple, Magisk, Senzu и mzinho. В стартовом составе ESPORTS CAREER SIMULATOR он играет на позиции поддержки."},
		{"name":"cobrazera","category":"PRO","talent":"ORDINARY","role":"ENTRY","base":80,"seed_elo":3150,"rank":0,"role_known":false,
			"source":"https://www.hltv.org/team/6248/the-mongolz",
			"ru":"cobrazera выступает за The MongolZ вместе с bLitz, Techno и 910. В ESPORTS CAREER SIMULATOR он начинает карьеру в составе монгольской команды."}
	]
)
# Append new profiles at the end: existing numeric IDs are permanent save keys.
const COUNT: int = 467

static func lookup(id: String) -> Dictionary:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int():
		return {}
	var n := int(id.trim_prefix("npc_"))-FIRST_ID
	return DATA[n] if n>=0 and n<COUNT and not bool(DATA[n].get("removed",false)) else {}

static func biography(id: String, ru: bool) -> Dictionary:
	var p := lookup(id)
	if p.is_empty():
		return {}
	var kind := "FICTION" if p["category"]=="FACEIT" or (p["category"]=="ATHLETE" and int(p.get("source_elo",0))==0) or Special.is_identity(id) or bool(p.get("media_pack_v1",false)) else "REFERENCE"
	var result := {"kind":kind,"text":p.get("ru" if ru else "en",p["ru"])}
	if kind=="REFERENCE":
		result["source"]=p["source"]
	return result
