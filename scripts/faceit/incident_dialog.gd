extends RefCounted

const CareerColors = preload("res://scripts/career_ui/colors.gd")
const MatchIncidents = preload("res://scripts/match_incidents.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const BLUE := CareerColors.BLUE
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE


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
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(620,0)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel",ui._make_style(Color("#161b26"),Color("#e47143"),14))
	center.add_child(frame)
	var pad := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: pad.add_theme_constant_override("margin_"+edge,18)
	frame.add_child(pad)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(610, minf(610.0,maxf(240.0,ui.get_viewport_rect().size.y-90.0)))
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(scroll)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 570
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	var ru: bool = ui.ui_language=="ru"
	var map_name := str(ui.room_result.get("map","MIRAGE"))
	body.add_child(ui._label("FACEIT  /  "+map_name.to_upper()+"  /  "+(("РАУНД %d" if ru else "ROUND %d")%int(ui.incident_event["round"])),13,FACEIT_ORANGE,true))
	var score_line := HBoxContainer.new()
	body.add_child(score_line)
	score_line.add_child(ui._label("%d" % int(ui.room_result.get("our_score",0)),35,FACEIT_ORANGE,true))
	score_line.add_child(ui._label("  :  ",31,MUTED,true))
	score_line.add_child(ui._label("%d" % int(ui.room_result.get("enemy_score",0)),35,BLUE,true))
	var board: Array = ui.room_result.get("scoreboard",[])
	var speaker_index := int(ui.incident_event.get("speaker_index",-1))
	var target_index := int(ui.incident_event.get("target_index",-1))
	if speaker_index<0 or speaker_index>=board.size() or target_index<0 or target_index>=board.size():
		ui._choose_incident("CALM")
		return
	var npc: Dictionary = board[speaker_index]
	var victim: Dictionary = board[target_index]
	var speaker_row := HBoxContainer.new()
	speaker_row.add_theme_constant_override("separation",12)
	body.add_child(speaker_row)
	speaker_row.add_child(VisualAssets.view(VisualAssets.portrait(str(npc["id"])),Vector2(62,62)))
	var identity := VBoxContainer.new()
	speaker_row.add_child(identity)
	identity.add_child(ui._label(str(npc["name"]),19,TEXT,true))
	identity.add_child(ui._label(("%s · %s" if ru else "%s · %s")%[str(ui.incident_event["speaker_kd"]),("Тиммейт" if ru else "Teammate")],12,MUTED,false))
	var title: Label = ui._label("КОНФЛИКТ В МАТЧЕ" if ru else "MATCH CONFLICT",22,TEXT,true)
	body.add_child(title)
	var quote: Label = ui._label("«"+MatchIncidents.accusation(int(ui.incident_event["variant"]),victim,npc,ui.ui_language)+"»",17,TEXT,false)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(quote)
	body.add_child(ui._label("Твой ответ" if ru else "Your response",12,FACEIT_ORANGE,true))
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
		var choice := Button.new()
		choice.custom_minimum_size = Vector2(550,64)
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.clip_text = true
		choice.text = "%d   %s\n%s" % [i+1,MatchIncidents.answer(key,int(ui.incident_event["variant"])+i*31,ui.ui_language),str(details[1])]
		choice.tooltip_text = str(details[0])+" · "+str(details[1])
		choice.add_theme_font_size_override("font_size",13)
		choice.add_theme_color_override("font_color",TEXT)
		choice.add_theme_color_override("font_hover_color",FACEIT_ORANGE)
		choice.add_theme_stylebox_override("normal",ui._make_style(Color("#222937"),Color("#343e50"),9))
		choice.add_theme_stylebox_override("hover",ui._make_style(Color("#303849"),FACEIT_ORANGE,9))
		choice.pressed.connect(Callable(ui,"_choose_incident").bind(key))
		body.add_child(choice)
	body.add_child(ui._label("Матч остановлен до выбора ответа." if ru else "Match paused until you choose.",12,MUTED,false))
