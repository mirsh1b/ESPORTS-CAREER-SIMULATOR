extends "res://scripts/faceit_monthly/kit.gd"

static func build(ui,p:Control,width:float,key:int,day:int,live:bool,worldwide:bool,pool:int,snapshot:Dictionary,rows:Array,eligible:int,legacy:bool,picker:OptionButton,context:Dictionary)->void:
	var head:BoxContainer=row(p,10) if width>=880 else column(p,8)
	var intro:=column(head,0);intro.name="MonthlyLadderOverview"
	label(ui,intro,"Ладдер месяца",34,TEXT,true)
	var bounds:=Dates.month_bounds(day)
	var elapsed:=day-bounds.x+1
	var duration:=maxi(1,bounds.y-bounds.x+1)
	label(ui,intro,("EU · "+month_name(ui,key)+" · ")+("Идёт зачёт  ·  день %d из %d"%[elapsed,duration] if live else "Архив · месяц завершён"),15,MUTED)
	var filters:=R.flow(head,width>=880,6)
	if filters is HBoxContainer:filters.alignment=BoxContainer.ALIGNMENT_END
	filters.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for k in [false,true]:
		var selected:bool=k==worldwide
		var b:=R.button(filters,"GLOBAL" if k else "OPEN",func():
			if selected:return
			ui.set_meta("monthly_ladder_global",k);_change_page(ui,0),"MonthlyGlobalLadder" if k else "MonthlyOpenLadder",85,38,"selected" if selected else "normal")
		b.toggle_mode=true;b.set_pressed_no_signal(selected);b.tooltip_text="Общий рейтинг" if k else "Открытый рейтинг без игроков с контрактом"
		if selected:b.add_theme_stylebox_override("pressed",skin(Color("#3a281e"),Color("#9e5b34"),5,8,5))
	action_skin(picker);picker.custom_minimum_size=Vector2(224,42);filters.add_child(picker)
	var grid:=GridContainer.new();R.exact(grid);grid.name="MonthlyLadderPodium"
	grid.columns=Layout.card_columns(width)
	grid.add_theme_constant_override("h_separation",11);grid.add_theme_constant_override("v_separation",9);p.add_child(grid)
	for i in 3:
		var e:Dictionary=rows[i] if rows.size()>i else {}
		var v:=panel(grid,Color("#28221e") if i==0 else PANEL,Color("#805031") if i==0 else EDGE,16,10);v.name="MonthlyPodium%d"%(i+1)
		if i==0:
			var first_skin:StyleBoxFlat=skin(Color("#29231f"),Color("#804a2f"),8,14,10)
			first_skin.border_width_left=4;first_skin.border_color=Color("#bc632c")
			(v.get_parent() as PanelContainer).add_theme_stylebox_override("panel",first_skin)
		var heading:=row(v,6);var top:=cell(ui,heading,"ЛИДЕР МЕСЯЦА" if i==0 else "МЕСТО #%d"%(i+1),80,12,R.AMBER if i==0 else MUTED,HORIZONTAL_ALIGNMENT_LEFT);top.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var reward:=cash(int(e["prize"])) if e.has("prize") else "—"
		cell(ui,heading,reward,61,16,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		var line:=row(v,10);line.custom_minimum_size.y=65
		if not e.is_empty():
			portrait(ui,line,str(e.get("id","")),57)
			var who:=column(line,1);who.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var name_:=profile(ui,who,e,23,context);name_.name="MonthlyPodiumProfile%d"%(i+1)
			var role:=RoleDisplay.preferred(e);var sub:=cell(ui,who,role,0,12,MUTED,HORIZONTAL_ALIGNMENT_LEFT);sub.tooltip_text=RoleDisplay.hint(role,true,false)
		else:label(ui,line,"Свободное место",18,MUTED,true)
		var stats:=row(v,7);stats.custom_minimum_size.y=36
		if int(e.get("elo",0))>0:stats.add_child(LevelBadge.make(int(e.elo),true,31))
		var value:=cell(ui,stats,("%d ELO"%int(e.elo)) if e.has("elo") else "—",80,21,R.ORANGE if i==0 else TEXT,HORIZONTAL_ALIGNMENT_LEFT);value.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if i>0 and not legacy and e.has("elo") and rows[0].has("elo"):
			cell(ui,stats,"%+d"%int(int(e.elo)-int(rows[0].elo)),48,13,MUTED,HORIZONTAL_ALIGNMENT_RIGHT).tooltip_text="Разница с лидером, ELO"
	var fund:=panel(grid,Color("#211f1d"),Color("#5b4838"),16,10)
	label(ui,fund,"ПРИЗОВОЙ ФОНД  /  "+("GLOBAL" if worldwide else "OPEN"),12,R.AMBER,true)
	cell(ui,fund,cash(pool),0,32,TEXT,HORIZONTAL_ALIGNMENT_LEFT)
	label(ui,fund,"В зачёте: %d  ·  Дней до конца: %d"%[eligible,bounds.y-day+1] if live else "В зачёте: %d  ·  Выплачено: %s"%[eligible,cash(int(snapshot.get("paid",0)))],13,MUTED)
	if live:meter(ui,fund,100.0*elapsed/duration,R.ORANGE)
	label(ui,fund,"Все игроки, включая профессионалов" if worldwide else "Игроки без профессионального контракта",12,MUTED)
