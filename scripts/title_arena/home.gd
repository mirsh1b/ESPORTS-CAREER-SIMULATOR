extends "res://scripts/title_arena/surface.gd"
## HOME. The host chooses latest and reads only browser summaries.
signal action_requested(kind:String,slot:int)
const LEFT := 126
const WIDTH := 670
var nav:Array[Button] = []
var local_status:Label

func build(slots:Array,latest:int,pending:bool=false) -> void:
	begin(false)
	var logo := preload("res://scripts/game_brand.gd").view(Vector2(792,218),true,"TitleLockup")
	logo.accessibility_name = "ESPORTS CAREER SIMULATOR"
	pos(logo,LEFT-8,108,792,218)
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
	# On the first visit, lead with creation. Never guess a slot when all
	# slots are occupied, damaged or still being read.
	var fresh := not can_open and not pending
	var main := _row("PrimaryCareerAction","Продолжить карьеру","play",409,112,"OPEN",latest,can_open,not can_open,sub)
	main.tooltip_text = sub
	main.visible = not fresh
	var create := _row("HomeNewCareer","Новая карьера","plus",409 if fresh else 541,112 if fresh else 84,"CREATE" if vacant>0 else "SLOTS",vacant,fresh,pending,"Начни с 650 ELO" if fresh and vacant>0 else "", "Нет мест" if vacant==0 and not pending else "")
	if vacant==0 and not pending: create.tooltip_text="Свободных слотов нет. Откроется список карьер без перезаписи."
	var y := 541 if fresh else 639
	var save := _row("HomeSaveSlots","Сохранения","save",y,84,"SLOTS",0,false,pending,"","%d / %d" % [used+broken,slots.size()] if not pending else "")
	save.tooltip_text = "Занято: %d. Повреждено: %d." % [used,broken]
	if broken>0:
		save.tooltip_text += " Открой список, чтобы проверить файлы."
		save.add_theme_stylebox_override("normal",box(Color("#281c28"),Color("#e38288")))
	rule(y+102,LEFT+2,WIDTH-4,Color("#34455c"))
	_row("HomeSettings","Настройки","gear",y+122,70,"SETTINGS",0,false,pending,"","",true)
	_row("HomeAbout","Об игре","info",y+200,70,"ABOUT",0,false,pending,"","",true)
	_row("HomeExitGame","Выйти из игры","exit",y+278,70,"QUIT",0,false,false,"","",true)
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

func _row(id:String,title:String,symbol:String,y:float,h:int,op:String,slot:int,primary:bool,disabled:bool,extra:String="",badge:String="",plain:bool=false) -> Button:
	var c := button(id,action_requested.emit.bind(op,slot),title,primary,plain)
	pos(c,LEFT,y,WIDTH,h)
	c.disabled=disabled
	if not disabled: nav.append(c)
	var fg := INK if primary else HINT if disabled else PAPER
	var ico := INK if primary else HINT if disabled else Color("#b2c8e3") if plain else ACCENT
	var r := hbox(23)
	cover(c,r,25,0,26,0)
	r.add_child(Glyph.new(symbol,ico,30))
	var stack := vbox(0)
	stack.size_flags_horizontal=SIZE_EXPAND_FILL
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	r.add_child(stack)
	stack.add_child(label(title,30 if primary else 25,fg,BOLD))
	if extra!="":
		var info := label(extra,19,Color("#16493f") if primary else SUB,BOLD)
		info.clip_text=true
		info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		stack.add_child(info)
	if badge!="": r.add_child(label(badge,20,fg if primary else SUB,BOLD))
	r.add_child(Glyph.new("arrow" if primary else "right",INK if primary else Color("#7f94ac"),35 if primary else 23))
	return c
