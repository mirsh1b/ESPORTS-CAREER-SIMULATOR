extends Control
## BO1 round robin → real standings → seeded BO3 final. All links reuse
## official map IDs and the same return stack as the rest of the portal.
const K=preload("res://scripts/hltv_teams/kit.gd")
const Index=preload("res://scripts/hltv_statistics/cup_index.gd")
const Series=preload("res://scripts/hltv_statistics/series_index.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const STEP:=54.0
const TOP:=43.0
var item:Dictionary
var options:Array
var stages:Dictionary
var send:Callable

func setup(selected:Dictionary,editions:Array,callback:Callable)->void:
	item=selected
	options=editions
	send=callback
	stages=Index.stages(item.cup)
	custom_minimum_size=Vector2(1690,92 if stages.is_empty() else 266)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resized.connect(_render)
	_render()

func _render()->void:
	if size.x<1690:return
	K.wipe(self)
	var w:=floorf(size.x)
	var back:=K.btn(self,"Назад",0,3,111,38,send.bind("cup_back",{}),K.DARK,K.LINE)
	back.name="HLTVBack"
	back.accessibility_name="Назад"
	K.icon(back,"prev",12,10,18,K.SKY)
	K.txt(back,"Назад",34,0,66,38,16,K.INK,true,K.MID)
	Meta.badge(self,item,127,8)
	K.txt(self,Index.title(item),206,0,w*0.32,45,24,K.WHITE,true)
	var details:="Карты: %d   ·   Игроки: %d"%[item.maps,item.players.size()]
	if not item.cup.is_empty():
		details=Calendar.date_text(int(item.cup.start))+"    /    "+details
	K.txt(self,details,220+w*0.32,0,w*0.30,45,16,K.MUTED)
	if options.size()>1 or item.cup_key==Index.ALL:_picker(w)
	if stages.is_empty():
		_fallback(w)
		return
	var left:=floorf(w*0.385)
	var center:=floorf(w*0.251)
	var offset:=left+30
	var right:=offset+center+38
	var group:=K.block(self,0,51,left,214,K.CARD,K.LINE,10)
	group.name="HLTVCupGroup"
	K.txt(group,"Групповой этап",16,1,206,40,19,K.WHITE,true)
	K.txt(group,"3 тура   /   BO1",left-216,1,199,40,15,K.SKY,true,K.END)
	var table:=K.block(self,offset,51,center,214,K.CARD,K.LINE,10)
	table.name="HLTVCupStandings"
	table.mouse_filter=Control.MOUSE_FILTER_PASS
	table.tooltip_text="Победы и поражения в группе. При равенстве побед выше команда с лучшей разницей раундов, затем по тегу."
	K.txt(table,"Таблица",14,1,112,40,18,K.WHITE,true)
	K.txt(table,"Топ-2 в финал",127,1,center-274,40,14,K.SKY)
	K.txt(table,"В – П",center-147,1,78,40,14,K.MUTED,true,K.MID)
	K.txt(table,"+/−",center-68,1,56,40,14,K.MUTED,true,K.MID)
	K.icon(self,"arrow",left+3,163,24,K.SKY)
	var final:=K.block(self,right,51,w-right,214,K.CARD,K.LINE,10)
	final.name="HLTVCupFinal"
	for i in range(3):
		_group_row(group,left,i)
		_standing(table,center,i)
		if i<2:
			var ink:=K.SKY if stages.qualified.size()==2 else K.DIM
			var y:=51+TOP+i*STEP+25
			K.block(self,offset+center,y,27,2,ink)
			K.icon(self,"chev",offset+center+18,y-9,20,ink)
	_final(final,w-right)

func _picker(w:float)->void:
	var picker:=OptionButton.new()
	picker.name="HLTVCupEdition"
	picker.accessibility_name="Выбрать розыгрыш"
	picker.fit_to_longest_item=false
	picker.clip_text=true
	picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	picker.add_theme_font_override("font",K.BOLD)
	picker.add_theme_font_size_override("font_size",16)
	picker.add_theme_color_override("font_color",K.INK)
	picker.get_popup().add_theme_font_override("font",K.REG)
	picker.get_popup().add_theme_font_size_override("font_size",16)
	picker.get_popup().add_theme_constant_override("v_separation",10)
	picker.get_popup().add_theme_stylebox_override("panel",K.skin(K.CARD,K.LINE,8))
	picker.get_popup().add_theme_stylebox_override("hover",K.skin(K.SELECTED,K.CLEAR,5))
	for state in ["normal","focus","hover","pressed"]:
		var shape:=K.skin(K.HIGH,K.LINE if state=="normal" else K.SKY,7)
		shape.set_content_margin_all(8)
		picker.add_theme_stylebox_override(state,shape)
	var chosen:=0
	if options.any(func(row:Dictionary)->bool:return not row.records.is_empty()):
		picker.add_item("Все розыгрыши   ·   карты")
		picker.set_item_metadata(0,Index.ALL)
	for row in options:
		var caption:="Карты без сохранённой сетки"
		if not row.cup.is_empty():caption="Розыгрыш #%d   /   %s"%[row.cup.edition,Calendar.date_text(int(row.cup.start))]
		picker.add_item(caption)
		picker.set_item_metadata(picker.item_count-1,row.cup_key)
		if row.cup_key==item.cup_key:chosen=picker.item_count-1
	picker.select(chosen)
	picker.tooltip_text=picker.get_item_text(chosen)
	picker.item_selected.connect(func(index:int):send.call("cup_edition",{"cup_key":picker.get_item_metadata(index)}))
	add_child(picker)
	K.place(picker,w-338,3,338,38)

func _fallback(w:float)->void:
	var line:=K.block(self,0,49,w,42,K.CARD,K.LINE,8)
	K.icon(line,"info",14,11,20,K.MUTED)
	var hint:="Для этих карт не сохранилась полная сетка. Доступны протоколы и статистика."
	if item.name=="Regular club fixture":hint="Регулярные матчи клубов. Турнирной сетки и общего победителя нет."
	elif item.name=="OFFICIAL":hint="Официальные карты без привязки к конкретному розыгрышу."
	elif item.cup_key==Index.ALL:hint="Общая статистика по картам. Выбери отдельный розыгрыш, чтобы открыть его сетку."
	elif not item.cup.is_empty() and item.cup.blocked:hint="Не все серии подтверждены. Ниже только сохранённые результаты."
	K.txt(line,hint,46,0,w-480,42,16,K.MUTED)
	var champion:=Index.champion(item)
	if not champion.is_empty():
		K.txt(line,"Победитель",w-408,0,121,42,16,K.GOLD,true)
		_club(line,champion,w-278,2,263,38,K.GOLD)

func _club(parent:Control,tag:String,x:float,y:float,w:float,h:float,ink:Color,right:bool=false)->void:
	var label:=Names.club_display_name(tag)
	var link:=K.hit(parent,"История команды "+label,x,y,w,h,send.bind("group",{"key":"team","name":tag}))
	link.accessibility_name=link.tooltip_text
	var side:=minf(31,h-6)
	K.pic(link,Art.logo(tag),w-side-4 if right else 4,(h-side)*0.5,side,side)
	K.txt(link,label,5 if right else side+13,0,w-side-18,h,17,ink,true,K.END if right else K.START)

func _map_link(parent:Control,series:Dictionary,tile:Dictionary,x:float,y:float,w:float,h:float,reverse:bool=false,small:bool=false)->void:
	var label:=str(tile.get("map","")).capitalize()
	if tile.has("a") and tile.has("b"):label+="  %d:%d"%[tile.b if reverse else tile.a,tile.a if reverse else tile.b]
	var id:=Index.report_id(item.records,series,tile)
	if id<0:
		K.txt(parent,label,x,y,w,h,14 if small else 16,K.MUTED,true,K.MID)
		return
	var link:=K.btn(parent,"Протокол: "+label,x,y,w,h,send.bind("match",{"id":id,"focus":"HLTVCupMap_"+str(id)}),K.CLEAR if small else K.HIGH,K.CLEAR if small else K.LINE,6,K.SELECTED)
	link.name="HLTVCupMap_"+str(id)
	link.accessibility_name=link.tooltip_text
	K.txt(link,label,0,0,w-16,h,14 if small else 16,K.SKY,true,K.MID)
	K.icon(link,"open",w-18,(h-15)*0.5,15,K.SKY)

func _group_row(parent:Control,w:float,i:int)->void:
	var series:Dictionary=stages.group[i]
	var y:=TOP+i*STEP
	var bar:=K.block(parent,8,y,w-16,STEP-3,K.DARK,K.CLEAR,7)
	var mid:=floorf((w+48)*0.5)
	var stamp:=Calendar.date_text(int(series.day)).left(5)
	K.txt(bar,stamp,4,0,57,51,14,K.MUTED,true,K.MID)
	var winner:=str(series.get("winner",""))
	_club(bar,str(series.a),61,3,mid-138,45,K.GREEN if winner==series.a else K.INK,true)
	_club(bar,str(series.b),mid+77,3,w-mid-97,45,K.GREEN if winner==series.b else K.INK)
	if series.has("scheduled"):
		K.txt(bar,"По расписанию",mid-77,0,154,51,15,K.DIM,false,K.MID)
		return
	if series.forfeit:
		var decision:="Не сыграно"
		if not winner.is_empty():decision="← Тех. победа" if winner==series.a else "Тех. победа →"
		K.txt(bar,decision,mid-77,0,154,51,15,K.GOLD,true,K.MID)
		return
	var score:="Идёт матч" if series.live else "—"
	if not series.live and int(series.a_maps)>=0 and int(series.b_maps)>=0:score="%d : %d"%[series.a_maps,series.b_maps]
	var has_map:bool=not series.maps.is_empty() and series.maps[0] is Dictionary
	K.txt(bar,score,mid-75,0,150,26 if has_map else 51,18,K.WHITE,true,K.MID)
	if has_map:_map_link(bar,series,series.maps[0],mid-77,25,154,25,false,true)

func _standing(parent:Control,w:float,i:int)->void:
	var tag:=str(stages.order[i])
	var record:Dictionary=item.cup.table[tag]
	var through:bool=tag in stages.qualified
	var y:=TOP+i*STEP
	var line:=K.block(parent,8,y,w-16,STEP-3,K.SELECTED if through else K.DARK,K.CLEAR,7)
	K.txt(line,str(i+1),1,0,32,51,16,K.SKY if through else K.MUTED,true,K.MID)
	_club(line,tag,33,3,w-190,45,K.WHITE if through else K.INK)
	K.txt(line,"%d – %d"%[record.wins,record.losses],w-155,0,78,51,16,K.INK,true,K.MID)
	var diff:=int(record.round_diff)
	K.txt(line,"%+d"%diff if diff!=0 else "0",w-76,0,56,51,16,K.GREEN if diff>0 else (K.RED if diff<0 else K.MUTED),true,K.MID)

func _final(parent:Control,w:float)->void:
	var series:Dictionary=stages.final
	var winner:=Index.champion(item)
	var stamp:=Calendar.date_text(int(item.cup.start)+3).left(5)
	K.txt(parent,"Финал   /   BO3   ·   "+stamp,15,1,260,40,19,K.WHITE,true)
	var status:="Ожидается"
	if item.cup.finished:status="Завершён" if not winner.is_empty() else "Без победителя"
	elif not series.is_empty() and series.live:status="Идёт серия"
	if not series.is_empty() and series.forfeit:status="Технический исход"
	K.txt(parent,status,276,1,w-293,40,15,K.GOLD if item.cup.finished else K.SKY,true,K.END)
	var reverse:bool=not series.is_empty() and stages.qualified.size()==2 and stages.qualified[0]==series.b
	for i in range(2):
		var row:=K.block(parent,8,TOP+i*STEP,w-16,STEP-3,K.DARK,K.CLEAR,7)
		if stages.qualified.is_empty():
			K.txt(row,"%d-е место группы"%(i+1),14,0,w-60,51,17,K.MUTED,true)
			continue
		var tag:=str(stages.qualified[i])
		var won:=tag==winner
		_club(row,tag,7,3,w-239,45,K.GOLD if won else K.INK)
		if won:
			K.icon(row,"cup",w-219,13,24,K.GOLD)
			K.txt(row,"Победитель",w-187,0,118,51,16,K.GOLD,true)
		var count:="—"
		if not series.is_empty() and (not series.maps.is_empty() or not series.forfeit):
			var value:=int(series.a_maps if tag==series.a else series.b_maps)
			if value>=0:count=str(value)
		K.txt(row,count,w-65,0,42,51,22,K.GOLD if won else K.INK,true,K.MID)
	var tiles:Array=series.get("maps",[])
	var report: bool = not series.is_empty() and not series.live and not series.forfeit and int(series.a_maps)+int(series.b_maps)>0
	if report:
		var details:=K.btn(parent,"Статистика серии",8,185,w-16,25,send.bind("series",{"key":Series.key(item.cup_key,series),"focus":"HLTVCupSeriesStats"}),K.SELECTED,K.LINE,6,K.HIGH)
		details.name="HLTVCupSeriesStats"
		details.accessibility_name="Открыть статистику серии финала"
		K.txt(details,"Статистика серии   ↗",10,0,w-36,25,15,K.SKY,true,K.MID)
	if tiles.is_empty():
		var note:="Карты появятся после завершения игр."
		if item.cup.finished:note="Протоколов карт финала нет."
		K.txt(parent,note,15,153,w-30,30 if report else 46,15,K.MUTED,false,K.MID)
		return
	var width:=floorf((w-16-(tiles.size()-1)*6)/tiles.size())
	for i in range(tiles.size()):
		if tiles[i] is Dictionary:_map_link(parent,series,tiles[i],8+i*(width+6),151 if report else 157,width,30 if report else 42,reverse)
