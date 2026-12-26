extends Window
## A self-contained navigator: the exact map, scroll and originating control survive all drill-downs.
const M=preload("res://scripts/open_circuit_stats/record.gd")
const K=preload("res://scripts/open_circuit_stats/kit.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Matchroom=preload("res://scripts/matchroom_layout.gd")
const Quick=preload("res://scripts/faceit_quick_profile.gd")
const World=preload("res://scripts/faceit_world.gd")
var ui
var event:Dictionary
var played:Dictionary
var map_index:=0
var route:String="match"
var team_index:=-1
var player:Dictionary={}
var stack:Array[Dictionary]=[]
var main:VBoxContainer
var content:VBoxContainer
var scroll:ScrollContainer
var shell:PanelContainer
var back:Button
var pending:=false
var narrow:=false
var unknown_side:=-1
var dimmer:ColorRect
var return_to:WeakRef
var receipt_map:=""

func setup(owner_ui,e:Dictionary,fixture:Dictionary,index:int,team_only:int=-1)->void:
	ui=owner_ui;event=e;played=fixture;map_index=index
	name="OpenCircuitScore";title=M.label(e.get("name"),"Турнир")+"  /  Статистика карт"
	if team_only>=0:route="team";team_index=team_only
	transient=true;exclusive=true;borderless=true;unresizable=true;visible=false
	theme=Theme.new()
	for s in ["embedded_border","embedded_unfocused_border"]:theme.set_stylebox(s,"Window",StyleBoxEmpty.new())
	var f:Control=ui.get_viewport().gui_get_focus_owner()
	if is_instance_valid(f):return_to=weakref(f)
	close_requested.connect(_back)
	window_input.connect(func(input:InputEvent):
		if input.is_action_pressed("ui_cancel"):set_input_as_handled();_back())
	dimmer=ColorRect.new();dimmer.name="CupReportShade";dimmer.color=Color("#050910a6");dimmer.mouse_filter=Control.MOUSE_FILTER_IGNORE;dimmer.z_index=200
	ui.add_child(dimmer);dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tree_exiting.connect(dimmer.queue_free,CONNECT_ONE_SHOT)
	ui.add_child(self)
	shell=PanelContainer.new();shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(shell)
	shell.add_theme_stylebox_override("panel",K.skin(K.BG,K.EDGE))
	ui.get_viewport().size_changed.connect(_queue_layout)
	_render()
	popup()
	_fit()
	back.grab_focus.call_deferred()

func _queue_layout()->void:
	if not pending:pending=true;_layout.call_deferred()
func _layout()->void:
	pending=false
	if not is_inside_tree() or is_queued_for_deletion():return
	var focus:=gui_get_focus_owner()
	var bookmark:=str(focus.name) if focus!=null else ""
	var y:=scroll.scroll_vertical if is_instance_valid(scroll) else 0
	var compact:=_compact()
	if compact!=narrow:
		_render();_restore(bookmark,y)
	_fit()
func _compact()->bool:
	var area:Vector2=ui.get_viewport().get_visible_rect().size
	return area.x<1480 or area.x/maxf(1,area.y)<1.38
func _fit()->void:
	var a:Vector2=ui.get_viewport().get_visible_rect().size
	var width:=maxi(320,int(a.x)-48) if narrow else mini(1820,maxi(320,int(a.x)-64))
	if route!="match":width=mini(width,1180 if route=="team" else 1040)
	var h:=720 if route=="match" else (526 if route=="team" else 408)
	if route=="match" and narrow:h=1060
	# A short legacy sheet does not reserve space for a full ten-player scoreboard.
	if route=="match":
		var m:=_map();var n:=0
		for side in 2:
			var count:=maxi(1,M.entries(m,side).size())
			n=n+count if narrow else maxi(n,count)
		h=(580 if narrow else 444)+n*48
	size=Vector2i(width,mini(h,maxi(250,int(a.y)-64)))
	position=Vector2i((a-Vector2(size))*.5)

func _map()->Dictionary:return M.at(M.list(played.get("maps")),map_index)
func _slot(side:int)->int:return M.side_id(played,side)
func _team_title(side:int)->String:
	var t:=_slot(side)
	return M.team_name(event,t) if not M.team(event,t).is_empty() else ("Команда A" if side==0 else "Команда B")
func _back()->void:
	if is_queued_for_deletion():return
	if not stack.is_empty():
		var prev:Dictionary=stack.pop_back()
		route=prev.page;team_index=prev.team;unknown_side=prev.unknown;player=prev.player;receipt_map=prev.receipt;map_index=prev.map
		_render();_fit();_restore(prev.focus,prev.scroll);return
	hide();queue_free()
	if return_to!=null:
		var f:Control=return_to.get_ref() as Control
		if is_instance_valid(f) and f.is_visible_in_tree():f.grab_focus.call_deferred()
func _bookmark()->void:
	var f:=gui_get_focus_owner()
	stack.append({"page":route,"team":team_index,"unknown":unknown_side,"player":player,"receipt":receipt_map,"map":map_index,"focus":str(f.name) if f!=null else "","scroll":scroll.scroll_vertical})
func _restore(id:String,y:int)->void:
	scroll.set_deferred("scroll_vertical",y)
	var node:=shell.find_child(id,true,false) as Control if not id.is_empty() else null
	if node!=null and node.focus_mode!=Control.FOCUS_NONE:node.grab_focus.call_deferred()
	else:back.grab_focus.call_deferred()
func _side_sheet(s:int)->void:
	if not M.team(event,_slot(s)).is_empty():_goto_team(_slot(s));return
	if Sheet.locked(ui):return
	_bookmark();team_index=-1;unknown_side=s;route="team";_render();_fit();back.grab_focus.call_deferred()
func _goto_team(t:int)->void:
	if M.team(event,t).is_empty() or Sheet.locked(ui):return
	_bookmark();team_index=t;unknown_side=-1;route="team";_render();_fit();back.grab_focus.call_deferred()
func _goto_player(t:int,row:Dictionary,m:Dictionary)->void:
	if Sheet.locked(ui):return
	var profile:=M.registered_profile(ui.career,event,t,M.label(row.get("id"),"")) if m.is_empty() and route=="team" else M.live(ui.career,event,t,m,row)
	if not profile.is_empty():
		# Reuse the real native FACEIT quick profile, nested under this match. The close
		# action returns here, not to a similarly named player or the browser dashboard.
		if ui.get_node_or_null("QuickPlayerProfile")!=null:return
		var origin:=gui_get_focus_owner()
		var bookmark:=str(origin.name) if origin!=null else ""
		hide()
		var id:=str(row.id)
		Quick.open(ui,id,profile,World.stats(profile),Art.account_avatar(ui.career,id),"Текущий профиль участника",false)
		var q:=ui.get_node_or_null("QuickPlayerProfile") as Window
		if q!=null:
			q.set_meta("cup_person_id",id)
			q.tree_exited.connect(_resume.bind(bookmark),CONNECT_ONE_SHOT|CONNECT_DEFERRED)
		else:_resume(bookmark)
		return
	_bookmark();team_index=t;player=row;receipt_map=M.label(m.get("map"),"");route="player";_render();_fit();back.grab_focus.call_deferred()
func _resume(origin:String)->void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(ui):return
	show();_fit();_restore(origin,scroll.scroll_vertical)
func _pick(i:int)->void:
	if i==map_index or Sheet.locked(ui):return
	map_index=i;_render();_fit();_restore("CupMap_"+str(i),0)

func _render()->void:
	narrow=_compact()
	if is_instance_valid(main):shell.remove_child(main);main.queue_free()
	main=K.column(shell,0)
	var mast:=K.row(K.margin(main,23,9),13)
	K.txt(mast,"HLTV",24,K.FG,true)
	K.txt(mast,"/   ТУРНИРЫ",16,K.MUTED,true,false,126)
	K.txt(mast,M.label(event.get("name"),"Турнир"),21,K.FG,true,true)
	back=K.btn(mast,"Закрыть   ×" if stack.is_empty() else "‹   Назад","Закрыть окно" if stack.is_empty() else "Вернуться",_back,"CupReportBack",K.MID,K.PANEL,17,148)
	K.rule(main)
	scroll=ScrollContainer.new();scroll.name="CupReportScroll";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.follow_focus=true;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;main.add_child(scroll)
	content=K.column(K.margin(scroll,23,12),9)
	if route=="match":_match()
	elif route=="team":_team_sheet()
	else:_player_sheet()

func _match()->void:
	var m:=_map()
	var banner:=K.panel(content,K.PANEL,K.EDGE)
	banner.name="CupReportHero";banner.clip_contents=true
	var map_name:=M.label(m.get("map"))
	if Art.MAP_PHOTOS.has(map_name.to_upper()):
		var bg:=TextureRect.new();bg.texture=Art.map_art(map_name);bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;banner.add_child(bg)
		var wash:=ColorRect.new();wash.color=Color("#0c1625d9");wash.mouse_filter=Control.MOUSE_FILTER_IGNORE;banner.add_child(wash)
	var hero:=K.column(K.margin(banner,22,10),3)
	var info:=K.row(hero,12)
	var rnd:=M.stage(played);var bo:=M.integer(played.get("best_of"))
	K.txt(info,rnd.to_upper()+("   /   BO%d"%bo if bo>0 else ""),16,K.GOLD,true,true)
	var day:=M.integer(played.get("day"));var mins:=M.integer(m.get("duration_minutes"))
	var time:=PackedStringArray()
	if day>0:time.append(Dates.display_date(day))
	if mins>0:time.append("%d мин"%mins)
	K.txt(info,"   ·   ".join(time),17,K.MID,false,false,0,HORIZONTAL_ALIGNMENT_RIGHT)
	var versus:=K.row(hero,15)
	var scores:=M.score(m.get("score"));var center:VBoxContainer
	for i in 3:
		if i==1:
			center=K.column(versus,0);center.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;center.custom_minimum_size.x=178
			var score_label:=K.txt(center,scores[0]+"  :  "+scores[1],46,K.FG,true,false,0,HORIZONTAL_ALIGNMENT_CENTER);score_label.name="CupReportScore"
			K.txt(center,map_name,17,K.MID,true,false,0,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var side:=0 if i==0 else 1;var t:=_slot(side);var s:=K.column(versus,1);s.size_flags_stretch_ratio=1
		var an:=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
		var won:=M.integer(m.get("winner"));var ours:bool=M.team(event,t).get("key")=="player"
		var evidence:=won>=0 and won in [_slot(0),_slot(1)] and _slot(0)!=_slot(1)
		var hint:=("ВАША КОМАНДА" if ours else ("СОПЕРНИК" if M.team(event,_slot(1-side)).get("key")=="player" else ("КОМАНДА A" if side==0 else "КОМАНДА B")))
		if evidence and t>=0:hint+="   ·   "+("ПОБЕДА" if t==won else "ПОРАЖЕНИЕ")
		var team_button:=K.btn(s,_team_title(side)+"   ›","Состав и информация: "+_team_title(side),_side_sheet.bind(side),"CupHeroTeam_"+str(side),K.tint(side),Color("#172332bd"),29,0,true)
		team_button.alignment=an;team_button.custom_minimum_size.y=50
		K.txt(s,hint,15,K.MID,true,false,0,an)
	var tabs:=K.row(content,7)
	var maps:=M.list(played.get("maps"));var series:=M.score(played.get("score"))
	K.txt(tabs,"КАРТЫ",16,K.MUTED,true,false,68)
	for i in maps.size():
		var data:=M.at(maps,i)
		if data.is_empty():continue
		var a:=M.score(data.get("score"))
		var cap:="%02d   %s    %s:%s"%[i+1,M.label(data.get("map")),a[0],a[1]]
		var tab:=K.btn(tabs,cap,"Показать карту "+cap,_pick.bind(i),"CupMap_"+str(i),K.FG if i==map_index else K.MUTED,Color("#32475d") if i==map_index else K.PANEL,17,224)
		tab.set_meta("cup_selected",i==map_index)
		if not M.has_board(data):tab.tooltip_text+=" · Статистика игроков не сохранилась"
	if maps.size()>1:K.txt(tabs,"Серия   "+series[0]+" : "+series[1],17,K.MID,true,true,0,HORIZONTAL_ALIGNMENT_RIGHT)
	var title_row:=K.row(content);K.txt(title_row,"Статистика игроков",25,K.FG,true,true)
	K.txt(title_row,"Нажмите на ник или команду",16,K.MUTED)
	var grid:=GridContainer.new();grid.columns=1 if narrow else 2;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.add_theme_constant_override("h_separation",12);grid.add_theme_constant_override("v_separation",9);content.add_child(grid)
	for s in 2:_table(grid,s,m)
	K.txt(content,"Данные на момент матча. HS: хедшоты; ADR: средний урон за раунд; прочерк: данных нет.",15,K.MUTED)

func _fields(line:Control,nick:String,role:String,metrics:Array,header:bool,own:bool=false)->void:
	var px:=16 if header else 19
	var who:=K.txt(line,nick,px,K.MUTED if header else (K.LIME if own else K.FG),true,true)
	who.size_flags_stretch_ratio=1.6
	var rl:=K.txt(line,role,16 if header else 17,K.MUTED if header else K.MID,false,true);rl.size_flags_stretch_ratio=1.05
	var widths:=[55,104,36,60,51]
	for i in metrics.size():
		var ink:=K.MUTED if header else (K.FG if i in [1,4] else K.MID)
		K.txt(line,metrics[i],px,ink,not header and i in [1,4],false,widths[i],HORIZONTAL_ALIGNMENT_RIGHT)

func _table(grid:Control,side:int,m:Dictionary)->void:
	var t:=_slot(side);var color:=K.tint(side)
	var body:=K.column(K.panel(grid,K.PANEL,K.EDGE),0)
	K.rule(body,color,3)
	var heading:=K.row(K.margin(body,10,5),9)
	var team_btn:=K.btn(heading,_team_title(side)+"   ›","Показать команду: "+_team_title(side),_side_sheet.bind(side),"CupTableTeam_"+str(side),color,K.PANEL,21,0,true)
	team_btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var entries:=M.entries(m,side)
	K.txt(heading,"Игроков: %d"%entries.size(),16,K.MUTED)
	var head:=K.row(K.margin(K.panel(body,Color("#101b28")),13,5),7)
	var spacer:=Control.new();spacer.custom_minimum_size.x=28;head.add_child(spacer)
	_fields(head,"ИГРОК","РОЛЬ",["ELO","K / D / A","HS","ADR","RTG"],true)
	if entries.is_empty():
		K.txt(K.margin(body,15,15),"Состав этой стороны не сохранился.",19,K.MUTED,true,true)
	for i in entries.size():
		var p:Dictionary=entries[i];var who:=M.label(p.get("name"),"Имя не сохранилось")
		var own:bool=p.get("id")=="you" and M.team(event,t).get("key")=="player"
		var row:=K.btn(body,"","Информация об участнике: "+who,_goto_player.bind(t,p,m),"CupPlayer_%d_%d"%[side,i],color,Color("#1d3431") if own else (K.ROW if i%2==0 else K.ROW_ALT),18,0,true)
		row.custom_minimum_size.y=48
		row.add_theme_stylebox_override("normal",K.skin(Color("#1d3431") if own else (K.ROW if i%2==0 else K.ROW_ALT)))
		var inner:=HBoxContainer.new();row.add_child(inner);inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);inner.offset_left=13;inner.offset_right=-13
		inner.add_theme_constant_override("separation",7)
		var avatar:=Matchroom.avatar(ui,{"archive_only":true,"name":who},Vector2(28,28))
		avatar.size_flags_vertical=Control.SIZE_SHRINK_CENTER;avatar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.add_child(avatar)
		_fields(inner,("Вы · " if own else "")+who+"  ›",M.role(ui,p),[M.elo(p),M.kda(p),M.num(p,"headshots"),M.adr(p),M.rtg(p)],false,own)
		row.set_meta("recorded_person_id",M.label(p.get("id"),""));row.set_meta("registration_index",t)

func _team_sheet()->void:
	var reg:=M.team(event,team_index);var label:=_team_title(unknown_side) if unknown_side>=0 else M.team_name(event,team_index)
	var hero:=K.column(K.margin(K.panel(content,K.PANEL,K.EDGE),20,13),4)
	K.txt(hero,"СОСТАВ КАРТЫ" if unknown_side>=0 else "ЗАЯВКА ТУРНИРА   /   №%02d"%(team_index+1),17,K.GOLD,true)
	K.txt(hero,label,39,K.FG,true,true)
	var roster:=M.list(reg.get("roster"))
	K.txt(hero,("Ваша команда   ·   " if reg.get("key")=="player" else "")+"Состав на момент турнира",19,K.MID)
	K.txt(content,"Участники",24,K.FG,true)
	var records:Array=[]
	# Use data of the exact opened map first; for a detached registration visit use
	# named map evidence from this event only, never today's rosters/other editions.
	var candidates:Array=[played] if not played.is_empty() else M.list(event.get("results"))
	var seen:={}
	for candidate in candidates:
		if not candidate is Dictionary:continue
		for side in 2:
			if (unknown_side>=0 and side!=unknown_side) or (unknown_side<0 and M.side_id(candidate,side)!=team_index):continue
			var maps:Array=[_map()] if candidate==played and not played.is_empty() else M.list(candidate.get("maps"))
			for item in maps:
				if not item is Dictionary:continue
				for raw in M.entries(item,side):
					var id:=M.label(raw.get("id"),"")
					if not id.is_empty() and seen.has(id):continue
					if not id.is_empty():seen[id]=true
					records.append({"row":raw,"map":item})
	for id in roster:
		if id is String and not seen.has(id):
			seen[id]=true;records.append({"row":{"id":id},"map":{}})
	if records.is_empty():K.txt(content,"В этой записи состав не сохранился.",20,K.MUTED)
	for i in records.size():
		var row:Dictionary=records[i].row;var m:Dictionary=records[i].map
		var nick:=M.label(row.get("name"),"Имя не сохранилось")
		if m.is_empty() and not row.has("name"):
			var current:=M.registered_profile(ui.career,event,team_index,M.label(row.get("id"),""))
			if not current.is_empty():nick=M.label(current.get("name"))+" · текущий профиль"
		var line:=K.row(K.margin(K.panel(content,K.ROW if i%2==0 else K.ROW_ALT),10,2),12)
		K.txt(line,"%02d"%(i+1),17,K.MUTED,false,false,42)
		var b:=K.btn(line,nick+"   ›","Информация об участнике: "+nick,_goto_player.bind(team_index,row,m),"CupTeamPlayer_"+str(i),K.FG,K.PANEL,19,0,true)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		K.txt(line,M.role(ui,row),17,K.MID,false,false,158)
		K.txt(line,"ELO  "+M.elo(row),17,K.MID,true,false,115,HORIZONTAL_ALIGNMENT_RIGHT)
		b.set_meta("recorded_person_id",M.label(row.get("id"),""))

func _player_sheet()->void:
	var hero:=K.column(K.margin(K.panel(content,K.PANEL,K.EDGE),21,17),5)
	K.txt(hero,"АРХИВНЫЙ УЧАСТНИК",17,K.GOLD,true)
	K.txt(hero,M.label(player.get("name"),"Имя не сохранилось"),39,K.FG,true,true)
	K.txt(hero,(_team_title(unknown_side) if unknown_side>=0 else M.team_name(event,team_index))+"   /   "+M.role(ui,player),20,K.MID)
	K.txt(content,"На момент матча"+("   /   "+receipt_map if not receipt_map.is_empty() else ""),23,K.FG,true)
	var metrics:=K.row(content,9)
	for m in [["ELO",M.elo(player)],["K / D / A",M.kda(player)],["HS",M.num(player,"headshots")],["ADR",M.adr(player)],["RTG",M.rtg(player)]]:
		var c:=K.column(K.margin(K.panel(metrics,K.PANEL,K.EDGE),12,12),5)
		K.txt(c,m[0],16,K.MUTED,true);K.txt(c,m[1],25,K.FG,true)
	var reason:=K.txt(content,"Связь с действующим профилем не подтверждена. Здесь только сохранённая статистика.",17,K.MUTED)
	reason.name="CupArchiveNote"
	reason.clip_text=false;reason.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	reason.custom_minimum_size.y=44;reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
