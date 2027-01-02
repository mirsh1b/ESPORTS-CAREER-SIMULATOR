extends "res://scripts/my_career/kit.gd"

const SiteArt=preload("res://scripts/career_ui/site_art_warmup.gd")
const SkillRadar=preload("res://scripts/my_career/skill_radar.gd")
const HLTV=preload("res://scripts/hltv_teams/kit.gd")
const Trend=preload("res://scripts/my_career/trend.gd")
const UI=preload("res://scripts/interface_ui.gd")
const TABS:=["Обзор","Характеристики","Состояние","Карты и роли","Матчи","Другие режимы","Досье"]
const PAGE_SIZE:=12
var page:Control
var data:Dictionary
var view:Dictionary
var summary:Dictionary
var headline:Array
var archives:Dictionary={}
var tab:=0
var mode:=R.FACEIT
var page_index:=0
var wide:=true
var width:=0.0
var margin:=48.0
var y0:=110.0
const OVERVIEW_HEIGHT:=113+270+358+292+37
const DETAILS_HEIGHT:=113+130+780+37
const MIN_GAP:=8
var row_gap:=20
var pending:=false
var stamp:Dictionary={}
var account:Dictionary

func build(owner_ui:Control) -> void:
	ui=owner_ui
	name="MyCareer"
	account=ui.career
	size_flags_horizontal=SIZE_EXPAND_FILL
	view=ui.get_meta("my_career_view",{})
	if view.is_empty():
		view={"tab":0,"mode":R.FACEIT,"period":[],"dates":[]}
		for source in R.SOURCES:
			view.period.append(-20)
			view.dates.append(Vector2i.ZERO)
		ui.set_meta("my_career_view",view)
	tab=view.tab
	mode=view.mode
	# Reserve the shortest layout before the scrollbar measures the page.
	custom_minimum_size.y=OVERVIEW_HEIGHT-3*(20-MIN_GAP) if tab==0 else DETAILS_HEIGHT-2*(20-MIN_GAP)
	page=Control.new()
	add_child(page)
	overlay=CanvasLayer.new()
	overlay.layer=6
	add_child(overlay)
	resized.connect(_resize)
	ui.page_scroll.resized.connect(_resize)
	ui.page_scroll.get_v_scroll_bar().value_changed.connect(func(_v):hide_tip())
	var timer:=Timer.new()
	timer.wait_time=1.0
	add_child(timer)
	timer.timeout.connect(_refresh)
	timer.start()
	stamp=_signature()
	# Wait for the parent container to assign the actual workspace width.
	pending=true
	_render_after_layout.call_deferred()

func _signature() -> Dictionary:
	var c:=account
	var dev:Dictionary=c.get("development",{})
	var s:Dictionary=c.get("condition",{})
	var life:Dictionary=c.get("team_life",{})
	var club:=preload("res://scripts/team_life.gd").own_key(c)
	return {
		R.FACEIT:[c.get("matches"),c.get("elo"),c.get("faceit_accounts",{}).get("active")],
		R.HLTV:[c.get("day"),c.get("pro_stats",{}).get("serial"),c.get("pro_stats",{}).get("maps",[]).size()],
		R.SCRIMS:[c.get("day"),club,life.get("scrim_log",[]).size(),life.get("teams",{}).get(club,{}).get("scrims")],
		R.AIM:[c.get("aim_hub",{}).get("played"),c.get("aim_hub",{}).get("elo")],
		R.DM:[c.get("cybershoke",{}).get("personal",{}).get("sessions"),c.get("cybershoke",{}).get("history",[]).size()],
		"development":[hash(dev.get("attributes",{})),hash(dev.get("maps",{})),hash(c.get("role_skills",{})),dev.get(Profile.ProGame.KEY),
			dev.get("potential"),hash(dev.get("attribute_caps",{})),dev.get("consistency"),dev.get("peak_age"),dev.get("peak_ovr"),dev.get("age_exact"),
			dev.get("age_day"),dev.get("training_start_day"),dev.get("training_units"),dev.get("training_sessions")],
		"profile":[c.get("skill"),c.get("preferred_role"),c.get("calendar",{}).get("energy"),s.get("fatigue"),s.get("form"),
			s.get("confidence"),c.get("dynamic_career",{}).get("motivation"),c.get("pro_career",{}).get("balance"),c.get("player_portrait")]
	}

func _refresh() -> void:
	if not is_inside_tree() or is_instance_valid(popup): return
	var next:=_signature()
	if next==stamp: return
	for index in archives.keys():
		if stamp[index]!=next[index]: archives.erase(index)
	stamp=next
	_render()

# Only the gaps shrink. On short screens keep the controls at
# their native size and let the existing vertical scroll take over.
func _gap() -> int:
	if not wide or tab==4: return 20
	var available: float=ui.page_scroll.size.y
	var shrink:=ceili((OVERVIEW_HEIGHT-available)/3.0) if tab==0 else ceili((DETAILS_HEIGHT-available)/2.0)
	return clampi(20-shrink,MIN_GAP,20)

func _needs_layout() -> bool:
	return page.size.x==0 or absf(size.x-page.size.x)>=1 or row_gap!=_gap()

func _resize() -> void:
	if not is_instance_valid(ui) or pending or not _needs_layout(): return
	pending=true
	_render_after_layout.call_deferred()

func _render_after_layout() -> void:
	if not pending or not is_inside_tree() or is_queued_for_deletion(): return
	pending=false
	if _needs_layout():
		var focused:=get_viewport().gui_get_focus_owner()
		var key: Variant=focus_items.find_key(focused) if focused!=null else null
		_render()
		UI.stabilize_layout(page)
		if key!=null: _focus(key)

func _rows(index:int) -> Array:
	if not archives.has(index):
		match index:
			R.FACEIT: archives[index]=R.ranked(account)
			R.HLTV: archives[index]=R.official(account)
			R.SCRIMS: archives[index]=R.Practice.scrims(account)
			R.DM: archives[index]=R.Practice.sessions(account)
			R.AIM: archives[index]=R.Practice.duels(account)
	return archives[index]

func _summary(index:int) -> Dictionary:
	return R.select(account,_rows(index),index,view.period[index],view.dates[index])

func _title() -> String:
	if mode==R.FACEIT: return "FACEIT  ·  "+data.account
	if mode==R.HLTV: return "HLTV  ·  Официальные карты"
	return R.SOURCES[mode]

func _render() -> void:
	pending=false
	if not is_inside_tree(): return
	clear_children(page)
	hide_tip()
	focus_items.clear()
	var w:=size.x if size.x>300 else UI.workspace_size(ui,Vector2.ZERO).x
	wide=w>=1930
	margin=48 if wide else 22
	width=w-2*margin
	y0=113 if w>=1820 else 173
	data=Profile.read(account)
	summary=_summary(mode)
	headline=Profile.headline(data,account,mode,summary)
	_nav(w)
	row_gap=_gap()
	y0+=row_gap-20
	var bottom:=_overview() if tab==0 else _details()
	txt(page,"ESPORTS CAREER SIMULATOR",margin,bottom+1,270,36,14,SUB)
	var foot:=str(summary.note) if tab in [0,3,4] else ""
	if foot.is_empty() and tab in [0,4]:
		foot=_title()+"     /     "+summary.caption+"     ·     "+str(summary.count)
	txt(page,foot,margin+275,bottom+1,width-275,36,15,SUB,false,END)
	custom_minimum_size.y=bottom+37
	page.size=Vector2(w,custom_minimum_size.y)

func _nav(w:float) -> void:
	var nav:=box(page,0,0,w,y0-22,K.PANEL,CLEAR,0)
	box(nav,0,y0-23,w,1,LINE,CLEAR,0)
	icon(nav,"logo",margin,22,44)
	txt(nav,"Моя карьера",margin+56,18,230,51,31,INK,true)
	var x:=margin+288 if y0==113 else margin
	var spacing:=38 if y0==113 else 26
	var line:=0 if y0==113 else 84
	for i in TABS.size():
		var length:=ceilf(K.BOLD.get_string_size(TABS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)+spacing
		button(nav,"Tab%d"%i,TABS[i],x,line,length,nav.size.y-line,_switch.bind(i),tab==i,false,20)
		x+=length+10
	var b:=action(nav,"Find","Найти параметр",w-margin-288,19,288,49,_search,false,true)
	icon(b,"glass",16,13,23)
	txt(b,"Найти параметр",53,0,186,49,17,SUB)
	box(b,245,11,25,26,K.RAISED,CLEAR,4)
	txt(b,"/",245,11,25,26,16,SUB,false,MID)

func _switch(i:int) -> void:
	close_popup()
	tab=i
	view.tab=i
	page_index=0
	ui.page_scroll.scroll_vertical=0
	_render()

func _source(index:int) -> void:
	view.mode=index
	mode=index
	page_index=0
	_render()

func _filters(parent:Control,x:float,y:float,w:float) -> void:
	var bw:=315 if view.period[mode]==-1 else 260
	var start:=x
	var lengths:=[107,90,98,165,116]
	for i in R.SOURCES.size():
		var length:int=lengths[i]
		button(parent,["FACEIT","HLTV","Scrims","DM","AIM"][i],R.SOURCES[i],start,y,length,43,_source.bind(i),mode==i,false,20)
		start+=length+8
	var b:=button(parent,"Period",summary.caption+"   ▾",x+w-bw,y,bw,43,_periods,false,true,17)
	b.tooltip_text="Период для "+R.SOURCES[mode]

func _periods() -> void:
	var p:=dialog("Период  /  "+R.SOURCES[mode],740,440)
	var today:=int(account.day)
	var idx:=mode
	for i in 7:
		var days:int=R.PRESETS[i]
		var label:=R.caption(days,mode,Vector2i.ZERO)
		button(p,"Days"+str(days),label,30+(i%3)*230,85+floori(i/3.0)*62,680 if i==6 else 220,50,_apply.bind(days,Vector2i.ZERO),view.period[idx]==days,true,17)
	txt(p,"Свои даты   ·   ДД.ММ.ГГГГ",30,270,680,38,19,INK,true)
	var span:Vector2i=view.dates[idx] if view.period[idx]==-1 else Vector2i(maxi(1,today-29),today)
	var start:=_field(p,"From",30,316,204,R.Calendar.date_text(span.x))
	var finish:=_field(p,"To",262,316,204,R.Calendar.date_text(span.y))
	txt(p,"—",237,316,22,49)
	var error:=txt(p,"Даты включительно, по "+R.Calendar.date_text(today),30,377,680,36,17,SUB)
	var apply:=func():
		var a:=R.Period.read_date(start.text,today)
		var b:=R.Period.read_date(finish.text,today)
		if a<1 or b<a:
			error.text="Проверь даты и порядок. Будущие дни недоступны."
			error.add_theme_color_override("font_color",LOSS)
			return
		_apply(-1,Vector2i(a,b))
	var submit:=button(p,"Apply","Применить",490,316,220,49,apply,false,true)
	submit.add_theme_stylebox_override("normal",K.skin(Color(A,0.12),Color(A,0.6),9))
	finish.text_submitted.connect(func(_value):apply.call())

func _field(parent:Control,key:String,x:int,y:int,w:int,value:String) -> LineEdit:
	var field:=LineEdit.new()
	field.name=key
	field.text=value
	field.add_theme_stylebox_override("normal",K.skin(K.BG,LINE,8))
	field.add_theme_stylebox_override("focus",K.skin(CLEAR,A,8))
	field.add_theme_font_override("font",OverlayText.overlay_font())
	field.add_theme_font_size_override("font_size",19)
	field.add_theme_color_override("font_color",INK)
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(field)
	K.place(field,x,y,w,49)
	return field

func _apply(days:int,span:Vector2i) -> void:
	close_popup()
	view.period[mode]=days
	view.dates[mode]=span
	page_index=0
	_render()

func _hero() -> void:
	var panel:=box(page,margin,y0,width,250)
	panel.name="ProfileHeader"
	panel.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	gradient(panel,[K.PANEL,Color("#122e3c"),Color("#122338")],[0.25,0.6,1.0])
	var face:=picture(panel,Portrait.texture(Portrait.choice(account)),0,0,274,250)
	gradient(face,[Color(K.PANEL,0),K.PANEL],[0.72,1.0])
	var middle:=roundf(width*0.373) if wide else width-185
	box(panel,294,57,9,9,A,CLEAR,5)
	txt(panel,"Л И Ч Н Ы Й   П Р О Ф И Л Ь",315,49,middle-325,30,15,A,true)
	var nick:=txt(panel,data.name,294,70,middle-340,92,76,INK,true)
	if display_font(76).get_string_size(data.name,HORIZONTAL_ALIGNMENT_LEFT,-1,76).x>nick.size.x:
		nick.add_theme_font_override("font",K.BOLD)
		K.fit(nick,nick.size.x,76,25)
	var bio:=txt(panel,data.bio,294,164,middle-338,39,23,SUB)
	K.fit(bio,bio.size.x,23,15)
	var grade:=metric(panel,data.growth[0],middle-23,60,130,130)
	var amount:=clampf(float(str(data.growth[0][1]).replace(",","."))/100,0,1)
	grade.draw.connect(func():
		grade.draw_circle(Vector2(65,65),65,K.PANEL)
		grade.draw_arc(Vector2(65,65),62,-PI/2,1.5*PI,128,LINE,6,true)
		if amount>0: grade.draw_arc(Vector2(65,65),62,-PI/2,TAU*amount-PI/2,128,A,6,true))
	txt(grade,data.growth[0][1],0,26,130,52,41,A,true,MID)
	txt(grade,"OVR",0,76,130,27,18,A,true,MID)
	var sep:=middle+163
	box(panel,sep,55,1,140,Color("#345063"),CLEAR,0)
	if wide:
		_filters(panel,sep+42,49,width-sep-75)
		stats(panel,headline,sep+33,120,width-sep-65,76)
	else:
		var second:=box(page,margin,y0+270,width,190)
		_filters(second,29,18,width-58)
		stats(second,headline,25,82,width-50,76)
		box(panel,sep,55,1,140,K.PANEL,CLEAR,0)

func _overview() -> float:
	_hero()
	var top:=y0+(250+row_gap if wide else 480)
	var col:=roundf((width-40)/3.75) if wide else (width-20)/2
	var left:=width-2*col-40 if wide else width
	var skills:=box(page,margin,top,left,338)
	heading(skills,"Характеристики","aim","Все навыки",_switch.bind(1))
	var radar:=SkillRadar.new()
	radar.build(self,skills,account.get("development",{}).get("attributes",{}),data.skills)
	var x2:=margin+left+20 if wide else margin
	var next:=top if wide else top+358
	_trend(box(page,x2,next,col,338))
	var condition:=box(page,x2+col+20,next,col,338)
	heading(condition,"Состояние","heart","Подробнее",_switch.bind(2))
	bars(condition,data.condition.slice(0,5),29,71,col-58,242)
	var half:=(left-20)/2
	var lower:=next+338+row_gap
	_professional(box(page,margin,lower,half,292))
	_development(box(page,margin+half+20,lower,half,292))
	var last:=lower if wide else next+670
	_maps_and_roles(box(page,x2,last,col,292))
	var recent:=box(page,x2+col+20,last,col,292)
	var noun:String=["матчи","карты","праки","сессии","дуэли"][mode]
	if summary.get("daily",false): noun="записи"
	heading(recent,"Последние "+noun,"clock","Все "+noun,_switch.bind(4))
	_table(recent,66,4,false)
	return last+292

func _professional(panel:Panel) -> void:
	panel.name="ProGameLevel"
	var w:=panel.size.x-58
	var level:float=data.pro_level
	HLTV.icon(panel,"a_rank",29,29,25,HLTV.GOLD)
	txt(panel,"Уровень про-игры",65,24,w-36,35,26,INK,true)
	var score:=metric(panel,data.growth[3],29,67,w,86)
	txt(score,data.growth[3][1],0,0,100,55,43,HLTV.GOLD,true)
	var offset:=display_font(43).get_string_size(data.growth[3][1],HORIZONTAL_ALIGNMENT_LEFT,-1,43).x+9
	txt(score,"/ %.0f"%Profile.ProGame.CAP,offset,10,52,44,21,SUB)
	var status:=txt(score,Profile.ProGame.label(level,true),offset+59,5,w-offset-59,48,19,INK,true,END)
	K.fit(status,status.size.x,19,15)
	var track:=box(score,0,66,w,10,LINE,CLEAR,5)
	if level>0: box(track,0,0,w*level/Profile.ProGame.CAP,10,HLTV.GOLD,CLEAR,5)
	txt(panel,"Штраф на официальных картах",29,158,w,32,18,SUB)
	var chip:=(w-20)/3
	for i in data.penalties.size():
		var item:Array=data.penalties[i]
		var tint:=WIN if item[1]=="0%" else LOSS
		var b:=metric(panel,item,29+i*(chip+10),201,chip,63)
		b.add_theme_stylebox_override("normal",K.skin(Color(tint,0.08),Color(tint,0.22),8))
		txt(b,item[0].get_slice(" ",1),10,0,32,63,18,INK,true)
		txt(b,item[1],42,0,chip-52,63,22,tint,true,END)

func _development(panel:Panel) -> void:
	heading(panel,"Развитие","up","Все навыки",_switch.bind(1))
	var w:=panel.size.x-58
	var items:=[data.growth[1],data.growth[2],data.growth[6],data.training[0],data.growth[7]]
	for i in items.size():
		var d:Array=items[i]
		var row:=metric(panel,d,29,67+i*41,w,41)
		if i: box(row,0,0,w,1,LINE,CLEAR,0)
		txt(row,d[0],0,0,w-100,41,20)
		txt(row,d[1],w-100,0,100,41,21,A,true,END)

func _maps_and_roles(panel:Panel) -> void:
	heading(panel,"Карты и роли","map","Подробнее",_switch.bind(3))
	var w:=(panel.size.x-94)/2
	for i in 5:
		var y:=69+i*41
		var d:Array=data.maps[i]
		var b:=metric(panel,d,29,y,w,36)
		var frame:=box(b,0,0,w,36,K.PANEL,CLEAR,6)
		frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		var art:=picture(frame,SiteArt.map_texture(ui,d[0]),0,0,w,36)
		gradient(art,[Color("#060f1c81"),Color("#070f1be3")],[0.0,1.0])
		txt(frame,d[0],10,0,w-60,36,18,INK,true)
		txt(frame,d[1],w-50,0,40,36,20,A,true,END)
		var role:Array=data.roles[i]
		var row:=metric(panel,role,65+w,y,w,36)
		txt(row,role[0],0,-2,w-48,28,18)
		txt(row,role[1],w-48,-2,48,28,20,BLUE,true,END)
		box(row,0,29,w,4,LINE,CLEAR,2)
		if role[1]!=R.EMPTY and float(role[1])>0:
			box(row,0,29,w*minf(1.0,float(role[1])/100.0),4,BLUE,CLEAR,2)

func _maps(parent:Control) -> void:
	var w:=parent.size.x-58
	for i in 5:
		var d:Array=data.maps[i]
		var b:=metric(parent,d,29,78+i*134,w,122)
		var frame:=box(b,0,0,w,b.size.y,K.PANEL,CLEAR,10)
		frame.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		var art:=picture(frame,SiteArt.map_texture(ui,d[0]),0,0,w,b.size.y)
		gradient(art,[Color("#07111c02"),Color("#040c16ec")],[0.08,1.0],true)
		txt(frame,d[0],17,b.size.y-84,w-25,30,21,INK,true)
		txt(frame,d[1],17,b.size.y-57,w-25,40,26,A,true)

func _trend(panel:Panel) -> void:
	var key:String=["elo","rating","rating","kd","round_pct"][mode]
	var title:String=["Динамика ELO","Динамика рейтинга","Динамика рейтинга","Динамика K/D","Победы в раундах"][mode]
	heading(panel,title,"up")
	txt(panel,R.SOURCES[mode],panel.size.x-173,23,144,36,17,SUB,false,END)
	var chart:=Trend.new()
	chart.name="Chart"
	panel.add_child(chart)
	K.place(chart,29,129,panel.size.x-58,panel.size.y-186)
	chart.configure(summary.rows,key)
	if chart.ids.is_empty():
		txt(panel,"Нет данных за этот период",21,120,panel.size.x-42,80,20,SUB,false,MID)
		return
	var current:Array=headline[[0,1,1,3,5][mode]]
	if mode==R.FACEIT and view.period[mode]==-1:
		current=["ELO",str(int(summary.rows[chart.ids[-1]].elo)),"Рейтинг после последнего сохранённого матча в выбранном периоде."]
	var value:=metric(panel,current,29,69,129,54)
	var number:=txt(value,current[1],0,0,129,54,45,A,true)
	K.fit(number,129,45,28)
	if summary.delta!=null:
		var color:=WIN if summary.delta>=0 else LOSS
		var badge:=R.signed(summary.delta)+(" ELO" if mode==R.AIM else "")
		var bw:=maxf(74,K.BOLD.get_string_size(badge,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+20)
		var change:=metric(panel,["Изменение ELO",badge,"Изменение ELO в рейтинговых дуэлях AIM HUB за период." if mode==R.AIM else "Сумма изменений за матчи в показанной истории."],162,80,bw,34)
		box(change,0,0,bw,34,Color(color,0.12),CLEAR,7)
		txt(change,badge,0,0,bw,34,21,color,true,MID)
	chart.selected.connect(_match)
	chart.left.connect(hide_tip)
	chart.pointed.connect(func(idx,at):
		var r:Dictionary=summary.rows[idx]
		var point:=R.fmt(r[key],chart.digits)+(" ELO" if mode==R.FACEIT else ("%" if mode==R.AIM else ""))
		var score:=str(r.get("score",""))
		if mode==R.DM: score=R.fmt(r.kills)+" / "+R.fmt(r.deaths)
		hint(chart,[_map_name(r),point,_date(r)+"   ·   "+score+"   ·   Открыть результат"])
		if is_instance_valid(tip):
			tip.position.x=clampf(at.x-196,10,get_viewport_rect().size.x-402))
	txt(panel,["1-й матч","1-я карта","1-й прак","Начало","1-я дуэль"][mode],82,panel.size.y-48,170,24,16,SUB)
	txt(panel,"Сейчас" if view.period[mode]!=-1 else "Конец периода",panel.size.x-190,panel.size.y-48,160,24,16,SUB,false,END)

func _date(r:Dictionary) -> String:
	return R.Calendar.date_text(int(r.day)) if int(r.get("day",0))>0 else "Дата неизвестна"

func _map_name(r:Dictionary) -> String:
	if mode==R.AIM or r.get("daily",false): return str(r.map)
	return "Dust II" if str(r.map).to_upper()=="DUST II" else str(r.map).capitalize()

func _art(r:Dictionary) -> Texture2D:
	if mode==R.AIM: return Art.aim_art(r.mode)
	if r.get("daily",false): return null
	return SiteArt.map_texture(ui,r.map)

func _table(panel:Panel,y:float,count:int,full:bool) -> void:
	var w:=panel.size.x-58
	var compact:=not full and w<720
	var labels:=["Карта","Счёт","У / С","Рейтинг","Соперник" if mode==R.SCRIMS else ("Турнир" if mode==R.HLTV else "ELO")]
	var fractions:=[0.0,0.302,0.495,0.688,0.875,1.0]
	if full:
		labels=["Дата","Карта","Счёт","У / С","ADR","HS","Рейтинг","ELO" if mode==R.FACEIT else "Соперник"]
		fractions=[0.0,0.135,0.328,0.438,0.538,0.641,0.73,0.845,1.0]
	elif compact and mode in [R.HLTV,R.SCRIMS]:
		fractions=[0.0,0.22,0.37,0.55,0.73,1.0]
	elif mode==R.SCRIMS:
		fractions=[0.0,0.26,0.42,0.59,0.76,1.0]
	if mode==R.DM:
		labels=["Дата","Карта","Оружие","Время","У / С","K/D","HS"] if full else ["Карта","Время","У / С","K/D","HS"]
		fractions=[0.0,0.15,0.36,0.52,0.65,0.80,0.91,1.0] if full else [0.0,0.32,0.51,0.70,0.88,1.0]
	if mode==R.AIM:
		labels=["Дата","Соперник","Оружие","Тип","Счёт","Раунды","ELO"] if full else ["Соперник","Оружие","Счёт","Раунды","ELO"]
		fractions=[0.0,0.14,0.38,0.52,0.68,0.79,0.91,1.0] if full else [0.0,0.31,0.54,0.70,0.88,1.0]
	var first:=page_index*PAGE_SIZE if full else 0
	var step:=54 if full else 43
	for j in range(-1,mini(count,summary.rows.size()-first)):
		var cells:=labels
		var row:Control
		var color:=SUB
		var h:=30 if j<0 else step
		if j<0:
			row=box(panel,29,y,w,30,CLEAR,CLEAR,0)
		else:
			var r:Dictionary=summary.rows[first+j]
			var score:=str(r.get("score",R.EMPTY)).replace(":"," : ")
			var kd:=R.fmt(r.get("kills"))+" / "+R.fmt(r.get("deaths"))
			var map_name:=_map_name(r)
			var rating:=R.fmt(r.get("rating"),2)
			var last:=R.signed(r.get("delta"))
			if mode in [R.HLTV,R.SCRIMS]: last=str(r.get("event" if mode==R.HLTV and not full else "opponent",R.EMPTY))
			cells=[map_name,score,kd,rating,last]
			if full:
				cells=[_date(r),map_name,score,kd,R.ratio(r.get("damage"),r.get("rounds"),1),R.ratio(r.get("headshots"),r.get("kills"),0,true),rating,last]
			if mode==R.DM:
				var hs:=R.ratio(r.headshots,r.kills,0,true)
				if r.get("daily",false) and not full: map_name=_date(r)
				cells=[_date(r),map_name,r.weapon,r.duration,kd,R.fmt(r.get("kd"),2),hs] if full else [map_name,r.duration,kd,R.fmt(r.get("kd"),2),hs]
			if mode==R.AIM:
				var percent:=R.fmt(r.round_pct)+"%" if r.has("round_pct") else R.EMPTY
				cells=[_date(r),r.opponent,r.weapon,r.event,score,percent,last] if full else [r.opponent,r.weapon,score,percent,last]
			row=action(panel,"Match%d"%(first+j)," · ".join(cells),29,y+31+j*step,w,step,_match.bind(first+j))
			row.tooltip_text=_date(r)+"   ·   "+map_name+"   "+str(r.get("opponent",r.get("weapon","")))+"   "+str(r.get("event",""))
			box(row,0,0,w,1,LINE,CLEAR,0)
			color=(WIN if r.won else LOSS) if r.has("won") else INK
		for i in labels.size():
			var x:=float(fractions[i])*w
			var cw:=float(fractions[i+1])*w-x-4
			var key:String=labels[i]
			var align:=HORIZONTAL_ALIGNMENT_LEFT if key=="Карта" or i==0 or (mode==R.AIM and key=="Соперник") else (END if i==labels.size()-1 else MID)
			if j>=0 and (key=="Карта" or (mode==R.AIM and key=="Соперник")) and not summary.rows[first+j].get("daily",false):
				if not compact or cw>=130:
					var thumb:=Vector2(36,24) if compact else Vector2(62,30)
					var indent:=thumb.x+(9 if compact else 14)
					picture(row,_art(summary.rows[first+j]),x,(h-thumb.y)/2,thumb.x,thumb.y)
					x+=indent
					cw-=indent
			var ink:=SUB if j<0 else (color if key in ["Счёт","ELO"] else INK)
			var value:=txt(row,cells[i],x,0,cw,h,16 if j<0 else 19,ink,j>=0 and key in ["Счёт","Рейтинг","K/D"],align)
			if j>=0: K.fit(value,cw,19,15)
			elif compact: K.fit(value,cw,16,13)
	if summary.rows.is_empty():
		var empty:=txt(panel,"За этот период нет результатов · "+R.SOURCES[mode],29,y+58,w,66,21,SUB,false,MID)
		K.fit(empty,w,21,15)

func _match(idx:int) -> void:
	var r:Dictionary=summary.rows[idx]
	var p:=dialog(R.SOURCES[mode]+"   /   "+_map_name(r),810,492)
	var pic:=picture(p,_art(r),32,82,746,227)
	gradient(pic,[Color("#090e19ed"),Color("#090e1944")],[0.0,1.0])
	txt(p,_date(r)+"    ·    "+str(r.get("event",r.get("weapon",""))),58,106,680,33)
	var score:=str(r.get("score",R.EMPTY)).replace(":"," : ")
	var subtitle:=str(r.get("opponent",""))
	if r.get("delta")!=null: subtitle+="     "+R.signed(r.delta)+" ELO"
	if mode==R.DM:
		score=R.fmt(r.kills)+" / "+R.fmt(r.deaths)
		subtitle="Убийства / смерти   ·   "+r.duration
	if mode==R.AIM: subtitle+="   ·   "+r.weapon
	txt(p,score,58,137,675,96,72,INK,true)
	txt(p,subtitle,58,247,680,36,21,A,true)
	if mode==R.DM:
		stats(p,Profile.group(9,[1,r.kills,r.deaths,R.fmt(r.get("kd"),2),R.ratio(r.headshots,r.kills,0,true),r.headshots]).slice(1),25,350,760,85,34)
		return
	if mode==R.AIM:
		stats(p,[["Выиграно",R.fmt(r.own),"Сколько раундов ты выиграл."],["Проиграно",R.fmt(r.enemy),"Сколько раундов выиграл соперник."],
			["Раунды",R.ratio(r.own,r.rounds,0,true),"Доля выигранных раундов в этой дуэли."],["Изм. ELO",R.signed(r.delta),"Только рейтинговые дуэли меняют ELO AIM HUB."]],25,350,760,85,34)
		return
	var items:=[["Убийства",R.fmt(r.get("kills")),"Личные убийства за карту."],["Смерти",R.fmt(r.get("deaths")),"Личные смерти за карту."]]
	items.append(["Рейтинг",R.fmt(r.get("rating"),2),"Оценка личного вклада в игру на этой карте."])
	items.append(["ADR",R.ratio(r.get("damage"),r.get("rounds"),1),Profile.LEGEND[5][2][1]])
	items.append(["HS",R.ratio(r.get("headshots"),r.get("kills"),0,true),Profile.LEGEND[5][3][1]])
	stats(p,items,25,350,760,85,34)

func _section(parent:Control,title:String,key:String,items:Array) -> void:
	if tab==5:
		var index:=R.SOURCES.find(title)
		heading(parent,title,key,"История",_open_history.bind(index))
		var period:=R.caption(view.period[index],index,view.dates[index])
		txt(parent,period,29,68,parent.size.x-58,30,18,SUB)
	else: heading(parent,title,key)
	var top:=110 if tab==5 else 69
	var step:=(parent.size.y-top-24)/items.size()
	for i in items.size():
		var d:Array=items[i]
		var w:=parent.size.x-58
		var b:=metric(parent,d,29,top+i*step,w,step)
		if i: box(b,0,0,w,1,LINE,CLEAR,0)
		var value_w:=minf(w*0.55,maxf(90,K.BOLD.get_string_size(d[1],HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+8))
		var label:=txt(b,d[0],0,8,w-value_w-5,37,22,INK,true)
		K.fit(label,label.size.x,22,15)
		var n:=txt(b,d[1],w-value_w,8,value_w,37,22,A,true,END)
		K.fit(n,n.size.x,22,14)
		var desc:=txt(b,d[2],0,44,w,step-48,18,SUB)
		desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _groups(which:int) -> Array:
	match which:
		1: return [["Механика","aim",data.skills.slice(0,5)],["Тактика","form",data.skills.slice(5)],["Развитие","up",data.growth]]
		2: return [["Силы и восстановление","energy",[data.condition[0],data.condition[3]]+data.condition.slice(5)],["Настрой","heart",[data.condition[1],data.condition[2],data.condition[4],data.growth[2]]],["Подготовка","up",data.training]]
		3:
			var results:Array=[]
			var maps:Array=data.maps
			var rows:Array=summary.rows
			if mode==R.AIM:
				maps=[]
				for weapon in R.Practice.WEAPONS.values(): maps.append([weapon])
			if mode==R.DM:
				maps=[["Mirage"],["Inferno"],["Dust II"],["Ancient"]]
				rows=summary.details
			for map in maps:
				var played:=rows.filter(func(r):return str(r.weapon if mode==R.AIM else r.map).to_upper()==str(map[0]).to_upper())
				if mode==R.DM:
					results.append([map[0],R.ratio(R.total(played,"kills"),R.total(played,"deaths")),"K/D по сохранённым сессиям на карте. Дневные итоги без карты сюда не входят."])
				else:
					var total:Variant=R.total(played,"won")
					results.append([map[0],R.fmt(total)+" из "+str(played.size()) if total!=null and played.size()>0 else "—","Победы за выбранный период. "+R.SOURCES[mode]+" · "+summary.caption])
			return [["Знание карт","map",data.maps],["Мастерство ролей","aim",data.roles],["Победы на картах","up",results]]
		5:
			var groups:Array=[]
			for index in [R.SCRIMS,R.DM,R.AIM]:
				var selection:=_summary(index)
				var metrics:=Profile.headline(data,account,index,selection)
				var picks:Array=[[0,1,2,5],[0,1,3,4],[0,1,4,5]][index-R.SCRIMS]
				var items:Array=[]
				for pick in picks: items.append(metrics[pick])
				groups.append([R.SOURCES[index],"aim",items])
			return groups
		6: return [["Игрок и контракт","crest",data.personal],["Развитие и практика","up",data.training],["Профиль FACEIT","aim",Profile.network(account)]]
	return []

func _details() -> float:
	var face:=picture(page,Portrait.texture(Portrait.choice(account)),margin,y0+7,94,94)
	face.tooltip_text=data.name
	txt(page,data.name+"    /    Моя карьера",margin+120,y0+14,540,28,18,SUB)
	txt(page,TABS[tab],margin+120,y0+40,580,62,49,INK,true)
	if tab in [3,4]:
		_filters(page,width+margin-970,y0+28,970)
	else:
		stats(page,[data.growth[0],headline[0],headline[1]],margin+width-558,y0+14,558,80,36)
	var top:=y0+110+row_gap
	if tab==4:
		var w:=width*0.66 if wide else width
		var pages:=maxi(1,ceili(summary.rows.size()/float(PAGE_SIZE)))
		page_index=mini(page_index,pages-1)
		var p:=box(page,margin,top,w,878)
		icon(p,"clock",29,30)
		var title:=txt(p,_title(),65,24,w-882,35,26,INK,true)
		K.fit(title,title.size.x,26,16)
		txt(p,summary.caption+"    /    "+str(summary.count),w-805,24,370,35,18,SUB,false,END)
		stats(p,headline,29,80,w-58,68,33)
		_table(p,170,PAGE_SIZE,true)
		var prev:=button(p,"Prev","‹  Назад",w-408,21,112,42,_turn.bind(-1),false,true)
		var next:=button(p,"Next","Далее  ›",w-136,21,112,42,_turn.bind(1),false,true)
		prev.disabled=page_index==0
		next.disabled=page_index>=pages-1
		txt(p,"%d / %d"%[page_index+1,pages],w-295,21,159,42,18,INK,true,MID)
		var side:=margin+w+20 if wide else margin
		var right:=width-w-20 if wide else width
		var start:=top if wide else top+898
		_trend(box(page,side,start,right,340))
		_section(box(page,side,start+360,right,518),"Как читать таблицу","form",headline.slice(1,5))
		return start+878
	var groups:=_groups(tab)
	var cols:=3 if width>=1590 else 2
	var col:=(width-20*(cols-1))/cols
	var height:=780 if col>=590 else 930
	for i in groups.size():
		var panel:=box(page,margin+(i%cols)*(col+20),top+floori(float(i)/cols)*(height+20),col,height)
		if i==2 and tab in [1,2,3]:
			_side(panel,groups[i][2])
		elif tab==3 and i==0:
			heading(panel,"Знание карт","map")
			_maps(panel)
		else:
			_section(panel,groups[i][0],groups[i][1],groups[i][2])
	return top+height+(height+20 if cols==2 else 0)

func _side(panel:Panel,items:Array) -> void:
	var w:=panel.size.x
	var h:=panel.size.y
	panel.add_theme_stylebox_override("panel",K.skin(CLEAR))
	var first:=box(panel,0,0,w,h-400)
	var second:=box(panel,0,h-380,w,380)
	if tab==2:
		heading(first,"Состояние сейчас","heart")
		bars(first,data.condition.slice(0,6),29,72,w-58,first.size.y-93)
		heading(second,"Развитие","up","Подробнее",_switch.bind(1))
		stats(second,data.growth.slice(0,2),20,101,w-40,92,36)
		box(second,28,212,w-56,1,LINE,CLEAR,0)
		stats(second,data.growth.slice(2,4),20,239,w-40,92,36)
		return
	var label:="Победы на картах"
	if mode==R.AIM: label="Победы по оружию"
	if mode==R.DM: label="K/D на картах"
	heading(first,"Развитие" if tab==1 else label,"up")
	if tab==3: txt(first,R.SOURCES[mode],w-175,24,146,35,17,SUB,false,END)
	var step:=(first.size.y-90)/items.size()
	for i in items.size():
		var d:Array=items[i]
		var line:=metric(first,d,29,69+i*step,w-58,step)
		txt(line,d[0],0,0,w-238,step,20)
		txt(line,d[1],w-238,0,180,step,21,A,true,END)
		if i: box(line,0,0,w-58,1,LINE,CLEAR,0)
	heading(second,"Мастерство ролей" if tab==1 else "Роли","aim","Подробнее" if tab==1 else "",_switch.bind(3))
	var center:=Vector2(w/2,219)
	var unit:=PackedVector2Array()
	var values:=PackedVector2Array()
	for i in 5:
		var direction:=Vector2.UP.rotated(TAU*i/5.0)
		unit.append(direction)
		var d:Array=data.roles[i]
		values.append(center+direction*float(d[1]))
		var point:=center+direction*142
		var b:=metric(second,d,point.x-68,point.y-19,136,51)
		txt(b,d[0],0,0,136,24,17,INK,false,MID)
		txt(b,d[1],0,24,136,25,18,A,true,MID)
	second.draw.connect(func():
		for n in range(1,6):
			var polygon:=PackedVector2Array()
			for dir in unit: polygon.append(center+dir*n*20)
			polygon.append(polygon[0])
			second.draw_polyline(polygon,Color(A,0.28),1,true)
		for dir in unit: second.draw_line(center,center+dir*100,Color(A,0.25),1,true)
		if not values.has(center): second.draw_colored_polygon(values,Color(A,0.24))
		for i in 5:
			second.draw_line(values[i-1],values[i],A,2,true)
			second.draw_circle(values[i],4,A,true,-1,true))

func _open_history(index:int) -> void:
	mode=index
	view.mode=index
	_switch(4)

func _turn(offset:int) -> void:
	page_index+=offset
	_render()

func _search() -> void:
	var p:=dialog("Найти параметр",760,775)
	var field:=_field(p,"Query",32,84,696,"")
	field.placeholder_text="Например, клатчи, усталость или ADR"
	field.clear_button_enabled=true
	field.grab_focus()
	var scroll:=ScrollContainer.new()
	p.add_child(scroll)
	K.place(scroll,32,158,696,590)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=SIZE_EXPAND_FILL
	scroll.add_child(list)
	var index:Array=[]
	for i in [1,2,3,4,5,6]:
		var sections:=_groups(i) if i!=4 else [[R.SOURCES[mode]+" · "+summary.caption,"clock",headline]]
		for section in sections:
			if section[0] in ["Подготовка","Победы на картах"]: continue
			for d in section[2]: index.append([i,section[0],d])
	for d in data.penalties: index.append([0,"Уровень про-игры",d])
	field.text_changed.connect(_filter.bind(list,index))
	_filter("",list,index)

func _filter(query:String,list:Control,index:Array) -> void:
	clear_children(list)
	var q:=query.to_lower().strip_edges().replace("про-уровень","уровень про-игры").replace("-"," ")
	# Show a starter metric from each section before the first keystroke.
	var sections:Dictionary={}
	for entry in index:
		var d:Array=entry[2]
		if q.is_empty():
			if sections.has(entry[1]): continue
			sections[entry[1]]=true
		elif not (str(entry[1])+" "+d[0]+" "+d[2]).to_lower().replace("-"," ").contains(q): continue
		var b:=action(list,"Found",d[0],0,0,660,144,_jump.bind(entry[0],d[0],entry[1]))
		b.custom_minimum_size.y=144
		txt(b,entry[1],8,5,660,25,16,SUB)
		txt(b,d[0],8,32,345,32,20,INK,true)
		txt(b,d[1],350,32,309,32,20,A,true,END)
		var desc:=txt(b,d[2],8,66,648,70,18,SUB)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		box(b,0,142,660,1,LINE,CLEAR,0)
	if list.get_child_count()==0:
		var empty:=txt(list,"Совпадений нет. Попробуй другое название.",0,0,660,60,19,SUB)
		empty.custom_minimum_size.y=60

func _jump(i:int,key:String,section:String) -> void:
	if i==5: _open_history(R.SOURCES.find(section))
	else: _switch(i)
	_focus.call_deferred(key)

func _focus(key:String) -> void:
	var b:Control=focus_items.get(key)
	if not is_instance_valid(b) or not is_inside_tree(): return
	ui.page_scroll.ensure_control_visible(b)
	b.grab_focus()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode==KEY_ESCAPE and is_instance_valid(popup):
		close_popup()
		get_viewport().set_input_as_handled()
	elif event.keycode==KEY_SLASH and not is_instance_valid(popup) and not get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().set_input_as_handled()
		_search()
