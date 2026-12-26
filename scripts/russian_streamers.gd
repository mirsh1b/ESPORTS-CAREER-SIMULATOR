extends RefCounted

# Public FACEIT data viewed in December 2026 (some source snapshots older).
# These are fictional game profiles, not an actual January 2026 rating snapshot.
const BASE_POPULATION := 1000
const FIRST_ID := 900000
# Retired catalog slots are permanent. Each receives a distinct newcomer.
const MEDIA_MIGRATION_KEY := "catalog_media_removed_v3"
const REMOVED_MEDIA_IDS := [
	"npc_900303","npc_900406","npc_900415",
	"npc_900350","npc_900360","npc_900363","npc_900367","npc_900373","npc_900376","npc_900414",
]
const DATA = [
	{"name":"StRoGo","base":68,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/StRoGo","source_elo":3102,"seed_elo":3100,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"m3wsu","base":82,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceitsync.com/en/ranking/faceit/ru","source_elo":4187,"seed_elo":4200,"talent":"PROMISING","reference_status":"PUBLIC_ELO","reference_kd":1.25,"reference_hs":52,"reference_adr":93.1},
	{"name":"deko","base":84,"role":"AWP","rank":0,"role_known":false,"source":"https://faceittracker.net/players/deko-_-","source_elo":3983,"seed_elo":4000,"talent":"PROMISING","reference_status":"PUBLIC_ELO","reference_kd":1.58,"reference_hs":50.1,"reference_adr":97.6},
	{"name":"ct0m","base":79,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/ct0m","source_elo":3797,"seed_elo":3800,"talent":"PROMISING","reference_status":"PUBLIC_ELO"},
	{"name":"auNkeRe","base":78,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/auNkeRe","source_elo":3700,"seed_elo":3700,"talent":"PROMISING","reference_status":"PUBLIC_ELO"},
	{"name":"kelieN","base":72,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/kelieN","source_elo":3380,"seed_elo":3400,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"kise","base":69,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/kise","source_elo":3224,"seed_elo":3200,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"STANISLAW9","base":69,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/STANISLAW9","source_elo":3186,"seed_elo":3200,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"des0ut","base":60,"role":"SUPPORT","rank":0,"role_known":false,"source":"https://faceittracker.net/players/des0ut","source_elo":2654,"seed_elo":2650,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"karavay46","base":57,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/karavay46","source_elo":2489,"seed_elo":2500,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"buster","base":49,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/buster","source_elo":2054,"seed_elo":2050,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Evelone","base":51,"role":"SUPPORT","rank":0,"role_known":false,"source":"https://faceitsync.com/ru/player/Evelone","source_elo":2123,"seed_elo":2100,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Shadowkek","base":52,"role":"RIFLER","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":2138,"seed_elo":2150,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Mokrivskyi","base":54,"role":"RIFLER","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":2310,"seed_elo":2300,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"OverDrive","base":48,"role":"IGL","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":1804,"seed_elo":1800,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Vodkaskndr","base":67,"role":"RIFLER","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":3065,"seed_elo":3050,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Skillz0r","base":63,"role":"RIFLER","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":2787,"seed_elo":2800,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Forzorezor","base":60,"role":"RIFLER","rank":0,"role_known":false,"source":"https://cs-config.com/allnews/kyousuke-i-baz-vyigrali-v-shou-matche-2-protiv-8","source_elo":2640,"seed_elo":2650,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"skywhywalker","base":73,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceittracker.net/players/skywhywalker","source_elo":3397,"seed_elo":3400,"talent":"ORDINARY","reference_status":"PUBLIC_ELO","reference_kd":1.25,"reference_hs":48.5},
	{"name":"tried","base":82,"role":"ENTRY","rank":0,"role_known":false,"source":"https://faceitsync.com/en/player/tried/encounters","source_elo":4343,"seed_elo":4200,"talent":"PROMISING","reference_status":"PUBLIC_ELO"},
	{"name":"PCH3LK1N","base":46,"role":"IGL","rank":0,"role_known":false,"source":"https://www.offstage.ru/cs2/news/prevyu-rofl-streamers-battle-format-prizovye-uchastniki-i-raspisanie-pervogo-igrovogo-dnya","source_elo":0,"seed_elo":1750,"talent":"ORDINARY","reference_status":"ESTIMATE"},
	{"name":"Recrent","base":62,"role":"RIFLER","rank":0,"role_known":false,"source":"https://fplleaderboards.com/players/Recrent","source_elo":2696,"seed_elo":2700,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"sl4m","base":53,"role":"SUPPORT","rank":0,"role_known":false,"source":"https://t.me/s/streaminside/21651?q=%23Rostikfacekid","source_elo":0,"seed_elo":2250,"talent":"ORDINARY","reference_status":"ESTIMATE"},
	{"name":"DangerLyoha","base":57,"role":"RIFLER","rank":0,"role_known":false,"source":"https://t.me/s/streaminside/22455?q=%23Baz","source_elo":0,"seed_elo":2550,"talent":"ORDINARY","reference_status":"ESTIMATE"},
	{"name":"DmitryLixxx","base":53,"role":"RIFLER","rank":0,"role_known":false,"source":"https://t.me/s/zavozzy/5553?q=%23Strogo","source_elo":0,"seed_elo":2200,"talent":"ORDINARY","reference_status":"ESTIMATE"},
	{"name":"headmashin1e","base":81,"role":"ENTRY","rank":0,"role_known":false,"source":"https://elotrack.eu/player/headmashin1e","source_elo":4151,"seed_elo":4150,"talent":"PROMISING","reference_status":"PUBLIC_ELO"},
	{"name":"baz","base":76,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceitsync.com/ru/player/baz","source_elo":3591,"seed_elo":3600,"talent":"PROMISING","reference_status":"PUBLIC_ELO"},
	{"name":"LE4Rcs","base":70,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceitsync.com/en/le4rcs","source_elo":3356,"seed_elo":3350,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"Quickhuntik","base":51,"role":"RIFLER","rank":0,"role_known":false,"source":"https://faceitsync.com/en/player/QUICKHUNTIK","source_elo":2074,"seed_elo":2050,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"},
	{"name":"ByOwl","base":43,"role":"SUPPORT","rank":0,"role_known":false,"source":"https://t.me/s/streaminside/22503?q=%23LeronBaron","source_elo":1586,"seed_elo":1600,"talent":"ORDINARY","reference_status":"PUBLIC_ELO"}
]
const Expansion = preload("res://scripts/roster_expansion.gd")
# Legacy IDs 900000..900029 are permanently reserved. Extend Expansion.DATA,
# never insert/reorder existing entries or shift this boundary.
const LEGACY_TOTAL: int = BASE_POPULATION+(Expansion.FIRST_ID-FIRST_ID)
const TOTAL: int = LEGACY_TOTAL+Expansion.COUNT

static func identity(slot: int) -> String:
	return "npc_%04d" % (FIRST_ID+slot-BASE_POPULATION)

# Canonical catalog identity for every active seed slot, including base NPCs.
static func seed_identity(slot: int) -> String:
	return "npc_%04d" % slot if slot<BASE_POPULATION else identity(slot)

static func seed_slot(id: String) -> int:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int():
		return -1
	var number := int(id.trim_prefix("npc_"))
	var slot := number if number<BASE_POPULATION else BASE_POPULATION+number-FIRST_ID
	if number>=BASE_POPULATION and number<FIRST_ID:
		return -1
	return slot if slot>=0 and slot<TOTAL and seed_identity(slot)==id else -1

static func lookup_profile(id: String) -> Dictionary:
	if not id.begins_with("npc_") or not id.trim_prefix("npc_").is_valid_int():
		return {}
	var n := int(id.trim_prefix("npc_"))-FIRST_ID
	if n>=0 and n<DATA.size():
		return DATA[n]
	var extra: Dictionary = Expansion.lookup(id)
	return extra if extra.get("category","FACEIT")!="FACEIT" else {}

static func roster_profile(id: String) -> Dictionary:
	var extra: Dictionary = Expansion.lookup(id)
	return lookup_profile(id) if extra.is_empty() else extra
