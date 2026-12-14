extends RefCounted
const ClubMaps = preload("res://scripts/pro_club_maps.gd")
const IdentityEvidence = preload("res://scripts/identity_pro_evidence.gd")
const Dossier = preload("res://scripts/identity_pro_dossier.gd")

# One compact record per official map; no FACEIT, trials or training.
# Layout: ID, nickname, side, kills, deaths, assists, damage, HS, KAST rounds, rating, role.
const MAX_MAPS := 6000
const ID := 0
const NAME := 1
const SIDE := 2
const K := 3
const D := 4
const A := 5
const DMG := 6
const HS := 7
const KAST := 8
const RATING := 9
const ROLE := 10
# Broadcast scoreboard fields are appended so existing archived rows stay readable.
const MULTI := 11
const OPENING_WINS := 12
const OPENING_LOSSES := 13
const CLUTCH_WINS := 14
const FLASH_ASSISTS := 15

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("pro_stats",{}) if c.get("pro_stats",{}) is Dictionary else {}
	if not s.get("maps") is Array:
		s["maps"] = []
	if not s.has("serial"):
		s["serial"] = 0
	if not s.has("discarded"):
		s["discarded"] = 0
	c["pro_stats"] = s
	return s

# Lineups use primary FACEIT ratings. Missing accounts never get a default badge.
static func lineup_elo(person: Dictionary) -> int:
	if bool(person.get("faceit_no_account",false)) or person.has("retired_day"): return -1
	var value: Variant=person.get("elo")
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)!=floorf(float(value)): return -1
	return int(value) if int(value)>=100 else -1

static func record(c: Dictionary,result: Dictionary,day: int,tag_a: String,tag_b: String,tier: String,event_name: String,ours: Array=[],theirs: Array=[],ended_at: int=-1) -> bool:
	if not IdentityEvidence.board_valid(result.get("scoreboard")): return false
	var board: Array = result["scoreboard"]
	if (not ours.is_empty() or not theirs.is_empty()) and not IdentityEvidence.lineup_valid(board,ours,theirs): return false
	var a_score := int(result.get("our_score",0))
	var b_score := int(result.get("enemy_score",0))
	var rounds := a_score+b_score
	if board.size() != 10 or rounds <= 0 or a_score == b_score or tag_a == tag_b:
		return false
	var played_rounds: Array = result.get("rounds",[]) if result.get("rounds",[]) is Array else []
	# Per-player additions are derived from the actual ordered round events.
	# Keep them separate from the public row until identity/side validation passes.
	var individual: Array = []
	for i in range(board.size()):
		individual.append({"clutch_wins":0,"flash_assists":0})
	for raw_round in played_rounds:
		if not raw_round is Dictionary: continue
		for raw_event in raw_round.get("events",[]):
			if not raw_event is Dictionary: continue
			var actor := int(raw_event.get("actor",-1))
			if actor<0 or actor>=individual.size(): continue
			var detail: Dictionary=individual[actor]
			match str(raw_event.get("type","")):
				"clutch": detail["clutch_wins"]=int(detail["clutch_wins"])+1
				"flash": detail["flash_assists"]=int(detail["flash_assists"])+1
			individual[actor]=detail
	var killfeed: Array = []
	var feed_round := played_rounds.size()
	if not played_rounds.is_empty():
		var final_round: Dictionary=played_rounds.back()
		for raw_event in final_round.get("events",[]):
			if not raw_event is Dictionary: continue
			var kind := str(raw_event.get("type",""))
			if kind not in ["kill","flash","grenade","assist"]: continue
			var actor := int(raw_event.get("actor",-1))
			var target := int(raw_event.get("target",-1))
			if actor<0 or actor>=board.size(): continue
			if kind=="kill" and (target<0 or target>=board.size()): continue
			var flags := (1 if bool(raw_event.get("headshot",false)) else 0) | (2 if bool(raw_event.get("trade",false)) else 0)
			killfeed.append([kind,actor,target,flags,str(raw_event.get("weapon",""))])
	var seen := {}
	var sides := [0,0]
	var rows: Array = []
	for player_index in range(board.size()):
		var p: Dictionary=board[player_index]
		var id := str(p.get("id",""))
		var side := int(p.get("team",-1))
		if id.is_empty() or seen.has(id) or side not in [0,1] or not p.has("rating"):
			return false
		seen[id] = true
		sides[side] += 1
		var detail: Dictionary=individual[player_index]
		rows.append([id,str(p.get("name",id)),side,int(p.get("kills",0)),int(p.get("deaths",0)),int(p.get("assists",0)),int(p.get("damage",0)),int(p.get("headshots",0)),int(p.get("kas",0)),float(p["rating"]),str(p.get("role","")),int(p.get("multi",0)),int(p.get("opening_win",0)),int(p.get("opening_loss",0)),int(detail.get("clutch_wins",0)),int(detail.get("flash_assists",0))])
	if sides != [5,5]:
		return false
	var s := state(c)
	s["serial"] = int(s["serial"])+1
	var map_record := {"id":int(s["serial"]),"day":day,"a":tag_a,"b":tag_b,"tier":tier,"event":event_name,"map":str(result.get("map","")),"score_a":a_score,"score_b":b_score,"rounds":rounds,"overtime_rules_version":int(result.get("overtime_rules_version",2)),"rating_model_version":int(result.get("rating_model_version",1)),"rows":rows,"person_evidence_version":1 if not ours.is_empty() and not theirs.is_empty() else 0}
	map_record["killfeed"]={"round":feed_round,"events":killfeed}
	# Keep the original day and compact row format for dossier/history compatibility.
	# Capture only the settled map's clock and its own validated starting lineups.
	if ended_at>=0: map_record["ended_at"]=ended_at
	var ratings: Dictionary={}
	for member in ours+theirs:
		# The simulation supplies a nominal ELO even if the hero sold all accounts.
		if member["id"]=="you" and c.get("faceit_accounts",{}).get("own",{}).is_empty(): continue
		var points:=lineup_elo(member)
		if points>=100: ratings[str(member["id"])]=points
	if not ratings.is_empty(): map_record["faceit_elo"]=ratings
	s["maps"].append(map_record)
	if s["maps"].size() > MAX_MAPS:
		var excess: int = s["maps"].size()-MAX_MAPS
		ClubMaps.before_drop(s,excess,maxi(day,int(c.get("day",day))))
		s["maps"] = s["maps"].slice(excess)
		s["discarded"] = int(s["discarded"])+excess
	return true

static func filtered(c: Dictionary,days: int = 0,tier: String = "",map_name: String = "",event_name: String = "",team: String = "") -> Array:
	return filter_validated(Dossier.valid_maps(c),int(c.get("day",1)),days,tier,map_name,event_name,team)

static func filter_validated(validated: Array,day: int,days: int=0,tier: String="",map_name: String="",event_name: String="",team: String="") -> Array:
	var result: Array = []
	var cutoff := day-days+1
	for m in validated:
		if days > 0 and int(m.get("day",0)) < cutoff:
			continue
		if not tier.is_empty() and m.get("tier","") != tier:
			continue
		if not map_name.is_empty() and m.get("map","") != map_name:
			continue
		if not event_name.is_empty() and str(m.get("event","")) != event_name:
			continue
		if not team.is_empty() and team!=str(m.get("a","")) and team!=str(m.get("b","")):
			continue
		result.append(m)
	return result

static func rankings(maps: Array,minimum: int = 1,query: String = "",sort_key: String = "rating",team_filter: String = "") -> Array:
	return _ranked(maps,false,minimum,query,sort_key,team_filter)

const NO_RANK_ROWS: Array=[]

# The player history supplies one existing (map,row) pair per entry. Use
# the identical aggregation without cloning each map or replacing its rows.
static func _ranked(entries: Array,personal: bool,minimum: int,query: String,sort_key: String,team_filter: String) -> Array:
	var totals := {}
	var length:=entries.size()
	var restrict_team:=not team_filter.is_empty()
	for i in length:
		# Preserve the old chronological accumulation, including the last
		# recorded nickname and the exact floating-point addition order.
		var entry: Dictionary=entries[length-1-i if personal else i]
		var m: Dictionary=entry["match"] if personal else entry
		var rows: Array=NO_RANK_ROWS if personal else m["rows"]
		var rounds := int(m.get("rounds",0))
		var home:=str(m.get("a",""))
		var away:=str(m.get("b",""))
		var home_won:=int(m.get("score_a",0))>int(m.get("score_b",0))
		for j in (1 if personal else rows.size()):
			var p: Variant=entry["row"] if personal else rows[j]
			if not p is Array or p.size()<11: continue
			var id:=str(p[ID])
			var home_side:=int(p[SIDE])==0
			var tag:=home if home_side else away
			if restrict_team and tag!=team_filter: continue
			var nickname:=str(p[NAME])
			var found: Variant=totals.get(id)
			var t: Dictionary
			if found==null:
				t={"id":id,"name":nickname,"teams":{},"maps":0,"rounds":0,"kills":0,"deaths":0,"assists":0,"damage":0,"hs":0,"kas":0,"rating_sum":0.0,"wins":0}
				totals[id]=t
			else:
				t=found
			t["name"] = nickname
			t["teams"][tag] = true
			t["maps"] += 1
			t["rounds"] += rounds
			t["kills"] += int(p[K])
			t["deaths"] += int(p[D])
			t["assists"] += int(p[A])
			t["damage"] += int(p[DMG])
			t["hs"] += int(p[HS])
			t["kas"] += int(p[KAST])
			t["rating_sum"] += float(p[RATING])
			t["wins"] += int(home_side==home_won)
	var result: Array = []
	for t in totals.values():
		t["avg_kills"] = float(t["kills"])/maxf(1.0,float(t["maps"]))
		t["rating"] = float(t["rating_sum"])/maxf(1.0,float(t["maps"]))
		t["kd"] = float(t["kills"])/maxf(1.0,float(t["deaths"]))
		t["diff"] = int(t["kills"])-int(t["deaths"])
		t["adr"] = float(t["damage"])/maxf(1.0,float(t["rounds"]))
		t["kast"] = 100.0*float(t["kas"])/maxf(1.0,float(t["rounds"]))
		t["kpr"] = float(t["kills"])/maxf(1.0,float(t["rounds"]))
		t["dpr"] = float(t["deaths"])/maxf(1.0,float(t["rounds"]))
		t["hs_pct"] = 100.0*float(t["hs"])/maxf(1.0,float(t["kills"]))
		result.append(t)
	return select_rankings(result,minimum,query,sort_key)

static func select_rankings(totals: Array,minimum: int=1,query: String="",sort_key: String="rating") -> Array:
	var result: Array=[]
	var needle:=query.to_lower()
	for t in totals:
		if int(t["maps"])<minimum or (not needle.is_empty() and not str(t["name"]).to_lower().contains(needle)): continue
		result.append(t)
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var av := float(a.get(sort_key,a["rating"]))
		var bv := float(b.get(sort_key,b["rating"]))
		if not is_equal_approx(av,bv):
			return av > bv
		if int(a["maps"]) != int(b["maps"]):
			return int(a["maps"]) > int(b["maps"])
		return str(a["id"]) < str(b["id"]))
	return result

static func player_maps(maps: Array,id: String,team_filter: String = "",order_by_archive_day: bool = true) -> Array:
	var result: Array = []
	for m in maps:
		for p in m["rows"]:
			if p is Array and p.size() >= 11 and str(p[ID]) == id:
				if team_filter.is_empty() or str(m["a"] if int(p[SIDE])==0 else m["b"]) == team_filter:
					result.append({"match":m,"row":p})
				break
	if order_by_archive_day:
		result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var am: Dictionary = a["match"]
			var bm: Dictionary = b["match"]
			return int(am["day"])>int(bm["day"]) if int(am["day"])!=int(bm["day"]) else int(am["id"])>int(bm["id"]))
	return result

# Same order as player_maps(): recorded archive day, then map serial.
# This is only the existing small preview; the profile still reads every map.
static func recent_player_maps(validated: Array,id: String,team_filter: String,limit: int) -> Array:
	var recent: Array=[]
	if limit<=0: return recent
	for i in range(validated.size()-1,-1,-1):
		var m: Dictionary=validated[i]
		var day:=int(m["day"])
		var serial:=int(m["id"])
		var place:=recent.size()
		while place>0:
			var prior: Dictionary=recent[place-1]["match"]
			var prior_day:=int(prior["day"])
			var prior_id:=int(prior["id"])
			if day==prior_day and serial==prior_id:
				return player_maps(validated,id,team_filter).slice(0,limit)
			if day<prior_day or (day==prior_day and serial<prior_id): break
			place-=1
		# Most archived rows precede the displayed five. There is no need to
		# visit all ten participants of a map that cannot enter the preview.
		if place>=limit: continue
		for p in m["rows"]:
			if not p is Array or p.size()<11 or str(p[ID])!=id: continue
			if team_filter.is_empty() or str(m["a"] if int(p[SIDE])==0 else m["b"])==team_filter:
				recent.insert(place,{"match":m,"row":p})
				if recent.size()>limit: recent.pop_back()
			break
	return recent

static func groups(maps: Array,key: String) -> Array:
	var entries := {}
	var by_team:=key=="team"
	for m in maps:
		var tags: Array=[m["a"],m["b"]] if by_team else [m["event"]]
		# A validated team pair is distinct. Retain the former per-tag walk
		# for a raw/legacy pair that cannot safely be split into two clubs.
		var split_people: bool=by_team and tags[0] is String and tags[1] is String and tags[0]!=tags[1]
		var home_people: Variant=null
		var away_people: Variant=null
		for side in tags.size():
			var tag: Variant=tags[side]
			var key_name := str(tag)
			if not entries.has(key_name): entries[key_name]={"name":key_name,"maps":0,"wins":0,"last_day":0,"rounds":0,"players":{}}
			var p: Dictionary=entries[key_name]
			p["maps"] += 1
			if key=="event":
				# A reused event title can cover more than one tier. Do not invent one.
				var tier:=str(m.get("tier",""))
				p["tier"]=tier if p.get("tier",tier)==tier else ""
			p["rounds"] += int(m["rounds"])
			p["last_day"] = maxi(int(p["last_day"]),int(m["day"]))
			if by_team:
				p["wins"] += int((tag==m["a"])==(int(m["score_a"])>int(m["score_b"])))
			if split_people:
				if side==0: home_people=p["players"]
				else: away_people=p["players"]
			else:
				for row in m["rows"]:
					if not by_team or (m["a"] if int(row[SIDE])==0 else m["b"])==tag:
						p["players"][str(row[ID])] = true
		if split_people:
			for row in m["rows"]:
				var people: Dictionary=home_people if int(row[SIDE])==0 else away_people
				people[str(row[ID])]=true
	var out: Array = entries.values()
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if int(a["last_day"]) != int(b["last_day"]):
			return int(a["last_day"]) > int(b["last_day"])
		return str(a["name"]) < str(b["name"]))
	return out


# History is keyed by stable official player IDs, including transferred/retired players.
static func player_won(entry: Dictionary) -> bool:
	var m: Dictionary = entry["match"]
	return (int(entry["row"][SIDE])==0)==(int(m["score_a"])>int(m["score_b"]))

static func history(played: Array,day: int,period: int,map_name: String,outcome: String,order: String) -> Array:
	var result: Array = []
	for entry in played:
		var m: Dictionary = entry["match"]
		if period>0 and int(m["day"])<day-period+1: continue
		if not map_name.is_empty() and str(m["map"])!=map_name: continue
		if outcome=="win" and not player_won(entry): continue
		if outcome=="loss" and player_won(entry): continue
		result.append(entry)
	if order=="rating":
		result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var ar := float(a["row"][RATING])
			var br := float(b["row"][RATING])
			if not is_equal_approx(ar,br): return ar>br
			var am: Dictionary = a["match"]
			var bm: Dictionary = b["match"]
			return int(am["day"])>int(bm["day"]) if int(am["day"])!=int(bm["day"]) else int(am["id"])>int(bm["id"]))
	return result

static func player_summary(played: Array) -> Dictionary:
	var result := _ranked(played,true,1,"","rating","")
	return result[0] if not result.is_empty() else {}

static func roster(c: Dictionary) -> Array:
	var index := {"you":str(c.get("player_name","you"))}
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or not IdentityEvidence.person_id(p.get("id")) or p.has("retired_day"): continue
		var id: String=p["id"]
		if id=="you": continue
		index[id]=str(p.get("name",id)) if not index.has(id) else ""
	var result: Array=[]
	var memberships := Dossier.memberships(c)
	for id in memberships:
		var claim: Dictionary=memberships[id]
		if claim.get("status")!="ACTIVE" or str(index.get(id,"")).is_empty(): continue
		result.append({"id":id,"name":index[id],"team":claim["team"],"role":claim["role"]})
	return result
