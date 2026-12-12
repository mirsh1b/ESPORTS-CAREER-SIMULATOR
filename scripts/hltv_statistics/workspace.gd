extends Control
## Read-only statistics dashboard. All cross-page and detail actions return to
## the existing game controllers; no career data is edited here.
signal action(kind:String, data:Dictionary)
const K=preload("res://scripts/hltv_teams/kit.gd")
const Routes=preload("res://scripts/hltv_teams/controller.gd")
const Nav=preload("res://scripts/hltv_teams/directory.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Roles=preload("res://scripts/role_choice.gd")
const Names=preload("res://scripts/game_data.gd")
const Grid=preload("res://scripts/hltv_statistics/table.gd")
const Detail=preload("res://scripts/hltv_statistics/feature.gd")
const TABS:=[["players","Игроки",178],["teams","Команды",188],["events","Турниры",182],["results","Результаты",217],["roster","Составы",146]]
const BASE_MAPS:=["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]
const SEARCH:={"players":"Найти игрока","teams":"Найти команду","events":"Найти турнир","results":"Команда или турнир","roster":"Игрок или команда"}
var host
var opts:Dictionary
var maps:Array
var rows:Array
var filtered_view:String
var active:String
var article:bool
var page_size:int
var pad:float
var width:float
var selected:int
var counts:Dictionary
var pending:=false
var search:LineEdit
var restore_search:=false

func show_view(ui,options:Dictionary,source:Array,top:String,detail:bool,limit:int)->void:
	host=ui
	opts=options
	maps=source
	filtered_view=str(opts.view)
	active=top
	article=detail
	page_size=limit
	custom_minimum_size=Vector2(1840,184 if article else 1056)
	size_flags_vertical=Control.SIZE_FILL if article else Control.SIZE_EXPAND_FILL
	counts={"players":Scene.player_index(ui).size(),"teams":Scene.archive_groups(ui,"team").size(),"events":Scene.archive_groups(ui,"event").size(),"results":Scene.archive_cache(ui).valid.size()}
	if not article: _prepare()
	if not resized.is_connected(_queue_layout): resized.connect(_queue_layout)
	_queue_layout()

func emit_action(kind:String,d:Dictionary={}) -> void:
	action.emit(kind,d)

func _key()->String:
	return "query" if filtered_view=="players" else filtered_view+"_query"

func _prepare()->void:
	var query:=str(opts.get(_key(),"")).strip_edges().to_lower()
	rows=[]
	match filtered_view:
		"teams","events":
			var is_team:=filtered_view=="teams"
			var group_key:="team" if is_team else "event"
			var all:bool=maps.size()==int(counts.results)
			var groups:=Scene.archive_groups(host,group_key) if all else Stats.groups(maps,group_key)
			for g in groups:
				var caption:=Names.club_display_name(str(g.name)) if is_team else str(g.name)
				if query.is_empty() or caption.to_lower().contains(query) or str(g.name).to_lower().contains(query):
					rows.append(g)
		"results":
			for entry in maps:
				if not query.is_empty():
					var haystack:=" ".join([Names.club_display_name(str(entry.a)),Names.club_display_name(str(entry.b)),entry.a,entry.b,entry.event,entry.map])
					if not haystack.to_lower().contains(query):continue
				rows.append(entry)
			rows.sort_custom(func(a:Dictionary,b:Dictionary):return int(a.day)>int(b.day) if int(a.day)!=int(b.day) else int(a.id)>int(b.id))
		"roster":
			var club:=str(opts.get("roster_club",""))
			var role:=str(opts.get("roster_role",""))
			var clubs:Dictionary={}
			var base:=Stats.roster(host.career)
			var index:=Scene.player_index(host)
			for p in base:
				clubs[str(p.team)]=true
				if not club.is_empty() and club!=str(p.team): continue
				if not role.is_empty() and role!=Roles.recorded(p): continue
				if not query.is_empty() and not (" ".join([p.name,p.team,Names.club_display_name(str(p.team))])).to_lower().contains(query): continue
				# Roster identity and role are current. Match totals are historical.
				var item:Dictionary=p.duplicate()
				item.merge(index.get(p.id,{}),false)
				rows.append(item)
			counts.roster_clubs=clubs.keys()
			counts.roster_total=base.size()
		_:
			rows=Scene.ranked_players(host,maps,opts)
			if opts.get("ascending",false):rows.reverse()
	var sort_key:=str(opts.get("sort_"+filtered_view,""))
	if not sort_key.is_empty() and filtered_view in ["roster","teams","events"]:
		var asc:=bool(opts.get("ascending_"+filtered_view,false))
		rows.sort_custom(func(a:Dictionary,b:Dictionary):
			var x:=_value(a,sort_key)
			var y:=_value(b,sort_key)
			if x<0 or y<0:return x>y
			if is_equal_approx(x,y):return str(a.name)<str(b.name)
			return x<y if asc else x>y)
	opts.page=clampi(int(opts.page),0,maxi(0,ceili(float(rows.size())/page_size)-1))
	selected=int(opts.page)*page_size
	var choice:=str(opts.get("selection_"+filtered_view,""))
	if not choice.is_empty():
		for i in range(selected,mini(selected+page_size,rows.size())):
			if key_for(rows[i])==choice:
				selected=i
				break

func key_for(p:Dictionary)->String:
	return str(p.get("id",p.get("name","")))

func _value(p:Dictionary,k:String)->float:
	if k=="wr":return float(p.wins)/maxf(1.0,float(p.maps))
	if k=="people":return float(p.players.size())
	return float(p.get(k,-1))

func _queue_layout()->void:
	if pending:return
	pending=true
	_rebuild.call_deferred()

func _rebuild()->void:
	pending=false
	if not is_inside_tree() or size.x<100 or not is_instance_valid(host): return
	K.wipe(self)
	width=minf(size.x-104,2290)
	pad=(size.x-width)*0.5
	K.block(self,0,0,size.x,size.y,K.BG)
	_nav()
	_title()
	if article:return
	_filters()
	var y:=298.0
	var h:=minf(size.y-y-24,978)
	if rows.is_empty():
		_empty(y,h)
		return
	var aside:=clampf(width*0.282,486,612)
	var left:=width-aside-24
	var table:=K.block(self,pad,y,left,h,K.CARD,K.LINE,15)
	table.name="StatisticsTable"
	Grid.draw(self,table,left,h)
	var feature:=K.block(self,pad+left+24,y,aside,h,K.CARD,K.LINE,15)
	feature.name="StatisticsSelection"
	Detail.draw(self,feature,aside,h,rows[selected])

func _nav()->void:
	K.block(self,0,0,size.x,85,Color("#101a28"))
	K.block(self,0,84,size.x,1,K.LINE)
	var x:=pad
	K.icon(self,"brand",x,26,34,K.BLUE)
	K.txt(self,"HLTV",x+39,7,103,67,48,K.WHITE,true).add_theme_font_override("font",K.DISPLAY)
	x+=153
	K.block(self,x,23,1,39,K.LINE)
	x+=22
	for tab in Nav.TABS:
		# Results has a direct tab with an archive count below.
		if tab[0]=="RESULTS":continue
		var on:bool=tab[0]=="PRO_STATS"
		var w:=float(tab[2])
		var b:=K.btn(self,str(tab[1]),x,13,w,58,emit_action.bind("tab",{"key":"players"}) if on else Routes._route.bind(tab[0],{},host))
		b.accessibility_name=tab[1]
		K.txt(b,str(tab[1]),0,0,w,58,19,K.WHITE if on else K.MUTED,on,K.MID)
		if on: K.block(self,x+13,81,w-26,4,K.BLUE,K.CLEAR,2)
		x+=w+5
	x=pad+width-537
	K.block(self,x-18,23,1,39,K.LINE)
	for item in Nav.PERSONAL:
		var w:=float(item[3])
		var b:=K.btn(self,item[1],x,13,w,58,Routes._route.bind(item[0],{},host))
		b.accessibility_name=item[1]
		K.icon(b,item[2],13,18,22,K.MUTED)
		K.txt(b,item[1],46,0,w-48,58,18,K.INK)
		x+=w+6

func _title()->void:
	K.txt(self,"Статистика",pad,94,310,83,44,K.WHITE,true)
	var x:=pad+314
	var rail:=K.block(self,x,108,943,58,Color("#101b29"),K.LINE,11)
	rail.name="HLTVOverviewMetrics"
	x=6
	for item in TABS:
		var key:=str(item[0])
		var w:=float(item[2])
		var on:=key==active
		var b:=K.btn(rail,item[1],x,6,w,46,emit_action.bind("tab",{"key":key}),Color("#1c3c5d") if on else K.CLEAR,Color("#355f85") if on else K.CLEAR,8,Color("#203e5c"))
		b.name="ProStatsTab_"+key
		b.accessibility_name=str(item[1])
		if key=="roster":
			K.txt(b,item[1],0,0,w,46,18,K.WHITE if on else K.MUTED,on,K.MID)
			b.tooltip_text="Текущие действующие составы клубов"
		else:
			K.txt(b,item[1],13,0,w-76,46,18,K.WHITE if on else K.MUTED,on,K.MID)
			var count:=K.block(b,w-63,9,54,28,Color("#2a547b") if on else K.HIGH,K.CLEAR,6)
			count.name="HLTVOverviewMetric_"+key
			K.txt(count,str(counts[key]),0,0,54,28,16,K.WHITE if on else K.MUTED,true,K.MID)
			b.tooltip_text="Карт в архиве: "+str(counts.results) if key=="results" else str(item[1])+" в архиве: "+str(counts[key])
		x+=w+4
	var edge:=pad+width
	if not article and filtered_view=="players":
		var more:=bool(opts.expanded)
		var b:=K.btn(self,"Показатели KAST и HS%" if not more else "Вернуть базовые показатели",edge-238,113,238,48,emit_action.bind("columns"),K.SELECTED if more else K.CARD,K.LINE)
		b.accessibility_name=b.tooltip_text
		K.icon(b,"list",17,13,22,K.SKY)
		K.txt(b,"Обычная таблица" if more else "Больше столбцов",52,0,177,48,17,K.INK,true)
	elif article:
		K.txt(self,"Официальные матчи  /  Весь архив",edge-415,108,415,58,17,K.MUTED,false,K.END)
	else:
		K.txt(self,"Действующие контракты" if filtered_view=="roster" else "Архив официальных карт",edge-420,108,420,58,18,K.MUTED,false,K.END)

func _filters()->void:
	var bar:=K.block(self,pad,185,width,93,K.CARD,K.LINE,13)
	bar.name="HLTVListFiltersFrame"
	var w:=width-36
	var search_w:=w*0.222
	_field(bar,18,search_w)
	var x:=18+search_w+21
	var unit:=(w-search_w-185)/100.0
	if filtered_view=="roster":
		var teams:Array=[""]+counts.roster_clubs
		if not str(opts.get("roster_club","")) in teams:teams.append(str(opts.roster_club))
		_select(bar,x,unit*24,"roster_club","Команда",teams,_club_labels(teams))
		x+=unit*24+16
		var roles:Array=[""]+Roles.ROLES
		var labels:Array=["Все роли"]
		for r in Roles.ROLES:labels.append(Roles.title(r,true))
		_select(bar,x,unit*18,"roster_role","Роль",roles,labels)
		x+=unit*18+40
		K.txt(bar,"Клубов: %d    /    Игроков: %d"%[counts.roster_clubs.size(),counts.roster_total],x,22,width-158-x,48,17,K.MUTED)
	else:
		var tour:Array=[""]
		for g in Scene.archive_groups(host,"event"):
			if not str(g.name).is_empty():tour.append(str(g.name))
		var clubs:Array=[""]
		for g in Scene.archive_groups(host,"team"):clubs.append(str(g.name))
		var values:Array=[""]+BASE_MAPS
		var cache:=Scene.archive_cache(host)
		if not cache.has("map_filter_values"):
			for m in cache.valid:
				if not m.map in values:values.append(m.map)
			cache.map_filter_values=values.slice(1)
		else:values=[""]+cache.map_filter_values
		# Preserve a selected option if a rolling archive no longer contains it.
		for control in [["event",tour],["team",clubs],["map",values]]:
			if not opts[control[0]] in control[1]:control[1].append(opts[control[0]])
		var events:=tour.duplicate()
		events[0]="Все турниры"
		var names:Array=["Все карты"]
		for item in values.slice(1):names.append(str(item).capitalize())
		var min_maps:Array=[1,5,10,25,50,100,250]
		var specs:Array=[
			["event","Турнир",tour,events,23],["team","Команда",clubs,_club_labels(clubs),21],
			["days","Период",[0,30,90,180,365],["Вся история","30 дней","90 дней","180 дней","365 дней"],16],
			["tier","Уровень",["","T1","T2","T3"],["Все тиры","T1","T2","T3"],12],
			["map","Карта",values,names,15]]
		if filtered_view=="players":specs.append(["min","Мин. карт",min_maps,min_maps,9])
		else:unit*=96.0/87.0
		for spec in specs:
			var sw:=floorf(unit*float(spec[4]))
			_select(bar,x,sw,spec[0],spec[1],spec[2],spec[3])
			x+=sw+12
	var clear:=K.btn(bar,"Сбросить фильтры и поиск",width-142,34,124,44,emit_action.bind("reset"),K.HIGH,K.LINE)
	clear.accessibility_name=clear.tooltip_text
	K.icon(clear,"refresh",11,12,19,K.MUTED)
	K.txt(clear,"Сбросить",38,0,85,44,16,K.INK,true)

func _club_labels(clubs:Array)->Array:
	var names:Array=["Все команды"]
	for tag in clubs.slice(1):names.append(Names.club_display_name(str(tag)))
	return names

func _field(bar:Control,x:float,w:float)->void:
	K.txt(bar,"Поиск",x+1,6,w,26,15,K.MUTED,true)
	search=LineEdit.new()
	search.name="HLTVRosterSearch" if filtered_view=="roster" else "HLTVSearch"
	search.text=str(opts.get(_key(),""))
	search.placeholder_text=SEARCH.get(filtered_view,"Поиск")
	search.clear_button_enabled=true
	search.accessibility_name=search.placeholder_text
	search.tooltip_text="Нажмите Enter или кнопку поиска"
	search.add_theme_font_override("font",K.REG)
	search.add_theme_font_size_override("font_size",18)
	search.add_theme_color_override("font_color",K.WHITE)
	search.add_theme_color_override("font_placeholder_color",K.DIM)
	for st in ["normal","focus"]:
		var shape:=K.skin(K.BG,K.SKY if st=="focus" else K.LINE,8)
		shape.content_margin_left=15
		shape.content_margin_right=12
		search.add_theme_stylebox_override(st,shape)
	bar.add_child(search)
	K.place(search,x,34,w-56,44)
	search.text_submitted.connect(_submit)
	search.text_changed.connect(_text_changed)
	if restore_search:
		restore_search=false
		search.grab_focus.call_deferred()
	var b:=K.btn(bar,"Найти",x+w-49,34,49,44,_find,K.SELECTED,Color("#345674"),8,Color("#24486a"))
	b.accessibility_name="Найти"
	K.icon(b,"search",13,11,22,K.SKY)

func _text_changed(s:String)->void:
	if s.is_empty() and not str(opts.get(_key(),"")).is_empty():
		restore_search=true
		_submit("")

func _find()->void:
	if is_instance_valid(search):_submit(search.text)

func _submit(s:String)->void:
	emit_action("filter",{"key":_key(),"value":s.strip_edges()})

func _select(bar:Control,x:float,w:float,key:String,label:String,values:Array,labels:Array)->void:
	K.txt(bar,label,x+1,6,w,26,15,K.MUTED,true)
	var field:=OptionButton.new()
	field.name="ProStatsFilter_"+key
	field.accessibility_name=label
	field.fit_to_longest_item=false
	field.clip_text=true
	field.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	field.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for st in ["normal","hover","focus","pressed"]:
		var shape:=K.skin(K.DARK if st=="normal" else K.HIGH,K.LINE if st=="normal" else K.SKY,8)
		shape.content_margin_left=14
		shape.content_margin_right=12
		field.add_theme_stylebox_override(st,shape)
	field.add_theme_font_override("font",K.REG)
	field.add_theme_font_size_override("font_size",17)
	field.add_theme_color_override("font_color",K.WHITE)
	field.add_theme_constant_override("h_separation",10)
	var pop:=field.get_popup()
	pop.add_theme_font_override("font",K.REG)
	pop.add_theme_font_size_override("font_size",17)
	pop.add_theme_constant_override("v_separation",11)
	pop.add_theme_stylebox_override("panel",K.skin(K.CARD,K.LINE,8))
	pop.add_theme_stylebox_override("hover",K.skin(K.SELECTED,K.CLEAR,5))
	for i in values.size():
		field.add_item(str(labels[i]))
		pop.set_item_tooltip(i,str(labels[i]))
		if i>0 and key in ["team","roster_club"]:Art.club_option(field,i,str(values[i]))
	field.select(maxi(0,values.find(opts.get(key))))
	field.tooltip_text=label+": "+str(labels[field.selected])
	bar.add_child(field)
	K.place(field,x,34,w,44)
	field.item_selected.connect(_filter.bind(key,values))

func _filter(idx:int,key:String,values:Array)->void:
	if idx>=0 and idx<values.size():emit_action("filter",{"key":key,"value":values[idx]})

func _empty(y:float,h:float)->void:
	var panel:=K.block(self,pad,y,width,h,K.CARD,K.LINE,15)
	var empty_archive:=int(counts.results)==0 and filtered_view!="roster"
	var middle:=width*0.5
	var mid:=h*0.45
	K.icon(panel,"calendar" if empty_archive else "search",middle-29,mid-98,58,K.SKY)
	K.txt(panel,"В архиве пока нет официальных карт" if empty_archive else "Нет совпадений",28,mid-12,width-56,56,33,K.WHITE,true,K.MID)
	var hint:="Карты появятся после первых официальных матчей. Старые игры без протоколов не учитываются." if empty_archive else "Измените запрос или сбросьте фильтры, чтобы показать весь список."
	if filtered_view=="roster" and int(counts.roster_total)==0:
		hint="Пока нет подтверждённых действующих контрактов."
	K.txt(panel,hint,36,mid+48,width-72,46,19,K.MUTED,false,K.MID)
	var b:=K.btn(panel,"Открыть составы" if empty_archive else "Сбросить фильтры",middle-139,mid+120,278,54,emit_action.bind("tab",{"key":"roster"}) if empty_archive else emit_action.bind("reset"),K.SELECTED,K.BLUE)
	b.accessibility_name=b.tooltip_text
	K.txt(b,b.tooltip_text,0,0,278,54,18,K.WHITE,true,K.MID)
