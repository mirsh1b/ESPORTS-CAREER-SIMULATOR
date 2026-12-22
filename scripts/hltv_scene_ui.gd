extends "res://scripts/hltv_scene_ui/kit.gd"

const Rankings = preload("res://scripts/hltv_scene_ui/rankings.gd")

static func result_team(ui,parent: Control,tag: String,won: bool) -> void:
	var b := link(ui,parent,ClubNames.club_display_name(tag),Callable(ui,"_open_club_page").bind(tag),true)
	b.icon=Art.logo(tag)
	b.expand_icon=true
	compact_skin(b)
	b.custom_minimum_size.y=25
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_font_size_override("font_size",12)
	b.add_theme_color_override("font_color",D.GREEN if won else INK)
	b.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть клуб"
	if not ClubBadge.known(tag):
		b.disabled=true
		b.tooltip_text=ClubNames.club_display_name(tag)+" · Клуб больше не доступен"

static func result_score(ui,parent: Control,m: Dictionary,value: String,suffix: String="",won: bool=false) -> Button:
	var score := link(ui,parent,value,open_results.bind(ui,int(m["id"])))
	score.name="HLTVRecentResult_"+str(m["id"])+suffix
	score.custom_minimum_size=Vector2(62 if suffix.is_empty() else 34,26)
	score.add_theme_font_size_override("font_size",14)
	score.add_theme_color_override("font_color",D.GREEN if won else INK)
	var skin := UI.surface(Color("#101e2b"),BLUE.darkened(0.5),3)
	skin.bg_color=Color("#101e2b")
	skin.set_content_margin_all(4)
	score.add_theme_stylebox_override("normal",skin)
	score.alignment=HORIZONTAL_ALIGNMENT_CENTER
	score.tooltip_text="%s · %s · Открыть протокол"%[Calendar.date_text(int(m["day"])),str(m["map"])]
	return score

static func result_preview(ui,parent: Control,club: String="") -> void:
	heading(ui,parent,"Последние результаты")
	var box := block(parent,DARK)
	var results := Rankings.recent_results(ui)
	if not club.is_empty():
		results=filtered(ui,0,"","","",club)
		results.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			return int(a["day"])>int(b["day"]) if int(a["day"])!=int(b["day"]) else int(a["id"])>int(b["id"]))
		results=results.slice(0,5)
	for m in results:
		var result_card := block(box,ROW,3)
		result_card.add_theme_constant_override("separation",1)
		var a_won := int(m["score_a"])>int(m["score_b"])
		var b_won := int(m["score_b"])>int(m["score_a"])
		if club.is_empty() or D.width(ui)<720.0:
			# Compact editorial scoreboards leave each club the full row width.
			var home := HBoxContainer.new()
			home.add_theme_constant_override("separation",4)
			result_card.add_child(home)
			result_team(ui,home,str(m["a"]),a_won)
			result_score(ui,home,m,str(m["score_a"]),"_home",a_won)
			var away := HBoxContainer.new()
			away.add_theme_constant_override("separation",4)
			result_card.add_child(away)
			result_team(ui,away,str(m["b"]),b_won)
			result_score(ui,away,m,str(m["score_b"]),"_away",b_won)
		else:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation",4)
			result_card.add_child(line)
			result_team(ui,line,str(m["a"]),a_won)
			result_score(ui,line,m,"%d:%d"%[m["score_a"],m["score_b"]])
			result_team(ui,line,str(m["b"]),b_won)
		var detail := text(ui,result_card,"%s · %s"%[Calendar.date_text(int(m["day"])),str(m["map"])],11,MUTED)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if results.is_empty():
		var empty := text(ui,box,"Нет сыгранных официальных карт",12,MUTED)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	link(ui,box,"Все результаты →",open_results.bind(ui,0),true)

static func rank_sidebar(ui,parent: Control,rankings: Array) -> void:
	heading(ui,parent,"МИРОВОЙ РЕЙТИНГ")
	var box := block(parent,DARK)
	for club in rankings.slice(0,10):
		var b := link(ui,box,"#%d  %s  ·  %d"%[int(club["rank"]),str(club["name"]),int(club["points"])],Callable(ui,"_open_club_page").bind(str(club["tag"])),true)
		b.icon=Art.logo(str(club["tag"]))
		b.expand_icon=true
		compact_skin(b)
		b.custom_minimum_size.y=26
		b.add_theme_constant_override("icon_max_width",20)
	link(ui,box,"Весь рейтинг →",Callable(ui,"_open_career_page").bind("CLUBS"),true)

static func sidebar(ui,parent: Control,rankings: Array,life: Dictionary,include_rank: bool=true) -> void:
	if include_rank: rank_sidebar(ui,parent,rankings)
	result_preview(ui,parent)
	heading(ui,parent,"ПОСЛЕДНИЕ НОВОСТИ")
	var news := block(parent,DARK)
	for event in life.get("events",[]).slice(0,5):
		text(ui,news,Calendar.date_text(maxi(1,int(event.get("day",1)))),11,BLUE,true)
		var title := text(ui,news,UI.event_text(str(event.get("text","")),ui.ui_language),13,INK)
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		news.add_child(HSeparator.new())
	if life.get("events",[]).is_empty(): text(ui,news,"Событий пока нет",12,MUTED)
	link(ui,news,"Все новости →",Callable(ui,"_select_page_section").bind("NEWS"),true)
	heading(ui,parent,"РАЗДЕЛЫ")
	var nav := block(parent,DARK)
	link(ui,nav,"Статистика и результаты",Callable(ui,"_show_page").bind("PRO_STATS"),true)
	link(ui,nav,"Турниры и расписание",Callable(ui,"_show_page").bind("TOURNAMENTS"),true)

static func tier_page(ui,parent: Control,tier_data: Dictionary,elo: int,rankings: Array,ranks: Dictionary,life: Dictionary) -> void:
	var teams: Array=tier_data["teams"]
	var threshold := int(tier_data["threshold"])
	var tier := str(tier_data["tier"])
	var detail := "%d команд · допуск %d ELO"%[teams.size(),threshold]
	var bar := heading(ui,parent,"%s / %s"%[tier,str(tier_data["subtitle"])],detail)
	var header_row := bar.get_child(0) as HBoxContainer
	text(ui,header_row,"Доступен" if elo>=threshold else "Закрыт",11,D.GREEN if elo>=threshold else MUTED,true)
	var cup:=link(ui,header_row,"Кубок "+tier+"   →",_open_cup.bind(ui,tier))
	cup.custom_minimum_size.x=122
	var wide := D.width(ui)>=1400.0
	var layout := D.row(parent,wide,8)
	var content := D.column(layout)
	content.add_theme_constant_override("separation",3)
	Rankings.directory(ui,content,teams,ranks,false,tier)
	if wide:
		var rail := D.column(layout)
		rail.size_flags_horizontal=Control.SIZE_FILL
		rail.custom_minimum_size.x=RAIL_WIDTH
		_leader(ui,rail,rankings)
		sidebar(ui,rail,rankings,life)
	else:
		var summaries := D.row(layout,D.width(ui)>=760.0,8)
		var left_summary := D.column(summaries)
		rank_sidebar(ui,left_summary,rankings)
		var right_summary := D.column(summaries)
		sidebar(ui,right_summary,rankings,life,false)

static func ranking_page(ui,parent: Control,rankings: Array) -> void:
	heading(ui,parent,"Рейтинг команд Counter-Strike","%d клубов"%rankings.size())
	var note := text(ui,parent,"Позиции по официальным результатам игрового мира; рейтинг состава показан отдельно.",13,MUTED)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if D.width(ui)>=1170 and not rankings.is_empty():
		var sides:=D.Portal.split(parent,true,2.4)
		Rankings.directory(ui,sides[0],rankings,rank_index(rankings),true)
		_leader(ui,sides[1],rankings)
	else: Rankings.directory(ui,parent,rankings,rank_index(rankings),true)

static func _leader(ui,parent: Control,rankings: Array) -> void:
	if rankings.is_empty(): return
	var best: Dictionary=rankings[0]
	var tag:=str(best["tag"])
	var card:=D.Portal.section(ui,parent,"Лидер рейтинга")
	var hero:=PanelContainer.new()
	hero.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.add_child(hero)
	D.Portal.photo(hero,"ANCIENT")
	D.Portal.picture(hero,Art.logo(tag),198,0,false)
	var title:=link(ui,card,"#%d    %s   ↗"%[int(best.get("rank",1)),ClubNames.club_display_name(tag)],Callable(ui,"_open_club_page").bind(tag),true)
	title.add_theme_font_size_override("font_size",23)
	D.Portal.pair(ui,card,"Очки",str(best.get("points",0)),BLUE)
	D.Portal.pair(ui,card,"Трофеи",str(best.get("titles",0)),D.GOLD)
	var cache:=archive_cache(ui)
	if cache.get("leader_tag","")!=tag:
		cache["leader_tag"]=tag
		cache["leader_maps"]=Rankings.latest_maps(filtered(ui,0,"","","",tag),5)
	if not cache.get("leader_maps",[]).is_empty():
		text(ui,card,"Последние карты",15,MUTED)
		var form:=D.row(card,true)
		for m in cache.leader_maps:
			var win: bool=(m.a==tag)==(int(m.score_a)>int(m.score_b))
			var btn:=link(ui,form,"В" if win else "П",open_results.bind(ui,int(m.id)),true)
			btn.alignment=HORIZONTAL_ALIGNMENT_CENTER
			btn.add_theme_color_override("font_color",D.GREEN if win else D.RED)
			btn.tooltip_text="%s  ·  %s  %d:%d  %s"%[m.map,m.a,m.score_a,m.score_b,m.b]

static func roster_page(ui,active: bool,members: Array,report: Dictionary,tag: String="",lineup: Array=[]) -> void:
	var c: Dictionary=ui.career
	var s:=Contract.state(c)
	var team: Dictionary=s["amateur"]
	var signed:=not tag.is_empty()
	var entries:=lineup if signed else ["you"]+members
	var width:=D.width(ui)
	var wide:=width>=1540
	var title:=ClubNames.club_display_name(tag) if signed else (str(team.get("name","")) if active else "Сбор команды")
	var title_row:=D.row(ui.page_container,width>=1020,24)
	D.Portal.heading(title_row,"Мой состав",not wide)
	var badge:="Запас" if signed and int(s["bench_since"])>0 else ("Основа" if signed else "Любители")
	Desk.cell(ui,title_row,"%s   ·   %d / 5"%[badge,mini(5,entries.size())],-1,Desk.TEAL,true,HORIZONTAL_ALIGNMENT_LEFT,18)
	var actions:=Desk.flow(title_row,10)
	actions.alignment=FlowContainer.ALIGNMENT_END
	var panel:=D.Portal.hero_body(ui.page_container,"INFERNO",26 if wide else 14)
	var head:=D.row(panel,width>=900,18)
	if signed: head.add_child(Art.view(Art.logo(tag),Vector2(105,105) if wide else Vector2(62,62)))
	Desk.cell(ui,head,title,-1,Desk.INK,true,HORIZONTAL_ALIGNMENT_LEFT,39 if wide else 23)
	var next:=D.column(head)
	if signed:
		var fixture:=Fixtures.nearest(c,tag)
		if fixture.is_empty():
			Desk.line(ui,next,"Ближайший официальный соперник пока не определён.",Desk.DIM,16,false,true)
		else:
			Desk.line(ui,next,"Ближайший матч   ·   "+Fixtures.timing(fixture),Desk.SKY,17,true,true)
			Desk.line(ui,next,str(fixture["title"])+"   ·   "+ClubNames.club_display_name(str(fixture["opponent"])),Desk.INK,21,true,true)
			head.add_child(Art.view(Art.logo(str(fixture["opponent"])),Vector2(80,80)))
		Desk.button(ui,actions,"Мой контракт",_contract.bind(ui))
		Desk.button(ui,actions,"Турниры",Callable(ui,"_open_career_page").bind("TOURNAMENTS"))
		Desk.button(ui,actions,"Клуб и расписание",Callable(ui,"_open_club_page").bind(tag),true)
	else:
		Desk.line(ui,next,Five.fixtures(c),Desk.INK,16,false,true)
		Desk.button(ui,actions,"Управлять составом",_amateur.bind(ui,"TEAM"),true)
		if not active: Desk.button(ui,actions,"Подать заявку",_amateur.bind(ui,"MIX"))
		if active: Desk.button(ui,actions,"Расписание",_amateur.bind(ui,"SCHEDULE"))
		Desk.button(ui,actions,"Кубок и регистрация",_amateur.bind(ui,"CUP"))
		Desk.button(ui,actions,"Open Circuit Cup  ›",_open_cup.bind(ui,"OPEN"))
		if active: Desk.button(ui,actions,"Путь в Т3",_amateur.bind(ui,"PROMOTION"))
	var can_invite:=not signed and Pro.AmateurRoster.can_recruit(c)
	var joined:=active and not signed and not str(team.get("origin_mix","")).is_empty()
	var players:=D.column(ui.page_container)
	players.add_theme_constant_override("separation",16)
	var intro:=D.row(players,width>=1080,18)
	Desk.cell(ui,intro,"Игроки",160,Desk.INK,true,HORIZONTAL_ALIGNMENT_LEFT,23)
	Desk.line(ui,intro,"FACEIT   ·   Последние 20 матчей без предыстории. Форма за 5 матчей, последний справа.",Desk.DIM,15,false,true)
	preload("res://scripts/club_staff_ui.gd").bar(intro,tag,not wide)
	var invite:=_amateur.bind(ui,"INVITE") if can_invite else Callable()
	if wide:
		Five.cards(ui,players,entries,signed,joined,invite)
	else:
		Five.build(ui,players,entries,width-20,Callable(),invite,signed,joined)
	if signed:
		ui._roster_club_schedule(tag,width<1050)
		return
	var goals:=Desk.block(ui.page_container,Desk.EDGE,7)
	var scout_header:=D.row(goals,width>=730,6)
	Desk.line(ui,scout_header,"Личный допуск в Т3",Desk.INK,15,true,true)
	Desk.button(ui,scout_header,"Скаутинг",_scout_report.bind(ui))
	Desk.button(ui,scout_header,"Профессиональная сцена",Callable(ui,"_open_career_page").bind("SCENE"))
	var facts:=Desk.flow(goals,16)
	for item in [["Основной FACEIT","elo"],["Сыграно карт","maps"],["Мастерство","skill"]]:
		var value:=float(report.get("actual_"+item[1],0))
		var limit:=float(report.get("required_"+item[1],0))
		var info:="%s   ·   %s"%[item[0],str(value).trim_suffix(".0")]
		info+=" / "+str(limit).trim_suffix(".0") if limit>0 else " ELO, без порога"
		Desk.line(ui,facts,info,Desk.GOLD if value<limit else Desk.SKY,14,true)

static func _scout_report(ui) -> void:
	ui.set_meta("cyber_career_tab","DYNAMICS")
	ui.set_meta("CareerDynamicsViews",2)
	ui._open_career_page("CAREER")

static func _amateur(ui,key: String="TEAM") -> void:
	ui.set_meta("cyber_career_tab","AMATEUR")
	ui.set_meta("contracts_amateur_section",key)
	ui._open_career_page("CAREER")

static func _open_cup(ui,tier: String) -> void:
	ui.set_meta("TournamentWorkspace",1)
	ui.set_meta("cup_filter_1",["","OPEN","T3","T2","T1"].find(tier))
	ui._open_career_page("TOURNAMENTS")

static func _contract(ui) -> void:
	ui.set_meta("cyber_career_tab","DYNAMICS")
	ui.set_meta("CareerDynamicsViews",0)
	ui._open_career_page("CAREER")

static func catalog_width(ui) -> float:
	return Rankings.catalog_width(ui)

static func compact_player(ui,parent: Control,member: Dictionary,index: Dictionary,context: Dictionary={}) -> void:
	Rankings.compact_player(ui, parent, member, index, context)

static func compact_club_row(ui,parent: Control,team: Dictionary,rank: Dictionary,contract: Dictionary,index: Dictionary,alternate: bool,context: Dictionary={}) -> void:
	Rankings.compact_club_row(ui, parent, team, rank, contract, index, alternate, context)

static func _render(ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	Rankings._render(ui, list, teams, ranks, state, counter, previous, next)

static func directory(ui,parent: Control,source: Array,ranks: Dictionary,filter_tier: bool=false,scope: String="ranking") -> void:
	Rankings.directory(ui, parent, source, ranks, filter_tier, scope)

static func latest_maps(maps: Array,limit: int) -> Array:
	return Rankings.latest_maps(maps, limit)

static func recent_results(ui) -> Array:
	return Rankings.recent_results(ui)
