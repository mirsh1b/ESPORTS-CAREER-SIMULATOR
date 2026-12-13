extends SceneTree

# Static rosters and one poll only; never simulate a match, create a world,
# write a save, or change the calendar. No synthetic results or forced accepts.
const Data=preload("res://scripts/game_data.gd")
const Live=preload("res://scripts/live_faceit.gd")
const Queue=Live.Queue
const World=Live.World
const Activity=Live.Activity

static func fixture(day: int,count: int,human: bool,clock_v2: bool=true) -> Dictionary:
	var c:=Data.fresh_career()
	var minute:=19*60+3
	var now:=Queue.stamp(day,minute)
	c["day"]=day
	c["calendar"]={"minute":minute}
	c["clock_faceit_v2"]=clock_v2
	c["elo"]=1500
	var reg:=Queue.state(c)
	reg["tick"]=floori(float(now)/15)
	var target:=count-int(human)
	for i in range(World.POPULATION):
		var id:="npc_%04d"%i
		var p:={"id":id,"name":"Probe%d"%i,"elo":1500,"country":"EU","skill":45.0,"npc_category":"GRINDER","matches":0,"career_life":{"club":""},"preferred_role":"ENTRY","condition":{"fatigue":0.0}}
		c.faceit_players.append(p)
		if reg.entries.size()<target and Activity.can_play(c,p,day,minute):
			reg.entries[id]={"since":now-3,"until":now+54}
	assert(reg.entries.size()==target)
	# Old saves can already contain an exhausted budget. It is not a gate.
	c["live_faceit"]={"spawn_window":reg.tick,"spawned_in_window":99}
	if human: Queue.begin_human(c,[],now-3)
	return c

func _initialize() -> void:
	call_deferred("_run")

static func _verify(c: Dictionary,requested: int,human: bool) -> int:
	var now:=Queue.stamp(c.day,c.calendar.minute)
	var reg:=Queue.state(c)
	var ids:={}
	var owners:={}
	var accounts:={}
	var lobbies:=[]
	for game in c.live_faceit.active:
		assert(int(game.started_at)==now and int(game.lobby.match_start)==now and int(game.rounds)==0)
		assert(not ids.has(game.id))
		ids[game.id]=true
		lobbies.append(game.lobby)
	if human:
		assert(reg.human.phase=="OFFER" and int(reg.human.lobby.search_wait_minutes)==3)
		lobbies.append(reg.human.lobby)
	for lobby in lobbies:
		assert(lobby.ours.size()==5 and lobby.theirs.size()==5)
		for p in lobby.ours+lobby.theirs:
			var owner:=Live.Accounts.owner_id(str(p.id))
			var uid:=str(lobby._identity_at_start[p.id].account_uid)
			assert(not owner.is_empty() and not owners.has(owner))
			assert(not uid.is_empty() and not accounts.has(uid))
			owners[owner]=true
			accounts[uid]=true
			if Queue.queued(c,owner): assert(owner in Queue.reserved(c))
	assert(owners.size()==lobbies.size()*10 and owners.has("you")==human)
	assert(int(reg.matched)==c.live_faceit.active.size()*10)
	assert(int(reg.matched)+int(reg.declined)+reg.entries.size()==requested-int(human))
	assert(reg.entries.size()-Queue.reserved(c).size()<10,"A complete compatible room is still waiting")
	assert(int(c.live_faceit.serial)==lobbies.size())
	return lobbies.size()

func _test(day: int,count: int,human: bool,clock: bool,former_cap: int) -> bool:
	var a:=fixture(day,count,human,clock)
	var b:=a.duplicate(true)
	var serial:=Live.new()
	var smooth:=Live.new()
	serial.ensure(a,day,19,[],a.calendar.minute)
	var frames:=Engine.get_process_frames()
	var watch:=func():
		assert(int(b.day)==day and int(b.calendar.minute)==1143)
	process_frame.connect(watch)
	await smooth.ensure(b,day,19,[],b.calendar.minute,self)
	process_frame.disconnect(watch)
	assert(Engine.get_process_frames()>frames)
	assert(a.live_faceit==b.live_faceit and Queue.state(a)==Queue.state(b),"Frame pacing changed the selected lobbies")
	var started:=_verify(b,count,human)
	assert(started>former_cap)
	var serial_before:=int(b.live_faceit.serial)
	await smooth.ensure(b,day,19,[],b.calendar.minute,self)
	assert(int(b.live_faceit.serial)==serial_before and _verify(b,count,human)==started)
	var reloaded: Dictionary=JSON.parse_string(JSON.stringify(b,"",true,true))
	reloaded.live_faceit=Live.Schema.normalize_live(reloaded.live_faceit)
	var restored:=Live.new()
	restored.reconcile_restored_rooms(reloaded)
	assert(reloaded.live_faceit.active.size()==b.live_faceit.active.size())
	restored.ensure(reloaded,day,19,[],reloaded.calendar.minute)
	assert(int(reloaded.live_faceit.serial)==serial_before)
	print("queue poll: day=",day," entries=",count," offers accepted=",started," declined=",b.shared_faceit_queue.declined," human=",human," legacy=",not clock)
	return true

func _run() -> void:
	assert(not Activity.weekend(2) and Activity.weekend(5))
	for spec in [[2,310,false,true,24],[5,540,false,true,48],[2,310,true,true,24],[2,120,false,false,8]]:
		if not await _test(spec[0],spec[1],spec[2],spec[3],spec[4]):
			quit(1)
			return
	var small:=fixture(2,10,false)
	var live:=Live.new()
	var entries:=Queue.entries_of(small)
	var tenth:=str(entries.keys()[9])
	var at:=Queue.stamp(2,1143)
	entries[tenth]["since"]=at
	live.ensure(small,2,19,[],1143)
	assert(small.live_faceit.active.is_empty(),"A new arrival cannot skip the first three minutes")
	Live.Accounts.owner(small,tenth)["elo"]=3800
	live.ensure(small,2,19,[],1146)
	assert(small.live_faceit.active.is_empty(),"Mutual Elo eligibility is still required")
	Live.Accounts.owner(small,tenth)["elo"]=1500
	live.ensure(small,2,19,[tenth],1149)
	assert(small.live_faceit.active.is_empty() and Queue.count(small)==9)
	print("PASS: disjoint starts, identical cooperative and serial poll, 5v5, saved rooms, Elo and reservations")
	quit()
