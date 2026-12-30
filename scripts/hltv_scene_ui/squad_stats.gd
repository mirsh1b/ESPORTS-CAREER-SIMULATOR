extends RefCounted

const Archive=preload("res://scripts/hltv_scene_ui/kit.gd")
const Stint=preload("res://scripts/hltv_statistics/stint_stats.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Order=preload("res://scripts/official_map_order.gd")

static func official(ui,tag:String,lineup:Array,periods:Stint.Periods)->Dictionary:
	var maps:=Stint.current_maps(periods,Archive.archive_cache(ui),tag,lineup)
	var totals:={}
	for member in lineup:
		totals[member.id]={"count":0,"maps":member.get("maps",-1),"last_five":[],"adr":-1,"kd_available":false}
	for t in Stats.rankings(maps):
		t.count=t.maps
		t.kd_available=true
		t.winrate=100.0*t.wins/t.maps
		t.last_five=[]
		totals[t.id]=t
	Order.sort_latest(maps)
	for m in maps:
		for row in m.rows:
			var games:Array=totals[row[Stats.ID]].last_five
			if games.size()>=5:continue
			var home:=int(row[Stats.SIDE])==0
			var a:=int(m.score_a if home else m.score_b)
			var b:=int(m.score_b if home else m.score_a)
			games.push_front({"day":Order.end_day(m),"map":m.map,"score":"%d:%d"%[a,b],"won":a>b,
				"kills":row[Stats.K],"deaths":row[Stats.D],"rating":row[Stats.RATING]})
	return totals

# TeamLife prepends each settled map, including multiple maps on the same day.
# Only the club's own board identifies participants. Never infer them from today's five.
static func scrims(c:Dictionary,tag:String,lineup:Array,periods:Stint.Periods)->Dictionary:
	var totals:={}
	for member in lineup:
		var since:=periods.start_for(tag,member.id)
		totals[member.id]={"since":since,"maps":0 if since>0 else -1,"count":0,"wins":0,"rating_sum":0.0,
			"kills":0,"deaths":0,"damage":0,"rounds":0,"kd_available":false,"adr":-1.0,"last_five":[]}
	var history:Array=c.get("team_life",{}).get("teams",{}).get(tag,{}).get("history",[])
	for event in history:
		if not event is Dictionary or event.get("kind")!="SCRIM":continue
		var day:=int(event.get("day",0))
		var report:Variant=event.get("report")
		if day<1 or day>int(c.day) or not report is Dictionary or not report.get("board") is Array:continue
		if not report.get("won") is bool or report.get("own_team",{}).get("key",tag)!=tag:continue
		var seen:={}
		for row in report.board:
			if not row is Dictionary:continue
			var id:=str(row.get("id",""))
			if not totals.has(id) or seen.has(id):continue
			var t:Dictionary=totals[id]
			if t.since<=0 or day<t.since:continue
			seen[id]=true
			t.count+=1
			t.maps+=1
			t.wins+=int(report.won)
			var rating:Variant=row.get("rating")
			if (rating is float or rating is int) and is_finite(float(rating)) and rating>=0:t.rating_sum+=float(rating)
			else:t.missing_rating=true
			var kd:=_counter(row.get("kills")) and _counter(row.get("deaths"))
			if kd:
				t.kills+=int(row.kills)
				t.deaths+=int(row.deaths)
			else:t.missing_kd=true
			if _counter(row.get("damage")) and _counter(report.get("rounds")) and report.rounds>0:
				t.damage+=int(row.damage)
				t.rounds+=int(report.rounds)
			else:t.missing_adr=true
			if t.last_five.size()<5:
				var score:="%d:%d"%[report.own,report.enemy] if report.has_all(["own","enemy"]) else "—"
				var game:={"day":day,"map":report.get("map",""),"won":report.won,"score":score}
				if (rating is float or rating is int) and is_finite(float(rating)) and rating>=0:game.rating=rating
				if kd:
					game.kills=row.kills
					game.deaths=row.deaths
				t.last_five.push_front(game)
	for t in totals.values():
		if t.count==0:continue
		t.winrate=100.0*t.wins/t.count
		if not t.has("missing_rating"):t.rating=t.rating_sum/t.count
		if not t.has("missing_adr"):t.adr=float(t.damage)/t.rounds
		if not t.has("missing_kd"):
			t.kd_available=true
			t.kd=float(t.kills)/maxi(1,t.deaths)
	return totals

static func _counter(v:Variant)->bool:
	return (v is int or v is float) and is_finite(float(v)) and v>=0 and floorf(float(v))==float(v)
