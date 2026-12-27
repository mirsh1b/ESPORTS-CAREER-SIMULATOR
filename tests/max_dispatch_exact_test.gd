extends SceneTree

const Batch=preload("res://scripts/simulation_batches.gd")
const Queue=preload("res://scripts/shared_faceit_queue.gd")
const Activity=preload("res://scripts/npc_activity.gd")
const Aim=preload("res://scripts/aim_hub.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Scheduler=preload("res://scripts/compute_scheduler.gd")
const Roles=preload("res://scripts/role_system.gd")
const World=preload("res://scripts/faceit_world.gd")
const Band=preload("res://scripts/ranked_live_band.gd")

var checked:=0
var failures:=0

func check(ok: bool,label: String) -> void:
	checked+=1
	if not ok:
		if failures<8: printerr("FAIL ",label)
		failures+=1

func _initialize() -> void:
	call_deferred("_run")

func people(day: int) -> Array:
	var result: Array=[]
	for i in 64:
		var p:={"id":"npc_%04d"%i,"career_life":{},"elo":1300+i*13,"matches":i,
			"development":{"age":16+i%22,"potential":82.0,"talent_class":"ORDINARY"},
			"skill":44.0+i%20,"life_rhythm_v2":{"day":day,"event":{},"factors":{"AIM":1.3,"FACEIT":1.1}}}
		if i<24:
			p.id="npc_%06d"%(900300+i)
			p.npc_category="STREAMER"
			p.streamer_pack=true
		if i%3==0: p.adaptive_training={"plan":{"start":day,"until":day+2}}
		if i%6==1: p.life_phase_v1={"day":day,"mode":"BENCH"}
		if i%6==2: p.life_preferences={"FACEIT":1.23,"AIM":0.74}
		if i%6==3: p.life_rhythm_v2.event={"start":1110,"end":1180}
		if i%6==4: p.ranked_psychology={"until":day,"reaction":"CHASE"}
		Activity.Form.ensure(p)
		Activity.ledger(p)
		result.append(p)
	return result

func admissions(day: int) -> void:
	var rows:=people(day)
	var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
	var aim_checks:=0
	var streamers:=0
	var dm_checks:=0
	for minute in range(1023,1080,3):
		var now:=Queue.stamp(day,minute)
		var scan:=Queue._scan_inputs(c,day,minute,false)
		var times:=Batch.run(rows,[Batch.DUELS,day,minute,scan.guards,0,64,{},{},now-3])
		check(times.size()==64,"duel packet")
		if times.size()!=64: return
		for i in rows.size():
			var p: Dictionary=rows[i]
			if times[i]<0: continue
			var window:=Aim._arrival(c,p,now,now-3)
			var joins:=window.y>now and Activity.can_train_aim(c,p,day,minute,{},Aim.NPC_DUEL_RESERVE)
			check(times[i]==(window.x+1 if joins else 0),"duel "+str([day,minute,p.id]))
			if joins:
				aim_checks+=1
				if i<24: streamers+=1
	for minute in [15,480,750,1065,1110,1190,1380]:
		var scan:=Queue._scan_inputs(c,day,minute,true)
		var now:=Queue.stamp(day,minute)
		var route:=range(64)
		var decisions:=Batch.run(rows,[Batch.DM_ROUTE,route,33,64,day,now/15,90,0,{},{},{},{},{},now,scan.guards])
		check(decisions.size()==65,"dm route")
		for i in range(1,decisions.size()):
			var slot:=(33+i-1)%64
			var code:=int(decisions[i])
			check((code&127)==i-1,"wrapped DM order")
			if code<128: continue
			var p: Dictionary=rows[slot]
			var expected:=DM.dm_available(c,p,day,minute,{},true,scan.fixtures,Activity.category(p),scan)
			check((code>=256)==expected,"DM "+str([p.id,day,minute]))
			if code>=384:
				check((code<512)==DM.daily_dm_intent(p,day,Activity.category(p)),"DM daily "+str([p.id,day,minute]))
			dm_checks+=1
		if day<=1: continue
		var window:=Activity.ranked_window(day,minute)
		var candidates:=Batch.run(rows,[Batch.VOLUNTEERS,0,64,day,minute,{},{},{},{},{},{},Activity.Athlete.DATA,window.time_factor,Activity.LifeTime.map_minutes(25)])
		var actual: Array=[]
		var expected: Array=[]
		for i in rows.size():
			if Activity._wants_ranked_in_window(rows[i],window): expected.append(i)
		for j in range(1,candidates.size(),2):
			var i:=-int(candidates[j])-1
			if candidates[j+1]==-2 or Activity._wants_ranked_in_window(rows[i],window): actual.append(i)
		check(actual==expected,"volunteers "+str([day,minute]))
	check(aim_checks>0 and streamers>0 and dm_checks>100,"admission coverage")

func contested_duels() -> void:
	var day:=223
	var rows:=people(day)
	var clubs:={"A":{"tier":0},"B":{"tier":1},"C":{"tier":2}}
	var c:={"day":day,"club_market":{"clubs":clubs},"living_world":{"personal_clock_day":day}}
	for i in rows.size():
		var p: Dictionary=rows[i]
		if i%2: p.career_life.club=clubs.keys()[i%3]
		else: p.career_life.mix="Example"
		if i%7==0: p.npc_activity.until=Queue.stamp(day,1120)
		if i%5==0:
			p.npc_activity.aim_count=6
			p.npc_activity.aim_day=day
		if i%17==0: p.condition.fatigue=61.0
	var disputed:=0
	for minute in range(1023,1200,3):
		if minute%60==0: continue
		var now:=Queue.stamp(day,minute)
		var scan:=Queue._scan_inputs(c,day,minute,false)
		var times:=Batch.run(rows,[Batch.DUELS,day,minute,scan.guards,0,64,{},{},now-3,clubs])
		check(times.size()==64,"extended duel packet")
		if times.size()!=64: return
		for i in rows.size():
			var p: Dictionary=rows[i]
			var code:=int(times[i])
			if code==-1: continue
			var window:=Aim._arrival(c,p,now,now-3)
			var eligible:=int(p.npc_activity.until)<=now and Activity.can_train_aim(c,p,day,minute,{},Aim.NPC_DUEL_RESERVE)
			var expected:=window.x if window.y>now and eligible else -1
			var actual:=code-1
			if code<0:
				disputed+=1
				actual=-code-2 if eligible else -1
			check(actual==expected,"contested AIM "+str([p.id,minute,code,expected]))
	check(disputed>0,"club and mix winners require a live calendar check")

func staff_shifts() -> void:
	var day:=223
	var rows:=people(day)
	var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
	var positions: Dictionary={}
	var lookup: Dictionary={}
	var members: Array=[]
	var ids: Array=[]
	for i in rows.size():
		var p: Dictionary=rows[i]
		p.staff_start=9+i%3
		p.id="npc_staff_%d"%i
		ids.append(p.id)
		positions[p.id]=i
		lookup[p.id]=p
		members.append({"id":p.id})
	for minute in [1038,1110,1263]:
		var now:=Queue.stamp(day,minute)
		var scan:=Queue._scan_inputs(c,day,minute,false)
		var slots:=Batch.run(ids,[Batch.QUEUE_SLOTS,day,minute,scan.guards+[Activity.tiers],0,64,rows,positions])
		var online:=Queue._online_batch(rows,0,day,minute,scan)
		var duels:=Batch.run(rows,[Batch.DUELS,day,minute,scan.guards,0,64,{},{},now-3,{}])
		var retain:=Batch.run(members,[Batch.DM_RETAIN,day,minute,scan.guards,0,64,lookup])
		var route:=Batch.run(rows,[Batch.DM_ROUTE,range(64),0,64,day,now/15,90,0,{},{},{},{},{},now,scan.guards,Activity.tiers,{}])
		check(slots.size()==64 and online.size()==64 and duels.size()==64 and retain.size()==64 and route.size()==65,"full staff packets")
		if mini(mini(slots.size(),online.size()),mini(duels.size(),retain.size()))!=64 or route.size()!=65: return
		for i in rows.size():
			check(slots[i]==0 and online[i]==-1 and duels[i]==-1 and retain[i]==-1 and route[i+1]==i,"staff keeps shift check "+str([minute,i]))
			check(Queue._online(c,rows[i],day,minute,scan,online[i])==Activity.can_play(c,rows[i],day,minute),"staff FACEIT shift")
			if minute==1038:
				check(not Activity.can_train_aim(c,rows[i],day,minute,{}),"working staff cannot enter an AIM duel")

func reserved_dm_seats() -> void:
	var day:=223
	var minute:=1125
	var at:=Queue.stamp(day,minute)
	var rows:=people(day)
	var wallets: Dictionary={}
	var c:={"day":day,"skin_market":{"npc":wallets},"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
	var scan:=Queue._scan_inputs(c,day,minute,false)
	var route:=range(rows.size())
	for i in rows.size():
		var p: Dictionary=rows[i]
		match i%8:
			0: p.career_life={"club":"QA","club_tier":"T1"}
			1: wallets[p.id]={"dm_expires":at+30}
			2: wallets[p.id]={"dm_plan":"PREMIUM","dm_expires":float(at+1)}
			3: wallets[p.id]={"dm_plan":"ELITE","dm_expires":float(at)}
			4: wallets[p.id]={"dm_plan":"ELITE","dm_expires":at+60}
			5: wallets[p.id]={"dm_plan":"PREMIUM","dm_expires":at-1}
			6: wallets[p.id]={"dm_plan":"FREE","dm_expires":at+100}
			7: wallets[p.id]={"balance":500}
	for paid in [0,1]:
		var expected: Array=[]
		for i in rows.size():
			if paid==0 or DM.npc_pass(c,rows[(33+i)%rows.size()],at): expected.append(i)
		for op in [Batch.ADMISSION,Batch.DM_ROUTE]:
			var args: Array=[op,route,33,rows.size(),day,at/15,90,paid,{},{},{},wallets,{},at]
			if op==Batch.DM_ROUTE: args.append(scan.guards)
			var packet:=Batch.run(rows,args)
			var offsets: Array=[]
			for j in range(1,packet.size()): offsets.append(int(packet[j])&127)
			check(offsets==expected,"DM passes, expiry and wrapped order "+str([op,paid]))

func club_arrivals() -> void:
	Activity._load_clubs()
	var tags: Array=[]
	for tier in ["T1","T2","T3"]:
		tags.append(Activity.division_tags[tier][0])
	var decided:=0
	var declined:=0
	var outside:=0
	for day in [1,2,5]:
		var rows:=people(day)
		for i in rows.size():
			rows[i].career_life.club=tags[i%3]
			if i%4==0: rows[i].career_life.club_tier="T2"
		# Include a shorter free window and nonstandard profiles.
		rows[11].npc_activity.training_plan_day=day
		rows[11].npc_activity.training_plan_minute=1090
		rows[12].career_life.club_tier="CUSTOM"
		rows[13].staff_start=9
		var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
		for minute in [810,1080,1215,1380]:
			var scan:=Queue._scan_inputs(c,day,minute,true)
			var window:=Activity.ranked_window(day,minute)
			var args: Array=[Batch.ARRIVALS if day==1 else Batch.VOLUNTEERS,0,rows.size(),day,minute,{},{},{},{},{},{},Activity.Athlete.DATA]
			if day>1: args.append_array([window.time_factor,Activity.LifeTime.map_minutes(25),scan.guards])
			args.append(Activity.tiers)
			var packed:=Batch.run(rows,args)
			check(not packed.is_empty(),"club packet")
			var actual: Array=[]
			var expected: Array=[]
			var fallback:=0
			for i in rows.size():
				if Activity._wants_ranked_in_window(rows[i],window): expected.append(i)
			for pos in range(1,packed.size(),2):
				var i:=-int(packed[pos])-1
				var roll:=int(packed[pos+1])
				if roll!=-2: fallback+=1
				if roll==-2 or Activity._wants_ranked_in_window(rows[i],window,"",null,roll): actual.append(i)
			decided+=rows.size()-fallback
			check(actual==expected,"club intent order "+str([day,minute]))
			rows[2].career_life.club=tags[(tags.find(rows[2].career_life.club)+1)%3]
		var now:=Queue.stamp(day,1080)
		var scan:=Queue._scan_inputs(c,day,1080,false)
		var route:=range(rows.size())
		var dm:=Batch.run(rows,[Batch.DM_ROUTE,route,0,rows.size(),day,now/15,90,0,{},{},{},{},{},now,scan.guards,Activity.tiers])
		check(dm.size()==rows.size()+1,"club DM route")
		for i in range(1,dm.size()):
			var person: Dictionary=rows[i-1]
			var code:=int(dm[i])>>7
			check(code==0 or (code==4 and not DM.daily_dm_intent(person,day,Activity.category(person))),"club DM rejection "+str([day,i]))
			if code==4: declined+=1
		# Compare the compact route against the previous packet. Rotate the
		# cursor across midnight and check every removed positive intent.
		rows[0].make_read_only()
		rows[1].condition.make_read_only()
		rows[2].npc_activity.erase("calendar_dec_2026")
		for minute in range(0,1440,15):
			var cursor:=(37+minute/15)%rows.size()
			now=Queue.stamp(day,minute)
			scan=Queue._scan_inputs(c,day,minute,false)
			var request: Array=[Batch.DM_ROUTE,route,cursor,rows.size(),day,now/15,90,0,{},{},{},{},{},now,scan.guards,Activity.tiers]
			var full:=Batch.run(rows,request)
			var kept:=PackedFloat64Array([rows.size()])
			for j in range(1,full.size()):
				var slot:=(cursor+(int(full[j])&127))%rows.size()
				if slot<2 or (int(full[j])>>7)!=4: kept.append(full[j])
			var camps: Dictionary={}
			for p in rows: camps[p.id]=0
			request.append(camps)
			var forced:=Batch.run(rows,request)
			check(forced.size()==rows.size()+1,"forced camp ignores voluntary intent")
			for j in range(1,forced.size()): check(forced[j]==j-1,"camp slot must reach script")
			request[16]={}
			var compact:=Batch.run(rows,request)
			var next:=1
			check(not compact.is_empty() and compact[0]==rows.size(),"compact route length")
			for j in range(1,kept.size()):
				if next<compact.size() and compact[next]==kept[j]:
					next+=1
					continue
				var slot:=(cursor+(int(kept[j])&127))%rows.size()
				var window:=DM.pro_window(c,rows[slot],day)
				check(slot>2 and (minute<1140 or minute>=1260) and not DM.in_window(minute,window),"unexpected DM omission "+str([day,minute,slot,window]))
				outside+=1
			check(next==compact.size(),"wrapped route order")
	check(outside>100,"club window pruning reached the native path")
	check(decided>300,"club decisions reached the native path")
	check(declined>50,"club DM rejections reached the native path")

func mixed_arrivals() -> void:
	var rejected:=0
	for day in [1,2,5]:
		var rows:=people(day)
		for p in rows: p.career_life.mix="team"
		var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
		var route:=range(rows.size())
		for minute in range(0,1440,15):
			var now:=Queue.stamp(day,minute)
			var scan:=Queue._scan_inputs(c,day,minute,false)
			var args: Array=[Batch.DM_ROUTE,route,0,rows.size(),day,now/15,90,0,{},{},{},{},{},now,scan.guards,Activity.tiers,{}]
			var compact:=Batch.run(rows,args)
			var next:=1
			for i in rows.size():
				var p: Dictionary=rows[i]
				if next<compact.size() and compact[next]==i:
					next+=1 # Live reservations must still be checked in script.
					continue
				var kind:=Activity.category(p)
				check(not DM.daily_dm_intent(p,day,kind) or not DM.dm_available(c,p,day,minute,{},true,scan.fixtures,kind,scan),"mixed DM "+str([day,minute,i]))
				rejected+=1
			check(next==compact.size(),"mix candidates require fixture review")
	check(rejected>100,"mix filtering reached the native path")

func payouts() -> void:
	var rows:=people(5).slice(0,10)
	var board: Array=[]
	var deltas: Dictionary={}
	var owners: Dictionary={}
	for i in 10:
		var p: Dictionary=rows[i]
		Roles.init_profile(p)
		p.role_skills.ENTRY=98.0
		owners[p.id]=p
		deltas[p.id]=20 if i<5 else -20
		board.append({"id":p.id,"role":Roles.ROLES[i%5],"team":i/5,"rating":0.75+i*.07})
	var progress:=Batch.run(rows,[Batch.PROGRESS,board,deltas,Roles.ROLES,1,25,World.FLOOR])
	check(progress.size()==110,"prepared results")
	if progress.size()!=110: return
	for i in 10:
		var a: Dictionary=rows[i].duplicate(true)
		var b: Dictionary=rows[i].duplicate(true)
		var role: String=board[i].role
		Roles.experience(a,role,.45 if i<5 else .30)
		for j in 5: b.role_skills[Roles.ROLES[j]]=progress[11*i+2+j]
		b.role_skills[role]=snappedf(b.role_skills[role],.001)
		b.role_matches[role]=int(b.role_matches.get(role,0))+1
		World._finish_live_player(a,board[i],5,i<5,25)
		World._finish_live_player(b,board[i],5,i<5,25,progress,11*i+7)
		check(var_to_bytes(a)==var_to_bytes(b) and progress[11*i+1]==maxi(World.FLOOR,a.elo+deltas[a.id]),"role and form")
	rows[2].role_skills.LURK=30
	check(Batch.run(rows,[Batch.PROGRESS,board,deltas,Roles.ROLES,1,25,World.FLOOR]).is_empty(),"legacy role replay")
	var loads:=Batch.run(rows,[Batch.DM_LOAD,owners,5,15,90])
	check(loads.size()==140,"DM step packet")
	if loads.size()==140:
		for i in 10:
			var form: Dictionary=rows[i].condition.duplicate()
			for j in 5:
				DM._dm_condition_load(form,3)
				check(form.fatigue==loads[i*14+4+j*2] and form.strain==loads[i*14+5+j*2],"DM step")
	var history: Dictionary={}
	var counts: Dictionary={}
	var sample: Array=[]
	for i in 10:
		var id: String=rows[i].id
		counts[id]=[i,4,1]
		sample.append({"id":id,"weapon":"AK","power":15,"sample_minutes":0,"k":0,"d":0,"hs":0,"sample_k":0,"sample_d":0,"sample_hs":0})
		if i<9: DM.DailyProfile.dm(history,id,5,"AK",[1,2,3],12)
	var ledger:=Batch.run(sample,[Batch.SETTLE,counts,15,15,150,{},history.profile_days,"5"])
	check(ledger.size()==220,"DM weapon packet")
	if ledger.size()==220:
		for i in 10:
			var id: String=rows[i].id
			DM.DailyProfile.dm(history,id,5,"AK",counts[id],15)
			var entry:=DM.DailyProfile.bucket(history,id,5)
			if i==9: check(ledger[22*i+18]==-1,"DM new weapon replay")
			else: check(ledger.slice(22*i+18,22*i+22)==PackedFloat64Array(entry.weapons.AK),"DM daily totals")
	var flags:=Batch.run(owners.keys(),[Batch.PROFILES,owners,{rows[0].id:true},{rows[1].id:true},{rows[2].id:true},0,10])
	check(flags==PackedFloat64Array([0,0,0,1,1,1,1,1,1,1]),"job and alias guard")

func dm_growth() -> void:
	var people_by_id: Dictionary={}
	var rows: Array=[]
	var budgets:=[0.0,2.95,3.10,3.20,4.0,5.50,5.60]
	for i in 14:
		var p:={"id":"npc_%04d"%(100+i),"skill":48.5+i,"career_life":{}}
		var data:=DM.Attributes.ensure(p)
		data.age_exact=35.0 if i==7 else 22.0
		data.attribute_caps.aim=float(data.attributes.aim)+0.0014
		var ledger:=DM.Attributes.progress_state(data,5)
		ledger.used=budgets[i%budgets.size()]
		ledger.counts.DEATHMATCH=2.0
		ledger.sources.DEATHMATCH=0.09
		var form:=Activity.Form.ensure(p)
		form.fatigue=i*7.0
		if i==4: form.injury={"start":4,"leave_until":5,"end":10,"severity":1,"kind":"HAND_INJURY","power":9.0}
		if i==8: p.dm_practice={"day":5,"minutes":83}
		people_by_id[p.id]=p
		rows.append(p)
	var loads:=Batch.run(rows,[Batch.DM_LOAD,people_by_id,5,15,90])
	check(loads.size()==14*rows.size(),"DM growth inputs")
	if loads.size()!=14*rows.size(): return
	for i in rows.size():
		var reference: Dictionary=rows[i].duplicate(true)
		var prior: int=Batch.receipts[Batch.DM_GROWTH]
		var weapon: String=["AK-47","AWP","M4A1-S"][i%3]
		# Reference includes the old eager diary sample before credit is applied.
		DM.Attributes.ensure(reference)
		DM._npc_load(reference,weapon,"BALANCED",5,15,5+i)
		DM._npc_load(rows[i],weapon,"BALANCED",5,15,5+i,loads,14*i)
		check(var_to_bytes(reference)==var_to_bytes(rows[i]),"DM growth, condition and diary "+str(i))
		var eligible:=i not in [7,8] and i%7 in [0,1,3,4]
		check(Batch.receipts[Batch.DM_GROWTH]==prior+int(eligible),"DM growth route "+str(i))

func practice_diaries() -> void:
	for i in 5:
		var p:={"id":"npc_%04d"%(201+i),"skill":51.5,"career_life":{}}
		var data:=DM.Attributes.ensure(p)
		var form:=Activity.Form.ensure(p)
		data.attribute_caps.aim=float(data.attributes.aim)+0.0001
		if i==0: data.erase("history_version")
		if i==1:
			DM.Attributes.progress_state(data,5)["used"]=5.60
			data.history_v1=[]
		if i==2: form.injury={"start":4,"leave_until":5,"end":10,"severity":1,"kind":"HAND_INJURY","power":9.0}
		if i==3: p.adaptive_training={"plan":{"focus":"OPENING","start":4,"until":6}}
		var ref:=p.duplicate(true)
		var prior:=DM.Attributes.ensure(ref)
		DM.Attributes._player_growth(ref,prior,"AIM_DUEL",["aim","spray","crosshair"],0.0,1.0,5)
		DM.Attributes.AdaptiveTraining.practice(ref,5,15)
		ref.skill=DM.Attributes.overall(prior)
		DM.Attributes.practice_aim(p,"RIFLE",5)
		check(var_to_bytes(ref)==var_to_bytes(p),"AIM eager diary "+str(i))
		var style:=DM.Arrivals._admission_style(p,"AK-47",5,{})
		Activity.recover_break(p,5,900)
		var normalized: Variant=DM.Arrivals._admission_data(p,"AK-47",5)
		if i==3: check(normalized==null,"Opening skips style normalization")
		ref=p.duplicate(true)
		var old_row:=DM.row(ref,"AK-47",style)
		var entry:=DM.HabitsModule.row(p,"AK-47",style,normalized)
		check(var_to_bytes([old_row,ref])==var_to_bytes([entry,p]),"DM admission "+str(i))

func dm_publication() -> void:
	for archived in [false,true]:
		var expected:={"career_seasons":{"old":{"npc_a":{}}}}
		if archived:
			var awards:=DM.CareerDM.award_state(expected,5)
			awards.archive[str(DM.CareerDM.month(expected,5))]={}
		var actual:=expected.duplicate(true)
		var publication:=DM.CareerDM.Publication.new()
		for i in 12:
			var p:={"id":"npc_%04d"%(i%6),"weapon":"AK","joined_at":120}
			DM.CareerDM.record(expected,p,"map",5,15,[13,12,4],12,50.0,[12.0,12.5],i>0)
			DM.CareerDM.record(actual,p,"map",5,15,[13,12,4],12,50.0,[12.0,12.5],i>0,false,publication)
			check(var_to_bytes(expected)==var_to_bytes(actual),"ordered DM publication "+str([archived,i]))
			if i==0: check(not publication.opened,"ineligible sample cannot open season")
		check(actual.career_profiles.npc_0000.total==[30,26,24,8],"DM lifetime counters")
		check(actual.career_seasons.is_empty()==archived,"archived DM season stays closed")

func career_packets() -> void:
	var actual: Dictionary={}
	var rows: Array=[]
	var counts: Dictionary={}
	for i in 12:
		var p:={"id":"npc_%04d"%i,"weapon":"AK","joined_at":120}
		rows.append(p)
		counts[p.id]=[i,12,4]
		if i<11: DM.CareerDM.record_totals(actual,p,"arena",5,15,[2,3,1])
	var expected:=actual.duplicate(true)
	var publication:=DM.CareerDM.Publication.new()
	publication.bind(actual,"arena")
	check(publication.bound,"existing career directory")
	for p in rows:
		DM.CareerDM.record_totals(expected,p,"arena",5,15,counts[p.id])
		DM.CareerDM.record_totals(actual,p,"arena",5,15,counts[p.id],publication)
	check(var_to_bytes(expected)==var_to_bytes(actual),"DM career, map, weapon counters")
	var fresh:=DM.CareerDM.Publication.new()
	var empty: Dictionary={}
	fresh.bind(empty,"arena")
	check(not fresh.bound and empty.is_empty(),"lazy career creation")

func forecast_and_slots() -> void:
	var day:=5
	var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
	var rows:=people(day)
	var positions: Dictionary={}
	for i in rows.size(): positions[rows[i].id]=i
	var hits:=0
	var slots_checked:=0
	for minute in [15,480,750,1065,1110,1185,1380]:
		var inputs:=Queue._scan_inputs(c,day,minute,false)
		var at:=Queue.stamp(day,minute)
		var args:=[Batch.QUEUE_SLOTS,day,minute,inputs.guards,0,64,rows,positions]
		var slots:=Batch.run(positions.keys(),args)
		check(slots.size()==64,"queue slot packet")
		if slots.size()!=64: return
		for i in rows.size():
			var p: Dictionary=rows[i]
			if slots[i]!=0:
				slots_checked+=1
				check(absi(int(slots[i]))==i+1 and (slots[i]>0)==Queue._can_play(c,p,day,minute,inputs),"physical slot and availability")
			var stop:=floori(float(at)/15)+5
			var answer:=Batch.run([p],[Batch.DM_DEPARTURE,at,stop,inputs.guards])
			if minute==1380: check(answer.is_empty(),"midnight forecast replay")
			if answer.is_empty(): continue
			hits+=1
			for b in range(stop-4,stop):
				if not DM.dm_available(c,p,day,(b*15)%1440,{},true,inputs.fixtures):
					stop=b
					break
			check(answer[0]==stop,"DM departure "+str([p.id,minute]))
			var expected:=DM._departure_bucket(c,p,at,{},inputs.fixtures,true)
			check(expected==DM._departure_bucket(c,p,at,{},inputs.fixtures,true,inputs),"DM budget "+str([p.id,minute]))
		positions[rows[0].id]=1
		check(Batch.run(positions.keys(),args)[0]==0,"stale roster slot replay")
		positions[rows[0].id]=0
	check(hits>0 and slots_checked>0,"native forecast and slot coverage")
	print("MAX forecast checks=",hits," slot checks=",slots_checked)

func large_band() -> void:
	var rows: Array=[]
	var entries: Dictionary={}
	for i in 220:
		var p:={"id":"npc_%04d"%(1000-i),"elo":1250+((i*17)%19)*50}
		rows.append(p)
		entries[p.id]={"since":1100+(i%6)*5,"until":1130 if i%7==0 else 1160}
	var index:=Band.prepare(rows,entries,1140,World.Accounts.owner_id)
	check(index!=null and not index.neighbours.is_empty(),"large native Elo index")
	if index==null: return
	for i in range(0,rows.size(),11):
		var anchor: Dictionary=rows[i]
		var remaining:=rows.filter(func(p): return p.id!=anchor.id)
		for radius in [0,50,175,500,999999]:
			check(index.pool(anchor,radius,0)==Queue.compatible_pool(entries,remaining,anchor.elo,radius,1140),"Elo and ID tie order "+str([i,radius]))
		var since: int=entries[anchor.id].since
		var radius_now:=Band.Policy.radius_at(float(anchor.elo),since,1140)
		check(index.too_few({"fixed":[anchor],"since":since},rows,entries,1140)==(Queue.compatible_pool(entries,remaining,anchor.elo,radius_now,1140).size()<9),"exact upper bound before consumption")
	rows[0].elo=9000
	index=Band.prepare(rows,entries,1140,World.Accounts.owner_id)
	var search:={"fixed":[rows[0]],"since":1100}
	check(index!=null and index.too_few(search,rows,entries,1140),"isolated solo anchor cannot fill ten slots")
	check(index!=null and not index.too_few(search,rows,entries,1141),"stale proof cannot reject a search")

func queue_and_retention() -> void:
	var entries:={"a":{"since":15,"until":99},"b":{"since":14,"until":15},"c":{"since":16,"until":20},"d":{"since":0,"until":15},"e":{"since":12,"until":65}}
	var params:=[Batch.QUEUE_PRUNE,entries,{"b":true},{"e":true},15]
	check(Batch.run(entries.keys(),params)==PackedFloat64Array([5,-2,3,4,-5]),"ordered queue removals, busy before expiry")
	entries.a.until="99"
	check(Batch.run(entries.keys(),params).is_empty(),"malformed queue replay")
	var rows:=people(5)
	var members: Array=[]
	var lookup: Dictionary={}
	for p in rows:
		members.append({"id":p.id})
		lookup[p.id]=p
	var c:={"day":5,"living_world":{"personal_clock_day":5},"clock_faceit_v2":true}
	var dm_hits:=0
	var queue_hits:=0
	for minute in [15,480,750,1065,1110,1380]:
		var inputs:=Queue._scan_inputs(c,5,minute,true)
		var guards:=inputs.guards.duplicate()
		var busy:={rows[1].id:true}
		guards[4]=busy
		var retained:=Batch.run(members,[Batch.DM_RETAIN,5,minute,guards,0,64,lookup])
		var wave:=Activity.ranked_window(5,minute)
		var known:=Batch.run(rows,[Batch.VOLUNTEERS,0,64,5,minute,{},{},lookup,{},{},{},Activity.Athlete.DATA,wave.time_factor,Activity.LifeTime.map_minutes(25),inputs.guards])
		check(retained.size()==64 and known.size()==129,"complete packets")
		if retained.size()!=64 or known.size()!=129: return
		check(retained[1]==-1,"FACEIT owner stays guarded")
		for i in rows.size():
			var p: Dictionary=rows[i]
			if retained[i]>=0:
				dm_hits+=1
				check((retained[i]==1)==DM.dm_available(c,p,5,minute,busy,false,inputs.fixtures),"DM retention "+str([p.id,minute]))
			var marker:=int(known[2*i+2])
			if marker in [-3,-4]:
				queue_hits+=1
				check((marker==-3)==Queue._can_play(c,p,5,minute,inputs),"known owner "+str([p.id,minute]))
	check(dm_hits>0 and queue_hits>0,"native eligibility coverage")
	print("MAX owner checks DM=",dm_hits," FACEIT=",queue_hits)

func duel_tasks() -> void:
	var rows:=people(5)
	var tasks: Array=[]
	var reference: Array=[]
	for i in 32:
		var mode: String=Aim.MODES[i%3]
		var seed_value:=991*i-1000
		var a: Dictionary=rows[i*2]
		var b: Dictionary=rows[i*2+1]
		tasks.append(Aim._prepare_duel(a,b,mode,seed_value))
		reference.append(Aim.simulate(a,b,mode,seed_value))
	var execute:=func(i: int): Aim._run_duel_task(tasks[i])
	await Scheduler.run_cooperative(execute,tasks.size(),4,self,Scheduler.WORLD,"AIM parity")
	for i in tasks.size():
		check(not reference[i].is_empty() and var_to_bytes(tasks[i].result)==var_to_bytes(reference[i]),"AIM score and timeline "+str(i))

func worker_and_sleep_guards() -> void:
	var day:=223
	var minute:=1065
	var at:=Queue.stamp(day,minute)
	var rows:=people(day)
	var jobs:={rows[0].id:{"helper":rows[1].id}}
	var helpers:={rows[1].id:rows[0].id}
	var contracts:={rows[2].id:true}
	var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true,
		"darknet_service":{"npc_active":jobs,"npc_helpers":helpers}}
	var scan:=Queue._scan_inputs(c,day,minute,true)
	check(scan.worker_ids.size()==2 and jobs.size()==1,"worker filter does not modify jobs")
	var window:=Activity.ranked_window(day,minute)
	for i in range(3,63):
		rows[i].staff_start=1
	var sleeper: Dictionary=rows[63]
	sleeper.npc_activity.merge({"sleep_plan_day":day,"sleep_plan_start":at,"sleep_plan_end":at+30},true)
	sleeper.life_intervals=[{"start":at-30,"end":at,"kind":"TRAINING"}]
	var request: Array=[Batch.VOLUNTEERS,0,64,day,minute,{},{},{},{},contracts,{},Activity.Athlete.DATA,
		window.time_factor,Activity.LifeTime.map_minutes(25),scan.guards,Activity.tiers,scan.worker_ids]
	var result:=Batch.run(rows,request)
	check(result.size()==127,"only the reserved sleeper was removed")
	if result.size()!=127: return
	for i in 63:
		if i<3:
			check(result[1+i*2]==i and result[2+i*2]==-1,"worker, helper or tracked owner returned in order")
		else:
			check(result[1+i*2]==-1-i and result[2+i*2]>=0,"staff retains original rolls for shift check")
	sleeper.life_intervals[0].end=at+1
	result=Batch.run(rows,request)
	check(result.size()==129 and result[-2]==63,"simultaneous booking falls back to script")
	sleeper.life_intervals[0].end=at
	request[10]={sleeper.id:true}
	check(Batch.run(rows,request).size()==129,"pending fixture keeps priority over sleep")
	request[16]=null
	check(Batch.run(rows,request).is_empty(),"malformed job filter replays the scan")

func overnight_admissions() -> void:
	var day:=224
	var rows:=people(day)
	var resolved:=0
	var accepted:=0
	var mix_joins:=0
	rows[1].faceit_no_account=true
	rows[2].npc_activity.sleep_plan_day=day
	rows[2].npc_activity.sleep_plan_start=Queue.stamp(day,0)
	rows[2].npc_activity.sleep_plan_end=Queue.stamp(day,480)
	for minute in [0,1,15,51,90,120,350,420,435,450,480,1005,1245,1351,1439]:
		var now:=Queue.stamp(day,minute)
		for i in rows.size():
			var p: Dictionary=rows[i]
			p.condition.fatigue=[25.0,25.1,41.0,59.9,70.0,89.0][i%6]
			p.condition.strain=60.0
			if i>=24 and i%2==1: p.career_life.mix="Example"
			p.npc_activity.last_end=now-[0,1,38,124,239,301,1500][i%7]
			if i%3==0: p.condition.last_npc_wake_at=now-120
			elif i%3==1: p.condition.last_npc_sleep_day=day
			if i%4==0: p.ranked_psychology={"until":day-1,"reaction":"CHASE"}
		var window:=Activity.ranked_window(day,minute)
		var args:=[Batch.VOLUNTEERS,0,rows.size(),day,minute,{},{},{},{},{},{},Activity.Athlete.DATA,window.time_factor,Activity.LifeTime.map_minutes(25)]
		var packet:=Batch.run(rows,args)
		check(not packet.is_empty(),"overnight admission packet")
		# Compare only actual volunteers. No account or a reserved sleep
		# can rule out a player before the ranked intent roll is consulted.
		var raw:=Batch.run(rows,[Batch.QUEUE,0,rows.size(),day,minute,{},{},{},{},{},{}])
		check(not raw.is_empty(),"overnight queue inputs")
		var deferred: Dictionary={}
		for j in range(1,packet.size(),2):
			deferred[int(packet[j])]=int(packet[j+1])
		check(not deferred.has(-2),"player without an account cannot volunteer")
		for j in range(1,raw.size(),2):
			var tag:=int(raw[j])
			if tag>=0:
				check(deferred.get(tag)==-1,"sleep review stays in script")
				continue
			if deferred.has(tag) and deferred[tag]!=-2: continue
			var i:=-tag-1
			var joined:=deferred.has(tag)
			check(joined==Activity._wants_ranked_in_window(rows[i],window),"overnight intent "+str([minute,i]))
			resolved+=1
			accepted+=int(joined)
			if joined and rows[i].career_life.has("mix"): mix_joins+=1
	check(resolved>300 and accepted>0 and mix_joins>0,"overnight, mix and fatigue coverage")

func voluntary_dm_declines() -> void:
	Activity._load_clubs()
	var rejected:=0
	var inside_cap:=0
	for day in [5,6,7,223,224]:
		var rows:=people(day)
		var c:={"day":day,"living_world":{"personal_clock_day":day},"clock_faceit_v2":true}
		var scan:=Queue._scan_inputs(c,day,1351,true)
		var now:=Queue.stamp(day,1351)
		for mode in ["solo","club"]:
			for i in rows.size():
				var p: Dictionary=rows[i]
				# Missing ledger forces script presence, even on a winning draw.
				p.erase("npc_activity")
				if mode=="club": p.career_life.club=Activity.division_tags[["T1","T2","T3"][i%3]][0]
			var packet:=Batch.run(rows,[Batch.DM_ROUTE,range(64),0,64,day,now/15,90,0,{},{},{},{},{},now,scan.guards,Activity.tiers])
			check(packet.size()==65,"uncertain DM packet")
			for j in range(1,packet.size()):
				var p: Dictionary=rows[j-1]
				var code:=int(packet[j])>>7
				var wants:=DM.daily_dm_intent(p,day,Activity.category(p))
				check(code==(0 if wants else 4),"voluntary DM "+str([p.id,day,mode]))
				if code==4:
					rejected+=1
					if mode=="club" and DM.HabitsModule._daily_choice(p,day,DM.DailyDmChoice.PRO_INTENT)<(60 if Activity.weekend(day) else 40): inside_cap+=1
	check(rejected>100 and inside_cap>0,"full professional and regular DM lotteries")

func monthly_bonds() -> void:
	var keys: Array=[]
	var people_by_id: Dictionary={}
	var records: Dictionary={}
	for i in 520:
		var id:="npc_%04d"%i
		keys.append(id)
		people_by_id[id]={"id":id}
		records[id]={"status":"CONTACT"}
	records[keys[4]]={"status":"FRIEND","last_day":1}
	records[keys[128]]={"status":"FRIEND","last_day":165}
	records[keys[255]]={"status":"FRIEND","last_day":164}
	records[keys[256]]={}
	records[keys[414]]={"status":"FRIEND"}
	people_by_id[keys[430]].id="other"
	records.erase(keys[435])
	people_by_id.erase(keys[436])
	keys.append("npc_alt_0103_2")
	people_by_id[keys[-1]]={"id":keys[-1]}
	records[keys[-1]]={"status":"CONTACT"}
	var args:=[Batch.SOCIAL_REVIEW,records,people_by_id,"npc_0005",224,0,256]
	for slot in [255,256,414,430,435,520]:
		args[6]=mini(keys.size(),args[5]+256)
		check(Batch.run(keys,args)==PackedFloat64Array([slot]),"monthly bond candidate "+str(slot))
		args[5]=slot+1
	args[5]=257
	args[6]=400
	check(Batch.run(keys,args)==PackedFloat64Array([400]),"bounded monthly scan")
	records[keys[268]]={"status":"FRIEND","last_day":10}
	check(Batch.run(keys,args)==PackedFloat64Array([268]),"review observes newly changed bond")
	args[6]=keys.size()+1
	check(Batch.run(keys,args).is_empty(),"malformed social packet")

func monthly_review_parity() -> void:
	var social=preload("res://scripts/living_world/social.gd")
	var peers: Dictionary={}
	for p in people(224):
		p.name=p.id
		p.career_life={"events":[],"relations":{},"social_bonds":{},"mix":"","club":""}
		peers[p.id]=p
	for p in peers.values():
		var i:=0
		for id in peers:
			i+=1
			if id==p.id: continue
			p.career_life.social_bonds[id]={"status":"FRIEND" if i%7==0 else "CONTACT","trust":38,"last_day":30 if i%3==0 else 199}
	var c:={"living_world":{"events":[]},"_world_generation_active":true}
	var expected:=peers.duplicate(true)
	var reference:=c.duplicate(true)
	var enabled:=Batch.enabled
	Batch.enabled=false
	social.social_day(reference,224,expected)
	Batch.enabled=enabled
	var before:=Batch.receipts[Batch.SOCIAL_REVIEW]
	var clock_batches:=Batch.clock_batches
	Batch.clock_batches=true
	social.social_day(c,224,peers)
	Batch.clock_batches=clock_batches
	check(Batch.receipts[Batch.SOCIAL_REVIEW]>before,"monthly review used the native scan")
	check(not c.living_world.events.is_empty(),"monthly review actually settled inactive bonds")
	check(var_to_bytes(peers)==var_to_bytes(expected) and c==reference,"monthly review order and both sides of each bond")

func _run() -> void:
	Batch.trace=true
	monthly_review_parity()
	overnight_admissions()
	voluntary_dm_declines()
	monthly_bonds()
	worker_and_sleep_guards()
	for day in [1,2,5,7]: admissions(day)
	contested_duels()
	staff_shifts()
	reserved_dm_seats()
	club_arrivals()
	mixed_arrivals()
	payouts()
	dm_growth()
	practice_diaries()
	dm_publication()
	career_packets()
	forecast_and_slots()
	large_band()
	queue_and_retention()
	await duel_tasks()
	var rows:=people(5)
	var entries: Dictionary={}
	for p in rows: entries[p.id]={"since":1110,"until":1160}
	var index:=Band.prepare(rows,entries,1140,World.Accounts.owner_id)
	check(index!=null and not index.neighbours.is_empty(),"native Elo index")
	if index!=null:
		for row in rows:
			var expected:=Queue.compatible_pool(entries,rows.filter(func(p): return p.id!=row.id),row.elo,250,1140)
			check(index.pool(row,250,0)==expected,"mutual radius")
	for op in range(Batch.VOLUNTEERS,Batch.DM_GROWTH+1):
		check(Batch.receipts[op]>0,"missing native operation %d"%op)
		check(Batch.run([],[op]).is_empty(),"malformed packet")
	for limit in [1,4]:
		var calls: Array=[]
		calls.resize(13)
		calls.fill(0)
		var lock:=Mutex.new()
		var job:=func(index_id: int):
			lock.lock()
			calls[index_id]+=1
			lock.unlock()
		var handle:=Scheduler.begin_cooperative(job,calls.size(),limit)
		await Scheduler.finish_cooperative(handle,self)
		await Scheduler.finish_cooperative(handle,self)
		check(handle.joined and calls.count(1)==calls.size(),"wake and join exactly once")
	if failures==0: print("PASS MAX dispatch checks=",checked)
	quit(0 if failures==0 else 1)
