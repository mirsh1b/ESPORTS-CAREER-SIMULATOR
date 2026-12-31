extends Window
## This window is a read-only museum of individual, validated tournament editions.
signal leave
signal read_edition(row:Dictionary,focus:String,notice:Label)
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
const K=preload("res://scripts/hltv_teams/kit.gd")
const Viewer=preload("res://scripts/hltv_teams/heritage/trophy_view.gd")
const Design=preload("res://scripts/hltv_teams/heritage/award_design.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Names=preload("res://scripts/game_data.gd")
const Cal=preload("res://scripts/career_calendar.gd")
const STUDIO=preload("res://assets/hltv_heritage/gallery_studio.webp")
const PAGE:=5
var tag:String
var club:String
var editions:Array
var counts:Dictionary
var total:int
var legend:String
var canvas:Control
var inspector:Control
var viewer:Viewer
var notice:Label
var selected:=0
var page:=0
var stacked:=false
var queued:=false
var first:=true
var by_key:Dictionary={}
var pending_focus:=""
var row_visuals:Dictionary={}

func setup(team_tag:String,label:String,rows:Array,tally:Dictionary,rank_count:int,caption:String)->void:
	tag=team_tag;club=label;editions=rows;counts=tally;total=rank_count;legend=caption
	borderless=true;unresizable=true;transient=true;exclusive=true
	title="Трофеи · "+club
	set_meta("team_tag",tag)
	set_meta("title_keys",editions.map(func(r:Dictionary):return r.key))
	canvas=Control.new();canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(canvas)
	size_changed.connect(_queue)
	visibility_changed.connect(func():if is_instance_valid(viewer):viewer._redraw.call_deferred())
	close_requested.connect(func():leave.emit())
	window_input.connect(func(e:InputEvent):if e.is_action_pressed("ui_cancel"):set_input_as_handled();leave.emit())
func _queue()->void:
	if not queued:queued=true;_layout.call_deferred()
func fit_parent()->void:
	if not is_inside_tree():return
	var bounds:=get_parent().get_viewport().get_visible_rect()
	stacked=bounds.size.x/bounds.size.y<1.36 or bounds.size.x<1140
	var w:=minf(bounds.size.x*(.94 if stacked else .88),1850 if stacked else 1570)
	var n:=mini(PAGE,editions.size())
	var h:float=maxf(625,271+94*n) if not stacked else 690+105*maxi(2,n)
	if editions.is_empty():
		w=minf(w,910.0)
		h=348 if not stacked else 371
	size=Vector2i(w,minf(h,bounds.size.y*.92))
	position=Vector2i((bounds.size-Vector2(size))*.5)
	_queue()

func _layout()->void:
	queued=false
	if not is_inside_tree() or size.x<100:return
	var owner:=gui_get_focus_owner()
	var focus_name:=pending_focus if not pending_focus.is_empty() else (str(owner.name) if is_instance_valid(owner) else "")
	pending_focus=""
	if is_instance_valid(viewer) and viewer.get_parent()!=null:viewer.get_parent().remove_child(viewer)
	K.wipe(canvas);by_key.clear();row_visuals.clear()
	var g:=H.new(canvas,Vector2(size),Vector2(size))
	var w:=float(size.x);var h:=float(size.y)
	g.block(0,0,w,h,H.BG,Color("#39516c"),9)
	var header:=g.block(2,2,w-4,108,Color("#142236"),H.CLEAR,7);header.clip_contents=true
	var band:=H.new(header,header.size,header.size)
	var weave:=band.pic(preload("res://assets/hltv_heritage/jersey.webp"),0,0,w-4,108,true)
	weave.modulate.a=.32;H.cool_art(weave)
	band.block(0,0,w-4,108,Color("#0a152c30"))
	# This is the club's real mark. All trophy-specific imagery remains in the collection.
	band.pic(Art.logo(tag),25,23,64,62)
	band.txt("HLTV  /  Клубный зал",110,11,w*.40,30,16,H.MUTED)
	var heading:=band.txt("Трофеи "+club,108,39,w*.49-100,58,38,H.INK,H.BOLD);band.fit_name(heading,23)
	if w>940:
		var values:=[["Титулы клуба",str(total) if total>=0 else "—"],["В архиве",str(editions.size())]]
		for j in 2:
			var x:=w-526+198*j
			band.block(x,26,1,55,H.LINE)
			band.txt(values[j][0],x+20,16,172,32,15,H.MUTED)
			band.txt(values[j][1],x+20,45,120,42,26,H.GOLD if j==0 else H.INK,H.BOLD)
	band.hit("Закрыть зал трофеев",w-72,28,42,42,func():leave.emit(),"HLTVCloseTitles")
	band.icon("cross",w-60,40,18,H.SUB)
	g.line(1,109,w-2,H.LINE)
	var x:=26.;var y:=125.;var foot_h:=61.
	if editions.is_empty():
		g.icon("cup",x+7,y+40,38,H.DIM)
		g.txt("Нет подтверждённых выпусков",x+68,y+5,w-2*x-80,64,27,H.INK,H.BOLD)
		var msg:="В доступном архиве ещё нет побед этой команды." if total<=0 else "Титулы в рейтинге: %d. Выпуски не сохранились в архиве."%total
		g.txt(msg,x+68,y+65,w-2*x-80,52,19,H.SUB)
	else:
		var avail:=h-y-foot_h
		var lw:=w-2*x if stacked else floorf((w-2*x-25)*.646)
		var lh:=maxf(205,avail-312) if stacked else avail
		var list:=g.pane(x,y,lw,lh)
		_catalogue(list)
		inspector=g.pane(x if stacked else x+lw+25,y+lh+10 if stacked else y,w-2*x if stacked else w-2*x-lw-25,avail-lh-10 if stacked else avail)
		_inspect()
	g.line(1,h-foot_h,w-2,H.LINE)
	var back:=g.hit("Назад к рейтингу",18,h-54,358,43,func():leave.emit(),"HLTVHallBack")
	g.icon("prev",30,h-40,16,H.ACTION);g.txt("Назад к рейтингу",56,h-53,311,42,18,H.ACTION,H.BOLD)
	var missing:=maxi(0,total-editions.size())
	if missing>0:
		g.txt("Без архивной записи: %d"%missing,w*.36,h-52,w*.61-16,40,16,H.SUB,H.BODY,K.END).tooltip_text=legend
	if not focus_name.is_empty():
		var node:=canvas.find_child(focus_name,true,false) as Control
		if node and node.is_visible_in_tree() and not (node is BaseButton and (node as BaseButton).disabled):node.grab_focus.call_deferred()
	elif first:
		var target:Button=by_key.get(str(editions[0].key),back) if not editions.is_empty() else back
		target.grab_focus.call_deferred()
	first=false

func _catalogue(parent:Control)->void:
	var g:=H.new(parent,parent.size,parent.size)
	var w:=parent.size.x;var h:=parent.size.y
	g.txt("Выигранные турниры",3,0,w*.59,46,25,H.INK,H.BOLD)
	g.txt("Сначала новые",w*.59,0,w*.41-4,46,16,H.MUTED,H.BODY,K.END)
	g.txt("Турнир и выпуск",12,41,w*.57,31,15,H.MUTED,H.BOLD)
	g.txt("Дата",w*.64,41,w*.22,31,15,H.MUTED,H.BOLD)
	g.txt("Тир",w*.80-18,41,w*.20,31,15,H.MUTED,H.BOLD,K.END)
	g.line(0,75,w,H.LINE)
	var a:=page*PAGE
	var b:=mini(a+PAGE,editions.size())
	var end_y:=h-53
	var row_h:=minf(95,(end_y-80)/maxi(1,b-a))
	for i in range(a,b):
		var row:Dictionary=editions[i]
		var yy:=80+(i-a)*row_h
		var id:="HLTVClubTitle_"+str(i)
		var tb:=g.hit("%s · Выпуск №%d · %s\nВыбрать трофей"%[row.name,row.edition,_date(row)],0,yy,w,row_h-4,_choose.bind(i),id)
		tb.accessibility_name="Выбрать: "+tb.tooltip_text.get_slice("\n",0)
		tb.set_meta("edition_key",row.key);tb.set_meta("display_tier",_tier(row))
		by_key[str(row.key)]=tb
		var frame:=H.new(tb,tb.size,tb.size)
		var mark:=frame.block(0,4,3,row_h-12,H.ACTION)
		var tile_h:=minf(row_h-13,80)
		var tile_w:=tile_h*1.26
		var tile:=frame.block(9,(row_h-tile_h-4)/2,tile_w,tile_h,Color("#172537"),H.CLEAR,5)
		var thumb:=K.pic(tile,Design.preview(Design.family(str(row.name))),0,0,tile_w,tile_h)
		thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var title_x:=tile_w+25
		var date_x:=w*.64
		var name_label:=frame.txt(str(row.name),title_x,3,date_x-title_x-10,row_h*.58,22,H.INK,H.BOLD);frame.fit_name(name_label,16)
		frame.txt("Выпуск №%d"%row.edition,title_x,row_h*.48,date_x-title_x-12,row_h*.42,16,H.MUTED)
		frame.txt(_date(row),date_x,0,w*.22,row_h-3,18,H.SUB)
		var level:=_tier(row)
		var tier_color:Color={"T1":H.GOLD,"T2":H.ACTION,"T3":H.SILVER}.get(level,H.MUTED)
		var tier_width:=w*.145
		frame.txt(level,w-tier_width-18,0,tier_width-2,row_h-3,17,tier_color,H.BOLD,K.END)
		row_visuals[i]=[tb,mark]
		_row_ink(i)
	var footer_y:=h-44
	g.line(0,footer_y-6,w,H.LINE)
	for j in 3:
		var key:="T"+str(j+1)
		var xx:=2+91*j
		g.txt("%s  ·  %d"%[key,int(counts.get(key,0))],xx,footer_y,89,34,16,[H.GOLD,H.SILVER,H.BRONZE][j],H.BOLD)
	var others:=PackedStringArray()
	if int(counts.get("OPEN",0))>0:others.append("Любители: %d"%counts.OPEN)
	if int(counts.get("?",0))>0:others.append("Тир не указан: %d"%counts["?"])
	if not others.is_empty():g.txt("  ·  ".join(others),285,footer_y,maxf(0,w-583),34,15,H.MUTED)
	var page_count:=ceili(float(editions.size())/PAGE)
	g.txt("%d–%d из %d"%[a+1,b,editions.size()],w-292,footer_y,185,34,16,H.MUTED,H.BODY,K.END)
	for j in 2:
		var active:=page>0 if j==0 else page+1<page_count
		var button:=g.hit("Предыдущая страница" if j==0 else "Следующая страница",w-88+j*44,footer_y-2,39,38,_turn.bind(-1 if j==0 else 1),"HLTVHallPrev" if j==0 else "HLTVHallNext")
		button.disabled=not active
		g.icon("prev" if j==0 else "chev",w-75+j*44,footer_y+9,16,H.ACTION if active else H.DIM)
func _row_ink(i:int)->void:
	var parts:Array=row_visuals[i]
	var btn:Button=parts[0];var active:=i==selected
	btn.add_theme_stylebox_override("normal",K.skin(Color("#213b57") if active else H.BG,Color("#416588") if active else H.CLEAR,5))
	btn.add_theme_stylebox_override("hover",K.skin(Color("#284664") if active else H.HOVER,H.LINE,5))
	parts[1].visible=active
	btn.set_meta("edition_selected",active)
func _turn(direction:int)->void:
	var dest:=clampi(page+direction,0,ceili(float(editions.size())/PAGE)-1)
	if dest==page:return
	page=dest;selected=PAGE*page
	pending_focus="HLTVClubTitle_"+str(selected);_queue()
func _choose(i:int)->void:
	if i==selected:return
	var before:=selected;selected=i
	if row_visuals.has(before):_row_ink(before)
	_row_ink(i)
	_inspect()
func _date(row:Dictionary)->String:
	return Cal.date_text(int(row.day)) if int(row.day)>0 else "Старт "+Cal.date_text(int(row.start))
func _tier(row:Dictionary)->String:
	var t:=str(row.tier).to_upper()
	return t if t in ["T1","T2","T3"] else ("Любители" if t in ["OPEN","AMATEUR"] else "Не указан")

func _inspect()->void:
	if is_instance_valid(viewer) and viewer.get_parent()!=null:viewer.get_parent().remove_child(viewer)
	K.wipe(inspector)
	var g:=H.new(inspector,inspector.size,inspector.size)
	var w:=inspector.size.x;var h:=inspector.size.y
	var row:Dictionary=editions[selected]
	set_meta("selected_edition_key",row.key)
	g.block(0,0,w,h,Color("#111e2d"),H.LINE,7)
	var art_w:=floorf(w*.38) if stacked else w-2
	var art_h:=h-2 if stacked else minf(h*.47,225)
	var photo:=g.pic(STUDIO,1,1,art_w,art_h,true)
	H.cool_art(photo,true)
	var divider_y:=art_h+1
	if stacked:g.block(art_w+1,1,1,h-2,H.LINE)
	else:g.line(1,divider_y,w-2,H.LINE)
	if not is_instance_valid(viewer):
		viewer=Viewer.new();viewer.name="HLTVTrophyOrbit";inspector.add_child(viewer);viewer.setup(row)
	else:
		inspector.add_child(viewer);viewer.show_edition(row)
	g.set_rect(viewer,3,2,art_w-5,art_h-5);viewer._redraw.call_deferred()
	g.txt("3D  /  Игровая модель",13,8,art_w-28,28,14,H.SUB,H.BOLD)
	g.txt("Потяните для поворота",13,art_h-33,art_w-146,26,14,H.SUB)
	var ops_x:=art_w-112
	for j in 3:
		var act:Callable=viewer.turn.bind(-.35) if j==0 else (viewer.reset_pose if j==1 else viewer.turn.bind(.35))
		var id:String=["HLTVRotateLeft","HLTVResetTrophy","HLTVRotateRight"][j]
		var ctrl:=K.btn(inspector,["Повернуть влево","Исходный ракурс","Повернуть вправо"][j],ops_x+j*34,art_h-35,30,29,act,Color("#112137"),H.LINE,5,H.HOVER)
		ctrl.name=id;K.icon(ctrl,["prev","refresh","chev"][j],8,7,14,H.ACTION)
	var left:=art_w+22 if stacked else 19.
	var top:=11. if stacked else divider_y+10.
	var span:=w-left-18
	var h_name:=43.
	g.txt("Выбранный трофей",left,top,span,26,15,H.MUTED)
	var label:=g.txt(str(row.name),left,top+23,span,h_name,30,H.INK,H.BOLD);g.fit_name(label,18)
	g.txt("Выпуск №%d  ·  %s  ·  %s"%[row.edition,_tier(row),_date(row)],left,top+64,span,31,17,H.SUB)
	var match_y:=top+101
	g.line(left,match_y,span,H.LINE)
	var rival:=str(row.get("opponent",""))
	if not rival.is_empty():
		g.txt("Финал",left,match_y+4,84,34,15,H.MUTED)
		var origin:=left+87
		var score_w:=88.
		var team_w:=(span-92-score_w)/2.0
		g.pic(Art.logo(tag),origin,match_y+7,27,26)
		var winner:=g.txt(club,origin+33,match_y+4,team_w-34,34,17,H.INK,H.BOLD);g.fit_name(winner,14)
		g.txt(str(row.get("score","—")),origin+team_w,match_y+4,score_w,34,19,H.GOLD,H.BOLD,K.MID)
		var next:=origin+team_w+score_w+5
		g.pic(Art.logo(rival),next,match_y+7,27,26)
		var finalist:=g.txt(Names.club_display_name(rival),next+33,match_y+4,team_w-36,34,17,H.SUB,H.BOLD);g.fit_name(finalist,14)
	else:g.txt("Финал не сохранился",left,match_y+4,span,34,16,H.MUTED)
	var action_y:=h-54
	var link:=K.btn(inspector,"Открыть сетку и итоги именно этого выпуска",left,action_y,span,40,_read,Color("#214368"),Color("#39618a"),5,Color("#2b537a"))
	link.name="HLTVClubTitleReport";link.set_meta("edition_key",row.key)
	K.txt(link,"Сетка и итоги",14,0,span-56,40,g.px(18),H.INK,true)
	K.icon(link,"open",span-34,10,18,H.ACTION)
	notice=g.txt("",left,action_y,span,40,15,H.GOLD)
	notice.hide()
	var status:=notice
	status.visibility_changed.connect(func():if is_instance_valid(link):link.visible=not status.visible)
func _read()->void:
	read_edition.emit(editions[selected],"HLTVClubTitleReport",notice)
func focus_edition(key:String)->void:
	if selected<editions.size() and str(editions[selected].key)==key:
		var report:=canvas.find_child("HLTVClubTitleReport",true,false) as Button
		if is_instance_valid(report) and visible:report.grab_focus();return
	var b:=by_key.get(key) as Button
	if not is_instance_valid(b):b=canvas.find_child("HLTVHallBack",true,false) as Button
	if is_instance_valid(b) and visible:b.grab_focus()
