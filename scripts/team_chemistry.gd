extends RefCounted
const Special = preload("res://scripts/special_npc.gd")

# Symmetric teammate graph, independent of social friendship.
# Record: maps, wins, trades, assists, available trade opportunities,
# last played day, smoothed cooperation evidence.
const FIELD := "team_chemistry"
const NEUTRAL := 50.0
const VERSION := 1
const MAX_COUNT := 1000000
const BALANCE_VERSION := 2
const BALANCE_KEY := "team_chemistry_balance_version"

static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}

static func _number(v: Variant, fallback: float = 0.0) -> float:
	return float(v) if (v is int or v is float) and is_finite(float(v)) else fallback

static func valid_record(v: Variant) -> bool:
	if not v is Array or v.size()!=7: return false
	for x in v:
		if not (x is int or x is float) or not is_finite(float(x)): return false
	return int(v[0])>0 and int(v[0])<=MAX_COUNT and int(v[1])>=0 and int(v[1])<=int(v[0]) and int(v[2])>=0 and int(v[3])>=0 and int(v[4])>=int(v[2]) and float(v[6])>=0.0 and float(v[6])<=100.0

static func identity(c: Dictionary,p: Dictionary,official: bool = false) -> String:
	var id := str(p.get("id",""))
	if official: return id
	if id!="you":
		# A reused primary slot must not inherit the previous ranked operator's
		# cooperation scores. Keep old evidence under its original key.
		var epoch := _dict(_dict(c.get("faceit_ranked_chemistry_epochs")).get(id))
		if not epoch.is_empty():
			return "ranked@"+id+":"+str(epoch.get("serial",1))+":"+str(epoch.get("uid",""))
		# Older saves may already contain a replacement before this epoch map.
		var uid := str(p.get("faceit_account_uid",""))
		if id.begins_with("npc_") and not id.begins_with("npc_alt_") and not uid.is_empty() and uid!="faceit_primary_"+id:
			return "ranked@"+id+":legacy:"+uid
		return id
	var account := str(p.get("account_id",""))
	if account.is_empty(): account=str(_dict(c.get("faceit_accounts")).get("active","main"))
	return "you" if account in ["","main"] else "you@"+account

static func row(c: Dictionary,a: String,b: String) -> Array:
	var v: Variant = _dict(_dict(c.get(FIELD)).get(a)).get(b,[])
	return v if valid_record(v) else []

static func score(v: Array,day: int) -> float:
	if not valid_record(v): return NEUTRAL
	return _score_valid(v,day)

# Internal callers already checked the complete record. Same formula/order.
static func _score_valid(v: Array,day: int) -> float:
	var games := float(v[0])
	var quality := float(v[6])
	var evidence := (quality-50.0)*1.10
	# Familiarity cannot turn persistently poor cooperation into a buff.
	var experience := minf(8.0,games*0.4)*clampf((quality-35.0)/15.0,0.0,1.0)
	var confidence := minf(1.0,games/12.0)
	var age := maxi(0,day-int(v[5])-30)
	var retention := 1.0/(1.0+float(age)/90.0)
	return snappedf(clampf(NEUTRAL+(experience+evidence)*confidence*retention,25.0,85.0),0.1)

static func pair_score(c: Dictionary,a: String,b: String,day: int) -> float:
	var v := row(c,a,b)
	return NEUTRAL if v.is_empty() else _score_valid(v,day)

# Freeze ten identities and a tiny matrix, never the social graph.
# Joint tactical preparation contributes separately from observed match
# evidence. No fake games, trades or wins are added to the chemistry graph.
static func practice_bonus(c: Dictionary,a: String,b: String,day: int) -> float:
	var row: Dictionary=c.get("team_practice_links",{}).get(a,{}).get(b,{})
	return minf(3.0,float(row.get("minutes",0))/180.0)/(1.0+float(maxi(0,day-int(row.get("day",day))))/30.0)

static func record_practice(c: Dictionary,ids: Array,day: int,minutes: int) -> void:
	var graph: Dictionary=c.get("team_practice_links",{})
	for a in ids:
		for b in ids:
			if a==b: continue
			var links: Dictionary=graph.get(str(a),{})
			var old: Dictionary=links.get(str(b),{})
			var retained:=float(old.get("minutes",0))/(1.0+float(maxi(0,day-int(old.get("day",day))))/30.0)
			var total_minutes:=maxf(0.0,_number(old.get("total_minutes",old.get("minutes",0))))+float(maxi(0,minutes))
			links[str(b)]={"minutes":minf(540.0,retained+float(maxi(0,minutes))),"total_minutes":total_minutes,"day":day}
			graph[str(a)]=links
	c["team_practice_links"]=graph

static func freeze(c: Dictionary,lobby: Dictionary,day: int = -1) -> void:
	var roster: Array = lobby.get("ours",[])+lobby.get("theirs",[])
	if roster.size()!=10: return
	var ids: Array=[]
	var scores: Array=[]
	scores.resize(100)
	scores.fill(NEUTRAL)
	var at := int(c.get("day",1)) if day<0 else day
	var official := not str(lobby.get("pro_tier","")).is_empty() or bool(lobby.get("chemistry_official",false))
	for p in roster: ids.append(identity(c,p,official))
	for side in range(2):
		for i in range(side*5,side*5+5):
			for j in range(i+1,side*5+5):
				var value := pair_score(c,str(ids[i]),str(ids[j]),at)
				if official: value=clampf(value+practice_bonus(c,str(ids[i]),str(ids[j]),at),25.0,85.0)
				scores[i*10+j]=value
				scores[j*10+i]=value
	lobby["chemistry"]={"version":VERSION,"ids":ids,"scores":scores}

static func snapshot(c: Dictionary,lobby: Dictionary) -> Dictionary:
	var s := _dict(lobby.get("chemistry"))
	if int(s.get("version",0))==VERSION and s.get("ids") is Array and s["ids"].size()==10 and s.get("scores") is Array and s["scores"].size()==100:
		var valid := true
		for v in s["scores"]:
			if _number(v,-1.0)<25.0 or _number(v,-1.0)>85.0: valid=false
		if valid: return s
	freeze(c,lobby)
	return _dict(lobby.get("chemistry"))

static func team_mean(scores: Array,side: int) -> float:
	if scores.size()!=100: return NEUTRAL
	var sum := 0.0
	for i in range(side*5,side*5+5):
		for j in range(i+1,side*5+5): sum+=float(scores[i*10+j])
	return sum/10.0

static func factor(value: float) -> float:
	return clampf(1.0+(value-NEUTRAL)*0.005,0.875,1.175)

static func _unlink(graph: Dictionary,a: String,b: String) -> void:
	var aa := _dict(graph.get(a))
	var bb := _dict(graph.get(b))
	aa.erase(b)
	bb.erase(a)
	if aa.is_empty(): graph.erase(a)
	if bb.is_empty(): graph.erase(b)

static func _store(graph: Dictionary,a: String,b: String,v: Array,_day: int) -> void:
	if not graph.get(a) is Dictionary: graph[a]={}
	if not graph.get(b) is Dictionary: graph[b]={}
	graph[a][b]=v
	graph[b][a]=v if v.is_read_only() else v.duplicate()

# Expected counts per alive-teammate death opportunity, calibrated against
# real neutral 5v5 maps. Shrink short/low-contact maps toward neutral. Winning
# alone does not establish coordination; long maps do not farm raw assists.
static func observed(opportunities: float,trades: float,assists: float,model_version: int = 2) -> float:
	var denom := maxf(0.0,opportunities)+12.0
	var trade_signal := clampf((trades-opportunities*0.035)/denom*220.0,-18.0,24.0)
	# V3 has a single joint-action opportunity; neutral rates measured on 360
	# new-format neutral matches were 0.125-0.145 assists per opportunity.
	# Preserve actual counts, old EWMA history and legacy calibration.
	var expected_assists := 0.14 if model_version>=3 else 0.27
	var assist_signal := clampf((assists-opportunities*expected_assists)/denom*90.0,-20.0,22.0)
	return clampf(50.0+trade_signal+assist_signal,0.0,100.0)

# Optional parties are less attractive for repeatedly unsuccessful pairs.
# A deterministic, symmetric roll still permits reconciliation and variety.
# Official lineups and random matchmaking are NOT blocked by this preference.
static func willing(c: Dictionary,a: String,b: String,day: int,session: int) -> bool:
	var v := row(c,a,b)
	return willing_record(a,b,session,day,v,NEUTRAL if v.is_empty() or int(v[0])<8 else _score_valid(v,day))

# The caller has just validated this record and computed its score in the
# same synchronous decision. Do not retain it across mutations or yields.
static func willing_record(a: String,b: String,session: int,day: int,v: Array,affinity: float) -> bool:
	if Special.is_identity(a) or Special.is_identity(b):
		# No cold auto-stacks; sustained positive chemistry can earn a rare party.
		if v.is_empty() or int(v[0])<12 or affinity<70.0: return false
		var pair := [a,b]
		pair.sort()
		if posmod(("%s/%s/%d/%d/solo"%[pair[0],pair[1],day,session]).hash(),100)>=12: return false
	if v.is_empty() or int(v[0])<8 or affinity>=43.0: return true
	var ids := [a,b]
	ids.sort()
	return posmod(("%s/%s/%d/%d/chemistry-retry"%[ids[0],ids[1],day,session]).hash(),100)<25

# Only completed maps are recorded, once, on the owning thread.
static func record(c: Dictionary,result: Dictionary,day: int = -1) -> void:
	if bool(result.get("chemistry_recorded",false)): return
	var s := _dict(_dict(result.get("lobby")).get("chemistry"))
	var ids: Variant = s.get("ids")
	var evidence: Variant = result.get("chemistry_evidence")
	if not ids is Array or ids.size()!=10 or not evidence is Array or evidence.size()!=20: return
	var at := int(c.get("day",1)) if day<0 else day
	if int(c.get(BALANCE_KEY,0))<BALANCE_VERSION: normalize(c)
	var graph := _dict(c.get(FIELD))
	c[FIELD]=graph
	for e in evidence:
		if not e is Array or e.size()!=5: continue
		var i := int(e[0])
		var j := int(e[1])
		if i<0 or j>=10 or i>=j or (i<5)!=(j<5): continue
		var a := str(ids[i])
		var b := str(ids[j])
		if a.is_empty() or b.is_empty() or a==b: continue
		var opportunities := maxi(0,int(e[2]))
		var trades := clampi(int(e[3]),0,opportunities)
		var assists := maxi(0,int(e[4]))
		var v := row(c,a,b).duplicate()
		if v.is_empty(): v=[0,0,0,0,0,at,50.0]
		var won := bool(result.get("won",false))==(i<5)
		var observed_quality := observed(opportunities,trades,assists,int(result.get("round_balance_model",2)))
		# Do not resurrect all stale coordination after a single reunion map.
		var age := maxi(0,at-int(v[5])-30)
		var prior := 50.0+(float(v[6])-50.0)/(1.0+float(age)/90.0)
		v[0]=mini(MAX_COUNT,int(v[0])+1)
		v[1]=mini(int(v[0]),int(v[1])+int(won))
		v[2]=mini(MAX_COUNT,int(v[2])+trades)
		v[3]=mini(MAX_COUNT,int(v[3])+assists)
		v[4]=mini(MAX_COUNT,int(v[4])+opportunities)
		v[5]=maxi(int(v[5]),at)
		v[6]=snappedf(lerpf(prior,observed_quality,0.16),0.1)
		v.make_read_only()
		_store(graph,a,b,v,at)
	# Apply resolved conflicts to the same persistent pair graph used by matchmaking.
	for event in result.get("incidents",[]):
		var i := int(event.get("speaker_index",-1))
		var j := int(event.get("target_index",-1))
		if i<0 or j<0 or i>=10 or j>=10 or i==j or (i<5)!=(j<5): continue
		var a := str(ids[i])
		var b := str(ids[j])
		if a.is_empty() or b.is_empty() or a==b: continue
		var v := row(c,a,b).duplicate()
		if v.is_empty(): continue
		var effects: Dictionary = event.get("effects",{})
		v[6]=snappedf(clampf(float(v[6])+float(effects.get("trust",0))*0.6-float(effects.get("tension",0))*0.35,0.0,100.0),0.1)
		v.make_read_only()
		_store(graph,a,b,v,at)
	result["chemistry_recorded"]=true

static func prune(c: Dictionary,_day: int) -> void:
	# Cleanup malformed rows only. Valid old links remain available as history;
	# score() naturally fades their influence without deleting the evidence.
	var practice: Variant=c.get("team_practice_links",{})
	if practice is Dictionary:
		for a in practice.keys():
			var links: Variant=practice[a]
			if not links is Dictionary:
				practice.erase(a)
				continue
			for b in links.keys():
				var entry: Variant=links[b]
				if not entry is Dictionary:
					links.erase(b)
					continue
				var minutes: Variant=entry.get("minutes",0)
				var at: Variant=entry.get("day",0)
				if not (minutes is int or minutes is float) or not is_finite(float(minutes)) or float(minutes)<0.0 or not (at is int or at is float) or not is_finite(float(at)):
					links.erase(b)
			if links.is_empty(): practice.erase(a)
	var graph := _dict(c.get(FIELD))
	for a in graph.keys():
		var links := _dict(graph.get(a))
		for b in links.keys():
			if not valid_record(links[b]): _unlink(graph,str(a),str(b))

static func normalize(c: Dictionary) -> void:
	var migrate := int(c.get(BALANCE_KEY,0))<BALANCE_VERSION
	var raw := _dict(c.get(FIELD))
	var clean := {}
	for a in raw:
		if not a is String or a.is_empty(): continue
		var links := _dict(raw[a])
		for b in links:
			if not b is String or b.is_empty() or a>=b or not valid_record(links[b]): continue
			if _dict(raw.get(b)).get(a,[])!=links[b]: continue
			# JSON loads all numbers as floats; restore the canonical counter types.
			var v: Array=links[b].duplicate()
			for i in range(6): v[i]=int(v[i])
			# Recalibrate legacy inflated assist evidence from retained real totals.
			# Counters, last match date and identities are preserved exactly.
			if migrate:
				var maps := maxf(1.0,float(v[0]))
				v[6]=observed(float(v[4])/maps,float(v[2])/maps,float(v[3])/maps)
			v[6]=snappedf(float(v[6]),0.1)
			_store(clean,a,b,v,int(c.get("day",1)))
	c[FIELD]=clean
	c[BALANCE_KEY]=BALANCE_VERSION

static func partners(c: Dictionary,id: String,day: int,available: Variant = null) -> Array:
	var out: Array=[]
	var links := _dict(_dict(c.get(FIELD)).get(id))
	for other in links:
		# Filtering before scoring/sorting preserves the relative order of
		# every available contact; unavailable contacts cannot form a group.
		if available is Dictionary and not available.has(str(other)): continue
		var v: Variant=links[other]
		if valid_record(v): out.append({"id":str(other),"score":_score_valid(v,day),"record":v})
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a["score"]!=b["score"]: return a["score"]>b["score"]
		if a["record"][0]!=b["record"][0]: return a["record"][0]>b["record"][0]
		return a["id"]<b["id"])
	return out
