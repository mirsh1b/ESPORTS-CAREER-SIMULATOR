extends SceneTree

const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Batch=preload("res://scripts/simulation_batches.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not Batch.enabled:
		print("SKIP native FACEIT club availability")
		quit()
		return
	Activity._load_clubs()
	var checked:=0
	var pending:=0
	for day in [2,5,223]:
		var rows: Array=[]
		var positions: Dictionary={}
		var people: Dictionary={}
		var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
		for i in 64:
			var id:="npc_%04d"%(i+100)
			var tier: String=["T1","T2","T3"][i%3]
			var p:={"id":id,"career_life":{"club":Activity.division_tags[tier][0]},
				"development":{"age":22},"skill":73.0,"life_rhythm_v2":{"day":day,"event":{},"factors":{}}}
			Activity.Form.ensure(p)
			Activity.ledger(p)
			if i>=24:
				p.career_life={"mix":"Example"}
				p.development.age=19 if i%2 else 26
				p.skill=42.0
			if i%7==6: p.npc_activity.until=Activity.LifeTime.stamp(day,1095)
			if i%2==0: people[id]=[0]
			if i%3==0:
				p.condition.fatigue=44.0
				p.npc_activity.last_end=Activity.LifeTime.stamp(day,900)
				if i%2: p.condition.last_npc_wake_at=p.npc_activity.last_end
			if i%4==0: p.ranked_psychology={"until":day-1,"reaction":"CHASE"}
			positions[id]=i
			rows.append(p)
		rows[0].career_life.club_tier="CUSTOM"
		rows[1].staff_start=9
		var ids:=positions.keys()
		for minute in [15,345,480,810,960,1080,1215,1380]:
			c.team_life={"plan":{"day":day,"by_person":people,"sessions":[{"start":minute,"kind":"SCRIM","duration":90}]}}
			var scan:=Queue._scan_inputs(c,day,minute,false)
			var answers:=Queue._online_batch(rows,0,day,minute,scan)
			var slots:=Batch.run(ids,[Batch.QUEUE_SLOTS,day,minute,scan.guards+[Activity.tiers],0,64,rows,positions])
			if answers.size()!=64 or slots.size()!=64 or answers[0]!=-1 or answers[1]!=-1:
				printerr("FAIL club packet or nonstandard fallback")
				quit(1)
				return
			var window:=Activity.ranked_window(day,minute)
			var choices:=Batch.run(rows,[Batch.VOLUNTEERS,0,64,day,minute,{},{},{},{},{},{},Activity.Athlete.DATA,
				window.time_factor,Activity.LifeTime.map_minutes(25),scan.guards,Activity.tiers])
			var admitted: Array=[]
			for j in range(1,choices.size(),2):
				var slot:=-1-int(choices[j])
				var roll:=int(choices[j+1])
				if roll==-2 or Activity._wants_ranked_in_window(rows[slot],window,"",null,roll):
					admitted.append(slot)
			for i in rows.size():
				var person: Dictionary=rows[i]
				var expected:=Activity.can_play(c,person,day,minute,false,scan.fixtures)
				var actual:=Queue._online(c,person,day,minute,scan,answers[i])
				var code:=int(slots[i])
				var encoded:=0 if answers[i]<0 else (-1-i if answers[i]==0 else 1+i)
				if not actual and people.has(person.id) and answers[i]<0: pending+=1
				if code!=encoded or actual!=expected or admitted.has(i)!=Activity._wants_ranked_in_window(person,window):
					printerr("FAIL club availability or intent ",[day,minute,i,code,encoded,actual,expected])
					quit(1)
					return
				checked+=1
		if pending==0:
			printerr("FAIL no club bookings checked")
			quit(1)
			return
	print("PASS club and mix schedules, intent and pending plans ",checked," checks, ",pending," blocked")
	quit()
