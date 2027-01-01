extends RefCounted
const Kit=preload("res://scripts/hltv_teams/kit.gd")

## Shared by My lineup, Contracts, recruitment, and a vacancy's roster.
## A contact is a FACEIT account. An unknown teammate is a person, not
## permission to resolve their private FACEIT handle or their second account.
const K=preload("res://scripts/contracts_kit.gd")
const D=preload("res://scripts/cyber_design.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Links=preload("res://scripts/link_faceit_connections.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Role=preload("res://scripts/role_choice.gd")
const Roles=preload("res://scripts/hltv_teams/role_labels.gd")
const Level=preload("res://scripts/faceit_level_badge.gd")
const Recent=preload("res://scripts/faceit_recent_stats.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Circuit=preload("res://scripts/amateur_circuit.gd")
const OpenStats=preload("res://scripts/open_circuit_score_ui.gd")
const TeamLife=preload("res://scripts/team_life.gd")

static func shown(p: Dictionary) -> bool:
	return not p.is_empty() and not p.has("retired_day") and not bool(p.get("retired",false)) and not bool(p.get("faceit_no_account",false)) and not bool(p.get("locked",false)) and not bool(p.get("darknet_contract",false))

static func contact(id: String,p: Dictionary) -> Dictionary:
	var ok:=shown(p) and str(p.get("id",""))==id
	var nick:=str(p.get("name","")) if id.begins_with("npc_alt_") else str(p.get("faceit_name",p.get("name","")))
	if nick.is_empty() or nick==id: ok=false
	return {"id":id,"nick":nick if ok else "Профиль недоступен","known":ok,
		"role":Role.preferred(p) if ok else "—","elo":int(p.get("elo",-1)) if ok else -1,
		"matches":int(p.get("matches",-1)) if ok else -1,
		"uid":Links.faceit_profile_uid(p)}

static func _primary(c: Dictionary) -> Dictionary:
	var account:=Accounts.state(c)
	var slot:="main" if account["own"].has("main") else str(account["active"])
	var record: Dictionary=account["own"].get(slot,{})
	var nick:=str(record.get("name",c.get("player_name","Ты")))
	return {"id":"you","nick":nick,"role":Role.preferred(c),"known":not record.is_empty(),"slot":slot,
		"elo":int(Accounts.primary(c,"elo",-1)),"matches":int(Accounts.primary(c,"matches",-1))}

static func _member(c: Dictionary,id: String,verification: Dictionary,friend_account: bool) -> Dictionary:
	if id=="you": return _primary(c)
	var is_friend: bool=friend_account and id in c.get("faceit_social",{}).get("friends",[])
	if id.begins_with("npc_alt_"):
		return contact(id,Accounts.alias_record(c,id) if is_friend else {})
	var person:=Accounts.owner(c,id)
	if is_friend: return contact(id,person)
	if shown(person) and Links.person_fields_visible(c,person,"you",verification):
		var public_account:=contact(id,person)
		public_account["needs_link"]=true
		return public_account
	# There is no public account-person link. Stick to the roster identity.
	var nick:=str(person.get("name",""))
	return {"id":id,"nick":nick if not nick.is_empty() and nick!=id else "Участник команды",
		"known":false,"role":Role.preferred(person),"elo":-1,"matches":-1}

static func recent(c: Dictionary,item: Dictionary) -> Dictionary:
	var id:=str(item["id"])
	var raw: Variant=[]
	if bool(item["known"]):
		if id=="you": raw=Accounts.primary(c,"faceit_history",[])
		else:
			var p:=Accounts.alias_record(c,id) if id.begins_with("npc_alt_") else Accounts.owner(c,id)
			raw=p.get("history",[])
	# Use the same last-20 window as the profile. A missing result or date
	# in a legacy entry isn't evidence of a defeat. Ignore generated games.
	var actual:=[]
	var seen:={}
	if raw is Array:
		for i in range(maxi(0,raw.size()-20),raw.size()):
			var r: Variant=raw[i]
			if not r is Dictionary or not r.get("won") is bool: continue
			if bool(r.get("generated_history",false)) or r.has("prehistory_id") or int(r.get("day",0))<=0: continue
			if not Recent._valid_counter(r.get("kills")) or not Recent._valid_counter(r.get("deaths")): continue
			var rounds:=int(r["rounds"]) if Recent._valid_counter(r.get("rounds")) else 0
			if rounds>0 and (int(r["deaths"])>rounds or int(r["kills"])>5*rounds): continue
			var key:=str(r.get("profile_match_id",""))
			if not key.is_empty():
				if seen.has(key): continue
				seen[key]=true
			actual.append(r)
	var stats:=Recent.stats({"history":actual},"live")
	stats["last_five"]=actual.slice(maxi(0,actual.size()-5))
	return stats

static func _open_account(ui,id: String,uid: String,needs_link: bool) -> void:
	# A sale or withdrawn disclosure while the clock is running must not turn
	# an old row into a shortcut to a different or newly private account.
	var c: Dictionary=ui.career
	var p:=Accounts.alias_record(c,id) if id.begins_with("npc_alt_") else Accounts.owner(c,id)
	var valid:=shown(p) and not uid.is_empty() and Links.faceit_profile_uid(p)==uid
	if valid:
		if needs_link: valid=Links.person_fields_visible(c,p)
		else: valid=id in c.get("faceit_social",{}).get("friends",[])
	if valid: ui._open_context_profile(id,"FACEIT")
	elif ui.active_page in ["CAREER","ROSTER"] and not K.busy(ui): ui._show_page(ui.active_page)

static func profile(ui,row: Control,item: Dictionary) -> void:
	var id:=str(item["id"])
	var nick:=str(item["nick"])
	if not bool(item["known"]):
		var hidden:=K.cell(ui,row,nick+("   ·   замена" if item.get("standin",false) else ""),-1,K.DIM,true)
		hidden.tooltip_text="Публичный профиль FACEIT не указан."
		return
	var self_main: bool=id=="you" and str(ui.career.get("faceit_accounts",{}).get("active","main"))!=item.get("slot","main")
	var open:=_open_account.bind(ui,id,str(item.get("uid","")),bool(item.get("needs_link",false)))
	if id=="you":
		open=Callable(ui,"_open_career_page").bind("PROFILE") if self_main else Callable(ui,"_open_context_profile").bind(id,"FACEIT")
	var b: Button=ui._button("",open,false)
	b.text=nick+("   ·   ты" if id=="you" else ("   ·   замена" if item.get("standin",false) else ""))
	b.tooltip_text=nick+("   ·   Моя карьера" if self_main else "   ·   Профиль FACEIT")
	b.set_meta("profile_id",id)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.icon=Art.account_avatar(ui.career,id,str(item.get("slot","")) if id=="you" else "")
	b.expand_icon=true
	b.add_theme_constant_override("icon_max_width",25)
	b.add_theme_constant_override("h_separation",7)
	b.custom_minimum_size=Vector2(70,30)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",K.TEAL if id=="you" else K.INK)
	b.add_theme_color_override("font_hover_color",K.SKY)
	b.add_theme_stylebox_override("normal",K.Portal.surface(Color.TRANSPARENT,Color.TRANSPARENT,1))
	b.add_theme_stylebox_override("hover",K.Portal.surface(Color("#294660"),K.EDGE,1))
	b.add_theme_stylebox_override("pressed",K.Portal.surface(Color("#31526c"),K.SKY,1))
	row.add_child(b)

static func role_cell(ui,row: Control,role: String,width: int,details: Dictionary={}) -> void:
	var dual:=not str(details.get("assignment","")).is_empty()
	var title:=Role.title(role,true) if width>=122 else role
	if dual: title="%s  →  %s"%[details["main"],details["slot"]]
	elif role not in Role.ROLES and str(details.get("slot","")) in Role.ROLES: title=str(details["slot"])
	var label:=K.cell(ui,row,title,width,details.get("ink",Role.ink(role)),true)
	label.tooltip_text=str(details.get("hint",Role.title(role,true)))

static func elo_cell(ui,row: Control,item: Dictionary,width: float) -> void:
	var elo:=int(item["elo"])
	var slot:=D.row(row,true,2)
	slot.size_flags_horizontal=Control.SIZE_FILL
	slot.alignment=BoxContainer.ALIGNMENT_END
	slot.custom_minimum_size.x=82 if width>=545 else 58
	if width>=545 and elo>=100: slot.add_child(Level.make(elo,true,22,0,22))
	var label:=K.cell(ui,slot,str(elo) if elo>=0 else "—",52,K.SKY,true,HORIZONTAL_ALIGNMENT_RIGHT)
	label.tooltip_text="ELO основного аккаунта" if item["id"]=="you" else "FACEIT ELO"

static func _sequence(ui,row: Control,games: Array) -> void:
	var rail:=D.row(row,true,3)
	rail.size_flags_horizontal=Control.SIZE_FILL
	rail.custom_minimum_size.x=108
	rail.alignment=BoxContainer.ALIGNMENT_CENTER
	for i in range(-5,0):
		var data: Dictionary=games[i] if games.size()>=-i else {}
		var won:=bool(data.get("won",false))
		var token:=K.cell(ui,rail,"·" if data.is_empty() else ("+" if won else "−"),18,K.DIM if data.is_empty() else (K.TEAL if won else K.ROSE),true,HORIZONTAL_ALIGNMENT_CENTER,15)
		token.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if data.is_empty():
			token.tooltip_text="Нет данных"
			continue
		var tint:=Color("#1b443e") if won else Color("#452d39")
		token.add_theme_stylebox_override("normal",K.Portal.surface(tint,tint,0))
		token.tooltip_text="%s · %s\n%s   %s   ·   %d/%d"%[Calendar.date_text(int(data["day"])),str(data.get("map","")),"Победа" if won else "Поражение",str(data.get("score","")),int(data["kills"]),int(data["deaths"])]

static func form(ui,row: Control,item: Dictionary,adr: bool,wr: bool,sequence: bool=false) -> void:
	var stats:=recent(ui.career,item)
	var count:=int(stats["count"])
	var hint:="FACEIT · %d матчей карьеры в последних 20, без предыстории"%count if count>0 else "Нет доступных матчей карьеры в последних 20"
	if adr:
		var damage:=K.cell(ui,row,"%.1f"%stats["adr"] if float(stats["adr"])>=0 else "—",58,K.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
		damage.tooltip_text=hint+" · ADR по картам с данными об уроне"
	var ratio:=K.cell(ui,row,"%.2f"%stats["kd"] if bool(stats["kd_available"]) else "—",52,K.INK,false,HORIZONTAL_ALIGNMENT_RIGHT)
	ratio.tooltip_text=hint+" · K/D"
	if wr:
		var wins:=K.cell(ui,row,"%d%%"%roundi(float(stats["winrate"])) if count>0 else "—",82,K.TEAL if count>0 else K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
		wins.tooltip_text=hint+" · Победы"
	if sequence: _sequence(ui,row,stats["last_five"])

static func table_row(parent: Control,index: int,human: bool=false) -> BoxContainer:
	var panel:=PanelContainer.new()
	var bg:=Color("#173748") if human else (K.DEEP if index%2==0 else K.PAPER)
	var style:=K.Portal.surface(bg,bg,1)
	style.content_margin_left=8
	style.content_margin_right=8
	style.set_border_width_all(0)
	if human:
		style.border_width_left=3
		style.border_color=K.TEAL
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	var row:=D.row(panel,true,8)
	row.custom_minimum_size.y=30
	return row

static func header(ui,parent: Control,width: float,tail: int=0,show_number: bool=true) -> void:
	var row:=table_row(parent,0)
	row.custom_minimum_size.y=24
	if show_number: K.cell(ui,row,"№",23,K.DIM)
	K.cell(ui,row,"Игрок",-1,K.DIM,true)
	K.cell(ui,row,"Роль",role_width(width),K.DIM)
	K.cell(ui,row,"ELO",82 if width>=545 else 58,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=760: K.cell(ui,row,"ADR",58,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=545: K.cell(ui,row,"K/D",52,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=660: K.cell(ui,row,"Победы",82,K.DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	if width>=840: K.cell(ui,row,"Форма  ·  5",108,K.DIM,false,HORIZONTAL_ALIGNMENT_CENTER).tooltip_text="Пять последних матчей. Новый справа."
	if tail>0: K.cell(ui,row,"",tail)

static func role_width(width: float) -> int:
	if width>=840: return 160
	return 134 if width>=760 else (115 if width>=580 else 76)

# Reuse _member and profile so cards have the same privacy checks as the table.
static func cards(ui,parent: Control,entries: Array,professional: bool,origin: bool,invite: Callable=Callable()) -> void:
	var strip:=D.row(parent,true,18)
	strip.name="HLTVStartingFive"
	var visibility:=Links.visibility_snapshot(ui.career)
	var wide:=D.width(ui)>=2200
	for i in 5:
		var frame:=PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		strip.add_child(frame)
		var src:Dictionary={}
		if i<entries.size(): src=entries[i] if entries[i] is Dictionary else {"id":str(entries[i])}
		var id:=str(src.get("id",""))
		frame.add_theme_stylebox_override("panel",Kit.skin(Kit.CARD,Kit.BLUE if id=="you" else Kit.LINE,14))
		var box:=D.column(frame)
		box.add_theme_constant_override("separation",0)
		if id.is_empty():
			var vacant:=K.cell(ui,box,"Свободное место",-1,K.DIM,true,HORIZONTAL_ALIGNMENT_CENTER,20)
			vacant.custom_minimum_size.y=275
			if invite.is_valid():
				var callup:=K.button(ui,box,"Пригласить",invite,true)
				callup.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			continue
		var item:=_member(ui.career,id,visibility,not professional and not origin)
		item["standin"]=bool(src.get("medical_standin",false))
		var details:=Roles.describe(ui.career,id,src,true) if professional else {}
		var portrait:=Control.new()
		portrait.custom_minimum_size.y=325 if wide else 230
		portrait.clip_contents=true
		box.add_child(portrait)
		var photo:Texture2D=null
		if item.known: photo=Art.account_avatar(ui.career,id,str(item.get("slot","")) if id=="you" else "")
		Kit.cover(portrait,photo,str(item.nick))
		var caption:=VBoxContainer.new()
		portrait.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top=-112
		caption.offset_bottom=-11
		caption.offset_left=17
		caption.offset_right=-17
		caption.alignment=BoxContainer.ALIGNMENT_END
		var name_row:=D.row(caption,true,6)
		profile(ui,name_row,item)
		var identity:=name_row.get_child(0) as Control
		identity.add_theme_font_override("font",Kit.BOLD)
		identity.add_theme_font_size_override("font_size",27 if wide else 21)
		if identity is Button: identity.icon=null
		var rating:=int(item.elo)
		K.cell(ui,name_row,"%d ELO"%rating if rating>=100 else "—",124 if wide else 95,K.SKY,true,HORIZONTAL_ALIGNMENT_RIGHT,16 if wide else 14)
		var role:=str(details.get("heading",Role.title(str(item.role),true)))
		var assignment:=str(details.get("assignment",""))
		if not assignment.is_empty(): role+="   ·   "+assignment
		K.cell(ui,caption,role,-1,K.INK,false,HORIZONTAL_ALIGNMENT_LEFT,16)
		var stats:=recent(ui.career,item)
		var stat_row:=D.row(box,true,6)
		stat_row.custom_minimum_size.y=106 if wide else 85
		var fields:=[["ADR","%.1f"%stats.adr if float(stats.adr)>=0 else "—"],["K/D","%.2f"%stats.kd if stats.kd_available else "—"],["Победы","%d%%"%roundi(float(stats.winrate)) if int(stats.count)>0 else "—"]]
		for pair in fields:
			var field:=D.column(stat_row)
			field.alignment=BoxContainer.ALIGNMENT_CENTER
			K.cell(ui,field,pair[0],-1,K.DIM,false,HORIZONTAL_ALIGNMENT_CENTER,15)
			K.cell(ui,field,pair[1],-1,K.INK,true,HORIZONTAL_ALIGNMENT_CENTER,23 if wide else 18)
		var form_line:=D.row(box,true,6)
		form_line.custom_minimum_size.y=60
		K.cell(ui,form_line,"    Форма",-1,K.DIM,true,HORIZONTAL_ALIGNMENT_LEFT,16)
		_sequence(ui,form_line,stats.last_five)
		var end:=Control.new()
		end.custom_minimum_size.x=15
		form_line.add_child(end)

static func build(ui,parent: Control,entries: Array,width: float,remove: Callable=Callable(),invite: Callable=Callable(),professional: bool=false,origin: bool=false,slots: int=5) -> void:
	var c: Dictionary=ui.career
	var trim:=width-(110.0 if remove.is_valid() else 0.0)
	var can_number:=trim>=475.0
	var tail:=102 if remove.is_valid() else 0
	if trim<360 and tail>0:
		tail=40
		trim=width-48
	var box:=D.column(parent)
	box.add_theme_constant_override("separation",2)
	header(ui,box,trim,tail,can_number)
	var visibility:={}
	# For one's own FACEIT draft the named contacts are known as accounts,
	# not proof of their real-world identity. Unknown rosters need one snapshot.
	if professional or origin:
		visibility=Links.visibility_snapshot(c)
	else:
		for entry in entries:
			if str(entry)!="you" and str(entry) not in c.get("faceit_social",{}).get("friends",[]):
				visibility=Links.visibility_snapshot(c)
				break
	for i in range(slots):
		if i>=entries.size():
			var vacant:=table_row(box,i)
			if can_number: K.cell(ui,vacant,str(i+1),23,K.DIM)
			K.cell(ui,vacant,"Свободное место",-1,K.DIM)
			if invite.is_valid(): K.button(ui,vacant,"Пригласить",invite)
			continue
		var src: Dictionary=entries[i] if entries[i] is Dictionary else {"id":str(entries[i])}
		var id:=str(src.get("id",""))
		var item:=_member(c,id,visibility,not professional and not origin)
		item["standin"]=bool(src.get("medical_standin",false))
		var row:=table_row(box,i,id=="you")
		if can_number: K.cell(ui,row,str(i+1),23,K.TEAL if id=="you" else K.DIM)
		profile(ui,row,item)
		var details:=Roles.describe(c,id,src,true) if professional else {}
		role_cell(ui,row,str(details.get("main",item["role"])),role_width(trim),details)
		elo_cell(ui,row,item,trim)
		if trim>=545: form(ui,row,item,trim>=760,trim>=660,trim>=840)
		if remove.is_valid():
			if id=="you":
				K.cell(ui,row,"",tail)
			else:
				var clear:=K.button(ui,row,"Освободить" if tail>40 else "−",remove.bind(id))
				clear.tooltip_text="Освободить место: "+str(item["nick"])
				clear.custom_minimum_size.x=tail
				clear.set_meta("amateur_action",true)

static func fixtures(c: Dictionary) -> String:
	# A finalist list can omit the human after their semifinal defeat.
	# Show a real remaining opponent only when this team actually plays.
	var e:=Circuit.current(c)
	var index:=Circuit.Format.human_index(e)
	var day:=int(e.get("day",0))
	if index>=0 and Circuit.Format.player_reserve(e,day)>0:
		var teams: Array=e.get("teams",[])
		var finals: Array=e.get("finalists",[])
		var final:=int(e.get("round",0))==1
		var other:=index^1
		if final and finals.size()==2: other=int(finals[1] if int(finals[0])==index else finals[0])
		var rival:=OpenStats.team_name(e,other) if other>=0 and other<teams.size() else ""
		return "%s   ·   %s 18:00   ·   %s%s"%["Финал" if final else "Полуфинал",Calendar.date_text(day),"против " if not rival.is_empty() else "",rival]
	var key:=TeamLife.own_key(c)
	if not key.is_empty():
		var today:=TeamLife.appointment(c,key,int(c["day"]))
		if not today.is_empty(): return "Сегодня   ·   %s   ·   %s"%[Calendar.clock_text(int(today.get("start",TeamLife.TIME))),TeamLife.focus_label(today,true)]
	if index>=0: return "Путь в этом кубке завершён  ·  финал "+Calendar.date_text(day)
	if not e.is_empty(): return "Кубок без твоей команды  ·  "+Calendar.date_text(day)
	var opens:=int(c.get("pro_career",{}).get("amateur_circuit",{}).get("next_registration",1))
	if opens>int(c["day"]): return "Регистрация с "+Calendar.date_text(opens)
	return "Турниры миксов  ·  расписание и заявки в LINK"
