extends RefCounted


static func fresh_career() -> Dictionary:
	return {
		"player_name": "ROOKIE",
		"elo": 650,
		"skill": 34.0,
		"matches": 0,
		"wins": 0,
		"losses": 0,
		"streak": 0,
		"day": 1,
		"live_faceit": {},
		"shared_faceit_queue": {},
		"faceit_accounts": {},
		"aim_hub": {},
		"cybershoke": {},
		"faceit_moderation": {},
		"account_buyers_initialized": false,
		"living_world": {},
		"history": [],
		"faceit_players": [],
		"faceit_history": [],
		"last_match": {},
		"stats_totals": {},
		"map_stats": {},
		"match_archive": [],
		"peak_elo": 650,
		"pro_career": {},
		"skin_market": {},
		"faceit_social": {},
		"faceit_season": {},
		"tournaments": {},
		"single_region_migrated": false,
		"preferred_role": "ENTRY",
		"role_choice_confirmed": false,
		"role_skills": {},
		"role_matches": {},
		"condition": {}
	}


static func tier_for_elo(elo: int) -> String:
	if elo >= 2100:
		return "T1"
	if elo >= 1750:
		return "T2"
	if elo >= 1400:
		return "T3"
	if elo >= 1000:
		return "SEMI-PRO"
	return "ROOKIE"


static func next_target(elo: int) -> Dictionary:
	if elo < 1400:
		return {"tier": "T3", "elo": 1400, "floor": 650}
	if elo < 1750:
		return {"tier": "T2", "elo": 1750, "floor": 1400}
	if elo < 2100:
		return {"tier": "T1", "elo": 2100, "floor": 1750}
	return {"tier": "T1", "elo": 2100, "floor": 2100}


# Valve VRS snapshot 2026-01-05; ratings and tiers are game balancing values.
const SCENE_ROSTERS: Array[Dictionary] = [
		{
			"tier": "T3",
			"threshold": 1400,
			"subtitle": "CHALLENGER CIRCUIT",
			"teams": [
				{
					"name": "K27",
					"tag": "POL",
					"rating": 79,
					"star": "kashl1d",
					"players": [
						"kashl1d",
						"qw1nk1",
						"relaxxie",
						"X5G7V",
						"xeedo"
					],
					"vrs_rank": 33,
					"vrs_points": 1365
				},
				{
					"name": "9INE",
					"tag": "LBC",
					"rating": 79,
					"star": "bnox",
					"players": [
						"bnox",
						"cej0t",
						"kraghen",
						"raalz",
						"shield"
					],
					"vrs_rank": 34,
					"vrs_points": 1358
				},
				{
					"name": "BIG",
					"tag": "NTH",
					"rating": 78,
					"star": "FreeZe",
					"players": [
						"FreeZe",
						"gr1ks",
						"JDC",
						"prosus",
						"tabseN"
					],
					"vrs_rank": 35,
					"vrs_points": 1334
				},
				{
					"name": "ECSTATIC",
					"tag": "VRS036",
					"rating": 78,
					"star": "acoR",
					"players": [
						"acoR",
						"Anlelele",
						"nut nut",
						"sirah",
						"TMB"
					],
					"vrs_rank": 36,
					"vrs_points": 1327
				},
				{
					"name": "Monte",
					"tag": "VRS037",
					"rating": 77,
					"star": "afro",
					"players": [
						"afro",
						"AZUWU",
						"Bymas",
						"Gizmy",
						"ryu"
					],
					"vrs_rank": 37,
					"vrs_points": 1305
				},
				{
					"name": "Fluxo",
					"tag": "VRS038",
					"rating": 77,
					"star": "arT",
					"players": [
						"arT",
						"decenty",
						"kye",
						"Lucaozy",
						"zevy"
					],
					"vrs_rank": 38,
					"vrs_points": 1303
				},
				{
					"name": "ENCE",
					"tag": "VRS039",
					"rating": 76,
					"star": "myltsi",
					"players": [
						"myltsi",
						"Neityu",
						"podi",
						"rigoN",
						"sdy"
					],
					"vrs_rank": 39,
					"vrs_points": 1294
				},
				{
					"name": "SINNERS",
					"tag": "VRS040",
					"rating": 76,
					"star": "beastik",
					"players": [
						"beastik",
						"kisserek",
						"Pepo",
						"SHOCK",
						"stressarN"
					],
					"vrs_rank": 40,
					"vrs_points": 1289
				},
				{
					"name": "BESTIA",
					"tag": "VRS041",
					"rating": 75,
					"star": "buda",
					"players": [
						"buda",
						"cass1n",
						"Noktse",
						"timo",
						"tomaszin"
					],
					"vrs_rank": 41,
					"vrs_points": 1288
				},
				{
					"name": "Alliance",
					"tag": "VRS042",
					"rating": 75,
					"star": "avid",
					"players": [
						"avid",
						"eraa",
						"poiii",
						"twist",
						"upE"
					],
					"vrs_rank": 42,
					"vrs_points": 1285
				},
				{
					"name": "Friendly Campers",
					"tag": "VRS043",
					"rating": 74,
					"star": "bajmi",
					"players": [
						"bajmi",
						"moonwalk",
						"olimp",
						"reiko",
						"SaMey"
					],
					"vrs_rank": 43,
					"vrs_points": 1282
				},
				{
					"name": "CYBERSHOKE",
					"tag": "VRS044",
					"rating": 74,
					"star": "alpha",
					"players": [
						"alpha",
						"bl1x1",
						"glowiing",
						"notineki",
						"zorte"
					],
					"vrs_rank": 44,
					"vrs_points": 1279
				},
				{
					"name": "Lynn Vision",
					"tag": "VRS045",
					"rating": 73,
					"star": "C4LLM3SU3",
					"players": [
						"C4LLM3SU3",
						"EmiliaQAQ",
						"Starry",
						"Westmelon",
						"z4kr"
					],
					"vrs_rank": 45,
					"vrs_points": 1271
				},
				{
					"name": "Oramond",
					"tag": "VRS046",
					"rating": 73,
					"star": "AntyVirus",
					"players": [
						"AntyVirus",
						"fanatyk",
						"Frontsiderr",
						"SpavaQu",
						"suonko"
					],
					"vrs_rank": 46,
					"vrs_points": 1264
				},
				{
					"name": "Inner Circle",
					"tag": "VRS047",
					"rating": 72,
					"star": "cairne",
					"players": [
						"cairne",
						"Dawy",
						"Flierax",
						"onic",
						"zeRRoFIX"
					],
					"vrs_rank": 47,
					"vrs_points": 1262
				},
				{
					"name": "Sharks",
					"tag": "VRS048",
					"rating": 72,
					"star": "doc",
					"players": [
						"doc",
						"gafolo",
						"koala",
						"maxxkor",
						"rdnzao"
					],
					"vrs_rank": 48,
					"vrs_points": 1258
				}
			]
		},
		{
			"tier": "T2",
			"threshold": 1750,
			"subtitle": "ADVANCED LEAGUE",
			"teams": [
				{
					"name": "HEROIC",
					"tag": "VNT",
					"rating": 88,
					"star": "Alkaren",
					"players": [
						"Alkaren",
						"LNZ",
						"nilo",
						"xfl0ud",
						"yxngstxr"
					],
					"vrs_rank": 17,
					"vrs_points": 1566
				},
				{
					"name": "paiN",
					"tag": "CDF",
					"rating": 87,
					"star": "biguzera",
					"players": [
						"biguzera",
						"dav1deuS",
						"dgt",
						"nqz",
						"snow"
					],
					"vrs_rank": 18,
					"vrs_points": 1559
				},
				{
					"name": "FUT",
					"tag": "ZHR",
					"rating": 87,
					"star": "cmtry",
					"players": [
						"cmtry",
						"dem0n",
						"dziugss",
						"Krabeni",
						"lauNX"
					],
					"vrs_rank": 19,
					"vrs_points": 1559
				},
				{
					"name": "Ninjas in Pyjamas",
					"tag": "VRS020",
					"rating": 86,
					"star": "Maden",
					"players": [
						"Maden",
						"r1nkle",
						"sjuush",
						"Snappi",
						"xKacpersky"
					],
					"vrs_rank": 20,
					"vrs_points": 1546
				},
				{
					"name": "Passion UA",
					"tag": "VRS021",
					"rating": 86,
					"star": "Grim",
					"players": [
						"Grim",
						"hallzerk",
						"JT",
						"Kvem",
						"nicx"
					],
					"vrs_rank": 21,
					"vrs_points": 1546
				},
				{
					"name": "SAW",
					"tag": "VRS022",
					"rating": 85,
					"star": "Ag1l",
					"players": [
						"Ag1l",
						"aragornN",
						"krazy",
						"MUTiRiS",
						"story"
					],
					"vrs_rank": 22,
					"vrs_points": 1526
				},
				{
					"name": "NRG",
					"tag": "VRS023",
					"rating": 85,
					"star": "br0",
					"players": [
						"br0",
						"Jeorge",
						"nitr0",
						"oSee",
						"Sonic"
					],
					"vrs_rank": 23,
					"vrs_points": 1489
				},
				{
					"name": "GamerLegion",
					"tag": "VRS024",
					"rating": 84,
					"star": "hypex",
					"players": [
						"hypex",
						"REZ",
						"Snax",
						"Tauson",
						"ztr"
					],
					"vrs_rank": 24,
					"vrs_points": 1485
				},
				{
					"name": "Imperial",
					"tag": "VRS025",
					"rating": 84,
					"star": "chelo",
					"players": [
						"chelo",
						"noway",
						"skullz",
						"try",
						"VINI"
					],
					"vrs_rank": 25,
					"vrs_points": 1482
				},
				{
					"name": "BetBoom",
					"tag": "VRS026",
					"rating": 83,
					"star": "ArtFr0st",
					"players": [
						"ArtFr0st",
						"Boombl4",
						"d1Ledez",
						"Magnojez",
						"S1ren"
					],
					"vrs_rank": 26,
					"vrs_points": 1477
				},
				{
					"name": "Gentle Mates",
					"tag": "VRS027",
					"rating": 82,
					"star": "alex",
					"players": [
						"alex",
						"dav1g",
						"MartinezSa",
						"mopoz",
						"sausol"
					],
					"vrs_rank": 27,
					"vrs_points": 1474
				},
				{
					"name": "HOTU",
					"tag": "VRS028",
					"rating": 82,
					"star": "dukefissura",
					"players": [
						"dukefissura",
						"frontales",
						"kAlash",
						"mizu",
						"n0rb3r7"
					],
					"vrs_rank": 28,
					"vrs_points": 1467
				},
				{
					"name": "M80",
					"tag": "VRS029",
					"rating": 81,
					"star": "JBa",
					"players": [
						"JBa",
						"Lake",
						"s1n",
						"slaxz-",
						"Swisher"
					],
					"vrs_rank": 29,
					"vrs_points": 1464
				},
				{
					"name": "fnatic",
					"tag": "VRS030",
					"rating": 81,
					"star": "blameF",
					"players": [
						"blameF",
						"fEAR",
						"jackasmo",
						"jambo",
						"KRIMZ"
					],
					"vrs_rank": 30,
					"vrs_points": 1434
				},
				{
					"name": "EYEBALLERS",
					"tag": "VRS031",
					"rating": 80,
					"star": "bobeksde",
					"players": [
						"bobeksde",
						"dex",
						"JW",
						"maxster",
						"Ro1f"
					],
					"vrs_rank": 31,
					"vrs_points": 1383
				},
				{
					"name": "FlyQuest",
					"tag": "VRS032",
					"rating": 80,
					"star": "INS",
					"players": [
						"INS",
						"jks",
						"nettik",
						"regali",
						"Vexite"
					],
					"vrs_rank": 32,
					"vrs_points": 1374
				},
				{
					"name": "BC.Game",
					"tag": "BCG",
					"rating": 82,
					"star": "s1mple",
					"players": ["s1mple", "Magisk", "asap", "Senzu", "mzinho"],
					"vrs_rank": 49,
					"vrs_points": 0
				}
			]
		},
		{
			"tier": "T1",
			"threshold": 2100,
			"subtitle": "PREMIER STAGE",
			"teams": [
				{
					"name": "FURIA",
					"tag": "VRS001",
					"rating": 96,
					"star": "FalleN",
					"players": [
						"FalleN",
						"KSCERATO",
						"molodoy",
						"YEKINDAR",
						"yuurih"
					],
					"vrs_rank": 1,
					"vrs_points": 1995
				},
				{
					"name": "Vitality",
					"tag": "AUR",
					"rating": 95,
					"star": "ropz",
					"players": [
						"apEX",
						"flameZ",
						"mezii",
						"ropz",
						"ZywOo"
					],
					"vrs_rank": 2,
					"vrs_points": 1986
				},
				{
					"name": "Falcons",
					"tag": "VRX",
					"rating": 95,
					"star": "m0NESY",
					"players": [
						"kyousuke",
						"kyxsan",
						"m0NESY",
						"NiKo",
						"TeSeS"
					],
					"vrs_rank": 3,
					"vrs_points": 1892
				},
				{
					"name": "Spirit",
					"tag": "NVP",
					"rating": 94,
					"star": "donk",
					"players": [
						"chopper",
						"donk",
						"sh1ro",
						"tN1R",
						"zweih"
					],
					"vrs_rank": 4,
					"vrs_points": 1849
				},
				{
					"name": "Natus Vincere",
					"tag": "VRS005",
					"rating": 94,
					"star": "Aleksib",
					"players": [
						"Aleksib",
						"b1t",
						"iM",
						"makazze",
						"w0nderful"
					],
					"vrs_rank": 5,
					"vrs_points": 1848
				},
				{
					"name": "MOUZ",
					"tag": "VRS006",
					"rating": 93,
					"star": "Brollan",
					"players": [
						"Brollan",
						"Jimpphat",
						"Spinx",
						"torzsi",
						"xertioN"
					],
					"vrs_rank": 6,
					"vrs_points": 1841
				},
				{
					"name": "FaZe",
					"tag": "VRS007",
					"rating": 93,
					"star": "broky",
					"players": [
						"broky",
						"frozen",
						"jcobbb",
						"karrigan",
						"Twistzz"
					],
					"vrs_rank": 7,
					"vrs_points": 1803
				},
				{
					"name": "The MongolZ",
					"tag": "VRS008",
					"rating": 92,
					"star": "910",
					"players": [
						"910",
						"bLitz",
						"controlez",
						"cobrazera",
						"Techno"
					],
					"vrs_rank": 8,
					"vrs_points": 1786
				},
				{
					"name": "Aurora",
					"tag": "VRS009",
					"rating": 92,
					"star": "jottAAA",
					"players": [
						"jottAAA",
						"MAJ3R",
						"Wicadia",
						"woxic",
						"XANTARES"
					],
					"vrs_rank": 9,
					"vrs_points": 1721
				},
				{
					"name": "B8",
					"tag": "VRS010",
					"rating": 91,
					"star": "alex666",
					"players": [
						"alex666",
						"esenthial",
						"headtr1ck",
						"kensizor",
						"npl"
					],
					"vrs_rank": 10,
					"vrs_points": 1713
				},
				{
					"name": "Legacy",
					"tag": "VRS011",
					"rating": 91,
					"star": "dumau",
					"players": [
						"dumau",
						"latto",
						"lux",
						"n1ssim",
						"saadzin"
					],
					"vrs_rank": 11,
					"vrs_points": 1665
				},
				{
					"name": "G2",
					"tag": "VRS012",
					"rating": 90,
					"star": "HeavyGod",
					"players": [
						"HeavyGod",
						"huNter-",
						"malbsMd",
						"MATYS",
						"SunPayus"
					],
					"vrs_rank": 12,
					"vrs_points": 1663
				},
				{
					"name": "Liquid",
					"tag": "VRS013",
					"rating": 90,
					"star": "EliGE",
					"players": [
						"EliGE",
						"NAF",
						"NertZ",
						"siuhy",
						"ultimate"
					],
					"vrs_rank": 13,
					"vrs_points": 1620
				},
				{
					"name": "3DMAX",
					"tag": "VRS014",
					"rating": 89,
					"star": "bodyy",
					"players": [
						"bodyy",
						"Ex3rcice",
						"Graviti",
						"Lucky",
						"Maka"
					],
					"vrs_rank": 14,
					"vrs_points": 1610
				},
				{
					"name": "Astralis",
					"tag": "VRS015",
					"rating": 89,
					"star": "device",
					"players": [
						"device",
						"HooXi",
						"jabbi",
						"phzy",
						"Staehr"
					],
					"vrs_rank": 15,
					"vrs_points": 1592
				},
				{
					"name": "PARIVISION",
					"tag": "VRS016",
					"rating": 88,
					"star": "AW",
					"players": [
						"AW",
						"BELCHONOKK",
						"Jame",
						"nota",
						"xiELO"
					],
					"vrs_rank": 16,
					"vrs_points": 1571
				}
			]
		}
	]


# The catalog is only the seed. Never cache a career's promoted clubs globally.
const TIER_CYCLE_KEY := "club_tier_cycle_v1"
const _NO_CYCLE := {}
const TOP_TIER_SIZE := 10

static func tier_for_rank(rank: int) -> String:
	if rank<1: return ""
	if rank<=TOP_TIER_SIZE: return "T1"
	return "T2" if rank<=2*TOP_TIER_SIZE else "T3"

static func tier_cycle(c: Dictionary) -> Dictionary:
	var cups: Variant = c.get("tournaments",_NO_CYCLE)
	if not cups is Dictionary: return _NO_CYCLE
	var cycle: Variant = cups.get(TIER_CYCLE_KEY,_NO_CYCLE)
	return cycle if cycle is Dictionary else _NO_CYCLE

static func current_tier(c: Dictionary,tag: String,fallback: String="") -> String:
	var tiers: Variant = tier_cycle(c).get("tiers",_NO_CYCLE)
	if tag=="BCG" and tiers is Dictionary and not tiers.has(tag): return "T2"
	return str(tiers.get(tag,fallback)) if tiers is Dictionary else fallback

# Round-robin fixtures use the saved order, never the UI's sort order.
static func division_slots(c: Dictionary,tier: String,fallback: Array) -> Array:
	var slots: Variant = tier_cycle(c).get("slots",_NO_CYCLE)
	if slots is Dictionary and slots.get(tier) is Array:
		if tier=="T2" and slots[tier].size()==16 and not tier_cycle(c).get("tiers",{}).has("BCG"):
			return slots[tier]+["BCG"]
		return slots[tier]
	return fallback

static func scene_rosters(c: Dictionary={}) -> Array[Dictionary]:
	var result: Array[Dictionary] = SCENE_ROSTERS.duplicate(true)
	var cycle:=tier_cycle(c)
	if not cycle.has("slots"): return result
	var by_tag := {}
	for division in result:
		for team in division.teams: by_tag[team.tag] = team
	for division in result:
		var order := division_slots(c,division.tier,[])
		var expected: int = division.teams.size()
		if cycle.get("ranked",false):
			expected = club_tags().size()-2*TOP_TIER_SIZE if division.tier=="T3" else TOP_TIER_SIZE
		if order.size()!=expected: return SCENE_ROSTERS.duplicate(true)
		division.teams.resize(expected)
		for i in order.size():
			var tag := str(order[i])
			if not by_tag.has(tag) or current_tier(c,tag)!=division.tier: return SCENE_ROSTERS.duplicate(true)
			division.teams[i] = by_tag[tag]
			by_tag.erase(tag)
	return result

# Display names only. Stable IDs remain the keys for saves, logos, filters and simulation.
static var _club_display_names: Dictionary = {}

static func club_display_name(tag: String) -> String:
	if tag.is_empty(): return "—"
	if tag=="FREE": return "Свободный агент"
	if _club_display_names.is_empty():
		var names := {}
		for division in SCENE_ROSTERS:
			for club in division["teams"]:
				names[str(club["tag"])]=str(club["name"])
		_club_display_names=names
	return str(_club_display_names.get(tag,tag))

static func club_display_names(tags: Array) -> PackedStringArray:
	var names := PackedStringArray()
	for tag in tags: names.append(club_display_name(str(tag)))
	return names

# Old saved event messages sometimes contain opaque VRS identifiers.
# Match whole tokens only, leaving numbers, player names and unrelated text alone.
static func display_club_event(value: String) -> String:
	if not value.contains("VRS"): return value
	var pattern := RegEx.new()
	if pattern.compile("\\bVRS[0-9]{3}\\b")!=OK: return value
	var result := value
	var matches := pattern.search_all(value)
	for i in range(matches.size()-1,-1,-1):
		var hit: RegExMatch=matches[i]
		var tag := hit.get_string()
		var title := club_display_name(tag)
		if title!=tag: result=result.substr(0,hit.get_start())+title+result.substr(hit.get_end())
	return result

static var _club_tag_cache: Array[String] = []

static func club_tags() -> Array[String]:
	# The catalog is immutable; callers may still edit their own returned array.
	if _club_tag_cache.is_empty():
		var tags: Array[String]=[]
		for division in SCENE_ROSTERS:
			for club in division["teams"]:
				tags.append(str(club["tag"]))
		# Publish only the finished immutable value; concurrent readers never
		# see a partially appended catalog during save normalization.
		_club_tag_cache=tags
	return _club_tag_cache.duplicate()


# Static resource catalog: construct the immutable lookup once, not the
# full league on each single-club request. All callers own their copy.
static var _club_catalog: Dictionary={}
static var _club_catalog_lock:=Mutex.new()

static func scene_club(tag: String,c: Dictionary={}) -> Dictionary:
	_club_catalog_lock.lock()
	if _club_catalog.is_empty():
		var catalog: Dictionary={}
		for division in SCENE_ROSTERS:
			for entry in division["teams"]:
				var id:=str(entry["tag"])
				if catalog.has(id): continue
				var owned: Dictionary=entry.duplicate(true)
				owned["tier"]=division["tier"]
				owned["threshold"]=division["threshold"]
				catalog[id]=owned
		_club_catalog=catalog
	var template: Dictionary=_club_catalog.get(tag,{})
	_club_catalog_lock.unlock()
	var result: Dictionary = template.duplicate(true)
	if not result.is_empty() and not c.is_empty():
		var tier := current_tier(c,tag,str(result.tier))
		if tier!=result.tier:
			for division in SCENE_ROSTERS:
				if division.tier!=tier: continue
				result.tier = tier
				result.threshold = division.threshold
				break
	return result
