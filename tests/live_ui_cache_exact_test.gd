extends SceneTree

# Point checks only: no calendar advancement, game generation or match play.
const TextFit=preload("res://scripts/faceit_live_text_fit.gd")
const FeedOrder=preload("res://scripts/live_feed_order.gd")
const Broadcast=preload("res://scripts/faceit_live_broadcast.gd")
const Live=preload("res://scripts/live_faceit.gd")
const Online=preload("res://scripts/faceit_rules/online.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Data=preload("res://scripts/game_data.gd")
const S:=612631

func _initialize() -> void: call_deferred("_run")

static func old_fit(font: Font,caption: String,px: int,r: Rect2,tight: bool) -> Array:
	if not tight and px<Broadcast.CHART_FONT_SIZE and r.size.y>=21 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,Broadcast.CHART_FONT_SIZE).x<=r.size.x:
		px=Broadcast.CHART_FONT_SIZE
	var display:=caption
	var letters:=caption.length()
	while letters>0 and font.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x+1:
		letters-=1
		display=caption.left(letters)+"…"
	return [display,px,roundf(r.get_center().y+(font.get_ascent(px)-font.get_descent(px))*0.5)]

func check_fit(cache: RefCounted,font: Font,caption: String,px: int,r: Rect2,tight: bool) -> void:
	var expected:=old_fit(font,caption,px,r,tight)
	for repeat in 2:
		var f: Array=cache.fit(font,caption,px,r.size.x,not tight and r.size.y>=21,Broadcast.CHART_FONT_SIZE)
		assert([f[0],f[1],roundf(r.get_center().y+float(f[2]))]==expected)

func text_checks() -> void:
	var view:=Broadcast.new()
	view.external=true
	root.add_child(view)
	var cache: RefCounted=view._text_fit
	for f: Font in [view._plain,view._bold,view._heavy,view._caps]:
		for caption in ["", "Матч-центр", "Завершённые", "Команда с очень длинным названием", "L'Étoile", "17 : 13", "Valkyrie☆", "3456 ELO"]:
			for width: float in [1.0,12.5,91.25,143.0,250.0]:
				for height in [16.0,21.0,29.0]:
					for tight in [true,false]:
						check_fit(cache,f,caption,12,Rect2(0,13.75,width,height),tight)
	assert(cache._entries.size()<=TextFit.LIMIT and cache._order.size()<=TextFit.LIMIT)
	for i in range(TextFit.LIMIT+32):
		check_fit(cache,view._plain,"Команда %d"%i,12,Rect2(0,12.5,90,25),false)
	assert(cache._entries.size()==TextFit.LIMIT and cache._order.size()==TextFit.LIMIT)
	# Resource and theme change notifications must invalidate an existing fit.
	view._bold.spacing_glyph+=1
	assert(cache._entries.is_empty(),"Font change left cached metrics")
	check_fit(cache,view._bold,"Длинный ник",14,Rect2(0,8.5,90,25),false)
	view.theme=Theme.new()
	assert(cache._entries.is_empty(),"Theme change left cached metrics")
	check_fit(cache,view._plain,"x".repeat(TextFit.MAX_CACHED_TEXT+1),12,Rect2(0,0,100000,25),false)
	assert(cache._entries.is_empty(),"Oversized caption retained")
	view.queue_free()
	print("PASS TEXT: exact text, font, baseline, width, compact mode, mutation and memory bound")

func old_order(c: Dictionary,live) -> Array:
	var games: Array=live.state(c)["active"].duplicate()
	games.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return float(a["lobby"]["our_avg"])+float(a["lobby"]["enemy_avg"]) > float(b["lobby"]["our_avg"])+float(b["lobby"]["enemy_avg"]))
	return games

func order_checks() -> void:
	var baseline:=Live.new()
	var candidate:=Live.new()
	for count in [0,1,2,17,32,64,128,255]:
		var games: Array[Dictionary]=[]
		for i in count:
			# Many identical totals; duplicate IDs as well as payload changes.
			games.append({"id":str(i%8),"index":i,"lobby":{"our_avg":900+(i*17)%11,"enemy_avg":810+(i*7)%5},"rounds":1})
		var raw: Dictionary={"live_faceit":{"active":games}}
		var before:=raw.duplicate(true)
		var after:=raw.duplicate(true)
		for step in range(5):
			var expected:=old_order(before,baseline)
			var got:=candidate.all_games(after)
			assert(got==expected and got.is_typed()==expected.is_typed())
			assert(var_to_bytes(before)==var_to_bytes(after))
			# A returned Array is private; its underlying room rows remain the
			# original references, so a newer round is never a cached snapshot.
			got.clear()
			assert(candidate.all_games(after)==expected)
			for c in [before,after]:
				var rows: Array=c.live_faceit.active
				if rows.is_empty(): continue
				if step==0: rows[0].rounds=17
				elif step==1: rows.push_back(rows.pop_front())
				elif step==2: rows[0].lobby.our_avg+=0.125
				elif step==3: rows.append(rows[0])
				else: rows.pop_back()
		assert(candidate.all_games(after)==old_order(before,baseline))
	# Keep the original comparator for legacy numeric strings and nonfinite values.
	var raw={"live_faceit":{"active":[{"lobby":{"our_avg":"1200","enemy_avg":1200}},{"lobby":{"our_avg":2400,"enemy_avg":20}},{"lobby":{"our_avg":INF,"enemy_avg":0}}]}}
	var before=raw.duplicate(true); var after=raw.duplicate(true)
	assert(candidate.all_games(after)==old_order(before,baseline))
	print("PASS ORDER: original comparator, ties, legacy, changed rows, array ownership and serialized career")

func fixture(day: int,minute: int,legacy: bool=false) -> Dictionary:
	var c:=Data.fresh_career()
	c.day=day
	c.calendar={"minute":minute}
	c.living_world={"mix_fixture_pending_day":day,"mixes":{}}
	var reserved: Dictionary={}
	var players: Array=[]
	for i in range(24):
		var name:="mix%d"%i
		var key: Variant=i if legacy and i==23 else name
		c.living_world.mixes[key]={}
		for j in range(5):
			var id:="npc_%04d"%(i*5+j+40)
			players.append({"id":id,"name":id,"elo":650+i*95,"skill":40.0,"development":{"age":25},"career_life":{"mix":name}})
			if i<7: reserved[id]=name
	c.pro_career={"amateur_circuit":{"event":{"day":day,"reserved":reserved}}}
	c.tournaments={"events":[{"start":day,"teams":["AAA","BBB","CCC"]}]}
	for i in range(15):
		var p: Dictionary={"id":"npc_%04d"%(i+400),"skill":50.0,"elo":1800,"development":{"age":28},"career_life":{"club":["AAA","BBB","CCC"][i%3]}}
		if i==0: p.life_phase_v1={"day":day,"bench":true}
		players.append(p)
	players[0].faceit_no_account=true
	players[1].retired_day=day
	players[2].condition={"fatigue":99.0}
	players.append(players[3].duplicate(true))
	c.faceit_players=players
	c.live_faceit={"active":[{"lobby":{"ours":[players[4]],"theirs":[players[5]]}}]}
	c.shared_faceit_queue={"entries":{players[7].id:{},players[8].id:{}},"human":{"phase":"SEARCHING","ids":[players[6].id],"party":[players[9].id]}}
	c.faceit_moderation={"bans":{players[10].id:day+1}}
	return c

func original_projection(c: Dictionary) -> Dictionary:
	var s:=Online._projection_context(c)
	Online._online_scan(c,c.faceit_players,0,c.faceit_players.size(),s)
	return s

func projection_checks() -> void:
	for day in [4,5]:
		for minute in [959,960,1060,1250]:
			for legacy in [false,true]:
				var c:=fixture(day,minute,legacy)
				var before:=c.duplicate(true)
				var after:=c.duplicate(true)
				var cooperative:=c.duplicate(true)
				Activity.clear_runtime_memos()
				seed(S)
				var expected:=original_projection(before)
				var expected_result:=Online.projection_population(before,expected)
				var expected_rng:=randi()
				Activity.clear_runtime_memos()
				seed(S)
				var actual:=Online.online_projection(after)
				assert(actual==expected)
				assert(Online.projection_population(after,actual)==expected_result)
				assert(var_to_bytes(before)==var_to_bytes(after) and randi()==expected_rng)
				Activity.clear_runtime_memos()
				seed(S)
				var sliced:=await Online.online_projection_cooperative(cooperative,self)
				assert(sliced==expected and Online.projection_population(cooperative,sliced)==expected_result)
				assert(var_to_bytes(before)==var_to_bytes(cooperative) and randi()==expected_rng)
	# Rebuild the fixture view after a real yield and a changed booking. Every
	# per-owner check and all persisted state must agree with the point path.
	var direct:=fixture(5,1000); var sliced:=direct.duplicate(true)
	var old:=Online._projection_context(direct); var current:=Online._projection_context(sliced)
	Online._online_scan(direct,direct.faceit_players,0,40,old)
	Online._online_scan(sliced,sliced.faceit_players,0,40,current,Activity.fixture_view(1000))
	await process_frame
	for c in [direct,sliced]: c.living_world.mixes.erase("mix22")
	Online._online_scan(direct,direct.faceit_players,40,direct.faceit_players.size(),old)
	Online._online_scan(sliced,sliced.faceit_players,40,sliced.faceit_players.size(),current,Activity.fixture_view(1000))
	assert(old==current and var_to_bytes(direct)==var_to_bytes(sliced))
	# Production snapshot and same-minute queue-event entry points keep the
	# same population, contribution map and normalized career.
	var input:=fixture(5,1000)
	var ref:=input.duplicate(true); var candidate:=input.duplicate(true); var coop:=input.duplicate(true)
	var reference:=Online._online_context(ref)
	Online._online_scan(ref,ref.faceit_players,0,ref.faceit_players.size(),reference)
	var population:=Online._online_finish(ref,reference)
	assert(Online.online_snapshot(candidate)==population)
	assert(await Online.online_snapshot_cooperative(coop,self)==population)
	assert(var_to_bytes(ref)==var_to_bytes(candidate) and var_to_bytes(ref)==var_to_bytes(coop))
	var event_c:=input.duplicate(true)
	var previous:=Online.online_projection(event_c)
	var fresh:=event_c.duplicate(true)
	for c in [event_c,fresh]:
		c.shared_faceit_queue.entries.erase(c.faceit_players[7].id)
		c.shared_faceit_queue.entries[c.faceit_players[11].id]={}
	var incremental:=Online.online_projection_events(event_c,previous)
	var full:=Online.online_projection(fresh)
	assert(incremental.members==full.members and Online.projection_population(event_c,incremental)==Online.projection_population(fresh,full))
	assert(var_to_bytes(event_c)==var_to_bytes(fresh))
	print("PASS PROJECTION: weekday/weekend, fixture boundary, club/bench, mix/legacy, reserved/live/banned, snapshot/event and byte/RNG equality")

func _run() -> void:
	text_checks()
	order_checks()
	await projection_checks()
	print("PASS: live UI cache exact")
	quit()
