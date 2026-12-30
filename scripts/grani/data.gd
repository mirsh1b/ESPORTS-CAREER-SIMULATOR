extends RefCounted

const Rounds = preload("res://scripts/grani/rounds.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Legends=preload("res://scripts/grani/legends.gd")
const GROUPS := ["Все награды","FACEIT","Рекорды","Про-сцена","Команда","Тренировки","Раунды","Оружие","Карты","Пасхалки"]
const MODES := {"FACEIT":"FACEIT","AMATEUR":"Миксы","TRIAL":"Просмотр","OFFICIAL":"Про-сцена"}
const COMBAT := [
	["ace","Эйс","Убей всех пятерых соперников за один раунд.","crown",2],
	["last_three","Один против троих","Выиграй клатч, оставшись против трёх или более соперников.","shield",3],
	["clutch","Стальные нервы","Выиграй 10 клатчей, оставшись последним в команде.","medal",1],
	["triple_hs","Три в голову","Сделай три убийства в голову за один раунд.","target",2],
	["quad","Минус четыре","Сделай четыре убийства за один раунд.","bolt",3],
	["entry","Первый контакт","Сделай первое убийство раунда 100 раз.","up",4],
	["trade","За своего","Сделай 50 разменов за погибших союзников.","team",1],
	["flash","Ослепительная игра","Помоги союзникам флешкой 25 раз.","star",0],
	["plant","Бомба установлена","Установи бомбу 25 раз за атаку.","clock",2],
	["defuse","Сапёр","Обезвредь бомбу 10 раз за защиту.","shield",4],
	["flawless","Без потерь","Уничтожьте всю команду соперника впятером без единой потери.","team",0],
	["AWP","На прицеле","Сделай 100 убийств с AWP.","target",0],
	["RIFLE","Крепкая очередь","Сделай 500 убийств из автоматических винтовок.","cross",3],
	["SMG","На короткой","Сделай 100 убийств из пистолетов-пулемётов.","bolt",1],
	["PISTOL","Запасной план","Сделай 100 убийств из пистолетов.","cross",5],
	["pistol3","Три с пистолета","Убей троих из пистолета в одном раунде.","star",5]
]
var cards: Array[Dictionary]=[]
var main: Dictionary
var stats: Dictionary
var seasons: Array
var book: Dictionary
var opened:=0

static func num(n: int) -> String:
	var s:=str(absi(n))
	var i:=s.length()-3
	while i>0:
		s=s.insert(i," ")
		i-=3
	return ("−" if n<0 else "")+s

func _add(id: String,group: int,title: String,goal: String,icon: String,h: int,value: float,target: float=1,desc: String="",receipt: Dictionary={}) -> void:
	var done:=value>=target
	if done: opened+=1
	var progress:=num(int(value))+" / "+num(int(target))
	if id=="rating": progress=("%.2f / 2.00"%value).replace(".",",")
	var stamp: Dictionary=book.get("first",{}).get(id,receipt) if done else {}
	if id in Rounds.GOALS and stamp.has("map"):
		desc=str(stamp.map).capitalize()+" · раунд "+str(int(stamp.get("round",0)))
	if desc.is_empty(): desc=str(stamp.get("detail",""))
	if desc.is_empty(): desc=GROUPS[group] if target==1 else num(int(value))
	cards.append({"id":id,"group":group,"title":title,"goal":goal,"icon":icon,"h":h,"done":done,
		"remaining":ceili(target-value),"ratio":clampf(value/target,0,1),"progress":progress,"desc":desc if done else progress,"stamp":stamp})

func _elo(goal: int) -> void:
	var peak:=maxi(int(main.get("peak_elo",0)),int(main.get("elo",0)))
	var first: Dictionary={}
	var number:=int(main.get("personal_news",{}).get("elo_crossings",{}).get(str(goal),0))
	for row in main.get("match_archive",[]):
		if number>0 and row is Dictionary and int(row.get("number",0))!=number: continue
		if row is Dictionary and int(row.get("elo",0))>=goal and int(row.elo)-int(row.get("delta",0))<goal:
			first=row
			break
	var key:="elo"+str(goal)
	first=book.get("first",{}).get(key,first)
	peak=maxi(peak,int(first.get("elo",0)))
	var caption:=num(int(first.get("elo",peak)))+" Elo"
	if first.has("map"): caption+=" · "+str(first.map).capitalize()
	_add(key,1,"Высота "+num(goal),"Достигни "+num(goal)+" Elo на основном аккаунте FACEIT.","up",1 if goal==3000 else 2,peak,goal,caption,first)

func _milestone(unlocked: Dictionary,key: String,group: int,title: String,goal: String,icon: String,h: int) -> void:
	_add(key,group,title,goal,icon,h,int(unlocked.has(key)),1,"",unlocked.get(key,{}))

func _team(c: Dictionary,pro: Dictionary) -> void:
	var invite:=int(pro.get("first_trial_invite_day",0))
	for msg in c.get("player_mail",{}).get("messages",[]):
		if msg is Dictionary and msg.get("subject")=="TRIAL_INVITE":
			var day:=int(msg.get("day",0))
			if day>0 and (invite==0 or day<invite): invite=day
	_add("invite",4,"В поле зрения","Получи приглашение на просмотр в клуб.","mail",4,int(invite>0 or not pro.get("invitations",[]).is_empty()),1,"Приглашение",{"day":invite})
	var created:=int(pro.get("first_roster_day",0))
	var played:=int(c.get("development",{}).get("practice_v2",{}).get("counts",{}).get("AMATEUR",0))
	var teams: Array=pro.get("amateur_archive",[]).duplicate()
	teams.append(pro.get("amateur",{}))
	for a in teams:
		if not a is Dictionary: continue
		played=maxi(played,int(a.get("matches",0)))
		var day:=int(a.get("created",0))
		if day>0 and str(a.get("origin_mix","")).is_empty() and (created==0 or day<created): created=day
	_add("roster",4,"Своя пятёрка","Собери собственный микс из пяти игроков.","team",3,int(created>0),1,"Микс создан",{"day":created})
	_add("mix",4,"На старте","Сыграй первую карту за любительскую команду.","flag",1,played,1,"Первая карта")

func collect(c: Dictionary) -> void:
	cards.clear()
	opened=0
	var accounts: Dictionary=c.get("faceit_accounts",{})
	main=c if accounts.get("active","main")=="main" else accounts.get("own",{}).get("main",{}).get("data",{})
	stats=main.get("stats_totals",{})
	var m: Dictionary=c.get("career_museum",{})
	var unlocked: Dictionary=m.get("unlocked",{})
	book=m.get("grani_rounds",{})
	var pro: Dictionary=c.get("pro_career",{})
	_elo(3000)
	seasons=main.get("faceit_season",{}).get("archive",[]).duplicate()
	seasons.reverse()
	var champion: Dictionary={}
	for row in seasons:
		if row is Dictionary and row.get("reward")=="SEASON CHAMPION": champion=row
	var titles: Dictionary=main.get("faceit_social",{}).get("season_titles",{})
	var win:=not champion.is_empty() or "SEASON CHAMPION" in titles.values()
	var message:="Чемпион FACEIT"
	var season_stamp:={}
	if not champion.is_empty():
		message="Сезон %d · %s Elo"%[int(champion.number),num(int(champion.elo))]
		season_stamp={"day":c.get("faceit_season_awards",{}).get("archive",{}).get(str(champion.number),{}).get("end_day",0),"detail":message}
	_add("champion",1,"Чемпион сезона","Сыграй минимум 10 матчей FACEIT и закончи сезон первым по приросту Elo.","crown",0,int(win),1,message,season_stamp)
	_milestone(unlocked,"FIRST_PRO_WIN",3,"Гроза профи","Обыграй на FACEIT соперника из профессионального клуба.","shield",2)
	var best: Dictionary=m.get("best",{})
	var rating:=maxf(float(stats.get("best_rating",0)),float(best.get("rating",0)))
	var caption:=("Рейтинг %.2f"%rating).replace(".",",")
	if best.has("map") and rating==float(best.rating): caption+=" · "+str(best.map).capitalize()
	_add("rating",2,"Идеальная карта","Получи рейтинг 2,00 или выше за карту.","target",3,rating,2,caption,best if rating==float(best.get("rating",-1)) else {})
	_add("mvps",2,"Самый ценный","Стань лучшим игроком матча FACEIT 100 раз.","star",4,stats.get("mvps",0),100,num(stats.get("mvps",0))+" MVP")
	_add("best_kills",2,"Полсотни","Сделай 50 убийств за одну карту FACEIT.","bolt",5,stats.get("best_kills",0),50,num(stats.get("best_kills",0))+" за карту")
	_add("wins",1,"500 побед","Выиграй 500 матчей FACEIT.","laurel",0,main.get("wins",0),500)
	_milestone(unlocked,"FIRST_CONTRACT",3,"Первый контракт","Подпиши первый профессиональный контракт.","book",0)
	_milestone(unlocked,"FIRST_TROPHY",4,"Первый трофей","Выиграй первый турнир с командой.","trophy",0)
	for spec in COMBAT:
		var id: String=spec[0]
		_add(id,7 if id in ["AWP","RIFLE","SMG","PISTOL","pistol3"] else 6,spec[1],spec[2],spec[3],spec[4],book.get("totals",{}).get(id,0),Rounds.GOALS[id],"За карьеру · "+num(book.get("totals",{}).get(id,0)))
	_add("matches",1,"Тысяча матчей","Сыграй 1 000 матчей FACEIT.","grid",1,main.get("matches",0),1000)
	_elo(3500)
	_add("kills",2,"Меткий стрелок","Сделай 15 000 убийств на FACEIT.","target",1,stats.get("kills",0),15000)
	_add("headshots",2,"Только в голову","Сделай 5 000 убийств в голову на FACEIT.","target",5,stats.get("headshots",0),5000)
	_add("ct_wins",2,"Держим точку","Выиграй 1 000 раундов за защиту на FACEIT.","shield",1,stats.get("ct_wins",0),1000)
	_add("t_wins",2,"Прорыв","Выиграй 1 000 раундов за атаку на FACEIT.","flag",2,stats.get("t_wins",0),1000)
	var h:=5
	for map_name in ["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]:
		var title:=str(map_name).capitalize()
		_add(map_name,8,"Знаток "+title,"Выиграй 250 матчей FACEIT на "+title+".","map",h,main.get("map_stats",{}).get(map_name,{}).get("wins",0),250,title+" · 250 побед")
		h-=1
	_team(c,pro)
	_add("official",3,"Дебют на сцене","Сыграй официальную карту за клуб.","flag",1,pro.get("matches",0),1,"Первая карта")
	_milestone(unlocked,"WORLD_TOP20",3,"Мировая элита","Попади в двадцатку лучших игроков года.","star",3)
	_add("MILLION",3,"Первый миллион","Заработай 1 000 000 $ за карьеру.","medal",0,maxi(1000000 if unlocked.has("MILLION") else 0,Memories.income(c)),1000000,"1 000 000 $",unlocked.get("MILLION",{}))
	_milestone(unlocked,"MAJOR",3,"Чемпион Major","Победи на Major вместе со своей командой.","crown",4)
	var dm:=int(c.get("cybershoke",{}).get("personal",{}).get("k",0))
	_add("dm",5,"Мастер DM","Сделай 50 000 убийств в режиме DM.","cross",2,dm,50000)
	_add("aim",5,"Дуэлянт","Выиграй 100 дуэлей в AIM HUB.","target",4,c.get("aim_hub",{}).get("wins",0),100)
	_add("training",5,"Дисциплина","Проведи 1 000 тренировок.","clock",1,c.get("development",{}).get("training_sessions",0),1000)
	_add("dm75",5,"Ветеран DM","Сделай 75 000 убийств в режиме DM.","shield",5,dm,75000)

	_collect_legends(c,unlocked)

var secret_count:=0

func _collect_legends(c: Dictionary,unlocked: Dictionary) -> void:
	var first:=Legends.receipts(c,book,unlocked)
	# Reuse dated main-account milestones when upgrading a career. Never
	# infer the order of two events from just a current or peak rating.
	for card in cards:
		if card.id not in ["elo3000","elo3500"] or not card.done: continue
		var reached:=int(card.stamp.get("day",0))
		if reached<=0: continue
		if card.id=="elo3000":
			var start:=int(c.get("development",{}).get("player_start_day",Legends.Birth.player_start_day(c)))
			if reached>=start and reached-start<90: first["academy"]=card.stamp
		else:
			var pro: Dictionary=c.get("pro_career",{})
			var no_deal: bool=not unlocked.has("FIRST_CONTRACT") and int(pro.get("highest_tier",-1))<0 and not pro.get("contract",{})
			if no_deal or reached<int(unlocked.get("FIRST_CONTRACT",{}).get("day",0)):
				first["talent"]=card.stamp
	secret_count=0
	var latest:=0
	for i in Legends.SET.size():
		var spec: Array=Legends.SET[i]
		var receipt: Dictionary=first.get(spec[0],{})
		if first.has(spec[0]):
			secret_count+=1
			latest=maxi(latest,int(receipt.get("day",0)))
		_add(spec[0],9,spec[1],spec[2],"star",0,int(first.has(spec[0])),1,"",receipt)
		cards.back()["face"]=Legends.FACES[floori(i/4.0)]
	_add(Legends.BONUS,9,"Я смотрел тот самый CS","Открой все 16 пасхалок.","trophy",0,secret_count,Legends.SET.size(),"",{"day":latest})
