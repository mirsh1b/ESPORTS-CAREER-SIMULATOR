extends RefCounted

const Circuit=preload("res://scripts/pro_circuit.gd")
const Dates=Circuit.Dates
const Mail=preload("res://scripts/player_mail.gd")
const A=preload("res://scripts/amateur_circuit.gd")
const Activity=A.Activity
const KEY:="streamers_battle"
const TITLE:="BetBoom Streamers Battle CS"
const Schedule=preload("res://scripts/battle_schedule.gd")
const DAYS:=Schedule.DAYS
const STAGES:=["Четвертьфинал","Полуфинал","Финал"]
const Profiles=preload("res://scripts/russian_streamers.gd")
const HOSTS:=["strogo","buster","shadowkek","evelone","aunkere","ct0m","mokrivskyi","skywhywalker","serega pirat","vladragovsky","recrent","dmitrylixxx","pch3lk1n","sl4m","dangerlyoha","overdrive","dread","tarik","jasonr","ohnepixel"]
const PRIZE:=5000

static func stage(day:int,c:Dictionary={})->int:
	var e:Dictionary=c.get(KEY,{})
	if not e.is_empty() and day>=int(e.start) and day<=Schedule.date_of(e,2):
		for phase in 3:
			if day==Schedule.date_of(e,phase): return phase
		return -1
	var i:=DAYS.find(posmod(Dates.weekday(day)-3,7))
	return i if i>=0 and Circuit.media_week(day-DAYS[i]) else -1

static func _name(p:Dictionary)->String:
	return str(p.get("public_handle",p.name))

static func _pool(c:Dictionary,start:int)->Dictionary:
	var pros:=[]
	var hosts:=[]
	var guests:=[]
	var people:={}
	var clubs:={}
	var market=load("res://scripts/club_market.gd")
	var starters:={}
	var context:Dictionary=market.lineup_context(c,true)
	for b in context.clubs.values():
		for deal in b.roster: clubs[deal.id]=b.tag
		for member in market.lineup(c,b.tag,false,Callable(),context,true):
			if clubs.get(member.id)==b.tag: starters[member.id]=true
	for p in c.faceit_players:
		if p.has("retired_day") or p.get("retired",false) or A.Injuries.blocked(p,start): continue
		var nick:=_name(p).to_lower()
		var label:=str(p.get("npc_occupation_label_ru","")).to_lower()
		var host:=nick in HOSTS
		var source:=Profiles.lookup_profile(p.id)
		var known:bool=not source.is_empty() and not source.get("media_pack_v1",false) and not Profiles.Expansion.Special.is_identity(p.id)
		var guest:bool=Activity.dota_occupation(p)!="" or label.contains("ютуб") or label.contains("блогер") or p.get("cs2_media_guest_v1",false)
		guest=guest or (known and (p.get("npc_category")=="STREAMER" or p.get("streamer_pack",false)))
		if not host and not guest and not clubs.has(p.id): continue
		people[p.id]=p
		if host: hosts.append(p.id)
		elif guest: guests.append(p.id)
		elif starters.has(p.id): pros.append(p.id)
	var seed_value:="%s/%s/"%[c.get("world_seed",0),start]
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value.hash()
	for pool in [pros,hosts,guests]:
		for i in range(pool.size()-1,0,-1):
			var j:=rng.randi_range(0,i)
			var tmp:String=pool[i]
			pool[i]=pool[j]
			pool[j]=tmp
	return {"pros":pros,"hosts":hosts,"guests":guests,"people":people,"clubs":clubs,"teams":context.clubs}

static func prepare(c:Dictionary,day:int)->void:
	# A save opened partway through the invitation week can still join.
	var start:=day+1+posmod(2-Dates.weekday(day),7)
	if int(c.get(KEY,{}).get("start",0))>=start or not Circuit.media_week(start): return
	var pool:=_pool(c,start)
	if pool.hosts.size()<8 or pool.guests.size()<8 or pool.pros.size()<24: return
	# Keep guest slots open to both communities, even with a large CS pool.
	var dota:Array=pool.guests.filter(func(id):return Activity.dota_occupation(pool.people[id])=="DOTA_PRO")
	var creators:Array=pool.guests.filter(func(id):return str(pool.people[id].get("npc_occupation_label_ru","")).to_lower().contains("блогер"))
	for group in [dota,creators]:
		if group.is_empty(): continue
		pool.guests.erase(group.front())
		pool.guests.push_front(group.front())
	var key:="battle/%d"%start
	var e:={"key":key,"start":start,"teams":[],"alive":range(8),"matches":[],"answer":"NONE","round":0,"champion":-1,"human":-1}
	var deal:Dictionary=c.get("pro_career",{}).get("contract",{})
	var roll:=posmod(("%s/%s"%[key,c.get("world_seed",0)]).hash(),100)
	if int(deal.get("start",0))<=day and int(deal.get("end",0))>start and not str(deal.get("tag","")).is_empty():
		var tier:=A.GameData.current_tier(c,deal.tag,str(deal.get("tier","T3")))
		if pool.teams.has(deal.tag): tier=["T3","T2","T1"][clampi(int(pool.teams[deal.tag].tier),0,2)]
		if roll<{"T1":80,"T2":65,"T3":50}.get(tier,50):
			e.human=roll%8
			e.answer="PENDING"
	# Snake draft: weaker captains pick the highest Elo pros first.
	var picks:Array=pool.pros.slice(0,24)
	picks.sort_custom(func(x,y):return pool.people[x].elo>pool.people[y].elo)
	var hosts:Array=pool.hosts.slice(0,8)
	hosts.sort_custom(func(x,y):return pool.people[x].elo<pool.people[y].elo)
	for i in 8:
		var ids:=[hosts[i],pool.guests[i],picks[i],picks[15-i],picks[16+i]]
		var names:=ids.map(func(id):return _name(pool.people[id]))
		e.teams.append({"name":names[0],"ids":ids,"names":names})
	if not Schedule.schedule(c,e,start): return
	Schedule.refresh(e)
	c[KEY]=e
	Schedule.release_scrims(c,e)
	var calendar:="Четвертьфиналы %s · полуфиналы %s · финал %s. Начало в 18:00."%[Dates.date_text(e.dates[0]),Dates.date_text(e.dates[1]),Dates.date_text(e.dates[2])]
	var captains:Array=e.teams.map(func(t):return t.name)
	Mail.send(c,key+"/draw","INFO",TITLE,"BATTLE_DRAW",calendar+"\n\nКапитаны — "+", ".join(captains)+".\n\nОткрой турнир, чтобы посмотреть пятёрки, пары и результаты.",key,0,day)
	if e.human>=0:
		var team:Dictionary=e.teams[e.human]
		var text:="Собираю пятёрку на %s. Сыграешь за нас?\n\nСо мной в составе — %s. Пятое место предлагаю тебе.\n\n%s и %s играем BO1, финал %s — BO3. Начало в 18:00. Победителям по $%d. Если занят клубом или пропустишь игру, выйдет запасной."%[TITLE,", ".join(team.names.slice(1,4)),Dates.date_text(e.dates[0]),Dates.date_text(e.dates[1]),Dates.date_text(e.dates[2]),PRIZE]
		Mail.send(c,key,"BATTLE",team.name,"BATTLE_INVITE",text,key,start,day,{"start":start,"captain":team.name})

static func reply(c:Dictionary,m:Dictionary,accept:bool)->bool:
	if m.get("kind")!="BATTLE" or Mail.opportunity(c,m).is_empty(): return false
	var e:Dictionary=c[KEY]
	e.answer="ACCEPTED" if accept else "DECLINED"
	if accept:
		var team:Dictionary=e.teams[int(e.human)]
		team.backup=team.ids[4]
		team.ids[4]="you"
		team.names[4]=c.player_name
		Schedule.refresh(e)
		Schedule.release_scrims(c,e)
	return true

static func reserve(c:Dictionary,day:int)->int:
	return Schedule.maps(c,day)

static func _side(c:Dictionary,t:Dictionary,pool:Dictionary,used:Dictionary,live:Array,allow:bool)->Array:
	var roster:=[]
	for i in 5:
		var id:String=t.ids[i]
		var player:Dictionary={}
		if id=="you" and allow:
			player=load("res://scripts/faceit_world.gd").player_profile(c)
			player.elo=A.A.primary(c,"elo",650)
			player.name=c.player_name
		else:
			var options:Array=[t.backup if id=="you" else id]
			options.append_array(pool.pros if i>=2 else (pool.hosts if i==0 else pool.guests))
			for candidate in options:
				if candidate!=id and used.has(candidate): continue
				if i>=2 and candidate not in pool.pros: continue
				var p:Dictionary=pool.people.get(candidate,{})
				if p.is_empty() or Activity.fixture_unavailable(c,p,c.day,1080,live): continue
				# A late substitute may already have played a morning scrim.
				if candidate!=id:
					if Schedule.Slots.reserved(c,candidate,c.day,1080,true): continue
					var usage:Dictionary=p.get("npc_activity",{}).get("calendar",{}).get(str(c.day),{})
					if int(usage.get("pro_scrims",0))>0: continue
				var tag:String=pool.clubs.get(candidate,"")
				if tag!="" and not Activity.pending_club_fixture(c,{"career_life":{"club":tag}},c.day).is_empty(): continue
				player=p
				used[candidate]=true
				break
		if player.is_empty(): return []
		roster.append(player)
	return roster

static func play(c:Dictionary,allow:bool,broadcast:Callable=Callable())->int:
	var e:Dictionary=c.get(KEY,{})
	if e.is_empty() or e.round>=3 or int(c.day)!=Schedule.date_of(e,int(e.round)): return 0
	if Schedule.clash(c,c.day):
		if Schedule.schedule(c,e,int(c.day)+1):
			Schedule.release_scrims(c,e)
			Mail.send(c,e.key+"/delay/%d"%c.day,"INFO",TITLE,"BATTLE_DRAW","Из-за пересечения с официальным матчем следующий этап перенесён на %s, 18:00. Новые даты доступны в турнире."%Dates.date_text(e.dates[int(e.round)]),e.key)
		else:
			e.cancelled=true
			e.round=3
			Mail.send(c,e.key+"/void","INFO",TITLE,"BATTLE_REPORT","Турнир отменён. Нет свободных игровых дней.",e.key)
		return 0
	if e.answer=="PENDING":
		e.answer="EXPIRED"
		Mail.resolve(c,"BATTLE",e.key,e.start,"EXPIRED")
	var pool:=_pool(c,c.day)
	var live:Array=load("res://scripts/faceit_world.gd").live_ids(c)
	var used:={}
	for team in e.teams:
		for id in team.ids: used[id]=true
	var next:=[]
	var played:=0
	var report:PackedStringArray=[]
	for k in range(0,e.alive.size(),2):
		var a:=int(e.alive[k])
		var b:=int(e.alive[k+1])
		var left:=_side(c,e.teams[a],pool,used,live,allow)
		var right:=_side(c,e.teams[b],pool,used,live,allow)
		var target:=2 if e.round==2 else 1
		var wins:=[0,0]
		var maps:=[]
		var elapsed:=0
		var row:={"day":c.day,"a":a,"b":b,"maps":maps,"lineups":[left.map(func(p):return p.id),right.map(func(p):return p.id)]}
		while left.size()==5 and right.size()==5 and wins.max()<target:
			var map:String=A.MAPS[(int(c.day)+k+maps.size())%A.MAPS.size()]
			var lobby:={"ours":A._role_rows(left),"theirs":A._role_rows(right),"our_avg":A.average(left),"enemy_avg":A.average(right)}
			load("res://scripts/club_market.gd").prepare_lobby(lobby,map)
			var simulator=load("res://scripts/match_simulator.gd").new()
			var seed_value:=("%s/%s/%s/%s"%[e.key,int(e.round),k,map]).hash()
			var human_side:=0 if "you" in row.lineups[0] else (1 if "you" in row.lineups[1] else -1)
			var result:Dictionary
			if human_side>=0 and broadcast.is_valid():
				simulator.start_match(c,map,seed_value,lobby)
				await broadcast.call({"simulator":simulator,"map":map,"mix_cup":true,"battle":true,"tier":TITLE,
					"stage":STAGES[int(e.round)],"best_of":2*target-1,"map_number":maps.size()+1,
					"wins_a":wins[0],"wins_b":wins[1],"human_side":human_side,
					"opponent":e.teams[b if human_side==0 else a].name,
					"team_meta":{"0":{"name":e.teams[a].name,"mark":"A"},"1":{"name":e.teams[b].name,"mark":"B"}}})
				while not simulator.finished: simulator.play_round()
				result=simulator.result
			else:
				result=simulator.simulate_match(c if human_side>=0 else {},map,seed_value,lobby)
			var duration:=Activity.LifeTime.map_minutes(result.rounds.size())
			Activity.reserve_roster(c,result.scoreboard,c.day,1080+elapsed,duration,"TEAM MATCH DAY")
			elapsed+=duration
			wins[0 if result.won else 1]+=1
			var detail:="%s %d:%d"%[map,result.our_score,result.enemy_score]
			for p in result.scoreboard:
				if p.id=="you":
					played+=1
					detail+=" · ты %d/%d"%[p.kills,p.deaths]
					A.Form.update(c,"MATCH",c.day,float(p.rating),result.won==(int(p.team)==0),result.rounds.size())
			maps.append(detail)
		if left.is_empty() and right.is_empty():
			e.round=3
			e.cancelled=true
			Mail.send(c,e.key+"/void","INFO",TITLE,"BATTLE_REPORT","Турнир остановлен. Обе команды не смогли собрать пятёрки.")
			return played
		var winner:=a if right.is_empty() or wins[0]>wins[1] else b
		next.append(winner)
		row.winner=winner
		row.changes=[]
		for side in 2:
			var team:Dictionary=e.teams[a if side==0 else b]
			var actual:Array=left if side==0 else right
			for i in actual.size():
				if actual[i].id!=team.ids[i]:
					row.changes.append("%s → %s"%[team.names[i],_name(actual[i])])
		e.matches.append(row)
		report.append("%s — %s · %s"%[e.teams[a].name,e.teams[b].name,", ".join(maps) if maps else "техническая победа "+e.teams[winner].name])
		if e.answer=="ACCEPTED" and e.human in [a,b] and not row.changes.is_empty(): report.append("Замены · "+", ".join(row.changes))
	var phase:int=e.round
	e.round=phase+1
	e.alive=next
	Schedule.refresh(e)
	if next.size()==1:
		e.champion=next[0]
		report.append("Победитель — команда "+e.teams[next[0]].name)
		if played>0 and e.human==e.champion:
			A.Data.state(c).balance+=PRIZE
			report.append("Твои призовые — $%d."%PRIZE)
		if not c.has("battle_archive"): c.battle_archive=[]
		c.battle_archive.push_front(e.duplicate(true))
		if c.battle_archive.size()>12: c.battle_archive.pop_back()
	Mail.send(c,e.key+"/%d"%phase,"INFO",TITLE,"BATTLE_REPORT",STAGES[phase]+"\n"+"\n".join(report),e.key)
	return played
