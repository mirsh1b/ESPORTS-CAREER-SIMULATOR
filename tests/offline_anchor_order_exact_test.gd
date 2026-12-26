extends SceneTree
# Compare the real ranked_attempt, invitation/claim, frozen map inputs and
# RNG against the prior rebuild loop. No match or calendar day is simulated.
const Background=preload("res://scripts/faceit_world/background.gd")
const MM=Background.Matchmaking
const Queue=Background.Queue
const Parties=Background.Parties
const Accounts=Background.Accounts
const Batch=Background.Batch
const DarknetDuo=Background.DarknetDuo

func _fixture(n: int,seed_value: int,kind: int) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var people:Array=[]
	var entries:Dictionary={}
	var groups:Dictionary={}
	var day:=2
	var minute:=1083
	var now:=Queue.stamp(day,minute)
	for i in n:
		var id:="npc_%04d"%i
		var elo:=rng.randi_range(2100,2350)
		if kind==1 and i%6==0: elo=650+i*7
		if kind==2: elo=[1800,1890,1990,2000,2090,2100][i%6]
		people.append({"id":id,"name":id,"elo":elo,"skill":40.0,"preferred_role":["RIFLER","ENTRY","AWP","IGL","SUPPORT"][i%5],"condition":{"fatigue":float(i%90)},"career_life":{},"rival_targets":["npc_0001"] if i%11==0 else []})
		entries[id]={"since":now-rng.randi_range(3,29),"until":now+10}
	if kind==2:
		# Registered pair, locked preparation and a paid pair all take the
		# ordinary rebuild path until no group can affect the survivor order.
		groups["pair"]={"members":["npc_0000","npc_0001"],"target":2,"phase":"QUEUED","ready_at":now-1,"until":now+7}
		groups["break"]={"members":["npc_0002","npc_0003"],"target":2,"phase":"BREAK","ready_at":now+3,"until":now+7}
		people[4]["darknet_duo_partner"]="npc_0005"
		people[4]["elo"]=people[5]["elo"]
	if kind==3:
		# A second physical-owner projection forces fallback, even if the
		# old selector eventually finds only one of its accounts.
		var alias:Dictionary=people[0].duplicate(true)
		alias["id"]="npc_alt_0000_1"
		alias["name"]="alias"
		people.append(alias)
	if kind==4:
		# Real refusals and expired tickets still take the authoritative
		# path; equal age/rating stresses the rotating priority/ID order.
		for p in people:
			p["elo"]=2000
			entries[p.id]["since"]=now-18
		for i in range(0,n,7): entries[people[i].id]["until"]=now
	return {"day":day,"calendar":{"minute":minute},"faceit_players":people,"shared_faceit_queue":{"entries":entries,"serial":posmod(seed_value,97)},"underground_lfg":{"groups":groups,"cooldown":{},"tick":-1}}

func _run(c:Dictionary,seed_value:int,optimized:bool) -> Array:
	var players:Array=c.faceit_players.filter(func(p):return not DarknetDuo.loan(p))
	var loans:Array=c.faceit_players.filter(func(p):return DarknetDuo.loan(p))
	var day:int=c.day
	var minute:int=c.calendar.minute
	var now:=Queue.stamp(day,minute)
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var accepted:Array=[]
	var attempted:Dictionary={}
	var trace:Array=[]
	var started:=Time.get_ticks_usec()
	var anchor_order:Background.OfflineAnchorOrder=null
	var anchors:Array=[]
	var cursor:=0
	var initial_fast:=false
	if optimized:
		anchor_order=Background.OfflineAnchorOrder.new()
		anchor_order.rebuild(c,players,loans,now)
		initial_fast=anchor_order.reuse
	else:
		anchors=MM.ranked_anchors(c,players,loans,now)
	while players.size()>=9 or players.size()+loans.size()>=10:
		var search:Dictionary
		if optimized:
			search=anchor_order.next(c)
			if search.is_empty(): break
		else:
			if cursor>=anchors.size(): break
			search=anchors[cursor]
			cursor+=1
			if attempted.has(search.key): continue
			attempted[search.key]=true
		var assembled:=Parties.ranked_attempt(c,search,players,loans,[],day,minute,rng,[],null,false)
		trace.append([search.key,rng.state])
		if assembled.is_empty(): continue
		var lobby:Dictionary={"ours":assembled.ours,"theirs":assembled.theirs,"party_groups":assembled.party_groups}
		var rejected:=Queue.invite(c,lobby,day,minute)
		trace.append([lobby.ours.map(func(p):return p.id),lobby.theirs.map(func(p):return p.id),lobby.party_groups,rejected,rng.state])
		if not rejected.is_empty():
			players=players.filter(func(p):return Queue.queued(c,str(p.id)))
			loans=loans.filter(func(p):return Queue.queued(c,str(p.id)))
			if optimized: anchor_order.rebuild(c,players,loans,now)
			else:
				anchors=MM.ranked_anchors(c,players,loans,now)
				cursor=0
			continue
		Queue.consume(c,lobby,now)
		var selected:Dictionary={}
		for p in lobby.ours+lobby.theirs: selected[Accounts.owner_id(str(p.id))]=true
		players=players.filter(func(p):return not selected.has(Accounts.owner_id(str(p.id))))
		loans=loans.filter(func(p):return not selected.has(Accounts.owner_id(str(p.id))))
		if optimized: anchor_order.accepted(c,players,loans,now)
		else:
			anchors=MM.ranked_anchors(c,players,loans,now)
			cursor=0
		var map_name:String=Background.Attributes.MAPS[rng.randi_range(0,Background.Attributes.MAPS.size()-1)]
		var job:=Batch.job(lobby.ours,lobby.theirs,map_name,int(rng.randi()),c)
		job.lobby["party_groups"]=lobby.party_groups
		# Include immutable identity and all actual frozen combat parameters.
		accepted.append(job)
	if optimized: attempted=anchor_order.attempted
	return [Time.get_ticks_usec()-started,accepted,trace,rng.state,c,attempted,initial_fast]

func _initialize() -> void:
	var tests:=0
	var rooms:=0
	var refusals:=0
	for n in [30,100,180]:
		var base_us:Array=[]
		var opt_us:Array=[]
		for k in range(7):
			for kind in range(5):
				var seed_value:=791*k+13*kind+7
				var before:=_fixture(n,seed_value,kind)
				var after:=before.duplicate(true)
				var a:Array
				var b:Array
				if k%2==0:
					a=_run(before,seed_value,false)
					b=_run(after,seed_value,true)
				else:
					b=_run(after,seed_value,true)
					a=_run(before,seed_value,false)
				assert(a.slice(1,6)==b.slice(1,6),"Offline anchors changed rooms, RNG or state")
				assert(JSON.stringify(a.slice(1,6),"",false,true)==JSON.stringify(b.slice(1,6),"",false,true),"Offline anchor serialization order changed")
				assert(b[6]==(n>=64 and kind not in [2,3]))
				rooms+=a[1].size()
				refusals+=int(Queue.state(before)["declined"])
				tests+=1
				if kind==0:
					base_us.append(a[0]);opt_us.append(b[0])
		base_us.sort();opt_us.sort()
		print("OFFLINE_ANCHOR_PHASE queue=",n," comparisons=",tests," actual selection/claim us (7 pairs, no groups): ",base_us," -> ",opt_us)
	assert(rooms>0 and refusals>0)
	print("PASS real ranked_attempt/invite/consume/job parity: ",tests," fixtures, accepted rooms=",rooms,", refusals=",refusals)
	quit()
