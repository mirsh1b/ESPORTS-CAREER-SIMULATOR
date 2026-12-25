extends RefCounted
const E = preload("res://scripts/stats_ui/faceit_stats_elements.gd")
const Data = preload("res://scripts/stats_ui/faceit_last_data.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Parties = preload("res://scripts/match_party_snapshot.gd")
const Role = preload("res://scripts/role_choice.gd")
const RatingPanel = preload("res://scripts/rating_performance_ui.gd")
const Clubs = preload("res://scripts/professional_club_badge.gd")
const Grief = preload("res://scripts/ranked_grief.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const SORTS: Array[String]=["RATING","KILLS","DEATHS","ASSISTS","K/D","ADR","HS %","KAS %","MULTI"]
const SORT_LABELS: Array[String]=["Rating","Убийства","Смерти","Ассисты","K/D","ADR","HS %","KAS %","2K+"]
const BW := 1667.0
const SW := 825.5

static func _score_label(value: int) -> String:
	return str(value) if value>=0 else "—"

static func _outcome(a: int,b: int) -> String:
	if a<0 or b<0:return "НЕТ СЧЁТА"
	return "ПОБЕДА" if a>b else "ПОРАЖЕНИЕ" if a<b else "НИЧЬЯ"

static func _tone(a: int,b: int) -> Color:
	if a<0 or b<0 or a==b:return E.MUTED
	return E.WIN if a>b else E.LOSS

static func _map_art(b: Control,r: Rect2,name: String,reference: float=BW) -> void:
	var photo:=E.map_photo(b,r,name,reference)
	var shade:=TextureRect.new()
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,0.48,1.0])
	gradient.colors=PackedColorArray([Color("#1111130a"),Color("#1111133b"),Color("#111113f5")])
	var fade:=GradientTexture2D.new();fade.gradient=gradient;fade.width=4;fade.height=256;fade.fill_from=Vector2.ZERO;fade.fill_to=Vector2.DOWN
	shade.texture=fade;shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;shade.stretch_mode=TextureRect.STRETCH_SCALE;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	E.mark(shade);photo.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	E.label(photo,Rect2(18,r.size.y-59,r.size.x-36,24),"КАРТА",11,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,r.size.x)
	E.label(photo,Rect2(18,r.size.y-40,r.size.x-36,40),name.to_upper(),28,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,r.size.x)

static func _meta(data: Dictionary) -> String:
	var info: Array[String]=[]
	if E.count(data.get("number")):info.append("Матч №"+str(int(data["number"])))
	info.append("5×5")
	info.append(str(data["party"]).capitalize() if not str(data["party"]).is_empty() else "Пати: —")
	return " · ".join(info)

static func _when(data: Dictionary) -> String:
	var times: Dictionary=data["times"]
	var parts: Array[String]=[MatchDate.interval(times,true)]
	if int(data["rounds"])>0:parts.append("%d раунда"%int(data["rounds"]))
	var duration:=MatchDate.duration_text(times,true)
	if not duration.is_empty(): parts.append(duration)
	return "    ·    ".join(parts)

static func _banner(parent: Control,data: Dictionary,compact: bool) -> void:
	var height:=212.0 if compact else 148.0
	var b:=E.band(parent,height)
	b.name="FaceitStatsLastMatchScore"
	var score: Array=data["score"]
	var a: int=score[0];var z: int=score[1]
	var ink:=_tone(a,z)
	var map_width:=296.0 if not compact else 365.0
	_map_art(b,Rect2(1,1,map_width-1,height-2),str(data["map"]))
	E.rect(b,Rect2(map_width,0,1,height),E.EDGE)
	var left:=map_width+26.0
	var tag:=_outcome(a,z)
	var fill:=Color("#1a3028") if a>z and z>=0 else Color("#342329") if a>=0 and a<z else E.INNER
	var edge:=Color("#264c3c") if a>z and z>=0 else Color("#513036") if a>=0 and a<z else E.EDGE
	var tag_box:=E.rect(b,Rect2(left,18,119,25),fill,BW,4,edge,1)
	E.rect(tag_box,Rect2(9,10,6,6),ink,119,3)
	E.label(tag_box,Rect2(22,0,94,25),tag,11,ink,true,HORIZONTAL_ALIGNMENT_LEFT,119)
	E.label(b,Rect2(left+132,15,710 if not compact else BW-left-146,32),_meta(data),12,E.MUTED,true)
	var ex:=1445.0
	var center:=0.5*(map_width+ex)
	var score_y:=47.0 if not compact else 60.0
	E.label(b,Rect2(center-337,score_y,260,46),"Ваша команда",17,E.TEXT,true,HORIZONTAL_ALIGNMENT_RIGHT)
	E.label(b,Rect2(center-337,score_y+36,260,24),tag.capitalize(),11,E.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT)
	E.label(b,Rect2(center-68,score_y-6,64,62),_score_label(a),50,ink,true,HORIZONTAL_ALIGNMENT_CENTER)
	E.label(b,Rect2(center-4,score_y,35,52),":",31,E.FAINT,true,HORIZONTAL_ALIGNMENT_CENTER)
	E.label(b,Rect2(center+31,score_y-6,92,62),_score_label(z),50,E.TEXT,true,HORIZONTAL_ALIGNMENT_CENTER)
	E.label(b,Rect2(center+135,score_y,ex-center-145,46),str(data["opponent"]),16,E.TEXT,true)
	E.label(b,Rect2(center+135,score_y+36,ex-center-145,24),"Соперник",11,E.MUTED)
	E.label(b,Rect2(left,height-35,ex-left-14,28),_when(data),12,E.MUTED)
	var elo_box:=E.rect(b,Rect2(ex,1,BW-ex-1,height-2),Color("#1b1d21"),BW,7)
	E.rect(b,Rect2(ex,0,1,height),E.EDGE)
	var ew:=BW-ex-1.0
	E.label(elo_box,Rect2(19,15,ew-36,32),"ELO ПОСЛЕ МАТЧА",11,E.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT,ew)
	if E.count(data["elo"]):
		E.photo(elo_box,Rect2(19,48,44,44),Badge.texture(int(data["elo"])),ew,22,false)
	E.label(elo_box,Rect2(75,47,ew-124,44),E.number(data["elo"]),29,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,ew)
	E.label(elo_box,Rect2(ew-54,59,46,29),"ELO",12,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,ew)
	E.label(elo_box,Rect2(75,91,ew-83,29),E.signed(data["delta"])+(" ELO" if data["delta"]!=null else ""),18,E.outcome_color(data["delta"]),true,HORIZONTAL_ALIGNMENT_LEFT,ew)

static func _rating_details(ui,data: Dictionary) -> void:
	var popup:=ui.get_node_or_null("FaceitStatsRatingDetails") as Window
	if is_instance_valid(popup):return
	var window:=Window.new();window.name="FaceitStatsRatingDetails";window.title="FACEIT · Разбор рейтинга матча"
	window.transient=true;window.exclusive=true;window.visible=false
	ui.add_child(window);window.close_requested.connect(window.queue_free)
	var shell:=PanelContainer.new();shell.add_theme_stylebox_override("panel",E.skin(E.PANEL,E.EDGE,8))
	window.add_child(shell);shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(scroll)
	var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",10);scroll.add_child(body)
	var personal: Dictionary=data["personal"]
	var rounds: int=data["rounds"]
	RatingPanel.build(body,personal,RatingPanel.evidence(personal,rounds),rounds,true,str(data["mvp_id"])==str(data["own_id"]))
	window.popup_centered(Vector2i(900,690))

static func _metric(b: Control,x: float,y: float,w: float,tag: String,value: String,note: String,color: Color,ui=null,data: Dictionary={}) -> void:
	E.rect(b,Rect2(x,y+1,1,97),E.EDGE)
	# Rating opens the previous detailed panel on demand, so the compact
	# approved layout does not remove any recorded scoring evidence.
	if ui!=null and not data.is_empty():
		var link:=E.action(b,Rect2(x+2,y+2,w-4,94),"",func():_rating_details(ui,data),BW,true)
		link.name="StatsLastRatingDetails"
		link.tooltip_text="Открыть подробный разбор рейтинга"
		E.label(link,Rect2(16,11,w-42,22),tag,11,E.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT,w-4).mouse_filter=Control.MOUSE_FILTER_IGNORE
		E.label(link,Rect2(16,30,w-42,37),value,25,color,true,HORIZONTAL_ALIGNMENT_LEFT,w-4).mouse_filter=Control.MOUSE_FILTER_IGNORE
		E.label(link,Rect2(16,65,w-42,19),note,11,E.MUTED,false,HORIZONTAL_ALIGNMENT_LEFT,w-4).mouse_filter=Control.MOUSE_FILTER_IGNORE
	else:
		E.label(b,Rect2(x+18,y+11,w-36,22),tag,11,E.MUTED,true)
		E.label(b,Rect2(x+18,y+30,w-36,37),value,25,color,true)
		E.label(b,Rect2(x+18,y+65,w-36,19),note,11,E.MUTED)

static func _personal(ui,parent: Control,career: Dictionary,data: Dictionary,compact: bool) -> void:
	var b:=E.band(parent,196 if compact else 98)
	b.name="FaceitStatsLastMatchPersonal"
	var own: Dictionary=data["personal"];var rounds: int=data["rounds"]
	var nickname:=str(own.get("name",E.Accounts.nickname(career)))
	E.photo(b,Rect2(18,23,48,48),E.Art.account_avatar(career,"you"),BW,5)
	E.label(b,Rect2(79,24,154 if not compact else BW-96,30),nickname,17,E.TEXT,true)
	E.label(b,Rect2(79,53,154 if not compact else BW-96,23),"ВАШ РЕЗУЛЬТАТ",11,E.MUTED,true)
	var kda: String="%s / %s / %s"%[E.number(own.get("kills")),E.number(own.get("deaths")),E.number(own.get("assists"))]
	var kd: Variant=Data.metric(own,"K/D",rounds);var rating: Variant=Data.metric(own,"RATING",rounds)
	var hs: Variant=Data.metric(own,"HS %",rounds);var kas: Variant=Data.metric(own,"KAS %",rounds)
	var metrics: Array=[
		["K / D / A",kda,"Убийства / смерти / ассисты",E.TEXT],
		["RATING",E.number(rating,2),"Рейтинг матча",E.FAINT if rating==null else E.LOSS if float(rating)<0.95 else E.WIN if float(rating)>=1.10 else E.TEXT],
		["K/D",E.number(kd,2),"%s убийств / %s смертей"%[E.number(own.get("kills")),E.number(own.get("deaths"))],E.FAINT if kd==null else E.LOSS if float(kd)<1.0 else E.TEXT],
		["ADR",E.number(Data.metric(own,"ADR",rounds),1),"Урон за раунд",E.TEXT],
		["HS%",E.number(hs,1)+("%" if hs!=null else ""),"Доля хедшотов",E.FAINT if hs==null else E.TEXT],
		["KAS%",E.number(kas,1)+("%" if kas!=null else ""),"Убийство, ассист, выживание",E.FAINT if kas==null else E.TEXT]]
	var width: float=(BW-240.0)/6.0 if not compact else BW/6.0
	for i in metrics.size():
		var m: Array=metrics[i]
		var x:=240.0+width*i if not compact else width*i
		_metric(b,x,98.0 if compact else 0.0,width,m[0],m[1],m[2],m[3],ui if i==1 and rating!=null else null,data if i==1 else {})
	if compact:E.rect(b,Rect2(0,98,BW,1),E.EDGE)

static func _sort_row(ui,parent: Control) -> void:
	var b:=E.band(parent,53,false);b.name="FaceitStatsLastSort"
	E.label(b,Rect2(0,0,BW-410,29),"Протокол матча",18,E.TEXT,true)
	E.label(b,Rect2(0,29,BW-410,20),"5 игроков в каждой команде · с показателями по раундам",12,E.MUTED)
	E.label(b,Rect2(BW-358,6,91,35),"Сортировка:",12,E.MUTED)
	var option:=OptionButton.new()
	option.name="StatsLastMatchSort"
	option.fit_to_longest_item=false
	for label: String in SORT_LABELS:option.add_item(label)
	option.select(maxi(0,SORTS.find(str(ui.scoreboard_sort))))
	E.button_skin(option)
	E.place(b,option,Rect2(BW-264,6,106,35))
	option.item_selected.connect(func(i: int):
		ui.scoreboard_sort=SORTS[i]
		ui.scoreboard_ascending=false
		ui._show_page(ui.active_page))
	var direction:=E.action(b,Rect2(BW-150,6,150,35),"↑ По возрастанию" if ui.scoreboard_ascending else "↓ По убыванию",func():
		ui.scoreboard_ascending=not ui.scoreboard_ascending
		ui._show_page(ui.active_page))
	direction.name="StatsLastMatchSortDirection"

static func _team_title(data: Dictionary,own: bool) -> String:
	return "Ваша команда" if own else str(data["opponent"])

static func _player_cell(ui,b: Control,r: Rect2,p: Dictionary,data: Dictionary,is_own: bool) -> void:
	if p.is_empty():
		E.rect(b,Rect2(r.position.x+3,r.position.y+(r.size.y-24)/2,24,24),E.INNER,SW,4,E.EDGE,1)
		E.label(b,Rect2(r.position.x+3,r.position.y+(r.size.y-24)/2,24,24),"—",10,E.FAINT,false,HORIZONTAL_ALIGNMENT_CENTER,SW)
		E.label(b,Rect2(r.position.x+38,r.position.y,r.size.x-38,r.size.y),"—",12,E.FAINT,false,HORIZONTAL_ALIGNMENT_LEFT,SW)
		return
	var party: Dictionary=data["party_info"].get(str(p.get("id","")),{})
	var name:=Parties.prefix(party)+str(p.get("name","—"))+(" ★" if str(p.get("id",""))==str(data["mvp_id"]) else "")
	# Reuse the game's canonical profile button and avatar. Never open a
	# fabricated profile when a historical identity is no longer available.
	var button: Button=ui._profile_button("you" if is_own else str(p["id"]),name,roundi(E.lp(32)),0)
	button.name="StatsLastPlayer_"+str(p["id"]).replace("/","_")
	E.button_skin(button,12,true)
	button.custom_minimum_size=Vector2.ZERO
	button.add_theme_constant_override("icon_max_width",roundi(E.lp(28)))
	button.add_theme_constant_override("h_separation",roundi(E.lp(7)))
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var card: Dictionary=data["card"]
	var lobby: Dictionary=card.get("lobby",{}) if card.get("lobby",{}) is Dictionary else {}
	var snapshot:=Badge.snapshot(lobby,str(p.get("id","")))
	var recorded_elo: Variant=snapshot.get("elo",p.get("elo"))
	if E.count(recorded_elo):button.tooltip_text+="\n"+Badge.description(int(recorded_elo),true,int(snapshot.get("rank",0)))
	var club:=Clubs.recorded(p,lobby)
	if not club.is_empty():
		button.tooltip_text+="\nКлуб в матче: "+club
		Clubs.attach(ui,button,club,E.lp(18),true)
		var emblem:=button.get_node_or_null("ProfessionalClubBadge") as Control
		if is_instance_valid(emblem):E.mark(emblem)
	var prospect:=Attributes.match_prospect(lobby,str(p.get("id","")))
	if not prospect.is_empty():button.tooltip_text+="\n"+Attributes.prospect_hint(prospect,"ru")
	var grief:=Grief.tooltip(p,true)
	if not grief.is_empty():button.tooltip_text+="\n"+grief
	if bool(p.get("potential_account_buyer",false)):button.tooltip_text+="\nВозможная покупка аккаунта — не доказательство."
	if bool(p.get("potential_smurf",false)):button.tooltip_text+="\nВозможный смурф — не доказательство."
	if not party.is_empty():button.tooltip_text+="\n"+str(party.get("tooltip",""))
	var tail:=0.0
	if E.count(recorded_elo):
		var rank:=Badge.make(int(recorded_elo),true,E.lp(19),int(snapshot.get("rank",0)),E.lp(19))
		E.place(b,rank,Rect2(r.end.x-23,r.position.y+(r.size.y-19)/2,19,19),SW)
		tail=24.0
	E.place(b,button,Rect2(r.position.x+3,r.position.y+4,r.size.x-6-tail,r.size.y-8),SW)

static func _table(ui,parent: Control,data: Dictionary,side: int) -> void:
	var b:=E.band(parent,310)
	b.name="FaceitStatsLastTeam%d"%side
	if parent is ScrollContainer:b.custom_minimum_size.x=E.lp(740)
	var own:=side==0;var score: Array=data["score"];var points: int=score[side];var other: int=score[1-side]
	var tone:=_tone(points,other)
	var fill:=Color("#251c21") if points<other else Color("#1a2522") if points>other else E.INNER
	E.rect(b,Rect2(1,1,SW-2,51),fill,SW,7)
	E.rect(b,Rect2(1,1,SW-2,2),tone,SW)
	E.rect(b,Rect2(15,11,29,29),Color("#33363d"),SW,5)
	E.label(b,Rect2(15,11,29,29),"◇",18,E.MUTED,true,HORIZONTAL_ALIGNMENT_CENTER,SW)
	E.label(b,Rect2(54,4,SW-232,46),_team_title(data,own),15,E.TEXT,true,HORIZONTAL_ALIGNMENT_LEFT,SW)
	E.label(b,Rect2(SW-168,5,107,43),_outcome(points,other),11,E.MUTED,false,HORIZONTAL_ALIGNMENT_RIGHT,SW)
	E.label(b,Rect2(SW-57,5,39,43),_score_label(points),20,tone,true,HORIZONTAL_ALIGNMENT_RIGHT,SW)
	E.rect(b,Rect2(1,53,SW-2,35),Color("#15171a"),SW)
	var widths: Array=[167,77,46,46,46,62,70,69,72,61,83]
	var width_scale: float=(SW-26.0)/799.0
	var xs: Array=[13.0]
	for width: int in widths:xs.append(float(xs[-1])+width*width_scale)
	var headers: Array=["ИГРОК","РОЛЬ","K","D","A","K/D","ADR","HS%","KAS%","2K+","RATING"]
	for j in headers.size():
		E.label(b,Rect2(xs[j],53,widths[j]*width_scale,35),headers[j],10,E.MUTED,true,HORIZONTAL_ALIGNMENT_LEFT if j==0 else HORIZONTAL_ALIGNMENT_CENTER,SW)
	var rows:=Data.sorted_team(data["roster"],side,str(ui.scoreboard_sort),bool(ui.scoreboard_ascending),int(data["rounds"]))
	if rows.is_empty() and own and not data["personal"].is_empty():
		var partial: Dictionary=data["personal"].duplicate();partial["id"]=data["own_id"];partial["name"]=str(partial.get("name",E.Accounts.nickname(ui.career)));rows.append(partial)
	for i in range(5):
		var p: Dictionary=rows[i] if i<rows.size() else {}
		var is_own:=not p.is_empty() and str(p.get("id",""))==str(data["own_id"])
		var y:=88.0+i*44.0
		E.rect(b,Rect2(1,y+1,SW-2,43),Color("#23282a") if is_own else Color("#1a1c20") if i%2==0 else E.PANEL,SW)
		if is_own:E.rect(b,Rect2(1,y+1,3,43),E.ORANGE,SW)
		_player_cell(ui,b,Rect2(xs[0],y,widths[0]*width_scale,44),p,data,is_own)
		var role:=Role.recorded(p)
		var role_text: String="Энтри" if role=="ENTRY" else Role.title(role,true) if role!="—" else "—"
		var lab:=E.label(b,Rect2(xs[1],y,widths[1]*width_scale,44),role_text,11,E.MUTED if role=="—" else Role.ink(role),false,HORIZONTAL_ALIGNMENT_CENTER,SW)
		if role!="—":lab.tooltip_text=Role.hint(role,true)
		var keys: Array=["KILLS","DEATHS","ASSISTS","K/D","ADR","HS %","KAS %","MULTI","RATING"]
		for j in keys.size():
			var value: Variant=Data.metric(p,keys[j],int(data["rounds"]))
			var decimals:=2 if j in [3,8] else 1 if j in [4,5,6] else 0
			var tint:=E.FAINT if value==null else E.LOSS if j==8 and float(value)<0.95 else E.WIN if j==8 and float(value)>=1.10 else E.TEXT
			E.label(b,Rect2(xs[j+2],y,widths[j+2]*width_scale,44),E.number(value,decimals),12,tint,is_own or j==8,HORIZONTAL_ALIGNMENT_CENTER,SW)
		if i<4:E.rect(b,Rect2(0,y+43,SW,1),E.LINE,SW)

static func build(ui,parent: VBoxContainer,career: Dictionary) -> void:
	E.prepare(parent)
	parent.name="PageContent_LAST"
	E.heading(ui,parent,"Последний матч","Итог встречи и подробный протокол игроков.",true)
	var data:=Data.project(career)
	if data.is_empty():
		var empty:=E.band(parent,140)
		empty.name="FaceitStatsLastMatchEmpty"
		E.label(empty,Rect2(20,25,BW-40,41),"Пока нет завершённых матчей",22,E.TEXT,true)
		E.label(empty,Rect2(20,70,BW-40,45),"После матча здесь появятся его результат и сохранённый протокол.",14,E.MUTED)
		return
	var width:=E.available(ui)
	_banner(parent,data,width<1100.0)
	_personal(ui,parent,career,data,width<1100.0)
	_sort_row(ui,parent)
	var teams: BoxContainer=HBoxContainer.new() if width>=1350.0 else VBoxContainer.new()
	teams.add_theme_constant_override("separation",roundi(E.lp(16)));parent.add_child(teams)
	for side in range(2):
		if width<740.0:
			var scroll:=ScrollContainer.new();scroll.name="StatsLastTeamScroll%d"%side;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
			scroll.custom_minimum_size.y=E.lp(325);scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;teams.add_child(scroll);_table(ui,scroll,data,side)
		else:_table(ui,teams,data,side)
	var note:=E.band(parent,34,false)
	var caption: String="— Нет сохранённых данных для расчёта показателя." if data["roster"].size()==10 else "— Полный протокол 10 игроков не сохранён; показаны только известные данные."
	E.label(note,Rect2(0,0,BW,17),caption,11,E.MUTED)
	E.label(note,Rect2(0,17,BW,17),"2K+ — раунды с двумя и более убийствами · KAS — убийство, помощь или выживание.",11,E.MUTED)
	E.footer(parent,"Матч №"+E.number(data.get("number"))+" · данные сохранённого протокола.")
