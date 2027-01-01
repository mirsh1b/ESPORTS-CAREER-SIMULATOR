extends "res://tests/hltv_heritage_hall_test.gd"
## Native scene, synthetic slot. Clicking the primary browser site must mount the modern
## ranking without an intermediate Teams screen. Saved legacy links still carry their tier.
func ranking()->Ranking:
	return game.find_child("HLTVTeamsDirectory",true,false) as Ranking
func _run()->void:
	graphical=DisplayServer.get_name()!="headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--entry-frames="):out=arg.trim_prefix("--entry-frames=")
	if not out.is_empty():
		if not check(out.is_absolute_path() and not out.begins_with("res:") and not out.begins_with("user:"),"Недопустимая папка кадров"):return
		DirAccess.make_dir_recursive_absolute(out)
	if not await boot_isolated():return
	var browser=game.get("browser_shell")
	var c:Dictionary=game.get("career")
	var day:=int(c.day)
	var menu:MenuButton=game.find_child("BrowserNewTab",true,false)
	var site_list:=menu.get_popup()
	var site_index:=-1
	for i in site_list.item_count:
		if site_list.get_item_text(i).ends_with(" · HLTV"):site_index=i;break
	if not check(site_index>=0,"HLTV недоступен через + Сайты"):return
	site_list.id_pressed.emit(site_list.get_item_id(site_index))
	await frames(12)
	board=ranking()
	if not check(board!=null and game.get("active_page")=="CLUBS" and str(board.view_state.get("tier","")).is_empty(),"HLTV открыл не весь современный рейтинг"):return
	if not check(board.find_child("HLTVNav_SCENE",true,false)==null and (board.find_child("HLTVNav_CLUBS",true,false) as Button).get_meta("hltv_nav_active"),"В навигации осталась лишняя вкладка"):return
	var initial:int=board.data.teams.size()
	if not check(initial>30 and board.rows.size()==30,"Неверная выдача"):return
	var world_places:={}
	for team in board.data.teams:
		world_places[team.tag]=team.rank
		var expected:="T1" if team.rank<=10 else ("T2" if team.rank<=20 else "T3")
		if not check(team.tier==expected and Cups.Data.current_tier(c,team.tag)==expected,"Тир в рейтинге и карьере не совпадает с местом "+str(team.rank)):return
		if not check(team.get("ovr")!=null and team.get("power")!=null,"Пустые показатели клуба "+str(team.tag)):return
	for metric in ["ovr","power","rank"]:
		if not await click(board,"HLTVSort_"+metric):return
		if not check(board.view_state.sort==metric,"Сортировка по заголовку "+metric):return
		for i in range(1,board.rows.size()):
			var prev:Dictionary=board.rows[i-1]
			var curr:Dictionary=board.rows[i]
			if not check(curr.rank==world_places[curr.tag] and (prev.rank<curr.rank if metric=="rank" else prev[metric]>=curr[metric]),"Неверный порядок клубов или место в мире"):return
	if not check(board.rows[0].lineup.size()==5 and board.rows[0].lineup[0].has("roles"),"Досье не загрузило игроков"):return
	print("HLTV PASS: OVR, боевая сила, места в мире и состав клуба")
	await snap("ranking-1920")
	for tier in ["T1","T3","T2"]:
		if not await window_click(root,"PageSection_"+tier):return
		var first:=int({"T1":1,"T2":11,"T3":21}[tier])
		var count:=initial-20 if tier=="T3" else 10
		if not check(board.rows.size()==count,"Число клубов в "+tier):return
		for i in count:
			if not check(board.rows[i].tier==tier and board.rows[i].rank==first+i,"Нарушен порядок мест в "+tier):return
		print("HLTV PASS ",tier," ",first,"–",first+count-1)
	var tag:=str(board.rows[0].tag)
	if not await window_click(root,"HLTVSceneClub_"+tag):return
	if not check(game.get_meta("club_focus_tag","")==tag and ranking()==null,"Клуб не открыт"):return
	browser.go(-1);await frames(8);board=ranking()
	if not check(board!=null and board.view_state.tier=="T2" and str(game.get_meta("club_focus_tag","")).is_empty(),"Назад не восстановил рейтинг и фильтр"):return
	browser.go(1);await frames()
	if not check(game.get_meta("club_focus_tag","")==tag,"Вперёд не восстановил профиль клуба"):return
	browser.go(-1);await frames();board=ranking()
	if not await click(board,"HLTVTierCup"):return
	if not check(game.get("active_page")=="TOURNAMENTS","Переход к кубку тира"):return
	if not await click(game,"HLTVNav_CLUBS"):return
	board=ranking()
	if not await click(board,"PageSection_"):return
	var other:Dictionary=board.rows[4]
	board.data.roster.call(other)
	var nick:=str(other.lineup[0].name)
	var field:=board.find_child("HLTVSceneSearch",true,false) as LineEdit
	field.text=nick;field.text_changed.emit(nick);field.text_submitted.emit(nick);await frames()
	if not check(board.rows.any(func(r):return r.tag==other.tag) and board.rows.size()<initial,"По никнейму игрока не найден его клуб"):return
	field.text="";field.text_changed.emit("");field.text_submitted.emit("");await frames()
	var select:=board.find_child("HLTVSceneSort",true,false) as OptionButton
	select.select(6);select.item_selected.emit(6);await frames()
	if not check(board.view_state.sort=="elo" and board.rows.size()==30 and board._value(board.rows[0],"elo")>=board._value(board.rows[1],"elo"),"Сортировка среднего ELO"):return
	if not await window_click(root,"HLTVRankCards"):return
	if not check(board._cards() and board.rows.size()==6 and board.rows[0].get("ready",false),"Карточки не загрузили составы"):return
	await snap("rosters-1920")
	if not await window_click(root,"HLTVRankTable"):return
	if not await window_click(root,"PageSection_MIXES"):return
	if not check(game.get("active_page")=="SCENE" and (game.get("section_preferences") as Dictionary).get("PRO_SCENE")=="MIXES","Миксы недоступны"):return
	if not await click(game,"HLTVBackToTeams"):return
	for key in ["NEWS","GENERATIONS","PRO_STATS","RESULTS","TOURNAMENTS"]:
		board=ranking()
		if not await click(board,"PageSection_GENERATIONS" if key=="GENERATIONS" else "HLTVNav_"+key):return
		var expected:String="SCENE" if key in ["NEWS","GENERATIONS"] else ("PRO_STATS" if key=="RESULTS" else key)
		if not check(game.get("active_page")==expected,"Не открыт раздел "+key):return
		if not await click(game,"HLTVNav_CLUBS"):return
	# Simulate a genuine pre-update browser history entry alongside an unrelated selected club.
	var session:Dictionary=browser.state.tabs.scene
	session.history.append({"page":"SCENE","workspace":false,"fields":{"scene_section":"T1"}})
	session.index=session.history.size()-1
	game.set_meta("club_focus_tag",tag)
	browser._restore();await frames(8);board=ranking()
	if not check(board!=null and board.view_state.tier=="T1" and board.rows.all(func(r):return r.tier=="T1") and session.history[session.index].page=="CLUBS","Старое назначение T1 не преобразовано в рейтинг"):return
	for raw in ["hltv","scene/scene","next-round.local/hltv/scene"]:
		browser._address_entered(raw);await frames();board=ranking()
		if not check(board!=null and str(board.view_state.get("tier","")).is_empty(),"Старая ссылка: "+raw):return
	for s in [Vector2i(2560,1440),Vector2i(1280,720),Vector2i(900,900)]:
		root.size=s;await frames(15);board=ranking()
		if not check(board!=null and board.find_child("HLTVNav_SCENE",true,false)==null,"Дублирование при resize"):return
		var btn:=board.find_child("HLTVNav_CLUBS",true,false) as Button
		btn.grab_focus()
		if not check(root.gui_get_focus_owner()==btn and btn.is_visible_in_tree(),"Фокус рейтинга недоступен"):return
		await snap("ranking-%dx%d"%[s.x,s.y])
		if not await window_click(root,"PageSection_T1"):return
		if not check(board.rows.all(func(r):return r.tier=="T1"),"Клик по фильтру после resize"):return
		if not await window_click(root,"PageSection_"):return
	if not check(int(c.day)==day,"Навигация промотала день"):return
	print("UNIFIED HLTV PASS: real menu + career → HLTV ranking; club/back/forward, legacy tier/URLs, nick, ELO, cards, mixes, cup, news/generations/stats/results; 1920, 2560, 1280, narrow")
	var saves:=root.get_node("SaveManager")
	game.queue_free();await frames();saves.call("leave_slot");saves.call("delete_slot",1);quit(0)
