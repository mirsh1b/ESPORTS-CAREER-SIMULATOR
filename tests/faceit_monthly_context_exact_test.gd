extends SceneTree
# Exact value and serialization parity for one accepted board's ladder context.
# This test records only synthetic rows, never runs/simulates games or days.
const L=preload("res://scripts/faceit_monthly_ladder.gd")
const Accounts=L.Accounts
const Moderation=L.Moderation

func _fixture(kind: int,cards: int) -> Dictionary:
	var people:Array=[]
	var maps:Dictionary={}
	var c={"day":31,"faceit_players":people,"profile_match_archive":{"maps":maps},"faceit_moderation":{"bans":{"npc_0001":32}}}
	for i in 10:
		var p:Dictionary={"id":"npc_%04d"%i,"name":"fixture","elo":1550+i*10,"career_life":{"club":"PRO" if i%4==0 else ""}}
		if kind!=0:
			if i==6: p["retired_day"]=20
			if i==7: p["retired"]=true
			if i==8: p["faceit_no_account"]=true
			if i==9: p["darknet_contract"]=true
		people.append(p)
	for j in range(1,cards+1):
		# Real date boundaries including finish at first minute of new month;
		# old rows without finished_at keep their actual fallback date.
		if j%3!=0: maps[str(j)]={"day":31,"finished_at":31*1440+(j%15) if j%2==0 else 30*1440+(j%15)}
		else: maps[str(j)]={"day":31}
	if kind==2: c["monthly_faceit_ladder"]={"months":{},"archive":{},"closed_through":L.month(31)-1,"income":0}
	if kind==3: c["_world_generation_active"]=true
	if kind==4:
		var s:=L.state(c)
		s["closed_through"]=L.month(31)
	if kind==5:
		# All ineligible, so neither branch may trigger state repair.
		for p in people: p["faceit_no_account"]=true
	return c

func _run(c:Dictionary,count: int,fast:bool,dirty:bool=false) -> Array:
	var outcomes:=PackedByteArray()
	var started:=Time.get_ticks_usec()
	for j in range(1,count+1):
		var match_id:=str(j)
		var ctx:=L.RecordContext.new(c,31,match_id) if fast else null
		for i in 10:
			var p:Dictionary=c.faceit_players[i]
			var id:String=p.id
			if dirty and i==5: id="npc_alt_0005_1"
			var won:=bool((i+j)%2)
			# Interleave a live Elo change exactly as ordinary settlement does.
			p["elo"]+=1 if won else -1
			var accepted:=L.record(c,p,id,won,31,match_id,ctx) if fast else _reference_record(c,p,id,won,31,match_id)
			outcomes.append(int(accepted))
			if dirty:
				# Duplicates, alternate/replaced identities and repeated callbacks
				# must preserve the original high-water semantics.
				var replay:=L.record(c,p,id,won,31,match_id,ctx) if fast else _reference_record(c,p,id,won,31,match_id)
				outcomes.append(int(replay))
	return [Time.get_ticks_usec()-started,outcomes]

func _check(a:Dictionary,b:Dictionary,av:Array,bv:Array) -> void:
	assert(av[1]==bv[1] and a==b and JSON.stringify(a,"",false,true)==JSON.stringify(b,"",false,true),"Monthly ladder context changed result or serialization")

func _initialize() -> void:
	for kind in range(6):
		var a:=_fixture(kind,24)
		var b:=a.duplicate(true)
		_check(a,b,_run(a,24,false,true),_run(b,24,true,true))
		if kind in [3,5]: assert(not a.has("monthly_faceit_ladder"))
		print("LADDER_CONTEXT_PHASE dirty_fixture=",kind)
	# Reusing a view on the wrong career/map must not reuse its completion date.
	var old:=_fixture(0,2)
	var ctx:=L.RecordContext.new(old,31,"1")
	L.record(old,old.faceit_players[0],"npc_0000",true,31,"1",ctx)
	var a:=old.duplicate(true)
	var b:=old.duplicate(true)
	assert(L.record(a,a.faceit_players[0],"npc_0000",true,31,"2",ctx)==_reference_record(b,b.faceit_players[0],"npc_0000",true,31,"2"))
	assert(a==b and JSON.stringify(a,"",false,true)==JSON.stringify(b,"",false,true))
	var before:Array=[]
	var after:Array=[]
	for i in 7:
		var c:=_fixture(0,300)
		L.state(c)
		var candidate:=c.duplicate(true)
		var base: Array
		var fast: Array
		if i%2==0:
			base=_run(c,300,false)
			fast=_run(candidate,300,true)
		else:
			fast=_run(candidate,300,true)
			base=_run(c,300,false)
		_check(c,candidate,base,fast)
		before.append(base[0]);after.append(fast[0])
	before.sort();after.sort()
	print("PASS monthly ladder exact states and serialization; median us, 7 alternating pairs (3000 records per pair): ",before," -> ",after)
	quit()

# Frozen individual-call baseline.
static func _reference_record(c: Dictionary,p: Dictionary,id: String,won: bool,day: int,match_id: String) -> bool:
	if day<1 or bool(c.get("_world_generation_active",false)) or not match_id.is_valid_int() or int(match_id)<=0: return false
	var player_name: String
	var elo: int
	var open_ok: bool
	if id=="you":
		if not L.human_eligible(c,true) or Accounts.active_id(c)!="main" or not Accounts.signed_in(c): return false
		player_name=Accounts.nickname(c)
		elo=int(c.get("elo",650))
		open_ok=L.human_eligible(c)
	else:
		if id!=str(p.get("id","")) or not L.npc_eligible(p,true) or bool(p.get("darknet_contract",false)): return false
		player_name=str(p.get("faceit_name",p.get("name",id)))
		elo=int(p.get("elo",650))
		open_ok=L.npc_eligible(p)
	var serial:=int(match_id)
	var card: Dictionary=c.get("profile_match_archive",{}).get("maps",{}).get(match_id,{})
	var completion:=L._completion_day(card,day)
	if Moderation.banned(c,id,completion): return false
	var s:=L.state(c,serial)
	var key:=L.month(completion)
	if key<=int(s["closed_through"]): return false
	var k:=str(key)
	var global_rows:=L._month_rows(s["global_months"],k)
	var open_row: Dictionary=s["months"].get(k,{}).get(id,{})
	# A previously accepted GLOBAL match cannot be replayed into OPEN after
	# the player leaves a club. The legacy OPEN high-water mark also protects
	# records whose detailed GLOBAL evidence was pruned.
	if serial<=maxi(int(global_rows.get(id,{}).get("serial",0)),int(open_row.get("serial",0))): return false
	L._add(global_rows,id,player_name,elo,won,serial)
	if open_ok: L._add(L._month_rows(s["months"],k),id,player_name,elo,won,serial)
	return true
