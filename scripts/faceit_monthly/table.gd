extends VBoxContainer
## Stateful presentation only. The official rank/prize travels with an entry
## even when the table is searched or sorted. Never sort the live / frozen arrays.
const U = preload("res://scripts/faceit_monthly/kit.gd")
const R = U.R
const PAGE := 10
const TITLES := ["Место","Игрок","ELO","До лидера","Победы","Матчи","Винрейт","Приз"]
const KEYS := ["RANK","","ELO","","WINS","PLAYED","WR","PRIZE"]
const WIDTHS := [66,182,100,92,81,78,92,90]
var ui
var rows:Array
var available:Array
var ctx:Dictionary
var rank_by_id:Dictionary={}
var live:=true
var legacy:=false
var list:VBoxContainer
var table_scroll:ScrollContainer
var top:HBoxContainer
var nav:Control
var search:LineEdit
var caption:Label
var compact:=false

func setup(host,official:Array,people:Array,context:Dictionary,is_live:bool,old:bool,width:float)->void:
	ui=host;rows=official;available=people;ctx=context;live=is_live;legacy=old;compact=width<830
	for i in rows.size():rank_by_id[str(rows[i].get("id",""))]=int(rows[i].get("rank",i+1))
	name="MonthlyLadderBoard";R.exact(self);size_flags_horizontal=Control.SIZE_EXPAND_FILL;add_theme_constant_override("separation",6)
	var header:BoxContainer=U.column(self,5) if compact else U.row(self,8)
	var titles:=U.column(header,0)
	U.label(ui,titles,"Таблица лидеров",21,U.TEXT,true)
	caption=R.label("",13,U.MUTED);titles.add_child(caption);caption.name="MonthlyTableCaption"
	search=LineEdit.new();R.exact(search);search.name="MonthlySearchInput";search.placeholder_text="Найти по нику или ID"
	search.clear_button_enabled=true;search.custom_minimum_size=Vector2(230,41)
	search.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	search.add_theme_font_override("font",R.FONT);search.add_theme_font_size_override("font_size",16)
	for state in ["normal","focus"]:
		var box:=U.skin(U.FIELD,R.AMBER if state=="focus" else U.EDGE,5,10,5);box.content_margin_left=38;search.add_theme_stylebox_override(state,box)
	search.add_theme_color_override("font_color",R.PAPER);search.add_theme_color_override("font_placeholder_color",R.MUTED)
	var loupe:=R.Art.view(R.SEARCH_ICON,Vector2(20,20));loupe.mouse_filter=Control.MOUSE_FILTER_IGNORE;R.place(loupe,search,10,10,20,20)
	header.add_child(search)
	table_scroll=ScrollContainer.new();R.exact(table_scroll);table_scroll.name="MonthlyTableScroll"
	table_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;table_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;add_child(table_scroll)
	list=U.column(table_scroll,3);list.custom_minimum_size.x=805 if legacy else 905
	nav=R.flow(self,not compact,5);nav.name="MonthlyNavigation"
	search.text=str(ui.get_meta("monthly_ladder_search",""))
	search.text_changed.connect(func(t:String):
		ui.set_meta("monthly_ladder_search",t);ui.set_meta("monthly_ladder_page",0);render())
	search.tooltip_text="Поиск по всем игрокам, в том числе не прошедшим допуск"
	render()

func clear(p:Control)->void:
	for c in p.get_children():p.remove_child(c);c.queue_free()

func known(e:Dictionary,k:String)->bool:
	return e.has(k) and (e[k] is float or e[k] is int)
func rank_of(e:Dictionary)->int: return int(e.get("rank",rank_by_id.get(str(e.get("id","")),0)))
func key(e:Dictionary,mode:String)->float:
	if mode=="RANK":return float(rank_of(e)) if rank_of(e)>0 else -1.0
	if mode=="WR":return float(e.wins)/float(e.played) if known(e,"wins") and known(e,"played") and int(e.played)>0 else -1.0
	var field:=mode.to_lower()
	return float(e[field]) if known(e,field) else -1.0

func projection(query:String,order:String)->Array:
	var source:Array=rows if query.is_empty() else available
	if query.is_empty() and order=="RANK":return rows
	var result:Array=[]
	for e:Dictionary in source:
		if query.is_empty() or str(e.get("name","")).to_lower().contains(query) or str(e.get("id","")).to_lower().contains(query):result.append(e)
	var mode:=order.trim_prefix("-");var ascending:=mode=="RANK"
	if order.begins_with("-"):ascending=not ascending
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if not query.is_empty():
			var ax:=query in [str(a.get("name","")).to_lower(),str(a.get("id","")).to_lower()]
			var bx:=query in [str(b.get("name","")).to_lower(),str(b.get("id","")).to_lower()]
			if ax!=bx:return ax
		var av:=key(a,mode);var bv:=key(b,mode)
		if av!=bv:
			if av<0 or bv<0:return av>=0
			return av<bv if ascending else av>bv
		var ar:=rank_of(a);var br:=rank_of(b)
		if ar!=br:return ar<br if ar>0 and br>0 else ar>0
		return str(a.get("id",""))<str(b.get("id","")))
	return result

func band(fill:Color,border:Color,height:int)->HBoxContainer:
	var v:=U.panel(list,fill,border,6,2);var h:=U.row(v,1);h.custom_minimum_size.y=height;return h
func slot(h:Control,i:int)->HBoxContainer:
	var x:=U.row(h,6);x.custom_minimum_size.x=WIDTHS[i]
	x.size_flags_stretch_ratio=[0.70,2.50,1.20,1.0,0.96,0.92,1.02,1.0][i]
	x.alignment=BoxContainer.ALIGNMENT_BEGIN if i==1 else BoxContainer.ALIGNMENT_CENTER
	return x
func number(parent:Control,t:String,ink:Color,px:int=15,strong:bool=false)->Label:
	var l:=R.label(t,px,ink,strong,HORIZONTAL_ALIGNMENT_CENTER);l.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(l);return l
func header(order:String)->void:
	var head:=band(R.HEAD,U.EDGE,30)
	for i in TITLES.size():
		if legacy and i==3:continue
		var h:=slot(head,i);var mode:=str(KEYS[i]);var selected:=not mode.is_empty() and order.trim_prefix("-")==mode
		if mode.is_empty():
			var lab:=R.label(TITLES[i],12,R.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT if i==1 else HORIZONTAL_ALIGNMENT_CENTER)
			lab.size_flags_horizontal=Control.SIZE_EXPAND_FILL;h.add_child(lab)
		else:
			var asc:bool=(mode=="RANK")!=order.begins_with("-")
			var t:=str(TITLES[i])+((" ↑" if asc else " ↓") if selected else "")
			var b:=R.button(h,t,func():
				ui.set_meta("monthly_ladder_order",("-"+mode if selected and order==mode else mode));ui.set_meta("monthly_ladder_page",0);render()
				var again:=list.find_child("MonthlySort"+mode,true,false) as Button
				if is_instance_valid(again):again.grab_focus(),"MonthlySort"+mode,1,24,"selected" if selected else "header")
			b.tooltip_text="Сортировать: "+str(TITLES[i]);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.add_theme_font_size_override("font_size",14)

func entry(e:Dictionary,i:int,searched:bool)->void:
	var own:=str(e.get("id",""))=="you";var rank:=rank_of(e);var id:=str(e.get("id",""))
	var h:=band(Color("#2b231e") if own else (Color("#191d22") if i%2==0 else Color("#1c2025")),Color("#935930") if own else U.EDGE,45)
	h.name="MonthlyRank%d"%rank if rank>0 else "MonthlyCandidate%d"%i;h.set_meta("row_id",id);h.set_meta("official_rank",rank)
	var pos:=slot(h,0)
	var color:Color=R.AMBER if own else [U.GOLD,U.TEXT,Color("#dbaa85")][rank-1] if rank in [1,2,3] else R.MUTED
	if searched and rank>0 and rank<=rows.size():
		var b:=R.button(pos,"#%d"%rank,func():U.official_position(ui,rank),"MonthlyRankLink%d"%rank,1,27,"outline");b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.tooltip_text="Показать официальное место"
	else:number(pos,"#%d"%rank if rank>0 else "—",color,17,rank>0)
	var who:=slot(h,1);U.portrait(ui,who,id,34)
	var info:=U.column(who,0);info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var b:=U.profile(ui,info,e,15,ctx);b.name="MonthlyProfile"+str(rank if rank>0 else i+1)
	var role:=U.RoleDisplay.preferred(e)
	var detail:=U.status(e) if searched and rank<=0 else role
	if searched and bool(e.get("partial",false)) and rank<=0 and e.get("status","")=="MATCHES":
		detail="Не менее %d матчей · допуск не подтверждён"%int(e.get("played",0))
	var note:=R.label(detail,11,R.GOLD if searched and rank<=0 else R.MUTED);note.tooltip_text=detail;info.add_child(note)
	var elo:=slot(h,2)
	if known(e,"elo") and int(e.elo)>0:
		elo.add_child(U.LevelBadge.make(int(e.elo),true,27))
		var value:=R.label(str(int(e.elo)),16,R.ORANGE,true);value.name="MonthlyRowElo"
		value.custom_minimum_size.x=ceilf(value.get_theme_font("font").get_string_size(value.text,HORIZONTAL_ALIGNMENT_LEFT,-1,value.get_theme_font_size("font_size")).x)+2
		elo.add_child(value)
	else:number(elo,"—",R.MUTED)
	if not legacy:
		var diff:="—"
		if rank>1 and not rows.is_empty() and known(e,"elo") and known(rows[0],"elo"):diff="%+d"%(int(e.elo)-int(rows[0].elo))
		number(slot(h,3),diff,R.MUTED)
	for j in [4,5]:
		var k:=str(KEYS[j]).to_lower();number(slot(h,j),str(int(e[k])) if known(e,k) else "—",R.PAPER)
	var wr:=key(e,"WR")
	number(slot(h,6),"%d%%"%roundi(wr*100) if wr>=0 else "—",R.MUTED if wr<0 else R.GREEN if wr>=0.55 else R.RED if wr<0.45 else R.PAPER,14,true)
	var prize:=int(e.get("prize",0))
	number(slot(h,7),U.cash(prize) if prize>0 else "—",R.GOLD if prize>0 else R.MUTED,16,prize>0)

func move_page(page:int,target:String)->void:
	ui.set_meta("monthly_ladder_page",page);render()
	var again:=nav.find_child(target,true,false) as Button
	if is_instance_valid(again) and not again.disabled:again.grab_focus()
	else:search.grab_focus()

func render()->void:
	if not is_instance_valid(list):return
	clear(list);clear(nav)
	var query:=search.text.strip_edges().to_lower();var order:=str(ui.get_meta("monthly_ladder_order","RANK"))
	var view:=projection(query,order)
	var pages:=maxi(1,ceili(float(view.size())/PAGE));var page:=clampi(int(ui.get_meta("monthly_ladder_page",0)),0,pages-1)
	ui.set_meta("monthly_ladder_page",page)
	caption.text=("По запросу: %d · включая игроков вне зачёта"%view.size()) if not query.is_empty() else ("В зачёте: %d"%rows.size()+("  ·  Топ-10 от %d ELO"%int(rows[9].elo) if rows.size()>=10 and not legacy and known(rows[9],"elo") else ""))
	caption.tooltip_text=caption.text;header(order)
	var start:=page*PAGE;var end:=mini(view.size(),start+PAGE)
	for i in range(start,end):entry(view[i],i,not query.is_empty())
	if view.is_empty():
		var msg:="Ник или ID не найден" if not query.is_empty() else "Пока никто не прошёл допуск" if live else "Допущенные игроки не записаны"
		var empty:=U.panel(list,U.FIELD,U.EDGE,18,20);empty.name="MonthlyTableEmpty";U.label(ui,empty,msg,20,R.PAPER,true)
		U.label(ui,empty,"Попробуйте другой запрос или очистите поиск." if not query.is_empty() else ("Нужно завершить %d рейтинговых матчей на основном аккаунте."%U.L.MIN_MATCHES) if live else "Показаны только данные архива.",14,R.MUTED)
	if query.is_empty() and rows.size()<U.L.PRIZES.size():
		U.label(ui,list,"Свободных призовых мест: %d. За них выплата не начисляется."%(U.L.PRIZES.size()-rows.size()),13,R.MUTED)
	var prev:=R.button(nav,"‹ Назад",func():move_page(page-1,"MonthlyPreviousPage"),"MonthlyPreviousPage",85);prev.disabled=page<=0
	var n:=R.label("Стр. %d / %d   ·   %d–%d из %d"%[page+1,pages,start+1 if end>0 else 0,end,view.size()],13,R.PAPER,true)
	n.custom_minimum_size=Vector2(165,34);n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;nav.add_child(n)
	var next:=R.button(nav,"Далее ›",func():move_page(page+1,"MonthlyNextPage"),"MonthlyNextPage",85,32,"accent");next.disabled=page+1>=pages
	if pages>1:
		var spin:=SpinBox.new();R.exact(spin);spin.name="MonthlyPageJump";spin.min_value=1;spin.max_value=pages;spin.step=1;spin.value=page+1
		spin.custom_minimum_size=Vector2(69,34);spin.tooltip_text="Номер страницы";nav.add_child(spin)
		spin.get_line_edit().add_theme_stylebox_override("normal",U.skin(U.FIELD,U.EDGE,5,7,3))
		R.button(nav,"Перейти",func():move_page(int(spin.value)-1,"MonthlyGo"),"MonthlyGo",80)

