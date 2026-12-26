extends RefCounted
## Navigation only: the ordinary LINK group and the ordinary HLTV open-circuit bracket.
const Ref=preload("res://scripts/link_mix_cup_reference.gd")
const Groups=preload("res://scripts/link_group_store.gd")
const Link=preload("res://scripts/link_workspace_ui.gd")
const TARGET:="LinkMixCupDestination"

static func _busy(ui)->bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
static func _body_id(seq:int)->String:return "LinkMixCupMessage_%d"%seq
static func inline_body(ui,parent:Control,msg:Dictionary,room:String,index:Dictionary,history:ScrollContainer,font:Font,ink:Color)->bool:
	var ref:=Ref.from_message(index,msg)
	if ref.is_empty():return false
	var value:=str(msg.get("text",msg.get("ru","")))
	var title:=str(ref.name)
	var offset:=value.find(title)
	if offset<0:return false
	var seq:=int(msg.get("seq",0))
	var rich:=RichTextLabel.new()
	if seq>0:rich.name=_body_id(seq)
	rich.fit_content=true;rich.scroll_active=false;rich.bbcode_enabled=false
	rich.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rich.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rich.mouse_filter=Control.MOUSE_FILTER_STOP;rich.focus_mode=Control.FOCUS_ALL
	rich.add_theme_font_override("normal_font",font)
	rich.add_theme_font_size_override("normal_font_size",17)
	rich.add_theme_color_override("default_color",ink)
	rich.add_theme_stylebox_override("focus",Link.box(Color.TRANSPARENT,Link.MINT,0,0,4))
	rich.accessibility_name="Открыть сетку: %s · %s"%[title,Ref.Dates.date_text(int(ref.start))]
	rich.set_meta("mix_cup_ref",ref)
	parent.add_child(rich)
	# Never interpret the rest of a message as BBCode or a URL.
	rich.add_text(value.left(offset))
	rich.push_color(Link.MINT);rich.push_meta(ref.start,RichTextLabel.META_UNDERLINE_ALWAYS,rich.accessibility_name)
	rich.add_text(title);rich.pop();rich.pop();rich.add_text(value.substr(offset+title.length()))
	var open:=_open.bind(ui,room,seq,ref,history)
	# Within nested scroll containers, the viewport may deliver release to the
	# scroll parent after the link receives focus on press. Complete the same
	# tap only if the exact meta is still hovered and neither text nor pointer
	# moved. No polling except during that particular desktop press.
	var hit:={"over":false,"serial":0}
	rich.meta_hover_started.connect(func(which):hit.over=(which==ref.start))
	rich.meta_hover_ended.connect(func(_which):hit.over=false;hit.serial+=1)
	rich.meta_clicked.connect(func(_which):hit.serial+=1;open.call_deferred())
	rich.gui_input.connect(func(e:InputEvent):
		if e.is_action_pressed("ui_accept") and not e.is_echo():
			rich.accept_event();open.call_deferred()
		elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and e.device!=InputEvent.DEVICE_ID_EMULATION and hit.over:
			hit.serial+=1
			_release_inside(rich,hit,int(hit.serial),rich.get_local_mouse_position(),open))
	return true

static func _release_inside(link:RichTextLabel,state:Dictionary,serial:int,point:Vector2,open:Callable)->void:
	var tree:=link.get_tree()
	var origin:=link.global_position
	var limit:=Time.get_ticks_msec()+2500
	while Time.get_ticks_msec()<limit:
		await tree.process_frame
		if not is_instance_valid(link) or not link.is_visible_in_tree() or not state.over or int(state.serial)!=serial:return
		if link.global_position.distance_to(origin)>2.0 or link.get_local_mouse_position().distance_to(point)>6.0:return
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			state.serial+=1
			open.call()
			return

static func _open(ui,room:String,seq:int,ref:Dictionary,history:ScrollContainer)->void:
	if not is_instance_valid(ui) or _busy(ui) or ui.active_page!="SOCIAL" or ui.social_tab!="GROUPS":return
	if str(ui.get_meta("LinkGroupRoom",""))!=room or not Groups.allowed(ui.career,room):return
	if not is_instance_valid(history):return
	ui.set_meta(TARGET,{"ref":ref.duplicate(),"room":room,"seq":seq,"outer":ui.page_scroll.scroll_vertical,"inner":history.scroll_vertical})
	ui._open_career_page("TOURNAMENTS")
	# A blocked/aborted transition must not leak into an unrelated future visit.
	if ui.has_meta(TARGET):ui.remove_meta(TARGET)

static func show_destination(ui,tabs:TabContainer,pages:Array,draw_bracket:Callable)->void:
	if not ui.has_meta(TARGET):return
	var source:Dictionary=ui.get_meta(TARGET)
	ui.remove_meta(TARGET)
	var row:=Ref.exact(Ref.published(ui.career),source.ref)
	var tab:=2 if row.get("origin","")=="archive" else 1
	tabs.current_tab=tab
	var page:Control=pages[tab]
	for node in page.get_children():page.remove_child(node);node.queue_free()
	var Desk:Script=load("res://scripts/hltv_tournament_desk.gd")
	var bar:=HBoxContainer.new();bar.add_theme_constant_override("separation",13);page.add_child(bar)
	var back:Button=Desk.action(ui,bar,"← В чат команды",_back.bind(ui,source),Desk.BLUE)
	back.name="LinkMixCupBack";back.grab_focus.call_deferred()
	if row.is_empty():
		Desk.copy(ui,page,"Этот выпуск больше не доступен. Другой турнир не открыт.",18,Desk.AMBER)
	else:
		var id:Dictionary=row.ref
		var phase:String={"preview":"Регистрация","active":"Текущий выпуск","archive":"Архив"}.get(row.origin,"")
		Desk.copy(ui,bar,"%s  ·  Старт %s"%[phase,Ref.Dates.date_text(int(id.start))],16,Desk.SILVER)
		var surface:VBoxContainer=Desk.stack(page,0);surface.name="LinkMixCupExactEdition"
		surface.set_meta("mix_cup_ref",id);surface.set_meta("origin",row.origin)
		draw_bracket.call(ui,surface,row.event,row.origin=="archive")
	ui.page_scroll.set_deferred("scroll_vertical",0)

static func _back(ui,source:Dictionary)->void:
	if not is_instance_valid(ui) or ui.active_page!="TOURNAMENTS" or _busy(ui):return
	var room:=str(source.room)
	ui.set_meta("LinkGroupRoom",room)
	var positions:Dictionary=ui.get_meta("LinkChatScrollPositions",{})
	positions["group:"+room]=int(source.inner);ui.set_meta("LinkChatScrollPositions",positions)
	ui._set_social_tab("GROUPS")
	if ui.active_page!="SOCIAL" or not Groups.allowed(ui.career,room):return
	_restore.call_deferred(ui,source)
static func _restore(ui,source:Dictionary)->void:
	if not is_instance_valid(ui) or not ui.is_inside_tree():return
	await ui.get_tree().process_frame
	if not is_instance_valid(ui) or ui.active_page!="SOCIAL" or ui.social_tab!="GROUPS" or str(ui.get_meta("LinkGroupRoom",""))!=str(source.room):return
	var history:=ui.page_container.find_child("LinkGroupHistory",true,false) as ScrollContainer
	if not is_instance_valid(history):return
	var label:=history.find_child(_body_id(int(source.seq)),true,false) as Control
	if is_instance_valid(label):label.grab_focus()
	history.scroll_vertical=int(source.inner)
	ui.page_scroll.scroll_vertical=int(source.outer)
