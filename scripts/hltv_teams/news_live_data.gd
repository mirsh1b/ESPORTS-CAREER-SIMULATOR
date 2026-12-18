extends RefCounted

const Old=preload("res://scripts/hltv_teams/news.gd")
const Date=preload("res://scripts/career_calendar.gd")
const Club=preload("res://scripts/game_data.gd")
const Cups=preload("res://scripts/hltv_statistics/cup_index.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Series=preload("res://scripts/hltv_statistics/series_index.gd")
const TOPICS := ["Главное","Матчи","Трансферы","Составы","Турниры","Знакомства","Все","Карьера","Другие события"]
const KINDS := {"score":"Матч","transfer":"Трансфер","roster":"Состав","event":"Турнир","friend":"Знакомства","career":"Карьера","other":"Событие"}
const KIND_COLOR := {"score":"#9dcbff","transfer":"#62e3bb","roster":"#ffd08d","event":"#cbbbf8","friend":"#a9b5c6","career":"#90d4a9","other":"#a9b5c6"}
const MATCH_TOPIC := ["","score","transfer","roster","event","friend","","career","other"]
const OLD_KINDS := {"social":"friend","moves":"transfer","teams":"roster","career":"career","other":"other"}
var rows:Array[Dictionary]=[]
var days:Array[String]=[]
var report_date:=""
var team_tags:Dictionary={}

func _init(model:Dictionary)->void:
	var career:Dictionary=model.get("career",{})
	var today:=int(career.get("day",1))
	report_date=Date.display_date(today)
	for tag in Club.club_tags():
		team_tags[Club.club_display_name(tag)]=tag
		team_tags[tag]=tag
	var items:=Old.entries(model.get("source",{}).get("events",[]))
	for i in items.size():
		var entry:Dictionary=items[i]
		var title:=str(entry.title)
		if entry.has("actor"):
			var person:Dictionary={} if str(entry.actor).is_empty() else model.person.call(entry.actor)
			title=(str(person.get("name","Игрок")) if person.get("available",false) else "Игрок")+" "+title
		var teams:Array=[]
		if entry.type=="moves":
			var tokens:=title.rsplit(": ",true,1)
			if tokens.size()==2:
				for club in tokens[1].split(" → "):
					if team_tags.has(club): teams.append(club)
		var row:=_row("news-%d"%i,int(entry.day),str(OLD_KINDS[entry.type]),title,teams)
		rows.append(row)
	var seen:Dictionary={}
	var linked:Dictionary={}
	for field in ["archive","events"]:
		var tournament:Variant=career.get("tournaments",{}).get(field,[])
		if not tournament is Array: continue
		for source in tournament:
			if not source is Dictionary: continue
			var cup:=Cups._snapshot(source)
			if cup.is_empty() or cup.blocked or seen.has(cup.key) or int(cup.start)>today: continue
			seen[cup.key]=true
			var champion:=str(cup.champion)
			var latest:=int(cup.start)
			for s:Dictionary in cup.matches:
				if str(s.winner).is_empty() or int(s.day)<int(cup.start) or int(s.day)>today: continue
				if s.a==s.b or s.a not in cup.teams or s.b not in cup.teams: continue
				if not Cups._valid_series(s): continue
				latest=maxi(latest,int(s.day))
				var sides:=[_team(str(s.a)),_team(str(s.b))]
				var series_key:=Series.key(str(cup.key),s)
				var result:=_row("series-"+str(rows.size()),int(s.day),"score","%s — %s"%sides,sides)
				result.merge({"score":"%d : %d"%[s.a_maps,s.b_maps],"competition":str(cup.name),"subtitle":"Финал" if s.final else "Матч турнира",},true)
				if not s.forfeit:
					if linked.has(series_key): linked[series_key].erase("series_key")
					else: result.series_key=series_key
					linked[series_key]=result
				result.winner=_team(str(s.winner))
				result.final=s.final
				result.body="Победитель: "+result.winner
				var maps:Array=[]
				for game in s.maps:
					if game is Dictionary and game.has("map"): maps.append("%s %d:%d"%[game.map,game.get("a",0),game.get("b",0)])
				result.maps=maps
				if not s.maps.is_empty() and s.maps[0] is Dictionary: result.art=str(s.maps[0].get("map","Mirage"))
				rows.append(result)
			var sides:Array=[]
			if not champion.is_empty(): sides.append(_team(champion))
			var title:=str(cup.name)
			var digest:=_row("cup-"+str(rows.size()),latest,"event",title,sides)
			digest.competition=str(cup.tier)
			if not champion.is_empty():
				digest.winner=_team(champion)
				if source.get("prize") is int and source.prize>0: digest.prize=int(source.prize)
			digest.subtitle="Выпуск #%d"%int(cup.edition)
			digest.body="Победитель: "+_team(champion) if not champion.is_empty() else "Турнир ещё не завершён."
			rows.append(digest)
	for game:Dictionary in model.get("official_maps",[]):
		if game.event not in Cups.FIXTURES: continue
		var played:=Meta.end_day(game)
		if played<1 or played>today: continue
		var sides:=[_team(str(game.a)),_team(str(game.b))]
		var result:=_row("map-"+str(game.id),played,"score","%s — %s"%sides,sides)
		var caption:="%d : %d"%[game.score_a,game.score_b]
		result.merge({"winner":sides[int(int(game.score_a)<int(game.score_b))],"score":caption,"time":Meta.time_text(game),"competition":"Официальный матч","subtitle":"BO1","series_key":"map:%d"%int(game.id),"art":str(game.map),"maps":["%s %s"%[game.map,caption]],"body":"Победитель: "+sides[int(int(game.score_a)<int(game.score_b))]},true)
		rows.append(result)
	rows.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return int(a.day)>int(b.day) if a.day!=b.day else int(a.id.get_slice("-",1))<int(b.id.get_slice("-",1)))
	for row in rows:
		if int(row.day)>0 and not days.has(row.day): days.append(row.day)

func _team(tag:String)->String:
	var label:=Club.club_display_name(tag)
	team_tags[label]=tag
	return label

func _row(id:String,day:int,kind:String,title:String,teams:Array)->Dictionary:
	return {"id":id,"day":str(day),"kind":kind,"title":title,"teams":teams,"subtitle":KINDS[kind],"competition":KINDS[kind],"time":"—","body":title,"maps":[]}

func day_label(day:String)->String:
	return Date.date_text(int(day)) if int(day)>0 else "Дата не записана"

func filtered(topic:int,day:String,query:String,team:String)->Array[Dictionary]:
	var selected:Array[Dictionary]=[]
	var tokens:=query.to_lower().split(" ",false)
	for row in rows:
		if topic==0 and row.kind=="friend": continue
		if not str(MATCH_TOPIC[topic]).is_empty() and row.kind!=MATCH_TOPIC[topic]: continue
		if not day.is_empty() and row.day!=day: continue
		if not team.is_empty() and not team in row.teams: continue
		var haystack:=(str(row.title)+" "+str(row.body)+" "+str(row.competition)+" "+" ".join(PackedStringArray(row.teams))).to_lower()
		var relevant:=true
		for token in tokens:
			if not haystack.contains(token):
				relevant=false
				break
		if relevant: selected.append(row)
	return selected
