extends "res://scripts/player_mail_ui/kit.gd"

const Folders = preload("res://scripts/player_mail_ui/folders.gd")

static func _letter_row(ui,rows: Control,m: Dictionary,open: Callable,width: float,height: int) -> void:
	var fresh:=not bool(m.get("read",false))
	var id:=str(m.id)
	var small:=width<1110
	var medium:=width<1570
	var active:=Mail.opportunity(ui.career,m)
	var muted:=MUTED if fresh else DIM
	var ink:=INK if fresh else MUTED
	var tint:=sender_tint(m)
	var style:=paint(PAPER.lerp(tint,0.105 if fresh else 0.035))
	style.border_width_bottom=1
	style.border_color=Color("#3a3531")
	var tile:=_panel(rows,style)
	tile.name="MailRow_"+id
	tile.custom_minimum_size.y=68 if small else height
	var line:=_row(_panel(tile,paint(Color.TRANSPARENT,0,18,4)),12 if medium else 17)
	var indicator:=_panel(line,paint(BRICK if fresh else Color.TRANSPARENT,5))
	indicator.custom_minimum_size=Vector2(9,9)
	indicator.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if fresh: indicator.name="MailUnread_"+id
	_sender_face(ui,line,m,37 if height<58 else 42,tint)
	var words: Control=line
	if small:
		words=_column(line,4)
		words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var author:=sender(ui,m).replace("\n"," ").replace("\r"," ")
	var label:=_text(words,author,18 if fresh else 17,tint,fresh)
	_fit(label,0 if small else 214 if medium else 288,small)
	var item:=_row(words,12)
	var title:=subject(ui,m).replace("\n"," ").replace("\r"," ")
	var topic:=_fit(_text(item,title,UISizes.FONT_BODY,ink,fresh))
	var hint:=Folders.preview(ui,m)
	if not small and not hint.is_empty() and hint!=title:
		var natural:=topic.get_theme_font("font").get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(20,topic.get_theme_font_size("font_size"))).x
		topic.custom_minimum_size.x=clampf(ceilf(natural)+3,44,292 if medium else 426)
		topic.size_flags_horizontal=Control.SIZE_FILL
		var excerpt:=_fit(_text(item,"·   "+hint,16,muted))
		if height>=58:
			excerpt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			excerpt.max_lines_visible=2
			excerpt.custom_minimum_size.y=56
	if not active.is_empty():
		var until:=Folders._deadline(m,int(ui.career.get("day",1)))
		_chip(line,until,BRICK if int(m.expires)-int(ui.career.get("day",1))<=1 else AMBER).name="MailDeadline_"+id
	elif Mail.requires_open(m):
		_chip(line,"Награда",MINT)
	else:
		var state:=status_text(ui,m,active)
		if not state.is_empty() and not small: _chip(line,state,status_tint(state))
	var date:=Cal.date_text(int(m.get("day",1)))
	var stamp:=Folders._received(m)
	var current:=int(m.get("day",1))==int(ui.career.get("day",1))
	var received:=_text(line,(Cal.clock_text(int(m.minute)) if stamp!=date else "Сегодня") if current else date,16,BRICK if fresh else DIM,fresh)
	received.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	received.custom_minimum_size.x=105
	var description := "%s%s   ·   %s\n%s"%["Новое   ·   " if fresh else "",author,stamp,title]
	if not hint.is_empty(): description+="\n"+hint.left(260)
	if not active.is_empty(): description+="\nПоследний день для ответа: "+Folders._last_day(m)
	var link:=_hit_area(tile,"MailOpen_"+id,open,description,Folders._busy(ui))
	UISizes.set_button_hint(link,ui._t("Finish the current activity first."),description)

# Capture the current filtered order before _mail_open marks a message read.
# This keeps next/previous stable in Unread even after rows drop out or reorder.
static func _read(ui,id: int,order: PackedInt64Array) -> void:
	if Folders._busy(ui): return
	ui.set_meta("mail_read_order",order)
	ui._mail_open(id)

static func _open_one(ui,id: int) -> void:
	if Folders._busy(ui): return
	var order:=PackedInt64Array()
	for m in Folders.filtered(ui,Mail.state(ui.career).messages): order.append(int(m.id))
	if not order.has(id): order=PackedInt64Array([id])
	_read(ui,id,order)

static func _step(ui,id: int,index: int) -> void:
	if Folders._busy(ui) or Mail.find(ui.career,id).is_empty(): return
	ui.mail_page=floori(float(index)/PAGE_SIZE)
	ui._mail_open(id)

static func _reader_nav(ui,bar: Control,messages: Array,selected: Dictionary,compact: bool) -> Array:
	var back:=_button(bar,"К письмам" if compact else Folders._folder_name(ui.mail_filter),"MailClose",Callable(ui,"_mail_open").bind(0),"back")
	back.tooltip_text="К письмам: "+Folders._folder_name(ui.mail_filter)
	var edge:=Control.new()
	edge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(edge)
	var valid:={}
	for m in messages:
		if m is Dictionary: valid[int(m.id)]=m
	var order:=PackedInt64Array()
	for id in ui.get_meta("mail_read_order",PackedInt64Array()):
		if valid.has(id): order.append(id)
	# Home and LINK can open an exact letter without going through a row.
	# In that case recover a sensible order only from the current filters.
	if not order.has(int(selected.id)):
		order.clear()
		for letter in Folders.filtered(ui,messages): order.append(int(letter.id))
		if order.has(int(selected.id)): ui.set_meta("mail_read_order",order)
	var pos:=order.find(int(selected.id))
	var adjacent: Array=[]
	if pos<0 or order.size()<2: return adjacent
	_text(bar,"%d из %d"%[pos+1,order.size()],16,MUTED)
	for delta in [-1,1]:
		var next:=pos+int(delta)
		var prev: bool=delta<0
		var exists:=next>=0 and next<order.size()
		var cb:=_step.bind(ui,order[next] if exists else 0,next)
		var link:=_button(bar,"","MailDetailPrevious" if prev else "MailDetailNext",cb,"prev" if prev else "next")
		link.disabled=not exists or Folders._busy(ui)
		link.accessibility_name="Предыдущее письмо" if prev else "Следующее письмо"
		var note: String=ui._t("Finish the current activity first.") if Folders._busy(ui) else "Первое письмо" if prev else "Последнее письмо"
		if exists:
			var item: Dictionary=valid[order[next]]
			adjacent.append({"letter":item,"index":next,"prev":prev})
			link.tooltip_text="%s: %s"%[sender(ui,item),subject(ui,item)]
		UISizes.set_button_hint(link,note,link.tooltip_text)
	return adjacent

const Cover = preload("res://scripts/ui_cover_panel.gd")
const READER_BG := Color("#131f30")
const READER_EDGE := Color("#293a50")

static func _calendar_date(day: int,year: bool=false) -> String:
	var d:=Dates.date(day)
	var months:=["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
	return "%d %s"%[d.day,months[int(d.month)-1]]+(" "+str(d.year) if year else "")

static func _reader_list(ui,parent: Control,m: Dictionary,adjacent: Array,width: float) -> void:
	var panel:=_panel(parent,paint(READER_BG,16,29,29,READER_EDGE))
	panel.custom_minimum_size.x=clampf(width*0.23,320,478)
	var list:=_column(panel,37)
	var head:=_row(list)
	var folder: String="Архив" if m.get("archived",false) else "Входящие"
	var title:=_fit(_text(head,folder,26,INK,true))
	title.add_theme_font_override("font",Cover.HEADING)
	_text(head,_calendar_date(int(m.day)).to_upper(),18,BRICK,true)
	_rule(list)
	var items: Array=[{"letter":m}]
	for other in adjacent:
		if other.prev: items.push_front(other)
		else: items.append(other)
	for entry in items:
		var message: Dictionary=entry.letter
		var selected: bool=message.id==m.id
		var skin:=paint(Color("#1d3451") if selected else RAISED,5,23,22)
		skin.border_width_left=4 if selected else 0
		skin.border_color=BRICK
		var slot:=_panel(list,skin)
		var words:=_column(slot,16)
		var line:=_row(words)
		_fit(_text(line,sender(ui,message),18,sender_tint(message),true))
		var stamp:=int(message.get("minute",-1))
		_text(line,Cal.clock_text(stamp) if message.day==m.day and stamp>=0 else Cal.date_text(int(message.day)),18,MUTED)
		var heading:=_text(words,subject(ui,message),26,INK,true,true)
		heading.add_theme_font_override("font",Cover.HEADING)
		heading.max_lines_visible=3
		heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if not selected:
			var note:="%s · %s\n%s"%[sender(ui,message),Folders._received(message),subject(ui,message)]
			var nav:=_hit_area(slot,"MailAdjacent_"+str(message.id),_step.bind(ui,int(message.id),int(entry.index)),note,Folders._busy(ui),6)
			UISizes.set_button_hint(nav,ui._t("Finish the current activity first."),note)

static func _news_view(ui,detail: VBoxContainer,m: Dictionary,size: Vector2,adjacent: Array) -> void:
	var compact:=size.x<1400
	var body:=_row(detail,26)
	if size.x>=1170: _reader_list(ui,body,m,adjacent,size.x)
	var panel:=_panel(body,paint(READER_BG,16,1,1,READER_EDGE))
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var paper:=_column(panel,0)
	var banner:=_panel(paper,paint(Color.TRANSPARENT))
	banner.custom_minimum_size.y=200 if compact else 284
	var inset:=Cover.mount(banner,load("res://assets/ui/title_arena/stage.png"),Color("#101f31"),24 if compact else 53,24)
	var hero:=_column(inset,20)
	hero.alignment=BoxContainer.ALIGNMENT_CENTER
	var category:=Folders.category_name(letter_category(m))
	_text(hero,"КАРЬЕРНАЯ ПОЧТА    /    "+category.to_upper(),18,MINT,true,true)
	var topic:=subject(ui,m)
	if m.subject=="WELCOME_MAIL" and not compact: topic=topic.replace(" в карьерную","\nв карьерную")
	var title:=_text(hero,topic,35 if compact else 56,INK,true,true)
	title.name="MailSubject"
	title.add_theme_font_override("font",Cover.HEADING)
	title.add_theme_constant_override("line_spacing",-14)
	var inner:=_panel(paper,paint(Color.TRANSPARENT,0,24 if compact else 53,30 if compact else 42))
	var content:=_column(inner,26)
	var header:=_box(content,size.x>=850,17)
	if sender(ui,m)=="ESPORTS CAREER SIMULATOR":
		_image(header,preload("res://assets/brand/ftl-icon.svg"),63)
	else: _sender_face(ui,header,m,63,sender_tint(m))
	var names:=_column(header,4)
	_text(names,sender(ui,m),25,INK,true,true)
	_text(names,"Кому    "+str(ui.career.get("player_name","Игрок")),19,MUTED,false,true)
	var minute:=int(m.get("read_minute",-1))
	var stamp:="Получено    "+Folders._received(m)
	if minute>=0: stamp="Прочитано    %s, %s"%[_calendar_date(1+floori(float(minute)/1440),true),Cal.clock_text(minute%1440)]
	var read_stamp:=_text(header,stamp,19,MUTED,false,compact)
	if compact: read_stamp.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	read_stamp.tooltip_text="Получено    "+Folders._received(m)
	read_stamp.mouse_filter=Control.MOUSE_FILTER_PASS
	_rule(content)
	var copy:=Folders._body(ui,m)
	if m.subject=="WELCOME_MAIL" and not compact: copy=copy.replace(". Проверяй",".\nПроверяй")
	var text:=_text(content,copy if not copy.is_empty() else "Письмо без текста.",22 if compact else 30,Color("#e3eaf7"),false,true)
	text.add_theme_constant_override("line_spacing",10)
	var pad:=paint(Color.TRANSPARENT)
	pad.content_margin_top=35
	var footer:=_panel(content,pad)
	var actions:=HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",17)
	actions.add_theme_constant_override("v_separation",10)
	footer.add_child(actions)
	_actions(ui,actions,m,{})
	for b in actions.get_children():
		if not b is Button: continue
		b.custom_minimum_size=Vector2(134,61)
		b.add_theme_font_override("font",BOLD)
		b.add_theme_font_size_override("font_size",24)
		b.icon=null
		if b.name=="MailEvent":
			b.text+="    →"
			b.custom_minimum_size.x=270
		else: b.add_theme_color_override("font_color",INK)

static func letter_view(ui,box: VBoxContainer,m: Dictionary,size: Vector2,adjacent: Array) -> void:
	var scroll:=_scroll(box,"MailReaderScroll")
	_remember_scroll(ui,scroll)
	# Keep time-sensitive decisions and reports in the dedicated action layout.
	var news: bool=m.get("kind")=="INFO" and int(m.get("expires",0))<=1 and m.subject not in ["AIM_MONTHLY_RESULT","DM_MONTHLY_RESULT","EXPIRY_REMINDER"]
	var max_width:=1844.0 if news else 1620.0
	var frame:=_panel(scroll,paint(Color.TRANSPARENT,0,maxi(0,roundi((size.x-max_width)*0.5)+(5 if news else 0)),48 if news else 0))
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var detail:=_column(frame,18)
	detail.name="MailDetail"
	if news:
		_news_view(ui,detail,m,size,adjacent)
		return
	var columns:=size.x>=1010
	var body:=_box(detail,columns,14)
	var category:=letter_category(m)
	var active:=Mail.opportunity(ui.career,m)
	var tint:=sender_tint(m)
	var kind:=str(m["kind"])
	var compact:=size.y<740
	var paper:=_panel(body,paint(PAPER,18,24 if compact else 36,22 if compact else 32))
	paper.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	paper.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var letter:=_column(paper,18 if compact else 24)
	var narrow_aim := str(m.subject)=="AIM_MONTHLY_RESULT" and size.x<420.0
	var line:=_box(letter,not narrow_aim,6 if narrow_aim else 12)
	_chip(line,Folders.category_name(category),tint)
	if bool(m.get("archived",false)): _chip(line,"В архиве",MUTED)
	var date:=_text(line,"Получено: "+Folders._received(m),16,MUTED,false,narrow_aim)
	date.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	date.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if narrow_aim else HORIZONTAL_ALIGNMENT_RIGHT
	_text(letter,subject(ui,m),27 if compact else 32,INK,true,true).name="MailSubject"
	var header:=_row(letter,14)
	_sender_face(ui,header,m,54,tint)
	var names:=_column(header,3)
	var saved: Dictionary=m.get("terms",{})
	var sender_id:=str(m.get("tag","")) if kind=="INTRO" else _mix_sender(ui,saved) if kind=="MIX" else ""
	if not sender_id.is_empty():
		var profile: Button=ui._nickname_button(sender_id,sender(ui,m),18,tint)
		profile.add_theme_color_override("font_hover_color",BRICK)
		profile.add_theme_font_override("font",BOLD)
		profile.disabled=profile.disabled or Folders._busy(ui)
		names.add_child(profile)
	else:
		_text(names,sender(ui,m),18,tint,true,true)
	_text(names,"Кому: "+str(ui.career.get("player_name","Игрок")),15,MUTED,false,true)
	_rule(letter)
	var monthly := Folders._aim_mail_terms(m)
	if not monthly.is_empty():
		var rail_width := clampf(size.x*0.26,350.0,438.0)+14.0 if columns else 0.0
		var width := minf(size.x,1620.0)-rail_width-(48.0 if compact else 72.0)-32.0
		Folders._aim_mail_card(ui,letter,monthly,width,tint)
	else:
		var content:=Folders._body(ui,m)
		var text:=_text(letter,content if not content.is_empty() else "Письмо без текста.",18,INK,false,true)
		text.add_theme_constant_override("line_spacing",8)
		if str(m.subject)=="AIM_MONTHLY_RESULT": text.name = "MailAimMonthlyLegacyText"
	var review: Dictionary={}
	if kind=="MIX" and not active.is_empty():
		review=_mix_review(ui,active)
		_mix_sheet(ui,letter,saved,review)
	if kind=="OFFER":
		_contract(letter,active if not active.is_empty() else saved,compact)
		if is_connection(m):
			_text(letter,"Рекомендовал: "+str(saved.get("recommended_name","—")),16,MUTED,false,true).name="MailReferralCredit"
	var rail:=_column(body,14)
	rail.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	if columns:
		rail.custom_minimum_size.x=clampf(size.x*0.26,350,438)
		rail.size_flags_horizontal=Control.SIZE_SHRINK_END
	var aside:=_panel(rail,paint(PAPER,18,24,24))
	var actions:=_column(aside,14)
	var status:=status_text(ui,m,active)
	var head:=_row(actions)
	_text(head,"Действия" if not active.is_empty() else "О письме",19,INK,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if not status.is_empty(): _chip(head,status,status_tint(status))
	_rule(actions)
	var expiry:=int(m.get("expires",0))
	if expiry>1:
		var remaining:=expiry-int(ui.career["day"])
		var deadline:="Последний день для ответа\n"+Folders._last_day(m)
		if kind=="MIX":
			deadline="До %s, 00:00\nПо %s включительно · игровое время"%[Cal.date_text(expiry),Folders._last_day(m)]
		elif not active.is_empty() and remaining<=2:
			deadline+="   ·   "+("сегодня" if remaining==1 else "завтра")
		var limit:=_row(actions,10)
		var urgent:=not active.is_empty() and remaining<=1
		_image(limit,Art.icon("clock",BRICK if urgent else AMBER),22)
		var time:=_text(limit,deadline,16,BRICK if urgent else INK,true,true)
		time.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		time.name="MailExpiryDetail"
	if active.is_empty():
		if m.has("read_minute") and int(m.read_minute)>=0:
			var stamp:=int(m.read_minute)
			_text(actions,"Прочитано: %s, %s"%[Cal.date_text(1+floori(float(stamp)/1440.0)),Cal.clock_text(stamp%1440)],16,MUTED,false,true)
	_actions(ui,actions,m,active,review)
	if columns and size.y>=740 and not adjacent.is_empty():
		_adjacent_cards(ui,rail,adjacent)

# The same neighbors as the toolbar arrows, with enough context to choose
# the next message without leaving the letter or losing the search.
static func _adjacent_cards(ui,parent: Control,items: Array) -> void:
	var cards:=_column(_panel(parent,paint(PAPER,18,16,14)),5)
	for link in items:
		var message: Dictionary=link.letter
		var tile:=_panel(cards,paint(Color.TRANSPARENT,10))
		var content:=_row(_panel(tile,paint(Color.TRANSPARENT,0,9,10)),12)
		var tint:=sender_tint(message)
		_sender_face(ui,content,message,36,tint)
		var copy:=_column(content,4)
		_text(copy,"Предыдущее" if link.prev else "Следующее",14,DIM)
		_fit(_text(copy,sender(ui,message),16,tint,true))
		_fit(_text(copy,subject(ui,message),15,MUTED))
		_image(content,Art.icon("open",MUTED),20)
		var title:="%s: %s"%[sender(ui,message),subject(ui,message)]
		var click:=_hit_area(tile,"MailAdjacent_"+str(message.id),_step.bind(ui,int(message.id),int(link.index)),title,Folders._busy(ui),10)
		UISizes.set_button_hint(click,ui._t("Finish the current activity first."),title)

static func _contract(parent: Control,terms: Dictionary,compact: bool) -> void:
	var sheet:=_panel(parent,paint(RAISED,14,18,16))
	sheet.name="MailContract"
	var stack:=_column(sheet,13)
	_text(stack,"Условия контракта",17,MUTED,true)
	var line:=_row(stack,20)
	var items:=[["daily","Зарплата в день","$%d"],["win_bonus","Бонус за победу","$%d"],["duration","Срок","%d дн."]]
	for entry in items:
		var key:=str(entry[0])
		if key!="daily": _rule(line,true)
		var column:=_column(line,4)
		var value:=str(entry[2])%int(terms[key]) if terms.has(key) else "—"
		_text(column,value,22 if compact else 27,AMBER if key!="duration" else INK,true)
		_text(column,entry[1],15,MUTED,false,true)

static func mix_gate(ui) -> String:
	if ui.close_requested or ui.closing_career: return "Сейчас идёт сохранение карьеры."
	if ui.match_busy or ui.room_open or ui.role_selecting or not ui.pending_lobby.is_empty() or ui.room_simulator!=null:
		return "Сначала заверши текущий поиск или матч."
	if ui.dm_waiting: return "Сначала выйди из очереди CYBERSHOKE."
	if ui.planner_running or ui.activity_busy: return "Сначала заверши текущее занятие."
	if not ui.party_ids.is_empty() or not ui.npc_party_host.is_empty():
		return "Твоя пати уже заполнена (3/3). Чтобы принять приглашение, выйди из неё." if ui.party_ids.size()>=Rules.PARTY_LIMIT else "В трио осталось одно место. Сначала выйди из своей пати."
	if not ui._faceit_can_resume() or not Network._mix_primary(ui.career):
		return "Войди в основной аккаунт FACEIT и вернись к этому письму."
	return ""

static func _mix_review(ui,active: Dictionary) -> Dictionary:
	var gate:=mix_gate(ui)
	if not gate.is_empty(): return {"reason":gate}
	var info: Dictionary={}
	var code:=Network.mix_reason(ui.career,active,info)
	if not code.is_empty() and info.get("reason")==code: info["reason"]=ui._t(code)
	if code.is_empty():
		var wait:=Cal.reason(ui.career,"FACEIT",false,-1,true,false)
		if not wait.is_empty(): info["wait"]=ui._t(wait)
	return info

static func _mix_sheet(ui,parent: Control,saved: Dictionary,info: Dictionary) -> void:
	var panel:=_column(_panel(parent,paint(RAISED,14,18,16)),10)
	panel.name="MailTrio"
	_text(panel,"FACEIT   /   Рейтинг 5×5   ·   Трио",17,INK,true,true)
	var rows: Array=info.get("rows",[])
	if rows.size()==2:
		var minute:=int(ui.career.get("calendar",{}).get("minute",-1))
		if minute>=0: _text(panel,"Проверено: %s, %s"%[Cal.date_text(int(ui.career["day"])),Cal.clock_text(minute)],15,MUTED,false,true)
		_text(panel,"Ты   ·   капитан",16,MINT,true,true)
		for p in rows:
			_rule(panel)
			var line:=_row(panel)
			_fit(_text(line,str(p.name),16,INK,true))
			if int(p.elo)>=0: _text(line,"%d ELO"%int(p.elo),15,MUTED)
			var note:=str(p.note)
			_text(panel,"Доступен" if note.is_empty() else note,15,MINT if note.is_empty() else AMBER,false,true)
	else:
		_text(panel,"Ты   ·   капитан\n"+Folders._mix_roster(saved),16,INK,true,true)
	_rule(panel)
	_text(panel,"Место не забронировано. Оба напарника должны быть свободны одновременно. Если они заняты, продолжи игровое время и проверь ещё раз.",15,MUTED,false,true)
	if info.has("wait"):
		_text(panel,"Пати собрать можно. Поиск пока недоступен: "+str(info.wait),15,AMBER,false,true)

static func _mix_tools(ui,actions: Control,selected: Dictionary,reason: String) -> void:
	var locked: bool=Folders._busy(ui) or ui.dm_waiting or ui.role_selecting or ui.room_open or ui.close_requested or ui.closing_career
	if not locked:
		if not ui.party_ids.is_empty() or not ui.npc_party_host.is_empty():
			_button(actions,"Открыть мою пати","MailTrioParty",Callable(ui,"_open_faceit_social").bind("LFG"),"open")
		elif not ui._faceit_can_resume() or not Network._mix_primary(ui.career):
			_button(actions,"Аккаунты FACEIT","MailTrioLogin",Callable(ui,"_set_faceit_tab").bind("ACCOUNTS"),"open")
	if reason.is_empty():
		_text(actions,"Состав доступен. Поиск не запустится автоматически.",15,MINT,false,true)
	var check:=_button(actions,"Проверить сейчас","MailTrioRefresh",Callable(ui,"_mail_action").bind("check",int(selected.id)),"clock")
	check.disabled=locked
	UISizes.set_button_hint(check,"Сначала заверши текущее занятие.","Обновить статус напарников без перемотки времени.")

static func _actions(ui,actions: Control,selected: Dictionary,active: Dictionary,review: Dictionary={}) -> void:
	var busy:=Folders._busy(ui)
	var busy_reason: String=ui._t("Finish the current activity first.")
	if not active.is_empty():
		var titles := {"BATTLE":"Играть за команду","TRIAL":"Принять приглашение","OFFER":"Подписать контракт","INTRO":"Принять заявку","MIX":"Вступить в пати"}
		var accept:=_button(actions,str(titles[selected["kind"]]),"MailAccept",Callable(ui,"_mail_action").bind("accept",int(selected["id"])),"check",true)
		accept.custom_minimum_size.y=50
		var p: Dictionary=ui.career.get("pro_career",{})
		var reason := ""
		match str(selected["kind"]):
			"TRIAL":
				if not p.get("trial",{}).is_empty(): reason="Уже идёт просмотр"
				else: reason=preload("res://scripts/club_scout_vacancy.gd").reply_block(ui.career,active)
			"OFFER":
				if not p.get("loan",{}).is_empty(): reason="Действует аренда"
				else: reason=preload("res://scripts/club_scout_vacancy.gd").reply_block(ui.career,active)
			"INTRO":
				reason="Войди в основной аккаунт FACEIT" if Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career) else ui._t(Rules.friend_accept_reason(ui.career,str(selected["tag"])))
			"MIX":
				if review.is_empty(): review=_mix_review(ui,active)
				reason=str(review.get("reason",""))
				if busy and not reason.is_empty(): busy_reason=reason
		accept.disabled=busy or not reason.is_empty()
		UISizes.set_button_hint(accept,busy_reason if busy else reason)
		if busy or not reason.is_empty():
			_text(actions,busy_reason if busy else reason,15,AMBER,false,true)
		if selected.kind=="MIX": _mix_tools(ui,actions,selected,reason)
		var decline:=_button(actions,"Отклонить","MailDecline",Callable(ui,"_mail_action").bind("decline",int(selected.id)),"close",false,ROSE)
		decline.disabled=busy or (selected.kind=="INTRO" and (Accounts.active_id(ui.career)!="main" or not Accounts.signed_in(ui.career)))
		UISizes.set_button_hint(decline,busy_reason if busy else "Войди в основной аккаунт FACEIT")
		if selected.kind=="INTRO" and Accounts.active_id(ui.career)=="main" and Accounts.signed_in(ui.career):
			var profile:=_button(actions,"Открыть профиль","MailContact",Callable(ui,"_open_profile").bind(str(selected.tag),"SOCIAL"),"network",false,INK,true)
			profile.disabled=busy
			UISizes.set_button_hint(profile,busy_reason)
		_rule(actions)
	if selected.get("subject","") in ["BATTLE_DRAW","BATTLE_INVITE","BATTLE_REPORT"]:
		var key:=str(selected.get("tag",""))
		if key==ui.career.get("streamers_battle",{}).get("key") or ui.career.get("battle_archive",[]).any(func(event):return event.key==key):
			var show:=_button(actions,"Открыть турнир","MailBattle",func():
				ui.set_meta("hltv_tours_mode",1)
				ui.set_meta("battle_destination",key)
				ui._open_career_page("TOURNAMENTS")
			,"open",false,INK,true)
			show.disabled=busy
		return
	if selected.get("subject","") in ["SCRIM_BOOKED","SCRIM_CANCELLED","SCRIM_MISSED"]:
		var schedule:=_button(actions,"Расписание праков","MailScrim",Callable(ui,"_open_career_page").bind("SCRIMS"),"open",true)
		schedule.disabled=busy
		return
	if selected.get("subject","")=="EXPIRY_REMINDER":
		# Follow the exact opportunity only. A newer invitation from the same
		# club must not become the action on an old reminder.
		for letter in Mail.state(ui.career).messages:
			if not letter is Dictionary or letter.get("kind") not in ["TRIAL","OFFER"]: continue
			if selected.get("terms",{}).get("kind",letter.kind)!=letter.kind: continue
			if letter.get("tag")!=selected.get("tag") or int(letter.get("expires",0))!=int(selected.get("expires",0)): continue
			if Mail.opportunity(ui.career,letter).is_empty(): continue
			var go:=_button(actions,"Открыть приглашение" if letter.kind=="TRIAL" else "Открыть контракт","MailReminder_"+str(letter.id),_open_one.bind(ui,int(letter.id)),"open",false,BRICK)
			go.disabled=busy
			UISizes.set_button_hint(go,busy_reason)
	var target:=Links.destination(ui,selected)
	if not target.is_empty():
		var transfer:=str(target.key)=="offers"
		var route:=_button(actions,str(target.caption),"MailTransfers" if transfer else "MailEvent",Links.open.bind(ui,int(selected.id),str(target.key)),"contract" if transfer else "open",active.is_empty(),INK if transfer else BRICK)
		route.disabled=busy or ui.dm_waiting or ui.role_selecting or ui.room_open
		UISizes.set_button_hint(route,busy_reason,str(target.note))
		if not str(target.note).is_empty(): _text(actions,str(target.note),15,MUTED,false,true)
	var restoring:=bool(selected.get("archived",false))
	var archive:=_button(actions,"Вернуть во входящие" if restoring else "В архив","MailArchive",Callable(ui,"_mail_action").bind("archive",int(selected.id)),"out" if restoring else "archive",false,MUTED)
	archive.disabled=not active.is_empty() or busy or Mail.requires_open(selected)
	var hint:="Сначала открой письмо с наградой." if Mail.requires_open(selected) else "Сначала ответь на действующее предложение."
	UISizes.set_button_hint(archive,busy_reason if busy else hint)
