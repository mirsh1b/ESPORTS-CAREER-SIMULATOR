extends RefCounted
# Test-only fixture, copied by the authorized one-shot Game QA runner.
# No user save, actual user identity, match simulation or RNG.
const Stats = preload("res://scripts/career_stats.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Last = preload("res://scripts/stats_ui/faceit_last_data.gd")
const DELTAS: Array[int]=[21,-27,-34,26,-21,-19,-15,-24,-20,-25]
const PAGES: Array[String]=["SUMMARY","DETAILS","MAPS","RECORDS","LAST"]
const SHOTS: Array[String]=["stats-overview","stats-metrics","stats-maps","stats-records","stats-last"]

static func _fixture(c: Dictionary) -> void:
	# Synthetic coherent aggregates comparable in density to the design.
	const MATCHES:=507
	const ELO:=2120
	c["matches"]=MATCHES;c["wins"]=280;c["losses"]=227;c["elo"]=ELO;c["peak_elo"]=2640;c["streak"]=-6
	var maps: Dictionary={}
	var counts: Array=[240,90,81,58,38]
	var wins: Array=[132,46,47,34,21]
	var ratios: Array=[1.16,1.12,1.10,1.20,1.09]
	var total:=Stats.empty_stats()
	for i in Stats.MAPS.size():
		var n: int=counts[i];var d:=n*15+10;var k:=roundi(d*float(ratios[i]))
		var rounds:=n*25
		var m:=Stats.empty_stats()
		m["matches"]=n;m["wins"]=wins[i];m["deaths"]=d;m["kills"]=k;m["assists"]=n*4
		m["rounds"]=rounds;m["damage"]=roundi(rounds*(70.0+i*0.9));m["headshots"]=roundi(k*0.27)
		m["rating_sum"]=n*(1.04+0.006*i);m["multi"]=n*3;m["kas"]=roundi(rounds*0.66)
		m["ct_rounds"]=floori(rounds/2.0);m["t_rounds"]=rounds-int(m["ct_rounds"])
		m["ct_wins"]=roundi(float(m["ct_rounds"])*0.48);m["t_wins"]=roundi(float(m["t_rounds"])*0.55)
		m["round_wins"]=int(m["ct_wins"])+int(m["t_wins"]);m["mvps"]=roundi(n*0.13);m["overtimes"]=roundi(n*0.04)
		m["best_kills"]=42+i;m["best_rating"]=1.96+i*0.02
		m["format_records"]={"MR12":{"matches":n,"best_kills":m["best_kills"],"best_rating":m["best_rating"]}}
		maps[Stats.MAPS[i]]=m
		for field: String in Stats.COUNTERS:total[field]+=m[field]
		total["rating_sum"]+=float(m["rating_sum"])
		total["best_kills"]=maxi(int(total["best_kills"]),int(m["best_kills"]))
		total["best_rating"]=maxf(float(total["best_rating"]),float(m["best_rating"]))
	total["format_records"]={"MR12":{"matches":MATCHES,"best_kills":total["best_kills"],"best_rating":total["best_rating"]}}
	c["map_stats"]=maps;c["stats_totals"]=total
	var archive: Array=[]
	var tail_start:=ELO
	for delta in DELTAS:tail_start-=delta
	var elo:=2180
	var day:=int(c.get("day",12))
	var anchors: Array=[2180,2340,2470,2640,2510,2440,2380,2490,2300,tail_start]
	for i in range(60):
		var next:=0
		if i<50:
			var segment:=minf(float(anchors.size()-1),float(i)*float(anchors.size()-1)/49.0)
			var lo:=floori(segment);var hi:=mini(anchors.size()-1,lo+1)
			next=roundi(lerpf(float(anchors[lo]),float(anchors[hi]),segment-lo))+(posmod(i*13,29)-14 if i!=49 else 0)
		else:next=elo+DELTAS[i-50]
		var row: Dictionary={"number":MATCHES-59+i,"day":day,"map":Stats.MAPS[i%5],"opponent":"team_QA","score":"13:9" if next>=elo else "9:13",
			"won":next>=elo,"kills":15 if i>=50 else 19,"deaths":18 if i>=50 else 17,"assists":4,
			"adr":61.0 if i>=50 else 74.4,"rating":0.86 if i>=50 else 1.09,"elo":next,"delta":next-elo,
			"rounds":22,"damage":1342 if i>=50 else 1637,"headshots":5,"kas":13}
		if i==59:
			row.merge({"map":"MIRAGE","opponent":"team_QA-opponent","score":"7:16","won":false,"kills":12,"deaths":18,"assists":4,"rating":0.76,"adr":55.1,"rounds":23,"damage":1267,"elo":ELO,"delta":DELTAS[-1],"started_at":(day-1)*1440+1003,"finished_at":(day-1)*1440+1069},true)
			row.erase("headshots");row.erase("kas")
		archive.append(row)
		elo=next
	c["match_archive"]=archive;c["faceit_history"]=archive.slice(-20).duplicate(true);c["last_match"]={}

static func _full_card(c: Dictionary,entry: Dictionary) -> Dictionary:
	var npc_ids: Array=[]
	for p in c.get("faceit_players",[]):
		if p is Dictionary and p.get("id") is String and p.get("name") is String and not str(p["id"]).is_empty() and str(p["id"])!="you":
			npc_ids.append(p)
		if npc_ids.size()==9:break
	if npc_ids.size()!=9:return {}
	var board: Array=[{"id":"you","name":str(c.get("player_name","AgentQA")),"team":0,"role":"ENTRY","kills":12,"deaths":18,"assists":4,"damage":1267,"headshots":4,"kas":13,"multi":3,"rating":0.76,"rounds":23}]
	for i in range(9):
		var p: Dictionary=npc_ids[i]
		var kills:=8+posmod(i*7,15);var deaths:=12+posmod(i*3,11)
		board.append({"id":p["id"],"name":p["name"],"team":0 if i<4 else 1,"role":Stats.ROLES[i%5],"kills":kills,"deaths":deaths,
			"assists":3+i%5,"damage":kills*77+i*11,"headshots":floori(kills/3.0),"kas":13+i%6,"multi":2+i%4,"rating":0.75+i*0.07,"rounds":23})
	return {"map":entry["map"],"our_score":7,"enemy_score":16,"scoreboard":board,"started_at":entry["started_at"],"finished_at":entry["finished_at"],"party_groups":[],"party_groups_complete":true}

static func _signature(c: Dictionary) -> String:
	return JSON.stringify([c.get("matches"),c.get("wins"),c.get("losses"),c.get("elo"),c.get("stats_totals"),c.get("map_stats"),c.get("match_archive"),c.get("last_match")])

static func _select(qa,section: String,shot: String) -> bool:
	var game: Node=qa.game
	var button:=game.find_child("PageSection_"+section,true,false) as Button
	if button==null or button.disabled or not button.is_visible_in_tree():return qa._fail("missing stats tab "+section)
	button.pressed.emit()
	await qa.process_frame
	await qa.process_frame
	var content:=game.find_child("PageContent_"+section,true,false) as Control
	if content==null or not content.is_visible_in_tree():return qa._fail("stats tab did not open "+section)
	var errors:=UI.layout_defects(content)
	if not shot.is_empty() and not await qa._shot(shot,content):return false
	if not errors.is_empty():return qa._fail("stats layout "+section+" "+str(errors))
	return true

# Secondary diagnostic only; the five approved 1920×1080 captures remain
# the acceptance evidence. An Xvfb resize refusal is not a layout failure.
static func _compact_diagnostics(qa) -> void:
	if not qa.graphical:return
	var wanted:=Vector2i(1280,720)
	DisplayServer.window_set_size(wanted)
	if not await qa._wait(func():return DisplayServer.window_get_size()==wanted and qa.root.size==wanted,5):
		qa._event("stats_compact_unavailable",{"native":str(DisplayServer.window_get_size()),"root":str(qa.root.size)})
		return
	await qa.process_frame
	await qa.process_frame
	for section: String in ["MAPS","LAST"]:
		var button:=qa.game.find_child("PageSection_"+section,true,false) as Button
		if button==null or button.disabled or not button.is_visible_in_tree():continue
		button.pressed.emit()
		await qa.process_frame
		await qa.process_frame
		await RenderingServer.frame_post_draw
		var content:=qa.game.find_child("PageContent_"+section,true,false) as Control
		if content==null or not content.is_visible_in_tree():continue
		var image: Image=qa.root.get_texture().get_image()
		if image==null or image.get_size()!=wanted:continue
		var tag: String="stats-"+section.to_lower()+"-720"
		if image.save_png(qa.output.path_join(tag+".png"))==OK:
			qa._event("stats_compact_diagnostic",{"tag":tag,"physical":[1280,720],"layout_defects":Array(UI.layout_defects(content))})

static func run(qa) -> bool:
	var game: Node=qa.game;var career: Dictionary=qa.career
	game.call("_open_career_page","FACEIT")
	await qa.process_frame
	if game.get("faceit_login_required"):
		var login:=game.find_child("FaceitLogin_main",true,false) as Button
		if login==null or login.disabled:return qa._fail("missing local FACEIT action")
		login.pressed.emit()
		await qa.process_frame
	if game.get("faceit_login_required"):return qa._fail("test profile not signed in")
	_fixture(career)
	var fixed:=_signature(career)
	game.call("_show_page","STATS")
	await qa.process_frame
	var wanted:=Vector2i(1920,1080)
	if (qa.root.size!=wanted or DisplayServer.window_get_size()!=wanted) and not await qa._qa_window(wanted):
		await qa._shot("stats-window-diagnostic",game.get("page_container") as Control)
		return qa._fail("stats desktop window geometry")
	if game.find_child("PageSection_ELO_TREND",true,false)!=null:return qa._fail("obsolete separate ELO tab")
	var pages_ok:=true
	for i in range(PAGES.size()):
		# Retain every obtainable desktop frame for visual diagnosis even if
		# an earlier page has a real defect. Overall PASS still requires all.
		if not await _select(qa,PAGES[i],SHOTS[i]):pages_ok=false
		if fixed!=_signature(career):return qa._fail("display mutated career statistics")
		qa._event("stats_page",{"tab":PAGES[i]})
	if not pages_ok:return qa._fail("one or more stats pages failed visual checks")
	# Add only a synthetic full card to verify actual rendering and sorting.
	var latest: Dictionary=career["match_archive"][-1]
	var full:=_full_card(career,latest)
	if full.is_empty():return qa._fail("not enough QA identities")
	latest["news_match"]=full
	game.call("_show_page","STATS")
	if not await _select(qa,"LAST","stats-last-full"):return false
	var projected:=Last.project(career)
	if projected.is_empty() or projected["roster"].size()!=10:return qa._fail("complete archive scoreboard not displayed")
	var sort:=game.find_child("StatsLastMatchSort",true,false) as OptionButton
	if sort==null:return qa._fail("missing scoreboard sort")
	sort.select(1);sort.item_selected.emit(1)
	await qa.process_frame
	if str(game.get("scoreboard_sort"))!="KILLS":return qa._fail("sort control not wired")
	await _compact_diagnostics(qa)
	latest.erase("news_match")
	game.set("scoreboard_sort","RATING")
	if fixed!=_signature(career):return qa._fail("scoreboard interaction mutated recorded data")
	qa._event("stats_checked",{"pages":5,"full_scoreboard":10,"compact_diagnostic":qa.graphical})
	return true
