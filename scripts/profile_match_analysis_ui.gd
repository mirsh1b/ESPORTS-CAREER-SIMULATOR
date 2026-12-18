extends RefCounted
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const RoleDisplay = preload("res://scripts/role_choice.gd")
const Editorial = preload("res://scripts/profile_editorial.gd")

const World = preload("res://scripts/faceit_world.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Board = preload("res://scripts/news_match_scoreboard.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const UI = preload("res://scripts/interface_ui.gd")
const WHITE := Color("#e8e8eb")
const MUTED := Color("#a1a1a8")
const ORANGE := Color("#ff793c")
const GREEN := Color("#61d66c")
const RED := Color("#f27479")

static func loc(_ui,ru: String,_en: String) -> String:
	return ru

static func number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

static func delta(p: Dictionary) -> Variant:
	if number(p.get("elo_delta_actual")): return int(p["elo_delta_actual"])
	if number(p.get("elo_before")) and number(p.get("elo_after")): return int(p["elo_after"])-int(p["elo_before"])
	# A legacy requested reward is not necessarily the actual change at the Elo floor.
	return null

static func signed(value: Variant) -> String:
	return "%+d"%int(value) if number(value) else "—"

static func delta_color(value: Variant) -> Color:
	return MUTED if not number(value) or int(value)==0 else GREEN if int(value)>0 else RED

static func metric(p: Dictionary,key: String,rounds: int) -> Variant:
	if key=="delta": return delta(p)
	if key=="adr": return float(p["damage"])/rounds if rounds>0 and number(p.get("damage")) else null
	if key=="hs": return 100.0*float(p["headshots"])/float(p["kills"]) if number(p.get("headshots")) and number(p.get("kills")) and float(p["kills"])>0 else null
	return p.get(key) if number(p.get(key)) else null

static func sorted(ui,team: Array,key: String,descending: bool,rounds: int) -> Array:
	var rows := team.duplicate()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var av: Variant = a.get("name",a.get("id","")) if key=="name" else (null if RoleDisplay.recorded(a)=="—" else RoleDisplay.recorded(a)) if key=="role" else Board.rating(ui.career,a)["elo"] if key=="elo" else metric(a,key,rounds)
		var bv: Variant = b.get("name",b.get("id","")) if key=="name" else (null if RoleDisplay.recorded(b)=="—" else RoleDisplay.recorded(b)) if key=="role" else Board.rating(ui.career,b)["elo"] if key=="elo" else metric(b,key,rounds)
		if key=="elo":
			if int(av)<=0: av=null
			if int(bv)<=0: bv=null
		if av==null or bv==null:
			if av!=bv: return av!=null
		elif av!=bv:
			return av>bv if descending else av<bv
		return str(a.get("id",""))<str(b.get("id","")))
	return rows

static func best(board: Array) -> Dictionary:
	var winner: Dictionary={}
	for p in board:
		if not number(p.get("rating")): continue
		if winner.is_empty() or float(p["rating"])>float(winner["rating"]) or (float(p["rating"])==float(winner["rating"]) and str(p["id"])<str(winner["id"])): winner=p
	return winner

static func label(parent: Control,message: String,px: int=14,tint: Color=WHITE) -> Label:
	var l := Label.new()
	l.text=message
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l

static func clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func selector(ui,parent: Control,board: Array,selected: String,callback: Callable,exclude: String="") -> OptionButton:
	var pick := OptionButton.new()
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(pick)
	for p in board:
		if str(p["id"])==exclude: continue
		pick.add_item(str(p.get("name",p["id"]))+" · "+RoleDisplay.recorded(p))
		pick.set_item_metadata(pick.item_count-1,p["id"])
		if str(p["id"])==selected: pick.select(pick.item_count-1)
	pick.item_selected.connect(func(i: int): callback.call(str(pick.get_item_metadata(i))))
	return pick

static func comparison(ui,parent: Control,board: Array,id: String,rounds: int) -> void:
	if board.size()<2:
		label(parent,"Полный состав недоступен.",14,MUTED)
		return
	var picks := HBoxContainer.new()
	parent.add_child(picks)
	var grid := VBoxContainer.new()
	var chosen := [id,""]
	for p in board:
		if str(p["id"])!=id: chosen[1]=str(p["id"]); break
	var refresh := func():
		clear(grid)
		var chosen_rows: Array=[]
		for who in chosen:
			for candidate in board:
				if str(candidate["id"])==who: chosen_rows.append(candidate); break
		if chosen_rows.size()!=2: return
		var headers := HBoxContainer.new()
		grid.add_child(headers)
		for p in chosen_rows:
			var panel := PanelContainer.new()
			panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			panel.add_theme_stylebox_override("panel",UI.surface(Color("#192b40"),Color("#395976"),5))
			headers.add_child(panel)
			var body := HBoxContainer.new()
			body.alignment=BoxContainer.ALIGNMENT_CENTER
			panel.add_child(body)
			var rating := Board.rating(ui.career,p)
			var elo := int(rating["elo"])
			if elo>0: body.add_child(Badge.make(elo,ui.ui_language=="ru",31.0))
			var text := VBoxContainer.new()
			text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			body.add_child(text)
			label(text,str(p.get("name",p["id"])),19,ORANGE)
			var role := RoleDisplay.recorded(p)
			label(text,role,13,RoleDisplay.ink(role)).tooltip_text=RoleDisplay.hint(role,ui.ui_language=="ru")
			label(text,(str(elo)+("*" if rating["current"] else "")+" ELO") if elo>0 else "ELO —",16)
		for pair in [["Δ ELO","delta"],["K","kills"],["D","deaths"],["A","assists"],["ADR","adr"],["HS%","hs"],["Rating","rating"]]:
			var line := PanelContainer.new()
			line.add_theme_stylebox_override("panel",UI.surface(Color("#192b40"),Color("#2b425b"),3))
			grid.add_child(line)
			var row := HBoxContainer.new()
			line.add_child(row)
			var values := [metric(chosen_rows[0],pair[1],rounds),metric(chosen_rows[1],pair[1],rounds)]
			for side in range(2):
				if side==1:
					var caption := label(row,pair[0],14,MUTED)
					caption.custom_minimum_size.x=96
					caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				var v: Variant=values[side]
				var better := number(v) and number(values[1-side]) and (float(v)<float(values[1-side]) if pair[1]=="deaths" else float(v)>float(values[1-side]))
				var message := "—"
				if number(v): message=signed(v) if pair[1]=="delta" else "%.2f"%float(v) if pair[1]=="rating" else "%.1f%%"%float(v) if pair[1]=="hs" else "%.1f"%float(v) if pair[1]=="adr" else str(int(v))
				var val := label(row,message,17,delta_color(v) if pair[1]=="delta" else GREEN if better else WHITE)
				val.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				val.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var selectors: Array[OptionButton]=[]
	var change := func(side: int,who: String):
		if who==chosen[1-side]: return
		chosen[side]=who
		for i in range(selectors.size()):
			for j in range(selectors[i].item_count): selectors[i].set_item_disabled(j,str(selectors[i].get_item_metadata(j))==chosen[1-i])
		refresh.call()
	var a := selector(ui,picks,board,chosen[0],func(who): change.call(0,who))
	a.name="MatchCompareA"
	selectors.append(a)
	var b := selector(ui,picks,board,chosen[1],func(who): change.call(1,who))
	b.name="MatchCompareB"
	selectors.append(b)
	parent.add_child(grid)
	change.call(0,chosen[0])

static func rounds_view(ui,parent: Control,card: Dictionary,side: int) -> void:
	var order := str(card.get("round_order",""))
	if order.is_empty():
		var note := label(parent,"Последовательность раундов не сохранена. Известен только итоговый счёт.",14,MUTED)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return
	var flow := HFlowContainer.new()
	parent.add_child(flow)
	var detail := Label.new()
	detail.name="MatchRoundDetail"
	detail.add_theme_font_size_override("font_size",22)
	var group := ButtonGroup.new()
	var a := 0
	var b := 0
	for i in range(order.length()):
		if order[i]==("A" if side==0 else "B"): a+=1
		else: b+=1
		var own := order[i]==("A" if side==0 else "B")
		var caption := "Раунд %d · %d:%d · %s"%[i+1,a,b,"Победа" if own else "Поражение"]
		var btn := Button.new()
		btn.name="MatchRound_%d"%(i+1)
		btn.text=str(i+1)
		btn.custom_minimum_size=Vector2(36,34)
		btn.toggle_mode=true
		btn.button_group=group
		btn.add_theme_color_override("font_color",GREEN if own else RED)
		btn.add_theme_stylebox_override("normal",UI.surface(Color("#203329") if own else Color("#392326"),GREEN.darkened(0.5) if own else RED.darkened(0.5),4))
		btn.add_theme_stylebox_override("pressed",UI.surface(Color("#36291f"),ORANGE,4))
		btn.tooltip_text=caption
		btn.pressed.connect(func(): detail.text=caption)
		flow.add_child(btn)
		if i==0: btn.set_pressed_no_signal(true); detail.text=caption
	parent.add_child(detail)

class EloGraph extends Control:
	var samples: Array=[]
	var low: float=0
	var high: float=1
	var hovered := -1

	func setup(recent: Array) -> void:
		custom_minimum_size=Vector2(0,112)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		mouse_filter=Control.MOUSE_FILTER_STOP
		for e in recent:
			samples.append(e.get("elo_after"))
		var known: Array=samples.filter(func(v): return (v is int or v is float) and is_finite(float(v)))
		if not known.is_empty():
			low=floorf(float(known.min())/25.0)*25.0-25.0
			high=ceilf(float(known.max())/25.0)*25.0+25.0
		queue_redraw()

	func _ready() -> void:
		resized.connect(queue_redraw)
		mouse_exited.connect(func(): hovered=-1; queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not samples.is_empty():
			hovered=clampi(roundi((event.position.x-48.0)/maxf(1.0,size.x-66.0)*maxf(1.0,samples.size()-1)),0,samples.size()-1)
			queue_redraw()

	func _point(i: int,v: float) -> Vector2:
		return Vector2(64.0+(size.x-82.0)*float(i)/maxf(1.0,samples.size()-1),16.0+(size.y-46.0)*(high-v)/maxf(1.0,high-low))

	func _get_tooltip(at_position: Vector2) -> String:
		if samples.is_empty(): return ""
		var i:=clampi(roundi((at_position.x-64.0)/maxf(1.0,size.x-82.0)*maxf(1.0,samples.size()-1)),0,samples.size()-1)
		var v: Variant=samples[i]
		return "#%d  ·  %d ELO"%[i+1,int(v)] if (v is int or v is float) and is_finite(float(v)) else ""

	func _draw() -> void:
		if size.x<80 or samples.is_empty(): return
		var font:=ThemeDB.fallback_font
		for i in range(3):
			var value:=lerpf(high,low,float(i)/2.0)
			var y:=_point(0,value).y
			draw_dashed_line(Vector2(64,y),Vector2(size.x-18,y),Color("#2e4862"),1.0,4.0)
			draw_string(font,Vector2(4,y+4),str(roundi(value)),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#9da5b0"))
		for i in range(samples.size()):
			var v: Variant=samples[i]
			if not ((v is int or v is float) and is_finite(float(v))): continue
			var point:=_point(i,float(v))
			if i>0:
				var prev: Variant=samples[i-1]
				if (prev is int or prev is float) and is_finite(float(prev)):
					var last:=_point(i-1,float(prev))
					var ink:=Color("#61d66c") if float(v)>=float(prev) else Color("#f27479")
					var base:=size.y-24.0
					if absf(point.x-last.x)>0.1 and minf(last.y,point.y)<base:
						draw_colored_polygon(PackedVector2Array([last,point,Vector2(point.x,base),Vector2(last.x,base)]),Color(ink,0.10))
					draw_line(last,point,Color(ink,0.16),6.0,true)
					draw_line(last,point,ink,2.6,true)
			draw_circle(point,3.0,Color("#ff9b60"),true,-1.0,true)
			if i==samples.size()-1 or i==hovered:
				draw_circle(point,6.0,Color("#ff793c"),false,1.5,true)
		if hovered>=0 and hovered<samples.size():
			var v: Variant=samples[hovered]
			if (v is int or v is float) and is_finite(float(v)):
				var pt:=_point(hovered,float(v))
				draw_dashed_line(Vector2(pt.x,8),Vector2(pt.x,size.y-24),Color("#b9a59a"),1.0,4.0)
				draw_circle(pt,4.0,Color.WHITE,true,-1.0,true)
		draw_string(font,Vector2(64,size.y-5),"#1",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#9da5b0"))
		if samples.size()>1: draw_string(font,Vector2(size.x-60,size.y-5),"#%d"%samples.size(),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#9da5b0"))

static func _elo_panel(parent: Control,fill: Color=Color("#191c21"),edge: Color=Color("#343942")) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style:=UI.surface(fill,edge,7)
	style.content_margin_left=8
	style.content_margin_right=8
	style.content_margin_top=5
	style.content_margin_bottom=5
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	panel.add_child(box)
	return box

static func _elo_tile(parent: Control,caption: String,value: String,tint: Color=WHITE,elo: int=0,ru: bool=true) -> void:
	var box:=_elo_panel(parent,Color("#17283d"),Color("#365473"))
	var accent:=Color("#ff793c") if elo>0 else tint if tint!=WHITE else Color("#69717e")
	var edge:=ColorRect.new()
	edge.color=accent
	edge.custom_minimum_size.y=2
	edge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(edge)
	label(box,caption,11,MUTED)
	var row:=HBoxContainer.new()
	box.add_child(row)
	if elo>0: row.add_child(Badge.make(elo,ru,31.0))
	var amount:=label(row,value,26,tint)
	amount.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	amount.size_flags_vertical=Control.SIZE_SHRINK_CENTER

static func _history_date(e: Dictionary) -> String:
	if not number(e.get("day")): return "—"
	var date:=Time.get_datetime_dict_from_unix_time(Calendar.EPOCH+(int(e["day"])-1)*86400)
	return "%02d.%02d.%04d"%[date["day"],date["month"],date["year"]]

static func _history_cell(parent: Control,message: String,width: int,tint: Color=WHITE) -> Label:
	var item:=label(parent,message,13,tint)
	item.custom_minimum_size=Vector2(width,25)
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	if width==0: item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	item.tooltip_text=message
	item.mouse_filter=Control.MOUSE_FILTER_STOP
	return item

static func _history_list(ui,parent: Control,recent: Array) -> void:
	var box:=_elo_panel(parent)
	var bar:=HBoxContainer.new()
	box.add_child(bar)
	var title:=label(bar,"ИСТОРИЯ МАТЧЕЙ",13,WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var previous:=Button.new()
	previous.text="‹"
	previous.name="EloHistoryPrevious"
	previous.custom_minimum_size.x=36
	bar.add_child(previous)
	var counter:=label(bar,"",12,MUTED)
	counter.custom_minimum_size.x=72
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next:=Button.new()
	next.text="›"
	next.name="EloHistoryNext"
	next.custom_minimum_size.x=36
	bar.add_child(next)
	var table:=VBoxContainer.new()
	table.add_theme_constant_override("separation",2)
	box.add_child(table)
	var state:={"page":0}
	var pages:=maxi(1,ceili(float(recent.size())/5.0))
	var refresh:=func():
		clear(table)
		counter.text="%d / %d"%[int(state["page"])+1,pages]
		previous.disabled=state["page"]==0
		next.disabled=int(state["page"])+1>=pages
		var head:=HBoxContainer.new()
		table.add_child(head)
		var spacer:=Control.new()
		spacer.custom_minimum_size.x=58
		head.add_child(spacer)
		_history_cell(head,"ДАТА · КАРТА",0,MUTED)
		for pair in [["СЧЁТ",82],["ДО",72],["ПОСЛЕ",72],["Δ ELO",72]]: _history_cell(head,pair[0],pair[1],MUTED)
		for i in range(recent.size()-1-int(state["page"])*5,maxi(-1,recent.size()-6-int(state["page"])*5),-1):
			var e: Dictionary=recent[i]
			var d: Variant=delta(e)
			var panel:=PanelContainer.new()
			panel.name="EloHistoryRow_%d"%i
			var result_color:=Editorial.outcome(e)
			var row_style:=Editorial.row_skin(result_color,i)
			row_style.content_margin_left=5
			row_style.content_margin_right=0
			row_style.content_margin_top=2
			row_style.content_margin_bottom=2
			panel.add_theme_stylebox_override("panel",row_style)
			table.add_child(panel)
			var row:=HBoxContainer.new()
			panel.add_child(row)
			var marker:=ColorRect.new()
			marker.color=result_color
			marker.custom_minimum_size.x=3
			marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
			row.add_child(marker)
			var thumb:=Art.view(Art.map_art(str(e.get("map",""))),Vector2(49,27))
			thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			row.add_child(thumb)
			_history_cell(row,_history_date(e)+"  ·  "+str(e.get("map","—")),0)
			_history_cell(row,str(e.get("score","—")),82,GREEN if e.get("won")==true else RED if e.get("won")==false else MUTED)
			for key in ["elo_before","elo_after"]: _history_cell(row,str(int(e[key])) if number(e.get(key)) else "—",72)
			var change:=_history_cell(row,signed(d),72,delta_color(d))
			var chip:=StyleBoxFlat.new()
			chip.bg_color=Color(delta_color(d),0.11)
			chip.set_corner_radius_all(3)
			change.add_theme_stylebox_override("normal",chip)
			change.add_theme_font_override("font",UI.strong_font(change.get_theme_font("font")))
	previous.pressed.connect(func(): state["page"]=maxi(0,int(state["page"])-1); refresh.call())
	next.pressed.connect(func(): state["page"]=mini(pages-1,int(state["page"])+1); refresh.call())
	refresh.call()

static func elo_history(ui,parent: Control,board: Array,id: String) -> void:
	if board.is_empty(): return
	var entries:=VBoxContainer.new()
	entries.add_theme_constant_override("separation",6)
	var top:=HBoxContainer.new()
	parent.add_child(top)
	var title:=label(top,"ДИНАМИКА ELO · ИСТОРИЯ АККАУНТА",15,ORANGE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var update:=func(who: String):
		clear(entries)
		var profile:=World.profile(ui.career,who)
		var h: Array=profile.get("history",[])
		var recent:=h.slice(maxi(0,h.size()-20))
		if recent.is_empty():
			label(entries,"История недоступна.",14,MUTED)
			return
		var known:=0
		var total:=0
		var wins:=0
		var losses:=0
		var after_values: Array=[]
		for e in recent:
			var d: Variant=delta(e)
			if number(d): known+=1; total+=int(d)
			if e.get("won")==true: wins+=1
			elif e.get("won")==false: losses+=1
			if number(e.get("elo_after")): after_values.append(int(e["elo_after"]))
		var tiles:=HBoxContainer.new()
		entries.add_child(tiles)
		_elo_tile(tiles,"ELO ПОСЛЕ МАТЧА",str(int(recent[-1]["elo_after"])) if number(recent[-1].get("elo_after")) else "—",ORANGE,int(recent[-1]["elo_after"]) if number(recent[-1].get("elo_after")) else 0,ui.ui_language=="ru")
		_elo_tile(tiles,"ИЗМЕНЕНИЕ · %d/%d"%[known,recent.size()],signed(total) if known>0 else "—",delta_color(total) if known>0 else MUTED)
		_elo_tile(tiles,"МАКС. ПОСЛЕ МАТЧА",str(after_values.max()) if not after_values.is_empty() else "—")
		_elo_tile(tiles,"ПОБЕДЫ / ПОРАЖЕНИЯ","%d / %d"%[wins,losses] if wins+losses>0 else "—",GREEN if wins>losses else RED if losses>wins else WHITE)
		var graph_box:=_elo_panel(entries,Color("#111e30"),Color("#365473"))
		var graph_head:=HBoxContainer.new()
		graph_box.add_child(graph_head)
		var graph_title:=label(graph_head,"ДИНАМИКА ELO  ·  %d МАТЧЕЙ"%recent.size(),13,WHITE)
		graph_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var form:=HBoxContainer.new()
		form.name="EloRecentForm"
		form.add_theme_constant_override("separation",3)
		graph_head.add_child(form)
		for i in range(recent.size()):
			var e: Dictionary=recent[i]
			var outcome: Variant=e.get("won")
			var mark:=ColorRect.new()
			mark.color=GREEN if outcome==true else RED if outcome==false else MUTED
			mark.custom_minimum_size=Vector2(8,12)
			mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			mark.mouse_filter=Control.MOUSE_FILTER_STOP
			mark.tooltip_text="%s · %s · %s"%[_history_date(e),str(e.get("map","—")),str(e.get("score","—"))]
			form.add_child(mark)
		if after_values.is_empty(): label(graph_box,"Нет сохранённых значений ELO.",13,MUTED)
		else:
			var graph:=EloGraph.new()
			graph.name="MatchEloGraph"
			graph.setup(recent)
			graph_box.add_child(graph)
		_history_list(ui,entries,recent)
	var pick:=selector(ui,top,board,id,update)
	pick.name="MatchEloHistoryPlayer"
	pick.custom_minimum_size=Vector2(220,32)
	pick.size_flags_horizontal=Control.SIZE_FILL
	parent.add_child(entries)
	update.call(id)
