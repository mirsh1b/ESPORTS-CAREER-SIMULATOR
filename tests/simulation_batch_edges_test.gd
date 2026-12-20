extends SceneTree
const Batch=preload("res://scripts/simulation_batches.gd")
const World=preload("res://scripts/faceit_world.gd")
const Activity=preload("res://scripts/npc_activity.gd")

func _initialize() -> void:
	if not Batch.enabled:
		quit(1)
		return
	var players: Array=[]
	for i in 128:
		players.append({"id":"npc_%d"%i,"elo":float(500+250*(i%20))})
	var checks:=0
	for now in [0,15,480,539,1320,1439,1441]:
		var entries: Dictionary={}
		for i in players.size():
			entries[players[i].id]={"since":now-i%61,"until":now+1}
		for radius in [100,350,400,1000,2000,3500,999999]:
			Batch.enabled=false
			var reference:=World.ranked_candidate_pool({},players,[],[players[7]],2250.0,radius,now,[],[],entries,9)
			Batch.enabled=true
			var actual:=World.ranked_candidate_pool({},players,[],[players[7]],2250.0,radius,now,[],[],entries,9)
			if actual!=reference:
				push_error("Candidate order or membership changed")
				quit(1)
				return
			checks+=1
	for day in [1,2,3650]:
		for minute in [0,480,1095,1439]:
			var window:=Activity.ranked_window(day,minute)
			var rows:=Batch.run(players,[Batch.QUEUE,0,players.size(),day,minute,{},{},{},{},{}])
			if rows.size()!=1+players.size()*2:
				quit(1)
				return
			for i in players.size():
				var p: Dictionary=players[i]
				var bits:=int(rows[2+i*2])
				var monthly:=Activity.life_roll(p,day,window.monthly) if Activity.personal_roll(p,"ladder-interest",100)<65 else 100
				if int(rows[1+i*2])!=-1-i or (bits&16383)!=Activity.life_roll(p,day,window.arrival,10000) or ((bits>>14)&127)!=monthly or (bits>>21)!=Activity.life_roll(p,day,window.ladder):
					push_error("Changed seeded queue draw")
					quit(1)
					return
				checks+=1
	for op in 8:
		if not Batch.run([],[op]).is_empty():
			quit(1)
			return
	var routes: Array=[[],[],[]]
	var present: Dictionary={"npc_3":true}
	players[5].id="тест"
	if not Batch.route_span(players,{"npc_1":2},{"npc_3":true},present,routes,0,players.size()):
		quit(1)
		return
	var expected: Array=[[],[],[]]
	for i in players.size():
		if i!=3: expected[2 if i==1 else posmod((players[i].id+"/dm-server").hash(),3)].append(i)
	if routes!=expected or not is_same(present.npc_3,players[3]):
		quit(1)
		return
	print("PASS ",checks," candidate and roll checks, invalid packets, Unicode, camp, excluded owner")
	quit()
