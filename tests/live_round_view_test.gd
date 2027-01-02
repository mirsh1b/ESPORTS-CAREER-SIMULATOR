extends SceneTree

const Live = preload("res://scripts/live_faceit.gd")
const Batch = preload("res://scripts/npc_match_batch.gd")

func _initialize() -> void:
	call_deferred("_run")

func _check_poll_order() -> void:
	var source: Array=[]
	var entries: Dictionary={}
	for i in 80:
		var id:="npc_%04d"%i
		source.append({"id":id,"elo":1000+i%20})
		entries[id]={"since":0,"until":30}
	var band:=Live.LiveBand.prepare(source,entries,6,Live.Accounts.owner_id)
	var rows:=source
	for step in 4:
		var team: Array=[]
		var owners: Dictionary={}
		for i in 10:
			var row: Dictionary=rows[(i*3+step)%rows.size()]
			team.append(row)
			owners[row.id]=true
		var reference:=Live._unclaimed(rows,owners)
		var next: Variant=band.survivors(team,rows)
		assert(next==reference and source.size()==80 and rows.size()==80-step*10)
		assert(band.consume(team,next,entries))
		rows=next
		assert(band.survivors(team,rows)==null)
	assert(band.survivors([rows[0].duplicate()],rows)==null)
	assert(band.survivors([rows[0],rows[0]],rows)==null)
	var alternate:={"id":"npc_alt_0123_1","elo":1050}
	assert(Live._unclaimed([alternate],{"npc_0123":true}).is_empty())
	assert(Live._reserved_anchor({"key":"npc_0123","fixed":[alternate]},{"npc_0123":true}))
	assert(Live._reserved_anchor({"fixed":[rows[0],alternate]},{"npc_0123":true}))
	print("PASS ordered FACEIT claims, aliases and replacement rows")

# Optional paired CPU probe. No calendar, game RNG or match simulation.
# Both paths start with identical indexed candidates. Include index updates.
func _benchmark_claims() -> void:
	var source: Array=[]
	var entries: Dictionary={}
	for i in 200:
		var id:="npc_%04d"%i
		source.append({"id":id,"elo":1000+i%200})
		entries[id]={"since":0,"until":30}
	var totals: Array[int]=[0,0]
	for step in 12:
		var expected: Array=[]
		for variant in [step%2,1-step%2]:
			var rows:=source
			var band:=Live.LiveBand.prepare(source,entries,6,Live.Accounts.owner_id)
			for i in 12:
				var chosen: Array=rows.slice(2,12)
				var owners: Dictionary={}
				for p in chosen: owners[p.id]=true
				var started:=Time.get_ticks_usec()
				if variant==0:
					rows=rows.filter(func(p): return not owners.has(Live.Accounts.owner_id(str(p.id))))
				else:
					rows=band.survivors(chosen,rows)
				var ok:=band.consume(chosen,rows,entries)
				totals[variant]+=Time.get_ticks_usec()-started
				assert(ok)
			if not expected.is_empty(): assert(rows==expected)
			expected=rows
		if step%4==3: print("CLAIM_TIMES batches=",step+1," before_us=",totals[0]," after_us=",totals[1])

func _run() -> void:
	if "--claims" in OS.get_cmdline_user_args(): _benchmark_claims()
	_check_poll_order()
	var people: Array = []
	for i in range(10):
		people.append({"id":"npc_%04d"%i,"name":"Probe%d"%i,"elo":1300+i*10,"skill":45.0+i})
	var live := Live.new()
	var rooms: Array = []
	for i in range(8):
		var room := Batch.job(people.slice(0,5),people.slice(5,10),"MIRAGE",7120+i)
		room["id"]=str(i)
		room["lobby"]["map"]="MIRAGE"
		room["rounds"]=3
		rooms.append(room)
		live.engine(room)
	var career := {"live_faceit":{"active":rooms},"_calendar_checkpoint_inflight":true}
	for step in range(3):
		var expected := {}
		for room in rooms:
			expected[room.id]=live.match_result(room)
		live.begin_segment_round(career,step*3,3)
		if live._early_round.is_empty():
			printerr("No worker dispatched")
			quit(1)
			return
		# Read both immediately and after joining, before publication.
		for pass_index in range(2):
			if pass_index==1:
				await Live.Scheduler.finish_cooperative(live._early_round.handle,self)
			for room in rooms:
				var before: Dictionary=expected[room.id]
				var summary := live.score_summary(room)
				var view := live.match_result(room)
				if view!=before or summary!=Live._score_summary(before,live.match_starts_ct(room)):
					printerr("Uncommitted score or history in room ",room.id)
					quit(1)
					return
				view.rounds[0].events.clear()
				view.lobby.ours.clear()
				summary.clear()
				if live.cached_match_result(room)!=before or live.cached_score_summary(room).is_empty():
					printerr("Detail view modified the published snapshot")
					quit(1)
					return
		# Early dispatch has a frame budget. A slow host can defer a tail
		# of rooms to the ordinary round group.
		var submitted: int=live._early_round.rooms.size()
		var done := live._validate_early_round(live._early_round,career.live_faceit,step*3,3,true)
		live._early_round={}
		if done.size()!=submitted:
			printerr("Missing joined rounds")
			quit(1)
			return
		var partial:=done.duplicate()
		partial.erase(rooms[0].id)
		if live._release_joined_group(rooms,0,rooms.size(),partial) or live._round_views.size()!=submitted:
			printerr("Mixed group released a pending view")
			quit(1)
			return
		if step==2 and submitted==rooms.size():
			if not live._release_joined_group(rooms,0,rooms.size(),done,true):
				quit(1)
				return
			for i in rooms.size():
				await process_frame
				for remaining in range(i,rooms.size()):
					var next: Dictionary=rooms[remaining]
					if live.match_result(next)!=expected[next.id]:
						printerr("Premature publication during sliced settlement")
						quit(1)
						return
				live._release_view(rooms[i].id)
		elif step==1 and submitted==rooms.size():
			if not live._release_joined_group(rooms,0,rooms.size(),done) or not live._round_views.is_empty():
				printerr("Joined group did not release its views")
				quit(1)
				return
		else:
			var engines: Array=[]
			for room in rooms: engines.append(live.engine(room))
			await live._play_round_group_cooperative(rooms,0,engines,4,self,done)
		for room in rooms:
			room.rounds+=1
			var sim := live.engine(room)
			if sim.result.rounds.size()!=room.rounds or sim.result.rounds.slice(0,-1)!=expected[room.id].rounds:
				printerr("Round history changed during handoff")
				quit(1)
				return
			# Corrections to previously cached rows must reach the next view.
			sim.result.rounds[0]["note"]="review %d"%step
		print("LIVE view batch ",step+1," rooms=",rooms.size())
	print("PASS committed scores and isolated full LIVE results across worker joins")
	quit()
