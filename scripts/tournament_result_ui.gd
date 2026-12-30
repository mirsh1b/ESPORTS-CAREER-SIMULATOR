extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
# Historical tournament results. Uses the same club emblems and palette as
# the competition centre. Never runs a match or reads live standings.
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
const Desk = preload("res://scripts/hltv_tournament_desk.gd")
const Sheet = preload("res://scripts/hltv_fixture_view.gd")
const Playoffs = preload("res://scripts/hltv_playoff_desk.gd")
const INK := Color("#eef4fa")
const MUTED := Color("#a5b6c8")
const LINE := Color("#394959")
const CYAN := Color("#8ec9e5")
const GOLD := Color("#edc47b")
const GREEN := Color("#94d8a1")
const RED := Color("#e18486")
static var display_font: FontVariation

# A drawn connector follows the laid-out height rather than a fixed screenshot.
class StageLink extends Control:
	var vertical: bool=false
	var connected: bool=true
	func _ready() -> void:
		custom_minimum_size=Vector2(0,32) if vertical else Vector2(42,0)
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var color:=Color("#80b8d5") if connected else Color("#526272")
		var middle:=size*0.5
		if vertical:
			draw_line(Vector2(middle.x,2),Vector2(middle.x,size.y-5),color,2.0,true)
			draw_polyline(PackedVector2Array([Vector2(middle.x-6,size.y-11),Vector2(middle.x,size.y-5),Vector2(middle.x+6,size.y-11)]),color,2.0,true)
		else:
			var upper:=size.y*0.30
			var lower:=size.y*0.70
			draw_polyline(PackedVector2Array([Vector2(1,upper),Vector2(middle.x,upper),Vector2(middle.x,lower),Vector2(1,lower)]),color,2.0,true)
			draw_line(Vector2(middle.x,middle.y),Vector2(size.x-4,middle.y),color,2.0,true)
			draw_polyline(PackedVector2Array([Vector2(size.x-10,middle.y-6),Vector2(size.x-4,middle.y),Vector2(size.x-10,middle.y+6)]),color,2.0,true)
			draw_circle(Vector2(middle.x,middle.y),3.0,color,true,-1,true)

static func emphasis(item: Label) -> void:
	if display_font==null:
		display_font=FontVariation.new()
		display_font.base_font=item.get_theme_font("font")
		display_font.variation_embolden=0.55
	item.add_theme_font_override("font",display_font)

static func words(ru: bool, a: String, b: String) -> String:
	return a if ru else b

static func _open_team_from_dialog(ui,tag: String) -> void:
	var dialog:=ui.get_node_or_null("TournamentResultDialog") as Window
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	ui._open_club_page(tag)

static func _open_player_from_dialog(ui,id: String) -> void:
	var dialog:=ui.get_node_or_null("TournamentResultDialog") as Window
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
	ui._open_profile(id)

static func text(parent: Control, value: String, px: int=14, ink: Color=INK, wrap: bool=false) -> Label:
	var item := Label.new()
	item.text=value
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",ink)
	if wrap: item.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	if px>=17: emphasis(item)
	return item

static func surface(parent: Control, tint: Color=LINE, fill: Color=Color("#192b3c"), padding: int=10) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := Design.panel(tint,true)
	skin.bg_color=fill
	skin.border_color=tint
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		skin.set_content_margin(side,padding)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",7)
	frame.add_child(body)
	return body

static func horizontal(parent: Control, gap: int=8) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",gap)
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(line)
	return line

static func column(parent: Control, ratio: float=1.0) -> VBoxContainer:
	var body := VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.size_flags_stretch_ratio=ratio
	body.add_theme_constant_override("separation",9)
	parent.add_child(body)
	return body

static func team(parent: Control,tag: String,ink: Color,logo_size: int=26,ui=null) -> HBoxContainer:
	var target: Control=TeamBackdrops.surface(parent,tag,2) if not tag.is_empty() and tag!="—" else parent
	var line:=horizontal(target,7)
	if not tag.is_empty() and tag!="—":
		line.add_child(Art.view(Art.logo(tag),Vector2(logo_size,logo_size)))
	if ui!=null and not tag.is_empty() and tag!="—":
		var link: Button=ui._button(ClubNames.club_display_name(tag),_open_team_from_dialog.bind(ui,tag),false)
		link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		link.tooltip_text=ClubNames.club_display_name(tag)+" · Открыть страницу команды"
		TeamBackdrops.button(link,tag)
		line.add_child(link)
	else:
		var name_label:=text(line,ClubNames.club_display_name(tag),17,ink)
		name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name_label.clip_text=true
		name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text=ClubNames.club_display_name(tag)
		name_label.mouse_filter=Control.MOUSE_FILTER_PASS
	return line

# Reconstruct the group table only when all three unique BO1 fixtures and
# their round scores are present. Old incomplete snapshots remain partial.
static func standings(series: Array) -> Array:
	var clubs := {}
	var pairs := {}
	for raw in series:
		if not raw is Dictionary: return []
		if bool(raw.get("final",false)): continue
		var a := str(raw.get("a",""))
		var b := str(raw.get("b",""))
		if a.is_empty() or b.is_empty() or a==b: return []
		var pair: Array[String]=[a,b]
		pair.sort()
		var key := JSON.stringify(pair)
		if pairs.has(key): return []
		pairs[key]=true
		var aw := int(raw.get("a_maps",-1))
		var bw := int(raw.get("b_maps",-1))
		var maps: Array=raw.get("maps",[])
		if aw+bw!=1 or mini(aw,bw)!=0 or maps.size()!=1 or not maps[0] is Dictionary: return []
		var m: Dictionary=maps[0]
		var ar := int(m.get("a",-1))
		var br := int(m.get("b",-1))
		if mini(ar,br)<0 or ar==br or (ar>br)!=(aw>bw): return []
		for tag in [a,b]:
			if not clubs.has(tag): clubs[tag]={"tag":tag,"wins":0,"losses":0,"rd":0}
			var row: Dictionary=clubs[tag]
			var won: bool=(tag==a and aw>bw) or (tag==b and bw>aw)
			row["wins"]+=int(won)
			row["losses"]+=int(not won)
			row["rd"]+=ar-br if tag==a else br-ar
	if clubs.size()!=3 or pairs.size()!=3: return []
	var rows: Array=clubs.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if int(a["wins"])!=int(b["wins"]): return int(a["wins"])>int(b["wins"])
		if int(a["rd"])!=int(b["rd"]): return int(a["rd"])>int(b["rd"])
		return str(a["tag"])<str(b["tag"]))
	return rows

static func table(parent: Control,series: Array,finalists: Array,ru: bool,ui=null) -> void:
	var rows := standings(series)
	if rows.is_empty():
		text(parent,words(ru,"Полная таблица группы не сохранилась.","Full group standings were not retained."),12,MUTED,true)
		return
	var body := surface(parent,LINE,Color("#17212b"),8)
	body.name="CupGroupStandings"
	var head := horizontal(body)
	text(head,"#",12,MUTED).custom_minimum_size.x=23
	text(head,words(ru,"КОМАНДА","TEAM"),12,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for caption in [words(ru,"В–П","W–L"),"RD"]:
		var title := text(head,caption,12,MUTED)
		title.custom_minimum_size.x=54
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	for i in range(rows.size()):
		var entry: Dictionary=rows[i]
		var tag := str(entry["tag"])
		var qualified := finalists.has(tag)
		var line := horizontal(body)
		text(line,str(i+1),14,GREEN if qualified else MUTED).custom_minimum_size.x=23
		team(line,tag,GREEN if qualified else INK,23,ui)
		var record := text(line,"%d–%d"%[entry["wins"],entry["losses"]],14,INK)
		record.custom_minimum_size.x=54
		record.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var diff := text(line,"%+d"%int(entry["rd"]),14,GREEN if int(entry["rd"])>0 else (RED if int(entry["rd"])<0 else MUTED))
		diff.custom_minimum_size.x=54
		diff.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if i<rows.size()-1: Design.separator(body)
	if not finalists.is_empty(): text(body,words(ru,"Зелёным отмечены участники финала.","Finalists are highlighted in green."),12,MUTED,true)

static func fixture(parent: Control,match_data: Dictionary,ru: bool,final: bool,ui=null,routes: Dictionary={}) -> void:
	var has_score:=Sheet.recorded(match_data.get("a_maps")) and Sheet.recorded(match_data.get("b_maps"))
	var aw:=int(match_data.get("a_maps",0))
	var bw:=int(match_data.get("b_maps",0))
	var technical:=bool(match_data.get("forfeit",false))
	var card:=surface(parent,GOLD.darkened(0.35) if final else LINE,Color("#242c32") if final else Desk.DARK,10)
	card.name="CupFinalMatch" if final else "CupGroupMatch"
	var heading:=Sheet.flow(card,8)
	text(heading,words(ru,"ФИНАЛ · BO3","FINAL · BO3") if final else words(ru,"ГРУППА · BO1","GROUP · BO1"),13,GOLD if final else CYAN)
	var day:=int(match_data.get("day",0))
	if day>0: text(heading,Desk.date(day),13,MUTED)
	if technical: text(heading,words(ru,"Технический итог","Forfeit"),13,GOLD)
	var scores:=horizontal(card,8)
	team(scores,str(match_data.get("a","")),GREEN if aw>bw else INK,32 if final else 23,ui)
	var maps: Array=match_data.get("maps",[])
	var single: bool=not final and not technical and maps.size()==1 and maps[0] is Dictionary and Sheet.recorded(maps[0].get("a")) and Sheet.recorded(maps[0].get("b"))
	var value: String="—"
	if technical: value=words(ru,"Тех.","Fft.")
	elif single: value="%d : %d"%[int(maps[0]["a"]),int(maps[0]["b"])]
	elif has_score: value="%d : %d"%[aw,bw]
	var score:=text(scores,value,30 if final else 22,GOLD if final else INK)
	score.custom_minimum_size.x=80 if final else 66
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	team(scores,str(match_data.get("b","")),GREEN if bw>aw else INK,32 if final else 23,ui)
	var valid:=0
	for i in range(maps.size()):
		if not maps[i] is Dictionary: continue
		var record: Dictionary=maps[i]
		var map_name:=str(record.get("map","")).strip_edges()
		if map_name.is_empty() or not Sheet.recorded(record.get("a")) or not Sheet.recorded(record.get("b")): continue
		valid+=1
		var map_body:=surface(card,LINE,Desk.BOARD,5)
		var row:=horizontal(map_body,8)
		var art:=Art.view(Art.map_art(map_name),Vector2(66,39) if final else Vector2(58,33))
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents=true
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
		var details:=column(row)
		details.add_theme_constant_override("separation",1)
		text(details,words(ru,"КАРТА %02d","MAP %02d")%(i+1),12,MUTED)
		var label:=text(details,map_name,16,INK)
		label.clip_text=true
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label.tooltip_text=map_name
		label.mouse_filter=Control.MOUSE_FILTER_PASS
		var a:=int(record["a"])
		var b:=int(record["b"])
		var caption: String="%d : %d"%[a,b]
		var serial:=int(record.get("report_id",0))
		var go: Callable=routes.get("go",Callable())
		if ui!=null and go.is_valid() and serial>0:
			var name:="CupMapReport_%d"%serial
			var detail:=Sheet.action(ui,row,caption+"  ↗",go.bind(serial,name),GOLD if final else CYAN,0)
			detail.name=name
			detail.custom_minimum_size=Vector2(70,34)
			detail.tooltip_text=words(ru,"Открыть отчёт карты","Open map report")+": "+map_name+" "+caption
			detail.disabled=Sheet.locked(ui)
		else:
			var score_cell:=text(row,caption,20 if final else 17,GOLD if final else INK)
			score_cell.custom_minimum_size.x=68
			score_cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var series_key:=str(match_data.get("series_report_key",""))
	var navigate: Callable=routes.get("go",Callable())
	if ui!=null and final and not series_key.is_empty() and navigate.is_valid():
		var series_name: String="CupWholeSeries_"+series_key.sha256_text().left(16)
		var total:=Sheet.action(ui,card,words(ru,"Статистика серии  ↗","Series statistics  ↗"),navigate.bind(series_key,series_name),GOLD,0,true)
		total.name=series_name
		total.custom_minimum_size.y=34
		total.tooltip_text=total.text
		total.disabled=Sheet.locked(ui)
	if valid==0 and not technical: text(card,words(ru,"Счёт карт не сохранился.","Map scores not retained."),13,MUTED,true)

static func _winner(parent: Control,data: Dictionary,ru: bool,ui=null) -> void:
	var champion:=str(data.get("champion",""))
	var box:=TeamBackdrops.banner(parent,champion,11) if not champion.is_empty() else surface(parent,GOLD.darkened(0.42),Desk.DARK,10)
	box.name="CupChampion"
	text(box,words(ru,"ЧЕМПИОН ТУРНИРА","TOURNAMENT CHAMPION"),14,GOLD)
	var row:=horizontal(box,10)
	if not champion.is_empty():
		var emblem:=Art.view(Art.logo(champion),Vector2(50,50))
		emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(emblem)
	if ui!=null and not champion.is_empty():
		var link: Button=ui._button(ClubNames.club_display_name(champion)+"  ↗",_open_team_from_dialog.bind(ui,champion),false)
		Sheet.dress(link,GOLD,-1,true)
		link.name="CupChampionTeamLink"
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.custom_minimum_size.y=38
		link.add_theme_font_size_override("font_size",19)
		link.tooltip_text=words(ru,"Открыть страницу чемпиона","Open champion profile")+": "+ClubNames.club_display_name(champion)
		TeamBackdrops.button(link,champion)
		row.add_child(link)
	elif not champion.is_empty():
		text(row,ClubNames.club_display_name(champion),24,GOLD,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		text(row,words(ru,"Победитель не сохранён","Winner unavailable"),19,MUTED,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var runner:=str(data.get("runner_up",""))
	if not runner.is_empty():
		Desk.rule(box)
		text(box,words(ru,"ВТОРОЕ МЕСТО","RUNNER-UP"),13,MUTED)
		team(box,runner,INK,25,ui)
	var mvp:=str(data.get("mvp",""))
	if mvp.is_empty(): return
	Desk.rule(box)
	var award:=horizontal(box,8)
	text(award,"MVP",14,GOLD)
	var id:=str(data.get("mvp_id",""))
	if ui!=null and not id.is_empty():
		var player: Button=ui._button(mvp,_open_player_from_dialog.bind(ui,id),false)
		Sheet.dress(player,GOLD,-1)
		player.name="CupMVPProfileLink"
		player.alignment=HORIZONTAL_ALIGNMENT_LEFT
		player.icon=Art.avatar(id)
		player.expand_icon=true
		player.add_theme_constant_override("icon_max_width",28)
		player.tooltip_text=words(ru,"Открыть профиль игрока","Open player profile")+": "+mvp
		award.add_child(player)
	else:
		text(award,mvp,18,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if Sheet.recorded(data.get("rating")): text(award,"%.2f RTG"%float(data["rating"]),17,GOLD)

static func build(parent: Control,data: Dictionary,series: Array,day: int,ru: bool,width: float,ui=null,routes: Dictionary={}) -> void:
	var groups: Array=[]
	var finals: Array=[]
	var finalists: Array=[]
	for entry in series:
		if not entry is Dictionary: continue
		if bool(entry.get("final",false)):
			finals.append(entry)
			for tag in [str(entry.get("a","")),str(entry.get("b",""))]:
				if not tag.is_empty() and not finalists.has(tag): finalists.append(tag)
		else: groups.append(entry)
	var f_done: bool=bool(data.get("finished",false)) or not str(data.get("champion","")).is_empty()
	var start:=int(data.get("start",0))
	var playoff: bool=str(data.get("format","")) in ["PLAYOFF_8","GSL_16"]
	var banner: BoxContainer=HBoxContainer.new() if width>=875.0 and f_done else VBoxContainer.new()
	banner.add_theme_constant_override("separation",8)
	parent.add_child(banner)
	var header:=surface(banner,CYAN.darkened(0.32),Desk.PANEL,13)
	(header.get_parent() as Control).size_flags_stretch_ratio=1.30
	header.name="CupResultHeader"
	text(header,words(ru,"HLTV  /  ВЫПУСК ТУРНИРА","HLTV  /  EVENT EDITION"),13,CYAN)
	text(header,str(data.get("name",words(ru,"Турнир","Tournament"))),30,INK,true)
	var meta:=Sheet.flow(header,9)
	var tier:=str(data.get("tier",""))
	if not tier.is_empty(): text(meta,tier,14,CYAN)
	if int(data.get("edition",0))>0: text(meta,words(ru,"Выпуск %d","Edition %d")%int(data["edition"]),14,MUTED)
	if start>0:
		var model: Dictionary=data.get("playoff",{})
		text(meta,(Playoffs.window(model) if not model.is_empty() else Desk.date(start)) if playoff else Desk.span(start,start+3),14,MUTED)
	elif day>0: text(meta,Desk.date(day),14,MUTED)
	if Sheet.recorded(data.get("prize")) and int(data["prize"])>0:
		text(meta,words(ru,"Призовой фонд","Prize pool")+"  $%d"%int(data["prize"]),14,GOLD)
	# Champion / runner-up / MVP sit above the results, not below the final.
	if f_done: _winner(banner,data,ru,ui)
	if playoff:
		var model: Dictionary=data.get("playoff",{})
		if not model.is_empty() and ui!=null:
			Playoffs.render(ui,parent,model,data.get("slots",[]),-1,_open_team_from_dialog.bind(ui),routes)
		else: text(parent,words(ru,"Сетка этого формата не сохранена в старом отчёте.","The saved report does not include this bracket."),14,MUTED,true)
		return
	var wide:=width>=875.0
	var layout: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	layout.name="CupResultBracket"
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10)
	parent.add_child(layout)
	var group:=column(layout,1.10)
	var stage:=surface(group,LINE,Desk.PANEL,9)
	stage.name="CupGroupAnchor"
	text(stage,words(ru,"01  /  ГРУППОВОЙ ЭТАП","01  /  GROUP STAGE"),18,CYAN)
	text(stage,words(ru,"Таблица и сыгранные матчи BO1","Standings and played BO1 matches"),14,MUTED,true)
	table(group,series,finalists,ru,ui)
	for fixture_data in groups: fixture(group,fixture_data,ru,false,ui,routes)
	if groups.is_empty(): text(group,words(ru,"Сыгранных групповых матчей нет в отчёте.","No group match receipts."),14,MUTED,true)
	var route:=StageLink.new()
	route.vertical=not wide
	route.connected=finalists.size()==2
	layout.add_child(route)
	var final_col:=column(layout,1.0)
	var finals_header:=surface(final_col,GOLD.darkened(0.4),Desk.PANEL,9)
	finals_header.name="CupFinalAnchor"
	text(finals_header,words(ru,"02  /  ФИНАЛ","02  /  GRAND FINAL"),18,GOLD)
	text(finals_header,words(ru,"Серия до двух побед по картам","Best of three maps"),14,MUTED,true)
	for fixture_data in finals: fixture(final_col,fixture_data,ru,true,ui,routes)
	if finals.is_empty():
		var empty:=surface(final_col,LINE,Desk.DARK,8)
		var note:=words(ru,"Подробности финала не сохранились.","Final details not retained.") if f_done else words(ru,"Появится после сыгранной серии.","Appears after the series is played.")
		text(empty,note,14,MUTED,true)

static func _jump(scroll: ScrollContainer,body: VBoxContainer,target: String) -> void:
	var node:=body.find_child(target,true,false) as Control
	if is_instance_valid(node): scroll.ensure_control_visible(node)

static func _restore_dialog(scroll: ScrollContainer,body: VBoxContainer,restore: Dictionary) -> void:
	if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
	await scroll.get_tree().process_frame
	if not is_instance_valid(scroll) or not scroll.is_inside_tree(): return
	var target:=body.find_child(str(restore.get("focus","")),true,false) as Button
	if is_instance_valid(target) and not target.disabled: target.grab_focus()
	scroll.scroll_vertical=int(restore.get("inside",0))

static func open_event(ui, data: Dictionary, series: Array, day: int,routes: Dictionary={},restore: Dictionary={}) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting: return
	var old := ui.get_node_or_null("TournamentResultDialog") as Window
	if is_instance_valid(old): return
	var dialog := AcceptDialog.new()
	dialog.name="TournamentResultDialog"
	dialog.title=str(data.get("name",words(ui.ui_language=="ru","Результаты турнира","Tournament results")))
	dialog.theme=Design.page_theme()
	dialog.ok_button_text=words(ui.ui_language=="ru","Закрыть","Close")
	var viewport: Vector2=ui.get_viewport_rect().size
	var content_width:=maxf(280.0,minf(1150.0,viewport.x-96.0))
	var scroll := ScrollContainer.new()
	scroll.name="TournamentResultScroll"
	scroll.focus_mode=Control.FOCUS_ALL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(content_width,minf(690.0,maxf(200.0,viewport.y-120.0)))
	dialog.add_child(scroll)
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	var nav:=Sheet.flow(body,6)
	nav.name="CupReportNavigation"
	var ru: bool=ui.ui_language=="ru"
	var nav_items: Array=[[words(ru,"К группе","Group"),"CupGroupAnchor"],[words(ru,"К финалу","Final"),"CupFinalAnchor"]]
	if str(data.get("format","")) in ["PLAYOFF_8","GSL_16"]: nav_items=[["К отбору","PlayoffQualification"],["К сетке","Playoff8Bracket"],["К финалу","CupPlayoffAnchor_FINAL"]]
	if not str(data.get("champion","")).is_empty(): nav_items.append([words(ru,"К победителю","Champion"),"CupChampion"])
	for dest in nav_items:
		var jump:=Sheet.action(ui,nav,str(dest[0]),_jump.bind(scroll,body,str(dest[1])),CYAN)
		jump.tooltip_text=jump.text
	build(body,data,series,day,ru,content_width,ui,routes)
	var close:=func():
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	dialog.popup_centered()
	if not restore.is_empty(): _restore_dialog.call_deferred(scroll,body,restore)
