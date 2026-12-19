extends "res://scripts/title_arena/surface.gd"
## HOME. The host chooses latest and reads only browser summaries.
signal action_requested(kind:String,slot:int)
const LEFT := 134
const WIDTH := 626
var nav:Array[Button] = []
var local_status:Label

func build(slots:Array,latest:int,pending:bool=false) -> void:
	begin(false)
	var tag := hbox(16)
	pos(tag,LEFT+4,71,670,38)
	tag.add_child(Glyph.new("flag",ORANGE,28))
	tag.add_child(label("КАРЬЕРА КИБЕРСПОРТСМЕНА",18,SUB,BOLD,HORIZONTAL_ALIGNMENT_LEFT,3))
	pos(label("FROM FACEIT",121,PAPER,FACE),LEFT-1,104,731,158)
	pos(label("TO LEGEND",151,ORANGE,FACE),LEFT-5,196,747,188)
	var vacant := 0
	var used := 0
	var broken := 0
	for i in slots.size():
		var s:Dictionary = slots[i]
		if s.get("damaged",false): broken+=1
		elif s.get("occupied",false) or s.get("unverified",false): used+=1
		elif vacant == 0: vacant = i+1
	var can_open := latest>0 and latest<=slots.size() and not pending
	var sub := "Нет сохранений"
	if pending: sub = "Читаем список карьер…"
	elif can_open:
		var s:Dictionary = slots[latest-1]
		if s.get("damaged",false) or not s.get("occupied",false):
			can_open = false
		elif s.get("unverified",false):
			sub = "%s   ·   %s ELO" % [s.name, s.elo] if s.get("preview_identity",false) else "Слот %02d   ·   Данные ещё читаются" % latest
		else:
			sub = "%s   ·   День %d   ·   %d ELO" % [s.name, s.day, s.elo]
	if not pending and not can_open and broken>0: sub = "Нет доступной карьеры. Проверь сохранения."
	var main := _row("PrimaryCareerAction","Продолжить карьеру","play",402,106,"OPEN",latest,can_open,not can_open,sub)
	main.tooltip_text = sub
	var create := _row("HomeNewCareer","Новая карьера","plus",530,82,"CREATE" if vacant>0 else "SLOTS",vacant,not can_open and not pending,pending,"", "Нет мест" if vacant==0 and not pending else "")
	if vacant==0 and not pending: create.tooltip_text="Свободных слотов нет. Откроется список карьер без перезаписи."
	rule(619,LEFT+15,WIDTH-30,Color("#263449"))
	var save := _row("HomeSaveSlots","Сохранения","save",626,82,"SLOTS",0,false,pending,"","%d / %d" % [used+broken,slots.size()] if not pending else "")
	save.tooltip_text = "Занято: %d. Повреждено: %d." % [used,broken]
	rule(715,LEFT+15,WIDTH-30,Color("#263449"))
	_row("HomeSettings","Настройки","gear",722,82,"SETTINGS",0,false,pending)
	rule(811,LEFT+15,WIDTH-30,Color("#263449"))
	_row("HomeAbout","Об игре","info",818,82,"ABOUT",0,false,pending)
	rule(907,LEFT+15,WIDTH-30,Color("#263449"))
	_row("HomeExitGame","Выйти из игры","exit",914,82,"QUIT",0,false,false)
	# This is a career route, not a fictitious player progress indicator.
	var route := hbox(21)
	pos(route,1015,997,986,65)
	route.alignment=BoxContainer.ALIGNMENT_CENTER
	for step in ["650 ELO","FACEIT","T3","T2","T1"]:
		if step!="650 ELO": route.add_child(Glyph.new("right",ORANGE,20))
		route.add_child(label(step,25,Color("#dce4ef"),BOLD,HORIZONTAL_ALIGNMENT_CENTER,1))
	route.add_child(Glyph.new("crown",Color("#ffbc60"),34))
	rule(1081,LEFT,1865,Color("#34475e9d"))
	var foot := hbox(12)
	pos(foot,LEFT,1103,880,46)
	chip(foot,"Tab")
	foot.add_child(label("Выбор",19,SUB))
	gap(foot,24)
	chip(foot,"Enter")
	foot.add_child(label("Подтвердить",19,SUB))
	gap(foot,24)
	var tune := radio_button("Радио",action_requested.emit.bind("RADIO",0))
	foot.add_child(tune)
	nav.append(tune)
	var local := hbox(10)
	pos(local,1321,1103,679,46)
	local.alignment=BoxContainer.ALIGNMENT_END
	local.add_child(Glyph.new("dot",GREEN,22))
	local_status=label("Локальная карьера",19,SUB,BOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	local.add_child(local_status)
	_chain()
	if not pending:
		for control in nav:
			if control is BaseButton and control.disabled: continue
			request_initial_focus(control)
			break

func _chain() -> void:
	for i in nav.size():
		var before := nav[posmod(i-1,nav.size())]
		var after := nav[(i+1)%nav.size()]
		nav[i].focus_neighbor_top=nav[i].get_path_to(before)
		nav[i].focus_neighbor_bottom=nav[i].get_path_to(after)
		nav[i].focus_next=nav[i].focus_neighbor_bottom
		nav[i].focus_previous=nav[i].focus_neighbor_top

func _row(id:String,title:String,symbol:String,y:float,h:int,op:String,slot:int,primary:bool,disabled:bool,extra:String="",badge:String="") -> Button:
	var c := button(id,action_requested.emit.bind(op,slot),title,primary,not primary and not disabled)
	pos(c,LEFT,y,WIDTH,h)
	c.disabled=disabled
	if not disabled: nav.append(c)
	var fg := INK if primary else HINT if disabled else PAPER
	var ico := INK if primary else HINT if disabled else Color("#abbcd2")
	var r := hbox(23)
	cover(c,r,25,0,26,0)
	r.add_child(Glyph.new(symbol,ico,30))
	var stack := vbox(0)
	stack.size_flags_horizontal=SIZE_EXPAND_FILL
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	r.add_child(stack)
	stack.add_child(label(title,29 if extra!="" else 26,fg,BOLD))
	if extra!="":
		var info := label(extra,19,Color("#43220d") if primary else SUB,BOLD)
		info.clip_text=true
		info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		stack.add_child(info)
	if badge!="": r.add_child(label(badge,19,fg if primary else SUB,BOLD))
	r.add_child(Glyph.new("arrow" if primary else "right",INK if primary else Color("#70849b"),35 if primary else 23))
	return c
