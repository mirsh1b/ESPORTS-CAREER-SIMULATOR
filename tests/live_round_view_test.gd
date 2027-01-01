extends SceneTree

const Live = preload("res://scripts/live_faceit.gd")
const Batch = preload("res://scripts/npc_match_batch.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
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
