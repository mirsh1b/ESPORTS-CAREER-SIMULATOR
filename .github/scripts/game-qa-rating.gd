extends RefCounted
## Short general-ladder exercise for the combined leaderboards graphical QA.
## Uses the same isolated real career as season QA; creates no accounts/matches
## and never loads the external concept's demonstration values.
const Stats = preload("res://scripts/career_stats.gd")

static func root_of(game: Node) -> Control:
	return game.find_child("FaceitLadderLeaders",true,false) as Control

static func press(game: Node,key: String) -> bool:
	var b:=game.find_child(key,true,false) as Button
	if b==null or b.disabled or not b.is_visible_in_tree():return false
	b.pressed.emit();return true

static func rows(game: Node) -> Array[Node]:
	var root:=root_of(game)
	return root.find_children("LadderRow*","Panel",true,false) if root!=null else []

static func check_order(game: Node,ordered: Array,offset: int) -> bool:
	var visible:=rows(game);var expected:=mini(10,maxi(0,ordered.size()-offset))
	if visible.size()!=expected:return false
	for i in range(expected):
		if str(visible[i].get_meta("profile_id",""))!=str(ordered[offset+i]["id"]):return false
		if int(visible[i].get_meta("global_rank",0))!=offset+i+1:return false
	return true

static func exercise(driver) -> bool:
	var game: Node=driver.game
	if not press(game,"FaceitNavLADDER"):return driver._fail("rating sidebar action unavailable")
	await game.get_tree().process_frame
	var root:=root_of(game)
	if root==null:return driver._fail("approved rating B page missing")
	var career: Dictionary=game.get("career");var ordered:=Stats.ranking_profiles(career)
	if ordered.size()<12:return driver._fail("rating fixture needs multiple pages")
	if not press(game,"FaceitLadderReset"):return driver._fail("rating reset missing")
	await game.get_tree().process_frame
	if not check_order(game,ordered,0):return driver._fail("rating ranking order/ten rows differ from actual account ladder")
	root=root_of(game)
	for i in range(3):
		var leader:=root.find_child("LadderLeader%d"%(i+1),true,false)
		if leader==null:return driver._fail("rating leading card missing")
		var correct:=false
		for child in leader.find_children("*","Button",true,false):
			if str(child.get_meta("profile_id",""))==str(ordered[i]["id"]):correct=true
		if not correct:return driver._fail("rating leader card is not the true global leader")
	if not await driver._shot("rating-B",root):return false
	var bottom:=game.find_child("LadderNavigationBottom",true,false) as Control
	var visible_bottom:=game.get_viewport().get_visible_rect().end.y
	if bottom==null:return driver._fail("Rating B footer pager unavailable")
	driver._event("rating_layout",{"pager_bottom":bottom.get_global_rect().end.y,"viewport_bottom":visible_bottom})
	if bottom.get_global_rect().end.y>visible_bottom+2.0:return driver._fail("Rating B bottom pager outside viewport")
	if not press(game,"LadderNextTop"):return driver._fail("rating next page missing")
	await game.get_tree().process_frame
	if int(game.get("ladder_page"))!=1 or not check_order(game,ordered,10):return driver._fail("rating second page mismatch")
	if not press(game,"LadderPreviousBottom"):return driver._fail("rating previous page missing")
	await game.get_tree().process_frame
	if not check_order(game,ordered,0):return driver._fail("rating previous page mismatch")
	var search:=game.find_child("FaceitLadderSearch",true,false) as LineEdit
	if search==null:return driver._fail("rating search missing")
	var query:=str(ordered[0]["name"]);search.text=query;search.text_submitted.emit(query)
	await game.get_tree().process_frame
	var matches:=rows(game)
	if matches.is_empty() or str(matches[0].get_meta("profile_id",""))!=str(ordered[0]["id"]):return driver._fail("rating search first matching account mismatch")
	search=game.find_child("FaceitLadderSearch",true,false) as LineEdit
	search.text="__NO_RATING_MATCH__";search.text_submitted.emit(search.text)
	await game.get_tree().process_frame
	if not rows(game).is_empty():return driver._fail("rating empty query not empty")
	if not press(game,"FaceitLadderReset"):return driver._fail("rating reset after search missing")
	await game.get_tree().process_frame
	var filter:=game.find_child("LadderFilter",true,false) as OptionButton
	if filter==null:return driver._fail("rating filter missing")
	filter.select(16);filter.item_selected.emit(16)
	await game.get_tree().process_frame
	if str(game.get("ladder_filter"))!="ELITE":return driver._fail("rating filter callback mismatch")
	if not press(game,"FaceitLadderReset"):return driver._fail("rating filter reset missing")
	await game.get_tree().process_frame
	if not press(game,"LadderSortHeader3"):return driver._fail("rating ELO header missing")
	await game.get_tree().process_frame
	if not bool(game.get("ladder_sort_ascending")):return driver._fail("rating direction did not change")
	var own_rank:=0
	for i in range(ordered.size()):
		if str(ordered[i]["id"])=="you":own_rank=i+1;break
	if own_rank<1 or not press(game,"LadderOwnCardAction"):return driver._fail("rating my position unavailable")
	await game.get_tree().process_frame
	var expected_page:=floori(float(own_rank-1)/10)
	if int(game.get("ladder_page"))!=expected_page or str(game.get("ladder_filter"))!="ALL" or bool(game.get("ladder_sort_ascending")) or not check_order(game,ordered,expected_page*10):return driver._fail("rating my position did not restore real global order")
	if not await driver._shot("rating-B-own-position",root_of(game)):return false
	if not press(game,"FaceitLadderReset"):return driver._fail("rating profile reset missing")
	await game.get_tree().process_frame
	var leader_button: Button=null
	for child in root_of(game).find_child("LadderLeader1",true,false).find_children("*","Button",true,false):
		if str(child.get_meta("profile_id",""))==str(ordered[0]["id"]):leader_button=child as Button
	if leader_button==null or leader_button.disabled:return driver._fail("rating true leader profile action unavailable")
	leader_button.pressed.emit();await game.get_tree().process_frame
	if str(game.get("active_page"))!="PROFILE" or str(game.get("profile_id"))!=str(ordered[0]["id"]):return driver._fail("rating profile route differs from selected player")
	if not press(game,"FaceitNavLADDER"):return driver._fail("rating return from profile unavailable")
	await game.get_tree().process_frame
	if not press(game,"LadderSeasonTop"):return driver._fail("rating season top link unavailable")
	await game.get_tree().process_frame
	if str(game.get("active_page"))!="FACEIT_SEASON":return driver._fail("rating season link route mismatch")
	driver._event("rating_b_verified",{"accounts":ordered.size(),"leader":str(ordered[0]["id"]),"leader_elo":int(ordered[0]["elo"]),"own_rank":own_rank,"page_size":10,"actual_data":true})
	return true
