extends "res://scripts/aim_hub_ui/kit.gd"

const Bracket = preload("res://scripts/aim_hub_ui/bracket.gd")
const CupCards = preload("res://scripts/aim_hub_ui/cup_cards.gd")

static func _bracket(ui,parent:Control,cup:Dictionary) -> void:
	var bracket := CupCards._cup_section(parent,PANEL,7,6)
	bracket.name="AimCupBracket"
	var stages := CupCards.cup_pairs(cup)
	if stages.is_empty(): return
	var captions := Bracket._round_captions(ui,int(cup.get("capacity",8)))
	var ribbon := HFlowContainer.new()
	ribbon.name="AimBracketRibbon"
	ribbon.add_theme_constant_override("h_separation",5)
	ribbon.add_theme_constant_override("v_separation",4)
	var toolbar := row(bracket,7)
	var picker := OptionButton.new()
	picker.name="AimBracketRound"
	picker.custom_minimum_size.x=180
	picker.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	picker.fit_to_longest_item=false
	picker.add_item("Вся сетка")
	for caption in captions: picker.add_item(str(caption))
	picker.add_item("Мой путь")
	var event_key := str(cup.get("id","preview"))
	# A short draw fits on the finals screen, including both semifinals.
	# Larger fields open on the current stage instead of the full scroll.
	var selected:=0
	if str(ui.get_meta("AimBracketRoundEvent",""))==event_key:
		selected=int(ui.get_meta("AimBracketRoundIndex",0))
	elif stages.size()>3:
		selected=mini(int(cup.get("stage",0))+1,stages.size())
	elif stages.size()<=2 and (int(cup.get("stage",0))>=stages.size()-1 or not str(cup.get("champion","")).is_empty()):
		selected=stages.size()
	selected=clampi(selected,0,stages.size()+1)
	picker.select(selected)
	toolbar.add_child(picker)
	var previous := action(toolbar,"‹",func():
		var choice := maxi(0,picker.selected-1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,31)
	previous.size_flags_horizontal=Control.SIZE_SHRINK_END
	previous.custom_minimum_size.x=38
	previous.tooltip_text="Предыдущий раунд"
	var following := action(toolbar,"›",func():
		var choice := mini(picker.item_count-1,picker.selected+1)
		picker.select(choice)
		picker.item_selected.emit(choice),false,false,31)
	following.size_flags_horizontal=Control.SIZE_SHRINK_END
	following.custom_minimum_size.x=38
	following.tooltip_text="Следующий раунд"
	var jump := action(toolbar,"Мой матч",func():
		var model: Dictionary=bracket.get_meta("cup_model",{})
		var rounds: Array=bracket.get_meta("cup_stages",[])
		var path := Bracket.player_path(model,rounds)
		var choice := 1
		for pair in path:
			if pair.get("a","")=="you" or pair.get("b","")=="you":
				choice=int(pair["stage"])+1
		picker.select(choice)
		picker.item_selected.emit(choice)
		var scroll := bracket.find_child("AimBracketScroll",true,false) as ScrollContainer
		if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",0),false,false,31)
	jump.custom_minimum_size.x=114
	jump.tooltip_text="Перейти к последнему матчу с твоим участием"
	jump.size_flags_horizontal=Control.SIZE_SHRINK_END
	var mini_toggle := action(toolbar,"Мини-карта",Callable(),false,false,31)
	mini_toggle.name="AimBracketMiniToggle"
	mini_toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	mini_toggle.custom_minimum_size.x=132
	mini_toggle.tooltip_text="Обзор всей сетки. Нажми или перетащи для перехода к матчу."
	mini_toggle.toggle_mode=true
	mini_toggle.set_pressed_no_signal(bool(ui.get_meta("AimBracketMiniExpanded",false)))
	mini_toggle.toggled.connect(func(open: bool):
		ui.set_meta("AimBracketMiniExpanded",open)
		var map := bracket.find_child("AimBracketMiniMap",true,false) as Control
		if is_instance_valid(map): map.visible=open)
	var summary:=label("",15,MUTED)
	summary.name="AimBracketTotals"
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	summary.mouse_filter=Control.MOUSE_FILTER_PASS
	toolbar.add_child(summary)
	var live:=fixed_label("",15,GREEN)
	live.name="AimBracketLiveStatus"
	live.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	live.mouse_filter=Control.MOUSE_FILTER_PASS
	toolbar.add_child(live)
	bracket.add_child(ribbon)
	var inspector := column(bracket,4)
	inspector.name="AimMatchInspector"
	inspector.hide()
	var target := column(bracket,0)
	target.name="AimBracketTarget"
	bracket.set_meta("cup_picker",picker)
	bracket.set_meta("cup_previous",previous)
	bracket.set_meta("cup_following",following)
	bracket.set_meta("cup_jump",jump)
	bracket.set_meta("cup_target",target)
	bracket.set_meta("cup_model",cup)
	bracket.set_meta("cup_stages",stages)
	picker.item_selected.connect(func(index:int):
		var model: Dictionary=bracket.get_meta("cup_model",{})
		var rounds: Array=bracket.get_meta("cup_stages",[])
		ui.set_meta("AimBracketRoundEvent",str(model.get("id","preview")))
		ui.set_meta("AimBracketRoundIndex",index)
		_sync_bracket(ui,bracket,model,rounds,index))
	_sync_bracket(ui,bracket,cup,stages,selected)

static func _sync_bracket(ui,bracket:Control,cup:Dictionary,stages:Array,selection:int=-1) -> void:
	if stages.is_empty(): return
	var picker: OptionButton=bracket.get_meta("cup_picker")
	var previous: Button=bracket.get_meta("cup_previous")
	var following: Button=bracket.get_meta("cup_following")
	var jump: Button=bracket.get_meta("cup_jump")
	var target: Control=bracket.get_meta("cup_target")
	var captions := Bracket._round_captions(ui,int(cup.get("capacity",8)))
	if selection<0:
		selection=picker.selected
		if str(ui.get_meta("AimBracketRoundEvent",""))!=str(cup.get("id","")) and cup.get("status","")=="ACTIVE" and stages.size()>3:
			selection=mini(int(cup.get("stage",0))+1,stages.size())
	selection=clampi(selection,0,stages.size()+1)
	picker.select(selection)
	bracket.set_meta("cup_model",cup)
	bracket.set_meta("cup_stages",stages)
	previous.disabled=selection==0
	following.disabled=selection==stages.size()+1
	jump.disabled=Bracket.player_path(cup,stages).is_empty()
	var ribbon := bracket.find_child("AimBracketRibbon",true,false) as HFlowContainer
	var progress_signature: Array=[]
	for stage in range(stages.size()):
		var played := 0
		var byes := 0
		for pair in stages[stage]:
			if bool(pair.get("bye",false)): byes+=1
			elif not str(pair.get("winner","")).is_empty(): played+=1
		progress_signature.append([played,byes,stages[stage].size(),int(cup.get("stage",-1))==stage])
	# On the tree the same stage totals live directly above each lane.
	# In a round or route view they become one-click round filters instead.
	ribbon.visible=selection>0
	var ribbon_key:=[selection,progress_signature]
	if ribbon.visible and ribbon.get_meta("revision",[])!=ribbon_key:
		for child in ribbon.get_children():
			ribbon.remove_child(child)
			child.queue_free()
		for stage in range(stages.size()):
			var r:Array=progress_signature[stage]
			var number:=stage+1
			var text:="%s   %d/%d"%[captions[stage],int(r[0])+int(r[1]),int(r[2])]
			var btn:=action(ribbon,text,func():
				picker.select(number)
				picker.item_selected.emit(number),false,selection==number,32)
			btn.clip_text=false
			btn.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
			btn.add_theme_stylebox_override("normal",CupCards._cup_skin(Color("#33261f") if selection==number else ALT,14,5,7,ORANGE if selection==number else Color.TRANSPARENT))
			if selection!=number and int(r[0])+int(r[1])==int(r[2]): btn.add_theme_color_override("font_color",GREEN)
			btn.tooltip_text="%s. Завершено: %d из %d, из них без игры: %d."%[captions[stage],int(r[0])+int(r[1]),int(r[2]),int(r[1])]
		ribbon.set_meta("revision",ribbon_key)
	_refresh_bracket_totals(ui,bracket,stages)
	_refresh_match_inspector(ui,bracket,cup,stages)
	var status := bracket.find_child("AimBracketLiveStatus",true,false) as Label
	var ended: bool=str(cup.get("status","")) in ["FINISHED","CHAMPION","ELIMINATED","EXPIRED","CANCELLED"]
	status.text="Архив" if ended else "● LIVE"
	status.tooltip_text="Итоговые результаты" if ended else "Обновляется по игровому времени"
	status.add_theme_color_override("font_color",MUTED if ended else GREEN)
	var mini_toggle := bracket.find_child("AimBracketMiniToggle",true,false) as Button
	if is_instance_valid(mini_toggle): mini_toggle.visible=selection==0
	var items := Bracket._bracket_items(cup,stages,selection)
	var keys: Array=[]
	for pair in items: keys.append(Bracket._match_key(pair))
	var layout_key: Array=[str(cup.get("id","")),int(cup.get("capacity",8)),selection]
	var scroll := target.find_child("AimBracketScroll",true,false) as ScrollContainer
	var same_layout: bool=is_instance_valid(scroll) and target.get_meta("layout_key",[])==layout_key
	var same_items: bool=same_layout and target.get_meta("keys",[])==keys
	var slots: Dictionary=target.get_meta("slots",{}) if same_layout else {}
	var fingerprints: Dictionary=target.get_meta("fingerprints",{}) if same_layout else {}
	var layout: Control=null
	if not same_layout:
		for child in target.get_children():
			target.remove_child(child)
			child.queue_free()
		scroll=ScrollContainer.new()
		scroll.name="AimBracketScroll"
		scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y=168.0
		scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		target.add_child(scroll)
		if selection==0:
			var canvas := Bracket.CupTreeCanvas.new()
			canvas.stages=stages
			canvas.ink=CupCards._cup_ink(CupCards._cup_class_fund(cup))
			canvas.custom_minimum_size=Vector2(stages.size()*(Bracket.CupTreeCanvas.CARD_W+Bracket.CupTreeCanvas.GAP)-Bracket.CupTreeCanvas.GAP,Bracket.CupTreeCanvas.HEAD+maxi(1,stages[0].size())*Bracket.CupTreeCanvas.PITCH)
			scroll.add_child(canvas)
			layout=canvas
			var overview_map := Bracket.CupMiniMap.new()
			overview_map.name="AimBracketMiniMap"
			overview_map.canvas=canvas
			overview_map.viewport_scroll=scroll
			overview_map.custom_minimum_size.y=48 if stages.size()<=3 else 68
			overview_map.visible=bool(ui.get_meta("AimBracketMiniExpanded",false))
			overview_map.tooltip_text="Нажми или перетащи, чтобы перемещаться по всей сетке"
			target.add_child(overview_map)
			target.move_child(overview_map,0)
			scroll.get_h_scroll_bar().value_changed.connect(func(_value:float):
				if is_instance_valid(overview_map): overview_map.queue_redraw())
			scroll.get_v_scroll_bar().value_changed.connect(func(_value:float):
				if is_instance_valid(overview_map): overview_map.queue_redraw())
			scroll.get_h_scroll_bar().changed.connect(overview_map.queue_redraw)
			scroll.get_v_scroll_bar().changed.connect(overview_map.queue_redraw)
			for stage in range(stages.size()):
				var h:=strong_label("",16,WHITE)
				h.name="Round%d"%stage
				h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				h.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
				canvas.add_child(h)
		else:
			var grid := GridContainer.new()
			scroll.resized.connect(_fit_cup_grid.bind(scroll,grid))
			grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			grid.add_theme_constant_override("h_separation",8)
			grid.add_theme_constant_override("v_separation",8)
			scroll.add_child(grid)
			layout=grid
		target.set_meta("layout",layout)
	else:
		layout=target.get_meta("layout")
		if selection==0:
			var canvas := layout as Bracket.CupTreeCanvas
			canvas.stages=stages
			canvas.queue_redraw()
			var current_map := target.get_node_or_null("AimBracketMiniMap") as Bracket.CupMiniMap
			if is_instance_valid(current_map): current_map.queue_redraw()
	# Only add/remove a slot when the selected path changes. Stable match IDs
	# preserve the scroll container and unaffected clickable profile controls.
	for key in slots.keys():
		if key in keys: continue
		var old: Control=slots[key]
		layout.remove_child(old)
		old.queue_free()
		slots.erase(key)
		fingerprints.erase(key)
	for i in range(items.size()):
		var pair: Dictionary=items[i]
		var key := Bracket._match_key(pair)
		var slot: VBoxContainer=slots.get(key) as VBoxContainer
		if not is_instance_valid(slot):
			slot=VBoxContainer.new()
			slot.name="AimMatch_"+key.replace(":","_")
			slot.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			layout.add_child(slot)
			slots[key]=slot
		if selection>0 and not same_items: layout.move_child(slot,i)
		var signature := Bracket._pair_signature(pair,cup)
		signature.append_array(Bracket._cup_player_signature(ui,str(pair.get("a",""))))
		signature.append_array(Bracket._cup_player_signature(ui,str(pair.get("b",""))))
		var showcase:=selection==stages.size() and int(pair.get("best_of",1))==3
		if showcase and stages.size()>1:
			for feeder in stages[stages.size()-2]:
				signature.append(Bracket._pair_signature(feeder,cup))
				for side in ["a","b"]:
					signature.append(Bracket._cup_player_signature(ui,str(feeder.get(side,""))))
		if fingerprints.get(key,[])==signature: continue
		var was_present := fingerprints.has(key)
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
		if selection==stages.size()+1:
			slot.add_child(strong_label(str(captions[int(pair["stage"])]),12,MUTED))
		if showcase: _cup_final_showcase(ui,slot,pair,cup,stages,bracket)
		else: _bracket_pair(ui,slot,pair,cup,bracket)
		fingerprints[key]=signature
		if was_present and slot.is_visible_in_tree() and not str(pair.get("winner","")).is_empty():
			slot.modulate=Color(1.0,1.0,1.0,0.78)
			slot.create_tween().tween_property(slot,"modulate:a",1.0,0.18)
	if selection==0:
		var tree:=layout as Bracket.CupTreeCanvas
		for stage in stages.size():
			var h:=tree.get_node("Round%d"%stage) as Label
			var r:Array=progress_signature[stage]
			var count:=int(r[0])+int(r[1])
			h.text="%s    %d/%d"%[captions[stage],count,r[2]]
			h.add_theme_color_override("font_color",GREEN if count==int(r[2]) else (ORANGE if r[3] else WHITE))
			h.mouse_filter=Control.MOUSE_FILTER_PASS
			h.tooltip_text="Завершено: %d из %d. Без игры: %d."%[count,r[2],r[1]]
		if not same_items: tree.arrange()
	else:
		_fit_cup_grid(scroll,layout as GridContainer)
	if selection==stages.size()+1:
		var empty := layout.get_node_or_null("AimPathEmpty") as Label
		if items.is_empty() and not is_instance_valid(empty):
			empty=label("В этом кубке нет твоих матчей.",14,MUTED,true)
			empty.name="AimPathEmpty"
			empty.custom_minimum_size.x=220
			layout.add_child(empty)
		elif not items.is_empty() and is_instance_valid(empty):
			layout.remove_child(empty)
			empty.queue_free()
	target.set_meta("slots",slots)
	target.set_meta("fingerprints",fingerprints)
	target.set_meta("layout_key",layout_key)
	target.set_meta("keys",keys)
	Bracket._bind_cup_scroll_budget(bracket,scroll)

static func _fit_cup_grid(scroll:ScrollContainer,grid:GridContainer) -> void:
	if not is_instance_valid(grid) or not is_instance_valid(scroll): return
	var columns:=floori((scroll.size.x-12.)/(Bracket.CupTreeCanvas.CARD_W+8.))
	grid.columns=clampi(columns,1,mini(4,maxi(1,grid.get_child_count())))

# An opening-round bye can be visible before the engine records it.
# Later rounds without a feeder result have no known opponent yet.
static func _cup_waits_for_bye(pair:Dictionary) -> bool:
	if int(pair.get("stage",-1))!=0 or not str(pair.get("winner","")).is_empty(): return false
	return str(pair.get("a","")).is_empty()!=str(pair.get("b","")).is_empty()

static func _cup_score_parts(pair:Dictionary) -> PackedStringArray:
	var parts:=str(pair.get("score","—:—")).split(":")
	if parts.size()!=2: return PackedStringArray(["—","—"])
	for i in 2: parts[i]=parts[i].strip_edges().trim_suffix(".0")
	return parts

# One final would otherwise stretch a single small bracket node from
# edge to edge. Use that space for both finalists and the two feeder pairs.
static func _cup_final_showcase(ui,parent:Control,pair:Dictionary,cup:Dictionary,stages:Array,bracket:Control) -> void:
	var fund:=CupCards._cup_class_fund(cup)
	var ink:=CupCards._cup_ink(fund)
	var hero:=CupCards._cup_section(parent,ALT,18,14)
	hero.name="AimCupFinal"
	var sides:=row(hero,16)
	var scores:=_cup_score_parts(pair)
	for i in 2:
		var id:=str(pair.get("a" if i==0 else "b",""))
		var player:=column(sides,8)
		player.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if id.is_empty():
			player.add_child(fixed_label("Финалист %d"%(i+1),22,MUTED))
			player.add_child(fixed_label("Победитель полуфинала %d"%(i+1),15,MUTED))
		else:
			var won:=str(pair.get("winner",""))==id
			var portrait:=row(player,0)
			portrait.alignment=BoxContainer.ALIGNMENT_CENTER
			avatar(portrait,ui,id,70)
			var link:=profile_link(ui,player,id,name_for(ui,id),22,ORANGE if id=="you" else WHITE)
			link.alignment=HORIZONTAL_ALIGNMENT_CENTER
			var elo:=Bracket._cup_aim_rating(ui,id)
			var stats:=Bracket._cup_aim_record(ui.career,id)
			var winrate:="%.1f%% побед"%stats["winrate"] if int(stats["played"])>0 else "Нет дуэлей"
			var aim:=fixed_label("AIM Elo  %s  ·  %s"%[str(elo) if elo>=0 else "—",winrate],15,MUTED)
			aim.name="AimCupPlayerAimWinrate"
			player.add_child(aim)
			var rank:=Bracket._cup_faceit_badge(ui,player,id)
			rank.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			if won: player.add_child(fixed_label("Чемпион",17,GOLD))
		if i==0:
			var series:=column(sides,6)
			series.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			series.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var art:=CupCards._cup_art(series,fund,136.)
			art.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			var score:=" : ".join(scores)
			series.add_child(fixed_label(score,32,WHITE))
			var state:="Финал    ·    BO3"
			if pair.get("forfeit",false): state="Техническая победа"
			elif not str(pair.get("winner","")).is_empty(): state="Итог серии"
			elif pair.get("maps",[]).size()>0: state="Счёт серии"
			series.add_child(fixed_label(state,16,ink,205))
	var maps:=row(hero,10)
	var results:Array=pair.get("maps",[])
	for i in 3:
		var value:="—"
		if results.size()>i: value="%d : %d"%[int(results[i].get("our_score",0)),int(results[i].get("enemy_score",0))]
		var card:=CupCards._cup_section(maps,PANEL,11,3)
		card.add_child(fixed_label("Карта %d"%(i+1),15,MUTED))
		card.add_child(fixed_label(value,20,ink if value!="—" else MUTED))
	var inspect:=action(hero,"Подробности финала   ↗",func():
		bracket.set_meta("inspected_match",Bracket._match_key(pair))
		_refresh_match_inspector(ui,bracket,bracket.get_meta("cup_model",{}),bracket.get_meta("cup_stages",[])),false,false,37)
	inspect.name="AimInspectMatch"
	if stages.size()<2: return
	parent.add_child(strong_label("Полуфиналы",19,WHITE))
	var feeds:=row(parent,10)
	for previous in stages[stages.size()-2]:
		_bracket_pair(ui,feeds,previous,cup,bracket)

static func _bracket_pair(ui,parent:Control,pair:Dictionary,cup:Dictionary,bracket:Control=null) -> void:
	var mine:bool=pair.get("a","")=="you" or pair.get("b","")=="you"
	var bye:=bool(pair.get("bye",false))
	var finished:=not str(pair.get("winner","")).is_empty()
	var forfeit:=bool(pair.get("forfeit",false))
	var best_of:=int(pair.get("best_of",1))
	var stage:=int(pair.get("stage",0))
	var index:=int(pair.get("match_index",0))
	var current:=stage==int(cup.get("stage",-2)) and str(cup.get("status",""))=="ACTIVE"
	var playing:=current and mine and bool(cup.get("display_live",false)) and not finished
	var waiting:=not finished and not current
	var c:=CupCards._cup_section(parent,ACTIVE if mine else (PANEL.lerp(ALT,.38) if waiting else ALT),7,3)
	var frame:=c.get_parent() as Control
	frame.name="Card"
	c.name="Players"
	frame.custom_minimum_size=Vector2(Bracket.CupTreeCanvas.CARD_W,Bracket.CupTreeCanvas.CARD_H)
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if mine: frame.add_theme_stylebox_override("panel",CupCards._cup_skin(ACTIVE,7,7,9,ORANGE))
	elif waiting: frame.add_theme_stylebox_override("panel",CupCards._cup_skin(PANEL.lerp(ALT,.38),7,7,9,LINE))
	var head:=row(c,4)
	var caption:="Матч %02d   ·   BO%d"%[index+1,best_of]
	if is_instance_valid(bracket):
		var inspect:=action(head,caption+"   ↗",func():
			bracket.set_meta("inspected_match",Bracket._match_key(pair))
			_refresh_match_inspector(ui,bracket,bracket.get_meta("cup_model",{}),bracket.get_meta("cup_stages",[])),false,false,23)
		inspect.name="AimInspectMatch"
		inspect.alignment=HORIZONTAL_ALIGNMENT_LEFT
		inspect.tooltip_text="Открыть подробности матча"
		inspect.custom_minimum_size.x=146
		inspect.add_theme_font_size_override("font_size",15)
		inspect.add_theme_stylebox_override("normal",CupCards._cup_skin(Color.TRANSPARENT))
		inspect.add_theme_stylebox_override("hover",CupCards._cup_skin(LINE,3,1,6))
		inspect.add_theme_color_override("font_color",ORANGE if mine else WHITE)
	else:
		head.add_child(fixed_label(caption,14,MUTED))
	var status:="Ожидание"
	var tint:=MUTED
	if playing:
		status="В игре"
		tint=GREEN
	elif bye: status="Без игры"
	elif _cup_waits_for_bye(pair): status="Нет пары"
	elif forfeit:
		status="Неявка"
		tint=RED
	elif finished:
		status="Сыгран"
		tint=GREEN
	elif current:
		status="Твой матч" if mine else "Готов"
		tint=ORANGE if mine else SKY
	var tag:=fixed_label(status,14,tint)
	tag.name="AimCupMatchState"
	tag.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if tint!=MUTED:
		tag.add_theme_stylebox_override("normal",CupCards._cup_skin(Color(tint,.11),8,2,6))
	head.add_child(tag)
	if best_of==3 and not pair.get("maps",[]).is_empty():
		var map_scores:=PackedStringArray()
		for result in pair["maps"]:
			map_scores.append("%d:%d"%[result["our_score"],result["enemy_score"]])
		tag.mouse_filter=Control.MOUSE_FILTER_PASS
		tag.tooltip_text="Счёт по картам: "+"  /  ".join(map_scores)
	var scores:=_cup_score_parts(pair)
	for i in 2:
		var id:=str(pair.get("a" if i==0 else "b",""))
		var won:=not id.is_empty() and id==str(pair.get("winner",""))
		# A later round with two undecided feeders is not a double bye.
		var empty:="Без соперника" if bye or stage==0 else "Победитель матча %02d"%(index*2+i+1)
		var seat:=Bracket._cup_bracket_player(ui,c,id,scores[i],won,empty)
		seat.name="Seat%d"%i
		var canvas:=parent.get_parent() as Bracket.CupTreeCanvas
		if is_instance_valid(canvas): seat.resized.connect(canvas.queue_redraw)
		if i==0: CupCards._cup_rule(c)

static func _refresh_bracket_totals(ui,bracket:Control,stages:Array) -> void:
	var totals := bracket.find_child("AimBracketTotals",true,false) as Label
	if not is_instance_valid(totals): return
	var matches:=0
	var played:=0
	var byes:=0
	var forfeits:=0
	for stage in stages:
		for pair in stage:
			matches+=1
			if bool(pair.get("bye",false)): byes+=1
			elif bool(pair.get("forfeit",false)): forfeits+=1
			elif not str(pair.get("winner","")).is_empty(): played+=1
	var revision: Array=[matches,played,byes,forfeits]
	if totals.get_meta("revision",[])==revision: return
	totals.set_meta("revision",revision)
	var parts:=PackedStringArray(["Сыграно: %d"%played])
	if byes>0: parts.append("Без игры: %d"%byes)
	if forfeits>0: parts.append("Неявки: %d"%forfeits)
	parts.append("Осталось: %d"%(matches-played-byes-forfeits))
	totals.text="    ·    ".join(parts)
	totals.tooltip_text=totals.text+"\nОранжевый контур отмечает твои матчи. Зелёный счёт показывает победителя."

# Details are projected only from rounds in the recorded result.
static func _refresh_match_inspector(ui,bracket:Control,cup:Dictionary,stages:Array,dialog:AcceptDialog=null) -> void:
	var inspector := bracket.find_child("AimMatchInspector",true,false) as Control
	if not is_instance_valid(inspector): return
	var key := str(bracket.get_meta("inspected_match",""))
	if key.is_empty():
		inspector.hide()
		return
	var match_row: Dictionary={}
	for stage in stages:
		for pair in stage:
			if Bracket._match_key(pair)==key:
				match_row=pair
				break
		if not match_row.is_empty(): break
	if match_row.is_empty():
		inspector.hide()
		return
	var round_history: Array=[match_row.get("rounds",[])]
	for map_result in match_row.get("maps",[]): round_history.append(map_result.get("rounds",[]))
	var signature := [key,Bracket._pair_signature(match_row,cup),round_history]
	for side in ["a","b"]:
		signature.append(Bracket._cup_player_signature(ui,str(match_row.get(side,""))))
	if inspector.get_meta("revision",[])==signature:
		inspector.show()
		return
	inspector.set_meta("revision",signature)
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	# Keep the draw in place when opening a result. The round strip sits
	# beside the score on wide screens and flows beneath it only if needed.
	var panel:=CupCards._cup_section(inspector,ALT,18 if dialog else 8,0)
	var bar:=row(panel,10)
	var flow:Container
	if dialog:
		flow=column(bar,16)
	else:
		flow=HFlowContainer.new()
		flow.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation",16)
		flow.add_theme_constant_override("v_separation",5)
		bar.add_child(flow)
	var top:=row(flow,12)
	top.size_flags_stretch_ratio=2.2
	top.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var captions:=Bracket._round_captions(ui,int(cup.get("capacity",8)))
	var heading:=column(top,0)
	heading.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	heading.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=fixed_label(str(captions[int(match_row["stage"])]),15,WHITE)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	heading.add_child(title)
	heading.add_child(label("Матч %02d"%[int(match_row["match_index"])+1],15,MUTED))
	var close:=action(bar,"×",func():
		if dialog:
			dialog.hide()
			dialog.queue_free()
			return
		bracket.set_meta("inspected_match","")
		inspector.hide(),false,false,28)
	close.custom_minimum_size.x=38 if dialog else 32
	close.size_flags_vertical=Control.SIZE_SHRINK_BEGIN if dialog else Control.SIZE_SHRINK_CENTER
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.tooltip_text="Закрыть подробности"
	var versus:=row(top,10)
	var score:=_cup_score_parts(match_row)
	var bye:=bool(match_row.get("bye",false))
	var waiting_bye:=_cup_waits_for_bye(match_row)
	var forfeited:=bool(match_row.get("forfeit",false))
	var colors:=[Color("#70ddcd"),Color("#beabff")]
	for side in 2:
		var id:=str(match_row.get("a" if side==0 else "b",""))
		var winner:=not id.is_empty() and id==str(match_row.get("winner",""))
		var team:=row(versus,7)
		var points:=fixed_label(score[side],25,GREEN if winner else WHITE,38)
		points.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if not id.is_empty():
			team.alignment=BoxContainer.ALIGNMENT_END if side==0 else BoxContainer.ALIGNMENT_BEGIN
			var identity:=column(team,1)
			identity.custom_minimum_size.x=136
			identity.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
			identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			var person:=profile_link(ui,identity,id,name_for(ui,id),18,colors[side])
			person.alignment=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
			var aim:=Bracket._cup_aim_rating(ui,id)
			var points_aim:=label("AIM Elo  "+(str(aim) if aim>=0 else "—"),14,MUTED)
			points_aim.horizontal_alignment=person.alignment
			identity.add_child(points_aim)
			var rank:=Bracket._cup_faceit_badge(ui,team,id)
			avatar(team,ui,id,32)
			if side==0: team.move_child(rank,0)
		else:
			var wait:=label("Без соперника" if bye or waiting_bye else "Соперник не определён",16,MUTED)
			wait.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			wait.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
			wait.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			team.add_child(wait)
		team.add_child(points)
		if side==0:
			versus.add_child(fixed_label(":",20,MUTED))
		else:
			team.move_child(points,0)
			if not id.is_empty():
				team.move_child(team.get_child(-1),1)
	var details:=column(flow,2)
	details.custom_minimum_size.x=360
	details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	if bye:
		details.add_child(label("Проход без соперника. Карта не игралась.",15,MUTED,true))
	elif waiting_bye:
		details.add_child(label("Нет пары. Проход без игры подтвердится при обновлении сетки.",15,MUTED,true))
	else:
		# A forfeited BO3 can still contain real earlier maps.
		if forfeited:
			var winner:=str(match_row.get("winner",""))
			var caption:="Техническая победа: %s. Соперник не вышел на матч."%name_for(ui,winner) if not winner.is_empty() else "Неявка на матч."
			details.add_child(label(caption,15,MUTED,true))
		var maps:Array=match_row.get("maps",[])
		if maps.is_empty() and not match_row.get("rounds",[]).is_empty():
			maps=[{"rounds":match_row["rounds"]}]
		var has_rounds:=false
		for i in maps.size():
			var record:Dictionary=maps[i]
			var rounds:Array=record.get("rounds",[])
			if rounds.is_empty(): continue
			has_rounds=true
			var track:=row(details,3)
			var map_score:="%d : %d"%[int(record["our_score"]),int(record["enemy_score"])] if record.has("our_score") and record.has("enemy_score") else ""
			var legend:=fixed_label("Карта %d    %s"%[i+1,map_score],15,MUTED,120 if not map_score.is_empty() else 66)
			legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			legend.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			track.add_child(legend)
			var total:=[0,0]
			for j in rounds.size():
				var side:=int(rounds[j])
				if side not in [0,1]: continue
				total[side]+=1
				var tile:=ColorRect.new()
				tile.color=colors[side]
				tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
				tile.custom_minimum_size=Vector2(4,16)
				var winner_id:=str(match_row.get("a" if side==0 else "b",""))
				tile.tooltip_text="Раунд %d   ·   %s   ·   %d : %d"%[j+1,name_for(ui,winner_id),total[0],total[1]]
				track.add_child(tile)
		if not has_rounds and not forfeited:
			var blank:="История раундов не сохранилась." if not match_row.get("winner","").is_empty() else "Раунды появятся после завершения карты."
			details.add_child(label(blank,15,MUTED,true))
	if dialog:
		# Measure wrapped notices at the available width before the first popup.
		for child in details.get_children():
			if child is Label: child.size.x=800
	inspector.show()
