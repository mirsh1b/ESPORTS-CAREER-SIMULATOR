extends RefCounted
const RatingV2 = preload("res://scripts/match_rating_v2.gd")

# Public account graph: one edge per follower and target, stored compactly.
# No fabricated starting followers; real settled matches earn recognition.
const TOP_LIMIT := 300
const MAX_RESPECT := 8.0
static var live_preflight_enabled := OS.get_environment("NR_LIVE_FOLLOW_PREFLIGHT")!="0"

static func key(c: Dictionary,id: String) -> String:
	return "you:"+str(c.get("faceit_accounts",{}).get("active","main")) if id=="you" else id

static func graph(c: Dictionary) -> Dictionary:
	return c.get("faceit_followers",{}) if c.get("faceit_followers",{}) is Dictionary else {}

# Account transfers move both sides of the graph; no new follower is minted.
# The transient key is the permanent account UID, never a physical person.
static func move_account(c: Dictionary,old_key: String,new_key: String) -> void:
	if old_key.is_empty() or new_key.is_empty() or old_key==new_key: return
	var g:=graph(c)
	if g.is_empty(): return
	if g.has(old_key):
		var edges: Dictionary=g[old_key]
		var destination: Dictionary=g.get(new_key,{})
		for source in edges:
			if source!=new_key: destination[source]=mini(int(destination.get(source,edges[source])),int(edges[source]))
		g.erase(old_key)
		destination.erase(old_key)
		destination.erase(new_key)
		if not destination.is_empty(): g[new_key]=destination
	for target in g.keys():
		var edges: Dictionary=g[target]
		if not edges.has(old_key): continue
		var since:=int(edges[old_key])
		edges.erase(old_key)
		if str(target)!=new_key: edges[new_key]=mini(int(edges.get(new_key,since)),since)
		if edges.is_empty(): g.erase(target)

static func count(c: Dictionary,id: String) -> int:
	var edges: Dictionary = graph(c).get(id,{})
	return edges.size()

static func bonus(c: Dictionary,id: String) -> float:
	return minf(MAX_RESPECT,2.0*log(1.0+float(count(c,id))/5.0))

# Per-settlement only. Collect the requested ratings while applying the
# account filters, not in a second pass over every retained dictionary.
class _RankScan:
	var wanted: Dictionary
	var targets: Dictionary={}
	var elos:=PackedInt64Array()
	var duplicate_id:=false

static func _rank_entries(c: Dictionary,scan: _RankScan=null) -> Array:
	var entries: Array=[]
	var retired: Dictionary=c.get("npc_generations",{}).get("retired",{})
	var people: Array=c.get("faceit_players",[])
	var aliases: Array=c.get("faceit_accounts",{}).get("npc",{}).values()
	var own: Array=[{"id":"you","elo":int(c.get("elo",650))}]
	var wanted: Dictionary=scan.wanted if scan!=null else {}
	var pack:=wanted.size()>1
	var ratings:=PackedInt64Array()
	if pack: ratings.resize(people.size()+aliases.size()+1)
	# Keep physical owners, aliases, then the human account, in that order.
	for source in [people,aliases,own]:
		var primary:=is_same(source,people)
		var alternate:=is_same(source,aliases)
		for entry in source:
			if primary and (bool(entry.get("faceit_no_account",false)) or entry.has("retired_day")): continue
			if alternate and retired.has(str(entry.get("owner",""))): continue
			var id:=str(entry["id"])
			if primary and retired.has(id): continue
			if scan!=null:
				if pack: ratings[entries.size()]=int(entry["elo"])
				if wanted.has(id):
					if scan.targets.has(id):
						scan.duplicate_id=true
						return entries
					scan.targets[id]=int(entry["elo"])
			entries.append(entry)
	if pack:
		ratings.resize(entries.size())
		scan.elos=ratings
	return entries

static func ranks(c: Dictionary) -> Dictionary:
	var entries := _rank_entries(c)
	entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a["elo"])>int(b["elo"]) if int(a["elo"])!=int(b["elo"]) else str(a["id"])<str(b["id"]))
	var out := {}
	for i in range(mini(TOP_LIMIT,entries.size())):
		out[str(entries[i]["id"])]=i+1
	return out

# Exactly the same post-settlement ladder positions as ranks(), but only
# for players whose performance can earn followers. Do not retain a cache
# between matches: ELO and account ownership may change at every settlement.
# Public callers retain the original broad rank lookup. Settlement may ask
# only for ranks that could actually generate a follower under the rating model.
static func match_ranks(c: Dictionary,result: Dictionary,reward_only: bool = false) -> Dictionary:
	var board: Array = result.get("scoreboard",[])
	if board.size()!=10 or int(result.get("round_count",result.get("rounds",[]).size()))<12:
		return {}
	var wanted := {}
	for row in board:
		var minimum := minimum_rating(RatingV2.version_of(row)) if reward_only else 1.30
		if not float(row.get("rating",0.0))<minimum:
			wanted[str(row.get("id",""))]=true
	return _match_ranks_for(c,wanted)

static func _match_ranks_for(c: Dictionary,wanted: Dictionary) -> Dictionary:
	if wanted.is_empty(): return {}
	var scan:=_RankScan.new()
	scan.wanted=wanted
	var entries:=_rank_entries(c,scan)
	if scan.duplicate_id:
		var all:=ranks(c)
		var fallback: Dictionary={}
		for key in wanted:
			if all.has(key): fallback[key]=all[key]
		return fallback
	var targets:=scan.targets
	var elos:=scan.elos
	var out := {}
	if targets.is_empty(): return out
	# The original early exit is faster for a lone below-cutoff candidate.
	if targets.size()==1:
		for id in targets:
			var elo := int(targets[id])
			var rank := 1
			for entry in entries:
				var other := int(entry["elo"])
				if other>elo or (other==elo and str(entry["id"])<str(id)):
					rank+=1
					if rank>TOP_LIMIT: break
			if rank<=TOP_LIMIT: out[id]=rank
		return out
	elos.sort()
	for id in targets:
		var elo := int(targets[id])
		var upper := elos.bsearch(elo,false)
		var rank := 1+elos.size()-upper
		if rank>TOP_LIMIT: continue
		# Only a visible tie requires the original lexicographic ID comparison.
		if upper-elos.bsearch(elo,true)>1:
			for entry in entries:
				if int(entry["elo"])==elo and str(entry["id"])<str(id): rank+=1
				if rank>TOP_LIMIT: break
		if rank<=TOP_LIMIT: out[id]=rank
	return out

static func minimum_rating(version: int) -> float:
	return 1.42 if version==RatingV2.CURRENT else 1.30

static func chance(rank: int,rating: float,won: bool,is_mvp: bool,rounds: int,version: int=RatingV2.LEGACY) -> float:
	# Fixed threshold shift from held-out V4 data, not a change to the earned rating.
	var minimum := minimum_rating(version)
	if rank<1 or rank>TOP_LIMIT or rounds<12 or rating<minimum:
		return 0.0
	var visibility := 1.0+0.9*float(TOP_LIMIT-rank)/float(TOP_LIMIT-1)
	var quality := clampf((rating-(minimum-0.05))*0.20,0.0,0.18)
	return clampf((quality+(0.025 if won else 0.0)+(0.035 if is_mvp else 0.0))*visibility,0.0,0.50)

static func _owner(id: String) -> String:
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()==4:
			return "npc_"+parts[2]
	return "you" if id.begins_with("you:") else id

static func _follow_roll(day: int,seed: int,target: String,source: String) -> float:
	return float(posmod(("%d/%d/%s/%s/follow" % [day,seed,target,source]).hash(),100000))/100000.0

static func follows(c: Dictionary,target: String,source: String) -> bool:
	return graph(c).get(target,{}).has(source)

static func set_follow(c: Dictionary,target: String,source: String,enabled: bool,day: int) -> bool:
	if target.is_empty() or source.is_empty() or _owner(target)==_owner(source):
		return false
	var g := graph(c)
	var edges: Dictionary = g.get(target,{})
	if enabled:
		if edges.has(source):
			return false
		edges[source]=day
	else:
		if not edges.has(source):
			return false
		edges.erase(source)
	if edges.is_empty():
		g.erase(target)
	else:
		g[target]=edges
	c["faceit_followers"]=g
	return true

# Run only during actual FACEIT settlement. Spectators are not invented:
# every new NPC follower was one of the other nine real match participants.
static func observe(c: Dictionary,result: Dictionary,eligible: Dictionary,day: int) -> Array:
	var board: Array = result.get("scoreboard",[])
	var gained: Array = []
	if board.size()!=10:
		return gained
	var rounds := int(result.get("round_count",result.get("rounds",[]).size()))
	var best := -1.0
	for row in board:
		best = maxf(best,float(row.get("rating",0.0)))
	var s: Dictionary = c.get("faceit_social",{})
	var seed := int(result.get("seed",0))
	for row in board:
		var id := str(row.get("id",""))
		var rank := int(eligible.get(id,0))
		var rating := float(row.get("rating",0.0))
		var won := bool(result.get("won",false))==(int(row.get("team",0))==0)
		var probability := chance(rank,rating,won,is_equal_approx(rating,best),rounds,RatingV2.version_of(row))
		if probability<=0.0:
			continue
		var target := key(c,id)
		for other in board:
			var source_id := str(other.get("id",""))
			# The human decides their own follows; never subscribe on their behalf.
			if source_id=="you" or _owner(source_id)==_owner(target):
				continue
			if id=="you" and (source_id in s.get("blocked",[]) or source_id in s.get("muted",[])):
				continue
			if follows(c,target,source_id):
				continue
			var roll := _follow_roll(day,seed,target,source_id)
			var adjusted := probability*(1.0 if int(other.get("team",0))==int(row.get("team",0)) else 0.65)
			if roll<adjusted and set_follow(c,target,source_id,true,day) and id=="you":
				gained.append(source_id)
	return gained

static var native_live_ranks:=OS.get_environment("NR_LIVE_NATIVE_RANKS")!="0"

# Keep the reference rank lookup for legacy accounts, duplicate target IDs
# and old native modules. No rating or eligibility survives this call.
static func _live_ranks(c: Dictionary,wanted: Dictionary) -> Variant:
	if wanted.is_empty() or wanted.size()>10 or not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_ranks_v1"): return null
	var ids:=wanted.keys()
	var slots: Dictionary={}
	for i in ids.size(): slots[ids[i]]=i
	var extra: Array=c.get("faceit_accounts",{}).get("npc",{}).values()
	extra.append({"id":"you","elo":int(c.get("elo",650))})
	var retired: Dictionary=c.get("npc_generations",{}).get("retired",{})
	var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_ranks_v1",c.get("faceit_players",[]),extra,retired,slots)
	if not raw is PackedFloat64Array or raw.size()!=ids.size()*2: return null
	var out: Dictionary={}
	for i in ids.size():
		var slot:=int(raw[2*i])
		var rank:=int(raw[2*i+1])
		if slot==-1 and rank==0: continue
		if slot<0 or slot>=ids.size() or rank<1: return null
		if rank<=TOP_LIMIT: out[ids[slot]]=rank
	return out

# Only post-settlement LIVE uses this preflight. Rank 1 is the most visible
# rank under chance(); a deterministic pair whose existing draw cannot win
# there cannot earn a follow at any actual rank. No draw or outcome changes.
# Carry surviving pair draws into publication instead of hashing them twice.
static func observe_live(c: Dictionary,result: Dictionary,day: int) -> Array:
	if not live_preflight_enabled: return observe(c,result,match_ranks(c,result,true),day)
	var board: Array=result.get("scoreboard",[])
	var rounds:=int(result.get("round_count",result.get("rounds",[]).size()))
	if board.size()!=10 or rounds<12: return []
	var best: float=-1.0
	for row in board:
		var rating:=float(row.get("rating",0.0))
		if not is_finite(rating): return observe(c,result,match_ranks(c,result,true),day)
		best=maxf(best,rating)
	var seed:=int(result.get("seed",0))
	var social: Dictionary=c.get("faceit_social",{})
	var current_edges:=graph(c)
	var wanted: Dictionary={}
	var contenders: Array=[]
	for row in board:
		var id:=str(row.get("id",""))
		var rating:=float(row.get("rating",0.0))
		var version:=RatingV2.version_of(row)
		var side:=int(row.get("team",0))
		var won:=bool(result.get("won",false))==(side==0)
		var mvp:=is_equal_approx(rating,best)
		var ceiling:=chance(1,rating,won,mvp,rounds,version)
		if ceiling<=0.0: continue
		var target:=key(c,id)
		var physical:=_owner(target)
		var existing: Variant=current_edges.get(target,{})
		if not existing is Dictionary: return observe(c,result,match_ranks(c,result,true),day)
		var pairs: Array=[]
		for other in board:
			var source:=str(other.get("id",""))
			if source=="you" or _owner(source)==physical or existing.has(source): continue
			if id=="you" and (source in social.get("blocked",[]) or source in social.get("muted",[])): continue
			var scale:=1.0 if int(other.get("team",0))==side else 0.65
			var roll:=_follow_roll(day,seed,target,source)
			if roll<ceiling*scale: pairs.append([source,roll,scale])
		if pairs.is_empty(): continue
		wanted[id]=true
		contenders.append([id,target,rating,version,won,mvp,pairs])
	if wanted.is_empty(): return []
	var live_ranks: Variant=_live_ranks(c,wanted) if native_live_ranks else null
	var ranks_now: Dictionary=live_ranks if live_ranks is Dictionary else _match_ranks_for(c,wanted)
	var gained: Array=[]
	# Preserve the original scoreboard traversal order at both sides of
	# each edge. The rank probe does not mutate career state or following.
	for contender in contenders:
		var id: String=contender[0]
		var probability:=chance(int(ranks_now.get(id,0)),contender[2],contender[4],contender[5],rounds,contender[3])
		if probability<=0.0: continue
		for pair in contender[6]:
			if float(pair[1])<probability*float(pair[2]) and set_follow(c,contender[1],pair[0],true,day) and id=="you":
				gained.append(pair[0])
	return gained
