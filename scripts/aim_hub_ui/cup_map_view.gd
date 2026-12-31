extends VBoxContainer

const DecisionUI=preload("res://scripts/decision_ui.gd")
const K=preload("res://scripts/aim_hub_ui/kit.gd")
const Cards=preload("res://scripts/aim_hub_ui/cup_cards.gd")
const Bracket=preload("res://scripts/aim_hub_ui/bracket.gd")
const Legacy=preload("res://scripts/aim_hub_ui/fixtures.gd")
const Canvas=preload("res://scripts/aim_hub_ui/cup_map_canvas.gd")
const Mini=preload("res://scripts/aim_hub_ui/cup_map_index.gd")
var ui
var cup:Dictionary={}
var stages:Array=[]
var captions:Array=[]
var stage:=0
var branch:=0
var selected:=Vector2i(-1,-1)
var compact:=false
var directory:HFlowContainer
var board:Canvas
var scroll:ScrollContainer
var index_map:Mini
var pager:Label
var back:Button
var forward:Button
var own:Button
var totals:Label
var live:Label
var context:VBoxContainer
var narrow_context:VBoxContainer
var own_key:Button
var fingerprint:={}
var stage_signature:Array=[]
var inset_signature:Array=[]
var detail_window:AcceptDialog

func _ready()->void:
	name="AimCupBracket";set_meta("tournament_map",true)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",0)
	directory=HFlowContainer.new();directory.name="AimMapStages"
	directory.add_theme_constant_override("h_separation",6);directory.add_theme_constant_override("v_separation",4)
	add_child(directory)
	scroll=ScrollContainer.new();scroll.name="AimBracketScroll"
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	board=Canvas.new();board.name="AimTournamentBranch";scroll.add_child(board)
	var tool:=K.row(self,9);tool.name="AimMapFooter"
	var caption:=K.column(tool,2)
	caption.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	caption.custom_minimum_size.x=151;caption.name="AimMapCaption"
	caption.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	caption.add_child(K.strong_label("Обзор сетки",17,K.WHITE))
	var size_label:=K.label("",13,K.MUTED);size_label.name="AimMapSize";caption.add_child(size_label)
	index_map=Mini.new();index_map.custom_minimum_size=Vector2(70,54)
	index_map.size_flags_horizontal=Control.SIZE_EXPAND_FILL;index_map.name="AimBracketMiniMap";tool.add_child(index_map)
	index_map.branch_requested.connect(_jump)
	pager=K.label("",15,K.WHITE);pager.size_flags_vertical=Control.SIZE_SHRINK_CENTER;pager.custom_minimum_size.x=125
	tool.add_child(pager)
	back=K.action(tool,"‹",func():_jump(stage,branch-1),false,false,36)
	forward=K.action(tool,"›",func():_jump(stage,branch+1),false,false,36)
	back.name="AimMapPrevious";forward.name="AimMapNext"
	for btn:Button in [back,forward]:
		btn.custom_minimum_size.x=40;btn.size_flags_horizontal=Control.SIZE_SHRINK_END
	back.tooltip_text="Предыдущая ветка";forward.tooltip_text="Следующая ветка"
	var summary:=K.row(self,10);summary.name="AimMapStatus"
	live=K.fixed_label("",14,K.GREEN);summary.add_child(live)
	totals=K.label("",14,K.MUTED);totals.name="AimBracketTotals";totals.size_flags_horizontal=Control.SIZE_EXPAND_FILL;summary.add_child(totals)
	own=K.action(summary,"Мой матч",_go_mine,false,false,33);own.name="AimMapMyMatch";own.size_flags_horizontal=Control.SIZE_SHRINK_END
	var all:=K.action(summary,"Вся сетка",_all,false,false,33);all.name="AimMapOverview";all.size_flags_horizontal=Control.SIZE_SHRINK_END
	all.custom_minimum_size.x=110;own.custom_minimum_size.x=125
	narrow_context=K.column(self,0);narrow_context.name="AimMapMobileDetail"
	visibility_changed.connect(_schedule_fit);resized.connect(_schedule_fit)

func _schedule_fit()->void:
	if is_inside_tree() and is_visible_in_tree() and not is_queued_for_deletion():_fit.call_deferred()

func _fit()->void:
	if not is_inside_tree() or not is_instance_valid(ui) or not is_instance_valid(scroll):return
	if not stages.is_empty() and compact!=(ui.get_window().size.x<=1050):
		_density()
		# The compact lane has a different metrics legend; rebuild its
		# heading nodes only, keeping real participant IDs and page state.
		for child in board.get_children():
			if child.has_meta("map_stage") and not child.has_meta("map_index"):
				board.remove_child(child);child.queue_free()
		inset_signature=[];paint()
	var view:=get_parent() as Control
	while is_instance_valid(view) and not view is ScrollContainer:view=view.get_parent() as Control
	if view==null or view.size.y<16:return
	var inset:=scroll.global_position.y-view.global_position.y+float(view.scroll_vertical)
	var available:=clampf(view.size.y-maxf(0,inset)-(205 if compact else 112),735 if compact else 480,1200 if compact else 750)
	if absf(board.desired_height-available)>.5:
		board.desired_height=available;board.update_minimum_size();board.queue_sort()
	if absf(scroll.custom_minimum_size.y-(available+12))>.5:scroll.custom_minimum_size.y=available+12

func _density()->void:
	compact=ui.get_window().size.x<=1050
	board.nominal_width=840. if compact else 294.
	board.card_h=165. if compact else 102.
	board.head_h=76. if compact else 48.
	var caption:=find_child("AimMapCaption",true,false) as VBoxContainer
	caption.custom_minimum_size.x=255 if compact else 151
	for line:Label in caption.get_children():line.add_theme_font_size_override("font_size",27 if compact else (17 if line.get_index()==0 else 14))
	pager.add_theme_font_size_override("font_size",26 if compact else 16)
	pager.custom_minimum_size.x=188 if compact else 130
	for btn:Button in [back,forward]:
		btn.custom_minimum_size=Vector2(70,62) if compact else Vector2(40,38)
		btn.add_theme_font_size_override("font_size",30 if compact else 19)
	own.custom_minimum_size.x=180 if compact else 125
	var overview:=find_child("AimMapOverview",true,false) as Button
	overview.custom_minimum_size.x=175 if compact else 110
	for btn:Button in [own,overview]:btn.add_theme_font_size_override("font_size",25 if compact else 17)
	totals.add_theme_font_size_override("font_size",23 if compact else 15)
	live.add_theme_font_size_override("font_size",23 if compact else 14)

func bind(host,model:Dictionary,inspector:VBoxContainer,my_button:Button=null)->void:
	var reset:=str(cup.get("id",""))!=str(model.get("id","")) or stages.is_empty()
	var previous_round:=int(cup.get("stage",-1))
	ui=host;cup=model;stages=Cards.cup_pairs(cup)
	_density()
	if stages.is_empty():return
	captions=Bracket._round_captions(ui,int(cup.capacity))
	var side:=inspector if is_instance_valid(inspector) else narrow_context
	if side!=context:inset_signature=[]
	context=side;own_key=my_button
	narrow_context.visible=context==narrow_context
	own.visible=not is_instance_valid(my_button)
	if is_instance_valid(my_button):
		my_button.disabled=Bracket.player_path(cup,stages).is_empty()
		if not my_button.pressed.is_connected(_go_mine):my_button.pressed.connect(_go_mine)
	if reset:
		stage=clampi(int(cup.get("stage",0)),0,stages.size()-1);branch=0;selected=Vector2i(-1,-1)
		var saved:Dictionary=ui.get_meta("AimCupMapLocation",{})
		if saved.get("cup","")==str(cup.get("id","")):
			stage=clampi(int(saved.get("stage",stage)),0,stages.size()-1)
			branch=clampi(int(saved.get("branch",0)),0,_pages()-1)
			if saved.get("selected") is Vector2i:selected=saved.selected
		if not _valid(selected):
			var first_index:=_default_pair()
			branch=floori(first_index/4.0);selected=Vector2i(stage,first_index)
		if is_instance_valid(ui.get_window()) and not ui.get_window().size_changed.is_connected(_schedule_fit):ui.get_window().size_changed.connect(_schedule_fit)
	elif previous_round!=int(cup.get("stage",-1)) and str(ui.get_meta("AimCupMapLocation",{}).get("cup",""))!=str(cup.get("id","")):
		stage=clampi(int(cup.get("stage",0)),0,stages.size()-1)
		var first_index:=_default_pair()
		branch=floori(first_index/4.0);selected=Vector2i(stage,first_index)
	paint()
	_schedule_fit()

func _default_pair()->int:
	var current:Array=stages[stage]
	for p in current:
		if p.get("a","")=="you" or p.get("b","")=="you":return int(p.match_index)
	# If spectating, start with a confirmed pair, not a fictional live match.
	for p in current:
		if not str(p.get("a","")).is_empty() and not str(p.get("b","")).is_empty() and str(p.get("winner","")).is_empty():return int(p.match_index)
	return 0
func _valid(v:Vector2i)->bool:return v.x>=0 and v.x<stages.size() and v.y>=0 and v.y<stages[v.x].size()
func _pages()->int:return maxi(1,ceili(stages[stage].size()/4.))
func _save_position()->void:ui.set_meta("AimCupMapLocation",{"cup":str(cup.get("id","")),"stage":stage,"branch":branch,"selected":selected})
func _jump(s:int,b:int)->void:
	if stages.is_empty():return
	stage=clampi(s,0,stages.size()-1);branch=clampi(b,0,_pages()-1)
	if not _in_branch(selected):selected=Vector2i(stage,branch*4)
	_save_position();paint()
	scroll.scroll_horizontal=0
func _in_branch(v:Vector2i)->bool:
	return _valid(v) and v.x>=stage and v.x<stage+3 and v.y>=((branch*4)>>(v.x-stage)) and v.y<=((mini(branch*4+3,stages[stage].size()-1))>>(v.x-stage))
func _go_mine()->void:
	for p in reverse_path():
		if str(p.get("a",""))=="you" or str(p.get("b",""))=="you":
			selected=Vector2i(int(p.stage),int(p.match_index));_jump(selected.x,floori(selected.y/4.));return
func reverse_path()->Array:
	var path:=Bracket.player_path(cup,stages);path.reverse();return path
func _select(s:int,i:int)->void:
	if not _valid(Vector2i(s,i)):return
	selected=Vector2i(s,i);_save_position();paint()
func _status(p:Dictionary)->Array:
	if bool(p.get("forfeit",false)):return ["Неявка",K.RED]
	if bool(p.get("bye",false)):return ["Без игры",K.MUTED]
	if not str(p.get("winner","")).is_empty():return ["Сыгран",K.GREEN]
	if not str(p.get("a","")).is_empty() and not str(p.get("b","")).is_empty():
		if int(p.stage)==int(cup.get("stage",-1)) and cup.get("display_live",false) and (p.a=="you" or p.b=="you"):return ["В игре",K.GREEN]
		return ["Готов",K.SKY]
	return ["Ожидание",K.MUTED]
func _clear(parent:Node)->void:
	for n in parent.get_children():parent.remove_child(n);n.queue_free()

func paint()->void:
	if not is_instance_valid(board) or stages.is_empty():return
	var progress:Array=[];var done:=0;var byes:=0;var missed:=0;var left:=0
	for pairs:Array in stages:
		var settled:=0
		for p:Dictionary in pairs:
			if p.get("bye",false):byes+=1;settled+=1
			elif p.get("forfeit",false):missed+=1;settled+=1
			elif not str(p.get("winner","")).is_empty():done+=1;settled+=1
			else:left+=1
		progress.append(settled)
	var dir_key:=[stage,branch,progress,compact]
	if stage_signature!=dir_key:
		stage_signature=dir_key;_clear(directory)
		for s in range(stages.size()):
			var txt:=str(captions[s]).replace(" · BO3","")
			var is_done:bool=progress[s]==stages[s].size()
			var next_branch:=floori(float((branch*4)>>(s-stage) if s>=stage else (branch*4)<<(stage-s))/4.)
			var b:=K.action(directory,txt+"\n%d / %d · BO%d"%[progress[s],stages[s].size(),3 if s==stages.size()-1 else 1],_jump.bind(s,next_branch),false,s==stage,80 if compact else 51)
			b.name="AimMapStage%d"%s;b.custom_minimum_size.x=245 if compact else 119;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.add_theme_font_size_override("font_size",32 if compact else 15)
			var color:=K.ORANGE if s==stage else (K.GREEN if is_done else K.LINE)
			var skin:=Cards._cup_skin(K.ACTIVE if s==stage else K.PANEL.lerp(K.ALT,.38),10,5,5,color)
			skin.border_width_bottom=2 if s==stage or is_done else 1;b.add_theme_stylebox_override("normal",skin)
			b.tooltip_text="%s · завершено %d из %d"%[captions[s],progress[s],stages[s].size()]
	var size_label:=find_child("AimMapSize",true,false) as Label
	size_label.text="%d мест · %d этапов"%[int(cup.capacity),stages.size()]
	live.text="ИТОГИ" if str(cup.get("status","")) in ["CHAMPION","ELIMINATED","FINISHED","CANCELLED","EXPIRED"] else "● LIVE"
	totals.text="Сыграно  %d    ·    Без игры  %d    ·    Неявки  %d    ·    Осталось  %d"%[done,byes,missed,left];totals.tooltip_text=totals.text
	pager.text="Ветка %d из %d"%[branch+1,_pages()];back.disabled=branch==0;forward.disabled=branch==_pages()-1
	own.disabled=Bracket.player_path(cup,stages).is_empty()
	index_map.stages=stages;index_map.stage=stage;index_map.branch=branch;index_map.queue_redraw()
	board.configure(stages,stage,branch*4)
	board.selected="%d:%d"%[selected.x,selected.y]
	board.winner=str(stages[selected.x][selected.y].get("winner","")) if _valid(selected) else ""
	var wanted:Dictionary={}
	for lane in range(board.lanes):
		var s:=stage+lane
		var first:=(branch*4)>>lane
		var last:=mini(stages[s].size(),first+maxi(1,board.lead_count>>lane))
		var h_key:="Lane%d"%s
		wanted[h_key]=true
		var heading:=board.get_node_or_null(h_key) as VBoxContainer
		if heading==null:
			heading=VBoxContainer.new();heading.add_theme_constant_override("separation",1);heading.name=h_key
			heading.set_meta("map_stage",s);board.add_child(heading)
			var line:=K.row(heading,6)
			var mark:=ColorRect.new();mark.custom_minimum_size=Vector2(3,14);mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER;mark.name="Mark";line.add_child(mark)
			var title:=K.strong_label("",19,K.WHITE);title.name="Title";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(title)
			var span:=K.label("",22 if compact else 13,K.MUTED);span.name="Span";span.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;span.custom_minimum_size.x=166 if compact else 96;line.add_child(span)
			var fields:=K.row(heading,5);fields.name="Fields"
			var player_col:=K.label("Игрок",22 if compact else 12,K.MUTED)
			player_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;fields.add_child(player_col)
			# Labels must have a measured intrinsic width: Kit.label defaults
			# to ellipsis and otherwise measures zero in a horizontal row.
			fields.add_child(K.fixed_label("AIM Elo",22 if compact else 12,K.MUTED,65 if compact else 44))
			if not compact:
				fields.add_child(K.fixed_label("Победы",12,K.MUTED,48));fields.add_child(K.fixed_label("FACEIT Elo",12,K.MUTED,67))
			var spacer:=Control.new();spacer.custom_minimum_size.x=22;fields.add_child(spacer)
		var heading_title:=heading.find_child("Title",true,false) as Label
		heading_title.add_theme_font_size_override("font_size",33 if compact else 19)
		heading_title.text=str(captions[s]).replace(" · BO3","")
		heading_title.add_theme_color_override("font_color",K.WHITE if lane==0 else K.MUTED)
		(heading.find_child("Mark",true,false) as ColorRect).color=K.ORANGE if lane==0 else K.MUTED
		(heading.find_child("Span",true,false) as Label).text="%02d%s / %02d"%[first+1,"–%02d"%last if last>first+1 else "",stages[s].size()]
		(heading.find_child("Fields",true,false) as HBoxContainer).visible=lane==0
		for i in range(first,last):
			var p:Dictionary=stages[s][i]
			var key:="AimMatch_%d_%d"%[s,i];wanted[key]=true
			var sig:=Bracket._pair_signature(p,cup);sig.append(compact)
			sig.append_array([Bracket._cup_player_signature(ui,str(p.get("a",""))),Bracket._cup_player_signature(ui,str(p.get("b","")))])
			var node:=board.get_node_or_null(key) as PanelContainer
			if node==null or fingerprint.get(key)!=sig:
				var had_focus:=node!=null and node.is_ancestor_of(get_viewport().gui_get_focus_owner()) if get_viewport().gui_get_focus_owner()!=null else false
				if node!=null:board.remove_child(node);node.queue_free()
				node=_card(p);node.name=key;node.set_meta("map_stage",s);node.set_meta("map_index",i);board.add_child(node)
				if had_focus:node.find_child("AimInspectMatch",true,false).grab_focus.call_deferred()
				fingerprint[key]=sig
			_card_style(node,p,s==selected.x and i==selected.y)
	for node in board.get_children():
		if not wanted.has(str(node.name)):fingerprint.erase(str(node.name));board.remove_child(node);node.queue_free()
	board.queue_sort();board.queue_redraw()
	_details()

func _card_style(node:PanelContainer,p:Dictionary,active:bool)->void:
	var own_pair:bool=p.get("a","")=="you" or p.get("b","")=="you"
	var known:=not str(p.get("a","")).is_empty() or not str(p.get("b","")).is_empty()
	var fill:=K.ALT if known else K.PANEL.lerp(K.ALT,.1)
	var edge:=K.GREEN if active and not str(p.get("winner","")).is_empty() else (K.ORANGE if active or own_pair else K.LINE)
	var skin:=Cards._cup_skin(fill,9,3,6,edge);skin.border_width_left=3 if active else 1
	node.add_theme_stylebox_override("panel",skin)

func _card(p:Dictionary)->PanelContainer:
	var node:=PanelContainer.new()
	var col:=K.column(node,0)
	var top:=K.row(col,4)
	var inspect:=K.action(top,"Матч %02d   ·   BO%d"%[int(p.match_index)+1,int(p.get("best_of",1))],_select.bind(int(p.stage),int(p.match_index)),false,false,23)
	inspect.name="AimInspectMatch";inspect.alignment=HORIZONTAL_ALIGNMENT_LEFT;inspect.add_theme_font_size_override("font_size",32 if compact else 14)
	inspect.add_theme_stylebox_override("normal",StyleBoxEmpty.new());inspect.tooltip_text="Выбрать матч и посмотреть результат"
	inspect.accessibility_name="%s, %s. Выбрать матч."%[captions[int(p.stage)],inspect.text]
	var state:=_status(p);var tag:=K.fixed_label("● "+str(state[0]),23 if compact else 13,state[1]);tag.name="AimCupMatchState";top.add_child(tag)
	var scores:=Legacy._cup_score_parts(p)
	for i in 2:
		var id:=str(p.get("a" if i==0 else "b",""))
		var win:=not id.is_empty() and id==str(p.get("winner",""))
		var line:=K.row(col,5);line.name="Seat%d"%i;line.size_flags_vertical=Control.SIZE_EXPAND_FILL
		if id.is_empty():
			var waiting:="Свободно" if int(p.stage)==0 else "Победитель матча %02d"%(int(p.match_index)*2+i+1)
			var hint:=K.label(waiting,32 if compact else 15,K.MUTED);hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(hint)
		else:
			K.avatar(line,ui,id,42 if compact else 27)
			var link:=K.profile_link(ui,line,id,K.name_for(ui,id),32 if compact else 16,K.GREEN if win else (K.ORANGE if id=="you" else K.WHITE))
			# Store the exact source even if the player clicks a nickname
			# without first using the match header to select that card.
			link.button_down.connect(func():
				selected=Vector2i(int(p.stage),int(p.match_index));_save_position())
			link.tooltip_text="Профиль AIM · "+K.name_for(ui,id);link.custom_minimum_size.x=0;link.clip_text=true
			var rating:=Bracket._cup_aim_rating(ui,id)
			var points:=K.fixed_label(str(rating) if rating>=0 else "—",32 if compact else 15,K.WHITE,62 if compact else 34);points.name="AimMapAimElo";points.tooltip_text="AIM Elo";line.add_child(points)
			var record:=Bracket._cup_aim_record(ui.career,id)
			var wr:=K.fixed_label("%.1f%%"%float(record.winrate) if int(record.played)>0 else "—",13,K.MUTED,48);wr.name="AimCupPlayerAimWinrate";wr.tooltip_text="Победы в AIM: %d / %d"%[int(record.wins),int(record.played)];wr.mouse_filter=Control.MOUSE_FILTER_PASS;line.add_child(wr);wr.visible=not compact
			var elo:=K._primary_faceit_elo(ui.career,id)
			var elo_row:=K.row(line,3);elo_row.name="AimCupPlayerFaceitLevel";elo_row.visible=not compact;elo_row.custom_minimum_size.x=64;elo_row.size_flags_horizontal=Control.SIZE_SHRINK_END
			if elo>=100:
				elo_row.add_child(K.FaceitBadge.make(elo,true,22.,0,20.))
				var face:=K.fixed_label(str(elo),13,K.MUTED);face.tooltip_text="Текущий FACEIT Elo";elo_row.add_child(face)
			else:elo_row.add_child(K.fixed_label("—",13,K.MUTED))
		var score:=str(scores[i])
		if score in ["—","-",""] and win:score="✓"
		var sc:=K.fixed_label(score,26 if compact else 17,K.GREEN if win else K.MUTED,35 if compact else 22);line.add_child(sc)
		if i==0:Cards._cup_rule(col)
	# Empty panel area also selects the card; score and profile links retain
	# their own native keyboard and pointer actions.
	node.mouse_filter=Control.MOUSE_FILTER_STOP
	node.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	node.gui_input.connect(func(e:InputEvent):
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			_select(int(p.stage),int(p.match_index));node.accept_event())
	return node

func _details()->void:
	if not is_instance_valid(context) or not _valid(selected):return
	var p:Dictionary=stages[selected.x][selected.y]
	var k:=[selected,Bracket._pair_signature(p,cup),p.get("rounds",[]).size()]
	for id in [p.get("a",""),p.get("b","")]:k.append(Bracket._cup_player_signature(ui,str(id)))
	if k==inset_signature:return
	inset_signature=k;_clear(context)
	var box:=Cards._cup_section(context,K.PANEL.lerp(K.ALT,.23),13,7);box.name="AimMatchInspector"
	var head:=K.row(box,6)
	var title:=K.label("ВЫБРАННЫЙ МАТЧ",13,K.MUTED);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;head.add_child(title)
	var st:=_status(p);head.add_child(K.fixed_label(st[0],14,st[1]))
	var middle:=K.row(box,8);var title2:=K.strong_label("Матч %02d"%(selected.y+1),22,K.WHITE);title2.size_flags_horizontal=Control.SIZE_EXPAND_FILL;middle.add_child(title2)
	middle.add_child(K.label("%s · BO%d"%[str(captions[selected.x]).replace(" · BO3",""),int(p.get("best_of",1))],14,K.MUTED))
	var versus:=K.row(box,8)
	for i in 2:
		if i==1:versus.add_child(K.fixed_label("vs",13,K.MUTED))
		var team:=K.row(versus,5)
		var id:=str(p.get("a" if i==0 else "b",""))
		if id.is_empty():team.add_child(K.label("Без соперника" if bool(p.get("bye",false)) else "Не определён",14,K.MUTED,true))
		else:
			K.avatar(team,ui,id,34)
			var who:=K.column(team,0);K.profile_link(ui,who,id,K.name_for(ui,id),15,K.GREEN if str(p.get("winner",""))==id else K.WHITE)
			var aim:=Bracket._cup_aim_rating(ui,id);who.add_child(K.label("AIM Elo "+(str(aim) if aim>=0 else "—"),20 if compact else 13,K.MUTED))
			if compact:
				var stats:=Bracket._cup_aim_record(ui.career,id)
				var elo:=K._primary_faceit_elo(ui.career,id)
				who.add_child(K.label("Победы: %s · FACEIT: %s"%["%.1f%%"%float(stats.winrate) if int(stats.played)>0 else "—",str(elo) if elo>=100 else "—"],21,K.MUTED,true))
	var winner:=str(p.get("winner",""))
	var scores:=Legacy._cup_score_parts(p)
	var caption:="Результата пока нет."
	if not winner.is_empty():
		var person:=K.name_for(ui,winner)
		if bool(p.get("bye",false)):caption=person+" прошёл без игры."
		elif bool(p.get("forfeit",false)):caption="Неявка · "+person+" проходит дальше."
		elif selected.x==stages.size()-1:caption="Победитель кубка: "+person
		else:caption="%s проходит в следующий этап · %s:%s"%[person,scores[0],scores[1]]
	elif int(p.get("best_of",1))==3 and not p.get("maps",[]).is_empty():caption="Серия: %s : %s"%[scores[0],scores[1]]
	box.add_child(K.label(caption,15,K.GREEN if not winner.is_empty() else K.MUTED,true))
	var detail:=K.action(box,"Подробности матча",_open_detail,false,false,31)
	detail.name="AimMapDetails";detail.tooltip_text="Счёт и сохранённая история раундов"

func _all()->void:_dialog(false)
func _open_detail()->void:_dialog(true)
func _dialog(match_only:bool)->void:
	if is_instance_valid(detail_window):detail_window.popup_centered();return
	detail_window=AcceptDialog.new()
	detail_window.title="Подробности матча" if match_only else "Вся турнирная сетка"
	detail_window.ok_button_text="Закрыть"
	add_child(detail_window)
	var container:=VBoxContainer.new();container.size_flags_vertical=Control.SIZE_EXPAND_FILL;detail_window.add_child(container)
	detail_window.confirmed.connect(detail_window.queue_free)
	detail_window.canceled.connect(detail_window.queue_free)
	if match_only:
		var parent:=K.column(container,8)
		parent.set_meta("inspected_match","%d:%d"%[selected.x,selected.y])
		var inspector:=K.column(parent,4);inspector.name="AimMatchInspector"
		Legacy._refresh_match_inspector(ui,parent,cup,stages,detail_window)
		DecisionUI.form(detail_window,container,"AIM HUB   /   КУБОК",DecisionUI.MINT,916)
		return
	var viewport:=ScrollContainer.new()
	viewport.size_flags_vertical=Control.SIZE_EXPAND_FILL
	container.add_child(viewport)
	var bracket:=K.column(viewport,4)
	Legacy._bracket(ui,bracket,cup)
	var legacy:=bracket.find_child("AimCupBracket",true,false) as Control
	if legacy!=null:Legacy._sync_bracket(ui,legacy,cup,stages,0)
	detail_window.popup_centered_ratio(.80)
