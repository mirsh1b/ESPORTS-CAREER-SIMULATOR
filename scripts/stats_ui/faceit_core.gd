extends RefCounted

const D = preload("res://scripts/stats_ui/faceit_stats_design.gd")
const Stats = preload("res://scripts/career_stats.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Art = preload("res://scripts/visual_assets.gd")
const MatchDetails = preload("res://scripts/profile_match_details_ui.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const LEFT := 1101.0
const RIGHT := 550.0
const FULL := 1667.0

# Read-only projection of the active account, not demonstration contents.
static func model(c: Dictionary) -> Dictionary:
	var raw: Dictionary=c.get("stats_totals",{}) if c.get("stats_totals",{}) is Dictionary else {}
	var t:=Stats.safe_stats(raw)
	var archive:=Schema.detailed_archive(c.get("match_archive",[]))
	var recent:=archive.slice(maxi(0,archive.size()-10))
	var values: Array=[]
	for entry in Schema.dictionary_rows(c.get("match_archive",[])):
		var value: Variant=entry.get("elo")
		if (value is int or value is float) and is_finite(float(value)) and float(value)>=0: values.append(float(value))
	var change:=0
	var rw:=0
	var rk:=0
	var rd:=0
	var rating:=0.0
	for entry in recent:
		change+=int(entry["delta"])
		rw+=int(entry["won"])
		rk+=int(entry["kills"])
		rd+=int(entry["deaths"])
		rating+=float(entry["rating"])
	var elo:=int(c.get("elo",650))
	var wins:=int(c.get("wins",0))
	var losses:=int(c.get("losses",0))
	var n:=int(t["matches"])
	var maps: Array=[]
	var map_data: Dictionary=c.get("map_stats",{})
	for name in Stats.MAPS:
		var b:=Stats.safe_stats(map_data.get(name,{}))
		maps.append({"name":name,"matches":int(b["matches"]),"wr":Stats.percent(b["wins"],b["matches"]),"kd":Stats.ratio(b["kills"],b["deaths"])})
	return {"t":t,"raw":raw,"elo":elo,"peak":maxi(elo,int(c.get("peak_elo",elo))),"played":int(c.get("matches",0)),"wins":wins,"losses":losses,"known":wins+losses,"n":n,"recent":recent,"elo_values":values,"change":change,"recent_wins":rw,"recent_kills":rk,"recent_deaths":rd,"recent_rating":rating,"streak":int(c.get("streak",0)),"maps":maps}

static func _count(v: int) -> String:
	var s:=str(absi(v)); var out:=""
	while s.length()>3:
		out=" "+s.right(3)+out
		s=s.left(s.length()-3)
	return ("−" if v<0 else "")+s+out

static func _counter(m: Dictionary,key: String) -> String:
	return _count(int(m.t[key])) if m.n>0 and m.raw.has(key) else "—"

static func _pct(n: float,den: float) -> float:
	return 100.0*n/den if den>0 else 0.0

static func _sign(n: int) -> String:
	return ("+" if n>0 else "")+_count(n)

static func _ink(v: int) -> Color:
	return D.GREEN if v>0 else D.RED if v<0 else D.TEXT

static func _wide(ui) -> bool:
	return Layout.workspace_size(ui).x>=1450.0

static func _coverage(p: Control,m: Dictionary) -> void:
	var l:=Label.new()
	l.text="Подробные данные: %d / %d матчей · отсутствующие результаты не восстанавливаются."%[m.n,m.played]
	l.add_theme_font_override("font",D.REG)
	l.add_theme_font_size_override("font_size",D.px(12))
	l.add_theme_color_override("font_color",D.MUTED)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y=D.px(32)
	p.add_child(l); D.exact(l)

class Trend extends Control:
	var values: Array=[]
	func _ready() -> void:
		resized.connect(queue_redraw)
	func _draw() -> void:
		var area:=Rect2(D.px(45),D.px(5),maxf(1.0,size.x-D.px(65)),maxf(1.0,size.y-D.px(27)))
		if values.is_empty():
			draw_string(D.REG,Vector2(D.px(18),D.px(42)),"Нет сохранённых результатов ELO",HORIZONTAL_ALIGNMENT_LEFT,-1,D.px(14),D.MUTED)
			return
		var low:=floorf(float(values.min())/150.0)*150.0
		var high:=maxf(low+150,ceilf(float(values.max())/150.0)*150.0)
		var pts:=PackedVector2Array()
		for i in values.size():
			pts.append(Vector2(area.position.x+area.size.x*i/maxi(1,values.size()-1),area.end.y-area.size.y*(float(values[i])-low)/(high-low)))
		if pts.size()>1:
			var polygon:=pts.duplicate()
			polygon.append(Vector2(pts[-1].x,area.end.y)); polygon.append(Vector2(pts[0].x,area.end.y))
			draw_colored_polygon(polygon,Color("#2e241f"))
		for i in 5:
			var y:=area.position.y+area.size.y*i/4.0
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Color("#363940"),1)
			draw_string(D.REG,Vector2(0,y+D.px(4)),str(roundi(lerpf(high,low,i/4.0))),HORIZONTAL_ALIGNMENT_LEFT,D.px(43),D.px(12),D.MUTED)
		if pts.size()>1: draw_polyline(pts,D.ORANGE,D.px(2.4),true)
		var peak:=values.find(values.max())
		draw_circle(pts[peak],D.px(4),D.ORANGE)
		var hint:="Пик %d"%int(values[peak])
		var text_at:=Vector2(minf(pts[peak].x+D.px(10),area.end.x-D.px(75)),maxf(D.px(11),pts[peak].y-D.px(7)))
		draw_string(D.REG,text_at,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,D.px(11),D.SECOND)
		draw_circle(pts[-1],D.px(5),Color("#ffc2a0"))
		draw_circle(pts[-1],D.px(3.5),D.ORANGE)
		var tag:=Rect2(pts[-1]+Vector2(-D.px(53),-D.px(30)),Vector2(D.px(53),D.px(24)))
		if tag.position.y<0: tag.position.y=pts[-1].y+D.px(10)
		draw_rect(tag,Color("#38261e"))
		draw_string(D.BOLD,tag.position+Vector2(D.px(4),D.px(17)),str(int(values[-1])),HORIZONTAL_ALIGNMENT_CENTER,tag.size.x-D.px(8),D.px(13),Color("#ffb38a"))
		draw_string(D.REG,Vector2(area.position.x,size.y-D.px(3)),"Начало периода",HORIZONTAL_ALIGNMENT_LEFT,-1,D.px(13),D.MUTED)
		draw_string(D.REG,Vector2(area.end.x-D.px(70),size.y-D.px(3)),"Сейчас",HORIZONTAL_ALIGNMENT_RIGHT,D.px(70),D.px(13),D.MUTED)

static func _trend(p: Control,values: Array) -> void:
	D.title(p,"Динамика ELO",LEFT)
	D.label(p,"Изменение рейтинга за выбранный период",18,37,LEFT-36,22,LEFT,13,D.MUTED)
	D.box(p,LEFT-318,14,300,35,LEFT,Color("#14161a"))
	var graph:=Trend.new(); graph.name="FaceitEloGraph"
	graph.values=values
	D.place(p,graph,18,73,LEFT-36,210,LEFT)
	var controls: Array[Button]=[]
	for i in 3:
		var period: int=[10,30,0][i]
		var b:=D.button(p,["10 матчей","30 матчей","Весь архив"][i],LEFT-315+i*99,17,98,29,LEFT,func():
			graph.values=values.slice(maxi(0,values.size()-period)) if period>0 else values
			graph.queue_redraw()
			for btn in controls: btn.set_pressed_no_signal(int(btn.get_meta("period"))==period),D.TEXT,Color("#14161a"),Color.TRANSPARENT,12)
		b.name="FaceitEloPeriod%d"%period
		b.toggle_mode=true; b.set_meta("period",period)
		b.add_theme_stylebox_override("pressed",D.skin(D.INNER,Color.TRANSPARENT,3))
		b.add_theme_stylebox_override("hover_pressed",D.skin(D.INNER,D.LINE,3))
		b.set_pressed_no_signal(period==0)
		controls.append(b)
	D.label(p,"Кривая строится по сохранённому архиву.",18,280,LEFT-36,17,LEFT,10,D.MUTED)

static func _chips(ui,p: Control,m: Dictionary,x: float,y: float,w: float,ref: float) -> void:
	var recent: Array=m.recent
	if recent.is_empty():
		D.label(p,"Матчей пока нет",x,y,w,45,ref,14,D.MUTED)
		return
	var account:=Accounts.active_id(ui.career)
	var name:=Accounts.nickname(ui.career)
	var step:=(w-45.0)/10.0+5.0
	for i in recent.size():
		var entry: Dictionary=recent[i]
		var won:=bool(entry["won"]); var delta:=int(entry["delta"])
		var ink:=Color("#52ce8e") if won else Color("#ee7b7f")
		var start:=x+i*step
		var btn:=D.button(p,"",start,y,step-5,45,ref,func():
			if Accounts.signed_in(ui.career) and Accounts.active_id(ui.career)==account:
				MatchDetails.open(ui,{"id":"you","name":name},MatchDetails.timed_entry(ui.career,"you",entry)),ink,Color("#19352a") if won else Color("#382329"),Color("#285442") if won else Color("#55323a"))
		btn.name="FaceitRecentMatch%d"%i
		btn.tooltip_text="%s · %s · %s ELO · Открыть протокол"%[entry["map"],entry["score"],_sign(delta)]
		D.label(p,"W" if won else "L",start,y+1,step-5,25,ref,14,ink,true,HORIZONTAL_ALIGNMENT_CENTER)
		D.label(p,_sign(delta),start,y+24,step-5,18,ref,11,ink,true,HORIZONTAL_ALIGNMENT_CENTER)

static func _form(ui,p: Control,m: Dictionary,heading: String) -> void:
	var ref:=RIGHT
	D.title(p,heading,ref)
	var streak:=int(m.streak)
	D.badge(p,("%d %s подряд"%[absi(streak),"побед" if streak>0 else "поражений"]) if streak!=0 else "Нет серии",ref-180,12,162,ref)
	D.label(p,"Результаты · изменение ELO",18,37,ref-36,22,ref,13,D.MUTED)
	_chips(ui,p,m,18,65,ref-36,ref)
	var count: int=m.recent.size()
	var columns: Array=[["Винрейт выборки",Stats.percent(m.recent_wins,count),D.GREEN if count>0 and m.recent_wins*2>=count else D.RED if count>0 else D.MUTED],["Изменение ELO",_sign(m.change) if count>0 else "—",_ink(m.change)],["Rating",Stats.ratio(m.recent_rating,count),D.TEXT],["K/D",Stats.ratio(m.recent_kills,m.recent_deaths),D.TEXT]]
	var cell:=(ref-36)/4.0
	for i in 4:
		D.label(p,columns[i][0],18+i*cell,121,cell-4,20,ref,11,D.SECOND,true)
		D.label(p,columns[i][1],18+i*cell,141,cell-4,33,ref,23,columns[i][2],true)
	D.rule(p,18,182,ref-36,1,ref)
	D.label(p,"БАЛАНС ЗА КАРЬЕРУ",18,193,ref-36,19,ref,11,D.MUTED,true)
	D.label(p,"%d исхода"%m.known,ref-148,193,130,19,ref,12,D.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	D.label(p,"%d побед"%m.wins,18,218,ref/2-18,23,ref,13,D.GREEN,true)
	D.label(p,"%d поражения"%m.losses,ref/2,218,ref/2-18,23,ref,13,D.RED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.split(p,18,245,ref-36,8,ref,_pct(m.wins,m.known),m.known>0)

static func _hero(p: Control,m: Dictionary) -> void:
	var w:=430.0
	D.label(p,"УРОВЕНЬ FACEIT",18,11,w-36,24,w,11,D.MUTED,true)
	D.image(p,Badge.texture(m.elo),18,37,63,63,w)
	var elo:=str(m.elo)
	D.label(p,elo,92,34,162,48,w,37,D.TEXT,true)
	var text_w:=D.BOLD.get_string_size(elo,HORIZONTAL_ALIGNMENT_LEFT,-1,37).x+7
	D.label(p,"ELO",92+text_w,53,52,29,w,16,D.SECOND,true)
	D.label(p,"Уровень %d"%Badge.level(m.elo),93,80,170,23,w,13,D.GREEN,true)
	D.label(p,"Личный максимум",w-182,41,164,22,w,13,D.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	D.label(p,str(m.peak),w-153,63,135,35,w,25,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.label(p,"До личного рекорда",18,110,w-140,22,w,13,D.MUTED)
	D.label(p,"%d ELO"%(m.peak-m.elo),w-138,110,120,22,w,13,D.ORANGE,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.track(p,18,134,w-36,6,w,_pct(m.elo,m.peak))

static func _summary_metrics(p: Control,m: Dictionary,w: float,cols: int) -> void:
	var t: Dictionary=m.t
	var vals: Array=[["Матчи",str(m.played),"%d W / %d L"%[m.wins,m.losses],D.TEXT],["Винрейт",Stats.percent(m.wins,m.known),"%d известных исхода"%m.known,D.GREEN if m.known>0 and m.wins*2>=m.known else D.RED if m.known>0 else D.MUTED],["Rating",Stats.ratio(t.rating_sum,m.n),"Все версии рейтинга",D.TEXT],["K/D",Stats.ratio(t.kills,t.deaths),"%d K / %d D"%[t.kills,t.deaths],D.TEXT],["ADR",Stats.ratio(t.damage,t.rounds),"Урон за раунд",D.TEXT],["HS%",Stats.percent(t.headshots,t.kills),"Доля хедшотов",D.TEXT]]
	var cw:=w/cols
	for i in vals.size():
		var x: float=(i%cols)*cw
		var y: float=floorf(float(i)/cols)*75.5
		if i%cols: D.rule(p,x,y,1,75.5,w)
		if i>=cols: D.rule(p,x,y,cw,1,w)
		D.label(p,vals[i][0],x+18,y+12,cw-36,22,w,12,D.SECOND,true)
		D.label(p,vals[i][2],x+18,y+34,cw*0.65-22,22,w,12,D.MUTED)
		D.label(p,vals[i][1],x+cw*0.57,y+12,cw*0.43-18,49,w,27,vals[i][3],true,HORIZONTAL_ALIGNMENT_RIGHT)

static func _maps(ui,p: Control,m: Dictionary) -> void:
	var w:=LEFT
	D.title(p,"Статистика карт",w)
	D.button(p,"Все карты →",w-153,11,135,31,w,Callable(ui,"_select_page_section").bind("MAPS"))
	D.label(p,"КАРТА",18,49,220,22,w,11,D.MUTED,true)
	D.label(p,"МАТЧИ",w-560,49,120,22,w,11,D.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.label(p,"ВИНРЕЙТ",w-260,49,158,22,w,11,D.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.label(p,"K/D",w-96,49,78,22,w,11,D.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.rule(p,18,72,w-36,1,w)
	for i in m.maps.size():
		var row: Dictionary=m.maps[i]; var y: float=77+float(i)*38.0
		D.image(p,Art.map_art(row.name),18,y+2,68,29,w,true)
		D.label(p,str(row.name).capitalize(),98,y,360,32,w,14,D.TEXT,true)
		D.label(p,str(row.matches),w-560,y,120,32,w,14,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		D.track(p,w-327,y+14,161,5,w,float(str(row.wr).trim_suffix("%")) if row.matches>0 else 0.0)
		D.label(p,row.wr,w-159,y,57,32,w,14,D.GREEN if row.matches>0 and float(str(row.wr).trim_suffix("%"))>=50.0 else D.RED if row.matches>0 else D.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
		D.label(p,row.kd,w-96,y,78,32,w,14,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		if i<4: D.rule(p,18,y+36,w-36,1,w,Color("#292c31"))

static func _records_preview(ui,p: Control,m: Dictionary) -> void:
	var w:=RIGHT
	D.title(p,"Личные рекорды",w)
	D.button(p,"Все рекорды →",w-164,11,146,31,w,Callable(ui,"_select_page_section").bind("RECORDS"))
	var t: Dictionary=m.t
	var vals: Array=[["Макс. убийств в матче",_counter(m,"best_kills")],["Лучший Rating","%.2f"%float(t.best_rating) if m.n>0 else "—"],["MVP",_counter(m,"mvps")],["Раунды",_counter(m,"rounds")],["KAS",Stats.percent(t.kas,t.rounds)],["Винрейт за CT / T",Stats.side_percent(t,"ct")+" / "+Stats.side_percent(t,"t")]]
	for i in vals.size():
		var y:=56+i*35.0
		D.label(p,vals[i][0],18,y,300,28,w,14,D.SECOND)
		D.label(p,vals[i][1],280,y,w-298,28,w,17,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		if i<5: D.rule(p,18,y+32,w-36,1,w,Color("#292c31"))

static func overview(ui,parent: Control,c: Dictionary,_totals: Dictionary) -> void:
	parent.name="PageContent_SUMMARY"
	parent.set_meta("nr_exact_design",true)
	parent.add_theme_constant_override("separation",D.px(16))
	var m:=model(c); var wide:=_wide(ui)
	var row:=D.band(parent,wide)
	_hero(D.panel(row,151,430),m)
	_summary_metrics(D.panel(row,151 if wide else 227,1221),m,1221 if wide else 810,3 if wide else 2)
	row=D.band(parent,wide)
	_trend(D.panel(row,302,LEFT),m.elo_values)
	_form(ui,D.panel(row,302,RIGHT),m,"Последние 10 матчей")
	row=D.band(parent,wide)
	_maps(ui,D.panel(row,280,LEFT),m)
	_records_preview(ui,D.panel(row,280,RIGHT),m)
	_coverage(parent,m)

static func metrics(ui,parent: Control,c: Dictionary,_totals: Dictionary) -> void:
	parent.set_meta("nr_exact_design",true)
	parent.add_theme_constant_override("separation",D.px(16))
	var m:=model(c); var t: Dictionary=m.t
	var wide:=_wide(ui); var w:=FULL if wide else 825.0
	var p:=D.panel(parent,136 if wide else 220)
	D.title(p,"Основные показатели",w)
	D.label(p,"За всю карьеру · %d матча"%m.played,w-250,12,232,26,w,13,D.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var data: Array=[["Rating",Stats.ratio(t.rating_sum,m.n),"Все версии рейтинга",D.TEXT],["K/D",Stats.ratio(t.kills,t.deaths),"Убийства / смерти",D.TEXT],["ADR",Stats.ratio(t.damage,t.rounds),"Урон за раунд",D.TEXT],["HS%",Stats.percent(t.headshots,t.kills),"Доля хедшотов",D.TEXT],["KAS",Stats.percent(t.kas,t.rounds),"Убийство, помощь или выживание",D.GREEN]]
	var cols:=5 if wide else 3; var cw:=(w-36)/cols
	for i in data.size():
		var x:=18+(i%cols)*cw; var y:=48+floorf(float(i)/cols)*82
		if i%cols: D.rule(p,x-12,y+4,1,66,w)
		D.metric(p,x,y,cw-16,w,data[i][0],data[i][1],data[i][2],data[i][3],31)
	var row:=D.band(parent,wide)
	p=D.panel(row,284,LEFT); w=LEFT
	D.title(p,"Результативность",w)
	D.badge(p,_count(t.rounds)+" раундов",w-164,12,146,w)
	var cell:=(w-36-24)/3.0
	var stats: Array=[["Убийства",_counter(m,"kills"),"Всего за карьеру",D.TEXT],["Смерти",_counter(m,"deaths"),"Всего за карьеру",D.TEXT],["Помощь",_counter(m,"assists"),"Ассисты",D.TEXT if m.raw.has("assists") else D.MUTED]]
	for i in 3:
		var x:=18+i*(cell+12)
		D.box(p,x,53,cell,121,w,Color("#1b1e22"),D.LINE,6)
		D.metric(p,x+16,69,cell-32,w,stats[i][0],stats[i][1],stats[i][2],stats[i][3],37)
	D.label(p,"СООТНОШЕНИЕ УБИЙСТВ И СМЕРТЕЙ",18,190,w-270,25,w,11,D.MUTED,true)
	D.label(p,_sign(int(t.kills)-int(t.deaths))+" убийств" if m.n>0 else "—",w-250,188,232,26,w,14,_ink(int(t.kills)-int(t.deaths)),true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.split(p,18,216,w-36,11,w,_pct(t.kills,t.kills+t.deaths),t.kills+t.deaths>0)
	D.label(p,_counter(m,"kills")+" K",18,234,w/3,23,w,13,D.GREEN)
	D.label(p,"K/D "+Stats.ratio(t.kills,t.deaths),w/3,234,w/3,23,w,13,D.TEXT,true,HORIZONTAL_ALIGNMENT_CENTER)
	D.label(p,_counter(m,"deaths")+" D",w*2/3,234,w/3-18,23,w,13,D.RED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	_form(ui,D.panel(row,284,RIGHT),m,"Текущая форма")
	row=D.band(parent,wide); p=D.panel(row,286,LEFT)
	D.title(p,"Эффективность за раунд",w)
	D.label(p,"Средние значения из подробного архива",18,37,w-36,22,w,13,D.MUTED)
	var eff: Array=[["KPR",Stats.ratio(t.kills,t.rounds),"Убийства за раунд",D.TEXT],["DPR",Stats.ratio(t.deaths,t.rounds),"Смерти за раунд",D.TEXT],["APR",Stats.ratio(t.assists,t.rounds) if m.raw.has("assists") else "—","Ассисты за раунд",D.TEXT]]
	cw=(w-36)/3
	for i in 3:
		var x:=18+i*cw
		if i: D.rule(p,x-12,74,1,72,w)
		D.metric(p,x,75,cw-18,w,eff[i][0],eff[i][1],eff[i][2],eff[i][3],34)
	D.rule(p,18,161,w-36,1,w)
	D.label(p,"KAS · результативные раунды",18,171,w-160,26,w,13,D.MUTED)
	D.label(p,Stats.percent(t.kas,t.rounds),w-145,169,127,29,w,17,D.GREEN,true,HORIZONTAL_ALIGNMENT_RIGHT)
	D.track(p,18,204,w-36,10,w,_pct(t.kas,t.rounds),D.GREEN)
	D.note(p,"Доля раундов с убийством, помощью или выживанием.",236,w)
	p=D.panel(row,286,RIGHT); w=RIGHT
	D.title(p,"Командный вклад",w)
	var team: Array=[["MULTI-KILLS","Раунды с 2+ убийствами",_counter(m,"multi")],["ASSISTS","Поддержка союзников",_counter(m,"assists")],["HS%","Доля убийств в голову",Stats.percent(t.headshots,t.kills)]]
	for i in 3:
		var y:=50+i*61.0
		D.label(p,team[i][0],18,y,260,20,w,12,D.SECOND,true)
		D.label(p,team[i][1],18,y+20,300,22,w,13,D.MUTED)
		D.label(p,team[i][2],310,y,w-328,42,w,25,D.MUTED if team[i][2]=="—" else D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		D.rule(p,18,y+52,w-36,1,w)
	D.note(p,"Прочерк — нет подтверждённых данных.",242,w)
	_coverage(parent,m)

const ICON_PATHS := {
	"up":'<path d="M3 18l6-6 4 4 8-10m-5 0h5v5"/>',
	"crosshair":'<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2"/><path d="M12 1v5m0 12v5M1 12h5m12 0h5"/>',
	"star":'<path d="M12 3l2.8 5.7 6.2.9-4.5 4.4 1.1 6.2L12 17.3 6.4 20.2l1.1-6.2L3 9.6l6.2-.9z"/>',
	"trophy":'<path d="M8 4h8v6c0 3-2 5-4 5s-4-2-4-5zM8 6H4v2a4 4 0 0 0 4 4m8-6h4v2a4 4 0 0 1-4 4M12 15v4m-5 1h10"/>'
}
static func _icon(key: String) -> Texture2D:
	var im:=Image.new()
	im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24"><g stroke="#ff5900" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" fill="none">'+str(ICON_PATHS[key])+'</g></svg>',2.0)
	return ImageTexture.create_from_image(im)

static func _record_table(p: Control,m: Dictionary,w: float,ratings: bool) -> void:
	D.title(p,"Рекорды по версиям рейтинга" if ratings else "Рекорды по форматам",w)
	D.label(p,"Отдельные показатели алгоритмов Rating 1.0 и 2.0" if ratings else "Лучшие результаты в MR12 и MR15",18,37,w-36,22,w,13,D.MUTED)
	var heads: Array=["Версия","Средний Rating","Лучший Rating","Карты"] if ratings else ["Формат","Макс. убийств","Лучший Rating","Карты"]
	var rows: Array=["1","2"] if ratings else ["MR12","MR15"]
	var data: Dictionary=Stats.RatingV2.rating_records(m.t) if ratings else Stats.format_records(m.t)
	var cw:=w-36.0
	D.box(p,18,72,cw,40,w,Color("#22252a"),D.LINE,5)
	var cols:=PackedFloat32Array([30,18+cw*0.49,18+cw*0.77,w-30])
	D.label(p,heads[0],cols[0],72,150,40,w,12,D.MUTED,true)
	for j in range(1,4):
		var span:=150.0 if j<3 else 68.0
		D.label(p,heads[j],cols[j]-span,72,span,40,w,12,D.MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var key: String=rows[i]
		var r: Dictionary=data.get(key,{})
		var n:=int(r.get("matches",0))
		var y:=113+i*55.0
		var vals: Array=[Stats.ratio(float(r.get("rating_sum",0.0)),n) if ratings else str(int(r.get("best_kills",0))) if n>0 else "—","%.2f"%float(r.get("best_rating",0.0)) if n>0 else "—",str(n) if n>0 else "—"]
		D.label(p,"Rating "+key+".0" if ratings else key,cols[0],y,160,55,w,15,D.TEXT,true)
		for j in 3:
			D.label(p,vals[j],cols[j+1]-110,y,110,55,w,17,D.MUTED if vals[j]=="—" else D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		D.rule(p,18,y+54,cw,1,w)
	D.note(p,"Прочерк — нет подтверждённых данных.",231,w)

static func records(ui,parent: Control,c: Dictionary,_totals: Dictionary) -> void:
	parent.set_meta("nr_exact_design",true)
	parent.add_theme_constant_override("separation",D.px(16))
	var m:=model(c); var t: Dictionary=m.t
	var wide:=_wide(ui); var w:=FULL if wide else 825.0
	var p:=D.panel(parent,156 if wide else 260)
	D.title(p,"Личные достижения",w)
	D.label(p,"За всю карьеру",w-200,12,182,26,w,13,D.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	var cols:=4 if wide else 2
	var ww:=(w-36-(cols-1)*12)/cols
	var items: Array=[["Пиковый ELO",str(m.peak),"Личный максимум","up"],["Макс. убийств",_counter(m,"best_kills"),"За один матч","crosshair"],["Лучший Rating","%.2f"%float(t.best_rating) if m.n>0 else "—","Рекорд на одной карте","star"],["MVP",_counter(m,"mvps"),"Награды за лучший Rating","trophy"]]
	for i in 4:
		var x:=18+(i%cols)*(ww+12); var y:=49+floorf(float(i)/cols)*104
		D.box(p,x,y,ww,92,w,D.INNER,Color("#30333a"),6)
		D.box(p,x+12,y+19,50,50,w,Color("#30251e"),Color("#5b3b2b"),6)
		D.image(p,_icon(items[i][3]),x+24,y+31,26,26,w)
		D.label(p,items[i][0],x+76,y+7,ww-86,20,w,12,D.SECOND,true)
		D.label(p,items[i][1],x+76,y+24,ww-86,44,w,34,D.TEXT,true)
		D.label(p,items[i][2],x+76,y+63,ww-86,22,w,12,D.MUTED)
	var row:=D.band(parent,wide); w=825.0
	p=D.panel(row,259,w)
	D.title(p,"Игра за стороны",w)
	D.badge(p,_count(t.rounds)+" раундов",w-164,12,146,w)
	var sides: Array=[["CT","Винрейт защиты","ct",Color("#82bee9"),Color("#1b3444"),Color("#355069")],["T","Винрейт атаки","t",Color("#e5b870"),Color("#352c1d"),Color("#5a4831")]]
	for i in 2:
		var y:=58+i*61.0
		var s: Array=sides[i]
		var rate:=Stats.side_percent(t,s[2])
		D.box(p,18,y,47,38,w,s[4],s[5],5)
		D.label(p,s[0],18,y,47,38,w,15,s[3],true,HORIZONTAL_ALIGNMENT_CENTER)
		D.label(p,s[1],80,y-4,w-245,24,w,12,D.SECOND,true)
		D.label(p,rate,w-145,y-5,127,27,w,19,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
		D.track(p,80,y+25,w-98,8,w,float(rate.trim_suffix("%")) if rate!="—" else 0.0,s[3])
	D.rule(p,18,181,w-36,1,w)
	D.label(p,"Винрейт всех раундов",18,190,w-200,23,w,13,D.SECOND,true)
	D.label(p,"Учтено раундов · "+_count(t.rounds),18,212,w-200,23,w,13,D.MUTED)
	D.label(p,Stats.percent(t.round_wins,t.rounds) if m.raw.has("round_wins") else "—",w-170,191,152,43,w,29,D.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	w=826.0; p=D.panel(row,259,w)
	D.title(p,"Серии и овертаймы",w)
	D.label(p,"Текущая серия",18,54,300,24,w,12,D.SECOND,true)
	var streak:=int(m.streak)
	D.label(p,"%d %s"%[absi(streak),"W" if streak>0 else "L"] if streak!=0 else "—",18,75,120,45,w,34,_ink(streak),true)
	D.label(p,"побед подряд" if streak>0 else "поражений подряд" if streak<0 else "Нет серии",145,87,235,26,w,13,D.MUTED)
	D.rule(p,400,58,1,69,w)
	D.label(p,"Овертаймы",420,54,w-438,24,w,12,D.SECOND,true)
	D.label(p,_counter(m,"overtimes"),420,73,w-438,43,w,30,D.TEXT,true)
	D.label(p,"Матчи с дополнительными раундами",420,106,w-438,26,w,13,D.MUTED)
	D.label(p,"Последние 10 матчей",18,146,w-36,24,w,13,D.MUTED)
	_chips(ui,p,m,18,175,w-36,w)
	D.label(p,"Винрейт выборки "+Stats.percent(m.recent_wins,m.recent.size()),18,230,w/2,24,w,13,D.MUTED)
	D.label(p,_sign(m.change)+" ELO" if not m.recent.is_empty() else "—",w/2,230,w/2-18,24,w,13,_ink(m.change),true,HORIZONTAL_ALIGNMENT_RIGHT)
	row=D.band(parent,wide)
	_record_table(D.panel(row,270,825),m,825,true)
	_record_table(D.panel(row,270,826),m,826,false)
	_coverage(parent,m)
