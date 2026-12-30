extends RefCounted

# A view of the currently signed-in competitive account, not the person's
# LINK address book. No name/UID joins between private platform identities.
const D=preload("res://scripts/link_workspace_ui.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const World=preload("res://scripts/faceit_world.gd")
const Comm=preload("res://scripts/identity_communication.gd")
const Connections=preload("res://scripts/link_faceit_connections.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Icons=preload("res://scripts/link_visuals.gd")

static func _action(ui,p: Control,label: String,cb: Callable,primary:=false) -> Button:
	var b: Button=ui._button(label,cb,false)
	p.add_child(b)
	D.action(b,primary)
	b.size_flags_horizontal=Control.SIZE_SHRINK_END
	b.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting
	return b

static func _allow(ui, req: bool, uid: String) -> bool:
	return ui.active_page=="SOCIAL" and not ui.faceit_workspace and ui.social_tab==("LINK_REQUESTS" if req else "LINK_FRIENDS") and not (ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting) and ui._faceit_can_resume() and not uid.is_empty() and Comm.active_uid(ui.career)==uid

static func _do(ui,id: String, uid: String,target_uid: String, op: String,req_stamp: int=-1) -> void:
	var req:=op in ["ACCEPT","DECLINE","CANCEL"]
	if not _allow(ui,req,uid): return
	var target:=World.profile(ui.career,id)
	if target.is_empty() or target_uid.is_empty() or Connections.faceit_profile_uid(target)!=target_uid: return
	var s:=Rules.social(ui.career)
	if Rules._blocked(s,id): return
	if req:
		var record: Dictionary=s.get("friend_requests",{}).get(id,{})
		if int(record.get("sent_minute",int(record.get("sent",-1))*1440))!=req_stamp: return
		if op=="CANCEL" and record.get("direction","OUT")=="OUT" and record.get("status")=="PENDING":
			ui._cancel_friend_request(id)
		elif op!="CANCEL" and record.get("direction","OUT")=="IN" and record.get("status")=="INCOMING":
			if op=="ACCEPT" and not Rules.friend_accept_reason(ui.career,id).is_empty(): return
			ui._respond_friend_request(id,op=="ACCEPT")
	elif Rules.is_friend_in(ui.career,s,id):
		if op=="PROFILE": ui._open_profile(id,"FACEIT")
		elif op=="WRITE" and not id in s.get("muted",[]) and Rules.can_message_in(ui.career,s,id): ui._open_social_contact(id)

static func _person_row(parent: Control,ui,id: String,p: Dictionary,sub: String,color: Color) -> HBoxContainer:
	var row:=D.h(parent,12)
	row.custom_minimum_size.y=58
	row.add_child(Icons.avatar(Art.account_avatar(ui.career,id),42))
	var who:=D.v(row,2)
	who.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=D.line(who,str(p.get("name",id)),17,D.TEXT)
	title.add_theme_font_override("font",D.BOLD)
	title.tooltip_text=title.text
	D.line(who,sub,14,color)
	return row

static func build(ui,parent: Control,req: bool) -> void:
	var sheet:=D.card(parent,1.0,D.SURFACE,20)
	sheet.name="LinkRelayRequestsView" if req else "LinkRelayFriendsView"
	if not ui._faceit_can_resume():
		D.line(sheet,"Войди в FACEIT",22,D.TEXT).add_theme_font_override("font",D.BOLD)
		D.line(sheet,"Этот раздел доступен только в личной сессии FACEIT. Контакты LINK хранятся отдельно.",16,D.DIM)
		_action(ui,sheet,"Перейти в FACEIT",Callable(ui,"_open_faceit_social").bind("INCOMING" if req else "FRIENDS"),true)
		return
	var c: Dictionary=ui.career
	var uid:=Comm.active_uid(c)
	if uid.is_empty(): return
	var s:=Rules.social(c)
	if not req:
		var tools:=D.h(sheet,10)
		var search:=D.search(tools,"LinkRelayFriendsSearch","Найти друга")
		_action(ui,tools,"Заявки в друзья",Callable(ui,"_set_social_tab").bind("LINK_REQUESTS"))
		var rows: Array=[]
		var people: Array=[]
		var live:=Rules.live_owners(c)
		for raw in s.get("friends",[]):
			var id:=str(raw)
			if not Rules.is_friend_in(c,s,id) or Rules._blocked(s,id): continue
			var person:=World.profile(c,id)
			var target_uid:=Connections.faceit_profile_uid(person)
			if person.is_empty() or target_uid.is_empty(): continue
			people.append([id,person,target_uid])
		people.sort_custom(func(a,b): return str(a[1].get("name","")).naturalnocasecmp_to(str(b[1].get("name","")))<0)
		var context: Dictionary={}
		var grid:=GridContainer.new()
		grid.add_theme_constant_override("h_separation",14)
		grid.add_theme_constant_override("v_separation",14)
		sheet.add_child(grid)
		var fit:=func(): grid.columns=clampi(int(sheet.size.x/520.0),1,2 if people.size()==4 else 3)
		sheet.resized.connect(fit)
		fit.call()
		for entry in people:
			var id:=str(entry[0])
			var p: Dictionary=entry[1]
			var muted: bool=id in s.get("muted",[])
			var status: String=Rules.public_presence(c,id,Rules.presence(c,id,ui.party_ids,live),context) if not muted else ""
			var card:=D.card(grid,1.0,D.WELL,18)
			var row:=_person_row(card,ui,id,p,"Без звука" if muted else ui._t(status),D.MINT if status=="ONLINE" else D.DIM)
			_action(ui,row,"Профиль",_do.bind(ui,id,uid,entry[2],"PROFILE"))
			var write:=_action(ui,row,"Написать",_do.bind(ui,id,uid,entry[2],"WRITE"),true)
			write.disabled=write.disabled or muted or not Rules.can_message_in(c,s,id)
			write.tooltip_text="Открыть переписку в FACEIT"
			rows.append([card.get_parent(),str(p.get("name","")).to_lower()])
		var empty:=D.line(sheet,"В этом аккаунте пока нет друзей." if rows.is_empty() else "По этому нику друзей не найдено.",16,D.DIM)
		empty.visible=rows.is_empty()
		search.text_changed.connect(func(value: String):
			var shown:=0
			for r in rows:
				r[0].visible=value.strip_edges().to_lower() in r[1]
				if r[0].visible: shown+=1
			empty.visible=shown==0)
		var full:=_action(ui,sheet,"Открыть список в FACEIT",Callable(ui,"_open_faceit_social").bind("FRIENDS"))
		full.tooltip_text="Открыть полный список друзей игрового аккаунта FACEIT"
	else:
		for direction in ["IN","OUT"]:
			var records:=Rules.request_rows(s,direction)
			var current: Array=[]
			for record in records:
				var id:=str(record["id"])
				if Rules._blocked(s,id) or record.status!=("INCOMING" if direction=="IN" else "PENDING"): continue
				var p:=World.profile(c,id)
				if not p.is_empty() and not Connections.faceit_profile_uid(p).is_empty(): current.append([record,p])
			D.line(sheet,("Входящие" if direction=="IN" else "Исходящие")+" · "+str(current.size()),21,D.TEXT).add_theme_font_override("font",D.BOLD)
			if current.is_empty(): D.line(sheet,"Нет новых заявок." if direction=="IN" else "Нет ожидающих заявок.",16,D.DIM)
			for item in current:
				var rec: Dictionary=item[0]
				var p: Dictionary=item[1]
				var id:=str(rec.id)
				var target_uid:=Connections.faceit_profile_uid(p)
				var stamp:=int(rec.get("sent_minute",int(rec.get("sent",-1))*1440))
				var row:=_person_row(sheet,ui,id,p,"Требует ответа" if direction=="IN" else "Ожидает ответа",D.DIM)
				if direction=="IN":
					var accept:=_action(ui,row,"Принять",_do.bind(ui,id,uid,target_uid,"ACCEPT",stamp),true)
					var reason:=Rules.friend_accept_reason(c,id)
					accept.disabled=accept.disabled or not reason.is_empty()
					if not reason.is_empty(): accept.tooltip_text=ui._t(reason)
					_action(ui,row,"Отклонить",_do.bind(ui,id,uid,target_uid,"DECLINE",stamp))
				else: _action(ui,row,"Отменить",_do.bind(ui,id,uid,target_uid,"CANCEL",stamp))
		_action(ui,sheet,"История заявок в FACEIT",Callable(ui,"_open_faceit_social").bind("INCOMING"))
