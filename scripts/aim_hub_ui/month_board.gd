extends "res://scripts/aim_ladder_ui.gd"
## Monthly-only presentation adapter. Reuse lifetime panel/cell primitives and
## palette without touching the lifetime screen, Elo or competition ledgers.
const Dates=preload("res://scripts/career_dates.gd")
const Monthly=preload("res://scripts/aim_monthly.gd")
const MEDALS=[Color("#ffd177"),Color("#c7d9f0"),Color("#eca379")]
const OWN=Color("#332820")

static func rail_width(room:Vector2)->int:
	return roundi(clampf(room.x*0.235,364,520)) if room.x>=1450 else 0

static func height_for(room:Vector2)->int:
	return 60 if room.y>=980 else 54

func frame(parent:Control,x:int=0,y:int=0)->VBoxContainer:
	var b:=_box(parent,PANEL,x,y,true)
	b.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.get_parent().size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	return b

func band(parent:Control,fill:Color,x:int,y:int)->VBoxContainer:
	return _box(parent,fill,x,y)

func title(parent:Control,caption:String,px:int=19,tint:Color=INK,bold:bool=true)->Label:
	return _text(parent,caption,px,tint,bold)

func fixed(parent:Control,caption:String,w:float,tint:Color=DIM,px:int=16,bold:bool=false)->Label:
	return _cell(parent,caption,w,tint,px,bold)

func person_row(parent:Control,own:bool,h:int)->HBoxContainer:
	var strip:=_box(parent,OWN if own else PANEL,8,0)
	var skin:StyleBoxFlat=strip.get_parent().get_theme_stylebox("panel")
	skin.border_width_bottom=1
	if own:
		skin.border_width_left=4
		skin.border_color=AMBER
	var row:HBoxContainer=hub.row(strip,0)
	row.custom_minimum_size.y=h
	return row

static func monthly_widths(width:float,closed:bool)->Dictionary:
	if width<880:
		return {"rank":48,"role":0,"elo":75,"played":63,"wins":38,"losses":38,"winrate":80,"prize":59}
	var f:=clampf(width/1440.0,0.66,1.23)
	return {"rank":maxi(48,roundi(86*f)),"role":roundi(171*f) if not closed and width>=1120 else 0,
		"elo":maxi(80,roundi(140*f)),"played":maxi(62,roundi(125*f)),"wins":maxi(38,roundi(98*f)),
		"losses":maxi(38,roundi(129*f)),"winrate":maxi(78,roundi(173*f)),"prize":maxi(64,roundi(117*f))}

func my_place(ui,parent:Control,m:Dictionary,wide:bool,jump:Callable)->void:
	var card:=frame(parent,22 if wide else 16,18 if wide else 8) if wide else band(parent,PANEL,16,7)
	card.name="AimMonthlyStanding"
	card.add_theme_constant_override("separation",11 if wide else 5)
	var heading:HBoxContainer=hub.row(card,8)
	_text(heading,"Твоё место",17,DIM,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var own:Dictionary=m.own
	var rank:=int(own.get("_monthly_rank",0))
	if rank>0:_text(heading,"из %d"%int(m.total),16,DIM)
	var host:BoxContainer=hub.column(card,10) if wide or Layout.workspace_size(ui).x<760 else hub.row(card,12)
	_text(host,"#%d"%rank if rank else "Без места",36 if wide else 23,AMBER,true)
	var numbers:HBoxContainer=hub.row(host,10)
	for data in [["Elo месяца",str(int(own.get("elo",0)))],["Дуэли",str(int(own.get("played",0)))],["Приз","$%d"%Monthly.prize(rank)]]:
		var col:VBoxContainer=hub.column(numbers,2)
		_text(col,data[0],15,DIM)
		_text(col,data[1],22,INK,true)
	if wide:
		if rank>0:
			var w:=int(own.get("wins",0))
			var l:=int(own.get("losses",0))
			var ratio:HBoxContainer=hub.row(card,8)
			_text(ratio,"В / П   ·   %d / %d"%[w,l],16,DIM).size_flags_horizontal=Control.SIZE_EXPAND_FILL
			_text(ratio,hub.winrate(w,int(own.get("played",0))),17,INK,true)
			if w+l>0:hub.result_ribbon(card,w,l,6)
		else:
			card.add_child(hub.label("Сыграй рейтинговую дуэль, чтобы получить место. Месячный Elo начинается с нуля.",15,DIM,true))
	var action:Button
	if rank>0:
		var visible:bool=int(m.own_index)>=int(m.first) and int(m.own_index)<int(m.last)
		action=hub.action(card if wide else host,"На этой странице" if visible else "К моему месту",jump.bind("you"),true,false,44)
		action.name="AimMonthlyMyRank"
		action.disabled=visible
	else:
		action=hub.action(card if wide else host,"Перейти к дуэлям",Callable(ui,"_aim_switch_tab").bind("DUELS"),true,false,44)
		action.name="AimMonthlyOpenDuels"
		action.disabled=ui.activity_busy or ui.match_busy
	if not wide:
		action.custom_minimum_size.x=180
		action.size_flags_vertical=Control.SIZE_SHRINK_CENTER

func benchmarks(ui,side:Control,ranks:Array,active:Dictionary,s:Dictionary,m:Dictionary,jump:Callable,archive:Callable)->void:
	var card:=frame(side,22,16)
	card.name="AimMonthlyTargets"
	card.add_theme_constant_override("separation",8)
	var line:HBoxContainer=hub.row(card,8)
	_text(line,"Ориентиры",22,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_text(line,"Фонд $%d"%Monthly.FUND,16,MEDALS[0],true)
	_text(card,"Elo месяца на призовых местах",16,DIM)
	var high:=maxi(1,int(ranks[0].elo)) if not ranks.is_empty() else 1
	for i in Monthly.PRIZES.size():
		var e:Dictionary=ranks[i] if i<ranks.size() else {}
		var r:HBoxContainer=hub.row(card,9)
		var n:Button=hub.action(r,"#%d"%(i+1),jump.bind(str(e.get("id",""))),false,false,35)
		n.name="AimMonthlyTarget%d"%(i+1)
		n.custom_minimum_size.x=55
		n.size_flags_horizontal=Control.SIZE_FILL
		n.disabled=e.is_empty()
		n.tooltip_text="К месту №%d в таблице"%(i+1)
		var who:VBoxContainer=hub.column(r,0)
		who.size_flags_stretch_ratio=1.4
		if e.is_empty():who.add_child(hub.label("Свободно",15,DIM))
		else:hub.profile_link(ui,who,str(e.id),str(e.name),16,INK)
		who.add_child(hub.label("Приз $%d"%int(Monthly.PRIZES[i]),14,MEDALS[i] if i<3 else DIM))
		var bar:ProgressBar=hub.meter(r,float(e.get("elo",0)),high,7)
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		_cell(r,str(int(e.elo)) if not e.is_empty() else "—",53,INK,17,true)
	var own:Dictionary=m.own
	if int(own.get("_monthly_rank",0))>5 and ranks.size()>=5:
		hub.line(card,"До 5-го места","%d Elo"%maxi(0,int(ranks[4].elo)-int(own.elo)),AMBER)
	var calendar:=frame(side,22,12)
	calendar.name="AimMonthlyArchiveShortcut"
	calendar.add_theme_constant_override("separation",7)
	_text(calendar,Dates.month_title(int(active.start),ui.ui_language),19,INK,true)
	hub.line(calendar,"Рейтинговые дуэли",str(int(active.matches)),INK)
	var d:=maxi(0,int(active.end)-int(ui.career.day)+1)
	var total:=int(active.end)-int(active.start)+1
	hub.line(calendar,"Осталось дней","%d / %d"%[d,total],AMBER)
	hub.meter(calendar,float(d),float(total),5)
	hub.line(calendar,"Заработано за карьеру","$%d"%int(s.get("earned",{}).get("you",0)),MEDALS[0])
	var to_archive:Button=hub.action(calendar,"Прошлые месяцы  →",archive,false,false,35)
	to_archive.name="AimMonthlyOpenArchive"
