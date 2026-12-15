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
const CELLS:=[["Карт",49],["K / D / A",116],["HS%",58],["ADR",70],["KAST",73],["RTG",66]]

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
	button.name="HLTVSeriesMap_"+str(id)
	button.set_meta("map_serial",id)

static func build_report(ui,parent:Control,entry:Dictionary,records:Array,send:Callable,can_open_event:bool)->void:
	var top:=Sheet.card(parent,15)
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
	Sheet.title(top,"Статистика серии","cup","BO%d  /  %s"%[entry.length,Meta.Calendar.date_text(int(entry.day))])
	var teams:=_flow(top)
	_club(teams,str(entry.a),send)
	Sheet.text(teams,"%d : %d"%[int(entry.a_maps),int(entry.b_maps)],27,K.WHITE,true,81,K.MID)
	_club(teams,str(entry.b),send)
	var links:=_flow(top)
	if not can_open_event or str(entry.cup_key).is_empty():
		Sheet.text(links,str(entry.event),16,K.MUTED)
	else:
		var b:=Sheet.button(links,"%s  ↗"%entry.event,send.bind("group",{"key":"event","name":entry.event,"cup_key":entry.cup_key}),"Перейти к этому розыгрышу",16)
		b.name="HLTVSeriesCupLink"
	var format:="Финал" if entry.final else "Официальная встреча"
	Sheet.text(links,"%s · %s · Победитель: %s"%[format,Meta.tier(entry),Names.club_display_name(str(entry.winner))],16,K.MUTED)
	if not entry.games.is_empty():
		var tiles:=_flow(top)
		for tile in entry.games:_map(tiles,tile,send)
	if records.is_empty():
		var expected:=int(entry.a_maps)+int(entry.b_maps)
		_body(top,"Сохранилось протоколов: %d из %d. Общая таблица не показывается, пока нет всех карт серии."%[int(entry.present),expected])
		return
	var width:=UI.workspace_size(ui).x-128.0
	_body(top,"%d карт · %d раундов. ADR и KAST по сыгранным раундам каждого игрока, RTG — среднее по его картам."%[records.size(),rounds])
	var columns:=Sheet.row(parent,10,width>=1520)
	for tag in [str(entry.a),str(entry.b)]:
		_team_table(columns,records,tag,send,width<800)

static func _team_table(parent:Control,records:Array,tag:String,send:Callable,compact:bool)->void:
	var panel:=Sheet.card(parent,13)
	panel.name="HLTVSeriesTeam_"+tag
	_club(panel,tag,send)
	var header:=Sheet.row(panel,7)
	Sheet.text(header,"Игрок",15,K.SKY,true,-1)
	for col in CELLS:
		if not compact:Sheet.text(header,col[0],14,K.MUTED,true,col[1],K.MID)
	var all:=Stats.rankings(records,1,"","rating",tag)
	var extra:=Index.optional_counts(records,tag)
	for p in all:
		Sheet.rule(panel)
		var row:=Sheet.row(panel,7)
		var profile:=Sheet.button(row,str(p.name),send.bind("player",{"id":p.id,"name":p.name}),"Профиль HLTV: "+str(p.name),16)
		profile.name="HLTVSeriesPlayer_"+str(p.id)
		profile.clip_text=true
		profile.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		profile.alignment=HORIZONTAL_ALIGNMENT_LEFT
		profile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		profile.set_meta("series_stat",{"kills":p.kills,"rounds":p.rounds,"deaths":p.deaths,"assists":p.assists,"adr":p.adr,"kast":p.kast})
		var kda:="%d / %d / %d"%[p.kills,p.deaths,p.assists]
		var values:=[str(p.maps),kda,"%.1f%%"%p.hs_pct,"%.1f"%p.adr,"%.1f%%"%p.kast,"%.2f"%p.rating]
		if compact:
			_body(panel,"%s K/D/A  ·  %s ADR  ·  %s KAST  ·  %s HS  ·  %s RTG  ·  Карт: %s"%[kda,values[3],values[4],values[2],values[5],values[0]])
		else:
			for i in values.size():
				Sheet.text(row,values[i],15,Sheet.rating_ink(p.rating) if i==5 else K.INK,i==5,CELLS[i][1],K.MID)
		var counts:Dictionary=extra.get(p.id,{})
		_body(panel,"Дуэли %s:%s    ·    2+ %s    ·    Клатчи %s    ·    Флеш-ассисты %s"%
			[_count(counts,Stats.OPENING_WINS),_count(counts,Stats.OPENING_LOSSES),_count(counts,Stats.MULTI),
				_count(counts,Stats.CLUTCH_WINS),_count(counts,Stats.FLASH_ASSISTS)])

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
