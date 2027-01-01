extends RefCounted

const S = preload("res://scripts/faceit_ui/report_style.gd")
const Text = preload("res://scripts/ui_text_readability.gd")
const MatchIncidents = preload("res://scripts/match_incidents.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")

static func _line(parent:Control, value:String, size:int, tint:Color, strong:=false, wrap:=false) -> Label:
	var item:=S.label(parent,value,size,tint,strong,wrap)
	item.add_theme_font_override("font",Text.overlay_font(strong))
	item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return item

static func _choice(ui:Control, body:Control, index:int, key:String, reply:String, details:Array) -> void:
	var choice:=Button.new()
	choice.name="ConflictChoice_"+key
	choice.accessibility_name="%d. %s. %s"%[index+1,reply,details[1]]
	choice.tooltip_text=str(details[0])+" · "+str(details[1])
	choice.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	choice.custom_minimum_size.y=78
	for state in ["normal","hover","pressed","focus"]:
		var fill:=S.RAISED if state=="normal" else Color("#30343d")
		var style:=S.D.skin(fill,S.EDGE if state=="normal" else S.ORANGE,9)
		if state=="focus":
			style.draw_center=false
			style.set_border_width_all(2)
		choice.add_theme_stylebox_override(state,style)
	body.add_child(choice)
	var pad:=MarginContainer.new()
	pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	choice.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: pad.add_theme_constant_override("margin_"+edge,16)
	for edge in ["top","bottom"]: pad.add_theme_constant_override("margin_"+edge,10)
	var row:=S.box(pad,true,16)
	var number:=S.panel(row,Color("#15171c"),7,8,4)
	number.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	number.custom_minimum_size.x=38
	_line(number,str(index+1),20,S.ORANGE,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var copy:=S.box(row,false,4)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	_line(copy,reply,20,S.WHITE,true,true)
	_line(copy,details[1],17,S.MUTED,false,true)
	InterfaceUI.fit_anchored_button(choice,pad)
	choice.pressed.connect(Callable(ui,"_choose_incident").bind(key))

static func open(ui: Control) -> void:
	if not ui.incident_waiting or ui.incident_event.is_empty(): return
	if is_instance_valid(ui.incident_window):
		ui.incident_window.queue_free()
	var shade := ColorRect.new()
	shade.name = "MatchConflictOverlay"
	shade.color = Color(0.025,0.030,0.042,0.90)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.z_index = 100
	ui.incident_window = shade
	ui.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var frame:=S.panel(center,S.PANEL,14,24,22,Color("#4c403b"))
	frame.name="ConflictPanel"
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	frame.add_child(scroll)
	var body:=S.box(scroll,false,10)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var fit:=func():
		var bounds:=center.size-Vector2(88,86)
		scroll.custom_minimum_size=Vector2(clampf(bounds.x,280,860),clampf(body.get_combined_minimum_size().y,1,maxf(1,bounds.y)))
	body.minimum_size_changed.connect(fit)
	center.resized.connect(fit)
	fit.call()
	var ru:bool=ui.ui_language=="ru"
	var header:=S.box(body,true,16)
	var titles:=S.box(header,false,5)
	titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var map_name:=str(ui.room_result.get("map","MIRAGE"))
	_line(titles,"FACEIT  /  "+map_name.to_upper()+"  /  "+(("РАУНД %d" if ru else "ROUND %d")%int(ui.incident_event["round"])),17,S.ORANGE,true)
	_line(titles,"Конфликт в матче" if ru else "Match conflict",32,S.WHITE,true)
	var score:=S.box(S.panel(header,Color("#111318"),9,18,6),true,10)
	_line(score,str(int(ui.room_result.get("our_score",0))),32,S.ORANGE,true)
	_line(score,":",27,S.MUTED,true)
	_line(score,str(int(ui.room_result.get("enemy_score",0))),32,Color("#80baff"),true)
	var board: Array = ui.room_result.get("scoreboard",[])
	var speaker_index := int(ui.incident_event.get("speaker_index",-1))
	var target_index := int(ui.incident_event.get("target_index",-1))
	if speaker_index<0 or speaker_index>=board.size() or target_index<0 or target_index>=board.size():
		ui._choose_incident("CALM")
		return
	var npc: Dictionary = board[speaker_index]
	var victim: Dictionary = board[target_index]
	var speaker_row:=S.box(S.panel(body,Color("#101216"),10,16,14,S.EDGE),true,16)
	var portrait:=VisualAssets.view(VisualAssets.portrait(str(npc["id"])),Vector2(76,76))
	portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	speaker_row.add_child(portrait)
	var copy:=S.box(speaker_row,false,6)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var identity:=S.box(copy,true,12)
	_line(identity,str(npc["name"]),21,S.WHITE,true,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_line(identity,("%s · %s")%[str(ui.incident_event["speaker_kd"]),("Тиммейт" if ru else "Teammate")],17,S.MUTED)
	_line(copy,"«"+MatchIncidents.accusation(int(ui.incident_event["variant"]),victim,npc,ui.ui_language)+"»",20,S.WHITE,false,true)
	var prompt:=S.box(body,true,12)
	_line(prompt,"Твой ответ" if ru else "Your response",19,S.ORANGE,true)
	var paused:=_line(prompt,"Матч остановлен до выбора ответа." if ru else "Match paused until you choose.",17,S.MUTED,false,true)
	paused.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	paused.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var actions: Array = MatchIncidents.choices(ui.incident_event,int(ui.room_result.get("our_score",0))*353+int(ui.room_result.get("enemy_score",0))*17)
	for needed in ["FOCUS","RUDE","DUEL","GRIEF","CALM"]:
		if needed=="GRIEF" and bool(ui.incident_event.get("grief_forbidden",false)): continue
		if not actions.has(needed): actions.append(needed)
	var descriptors := {
		"FOCUS":["Собраться","Временный бонус к форме"],
		"RUDE":["Ответить грубо","Падает сыгранность и доверие"],
		"DUEL":["Вызвать на 1×1","Ответ и запуск дуэли — после матча"],
		"GRIEF":["Руинить","Серьёзный штраф к эффективности"],
		"CALM":["Успокоить","Снижает напряжение"]
	}
	var english := {
		"FOCUS":["Focus","Temporary form improvement"],
		"RUDE":["Respond rudely","Less cohesion and trust"],
		"DUEL":["Challenge to 1v1","Answer and duel launch after the match"],
		"GRIEF":["Stop cooperating","Major performance penalty"],
		"CALM":["Defuse","Reduces tension"]
	}
	for i in range(actions.size()):
		var key := str(actions[i])
		var details: Array = descriptors[key] if ru else english[key]
		var reply:=MatchIncidents.answer(key,int(ui.incident_event["variant"])+i*31,ui.ui_language)
		_choice(ui,body,i,key,reply,details)
