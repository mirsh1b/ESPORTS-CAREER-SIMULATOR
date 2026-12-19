extends RefCounted

const K = preload("res://scripts/darknet/ui.gd")
const Rank = preload("res://scripts/darknet_booster_ranking.gd")
const Dates = preload("res://scripts/career_dates.gd")
const PAGE := 7
const METALS := [Color("#f9c58a"),Color("#c4d2ec"),Color("#dba38b")]

static func draw(u) -> void:
	var s: Dictionary = u.service
	var day: int = u.day
	var st: Dictionary = u.state
	var periods := Rank.periods(s,day)
	var selected := maxi(0,periods.find(int(st.get("rank_period",0))))
	var info := Rank.snapshot(u.c,s,day,periods[selected])
	var closed := bool(info["closed"])
	var rows: Array = info["rows"]
	var w: float = u.lw
	var p := K.block(u.body,0,0,w,900,K.CARD,K.LINE,17)
	p.name="AnyELOMonthlyRanking"
	var labels: Array = periods.map(func(start): return Dates.month_title(int(start)).capitalize())
	K.txt(p,"Рейтинг бустеров",30,29,w-339,56,31,K.WHITE,true)
	var select_period := func(i):
		st.rank_page=0
		u.change("rank_period",0 if i==0 else periods[i])
	var chooser := K.option(p,labels,selected,w-292,31,260,52,select_period,18)
	chooser.name="AnyELOMonthlyPeriod"
	chooser.accessibility_name="Месяц рейтинга AnyELO"
	var remaining := maxi(0,int(info["end"])-day+1)
	var status := "Месяц закрыт" if closed else "Идёт зачёт · %d дн. до закрытия"%remaining
	var status_width:=180 if closed else 344
	K.chip(p,status,31,107,status_width,K.DIM if closed else K.TEAL,19,36)
	K.txt(p,"В зачёте: %d"%rows.size(),47+status_width,106,w-status_width-84,39,19,K.MUTED)
	var since := int(info["since"])
	var since_text := "Учитываются договоры, завершённые в этом месяце."
	if Rank.revision(s)[0]==0: since_text="Учёт начнётся после первого обновления рынка."
	elif since>int(info["start"]): since_text="Зачёт этого месяца начался %s."%_date(since)
	K.txt(p,since_text,32,158,w-64,34,17,K.DIM)
	K.line(p,0,201,w)
	K.txt(p,"Место / исполнитель",29,212,w*.44,45,17,K.MUTED,true)
	K.txt(p,"Клиенты",w*.46,212,w*.15,45,17,K.MUTED,true,K.MID)
	K.txt(p,"Прирост ELO",w*.62,212,w*.19,45,17,K.MUTED,true,K.MID)
	K.txt(p,"Бонус",w*.84,212,w*.12,45,17,K.MUTED,true,K.END)
	var page := clampi(int(st.get("rank_page",0)),0,maxi(0,ceili(float(rows.size())/PAGE)-1))
	st.rank_page=page
	var shown := rows.slice(page*PAGE,(page+1)*PAGE)
	for i in shown.size(): _row(p,u,shown[i],w,267+i*66,closed)
	if rows.is_empty():
		K.ico(p,"star",w*.5-19,366,38,K.DIM)
		K.txt(p,"В зачёте пока никого нет" if not closed else "В этом месяце не было результатов",29,426,w-58,53,28,K.WHITE,true,K.MID)
		K.txt(p,"Рейтинг появится после первых выполненных и оплаченных заказов.",29,483,w-58,47,18,K.MUTED,false,K.MID)
		if not closed: K.btn(p,"К заказам",w*.5-118,550,236,53,u.go.bind("jobs"),"line","jobs",18)
	var mine := {}
	for row in rows:
		if bool(row.get("me",false)):
			mine=row
			break
	K.line(p,29,749,w-58)
	var mine_text := "Твоё место: —" if mine.is_empty() else "Твоё место: #%d   ·   Клиенты: %d   ·   +%s ELO"%[mine["place"],mine["clients"],K.fmt(int(mine["elo"]))]
	K.txt(p,mine_text,30,762,w-60,48,20,K.ICE,true)
	K.pager(p,29,832,w-58,page,PAGE,rows.size(),func(i):u.change("rank_page",i))
	_awards(u,info)

static func _row(p: Control,u,row: Dictionary,w: float,y: float,closed: bool) -> void:
	var place := int(row["place"])
	var me := bool(row["me"])
	var ink: Color = METALS[place-1] if place<=METALS.size() else K.MUTED
	var alias := str(row["alias"])
	var b: Control
	if closed:
		b=K.block(p,12,y,w-24,59,K.RISE if me else K.WELL,K.LINE,8)
	else:
		var open_profile := func():
			u.state["exec"]=alias
			u.go("report")
		b=K.hit(p,12,y,w-24,59,"Открыть профиль "+alias,open_profile,K.PINK if me else K.WELL,K.PINKEDGE if me else K.LINE)
	K.txt(b,"#%02d"%place,15,0,61,59,19,ink,true)
	K.txt(b,alias+(" · Ты" if me else ""),79,0,w*.45-95,59,22,K.WHITE,true)
	K.txt(b,str(row["clients"]),w*.46-12,0,w*.15,59,22,K.INK,true,K.MID)
	K.txt(b,"+"+K.fmt(int(row["elo"])),w*.62-12,0,w*.19,59,22,K.TEAL,true,K.MID)
	var prize := int(row.get("paid",0)) if closed else int(row.get("prize",0))
	K.txt(b,K.usd(prize) if prize>0 else "—",w*.84-12,0,w*.12,59,21,ink,true,K.END)

static func _awards(u,info: Dictionary) -> void:
	var closed := bool(info["closed"])
	var rows: Array = info["rows"]
	var w: float = u.rw
	var p := K.block(u.body,u.right,0,w,900,K.CARD,K.LINE,17)
	p.name="AnyELOMonthlyAwards"
	K.txt(p,"Награды месяца",31,29,w-62,55,29,K.WHITE,true)
	K.txt(p,"Начислено в кошелёк" if closed else "Предварительно · выплата после закрытия",32,91,w-64,41,17,K.MUTED)
	for i in METALS.size():
		var ink: Color = METALS[i]
		var row: Dictionary = rows[i] if i<rows.size() else {}
		var panel := K.block(p,27,150+i*114,w-54,98,K.WELL.lerp(ink,.07),Color(ink,.28),12)
		K.chip(panel,"0%d"%(i+1),17,23,56,ink,18,53)
		var alias := str(row.get("alias","Место свободно"))
		K.txt(panel,alias,88,10,w-267,39,22,K.WHITE,true)
		var subtitle := "Тем, кто войдёт в топ"
		if not row.is_empty(): subtitle="%d в зачёте · +%s ELO"%[row["clients"],K.fmt(int(row["elo"]))]
		elif closed: subtitle="Бонус не назначен"
		K.txt(panel,subtitle,89,51,w-178,33,16,K.MUTED)
		var amount := int(row.get("paid",0)) if closed else int(info["prizes"][i])
		var amount_text := K.usd(amount) if amount>0 else "—"
		var amount_label := K.txt(panel,amount_text,w-164,8,90,42,25,ink,true,K.END)
		if closed and not row.is_empty() and amount==0:
			amount_label.tooltip_text="На момент закрытия не было действующего кошелька."
	K.line(p,29,500,w-58)
	K.txt(p,"Как считают",31,524,w-62,46,24,K.WHITE,true)
	K.prose(p,"1. Один оплаченный и выполненный заказ на клиента. Повторный заказ может улучшить прирост ELO, но не прибавит клиента.\n\n2. При равенстве выше суммарный подтверждённый прирост, затем кто раньше достиг результата.\n\n3. Учитывается основной исполнитель. Бонусы начисляются только в игре, в первый день следующего месяца.",31,587,w-63,235,17,K.INK)
	K.btn(p,"Открыть биржу",31,825,w-62,55,u.go.bind("jobs"),"line","jobs",18)

static func _date(day: int) -> String:
	var d := Dates.date(day)
	return "%02d.%02d.%d"%[d["day"],d["month"],d["year"]]
