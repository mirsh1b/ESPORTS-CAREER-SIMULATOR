extends RefCounted
## Pure display projection shared by all five tournament layouts.
const Dates = preload("res://scripts/career_calendar.gd")
const Desk = preload("res://scripts/hltv_tournament_desk.gd")
const Names = preload("res://scripts/game_data.gd")
const Circuit = preload("res://scripts/amateur_circuit.gd")
const OpenStats = preload("res://scripts/open_circuit_score_ui.gd")
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const TIER_INFO := {
	"AM":["Миксы","Любительская сцена","5AD5B5"],
	"T3":["T3","Клубный этап","6EAFFF"],
	"T2":["T2","Сильные составы","C6ABFC"],
	"T1":["T1","Высший дивизион","F3C078"],
}
const STATUS := {
	"live":["Идёт матч","5AE3B5"],
	"next":["В расписании","94B9F0"],
	"done":["Завершён","E9BF83"],
	"tbd":["Даты не назначены","AEC1D6"],
	"playing":["Идёт турнир","94B9F0"],
	"unconfirmed":["Итог не подтверждён","F3C078"],
	"technical":["Технический итог","F3C078"],
}
const MONTHS := ["Январь","Февраль","Март","Апрель","Май","Июнь","Июль","Август","Сентябрь","Октябрь","Ноябрь","Декабрь"]
const LifeTime = preload("res://scripts/life_activity_time.gd")

static func fixture_hour() -> String:
	return Dates.clock_text(LifeTime.FIXTURE_TIME)

static func team_name(key: String) -> String:
	if key.is_empty(): return "Уточняется"
	if key.begins_with("~"): return key.trim_prefix("~")
	return Names.club_display_name(key)

static func month(day: int) -> String:
	var raw := Dates.date_text(day)
	return "%s %s"%[MONTHS[clampi(int(raw.substr(3,2))-1,0,11)],raw.right(4)]

static func row(event: Dictionary, tier: String, origin: String, title: String, prize: int, end_day: int, today: int) -> Dictionary:
	var start := int(event.get("start",0))
	var edition := int(event.get("edition",0))
	var is_open := tier=="OPEN"
	var is_playoff := str(event.get("format","")) in ["PLAYOFF_8","GSL_16"]
	var status := "done" if origin=="archive" else ("tbd" if start<=0 else ("playing" if origin=="active" and str(event.get("status",""))!="SCHEDULED" and int(event.get("qualifier_day",start))<=today else "next"))
	if bool(event.get("recovery_blocked",false)) or str(event.get("status",""))=="CANCELLED": status="unconfirmed"
	var teams: Array = []
	for tag in event.get("teams",[]):
		var key := "~"+str(tag.get("name","")) if is_open and tag is Dictionary else (str(tag) if tag is String else "")
		if is_open: teams.append("" if key=="~" else key)
		elif not key.is_empty(): teams.append(key)
	if start>0: end_day=maxi(start,end_day)
	var data := {
		"id":"%s:%d:%d"%[tier,edition,start],
		"tier":"AM" if is_open else tier,
		"source":event,"origin":origin,"name":title,"number":edition,
		"edition":("Выпуск %d"%edition if edition>0 else ("Открытый кубок" if is_open else "Выпуск не назначен")),
		"state":status,"start":start,"end":end_day,"dates":Desk.span(start,end_day) if start>0 else "Дата не назначена",
		"amount":prize,"prize":("$%d каждому победителю"%prize if is_open else "$%d"%prize) if prize>0 else "—",
		"teams":teams,"slots":4 if is_open else (8 if is_playoff else 3),
		"phase":str(STATUS[status][0]),
		"notes":"Участники ещё не объявлены" if teams.is_empty() else "Состав опубликован",
		"format":("Блиц · все матчи BO1" if int(event.get("final_bo",1))==1 else "Миксы · полуфиналы BO1 · финал BO3") if is_open else (("Перекрёстная сетка" if event.get("cross_draw",false) else "Классическая сетка")+" · BO1 → BO3" if is_playoff else "Группа BO1 · финал BO3"),
		"series":[],"qualifiers":[],"champion":"",
	}
	if event.get("format")=="GSL_16":
		data.slots=16
		data.format="Группы GSL · плей-офф BO3"+(" · финал BO5" if event.get("major",false) else "")
	if origin=="archive" and not bool(event.get("recovery_blocked",false)):
		if is_open:
			var idx := int(event.get("champion",-1))
			if idx>=0 and idx<teams.size(): data.champion=teams[idx]
		else:
			data.champion=str(event.get("champion",""))
			var mvp: Variant=event.get("mvp",{})
			if mvp is Dictionary: data["mvp"]=str(mvp.get("name",""))+(" · "+("%.2f"%float(mvp.rating)).replace(".",",") if Sheet.recorded(mvp.get("rating")) else "")
	return data

static func match_row(key: String, stage: String, day: int, bu: int, a: String, b: String, status: String, report: Dictionary, time: String = "", index: int=-1) -> Dictionary:
	var score_a := "—" if status not in ["done","live"] or not Sheet.recorded(report.get("a_maps")) else str(int(report.a_maps))
	var score_b := "—" if status not in ["done","live"] or not Sheet.recorded(report.get("b_maps")) else str(int(report.b_maps))
	var maps: Array[Dictionary] = []
	if status in ["live","done"]:
		for map in report.get("maps",[]):
			if not map is Dictionary or str(map.get("map","")).is_empty(): continue
			if not Sheet.recorded(map.get("a")) or not Sheet.recorded(map.get("b")): continue
			maps.append({"name":str(map.map),"a":str(int(map.a)),"b":str(int(map.b)),"serial":int(map.get("map_id",0))})
	return {
		"id":key,"stage":stage,"day":day,"date":Dates.date_text(day).left(5) if day>0 else "—","time":(fixture_hour() if time.is_empty() else time) if day>0 else "—",
		"format":"BO%d"%bu,"a":str(report.get("a",a)),"b":str(report.get("b",b)),
		"sa":score_a,"sb":score_b,"status":status,"maps":maps,"index":index,
	}

static func points(m: Dictionary,side: String) -> String:
	if m.status=="done" and m.format=="BO1" and m.maps.size()==1: return str(m.maps[0][side])
	return str(m["s"+side])

static func score(m: Dictionary) -> String:
	if m.status=="technical": return "Тех."
	if m.status=="next": return str(m.time)
	var a:=points(m,"a")
	var b:=points(m,"b")
	return "—" if a=="—" or b=="—" else a+" : "+b

static func open_rows(event: Dictionary, row_data: Dictionary, archived: bool) -> Array:
	var result: Array[Dictionary]=[]
	var start:=int(event.get("start",0))
	var teams: Array=row_data.teams
	for i in range(3):
		var stage := 1 if i==2 else 0
		var candidate: Dictionary={}
		var matched:=0
		for stored in event.get("results",[]):
			if not stored is Dictionary or int(stored.get("round",-1))!=stage: continue
			var a:=int(stored.get("a",-1))
			var b:=int(stored.get("b",-1))
			if stage==1 or (a in [i*2,i*2+1] and b in [i*2,i*2+1] and a!=b):
				matched+=1
				candidate=stored
		if matched!=1: candidate={}
		var ids: Array=event.get("finalists",[]) if stage==1 else [i*2,i*2+1]
		var left := int(candidate.get("a",ids[0] if ids.size()>0 else -1))
		var right := int(candidate.get("b",ids[1] if ids.size()>1 else -1))
		var aa := str(teams[left]) if left>=0 and left<teams.size() else ""
		var bb := str(teams[right]) if right>=0 and right<teams.size() else ""
		var score:=str(candidate.get("score","")).split(":")
		var report: Dictionary={"a":aa,"b":bb}
		if stage==1 and score.size()==2 and score[0].is_valid_int() and score[1].is_valid_int():
			report["a_maps"]=int(score[0])
			report["b_maps"]=int(score[1])
		var status: String = "tbd" if start<=0 else ("unconfirmed" if archived and candidate.is_empty() else "next")
		if not candidate.is_empty(): status="technical" if str(candidate.get("kind",""))=="FORFEIT" else "done"
		var series:=match_row("%s-open-%d"%[row_data.id,i],"Финал" if stage==1 else "Полуфинал",int(candidate.get("day",Circuit.Format.final_day(event) if stage==1 and start>0 else start)),int(candidate.get("best_of",event.get("final_bo",1) if stage==1 else 1)),aa,bb,status,report,Dates.clock_text(Circuit.TIME),i)
		series["note"]=Circuit.match_note(candidate)
		if status=="technical":
			var winner:=int(candidate.get("winner",-1))
			series.sa="В" if winner>=0 and winner==left else "—"
			series.sb="В" if winner>=0 and winner==right else "—"
		if stage==0 and score.size()==2 and status=="done":
			series.sa=score[0]
			series.sb=score[1]
		if status=="done":
			var maps: Array=candidate.get("maps",[])
			for idx in maps.size():
				var data: Variant=maps[idx]
				if not data is Dictionary or str(data.get("map","")).is_empty(): continue
				var rounds:=str(data.get("score","")).split(":")
				if rounds.size()!=2 or not rounds[0].is_valid_int() or not rounds[1].is_valid_int(): continue
				series.maps.append({"name":str(data.map),"a":rounds[0],"b":rounds[1],"board_index":idx,"available":OpenStats._has_board(data)})
		result.append(series)
	return result
