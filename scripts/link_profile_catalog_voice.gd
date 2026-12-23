extends RefCounted

# Public roster data is used as editorial context only. These are fictional
# game goals, not documented real intentions or psychological assessments.
# Canonical person IDs prevent renamed/sold FACEIT accounts from taking a voice.
const Lore = preload("res://scripts/player_lore_catalog.gd")
const Expansion = preload("res://scripts/roster_expansion.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const GOALS := preload("res://scripts/link_voice/goals.gd").GOALS
const RESEARCH := preload("res://scripts/link_voice/research.gd").RESEARCH
const ROLE_FOCUS := preload("res://scripts/link_voice/reactions.gd").ROLE_FOCUS
const CATEGORY_GOALS := preload("res://scripts/link_voice/reactions.gd").CATEGORY_GOALS
const REACTIONS := preload("res://scripts/link_voice/reactions.gd").REACTIONS
const PRO_SIGNATURES := preload("res://scripts/link_voice/signatures.gd").PRO_SIGNATURES
const METHODS := [["через разбор своих ошибок","by reviewing my own mistakes"],["через постоянную практику","through consistent practice"],["с упором на дисциплину","with a focus on discipline"],["с вниманием к деталям","with attention to detail"],["через работу над таймингами","by working on timings"],["через осознанную подготовку","through deliberate preparation"],["без погони за красивой статистикой","without chasing flashy stats"],["с упором на качество решений","with a focus on decision quality"]]

static func profile(person: Dictionary) -> Dictionary:
	var id := str(person.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return {}
	# New generations are fictional even when a handle matches a public figure.
	if person.has("debut_day") and not Lore.REFERENCE.has(id) and Expansion.lookup(id).is_empty() and Streamers.lookup_profile(id).is_empty(): return {}
	var record := Expansion.lookup(id)
	if not record.is_empty():
		var category := str(record.get("category",""))
		if CATEGORY_GOALS.has(category): return {"id":id,"name":record["name"],"role":record.get("role","RIFLER"),"category":category,"source":record.get("source","")}
		return {}
	var base := Streamers.lookup_profile(id)
	if not base.is_empty(): return {"id":id,"name":base["name"],"role":base.get("role","RIFLER"),"category":"STREAMER","source":base.get("source","")}
	if not Lore.REFERENCE.has(id): return {}
	var row: Array=Lore.REFERENCE[id]
	if not CATEGORY_GOALS.has(row[3]): return {}
	return {"id":id,"name":row[0],"role":row[4],"category":row[3],"source":row[2]}

static func _role(person: Dictionary,record: Dictionary) -> String:
	var role := str(person.get("role",person.get("preferred_role",record.get("role","RIFLER")))).to_upper()
	if role=="AWPER": role="AWP"
	return role if ROLE_FOCUS.has(role) else str(record.get("role","RIFLER"))

static func style(person: Dictionary,fallback: String) -> String:
	var record := profile(person)
	var row: Array=RESEARCH.get(str(record.get("id","")),[])
	return str(row[0]) if not row.is_empty() else fallback

static func phrase(person: Dictionary,topic: String,seed: int,language: String) -> String:
	var record := profile(person)
	if record.is_empty(): return ""
	var id: String=record["id"]
	var lang := 0 if language=="ru" else 1
	var signature := (id+"/link-profile-focus-v2").hash()
	var authored: Array=RESEARCH.get(id,[])
	# Preserve specific researched themes, but alternate with role and career
	# goals so an individual does not repeat one catchphrase every week.
	if not authored.is_empty() and posmod(seed,3)!=2:
		var group := 3 if topic=="WIN" else 4 if topic=="LOSS" else 2
		return str(authored[group][lang])
	if REACTIONS.has(topic) and posmod(seed,3)!=0:
		var responses: Array=REACTIONS[topic]
		return str(responses[posmod(signature+seed,responses.size())][lang])
	var goal: Array=GOALS.get(id,[])
	if not goal.is_empty() and posmod(seed,3)==0: return str(goal[lang])
	var role := _role(person,record)
	var pool: Array=ROLE_FOCUS.get(role,ROLE_FOCUS["RIFLER"])
	var fixed := int(PRO_SIGNATURES.get(id,-1))
	if fixed>=0:
		# Two stable independent dimensions plus a fixed training approach;
		# rotate weekly between the signature and context-specific reactions.
		var primary: Array=pool[fixed%8]
		var method: Array=METHODS[(fixed>>6)%8]
		var career: Array=CATEGORY_GOALS[record["category"]][(fixed>>3)%8]
		if posmod(seed,4)==0: return str(career[lang])
		if posmod(seed,4) in [1,2]: return ("Хочу " if lang==0 else "Want to ")+str(primary[lang])+" "+str(method[lang])
	var focus: Array=pool[posmod(signature+(seed>>2),pool.size())]
	if posmod(seed,4)!=3:
		return ("Хочу " if lang==0 else "Want to ")+str(focus[lang])
	var category_pool: Array=CATEGORY_GOALS[record["category"]]
	return str(category_pool[posmod((id+"/link-career-goal-v2").hash()+seed,category_pool.size())][lang])
