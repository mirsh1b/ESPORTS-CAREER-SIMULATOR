extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
# Historical tournament results. Uses the same club emblems and palette as
# the competition centre. Never runs a match or reads live standings.
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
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
		if aw+bw!=1 or mini(aw,bw)!=0 or maps.size()!=1: return []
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

static func fixture(parent: Control,match_data: Dictionary,ru: bool,final: bool,ui=null) -> void:
	var aw := int(match_data.get("a_maps",0))
	var bw := int(match_data.get("b_maps",0))
	var card := surface(parent,GOLD.darkened(0.35) if final else LINE,Color("#262a2e") if final else Color("#1b2733"),12 if final else 8)
	card.name="CupFinalMatch" if final else "CupGroupMatch"
	if final:
		text(card,words(ru,"РЕЗУЛЬТАТ СЕРИИ","SERIES RESULT"),12,GOLD)
	var scores := horizontal(card,8)
	team(scores,str(match_data.get("a","")),GREEN if aw>bw else INK,36 if final else 26,ui)
	var score := text(scores,"%d : %d"%[aw,bw],29 if final else 22,GOLD if final else INK)
	score.custom_minimum_size.x=76 if final else 60
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	team(scores,str(match_data.get("b","")),GREEN if bw>aw else INK,36 if final else 26,ui)
	var maps: Array=match_data.get("maps",[])
	for i in range(maps.size()):
		var record: Dictionary=maps[i]
		var map_name := str(record.get("map","—"))
		var map_body := surface(card,Color("#394959"),Color("#111b24"),5)
		var row := horizontal(map_body,8)
		var art := Art.view(Art.map_art(map_name),Vector2(78,44) if final else Vector2(58,33))
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.clip_contents=true
		row.add_child(art)
		var details := column(row)
		details.add_theme_constant_override("separation",1)
		text(details,words(ru,"КАРТА %02d","MAP %02d")%[i+1],10,MUTED)
		var map_title := text(details,map_name.to_upper(),15,INK)
		map_title.clip_text=true
		map_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		map_title.tooltip_text=map_name
		map_title.mouse_filter=Control.MOUSE_FILTER_PASS
		var a := int(record.get("a",0))
		var b := int(record.get("b",0))
		var score_cell := text(row,"%d : %d"%[a,b],20 if final else 17,INK)
		score_cell.custom_minimum_size.x=65
		score_cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var result := text(map_body,words(ru,"КАРТУ ВЗЯЛА: ","MAP WINNER: ")+ClubNames.club_display_name(str(match_data.get("a","") if a>b else match_data.get("b",""))) if a!=b else words(ru,"НИЧЬЯ","DRAW"),11,GREEN if a!=b else MUTED,true)
		result.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if maps.is_empty(): text(card,words(ru,"Счёт карт не сохранился.","Map scores not retained."),12,MUTED,true)

static func build(parent: Control,data: Dictionary,series: Array,day: int,ru: bool,width: float,ui=null) -> void:
	var header := surface(parent,GOLD.darkened(0.25),Color("#1c3248"),16)
	header.name="CupResultHeader"
	text(header,words(ru,"ТУРНИР  /  ИТОГИ","TOURNAMENT  /  RESULTS"),12,GOLD)
	text(header,str(data.get("name",words(ru,"Турнир","Tournament"))),27,INK,true)
	var meta := str(data.get("tier",""))
	if int(data.get("edition",0))>0: meta+="  ·  #"+str(data["edition"])
	if day>0: meta+="  ·  "+preload("res://scripts/career_calendar.gd").date_text(day)
	text(header,meta,13,MUTED,true)
	var group_matches: Array=[]
	var finals: Array=[]
	var finalists: Array=[]
	for entry in series:
		if not entry is Dictionary: continue
		if bool(entry.get("final",false)):
			finals.append(entry)
			for tag in [str(entry.get("a","")),str(entry.get("b",""))]:
				if not tag.is_empty() and not finalists.has(tag): finalists.append(tag)
		else: group_matches.append(entry)
	var wide := width>=880.0
	var layout: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	layout.name="CupResultBracket"
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",12)
	parent.add_child(layout)
	var group := column(layout,1.15)
	text(group,words(ru,"01  /  ГРУППА · BO1","01  /  GROUP · BO1"),17,CYAN)
	table(group,series,finalists,ru,ui)
	for match_data in group_matches: fixture(group,match_data,ru,false,ui)
	if group_matches.is_empty(): text(group,words(ru,"Результаты групповых матчей недоступны.","Group fixtures unavailable."),13,MUTED,true)
	var route := StageLink.new()
	route.vertical=not wide
	route.connected=finalists.size()==2
	layout.add_child(route)
	var final_col := column(layout,1.0)
	text(final_col,words(ru,"02  /  ФИНАЛ · BO3","02  /  FINAL · BO3"),17,GOLD)
	for match_data in finals: fixture(final_col,match_data,ru,true,ui)
	if finals.is_empty(): text(final_col,words(ru,"Подробности финала не сохранились.","Final details not retained."),13,MUTED,true)
	var down := text(final_col,"↓",20,GOLD)
	down.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var champion := str(data.get("champion",""))
	var winner := TeamBackdrops.banner(final_col,champion,16) if not champion.is_empty() else surface(final_col,GOLD,Color("#302c25"),16)
	winner.name="CupChampion"
	var crown := text(winner,words(ru,"★  ЧЕМПИОН ТУРНИРА","★  TOURNAMENT CHAMPION"),15,GOLD)
	crown.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if not champion.is_empty():
		var emblem := Art.view(Art.logo(champion),Vector2(86,86))
		emblem.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		winner.add_child(emblem)
	if ui!=null and not champion.is_empty():
		var champion_link: Button=ui._button(ClubNames.club_display_name(champion),_open_team_from_dialog.bind(ui,champion),false)
		champion_link.name="CupChampionTeamLink"
		champion_link.custom_minimum_size.y=44
		champion_link.add_theme_font_size_override("font_size",26)
		champion_link.add_theme_color_override("font_color",GOLD)
		champion_link.tooltip_text="Открыть страницу чемпиона"
		TeamBackdrops.button(champion_link,champion)
		winner.add_child(champion_link)
	else:
		var champion_title:=text(winner,ClubNames.club_display_name(champion),32,GOLD,true)
		champion_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var runner := str(data.get("runner_up",""))
	if not runner.is_empty():
		Design.separator(winner)
		text(winner,words(ru,"2 МЕСТО","RUNNER-UP"),12,MUTED)
		team(winner,runner,INK,30,ui)
	var mvp := str(data.get("mvp",""))
	if not mvp.is_empty():
		var award := surface(final_col,LINE,Color("#1e2935"),10)
		text(award,"MVP",12,GOLD)
		var mvp_id:=str(data.get("mvp_id",""))
		if ui!=null and not mvp_id.is_empty():
			var mvp_link: Button=ui._button(mvp,_open_player_from_dialog.bind(ui,mvp_id),false)
			mvp_link.name="CupMVPProfileLink"
			mvp_link.icon=Art.avatar(mvp_id)
			mvp_link.expand_icon=true
			mvp_link.add_theme_constant_override("icon_max_width",28)
			mvp_link.tooltip_text="Открыть профиль игрока"
			award.add_child(mvp_link)
		else:
			text(award,mvp,21,INK,true)
		if data.has("rating"): text(award,"%.2f RTG"%float(data["rating"]),17,GOLD)

static func open_event(ui, data: Dictionary, series: Array, day: int) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting: return
	var old := ui.get_node_or_null("TournamentResultDialog") as Window
	if is_instance_valid(old): return
	var dialog := AcceptDialog.new()
	dialog.name="TournamentResultDialog"
	dialog.title=words(ui.ui_language=="ru","Результаты турнира","Tournament results")
	dialog.theme=Design.page_theme()
	dialog.ok_button_text=words(ui.ui_language=="ru","Закрыть","Close")
	var viewport: Vector2=ui.get_viewport_rect().size
	var content_width:=maxf(280.0,minf(1120.0,viewport.x-96.0))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2(content_width,minf(660.0,maxf(200.0,viewport.y-120.0)))
	dialog.add_child(scroll)
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	build(body,data,series,day,ui.ui_language=="ru",content_width,ui)
	var close:=func():
		dialog.hide()
		dialog.queue_free()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	ui.add_child(dialog)
	dialog.popup_centered()
