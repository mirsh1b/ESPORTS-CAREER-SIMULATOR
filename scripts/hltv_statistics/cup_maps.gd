extends Control

## A compact front page for an event. History, profiles and routing are owned
## by the statistics controller, including restoration of the current page.
const K=preload("res://scripts/hltv_teams/kit.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Names=preload("res://scripts/game_data.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const PER_PAGE:=6
const ROW:=41
var host
var send:Callable
var maps:Array
var page:int
var pages:int

func setup(ui,ordered:Array,index:int,callback:Callable)->void:
	host=ui
	send=callback
	pages=maxi(1,ceili(float(ordered.size())/PER_PAGE))
	page=clampi(index,0,pages-1)
	maps=ordered.slice(page*PER_PAGE,(page+1)*PER_PAGE)
	custom_minimum_size=Vector2(1690,maxi(158,89+ROW*maps.size()))
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resized.connect(_render)
	_render()

func _render()->void:
	if size.x<1690 or maps.is_empty():return
	K.wipe(self)
	var w:=floorf(size.x*0.68)
	var h:=custom_minimum_size.y
	var list:=K.block(self,0,0,w,h,K.CARD,K.LINE,13)
	var first:Dictionary=maps[0]
	K.txt(list,"Протоколы карт",16,1,w-440,44,19,K.WHITE,true)
	K.txt(list,"Счёт в раундах",209,1,w-480,44,15,K.MUTED)
	if pages>1:
		var pager_x:=w-172
		for i in 2:
			var forward:=i==1
			var b:=K.btn(list,"Дальше" if forward else "Назад",pager_x+121*i,5,37,35,send.bind("page",{"delta":1 if forward else -1}),K.DARK,K.LINE)
			b.name="HLTVNext" if forward else "HLTVPrevious"
			b.disabled=page>=pages-1 if forward else page==0
			K.icon(b,"chev" if forward else "prev",9,8,19,K.DIM if b.disabled else K.SKY)
		K.txt(list,"%d / %d"%[page+1,pages],pager_x+37,3,84,38,16,K.INK,true,K.MID)
	K.block(list,1,46,w-2,35,K.DARK)
	K.txt(list,"Завершение",17,46,168,35,15,K.MUTED,true)
	K.txt(list,"Уровень",191,46,80,35,15,K.MUTED,true,K.MID)
	K.txt(list,"Карта",284,46,127,35,15,K.MUTED,true)
	K.txt(list,"Команды и счёт",405,46,w-525,35,15,K.MUTED,true,K.MID)
	for i in maps.size():
		_row(list,w,maps[i],i)
	_leaders(first,w+12,size.x-w-12,h)

func _row(list:Control,w:float,m:Dictionary,i:int)->void:
	var report:=send.bind("match",{"id":m.id})
	var y:=81+i*ROW
	var row:=K.btn(list,"Протокол: "+Meta.date_time(m),6,y,w-12,ROW-1,report,K.SELECTED if i==0 else K.CLEAR)
	row.name="HLTVMatch_"+str(int(m.id))
	row.accessibility_name="%s · %s %d:%d %s"%[Meta.date_time(m),m.a,m.score_a,m.score_b,m.b]
	K.txt(row,Meta.date_time(m),11,0,176,ROW,16,K.INK)
	Meta.badge(row,m,193,6)
	K.txt(row,str(m.map).capitalize(),278,0,122,ROW,16,K.WHITE,true)
	var mid:=floorf((w+273)*0.5)
	var club_w:=mid-445
	for side in 2:
		var tag:=str(m.a if side==0 else m.b)
		var title:=Names.club_display_name(tag)
		var b:=K.hit(row,title,397 if side==0 else mid+48,1,club_w,ROW-3,send.bind("group",{"key":"team","name":tag}))
		b.accessibility_name="Команда "+title
		K.pic(b,Art.logo(tag),club_w-34 if side==0 else 6,5,28,28)
		K.txt(b,title,6 if side==0 else 41,0,club_w-47,ROW-3,16,K.INK,true,K.END if side==0 else K.START)
		var score:=int(m.score_a if side==0 else m.score_b)
		var won:bool=(m.score_a>m.score_b)==(side==0)
		K.txt(row,str(score),mid-42 if side==0 else mid+9,0,33,ROW,18,K.GREEN if won else K.MUTED,true,K.END if side==0 else K.START)
	K.txt(row,":",mid-9,0,18,ROW,17,K.DIM,true,K.MID)
	var button:=K.btn(row,"Открыть протокол карты",w-114,4,94,32,report,K.HIGH,K.LINE,6,K.SELECTED)
	button.name="HLTVMatchButton_"+str(int(m.id))
	button.accessibility_name=button.tooltip_text
	K.txt(button,"Отчёт",8,0,56,32,15,K.SKY,true,K.MID)
	K.icon(button,"open",68,8,16,K.SKY)

func _leaders(m:Dictionary,x:float,w:float,h:float)->void:
	var side:=K.block(self,x,0,w,h,K.CARD,K.LINE,10)
	var header:=K.block(side,1,1,w-2,73,K.HIGH,K.CLEAR,10)
	header.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	K.pic(header,Art.map_art(str(m.map)),0,0,w,73).stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	K.block(header,0,0,w,73,Color("#081628ca"))
	K.txt(header,"Лидеры карты   /   "+str(m.map).capitalize(),15,5,w-60,27,16,K.SKY,true)
	K.icon(header,"open",w-38,10,19,K.SKY)
	var summary:="%s    %d : %d    %s"%[Names.club_display_name(m.a),m.score_a,m.score_b,Names.club_display_name(m.b)]
	K.txt(header,summary,15,32,w-30,34,20,K.WHITE,true)
	var open:=K.hit(header,"Протокол карты",0,0,w-2,73,send.bind("match",{"id":m.id}))
	open.accessibility_name="Протокол: "+summary
	var leaders:=Stats.rankings([m])
	var count:=mini(5,mini(leaders.size(),floori((h-81)/36.0)))
	var step:=floorf((h-81)/maxi(1,count))
	for i in count:
		var p:Dictionary=leaders[i]
		var row:=K.hit(side,"Профиль HLTV: "+str(p.name),9,76+i*step,w-18,step-1,send.bind("player",{"id":p.id,"name":p.name}))
		row.accessibility_name=row.tooltip_text
		K.pic(row,Portal.portrait(host,str(p.id)),6,(step-31)*0.5,31,31)
		K.txt(row,str(p.name),48,0,w-268,step,16,K.WHITE,true)
		K.txt(row,"%.1f ADR"%p.adr,w-222,0,91,step,15,K.INK,false,K.END)
		K.txt(row,"%.2f RTG"%p.rating,w-123,0,92,step,16,K.GREEN if p.rating>=1.15 else K.INK,true,K.END)
		if i<count-1:K.block(row,8,step-1,w-36,1,K.LINE)
