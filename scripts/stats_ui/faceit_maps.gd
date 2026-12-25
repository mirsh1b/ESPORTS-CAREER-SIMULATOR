extends RefCounted
const E = preload("res://scripts/stats_ui/faceit_stats_elements.gd")
const Stats = preload("res://scripts/career_stats.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Details = preload("res://scripts/profile_match_details_ui.gd")
const Date = preload("res://scripts/match_datetime.gd")
const TW := 1251.0
const CW := 400.0

# Display only recorded map aggregates. Distinguish a tracked zero from
# missing fields/denominators; no reconstruction from career or sample form.
static func rows(career: Dictionary) -> Array:
	var source: Dictionary=career.get("map_stats",{}) if career.get("map_stats") is Dictionary else {}
	var result: Array=[]
	for i in Stats.MAPS.size():
		var map_name: String=Stats.MAPS[i]
		var raw: Dictionary=source.get(map_name,{}) if source.get(map_name,{}) is Dictionary else {}
		var played: int=int(raw["matches"]) if E.count(raw.get("matches")) else 0
		var wins: Variant=raw.get("wins")
		if not E.count(wins) or int(wins)>played or played<=0: wins=null
		var deaths: Variant=raw.get("deaths")
		var kills: Variant=raw.get("kills")
		var kd: Variant=float(kills)/float(deaths) if E.count(kills) and E.count(deaths) and int(deaths)>0 else null
		var wr: Variant=100.0*float(wins)/float(played) if wins!=null else null
		var safe:=Stats.safe_stats(raw)
		result.append({"map":map_name,"order":i,"played":played,"wins":wins,"losses":played-int(wins) if wins!=null else null,
			"wr":wr,"kd":kd,"adr":E.ratio(raw.get("damage"),raw.get("rounds")),
			"rating":E.ratio(raw.get("rating_sum"),raw.get("matches")),
			"ct":Stats.side_percent(safe,"ct").replace(".",",") if raw.has_all(["ct_wins","ct_rounds"]) else "—",
			"t":Stats.side_percent(safe,"t").replace(".",",") if raw.has_all(["t_wins","t_rounds"]) else "—"})
	result.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["played"])>int(b["played"]) if a["played"]!=b["played"] else int(a["order"])<int(b["order"]))
	return result

static func _top(data: Array,key: String) -> Dictionary:
	var best: Dictionary={}
	for row: Dictionary in data:
		var value: Variant=row.get(key)
		if not E.finite(value) or (key=="played" and int(value)<=0): continue
		if best.is_empty() or float(value)>float(best[key]): best=row
	return best

static func _summary_cell(parent: Control,index: int,r: Dictionary,tag: String,value: String,small: String,note: String,tint: Color,reference: float) -> void:
	var w:=reference/3.0
	var x:=w*index
	if index>0:E.rect(parent,Rect2(x,1,1,94),E.EDGE,reference)
	E.map_photo(parent,Rect2(x+18,16,110,64),str(r.get("map","")),reference)
	E.label(parent,Rect2(x+145,13,w-157,20),tag,11,E.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT,reference)
	var value_width:=maxf(60.0,minf(w-160.0,12.0+value.length()*14.0))
	E.label(parent,Rect2(x+145,35,value_width,29),value,24,tint,true,HORIZONTAL_ALIGNMENT_LEFT,reference)
	E.label(parent,Rect2(x+145+value_width,42,maxf(0.0,w-160.0-value_width),21),small,13,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,reference)
	E.label(parent,Rect2(x+145,62,w-157,23),note,12,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,reference)

static func _summary(parent: Control,data: Array,total: int,compact: bool) -> void:
	var most:=_top(data,"played")
	var best_wr:=_top(data,"wr")
	var best_kd:=_top(data,"kd")
	var box:=E.band(parent,96)
	box.name="FaceitStatsMapHighlights"
	var reference:=E.REF_WIDTH
	if compact:
		_summary_compact(box,data,total)
		return
	_summary_cell(box,0,most,"САМАЯ ПОПУЛЯРНАЯ КАРТА",E.title_case(str(most.get("map","—"))),str(most.get("played","—"))+" матчей" if not most.is_empty() else "",E.percent(most.get("played"),total)+" от учтённых матчей" if not most.is_empty() else "Нет матчей",E.TEXT,reference)
	_summary_cell(box,1,best_wr,"ЛУЧШИЙ ВИНРЕЙТ",E.number(best_wr.get("wr"),1)+("%" if not best_wr.is_empty() else ""),E.title_case(str(best_wr.get("map","—"))),"%d побед · %d матчей"%[best_wr["wins"],best_wr["played"]] if not best_wr.is_empty() else "Нет результатов",E.WIN,reference)
	_summary_cell(box,2,best_kd,"ЛУЧШИЙ K/D",E.number(best_kd.get("kd"),2),E.title_case(str(best_kd.get("map","—"))),"За учтённые матчи на карте",E.TEXT,reference)

static func _summary_compact(box: Control,data: Array,_total: int) -> void:
	var picks: Array=[_top(data,"played"),_top(data,"wr"),_top(data,"kd")]
	var tags: Array=["ПОПУЛЯРНАЯ КАРТА","ЛУЧШИЙ ВИНРЕЙТ","ЛУЧШИЙ K/D"]
	var width:=E.REF_WIDTH/3.0
	for i in range(3):
		var x:=width*i
		var item: Dictionary=picks[i]
		if i>0:E.rect(box,Rect2(x,2,1,92),E.EDGE)
		E.label(box,Rect2(x+20,10,width-40,20),tags[i],11,E.MUTED,true)
		var value:=E.title_case(str(item.get("map","—"))) if i==0 else E.number(item.get("wr" if i==1 else "kd"),1 if i==1 else 2)+("%" if i==1 and not item.is_empty() else "")
		E.label(box,Rect2(x+20,32,width-40,32),value,22,E.WIN if i==1 else E.TEXT,true)
		E.label(box,Rect2(x+20,66,width-40,19),str(item.get("played",0))+" матчей" if i==0 else E.title_case(str(item.get("map","—"))),12,E.MUTED)

static func _win_bar(parent: Control,r: Rect2,wr: Variant,reference: float) -> void:
	var base:=E.rect(parent,r,Color("#303238"),reference,3)
	if not E.finite(wr): return
	base.add_theme_stylebox_override("panel",E.skin(Color("#ae4249"),Color.TRANSPARENT,3,0))
	E.rect(base,Rect2(0,0,r.size.x*clampf(float(wr)/100.0,0.0,1.0),r.size.y),E.WIN,r.size.x,3)

static func _table(parent: Control,data: Array,tracked: int,total: int,compact: bool=false) -> void:
	var b:=E.band(parent,468)
	b.name="FaceitStatsMapTable"
	if parent is ScrollContainer:b.custom_minimum_size.x=E.lp(1050)
	E.label(b,Rect2(18,8,TW-290,40),"Статистика по картам",18,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,TW)
	E.label(b,Rect2(TW-275,12,257,32),"%d карт · %d / %d матчей"%[data.size(),tracked,total],12,E.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT,TW)
	E.rect(b,Rect2(0,55,TW,1),E.EDGE,TW)
	E.rect(b,Rect2(1,56,TW-2,39),Color("#15171a"),TW)
	var widths: Array=[222,138,130,185,96,98,105,117,124]
	var headers: Array=["КАРТА","МАТЧИ ↓","ПОБ. / ПОР.","ВИНРЕЙТ","K/D","ADR","RATING","CT WR","T WR"]
	var xs: Array=[18.0]
	for width: int in widths: xs.append(float(xs[-1])+width)
	for col in range(headers.size()):
		E.label(b,Rect2(xs[col],56,widths[col],38),headers[col],10,E.TEXT if col==1 else E.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT if col==0 else HORIZONTAL_ALIGNMENT_CENTER,TW)
	for i in range(data.size()):
		var d: Dictionary=data[i];var y:=95.0+i*68.0
		if i%2==0:E.rect(b,Rect2(1,y+1,TW-2,67),Color("#1b1d21"),TW)
		var art_w:=70.0 if compact else 82.0
		E.map_photo(b,Rect2(xs[0],y+11,art_w,46),d["map"],TW)
		E.label(b,Rect2(xs[0]+art_w+13,y+8,widths[0]-art_w-17,28),E.title_case(d["map"]),15,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,TW)
		E.label(b,Rect2(xs[0]+art_w+13,y+33,widths[0]-art_w-17,22),"CS2 · 5×5",11,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,TW)
		E.label(b,Rect2(xs[1],y+8,widths[1],27),str(d["played"]),16,E.TEXT,true,HORIZONTAL_ALIGNMENT_CENTER,TW)
		E.label(b,Rect2(xs[1],y+31,widths[1],22),E.percent(d["played"],tracked),11,E.MUTED,false,HORIZONTAL_ALIGNMENT_CENTER,TW)
		var split:=float(widths[2])/2.0
		E.label(b,Rect2(xs[2],y+14,split-9,40),E.number(d["wins"]),14,E.WIN if d["wins"]!=null else E.FAINT,true,HORIZONTAL_ALIGNMENT_RIGHT,TW)
		E.label(b,Rect2(xs[2]+split-8,y+14,16,40),"/",13,E.MUTED,false,HORIZONTAL_ALIGNMENT_CENTER,TW)
		E.label(b,Rect2(xs[2]+split+9,y+14,split-9,40),E.number(d["losses"]),14,E.LOSS if d["losses"]!=null else E.FAINT,true,HORIZONTAL_ALIGNMENT_LEFT,TW)
		E.label(b,Rect2(xs[3],y+8,widths[3],27),E.number(d["wr"],1)+("%" if d["wr"]!=null else ""),15,E.outcome_color(float(d["wr"])-50.0) if d["wr"]!=null else E.FAINT,true,HORIZONTAL_ALIGNMENT_CENTER,TW)
		_win_bar(b,Rect2(xs[3]+(float(widths[3])-136.0)/2.0,y+43,136,6),d["wr"],TW)
		var values: Array=[E.number(d["kd"],2),d["adr"],d["rating"],d["ct"],d["t"]]
		for j in values.size():
			E.label(b,Rect2(xs[j+4],y+14,widths[j+4],40),str(values[j]),15 if j==0 else 13,E.TEXT if values[j]!="—" else E.FAINT,j==0,HORIZONTAL_ALIGNMENT_CENTER,TW)
		E.rect(b,Rect2(0,y+67,TW,1),E.LINE,TW)
	E.label(b,Rect2(18,437,TW-36,29),"— Нет сохранённых данных или знаменателя для расчёта.",11,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,TW)

static func _comparison(parent: Control,data: Array,career_wr: Variant,wide: bool) -> void:
	var b:=E.band(parent,468)
	b.name="FaceitStatsMapComparison"
	if wide:
		b.custom_minimum_size.x=E.lp(CW)
		b.size_flags_horizontal=Control.SIZE_FILL
	E.label(b,Rect2(18,9,CW-36,26),"Сравнение с карьерой",18,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,CW)
	E.label(b,Rect2(18,31,CW-36,21),"Винрейт карты · разница в процентных пунктах",11,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,CW)
	E.rect(b,Rect2(0,55,CW,1),E.EDGE,CW)
	E.label(b,Rect2(18,66,235,36),"Винрейт за карьеру",12,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,CW)
	E.label(b,Rect2(244,63,138,42),E.number(career_wr,1)+("%" if career_wr!=null else ""),24,E.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT,CW)
	E.rect(b,Rect2(18,110,CW-36,1),E.EDGE,CW)
	var sorted:=data.duplicate()
	sorted.sort_custom(func(a: Dictionary,z: Dictionary):
		if a["wr"]==null: return false
		if z["wr"]==null:return true
		return float(a["wr"])>float(z["wr"]) if a["wr"]!=z["wr"] else int(a["order"])<int(z["order"]))
	var max_delta:=5.0
	if E.finite(career_wr):
		for row: Dictionary in sorted:
			if E.finite(row["wr"]): max_delta=maxf(max_delta,ceilf(absf(float(row["wr"])-float(career_wr))/5.0)*5.0)
	var px:=103.0;var pw:=207.0
	for i in range(3):
		E.label(b,Rect2(px-16+i*pw/2.0,120,32,18),("−"+str(int(max_delta)) if i==0 else "+"+str(int(max_delta)) if i==2 else "0"),10,E.FAINT,false,HORIZONTAL_ALIGNMENT_CENTER,CW)
	for i in sorted.size():
		var row: Dictionary=sorted[i];var y:=142.0+i*45.0
		E.label(b,Rect2(18,y,78,32),E.title_case(row["map"]),12,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,CW)
		E.rect(b,Rect2(px,y+6,pw,22),Color("#15171a"),CW,4)
		E.rect(b,Rect2(px+pw/2.0,y+2,1,30),Color("#62666e"),CW)
		var d: Variant=float(row["wr"])-float(career_wr) if E.finite(row["wr"]) and E.finite(career_wr) else null
		if d!=null:
			var width:=absf(float(d))*pw/(2.0*max_delta)
			E.rect(b,Rect2(px+pw/2.0 if float(d)>=0.0 else px+pw/2.0-width,y+13,width,8),E.outcome_color(d),CW,3)
		E.label(b,Rect2(315,y,67,32),E.signed(d,1)+(" п.п." if d!=null else ""),12,E.outcome_color(d),true,HORIZONTAL_ALIGNMENT_RIGHT,CW)
	var top:=_top(data,"wr")
	E.rect(b,Rect2(18,390,CW-36,59),E.INNER,CW,6)
	E.label(b,Rect2(31,397,CW-62,24),E.title_case(str(top.get("map","—")))+" — лучший винрейт ("+E.number(top.get("wr"),1)+"%)." if not top.is_empty() else "Пока нет сравнимых результатов.",12,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,CW)
	E.label(b,Rect2(31,419,CW-62,24),"У разных карт разный размер выборки.",11,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,CW)

static func _recent(ui,parent: Control,career: Dictionary,compact: bool) -> void:
	var archive:=Schema.detailed_archive(career.get("match_archive",[]))
	var count:=mini(10,archive.size());var wins:=0;var change:=0
	var recent:=archive.slice(archive.size()-count,archive.size())
	for row: Dictionary in recent:
		wins+=int(row["won"]);change+=int(row["delta"])
	var b:=E.band(parent,168 if compact else 100)
	b.name="FaceitStatsMapRecent"
	E.label(b,Rect2(18,13,220 if not compact else 400,29),"Последние %d матчей"%count if count>0 else "Последние матчи",16,E.TEXT,true)
	E.label(b,Rect2(18,40,65 if not compact else 150,24),"%d побед"%wins,12,E.WIN,true)
	E.label(b,Rect2(86 if not compact else 170,40,120 if not compact else 210,24),"%d поражений"%(count-wins),12,E.LOSS,true)
	var start:=247.0 if not compact else 18.0
	var gap:=7.0
	var width:=74.0 if not compact else 138.0
	var y:=23.0 if not compact else 75.0
	var profile: Dictionary={"id":"you","name":E.Accounts.nickname(career)}
	for i in count:
		var entry: Dictionary=recent[i]
		var x:=start+(width+gap)*i
		var is_win:=bool(entry["won"]);var ink:=E.WIN if is_win else E.LOSS
		var link:=E.action(b,Rect2(x,y,width,54),"",func(): Details.open(ui,profile,Details.timed_entry(career,"you",entry)))
		link.name="StatsMapRecentMatch%d"%int(entry["number"])
		link.tooltip_text="Открыть матч №%d · %s · %s"%[int(entry["number"]),entry["map"],Date.description(entry,true)]
		link.add_theme_stylebox_override("normal",E.skin(Color("#1a3028") if is_win else Color("#322328"),Color("#264c3c") if is_win else Color("#4b3036"),6))
		E.label(link,Rect2(0,5,width,21),"W" if is_win else "L",12,ink,true,HORIZONTAL_ALIGNMENT_CENTER,width).mouse_filter=Control.MOUSE_FILTER_IGNORE
		E.label(link,Rect2(0,24,width,24),E.signed(entry["delta"]),13,ink,true,HORIZONTAL_ALIGNMENT_CENTER,width).mouse_filter=Control.MOUSE_FILTER_IGNORE
	if count==0:E.label(b,Rect2(start,y,750,54),"Пока нет записанных матчей.",14,E.MUTED)
	var dx:=1116.0 if not compact else 940.0
	E.label(b,Rect2(dx,13,205,27),"ИЗМЕНЕНИЕ",11,E.MUTED,true)
	E.label(b,Rect2(dx,38,215,34),E.signed(change)+" ELO" if count>0 else "—",21,E.outcome_color(change),true)
	E.history_button(ui,b,Rect2(E.REF_WIDTH-174,30,156,40))

static func build(ui,parent: VBoxContainer,career: Dictionary,_totals: Dictionary) -> void:
	E.prepare(parent)
	parent.name="PageContent_MAPS"
	var data:=rows(career);var tracked:=0
	for d: Dictionary in data:tracked+=int(d["played"])
	var played:=int(career.get("matches",0))
	var wins: Variant=career.get("wins");var losses: Variant=career.get("losses")
	var wr: Variant=100.0*float(wins)/(float(wins)+float(losses)) if E.count(wins) and E.count(losses) and float(wins)+float(losses)>0.0 else null
	var width:=E.available(ui);var wide:=width>=1320.0
	E.heading(ui,parent,"Карты","Сравните результаты на всём пуле карт.",false,"Весь архив · %d матчей"%played)
	_summary(parent,data,tracked,width<1150.0)
	var split: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	split.add_theme_constant_override("separation",roundi(E.lp(16)));parent.add_child(split)
	if width<1050.0:
		var scroll:=ScrollContainer.new();scroll.name="StatsMapTableScroll";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y=E.lp(483);scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;split.add_child(scroll);_table(scroll,data,tracked,played,true)
	else:_table(split,data,tracked,played,false)
	_comparison(split,data,wr,wide)
	_recent(ui,parent,career,width<1330.0)
	E.footer(parent,"Подробные данные: %d / %d матчей · отсутствующие значения не восстанавливаются."%[tracked,played])
