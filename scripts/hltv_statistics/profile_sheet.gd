extends RefCounted

## Native profile components shared by official statistics and the club page.
## Inputs are view models. Clicks are routed through the owning page's stack.
const K=preload("res://scripts/hltv_teams/kit.gd")
const Portal=preload("res://scripts/hltv_design.gd")
const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Names=preload("res://scripts/game_data.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const RoleLabels=preload("res://scripts/hltv_teams/role_labels.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Workspace=preload("res://scripts/interface_ui.gd")
const Attributes=preload("res://scripts/player_attributes.gd")
const Stint=preload("res://scripts/hltv_statistics/stint_stats.gd")
const MapMeta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Stats=preload("res://scripts/pro_stats.gd")
const FILL:=Control.SIZE_EXPAND_FILL
const CENTER:=Control.SIZE_SHRINK_CENTER

static func row(parent: Control,gap: int=12,wide: bool=true) -> BoxContainer:
	var box: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	box.size_flags_horizontal=FILL
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

static func text(parent: Control,value: String,px: int,ink: Color=K.WHITE,strong: bool=false,width: int=0,alignment: int=K.START) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_override("font",K.BOLD if strong else K.REG)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	label.horizontal_alignment=alignment
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if width!=0:
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if width>0: label.custom_minimum_size.x=width
		else: label.size_flags_horizontal=FILL
	parent.add_child(label)
	return label

static func rule(parent: Control,vertical: bool=false) -> void:
	var line:=ColorRect.new()
	line.color=K.LINE
	line.custom_minimum_size=Vector2(1,1)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if vertical: line.size_flags_vertical=FILL
	parent.add_child(line)

static func card(parent: Control,padding: int=20) -> VBoxContainer:
	var plate:=PanelContainer.new()
	plate.size_flags_horizontal=FILL
	plate.size_flags_vertical=FILL
	var style:=K.skin(K.CARD,K.LINE,12)
	style.set_content_margin_all(padding)
	plate.add_theme_stylebox_override("panel",style)
	parent.add_child(plate)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	plate.add_child(box)
	return box

static func title(parent: Control,value: String,symbol: String,detail: String="") -> BoxContainer:
	var line:=row(parent,11)
	line.custom_minimum_size.y=34
	var slot:=Control.new()
	slot.custom_minimum_size=Vector2(25,25)
	slot.size_flags_vertical=CENTER
	line.add_child(slot)
	K.icon(slot,symbol,0,0,24,K.GOLD if symbol=="cup" else K.SKY)
	text(line,value,23,K.WHITE,true,-1)
	if not detail.is_empty(): text(line,detail,16,K.MUTED)
	return line

static func button(parent: Control,value: String,action: Callable,tip: String="",px: int=17) -> Button:
	var b:=Button.new()
	b.text=value
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text=tip if not tip.is_empty() else value
	b.accessibility_name=b.tooltip_text
	b.custom_minimum_size.y=38
	b.add_theme_font_override("font",K.BOLD)
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_color_override("font_color",K.INK)
	b.add_theme_color_override("font_hover_color",K.WHITE)
	for key in ["normal","hover","pressed","focus"]:
		var skin:=K.skin(K.HIGH if key=="normal" else K.SELECTED,K.SKY if key=="focus" else K.CLEAR,7)
		skin.content_margin_left=15
		skin.content_margin_right=15
		b.add_theme_stylebox_override(key,skin)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func hero(ui,parent: Control,portrait: Texture2D,maps: Array,stats: Array,player: bool=false) -> BoxContainer:
	var plate:=PanelContainer.new()
	plate.size_flags_horizontal=FILL
	plate.add_theme_stylebox_override("panel",K.skin(K.CARD,K.LINE,13))
	parent.add_child(plate)
	# The most recent recorded map is a backdrop, not a fictional home map.
	if not maps.is_empty():
		var image:=Art.view(Art.map_art(str(maps[0].map)),Vector2.ZERO)
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.modulate=Color("#b9d8fa")
		plate.add_child(image)
		var gradient:=GradientTexture2D.new()
		var ramp:=Gradient.new()
		ramp.offsets=PackedFloat32Array([0.0,0.27,0.42,0.58,1.0])
		ramp.colors=PackedColorArray([Color("#142d4af0"),Color("#0c2139e7"),Color("#12335577"),Color("#0c1e34e7"),Color("#0e2035fa")])
		gradient.gradient=ramp
		var shade:=Art.view(gradient,Vector2.ZERO)
		shade.stretch_mode=TextureRect.STRETCH_SCALE
		plate.add_child(shade)
	var inset:=MarginContainer.new()
	for edge in ["top","bottom","left","right"]:
		inset.add_theme_constant_override("margin_"+edge,16 if edge in ["top","bottom"] else 24)
	plate.add_child(inset)
	var wide:=Workspace.workspace_size(ui).x>=1390
	var content:=row(inset,22,wide)
	var nameplate:=row(content,23)
	var size:=132 if player else 108
	var avatar:=Art.view(portrait,Vector2(size,size))
	avatar.size_flags_vertical=CENTER
	nameplate.add_child(avatar)
	var identity:=row(nameplate,8,false)
	identity.size_flags_vertical=CENTER
	var numbers:=row(content,12)
	numbers.size_flags_stretch_ratio=1.35
	numbers.size_flags_vertical=CENTER
	for i in stats.size():
		if i>0: rule(numbers,true)
		var metric:Array=stats[i]
		var item:=row(numbers,6,false)
		text(item,str(metric[0]),17,Color("#c1d5e9"),false,-1,K.MID)
		text(item,str(metric[1]),34,metric[2],true,-1,K.MID)
	return identity

static func tier_caption(tiers: Dictionary) -> String:
	return "T1   %d      /      T2   %d      /      T3   %d"%[tiers.T1,tiers.T2,tiers.T3]

static func rating_ink(rtg: float) -> Color:
	return K.GREEN if rtg>=1.15 else (K.RED if rtg<0.90 else K.WHITE)

static func _form_result(m: Dictionary,own_a: bool) -> Dictionary:
	return {"id":int(m.id),"day":MapMeta.end_day(m),"time":MapMeta.time_text(m),"map":m.map,
		"event":m.event,"tier":MapMeta.tier(m),"opponent":m.b if own_a else m.a,
		"score_for":int(m.score_a if own_a else m.score_b),"score_against":int(m.score_b if own_a else m.score_a),
		"won":own_a==(int(m.score_a)>int(m.score_b)),"team":m.a if own_a else m.b}

static func club_form(maps: Array,tag: String,limit: int=5) -> Array:
	var result:=[]
	var ordered:=[]
	for m in maps:
		if m.a==tag or m.b==tag: ordered.append(m)
	ordered.sort_custom(MapMeta.latest_first)
	var seen:={}
	for m in ordered:
		if result.size()>=limit: break
		if seen.has(int(m.id)): continue
		seen[int(m.id)]=true
		result.append(_form_result(m,m.a==tag))
	return result

static func player_form(played: Array) -> Array:
	var result:=[]
	for entry in played.slice(0,10):
		var m:=_form_result(entry.match,int(entry.row[Stats.SIDE])==0)
		m.rating=float(entry.row[Stats.RATING])
		result.append(m)
	return result

static func history_row(line: Control,entry: Dictionary={}) -> void:
	var head:=entry.is_empty()
	var m:Dictionary=entry.get("match",{})
	var raw:Array=entry.get("row",[])
	var game:Dictionary={} if head else _form_result(m,int(raw[Stats.SIDE])==0)
	var px:=16 if head else 18
	var ink:=K.MUTED if head else K.INK
	text(line,"Дата и время" if head else MapMeta.date_time(m),px,ink,head,202,K.MID)
	var slot:=Control.new()
	slot.custom_minimum_size=Vector2(63,29)
	slot.size_flags_vertical=CENTER
	line.add_child(slot)
	if head: K.txt(slot,"Тир",0,0,63,29,16,K.MUTED,true,K.MID)
	else: MapMeta.badge(slot,m,0,0)
	text(line,"Турнир" if head else str(m.event),px,ink,true,-1)
	text(line,"Карта" if head else str(m.map).capitalize(),px,ink,head,127)
	text(line,"Команда" if head else Names.club_display_name(game.team),px,ink,true,-1,K.END)
	for k in ["team","opponent"]:
		if head:
			var pad:=Control.new()
			pad.custom_minimum_size.x=33
			line.add_child(pad)
		else: line.add_child(Art.view(Art.logo(game[k]),Vector2(33,33)))
		if k=="team":
			var score:="Счёт" if head else "%d : %d"%[game.score_for,game.score_against]
			text(line,score,px,K.MUTED if head else (K.GREEN if game.won else K.RED),true,94,K.MID)
	text(line,"Соперник" if head else Names.club_display_name(game.opponent),px,ink,true,-1)
	text(line,"K / D / A" if head else "%d / %d / %d"%[raw[Stats.K],raw[Stats.D],raw[Stats.A]],px,ink,head,157,K.MID)
	text(line,"ADR" if head else "%.1f"%(float(raw[Stats.DMG])/int(m.rounds)),px,ink,head,83,K.MID)
	text(line,"RTG" if head else "%.2f"%raw[Stats.RATING],px,K.MUTED if head else rating_ink(raw[Stats.RATING]),true,81,K.MID)
	text(line,"" if head else "›",22,K.SKY,true,28,K.MID)

static func _tip(m: Dictionary) -> String:
	var opponent:=Names.club_display_name(str(m.opponent))
	var own:=Names.club_display_name(str(m.team))+"   " if m.has("team") else ""
	return "%s   ·   %s   ·   %s\n%s%d : %d   %s\nОткрыть протокол карты"%[Calendar.date_text(m.day)+"  "+str(m.time),m.event,str(m.map).capitalize(),own,m.score_for,m.score_against,opponent]

static func recent(parent: Control,maps: Array,open: Callable,empty_text:String="Нет официальных карт в архиве.") -> void:
	var box:=card(parent)
	box.name="HLTVProfileRecent"
	_recent_rows(box,maps,open,empty_text)

const CLUB_PAGE:=10

static func club_recent(parent: Control,maps: Array,open: Callable,tag: String,opts: Dictionary) -> void:
	var box:=card(parent)
	box.name="HLTVProfileRecent"
	var page:=int(opts.get("recent_page",-1)) if opts.get("recent_club","")==tag else -1
	_club_page(box,maps,open,tag,opts,page)

static func _club_page(box: VBoxContainer,maps: Array,open: Callable,tag: String,opts: Dictionary,page: int) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var last:=maxi(0,ceili(float(maps.size())/CLUB_PAGE)-1)
	page=-1 if maps.is_empty() else clampi(page,-1,last)
	# Keep the selected page on the existing back stack when opening a report.
	opts.recent_club=tag
	opts.recent_page=page
	if page<0:
		_recent_rows(box,maps.slice(0,5),open,"Нет официальных карт в архиве.")
		if not maps.is_empty():
			var expand:=button(box,"Открыть последние 50 карт",_club_page.bind(box,maps,open,tag,opts,0),
				"Показать до 50 официальных карт клуба. Сохранено: %d"%maps.size())
			expand.name="HLTVOpenClubMaps"
			expand.add_theme_color_override("font_color",K.SKY)
			expand.size_flags_horizontal=FILL
		return
	var start:=page*CLUB_PAGE
	var end:=mini(start+CLUB_PAGE,maps.size())
	title(box,"Карты клуба","calendar","Официальные   /   Сначала новые")
	var nav:=row(box,8)
	button(nav,"‹   Свернуть",_club_page.bind(box,maps,open,tag,opts,-1))
	text(nav,"%d–%d из %d"%[start+1,end,maps.size()],17,K.INK,true,-1,K.MID)
	var prev:=button(nav,"‹",_club_page.bind(box,maps,open,tag,opts,page-1),"Предыдущие карты",22)
	var next:=button(nav,"›",_club_page.bind(box,maps,open,tag,opts,page+1),"Следующие карты",22)
	prev.disabled=page==0
	next.disabled=page==last
	_recent_rows(box,maps.slice(start,end),open,"",true)

static func _recent_rows(box: VBoxContainer,maps: Array,open: Callable,empty_text: String,expanded: bool=false) -> void:
	var wins:=0
	for m in maps: wins+=int(m.won)
	if not expanded: title(box,"Последние карты","calendar","Победы: %d   /   Поражения: %d"%[wins,maps.size()-wins] if not maps.is_empty() else "")
	if maps.is_empty():
		rule(box)
		text(box,empty_text,18,K.MUTED)
		return
	var form:=row(box,5)
	for m in maps:
		var tint:=K.GREEN if m.won else K.RED
		var seg:=button(form,"В" if m.won else "П",open.bind(int(m.id)),_tip(m),15)
		seg.add_theme_stylebox_override("normal",K.skin(Color(tint,0.11),K.CLEAR,4))
		seg.add_theme_color_override("font_color",tint)
		seg.custom_minimum_size.y=28
		seg.size_flags_horizontal=FILL
	for m in maps.slice(0,CLUB_PAGE if expanded else 5):
		rule(box)
		var link:=button(box,"",open.bind(int(m.id)),_tip(m))
		link.name="HLTVRecentResult_"+str(m.id)
		link.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		link.custom_minimum_size.y=56
		link.size_flags_horizontal=FILL
		var line:=row(link,13)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var img:=Art.view(Art.map_art(str(m.map)),Vector2(84,48))
		img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.size_flags_vertical=CENTER
		line.add_child(img)
		var event:=row(line,3,false)
		event.size_flags_vertical=CENTER
		event.mouse_filter=Control.MOUSE_FILTER_IGNORE
		text(event,str(m.map).capitalize(),19,K.WHITE,true,-1)
		text(event,str(m.tier)+"   "+str(m.event),15,MapMeta.tint(m),false,-1)
		var date:=row(line,3,false)
		date.size_flags_horizontal=Control.SIZE_FILL
		date.size_flags_vertical=CENTER
		date.mouse_filter=Control.MOUSE_FILTER_IGNORE
		text(date,Calendar.date_text(m.day),16,K.INK,false,105,K.MID)
		text(date,str(m.time),15,K.MUTED,false,105,K.MID)
		line.add_child(Art.view(Art.logo(m.opponent),Vector2(34,34)))
		text(line,Names.club_display_name(m.opponent),18,K.INK,true,-1)
		text(line,"%d : %d"%[m.score_for,m.score_against],20,K.GREEN if m.won else K.RED,true,87,K.MID)
		if m.has("rating"): text(line,"%.2f"%m.rating,19,rating_ink(m.rating),true,64,K.MID)
		text(line,"›",24,K.SKY,true,18,K.MID)
		if m.has("rating"): link.tooltip_text+="\nРейтинг игрока: %.2f"%m.rating

static func stat_columns(parent: Control,member: Dictionary={}) -> void:
	var header:=member.is_empty()
	var values:=["В клубе с","Матчи","Карты","K/D","ADR","AVG","RTG"]
	if not header:
		var since:=Calendar.date_text(int(member.stint_start)) if member.has("stint_start") else "—"
		values=[since,member.get("club_matches","—"),member.get("maps","—"),Scene.metric(member,"kd"),Scene.metric(member,"adr"),Scene.metric(member,"avg_kills"),Scene.metric(member,"rating")]
	for i in values.size():
		var width:int=[124,84,78,82,82,80,82][i]
		var ink:=K.MUTED if header else K.INK
		if i==1: ink=K.SKY
		if str(values[i])=="—": ink=K.DIM
		elif not header and i==6: ink=rating_ink(float(values[i]))
		text(parent,str(values[i]),16 if header else 19,ink,header or i in [1,6],width,K.MID)

static func roster(ui,parent: Control,tag: String,members: Array,open: Callable,starters: bool=false) -> void:
	var lineup:=[]
	for person in members:
		# Do not put prepared view values into live players or contracts.
		var member:={"id":person.id,"name":person.name,"role":person.get("role","")}
		if starters:
			member.medical_standin=bool(person.get("medical_standin",false))
			member.ovr=Attributes.overall(Attributes.ensure(person.duplicate(true)))
		lineup.append(member)
	Stint.fill(Stint.Periods.new(ui.career),Scene.archive_cache(ui),tag,lineup)
	var box:=card(parent)
	box.name="HLTVCurrentLineup"
	preload("res://scripts/club_staff_ui.gd").bar(box,tag)
	title(box,"Стартовая пятёрка" if starters else "Действующий состав","team","С последнего перехода или возвращения")
	if lineup.is_empty():
		rule(box)
		text(box,"Нет подтверждённого состава.",18,K.MUTED)
		return
	var head:=row(box,4)
	text(head,"Игрок и основная роль",16,K.MUTED,true,-1)
	text(head,"FACEIT",16,K.MUTED,true,114,K.MID)
	stat_columns(head)
	var missing:=false
	for member in lineup:
		rule(box)
		var line:=row(box,4)
		var id:=str(member.id)
		var nameplate:=row(line,15)
		nameplate.custom_minimum_size.y=50
		var face:=button(nameplate,"",open.bind(id,str(member.name)),"Статистика: "+str(member.name))
		face.custom_minimum_size=Vector2(48,48)
		face.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		var avatar:=Art.view(Portal.portrait(ui,id),Vector2(48,48))
		face.add_child(avatar)
		avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var labels:=row(nameplate,0,false)
		labels.size_flags_vertical=CENTER
		var nick: Button
		if starters:
			nick=ui._nickname_button(id,str(member.name),19,K.WHITE)
			labels.add_child(nick)
			nick.name="ClubStarterNickname"
		else:
			nick=button(labels,str(member.name),open.bind(id,str(member.name)),"Статистика: "+str(member.name),19)
			nick.name="HLTVLineupPlayer_"+id
		nick.custom_minimum_size.y=26
		nick.size_flags_horizontal=FILL
		nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		nick.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		nick.add_theme_color_override("font_color",K.WHITE)
		var role:=RoleLabels.describe(ui.career,id,member,starters)
		var info:=str(role.heading)
		if starters:
			if member.medical_standin: info+="  ·  Замена"
		nick.tooltip_text+="\n"+str(role.hint)
		text(labels,info,15,role.ink,true,-1)
		if not str(role.assignment).is_empty():
			text(labels,role.assignment,15,K.INK,false,-1)
		Scene.faceit_strip(ui,line,id,{},false)
		var faceit:=line.get_child(-1) as Button
		faceit.custom_minimum_size=Vector2(114,38)
		faceit.size_flags_vertical=CENTER
		faceit.add_theme_font_size_override("font_size",15)
		faceit.add_theme_constant_override("icon_max_width",27)
		missing=missing or not member.has("club_matches")
		stat_columns(line,member)
	rule(box)
	var note:="Серия BO3 считается одним матчем. Показатели рассчитаны по сыгранным картам."
	if missing: note="«—» в счётчиках: неизвестна дата перехода или неполный архив. Серия BO3 считается одним матчем."
	var hint:=text(box,note,15,K.MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
