extends Window
## A self-contained navigator: the exact map, scroll and originating control survive all drill-downs.
const M=preload("res://scripts/open_circuit_stats/record.gd")
const K=preload("res://scripts/open_circuit_stats/kit.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Dates=preload("res://scripts/career_calendar.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Matchroom=preload("res://scripts/matchroom_layout.gd")
const LevelBadge=preload("res://scripts/faceit_level_badge.gd")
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
	return area.x<1680 or area.x/maxf(1,area.y)<1.38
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
		h=(630 if narrow else 524)+n*56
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
	var mast:=K.row(K.margin(main,24,13),12)
	K.icon(mast,"brand",27,K.tint(0))
	K.txt(mast,"HLTV",24,K.FG,true)
	K.icon(mast,"next",16,K.MUTED)
	K.txt(mast,"Турниры",18,K.MID,true)
	K.icon(mast,"next",16,K.MUTED)
	K.txt(mast,M.label(event.get("name"),"Турнир"),20,K.FG,true,true)
	if route=="match":
		var day:=M.integer(played.get("day"))
		var mins:=M.integer(_map().get("duration_minutes"))
		if day>0:
			K.icon(mast,"calendar",19,K.MUTED)
			K.txt(mast,Dates.display_date(day),17,K.MID)
		if mins>0:
			K.icon(mast,"clock",19,K.MUTED)
			K.txt(mast,"%d мин"%mins,17,K.MID)
	back=K.btn(mast,"Закрыть   ×" if stack.is_empty() else "‹   Назад","Закрыть окно" if stack.is_empty() else "Вернуться",_back,"CupReportBack",K.MID,K.PANEL,17,134)
	K.bare(back,Color("#1c293b"))
	K.rule(main)
	scroll=ScrollContainer.new()
	scroll.name="CupReportScroll"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	content=K.column(K.margin(scroll,0 if route=="match" else 23,0 if route=="match" else 12),9)
	if route=="match":_match()
	elif route=="team":_team_sheet()
	else:_player_sheet()

func _match()->void:
	var m:=_map()
	_banner(m)
	var body:=K.column(K.margin(content,24,10),14)
	_maps(body)
	var title_row:=K.row(body,10)
	K.icon(title_row,"stats",21,K.MID)
	K.txt(title_row,"Статистика игроков",24,K.FG,true,true)
	var best:=-1.0
	for side in 2:
		for p in M.entries(m,side):
			var rating:=M.rtg(p)
			if rating!="—":best=maxf(best,float(rating))
	if best>=0:
		K.icon(title_row,"star",17,K.GOLD)
		K.txt(title_row,"Лучший рейтинг на карте",16,K.MID)
	var grid:=GridContainer.new()
	grid.columns=1 if narrow else 2
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",14)
	body.add_child(grid)
	for side in 2:_table(grid,side,m,best)
	var note:=K.row(body,12)
	K.txt(note,"Данные на момент матча",16,K.MUTED,true,true)
	K.txt(note,"HS — хедшоты     ·     ADR — средний урон за раунд     ·     Прочерк — нет данных",16,K.MUTED)

func _banner(m:Dictionary)->void:
	var banner:=K.panel(content,K.PANEL)
	banner.name="CupReportHero"
	banner.clip_contents=true
	var map_name:=M.label(m.get("map"))
	if Art.MAP_PHOTOS.has(map_name.to_upper()):
		var bg:=TextureRect.new()
		bg.texture=Art.map_art(map_name)
		bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
		banner.add_child(bg)
	K.gradient(banner,[Color("#612b15c4"),Color("#291e1ed0"),Color("#08111ed9"),Color("#102636d0"),Color("#104761d6")],[0,.24,.5,.76,1])
	var versus:=K.row(K.margin(banner,32,18),18)
	_hero_team(versus,0,m)
	var center:=K.column(versus,0)
	center.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	center.custom_minimum_size.x=270
	var meta:=K.row(center,8)
	meta.alignment=BoxContainer.ALIGNMENT_CENTER
	var bo:=M.integer(played.get("best_of"))
	K.icon(meta,"trophy",18,K.GOLD)
	K.txt(meta,M.stage(played).to_upper()+("   /   BO%d"%bo if bo>0 else ""),16,K.GOLD,true)
	var scores:=M.score(m.get("score"))
	var score:=K.txt(center,scores[0]+"  :  "+scores[1],86,K.FG,true,false,0,HORIZONTAL_ALIGNMENT_CENTER)
	score.name="CupReportScore"
	score.add_theme_font_override("font",preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf"))
	score.add_theme_color_override("font_shadow_color",Color("#00000080"))
	score.add_theme_constant_override("shadow_offset_y",3)
	K.txt(center,map_name.to_upper(),19,K.FG,true,false,0,HORIZONTAL_ALIGNMENT_CENTER)
	_hero_team(versus,1,m)

func _hero_team(parent:Control,side:int,m:Dictionary)->void:
	var line:=K.row(parent,18)
	line.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var color:=K.tint(side)
	var align:=HORIZONTAL_ALIGNMENT_RIGHT if side==0 else HORIZONTAL_ALIGNMENT_LEFT
	var t:=_slot(side)
	var won:=M.integer(m.get("winner"))
	var known:=won>=0 and won in [_slot(0),_slot(1)] and _slot(0)!=_slot(1) and t>=0
	var hint:="КОМАНДА A" if side==0 else "КОМАНДА B"
	if M.team(event,t).get("key")=="player":hint="ВАША КОМАНДА"
	elif M.team(event,_slot(1-side)).get("key")=="player":hint="СОПЕРНИК"
	var symbol:="A" if side==0 else "B"
	if side==1:K.icon(line,symbol,84,color)
	var team:=K.column(line,3)
	team.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var title:=_team_title(side)
	var b:=K.btn(team,title,"Состав и информация: "+title,_side_sheet.bind(side),"CupHeroTeam_"+str(side),color,Color.TRANSPARENT,30,0,true)
	b.alignment=align
	K.bare(b,Color.TRANSPARENT,color)
	var result:=K.row(team,8)
	result.alignment=BoxContainer.ALIGNMENT_END if side==0 else BoxContainer.ALIGNMENT_BEGIN
	K.txt(result,hint,15,K.MID,true)
	if known:
		K.txt(result,"·",16,K.MUTED,true)
		if t==won:K.icon(result,"check",17,K.LIME)
		K.txt(result,"ПОБЕДА" if t==won else "ПОРАЖЕНИЕ",15,K.LIME if t==won else K.MID,true)
	if side==0:K.icon(line,symbol,84,color)

func _maps(parent:Control)->void:
	var line:=K.row(parent,14)
	K.txt(line,"КАРТЫ",16,K.MUTED,true)
	var tabs:=HFlowContainer.new()
	tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("h_separation",10)
	line.add_child(tabs)
	var maps:=M.list(played.get("maps"))
	for i in maps.size():
		var data:=M.at(maps,i)
		if data.is_empty():continue
		var a:=M.score(data.get("score"))
		var map_name:=M.label(data.get("map"))
		var cap:="%02d   %s    %s:%s"%[i+1,map_name,a[0],a[1]]
		var selected:=i==map_index
		var tab:=K.btn(tabs,"","Показать карту "+cap,_pick.bind(i),"CupMap_"+str(i),K.FG,K.PANEL,17,286)
		tab.custom_minimum_size.y=54
		tab.set_meta("cup_selected",selected)
		if not M.has_board(data):tab.tooltip_text+=" · Статистика игроков не сохранилась"
		K.bare(tab,Color("#263749") if selected else K.PANEL)
		var inner:=K.row(tab,10)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_right=-14
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if Art.MAP_PHOTOS.has(map_name.to_upper()):
			var photo:=TextureRect.new()
			photo.texture=Art.map_art(map_name)
			photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			photo.custom_minimum_size.x=65
			photo.modulate=Color.WHITE if selected else Color("#abb9c8")
			photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
			inner.add_child(photo)
		else:inner.offset_left=14
		K.txt(inner,"%02d"%(i+1),15,K.tint(0) if selected else K.MUTED,true)
		K.txt(inner,map_name.to_upper(),17,K.FG if selected else K.MID,true,true)
		K.txt(inner,a[0]+":"+a[1],18,K.FG if selected else K.MID,true)
		if selected:
			var bar:=ColorRect.new()
			bar.color=K.tint(0)
			bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
			tab.add_child(bar)
			bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			bar.offset_top=-3
	if maps.size()>1:
		var series:=M.score(played.get("score"))
		K.txt(line,"СЧЁТ СЕРИИ",15,K.MUTED,true)
		K.txt(line,series[0]+" : "+series[1],24,K.FG,true)

func _level(line:Control,points:String,px:int=32)->void:
	if points.is_valid_int() and int(points)>=100:
		line.add_child(LevelBadge.make(int(points),true,px))
	else:
		K.txt(line,"—",16,K.MUTED,false,false,px,HORIZONTAL_ALIGNMENT_CENTER)

func _fields(line:Control,nick:String,role:String,metrics:Array,header:bool,own:bool=false,leader:bool=false)->void:
	var px:=15 if header else 18
	var who:=K.txt(line,nick,px,K.MUTED if header else (K.LIME if own else K.FG),true,true)
	who.size_flags_stretch_ratio=1.85
	var role_text:=role if header else role.left(1)+role.substr(1).to_lower()
	var rl:=K.txt(line,role_text,15 if header else 16,K.MUTED if header else K.MID,header,true,112)
	rl.size_flags_stretch_ratio=1.05
	if header:
		K.txt(line,"FACEIT",px,K.MUTED,true,false,65,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var slot:=K.row(line,0)
		slot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		slot.size_flags_horizontal=Control.SIZE_FILL
		slot.custom_minimum_size.x=65
		slot.alignment=BoxContainer.ALIGNMENT_CENTER
		_level(slot,metrics[0],42)
	var widths:=[48,116,32,58]
	for i in widths.size():
		var ink:=K.MUTED if header else (K.FG if i==1 else K.MID)
		K.txt(line,metrics[i],px,ink,header or i==1,false,widths[i],HORIZONTAL_ALIGNMENT_RIGHT)
	if leader:
		K.icon(line,"star",17,K.GOLD)
	else:
		var gap:=Control.new()
		gap.custom_minimum_size.x=17
		gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.add_child(gap)
	var value:String=metrics[4]
	var tint:=K.MUTED
	if not header and value!="—":
		tint=K.LIME if float(value)>1.0 else K.FG
	var rtg:=K.txt(line,value,px,tint,true,false,62,HORIZONTAL_ALIGNMENT_CENTER)
	if not header and value!="—":
		rtg.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		rtg.add_theme_stylebox_override("normal",K.skin(Color(tint,.09),Color.TRANSPARENT,4))

func _table(grid:Control,side:int,m:Dictionary,best:float)->void:
	var t:=_slot(side)
	var color:=K.tint(side)
	var entries:=M.ranked_entries(m,side)
	var body:=K.column(K.panel(grid,K.PANEL,K.EDGE),0)
	K.rule(body,color,3)
	var cap:=K.panel(body,K.PANEL.blend(Color(color,.075)))
	var heading:=K.row(K.margin(cap,15,7),10)
	K.icon(heading,"A" if side==0 else "B",32,color)
	var team_btn:=K.btn(heading,_team_title(side)+"   ›","Показать команду: "+_team_title(side),_side_sheet.bind(side),"CupTableTeam_"+str(side),color,Color.TRANSPARENT,21,0,true)
	team_btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
	K.bare(team_btn,Color.TRANSPARENT,color)
	K.icon(heading,"team",19,K.MID)
	K.txt(heading,str(entries.size()),17,K.MID,true)
	var head:=K.row(K.margin(K.panel(body,Color("#101b28")),15,9),9)
	var spacer:=Control.new()
	spacer.custom_minimum_size.x=34
	head.add_child(spacer)
	_fields(head,"ИГРОК","РОЛЬ",["ELO","K / D / A","HS","ADR","RTG ↓"],true)
	if entries.is_empty():
		K.txt(K.margin(body,15,16),"Состав этой стороны не сохранился.",18,K.MUTED,true,true)
	for i in entries.size():
		var p:Dictionary=entries[i]
		var who:=M.label(p.get("name"),"Имя не сохранилось")
		var own:bool=p.get("id")=="you" and M.team(event,t).get("key")=="player"
		var row:=K.btn(body,"","Информация об участнике: "+who,_goto_player.bind(t,p,m),"CupPlayer_%d_%d"%[side,i],color,K.ROW,18,0,true)
		row.custom_minimum_size.y=56
		K.bare(row,Color("#1d3431") if own else (K.ROW if i%2==0 else K.ROW_ALT),color)
		var inner:=K.row(row,9)
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left=15
		inner.offset_right=-15
		var avatar:=Matchroom.avatar(ui,{"archive_only":true,"name":who},Vector2(34,34))
		avatar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		avatar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.add_child(avatar)
		var rating:=M.rtg(p)
		var leader:=rating!="—" and float(rating)==best
		_fields(inner,("Вы · " if own else "")+who,M.role(ui,p),[M.elo(p),M.kda(p),M.num(p,"headshots"),M.adr(p),rating],false,own,leader)
		row.set_meta("recorded_person_id",M.label(p.get("id"),""))
		row.set_meta("registration_index",t)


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
		_level(line,M.elo(row))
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
		K.txt(c,m[0],16,K.MUTED,true)
		if m[0]=="ELO":
			var values:=K.row(c,8)
			_level(values,m[1])
			K.txt(values,m[1],25,K.FG,true)
		else:K.txt(c,m[1],25,K.FG,true)
	var reason:=K.txt(content,"Связь с действующим профилем не подтверждена. Здесь только сохранённая статистика.",17,K.MUTED)
	reason.name="CupArchiveNote"
	reason.clip_text=false;reason.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	reason.custom_minimum_size.y=44;reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
