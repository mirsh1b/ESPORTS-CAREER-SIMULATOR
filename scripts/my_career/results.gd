extends RefCounted

## Read-only projections. Never merge official rows into an account's ranked totals.
const Practice = preload("res://scripts/my_career/practice.gd")
enum { FACEIT, HLTV, SCRIMS, DM, AIM }
const SOURCES := ["FACEIT","HLTV","Праки","CYBERSHOKE","AIM HUB"]
const LAST := ["20 последних матчей","20 последних карт","20 последних праков","20 последних сессий","20 последних дуэлей"]
const Pro = preload("res://scripts/pro_stats.gd")
const Order = preload("res://scripts/official_map_order.gd")
const Period = preload("res://scripts/hltv_statistics/profile_period.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const PRESETS := [-20,7,30,90,180,365,0,-1]
const EMPTY := "—"

static func fmt(value: Variant, digits: int=0) -> String:
	if value == null: return EMPTY
	return ("%.*f" % [digits,float(value)]).replace(".",",")

static func ratio(a: Variant,b: Variant,digits: int=2,percent: bool=false) -> String:
	if a==null or b==null or b<=0: return EMPTY
	return fmt(float(a)/b*(100 if percent else 1),digits)+("%" if percent else "")

static func signed(value: Variant) -> String:
	return EMPTY if value==null else "%+d"%int(value)

static func caption(days:int,mode:int,span:Vector2i) -> String:
	if days==-20: return LAST[mode]
	if days==-1: return Period.interval(span)
	if days==0: return "Весь архив" if mode in [HLTV,SCRIMS] else "Всё время"
	return "%d дней"%days

static func official(c: Dictionary) -> Array:
	var played:=Pro.player_maps(Pro.filtered(c),"you","",false)
	played.sort_custom(func(a,b):return Order.latest_first(a.match,b.match))
	var rows: Array=[]
	for entry in played:
		var m: Dictionary=entry.match
		var p: Array=entry.row
		var home:=int(p[Pro.SIDE])==0
		var score:="%d:%d"%[m.score_a,m.score_b] if home else "%d:%d"%[m.score_b,m.score_a]
		rows.append({"map":m.map,"day":Order.end_day(m),"score":score,"won":Pro.player_won(entry),
			"kills":p[Pro.K],"deaths":p[Pro.D],"rounds":m.rounds,"rating":p[Pro.RATING],
			"damage":p[Pro.DMG],"headshots":p[Pro.HS],"opponent":m.b if home else m.a,"event":m.get("event","")})
	return rows

static func ranked(c: Dictionary) -> Array:
	var archive: Array=c.get("match_archive",[])
	var recent: Array=c.get("faceit_history",[])
	var history:=recent if archive.is_empty() else archive
	var details: Dictionary={}
	for row in recent:
		if row is Dictionary and not str(row.get("profile_match_id","")).is_empty():
			details[str(row.profile_match_id)]=row
	var rows: Array=[]
	for i in range(history.size()-1,-1,-1):
		var raw: Variant=history[i]
		if not raw is Dictionary or not raw.has("map"): continue
		var r: Dictionary=raw.duplicate()
		var id:=str(r.get("profile_match_id",""))
		var card: Dictionary=r.get("news_match",{})
		if card.is_empty() and not id.is_empty():
			card=c.get("profile_match_archive",{}).get("maps",{}).get(id,{})
		var personal: Dictionary=details.get(id,{})
		if personal.is_empty():
			for player in card.get("scoreboard",[]):
				if player is Dictionary and player.get("id")=="you":
					personal=player
					break
		for field in ["kills","deaths","rating","damage","headshots","rounds","elo_after","elo_delta_actual"]:
			if not r.has(field) and personal.has(field): r[field]=personal[field]
		r["elo"]=r.get("elo_after",null if archive.is_empty() else raw.get("elo"))
		r["delta"]=r.get("elo_delta_actual",r.get("delta"))
		var scores:=str(r.get("score","")).split(":")
		if scores.size()==2 and scores[0].is_valid_int() and scores[1].is_valid_int():
			if not r.has("rounds"): r.rounds=int(scores[0])+int(scores[1])
			if not r.has("won"): r.won=int(scores[0])>int(scores[1])
		if not r.has("damage") and r.has("adr") and r.has("rounds"):
			r.damage=float(r.adr)*r.rounds
		rows.append(r)
	return rows

static func total(rows:Array,key:String) -> Variant:
	var sum:=0.0
	for r in rows:
		if not (r.get(key) is int or r.get(key) is float or r.get(key) is bool): return null
		sum+=float(r[key])
	return sum

static func metrics(s:Dictionary) -> Array:
	return [ratio(s.get("rating_sum"),s.get("matches")),ratio(s.get("kills"),s.get("deaths")),
		ratio(s.get("damage"),s.get("rounds"),1),ratio(s.get("headshots"),s.get("kills"),0,true),
		ratio(s.get("wins"),s.get("matches"),0,true)]

static func select(c:Dictionary,source:Array,mode:int,days:int,dates:Vector2i) -> Dictionary:
	var today:=int(c.get("day",1))
	var span:=Period.bounds({"history_days":days,"history_start":dates.x,"history_end":dates.y},today)
	var rows:=source
	if days==-20: rows=source.slice(0,20)
	elif days!=0:
		rows=source.filter(func(r):return int(r.get("day",0))>=span.x and int(r.get("day",0))<=span.y)
	var note:=""
	if days not in [0,-20] and source.any(func(r):return int(r.get("day",0))<=0):
		note="Архив неполный. Результаты без даты не входят в выбранный период."
	var detailed:=rows
	if mode==DM:
		var s:Dictionary=c.get("cybershoke",{})
		var saved:=int(s.get("personal",{}).get("sessions",0))
		var oldest:=int(source.back().day) if not source.is_empty() else today
		var has_daily:bool=not s.get("profile_days",{}).get("you",{}).get("days",{}).is_empty()
		if days==0 and saved>source.size():
			note="Сводка за все сессии. В истории и на графике — %d последних."%source.size()
		elif days not in [0,-20] and (saved>source.size() or (has_daily and (saved==0 or source.size()>=20))) and span.x<=oldest:
			var dated:=Practice.dated_sessions(s,rows,span,oldest)
			rows=dated.rows
			if dated.daily>0: note="Старые сессии объединены по дням. Карты доступны только для отдельных сессий."
			if dated.partial: note="Архив неполный. Учтены доступные сессии и дневные итоги."
		var totals:Dictionary=Practice.DM.lifetime(s,"you",{}) if days==0 else {}
		var use_totals:=int(totals.get("sessions",0))>0 and int(totals.sessions)>=rows.size()
		var k:Variant=totals.get("k") if use_totals else total(rows,"kills")
		var d:Variant=totals.get("d") if use_totals else total(rows,"deaths")
		var hs:Variant=totals.get("hs") if use_totals else total(rows,"headshots")
		var n:=int(totals.sessions) if use_totals else rows.size()
		var values:=[fmt(n),fmt(k if k!=null and k>=0 else null),fmt(d if d!=null and d>=0 else null),
			ratio(k,d) if k!=null and k>=0 else EMPTY,ratio(hs,k,0,true) if hs!=null and hs>=0 else EMPTY,fmt(hs if hs!=null and hs>=0 else null)]
		var grouped:=rows.any(func(r):return r.get("daily",false))
		return {"rows":rows,"details":detailed,"daily":grouped,"values":values,"delta":null,"note":note,"count":n,"caption":caption(days,mode,span)}
	if mode==AIM:
		var aim:Dictionary=c.get("aim_hub",{})
		var ranked_duels:=rows.filter(func(r):return r.ranked)
		var change:Variant=total(ranked_duels,"delta") if not ranked_duels.is_empty() else null
		var wins:Variant=total(rows,"won")
		var n:=rows.size()
		if int(aim.get("played",0))>source.size() and (days!=-20 or n<20):
			note="Часть дуэлей недоступна. Показаны только сохранённые результаты."
		var values:=[fmt(aim.get("elo")),fmt(n),fmt(wins),fmt(n-wins),ratio(wins,n,0,true),ratio(total(rows,"own"),total(rows,"rounds"),0,true)]
		return {"rows":rows,"values":values,"delta":change,"note":note,"count":n,"caption":caption(days,mode,span)}
	var sums:={"matches":rows.size(),"wins":total(rows,"won"),"rating_sum":total(rows,"rating")}
	for key in ["kills","deaths","rounds","headshots","damage"]: sums[key]=total(rows,key)
	var clipped:=int(c.get("pro_stats",{}).get("discarded",0))>0 if mode==HLTV else mode==FACEIT and int(c.get("matches",0))>source.size()
	var lifetime:Dictionary=c.get("stats_totals",{})
	if mode==FACEIT and days==0 and int(lifetime.get("matches",0))>0 and int(lifetime.matches)>=rows.size() and int(lifetime.matches)==int(c.get("matches",0)):
		sums=lifetime
		if int(sums.matches)>rows.size():
			note="Всего матчей — %d. В истории и на графике доступны %d."%[sums.matches,rows.size()]
	elif clipped and (days!=-20 or rows.size()<20) and (days<=0 or source.is_empty() or int(source.back().get("day",0))>=span.x):
		note="Часть истории недоступна. Показаны только сохранённые результаты."
	var values:=metrics(sums)
	var delta: Variant=total(rows,"delta") if mode==FACEIT and not rows.is_empty() else null
	return {"rows":rows,"values":values,"delta":delta,"note":note,"count":sums.matches,"caption":caption(days,mode,span)}
