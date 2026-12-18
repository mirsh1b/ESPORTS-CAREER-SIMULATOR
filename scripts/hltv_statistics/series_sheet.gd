extends RefCounted

## Native report and team archive. Both route by a confirmed series key; each
## map button still uses its own exact official protocol serial.
const Sheet=preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Index=preload("res://scripts/hltv_statistics/series_index.gd")
const UI=preload("res://scripts/interface_ui.gd")
const PER_PAGE:=10
const CELLS:=[
	["Карт",40,34,"Сыгранные карты"],
	["K / D / A",85,74,"Убийства / смерти / ассисты"],
	["HS%",56,45,"Доля убийств в голову"],
	["ADR",52,43,"Урон за раунд"],
	["KAST",61,51,"Доля раундов с убийством, ассистом, выживанием или разменом"],
	["RTG",54,44,"Средний рейтинг по картам игрока"],
]

static func _flow(parent:Control)->HFlowContainer:
	var flow:=HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",8)
	flow.add_theme_constant_override("v_separation",6)
	parent.add_child(flow)
	return flow

static func _body(parent:Control,value:String)->void:
	var label:=Sheet.text(parent,value,16,K.MUTED,false,-1)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING

static func _club(parent:Control,tag:String,send:Callable)->Button:
	var title:=Names.club_display_name(tag)
	var b:=Sheet.button(parent,title,send.bind("group",{"key":"team","name":tag}),"История команды "+title)
	b.icon=Art.logo(tag)
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",28)
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

static func _map(parent:Control,map:Dictionary,send:Callable,reverse:bool=false)->void:
	var title:=str(map.map).capitalize()
	var score:="%d:%d"%[map.b if reverse else map.a,map.a if reverse else map.b] if map.has("a") and map.has("b") else str(map.get("score",""))
	var id:=int(map.get("id",-1))
	if id<=0:
		Sheet.text(parent,"%s  %s  ·  Без протокола"%[title,score],15,K.MUTED,true)
		return
	var button:=Sheet.button(parent,"%s  %s  ↗"%[title,score],send.bind("match",{"id":id,"focus":"HLTVSeriesMap_"+str(id)}),"Открыть карту %s (%s)"%[title,score],16)
	button.icon=Art.map_art(str(map.map))
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",64)
	button.custom_minimum_size=Vector2(238,53)
	button.name="HLTVSeriesMap_"+str(id)
	button.set_meta("map_serial",id)

static func _plate(parent:Control,color:Color,edge:Color,padding:int,gap:int)->VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var frame:=K.skin(color,edge,7)
	frame.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",frame)
	parent.add_child(panel)
	return Sheet.row(panel,gap,false) as VBoxContainer

static func _team_side(parent:Control,tag:String,won:bool,send:Callable,narrow:bool)->void:
	var stack:=Sheet.row(parent,6,false)
	stack.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var size:=Vector2(43,43) if narrow else Vector2(62,62)
	var crest:=Art.view(Art.logo(tag),size)
	crest.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	stack.add_child(crest)
	var name:=Names.club_display_name(tag)
	var b:=Sheet.button(stack,name,send.bind("group",{"key":"team","name":tag}),"Статистика команды: "+name,16 if narrow else 18)
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size.y=30
	b.add_theme_color_override("font_color",K.WHITE if won else K.INK)
	if won:
		Sheet.text(stack,"ПОБЕДА",12,K.GREEN,true,-1,K.MID)
	else:
		# Equal heights keep crests and club buttons aligned across the score.
		Sheet.text(stack," ",12,K.MUTED,false,-1,K.MID)

static func _hero(parent:Control,entry:Dictionary,send:Callable,can_open_event:bool,narrow:bool)->void:
	var maps:Array=entry.get("games",[])
	var hero:=preload("res://scripts/hltv_design.gd").hero_body(parent,str(maps.front().get("map","Nuke")) if not maps.is_empty() else "Nuke",16)
	hero.add_theme_constant_override("separation",8)
	var event:=str(entry.event)
	var context:="%s · %s · %s"%[Meta.tier(entry),Meta.Calendar.date_text(int(entry.day)),
		"Финал" if entry.final else "Официальная встреча"]
	Sheet.text(hero,context,13,K.MUTED,true,-1,K.MID).tooltip_text=context
	if can_open_event and not str(entry.cup_key).is_empty():
		var event_link:=Sheet.button(hero,event+"  ↗",send.bind("group",{"key":"event","name":event,"cup_key":entry.cup_key}),"Открыть розыгрыш: "+event,16)
		event_link.name="HLTVSeriesCupLink"
		event_link.clip_text=true
		event_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		event_link.custom_minimum_size.y=31
	else:
		Sheet.text(hero,event,16,K.WHITE,true,-1,K.MID)
	var row:=Sheet.row(hero,8)
	var a:=str(entry.a)
	var b:=str(entry.b)
	var winner:=str(entry.winner)
	_team_side(row,a,a==winner,send,narrow)
	var score:=VBoxContainer.new()
	score.custom_minimum_size.x=96.0 if narrow else 144.0
	score.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	score.add_theme_constant_override("separation",1)
	row.add_child(score)
	var result:=Sheet.row(score,2)
	Sheet.text(result,str(entry.a_maps),34 if narrow else 56,K.GREEN if winner==a else K.WHITE,true,-1,K.MID)
	Sheet.text(result,":",22,K.MUTED,true)
	Sheet.text(result,str(entry.b_maps),34 if narrow else 56,K.GREEN if winner==b else K.WHITE,true,-1,K.MID)
	Sheet.text(score,"BO%d · ЗАВЕРШЕНА"%entry.length,12,K.MUTED,true,-1,K.MID)
	_team_side(row,b,b==winner,send,narrow)

static func _tab(parent:Control,title:String,tip:String,action:Callable,selected:bool,available:bool=true)->Button:
	var b:=Sheet.button(parent,title,action,tip,14)
	b.custom_minimum_size=Vector2(132,49)
	b.disabled=selected or not available
	b.add_theme_color_override("font_disabled_color",K.WHITE if selected else K.MUTED)
	var disabled_style:=K.skin(K.SELECTED if selected else K.BG,K.SKY if selected else K.LINE,7)
	disabled_style.set_content_margin_all(7)
	b.add_theme_stylebox_override("disabled",disabled_style)
	b.set_meta("selected",selected)
	return b

static func build_tabs(parent:Control,entry:Dictionary,send:Callable,current:int=0)->void:
	var rail:=_flow(parent)
	rail.name="HLTVSeriesMapTabs"
	var aggregate:=_tab(rail,"Вся серия\nBO%d"%entry.length,"Суммарная статистика серии",send.bind("cup_back",{}),current==0)
	aggregate.name="HLTVSeriesAll"
	for i in entry.games.size():
		var game:Dictionary=entry.games[i]
		var id:=int(game.get("id",-1))
		var a:=int(game.a)
		var b:=int(game.b)
		var winner:=str(entry.a if a>b else entry.b) if a!=b else ""
		var title:="%d. %s"%[i+1,str(game.map).capitalize()]
		var score:="%d : %d"%[a,b]
		var info:="%s · %s"%[title,score]
		var winner_name:=Names.club_display_name(winner) if not winner.is_empty() else ""
		if not winner_name.is_empty():info+=" · Победа: "+winner_name
		if id<=0:info+=" · Протокол недоступен"
		var focus:="HLTVSeriesMap_"+str(id)
		var winner_short:=winner_name.left(15)+"…" if winner_name.length()>16 else winner_name
		var caption:=(score+"  ·  "+winner_short) if id>0 and not winner_short.is_empty() else score
		var link:=_tab(rail,title+"\n"+(caption if id>0 else score+"  ·  Нет отчёта"),info,
			send.bind("match",{"id":id,"focus":focus,"series_peer":current>0}),current>0 and current==id,id>0)
		link.name=focus if id>0 else "HLTVSeriesMissing_"+str(i+1)
		link.set_meta("map_serial",id)
		link.set_meta("map_winner",winner)

static func build_report(ui,parent:Control,entry:Dictionary,records:Array,send:Callable,can_open_event:bool)->void:
	var top:=_plate(parent,K.CARD,K.LINE,14,9)
	top.name="HLTVSeriesReport"
	if entry.is_empty():
		Sheet.title(top,"Отчёт серии недоступен","info")
		_body(top,"Запись больше не хранится в архиве или не удалось надёжно определить встречу.")
		return
	top.set_meta("series_key",entry.key)
	top.set_meta("map_serials",records.map(func(m:Dictionary):return int(m.id)))
	var rounds:=0
	for m:Dictionary in records:rounds+=int(m.rounds)
	top.set_meta("series_rounds",rounds)
	Sheet.title(top,"Статистика серии","cup")
	var width:=UI.workspace_size(ui).x-48.0
	_hero(top,entry,send,can_open_event,width<590.0)
	build_tabs(top,entry,send)
	if records.is_empty():
		var expected:=int(entry.a_maps)+int(entry.b_maps)
		_body(top,"Сохранилось протоколов: %d из %d. Общая таблица не показывается, пока нет всех карт серии."%[int(entry.present),expected])
		return
	_body(top,"Карт: %d  ·  Раундов: %d. ADR и KAST по сыгранным раундам каждого игрока, RTG — среднее по его картам."%[records.size(),rounds])
	var columns:=Sheet.row(parent,10,width>=1140.0)
	for tag in [str(entry.a),str(entry.b)]:
		_team_table(columns,records,tag,tag==str(entry.winner),send,width<550.0)

static func _stat_cells(row:Control,values:Array,compact:bool,rating:float=-1.0)->void:
	for i in CELLS.size():
		var col:Array=CELLS[i]
		var hue:=K.MUTED if rating<0.0 else (Sheet.rating_ink(rating) if i==5 else K.INK)
		var cell:=Sheet.text(row,str(col[0]) if values.is_empty() else str(values[i]),13 if values.is_empty() else 14,hue,
			values.is_empty() or i==5,int(col[2] if compact else col[1]),K.MID)
		cell.tooltip_text=str(col[3])
		cell.mouse_filter=Control.MOUSE_FILTER_PASS

static func _team_table(parent:Control,records:Array,tag:String,won:bool,send:Callable,compact:bool)->void:
	var panel:=_plate(parent,K.CARD,K.LINE,9,4)
	panel.name="HLTVSeriesTeam_"+tag
	var title:=Sheet.row(panel,8)
	title.custom_minimum_size.y=34
	var club_link:=_club(title,tag,send)
	club_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	club_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	club_link.custom_minimum_size.y=32
	if won:Sheet.text(title,"ПОБЕДА",12,K.GREEN,true,74,K.MID)
	var header:=Sheet.row(panel,3)
	header.custom_minimum_size.y=23
	if not compact:Sheet.text(header,"  Игрок",13,K.MUTED,true,-1)
	_stat_cells(header,[],compact)
	var all:=Stats.rankings(records,1,"","rating",tag)
	var extra:=Index.optional_counts(records,tag)
	for i in all.size():
		var p:Dictionary=all[i]
		var line:=_plate(panel,K.BG if i%2==0 else K.HIGH,K.CLEAR,4,0)
		var row:=Sheet.row(line,3)
		var profile:=Sheet.button(row,str(p.name),send.bind("player",{"id":p.id,"name":p.name}),"Профиль HLTV: "+str(p.name),15)
		profile.name="HLTVSeriesPlayer_"+str(p.id)
		profile.clip_text=true
		profile.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		profile.alignment=HORIZONTAL_ALIGNMENT_LEFT
		profile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		profile.custom_minimum_size.y=29
		profile.set_meta("series_stat",{"kills":p.kills,"rounds":p.rounds,"deaths":p.deaths,"assists":p.assists,"adr":p.adr,"kast":p.kast})
		var kda:="%d / %d / %d"%[p.kills,p.deaths,p.assists]
		var values:=[str(p.maps),kda,"%.1f%%"%p.hs_pct if int(p.kills)>0 else "—","%.1f"%p.adr,"%.1f%%"%p.kast,"%.2f"%p.rating]
		_stat_cells(Sheet.row(line,3) if compact else row,values,compact,float(p.rating))
		var counts:Dictionary=extra.get(p.id,{})
		var extra_line:=Sheet.text(line,"Дуэли %s:%s  ·  2+ %s  ·  Клатчи %s  ·  Флеш-ассисты %s"%
			[_count(counts,Stats.OPENING_WINS),_count(counts,Stats.OPENING_LOSSES),_count(counts,Stats.MULTI),
				_count(counts,Stats.CLUTCH_WINS),_count(counts,Stats.FLASH_ASSISTS)],13,K.MUTED,false,-1)
		extra_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		extra_line.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		extra_line.custom_minimum_size.y=21

static func _count(counts:Dictionary,key:int)->String:
	var value:Variant=counts.get(key)
	return "—" if value==null else str(int(value))

static func _picker(parent:Control,caption:String,key:String,values:Array,labels:Array,current:Variant,send:Callable)->void:
	var group:=Sheet.row(parent,3,false)
	Sheet.text(group,caption,14,K.MUTED,true)
	var field:=OptionButton.new()
	field.name="HLTVMeetingsFilter_"+key
	field.accessibility_name=caption
	field.custom_minimum_size=Vector2(166,38)
	field.add_theme_font_size_override("font_size",16)
	for label in labels:field.add_item(str(label))
	field.select(maxi(0,values.find(current)))
	field.item_selected.connect(func(i:int):
		if i>=0 and i<values.size():send.call("filter",{"key":key,"value":values[i]}))
	group.add_child(field)

static func build_history(parent:Control,tag:String,matches:Array,day:int,opts:Dictionary,send:Callable)->void:
	var card:=Sheet.card(parent,16)
	card.name="HLTVClubAllMeetings"
	Sheet.title(card,"Все встречи · "+Names.club_display_name(tag),"calendar","Серии, не карты")
	var filters:=_flow(card)
	var tier:=str(opts.get("meetings_tier",""))
	var days:=int(opts.get("meetings_days",0))
	_picker(filters,"Тир","meetings_tier",["","T1","T2","T3"],["Все уровни","T1","T2","T3"],tier,send)
	_picker(filters,"Период","meetings_days",[0,30,90,365],["За всё время","30 дней","90 дней","365 дней"],days,send)
	var rows:Array=[]
	for row:Dictionary in matches:
		if not tier.is_empty() and row.tier!=tier:continue
		if days>0 and int(row.day)<day-days+1:continue
		rows.append(row)
	_body(card,"Показано %d из %d подтверждённых встреч. Некоторые старые карты могли не сохраниться."%[rows.size(),matches.size()])
	var pages:=maxi(1,ceili(float(rows.size())/PER_PAGE))
	var page:=clampi(int(opts.page),0,pages-1)
	opts.page=page
	if rows.is_empty():
		_body(card,"У клуба пока нет сохранённых официальных серий." if matches.is_empty() else "Нет встреч по выбранным фильтрам.")
		return
	for entry:Dictionary in rows.slice(page*PER_PAGE,(page+1)*PER_PAGE):
		var tile:=Sheet.card(card,9)
		var title:=_flow(tile)
		Sheet.text(title,"%s  ·  %s  ·  %s"%[Meta.Calendar.date_text(int(entry.day)),Meta.tier(entry),entry.event],16,K.MUTED)
		_club(title,str(entry.opponent),send)
		Sheet.text(title,"%s  ·  %s"%[entry.score,"Победа" if entry.won else "Поражение"],16,K.GREEN if entry.won else K.RED,true)
		var line:=_flow(tile)
		var focus:="HLTVArchiveSeries_"+str(entry.id if int(entry.id)>0 else abs(hash(str(entry.key))))
		var link:=Sheet.button(line,"Статистика серии  ↗",send.bind("series",{"key":entry.key,"focus":focus}),"Открыть отчёт всей серии",16)
		link.name=focus
		link.set_meta("series_key",entry.key)
		for m in entry.games:_map(line,m,send)
	if pages>1:
		var nav:=_flow(card)
		Sheet.button(nav,"‹   Назад",send.bind("page",{"delta":-1}),"Предыдущая страница встреч",16).disabled=page==0
		Sheet.text(nav,"%d / %d"%[page+1,pages],16,K.MUTED,true)
		Sheet.button(nav,"Дальше   ›",send.bind("page",{"delta":1}),"Следующая страница встреч",16).disabled=page>=pages-1
