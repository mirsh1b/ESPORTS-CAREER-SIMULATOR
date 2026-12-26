extends SceneTree
const T=preload("res://scripts/team_life.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const Roles=preload("res://scripts/role_system.gd")
var failures:=0

func _check(v:bool,label:String)->void:
	if not v:
		failures+=1
		printerr("TEAM OWNER FAIL ",label)

func _first(players:Array)->Dictionary:
	var first:Dictionary={}
	for p in players:
		if not first.has(str(p.id)): first[str(p.id)]=p
	return first

func _scope(players:Array)->Dictionary:
	return {"players":players,"size":players.size(),"first":_first(players)}

func _lookup(c:Dictionary,ids:Array,scope:Variant)->Array:
	var rows:Array=[]
	for id in ids: rows.append(T._planning_owner(c,str(id),scope))
	return rows

func _same_rows(a:Array,b:Array)->bool:
	if a.size()!=b.size(): return false
	for i in a.size():
		if a[i].is_empty() and b[i].is_empty(): continue
		if not is_same(a[i],b[i]): return false
	return true

func _run()->void:
	# A canonical slot wins over an earlier duplicate; a noncanonical ID
	# instead uses the earliest row, including old shifted/retired careers.
	var players:Array=[{"id":"npc_0001","mark":"early"},{"id":"npc_0001","mark":"canonical"},{"id":"npc_8000","mark":"first"},{"id":"npc_8000","mark":"last"}]
	var c:Dictionary={"faceit_players":players,"npc_generations":{"retired":{"npc_4321":{"id":"npc_4321"}}}}
	var scope:=_scope(players)
	var ids:Array=["npc_0001","npc_alt_0001_1","npc_8000","npc_4321","missing"]
	_check(_same_rows(_lookup(c,ids,null),_lookup(c,ids,scope)),"canonical/duplicate/alias/retired/missing")
	await process_frame
	players[0]={"id":"npc_8000","mark":"new earliest"}
	scope.clear()
	_check(_same_rows(_lookup(c,ids,null),_lookup(c,ids,scope)),"rebuild after frame")
	var new_players:Array=[{"id":"npc_8000","mark":"new array"}]
	c.faceit_players=new_players
	_check(_same_rows(_lookup(c,ids,null),_lookup(c,ids,scope)),"new roster identity")
	new_players.append({"id":StringName("npc_8001"),"mark":"legacy"})
	_check(_same_rows(_lookup(c,["npc_8001"],null),_lookup(c,["npc_8001"],scope)),"typed ID fallback")
	# Compare the real team entry path, not only helper identities.
	players=[]
	for i in range(5):
		players.append({"id":"npc_%04d"%(8000+i),"skill":65.0,"elo":1600,"preferred_role":Roles.ROLES[i],"career_life":{},"npc_category":"PRO"})
	c={"faceit_players":players,"day":80}
	var old:=T.entry(c,"team_a","AMATEUR",players,80,0,null)
	var after:=T.entry(c,"team_a","AMATEUR",players,80,0,_scope(players))
	_check(old==after and not old.is_empty(),"real planning entry")
	print("TEAM OWNER PHASE parity fixtures")
	for pct in [0,20,50]:
		players=[]
		for i in 1495:
			var id:="npc_%04d"%i if i<1000 else "npc_%04d"%(900000+i-1000)
			if i%100<pct: id="npc_%04d"%(10000+i)
			players.append({"id":id})
		c={"faceit_players":players}
		ids=[]
		for i in 480: ids.append(players[posmod(i*113,players.size())].id)
		var first_scope:=_scope(players)
		var before:Array[int]=[]
		var times:Array[int]=[]
		for i in 7:
			var a:Array
			var b:Array
			var t:=0
			var cached:=first_scope.duplicate()
			if i%2==0:
				t=Time.get_ticks_usec()
				a=_lookup(c,ids,null)
				before.append(Time.get_ticks_usec()-t)
				t=Time.get_ticks_usec()
				b=_lookup(c,ids,cached)
				times.append(Time.get_ticks_usec()-t)
			else:
				t=Time.get_ticks_usec()
				b=_lookup(c,ids,cached)
				times.append(Time.get_ticks_usec()-t)
				t=Time.get_ticks_usec()
				a=_lookup(c,ids,null)
				before.append(Time.get_ticks_usec()-t)
			_check(_same_rows(a,b),"bench %d/%d"%[pct,i])
		before.sort();times.sort()
		print("TEAM OWNER PHASE shifted_pct=",pct," n=7 median_before_us=",before[3]," median_after_us=",times[3])
	print("TEAM OWNER EXACT failures=",failures)
	quit(0 if failures==0 else 1)

func _initialize()->void:
	call_deferred("_run")
