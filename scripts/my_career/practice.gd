extends RefCounted

## Independent, read-only histories. Entries always face the human player's side.
const DM = preload("res://scripts/dm_period_view.gd")
const Maps = preload("res://scripts/dm_view/maps/catalog.gd")
const Clock = preload("res://scripts/dm_session_clock.gd")
const WEAPONS := {"RIFLE":"Винтовки","PISTOL":"Пистолеты","AWP":"AWP"}

static func scrims(c:Dictionary) -> Array:
	var rows:Array=[]
	for team in c.get("team_life",{}).get("teams",{}).values():
		if not team is Dictionary: continue
		for event in team.get("history",[]):
			if not event is Dictionary or event.get("kind")!="SCRIM" or not event.get("report") is Dictionary: continue
			var report:Dictionary=event.report
			# The opponent's copy lists the player in opponent_board. Only board counts.
			for player in report.get("board",[]):
				if not player is Dictionary or player.get("id")!="you": continue
				var row:Dictionary=player.duplicate()
				row.day=int(event.get("day",0))
				row.minute=int(report.get("start_minute",-1))
				row.map=report.get("map","—")
				row.opponent=report.get("opponent_team",{}).get("name",report.get("opponent","—"))
				row.event=report.get("own_team",{}).get("name","")
				if report.has("won"): row.won=report.won
				if report.has_all(["own","enemy"]):
					row.score="%d:%d"%[report.own,report.enemy]
					if not row.has("won"): row.won=report.own>report.enemy
					row.rounds=int(report.own)+int(report.enemy)
				if int(report.get("rounds",0))>0: row.rounds=report.rounds
				rows.append(row)
				break
	rows.sort_custom(func(a,b):return a.day>b.day if a.day!=b.day else a.minute>b.minute)
	return rows

static func duels(c:Dictionary) -> Array:
	var rows:Array=[]
	for raw in c.get("aim_hub",{}).get("history",[]):
		if not raw is Dictionary or not raw.has_all(["our_score","enemy_score"]): continue
		var first:bool=raw.get("a","you")=="you"
		if not first and raw.get("b")!="you": continue
		var own:=int(raw.our_score if first else raw.enemy_score)
		var other:=int(raw.enemy_score if first else raw.our_score)
		var mode:=str(raw.get("mode",""))
		var ranked:=bool(raw.get("ranked",false))
		var kind:="Рейтинг" if ranked else ("Кубок" if raw.has("cup_stage") else ("На деньги" if raw.has("money_stake") else "Без рейтинга"))
		var row:={"map":raw.get("map","—"),"day":int(raw.get("day",0)),"mode":mode,
			"weapon":WEAPONS.get(mode,"—"),"opponent":raw.get("name" if first else "a_name","—"),
			"score":"%d:%d"%[own,other],"won":own>other,"own":own,"enemy":other,"rounds":own+other,
			"ranked":ranked,"event":kind,"delta":raw.get("elo_delta") if ranked else null}
		if own+other>0: row.round_pct=100.0*own/(own+other)
		rows.append(row)
	return rows

static func _visit(day:int,map_name:String,k:Variant,d:Variant,hs:Variant,duration:String,weapon:String) -> Dictionary:
	var row:={"map":map_name,"day":day,"kills":k,"deaths":d,"headshots":hs,"duration":duration,"weapon":weapon}
	if k!=null and d!=null and d>0: row.kd=float(k)/d
	return row

static func sessions(c:Dictionary) -> Array:
	var rows:Array=[]
	for raw in c.get("cybershoke",{}).get("history",[]):
		if not raw is Dictionary: continue
		var weapon:=str(raw.get("weapon","—"))
		if raw.get("weapon_stats",{}).size()>1: weapon="Разное"
		rows.append(_visit(int(raw.get("day",0)),Maps.history_label(raw),raw.get("k"),raw.get("d"),
			raw.get("hs"),Clock.session_time(raw),weapon))
	return rows

## Older visits have no individual card. Never add a daily total on top of
## sessions for the same day. At the retention boundary prefer a full day.
static func dated_sessions(s:Dictionary,rows:Array,span:Vector2i,oldest:int) -> Dictionary:
	var daily:=DM.daily(s,"you",span.y,span.y-span.x+1)
	var by_day:Dictionary={}
	for day in daily.days:
		if day>oldest: continue
		var weapons:Dictionary=daily.days[day].weapons
		if weapons.is_empty(): continue
		var counts:=[0,0,0,0]
		for values in weapons.values():
			for i in 4: counts[i]+=int(values[i])
		var weapon:=str(weapons.keys()[0]) if weapons.size()==1 else "Разное"
		var row:=_visit(day,"За день",counts[1],counts[2],counts[3],"%d мин"%counts[0],weapon)
		row.daily=true
		by_day[day]=row
	var combined:=rows.filter(func(r):return not by_day.has(r.day))
	var days:=by_day.keys()
	days.sort()
	days.reverse()
	for day in days: combined.append(by_day[day])
	# The daily buckets all precede the retained visits. Preserve same-day visit order.
	return {"rows":combined,"daily":by_day.size(),"partial":daily.incomplete or span.x<int(daily.since) or span.x<int(s.get("profile_days",{}).get("you",{}).get("last",oldest))-364 or by_day.is_empty()}
