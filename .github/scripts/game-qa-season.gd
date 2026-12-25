extends RefCounted
## Synthetic comparable approval fixture, only for isolated Game QA career.
## Establishes actual season ledger baselines and totals; production Awards
## derives rankings and metrics. No match or calendar simulation.
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Awards=preload("res://scripts/faceit_season_awards.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Moderation=preload("res://scripts/faceit_moderation.gd")
const EXAMPLES := [
	["xertioN","ENTRY",3447,41,31,108.9,29.4,1.78],
	["m0NESY","AWP",3408,24,20,114.2,30.8,2.42],
	["KSCERATO","RIFLER",3383,50,34,112.2,28.2,2.06],
	["s1mple","AWP",3380,68,44,103.9,26.3,2.11],
	["donk","ENTRY",3370,37,28,127.3,34.1,2.41],
	["TeSeS","SUPPORT",3366,53,36,96.1,26.6,1.80],
	["ZywOo","AWP",3365,35,27,119.9,32.0,2.68],
	["Graviti","AWP",3343,47,33,104.8,25.0,2.14],
	["malbsMd","ENTRY",3329,44,33,109.1,29.4,1.83],
	["mzinho","ENTRY",3306,50,34,94.4,26.0,1.51],
	["Jerry","IGL",3285,39,26,78.3,18.7,1.25],
	["deko","AWP",3279,59,39,99.2,24.2,1.97],
	["jottAAA","RIFLER",3252,26,18,95.9,23.8,1.58],
	["b1t","RIFLER",3251,26,19,115.7,29.3,2.06],
	["NertZ","AWP",3247,39,27,103.6,27.3,1.99],
	["auNkeRe","RIFLER",3240,44,30,77.5,20.5,1.21],
	["siuhy","IGL",3240,40,28,73.4,17.8,1.20],
	["iM","ENTRY",3218,23,16,109.0,30.4,1.75],
	["LE4Rcs","RIFLER",3216,60,38,75.2,19.2,1.16],
	["torzsi","AWP",3215,27,19,108.8,27.5,2.31]
]

static func _zero() -> Dictionary:
	return {"matches":0,"wins":0,"kills":0,"deaths":0,"damage":0,"rounds":0}

static func _totals(played:int,wins:int,adr:float,avg:float,kdr:float) -> Dictionary:
	var kills:=roundi(played*avg)
	var rounds:=played*26
	return {"matches":played,"wins":wins,"kills":kills,"deaths":roundi(float(kills)/kdr),"damage":roundi(adr*rounds),"rounds":rounds}

static func _seed(p: Dictionary, elo: int, role: String, stats: Dictionary, baseline: Dictionary, detail: Dictionary, elo_base: Dictionary) -> void:
	var id:=str(p.id)
	baseline[id]=0
	detail[id]=_zero()
	elo_base[id]=3000
	p["elo"]=elo
	p["matches"]=int(stats.matches)
	p["preferred_role"]=role
	p["faceit_result_totals"]={"wins":int(stats.wins),"losses":int(stats.matches)-int(stats.wins)}
	var payload: Dictionary=p.get("faceit_account_payload",{})
	if not payload.is_empty():
		payload["stats_totals"]=stats
		payload["matches"]=int(stats.matches)
		payload["wins"]=int(stats.wins)
		payload["losses"]=int(stats.matches)-int(stats.wins)
		p["faceit_account_payload"]=payload
	else:
		p["faceit_detailed_stats"]={"stats_totals":stats,"map_stats":{},"streak":0}

static func install(c: Dictionary) -> Dictionary:
	var accounts:=Accounts.state(c)
	var active: String=Accounts.active_id(c)
	if active.is_empty(): return {}
	var baseline: Dictionary={}
	var detail: Dictionary={}
	var elo_base: Dictionary={}
	var roster: Array=[]
	var names: Dictionary={}
	# Set the period directly to the comparable isolated reference. Rebuilding
	# the UI must not close a preceding season or simulate days.
	c["day"]=Rules.SEASON_DAYS+39
	c["faceit_season_clock"]={"period":2,"offset":0,"npc_removed":0,"resets":0}
	for p in c.get("faceit_players",[]):
		var id:=str(p.id)
		baseline[id]=int(p.get("matches",0))
		elo_base[id]=int(p.get("elo",650))
		if bool(p.get("faceit_no_account",false)) or Moderation.banned(c,id,int(c.day)): continue
		roster.append(p)
		names[str(p.get("name","")).to_lower()]=p
	for p in accounts["npc"].values():
		var id:=str(p.id)
		baseline[id]=int(p.get("matches",0))
		elo_base[id]=int(p.get("elo",650))
	if roster.size()<477: return {}
	var used: Dictionary={}
	# Reserve known roster identities so an unavailable name's fallback cannot
	# accidentally steal another exact leader's account.
	var reserved: Dictionary={}
	for row in EXAMPLES:
		var candidate:Dictionary=names.get(str(row[0]).to_lower(),{})
		if not candidate.is_empty(): reserved[str(candidate.id)]=true
	for row in EXAMPLES:
		var candidate:Dictionary=names.get(str(row[0]).to_lower(),{})
		if candidate.is_empty():
			for p in roster:
				if not reserved.has(str(p.id)) and not used.has(str(p.id)):
					candidate=p
					break
		if candidate.is_empty(): return {}
		used[str(candidate.id)]=true
		_seed(candidate,int(row[2]),str(row[1]),_totals(int(row[3]),int(row[4]),float(row[5]),float(row[6]),float(row[7])),baseline,detail,elo_base)
	var next_rank:=21
	for p in roster:
		if used.has(str(p.id)): continue
		if next_rank>=1349: break
		# Exactly 476 NPCs above personal ELO; the remainder below it.
		var score:=3214-roundi(float(next_rank-21)*1067.0/455.0) if next_rank<=476 else maxi(650,2145-(next_rank-477))
		_seed(p,score,str(p.get("preferred_role","RIFLER")),_totals(20,10,75.0,18.0,1.10),baseline,detail,elo_base)
		next_rank+=1
	c["elo"]=2146
	c["matches"]=50
	c["wins"]=25
	c["losses"]=25
	c["stats_totals"]=_totals(50,25,78.0,19.9,1.25)
	c["faceit_season"]={"number":2,"own_start":2466,"matches_start":0,"wins_start":0,"npc_start":elo_base,"archive":[],"last_reset":0}
	detail["you:"+active]=_zero()
	c["faceit_season_awards"]={"number":2,"tracked_from":Rules.SEASON_DAYS+1,"baseline":baseline,"detail_baseline":detail,"archive":{},"honors":{}}
	var rows:=Awards.standings(c)
	var mine: Dictionary={}
	for p in rows:
		if str(p.id)=="you:"+active: mine=p;break
	if mine.is_empty() or int(mine.rank)!=477 or rows.size()<477 or int(rows[0].elo)!=3447 or int(rows[19].elo)!=3215: return {}
	return {"eligible":rows.size(),"rank":int(mine.rank),"threshold":int(rows[19].elo),"leader":str(rows[0].id),"leader_name":str(rows[0].name)}

# Called by the single graphical leaderboards QA driver after the ordinary
# menu boot. Uses real buttons/actions. All captures come from root viewport.
static func exercise(driver, game: Node, c: Dictionary) -> bool:
	game.call("_open_career_page","FACEIT")
	await driver.process_frame
	if game.get("faceit_login_required"):
		var login:=game.find_child("FaceitLogin_main",true,false) as Button
		if login==null or login.disabled: return driver._fail("leaderboards login unavailable")
		login.pressed.emit()
		await driver.process_frame
	if game.get("faceit_login_required"): return driver._fail("leaderboards local profile")
	var full_hd:bool=await driver._qa_window(Vector2i(1920,1080))
	var fixture:=install(c)
	if fixture.is_empty(): return driver._fail("Season B2 fixture rank/threshold mismatch")
	driver._event("season_fixture",fixture)
	var nav:=game.find_child("FaceitNavFACEIT_SEASON",true,false) as Button
	if nav==null or nav.disabled: return driver._fail("Season navigation unavailable")
	nav.pressed.emit()
	if not await driver._wait(func():return game.find_child("SeasonRank_20",true,false)!=null,15):
		return driver._fail("Season B2 first 20 rows unavailable")
	var board:=game.find_child("FaceitSeasonBoard",true,false) as Control
	var jump:=game.find_child("SeasonJump",true,false) as Button
	if board==null or jump==null or not jump.disabled or int(board.get("per_page"))!=20:
		return driver._fail("Season B2 personal jump/per-page")
	await driver.process_frame
	await driver.process_frame
	var last:=game.find_child("SeasonRank_20",true,false) as Control
	var scroll:=board.get("table_scroll") as ScrollContainer
	if last==null or scroll==null: return driver._fail("Season B2 table viewport")
	# Preserve a real capture even if the 20th row is clipped. The manifest
	# records the actual viewport and a failed quality gate for diagnosis.
	var fully_visible:=last.get_global_rect().end.y<=scroll.get_global_rect().end.y+2.0
	driver._event("season_layout",{"last_bottom":last.get_global_rect().end.y,"table_bottom":scroll.get_global_rect().end.y,"all20_visible":fully_visible})
	if not await driver._shot("season-B2",board): return false
	if not full_hd: return driver._fail("Season B2 real Full HD window unavailable")
	if not fully_visible: return driver._fail("Season B2 20th row outside table viewport")
	var search:=game.find_child("SeasonSearch",true,false) as LineEdit
	var reset:=game.find_child("SeasonReset",true,false) as Button
	var limit:=game.find_child("SeasonLimit",true,false) as OptionButton
	var sort:=game.find_child("SeasonSort",true,false) as OptionButton
	if search==null or reset==null or limit==null or sort==null: return driver._fail("Season B2 filters")
	search.text="#2"
	search.text_changed.emit(search.text)
	await driver.process_frame
	if (board.get("filtered") as Array).size()!=1 or game.find_child("SeasonRank_2",true,false)==null:
		return driver._fail("Season B2 rank search")
	var inspect:=game.find_child("SeasonInspect_2",true,false) as Button
	if inspect==null: return driver._fail("Season B2 inspect")
	inspect.pressed.emit()
	await driver.process_frame
	var selection:Dictionary=board.get("selected_row")
	if int(selection.get("rank",0))!=2: return driver._fail("Season B2 selected player")
	if not await driver._shot("season-filter",board): return false
	reset.pressed.emit()
	limit.select(0)
	limit.item_selected.emit(0)
	sort.select(1)
	sort.item_selected.emit(1)
	await driver.process_frame
	if (board.get("filtered") as Array).size()!=50 or str(board.get("sort_key"))!="elo":
		return driver._fail("Season B2 limit or sort")
	var page_two:Button
	for b in (board.get("pager") as HBoxContainer).get_children():
		if b is Button and b.text=="2": page_two=b;break
	if page_two==null or page_two.disabled: return driver._fail("Season B2 page button")
	page_two.pressed.emit()
	await driver.process_frame
	if int(board.get("page"))!=1: return driver._fail("Season B2 pagination")
	reset.pressed.emit()
	var leader:=game.find_child("SeasonPodium_1",true,false) as Button
	if leader==null: return driver._fail("Season B2 podium leader")
	leader.pressed.emit()
	await driver.process_frame
	selection=board.get("selected_row")
	if int(selection.get("rank",0))!=1: return driver._fail("Season B2 podium selection")
	var profile:=game.find_child("SeasonOpenProfile",true,false) as Button
	if profile==null or profile.disabled: return driver._fail("Season B2 profile unavailable")
	profile.pressed.emit()
	if not await driver._wait(func():return game.get("active_page")=="PROFILE",10):
		return driver._fail("Season B2 open profile")
	nav=game.find_child("FaceitNavFACEIT_SEASON",true,false) as Button
	if nav==null or nav.disabled: return driver._fail("Season B2 return nav")
	nav.pressed.emit()
	if not await driver._wait(func():return game.find_child("FaceitSeasonBoard",true,false)!=null,10):
		return driver._fail("Season B2 return")
	var mine:=game.find_child("PageSection_MINE",true,false) as Button
	var archive:=game.find_child("PageSection_ARCHIVE",true,false) as Button
	var top:=game.find_child("PageSection_TOP",true,false) as Button
	if mine==null or archive==null or top==null: return driver._fail("Season B2 tabs missing")
	mine.pressed.emit()
	await driver.process_frame
	if not (game.find_child("PageContent_MINE",true,false) as Control).is_visible_in_tree():
		return driver._fail("Season B2 own result")
	archive.pressed.emit()
	await driver.process_frame
	if not (game.find_child("PageContent_ARCHIVE",true,false) as Control).is_visible_in_tree():
		return driver._fail("Season B2 archive")
	top.pressed.emit()
	await driver.process_frame
	driver._event("season_interactions",{"search":true,"sort":true,"limit":true,"pagination":true,"podium":true,"profile":true,"own":true,"archive":true})
	return true


# Run compact only after all desktop season and rating captures. A resize
# failure cannot corrupt the preceding 1920×1080 evidence.
static func compact(driver, game: Node) -> bool:
	if str(game.get("active_page"))!="FACEIT_SEASON":
		var nav:=game.find_child("FaceitNavFACEIT_SEASON",true,false) as Button
		if nav==null or nav.disabled:
			driver._event("season_compact_unverified",{"reason":"navigation"})
			return false
		nav.pressed.emit()
	if not await driver._wait(func():return game.find_child("FaceitSeasonBoard",true,false)!=null,10):
		driver._event("season_compact_unverified",{"reason":"board unavailable"})
		return false
	var actual:bool=await driver._qa_window(Vector2i(1280,720))
	var board:=game.find_child("FaceitSeasonBoard",true,false) as Control
	var overflow:bool=(game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible
	var captured:bool=false
	if actual and board!=null and board.is_visible_in_tree():
		captured=await driver._shot("season-compact",board,null,false)
	driver._event("season_compact",{"real_window":actual,"outer_overflow":overflow,"captured":captured})
	var restored:bool=await driver._qa_window(Vector2i(1920,1080))
	if not actual or overflow or not restored:
		driver._event("season_compact_unverified",{"reason":"geometry/outer overflow","restored":restored})
		return false
	return captured
