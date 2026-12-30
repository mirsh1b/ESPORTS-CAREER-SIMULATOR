extends "res://scripts/faceit_live_view.gd"
## FACEIT's live broadcast dashboard. The controller supplies one selected
## match and up to four summary cards, never a private simulation or a new score.
const Badge=preload("res://scripts/faceit_level_badge.gd")
const Plot=preload("res://scripts/faceit_live_chart.gd")
const TextFit=preload("res://scripts/faceit_live_text_fit.gd")
const BASE=Color("#121315")
const SURFACE=Color("#1a1b1e")
const SURFACE_ALT=Color("#202125")
const STROKE=Color("#313237")
const WHITE=Color("#f5f6f7")
const SILVER=Color("#c1c3ca")
const FAINT=Color("#a1a5af")
const FIRE=Color("#ff670e")
const WARM=Color("#ffa35e")
const COOL=Color("#68c9f8")
const GOOD=Color("#68dca4")
const BAD=Color("#ff8b89")
const LEFT=HORIZONTAL_ALIGNMENT_LEFT
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
var _plain: Font
var _bold: FontVariation
var _heavy: FontVariation
var _caps: FontVariation
var _text_fit:=TextFit.new()
var _tight:=false
var metric:="SCORE"
var _surface:Control
var _tiles:Dictionary={}
var _widgets:Dictionary={}
var _pending:=false
var _extras: VBoxContainer
var _round_start := -1
var _card_revisions: Dictionary = {}
var _options: Dictionary = {}
var _map_gradient: GradientTexture2D
var _card_gradient: GradientTexture2D

func _ready() -> void:
	_plain=get_theme_default_font()
	_bold=_font(0.52)
	_heavy=_font(0.97)
	_caps=_font(0.5,1)
	for font: Font in [_plain,_bold,_heavy,_caps]:
		font.changed.connect(_invalidate_text_fit)
	theme_changed.connect(_invalidate_text_fit)
	_map_gradient=_fade([0.0,0.12,0.32,0.5,0.68,0.88,1.0],[0.94,0.83,0.50,0.76,0.50,0.83,0.94])
	_card_gradient=_fade([0.0,0.24,0.54,0.86,1.0],[0.04,0.4,0.94,1.0,1.0],SURFACE)
	_surface=Control.new()
	_surface.name="LiveBroadcast"
	detail_box=VBoxContainer.new()
	detail_box.name="LiveMatchDetail"
	detail_box.add_theme_constant_override("separation",0)
	add_child(detail_box)
	detail_box.add_child(_surface)
	_extras=VBoxContainer.new()
	detail_box.add_child(_extras)
	_surface.draw.connect(_compose)
	_surface.resized.connect(_surface.queue_redraw)
	if is_instance_valid(layout_source): layout_source.resized.connect(_fit)
	rebuild_detail()

func _font(embolden:float,tracking:int=0) -> FontVariation:
	var f:=FontVariation.new()
	f.base_font=_plain
	f.variation_embolden=embolden
	f.spacing_glyph=tracking
	return f

func _fade(offsets:Array,alphas:Array,color:Color=BASE) -> GradientTexture2D:
	var colors:=PackedColorArray()
	for a in alphas: colors.append(Color(color,float(a)))
	var gradient:=Gradient.new()
	gradient.offsets=PackedFloat32Array(offsets)
	gradient.colors=colors
	var tex:=GradientTexture2D.new()
	tex.gradient=gradient
	tex.fill_from=Vector2(0,0)
	tex.fill_to=Vector2(1,0)
	tex.width=256
	tex.height=8
	return tex

func _fit() -> void:
	if not is_instance_valid(_surface): return
	var limits:Vector2=layout_source.size if is_instance_valid(layout_source) else Vector2(1920,900)
	_tight=limits.x<1380 or limits.y<715
	var height:=clampf(limits.y-16.0,467.0 if _tight else 700.0,610.0 if _tight else 957.0)
	if tab==4 or external_selected.is_empty() or external_selected.get("waiting",false):
		height=261 if _tight else 408
		if external_selected.is_empty(): height=365 if _tight else 580
	_surface.custom_minimum_size=Vector2(0,height)
	_surface.queue_redraw()


func update_card(b: Button, g: Dictionary) -> void:
	b.set_meta("live_card_revision",g["revision"])
	_surface.queue_redraw()


func rebuild_detail() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	clear(_extras)
	var ready:bool=not external_selected.is_empty() and not external_selected.get("waiting",false)
	if ready:
		if notice_builder.is_valid(): notice_builder.call(_extras)
		# Preserve the complete event log, permitted friend actions and the
		# spectator-only transcript, not merely the compact overview.
		if tab==1 and round_builder.is_valid(): round_builder.call(_extras)
		if tab==2 and contacts_builder.is_valid(): contacts_builder.call(_extras)
		if tab==4 and chat_builder.is_valid(): chat_builder.call(_extras)
	_extras.visible=_extras.get_child_count()>0
	_fit()


func _rect(x:float,y:float,w:float,h:float) -> Rect2:
	return Rect2(roundf(x),roundf(y),maxf(0,roundf(w)),maxf(0,roundf(h)))

func _box(r:Rect2,fill:Color,edge:Color=Color.TRANSPARENT,rad:int=5) -> void:
	if rad<=0 and edge.a==0:
		_surface.draw_rect(r,fill)
		return
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.set_corner_radius_all(rad)
	if edge.a>0:
		style.border_color=edge
		style.set_border_width_all(1)
	_surface.draw_style_box(style,r)

func _txt(r:Rect2,s:String,px:int=14,color:Color=WHITE,weight:int=0,align:int=LEFT) -> void:
	var font:Font=[_plain,_bold,_heavy,_caps][weight]
	if r.size.x<1: return
	# Honour both the height of the painted row and the available text width.
	var fit:=_text_fit.fit(font,s,px,r.size.x,not _tight and r.size.y>=21,CHART_FONT_SIZE)
	var baseline:=roundf(r.get_center().y+float(fit[2]))
	_surface.draw_string(font,Vector2(r.position.x,baseline),str(fit[0]),align,r.size.x,int(fit[1]),color)

func _invalidate_text_fit() -> void:
	_text_fit.clear()

func _line(a:Vector2,b:Vector2,color:Color=STROKE,width:float=1.0) -> void:
	_surface.draw_line(a,b,color,width)

func _art(tex:Texture2D,r:Rect2,opacity:float=1.0,vertical:float=0.5) -> void:
	if not is_instance_valid(tex) or not r.has_area(): return
	var source:=tex.get_size()
	var factor:=maxf(r.size.x/source.x,r.size.y/source.y)
	var region:=r.size/factor
	var start:=(source-region)*Vector2(0.5,vertical)
	_surface.draw_texture_rect_region(tex,r,Rect2(start,region),Color(1,1,1,opacity))

func _slot(id:String,r:Rect2,tip:String,task:Callable=Callable(),enabled:bool=true) -> void:
	var projection:=minf(1.0,_surface.size.x/936.0)
	r.position.x*=projection
	r.size.x*=projection
	_tiles[id]=[r,tip,task,enabled]

func _sync_hit_targets() -> void:
	_pending=false
	if not is_inside_tree() or not is_instance_valid(_surface): return
	# Keep native keyboard targets and hover feedback without rebuilding the page.
	for id in _widgets.keys():
		if not _tiles.has(id):
			var old:Control=_widgets[id]
			_surface.remove_child(old)
			old.queue_free()
			_widgets.erase(id)
	for id in _tiles:
		var b:Button=_widgets.get(id)
		if b==null:
			b=_filter_option(id) if _options.has(id) else Button.new()
			b.name=id
			b.flat=true
			b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			for state in ["normal","disabled"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			for state in ["hover","pressed","focus"]:
				var box:=StyleBoxFlat.new()
				box.bg_color=Color(1,1,1,0.07 if state=="hover" else 0.11)
				box.set_corner_radius_all(3)
				if state=="focus":
					box.set_border_width_all(1)
					box.border_color=Color(FIRE,0.8)
				b.add_theme_stylebox_override(state,box)
			if not b is OptionButton: b.pressed.connect(_dispatch.bind(id))
			_surface.add_child(b)
			_widgets[id]=b
		var rect:Rect2=_tiles[id][0]
		b.tooltip_text=_tiles[id][1]
		b.position=rect.position
		b.size=rect.size
		b.disabled=not bool(_tiles[id][3])
		b.mouse_default_cursor_shape=Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		if _card_revisions.has(id): b.set_meta("live_card_revision",_card_revisions[id])

func _dispatch(id:String) -> void:
	if _tiles.has(id) and _tiles[id][3]:
		var cb:Callable=_tiles[id][2]
		if cb.is_valid(): cb.call()

func _filter_option(id:String) -> OptionButton:
	var option:=OptionButton.new()
	var spec:Array=_options[id]
	for choice in spec[0]: option.add_item(choice)
	option.select(spec[1])
	option.fit_to_longest_item=false
	option.clip_text=true
	option.item_selected.connect(spec[2])
	# Text and chevron are drawn at the exact same baseline as the chips.
	for style in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		option.add_theme_color_override(style,Color.TRANSPARENT)
	option.add_theme_icon_override("arrow",ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8)))
	return option


func _compose() -> void:
	var w:=int(_surface.size.x)
	var h:=int(_surface.size.y)
	if w<1 or h<1: return
	var projection:=minf(1.0,w/936.0)
	w=maxi(w,936)
	_surface.draw_set_transform(Vector2.ZERO,0,Vector2(projection,1.0))
	_card_revisions.clear()
	_options.clear()
	_tiles={}
	var inset:=5 if _tight else 10
	var gap:=5 if _tight else 10
	var full:=w-2*inset
	var y:=2
	var bar:=34 if _tight else 50
	_top(_rect(inset,y,full,bar))
	y+=bar+gap
	var selection:=external_selected
	if not games.is_empty():
		var strip:=56 if _tight else 84
		_matches(_rect(inset,y,full,strip))
		y+=strip+gap
	if selection.is_empty() or selection.get("waiting",false):
		var waiting:=not selection.is_empty()
		var title:="Матч недоступен" if external_pin else "Нет матчей по выбранным фильтрам"
		var hint:="Выбери другую карту, диапазон ELO или фильтр."
		if waiting:
			title="Восстанавливаем историю матча…"
			hint="Счёт и составы появятся после загрузки."
		var area:=_rect(inset,y,full,maxi(112,h-y-6))
		_box(area,SURFACE,STROKE)
		_art(preload("res://scripts/visual_assets.gd").map_art("MIRAGE"),area.grow(-1),0.38)
		_surface.draw_texture_rect(_map_gradient,area.grow(-1),false)
		var center:=area.get_center().y
		_box(_rect(inset+38,center-66,58,4),FIRE)
		_txt(_rect(inset+38,center-45,full-76,48),title,30,WHITE,1)
		_txt(_rect(inset+38,center+10,full-76,38),hint,18,SILVER)
	else:
		var main_h:=67 if _tight else 131
		_match_banner(_rect(inset,y,full,main_h),selection)
		y+=main_h
		var track_h:=36 if _tight else 55
		_timeline(_rect(inset,y,full,track_h),selection)
		y+=track_h+gap
		var tabs_h:=28 if _tight else 40
		_tabs(_rect(inset,y,full,tabs_h),selection)
		y+=tabs_h+gap
		var chat_h:=0 if _tight or tab==4 or h<810 else 76
		var height:=h-y-(gap+chat_h if chat_h>0 else 0)-3
		var region:=_rect(inset,y,full,height)
		if tab==0:
			var chart_w:=roundi(full*(0.232 if _tight else 0.24))
			var table_w:=floori((full-2*gap-chart_w)/2.0)
			_roster_table(_rect(inset,y,table_w,height),selection,0)
			_roster_table(_rect(inset+table_w+gap,y,table_w,height),selection,1)
			_plot(_rect(inset+2*(table_w+gap),y,full-2*(table_w+gap),height),selection)
		elif tab==1:
			_round_details(region,selection)
		elif tab==2:
			_player_list(region,selection)
		elif tab==3:
			_plot(region,selection)
		if chat_h>0: _chat(_rect(inset,h-chat_h-3,full,chat_h),selection)
	if not _pending:
		_pending=true
		_sync_hit_targets.call_deferred()

func _top(r:Rect2) -> void:
	var cx:=r.position.x+(_tight_gap(12,18))
	var cy:=roundf(r.get_center().y)
	var live:=external_live
	var unit:=0.8 if _tight else 1.0
	for k in [8,13]:
		for side in [0.0,PI]:
			_surface.draw_arc(Vector2(cx,cy),float(k)*unit,-0.87+side,0.87+side,20,FIRE,2.1,true)
	_surface.draw_circle(Vector2(cx,cy),3.3*unit,FIRE,true,-1,true)
	var x:=int(r.position.x+_tight_gap(30,44))
	var name_w:=_tight_gap(73,177)
	_txt(_rect(x,r.position.y,name_w,r.size.y),"LIVE · %d"%live if _tight else "Матч-центр",_tight_gap(16,26),WHITE,2)
	x+=name_w+(_tight_gap(0,8))
	if not _tight:
		_box(_rect(x,cy-13,102,26),Color("#362116"),Color("#684023"),4)
		_txt(_rect(x,cy-13,102,26),"%d В ЭФИРЕ"%live,12,WARM,3,CENTER)
		x+=112
	if not _tight:
		_txt(_rect(x,r.position.y,69,r.size.y),"%d ВСЕГО" % external_total,11,FAINT,3)
		x+=85
	else:
		x+=8
	var filters:=["Все","Друзья","PRO","Топ ELO","Избранные","Завершённые"]
	var keys:=["ALL","FRIENDS","PROFESSIONALS","TOPELO","FOLLOWING","RECENT"]
	var font_size:=_tight_gap(12,CHART_FONT_SIZE)
	for i in filters.size():
		var length:=roundi(_bold.get_string_size(filters[i],LEFT,-1,font_size).x)+_tight_gap(18,30)
		var b:=_rect(x,cy-_tight_gap(15,18),length,_tight_gap(30,36))
		if i==filter:
			_box(b,Color("#372316"),Color("#85401e"),4)
		_txt(b,filters[i],font_size,WARM if i==filter else SILVER,1,CENTER)
		_slot("LiveFilter"+keys[i],b,filters[i],change_filter.bind(i))
		x+=length+_tight_gap(2,7)
	var reset_w:=_tight_gap(35,91)
	var ewidth:=_tight_gap(126,161)
	var mwidth:=_tight_gap(112,145)
	var endx:=int(r.end.x)
	var rb:=_rect(endx-reset_w,cy-_tight_gap(14,17),reset_w,_tight_gap(28,34))
	_txt(rb,"↻" if _tight else "Сбросить",_tight_gap(19,14),FAINT if filter==0 and map_filter=="" and elo_filter==0 else WHITE,1,CENTER)
	_slot("LiveResetFilters",rb,"Сбросить фильтры",invoke.bind("reset"),filter!=0 or map_filter!="" or elo_filter!=0 or external_pin)
	var maps:=["Все карты","ANCIENT","MIRAGE","INFERNO","NUKE","ANUBIS"]
	var elo:=["Любой ELO","Мой ELO ±250","Мой ELO ±500"]
	var er:=_rect(rb.position.x-ewidth-5,rb.position.y,ewidth,rb.size.y)
	var mr:=_rect(er.position.x-mwidth-6,rb.position.y,mwidth,rb.size.y)
	var ranges:=[0,250,500]
	var selected_map:=maxi(0,maps.find(map_filter))
	var selected_elo:=maxi(0,ranges.find(elo_filter))
	_selectable(mr,maps[selected_map])
	_selectable(er,elo[selected_elo])
	_options["LiveMapFilter"]=[maps,selected_map,func(i): invoke("map","ALL" if i==0 else maps[i])]
	_options["LiveEloFilter"]=[elo,selected_elo,func(i): invoke("elo",ranges[i])]
	_slot("LiveMapFilter",mr,"Карта матча")
	_slot("LiveEloFilter",er,"Диапазон ELO")

func _tight_gap(n:int,m:int) -> int:
	return n if _tight else m

func _selectable(r:Rect2,caption:String) -> void:
	_box(r,SURFACE_ALT,STROKE,4)
	_txt(_rect(r.position.x+9,r.position.y,r.size.x-32,r.size.y),caption,_tight_gap(12,14),SILVER,1)
	var end:=r.end.x-15
	var mid:=r.get_center().y
	_line(Vector2(end-4,mid-2),Vector2(end,mid+2),SILVER,1.5)
	_line(Vector2(end,mid+2),Vector2(end+4,mid-2),SILVER,1.5)

func _accent(g:Dictionary,side:int) -> Color:
	return WARM if side_name(g,side)=="T" else COOL

func _matches(r:Rect2) -> void:
	var gap:=_tight_gap(5,9)
	var pages:=maxi(1,ceili(float(external_total)/4.0))
	var pager_width:=_tight_gap(54,75) if pages>1 else 0
	var width:float=floorf((r.size.x-gap*3-pager_width)/4.0)
	var shown:=games
	for i in shown.size():
		var g:Dictionary=shown[i]
		var selected:bool=chosen==str(g.id)
		var bar:=_rect(r.position.x+i*(width+gap),r.position.y,width,r.size.y)
		var art_width:=roundf(width*0.42)
		var area:=_rect(bar.position.x,bar.position.y,art_width,bar.size.y)
		_box(bar,SURFACE,STROKE,4)
		_art(g.map_texture,area.grow(-1),0.84 if selected else 0.66)
		_surface.draw_texture_rect(_card_gradient,area.grow(-1),false)
		if selected:
			_box(bar,Color(FIRE,0.07),FIRE,4)
			_box(_rect(bar.position.x+1,bar.end.y-3,bar.size.x-2,3),FIRE,Color.TRANSPARENT,0)
		var art_label:=_rect(bar.position.x+5,bar.position.y+2,width*0.28,bar.size.y-4)
		var mp:=str(g.map).capitalize()
		_box(_rect(art_label.position.x+1,art_label.get_center().y-_tight_gap(10,12),art_label.size.x-3,_tight_gap(20,24)),Color(0.06,0.06,0.065,0.74),Color.TRANSPARENT,3)
		_txt(art_label,mp,_tight_gap(11,14),WHITE,1,CENTER)
		var tx:=roundi(bar.position.x+width*0.315)
		var score_w:=_tight_gap(29,48)
		var text_w:=int(bar.end.x-tx-score_w)
		var line_h:=_tight_gap(16,23)
		var meta_h:=_tight_gap(14,18)
		var start:=roundi(bar.get_center().y-line_h-meta_h/2.0)
		for j in 2:
			var ty:=start+line_h*j
			var tint:=_accent(g,j)
			_box(_rect(tx,ty+3,3,line_h-6),tint,Color.TRANSPARENT,1)
			_txt(_rect(tx+9,ty,text_w-12,line_h),str(g.a if j==0 else g.b),_tight_gap(12,16),WHITE if selected else SILVER,1)
			_txt(_rect(bar.end.x-score_w,ty,score_w-_tight_gap(8,15),line_h),str(g.sa if j==0 else g.sb),_tight_gap(14,19),WHITE,2,RIGHT)
		_txt(_rect(tx,start+2*line_h+1,text_w+score_w-4,meta_h),"%d ELO  ·  %s"%[g.elo,"Итог" if g.finished else ("%d р."%g.round_count)],_tight_gap(10,12),FAINT)
		var key:="FaceitWatch_"+str(g.id)
		_card_revisions[key]=g.revision
		_slot(key,bar,"%s · %s %s:%s %s · %s"%[mp,g.a,g.sa,g.sb,g.b,g.date],invoke.bind("match",str(g.id)),not external_busy)
	if pages>1:
		for i in 2:
			var b:=_rect(r.end.x-pager_width+gap,r.position.y+i*r.size.y/2,pager_width-gap,r.size.y/2)
			_txt(b,"‹" if i==0 else "›",20,WHITE,1,CENTER)
			_slot("LivePrevPage" if i==0 else "LiveNextPage",b,"Страница %d из %d"%[page+1,pages],change_page.bind(page+(-1 if i==0 else 1)),page>0 if i==0 else page+1<pages)

func _match_banner(r:Rect2,g:Dictionary) -> void:
	_box(r,BASE,STROKE,2)
	_art(g.map_texture,r.grow(-1),0.97,0.46)
	_surface.draw_texture_rect(_map_gradient,r.grow(-1),false)
	var w:=r.size.x
	var cx:=r.get_center().x
	var cy:=r.get_center().y
	var title:=str(g.map)+"   ·   "+str(g.format)
	var end_label:="ИТОГ   /   " if g.get("finished",false) else ""
	var meta_height:=_tight_gap(17,23)
	var score_h:=_tight_gap(39,73)
	var mid:=cy-meta_height*0.5
	var score_px:=_tight_gap(37,66)
	var score_center:=cx+roundf((_heavy.get_string_size(str(g.sa),LEFT,-1,score_px).x-_heavy.get_string_size(str(g.sb),LEFT,-1,score_px).x)/2.0)
	var score_r:=_rect(score_center-106,mid-score_h/2.0,212,score_h)
	_txt(score_r,":",_tight_gap(26,41),SILVER,1,CENTER)
	_txt(_rect(cx-175,score_r.end.y-1,350,meta_height),end_label+title,_tight_gap(11,14),WHITE,3,CENTER)
	for side in 2:
		var tint:=_accent(g,side)
		var reverse:=side==1
		var align:=RIGHT if reverse else LEFT
		var x:=r.end.x-4 if reverse else r.position.x
		_box(_rect(x,r.position.y,4,r.size.y),tint,Color.TRANSPARENT,0)
		var offset:=_tight_gap(12,18)
		var sr:=_rect(score_center+offset if reverse else score_center-offset-98,score_r.position.y,98,score_r.size.y)
		_txt(sr,str(g.sb if reverse else g.sa),_tight_gap(37,66),tint,2,LEFT if reverse else RIGHT)
		var leader:Dictionary=g.leader_b if reverse else g.leader_a
		var full_name:="team_"+str(g.b if reverse else g.a)
		var avg:=int(g.eb if reverse else g.ea)
		var av:=_tight_gap(50,91)
		var pad:=roundi(w*0.04)
		var frame:=_rect(r.end.x-pad-av if reverse else r.position.x+pad,cy-av/2.0,av,av)
		_box(frame,Color("#151619"),Color(tint,0.5),4)
		if is_instance_valid(leader.get("avatar")):
			_art(leader["avatar"],frame.grow(-2))
		else: _txt(frame,full_name.trim_prefix("team_").left(2),22,tint,1,CENTER)
		var margin:=_tight_gap(12,22)
		var name_x:=cx+w*0.14 if reverse else frame.end.x+margin
		var name_w:=frame.position.x-margin-name_x if reverse else cx-w*0.14-name_x
		var title_h:=_tight_gap(24,40)
		var side_h:=_tight_gap(15,24)
		var title_color:=tint if not g.get("finished",false) else FAINT
		var team_side:="T   /   АТАКА" if side_name(g,side)=="T" else "CT   /   ЗАЩИТА"
		_txt(_rect(name_x,cy-title_h*0.5-side_h,name_w,side_h),team_side,_tight_gap(11,14),title_color,3,align)
		_txt(_rect(name_x,cy-title_h*0.5,name_w,title_h),full_name,_tight_gap(18,30),WHITE,2,align)
		_txt(_rect(name_x,cy+title_h*0.5,name_w,side_h),"Средний ELO  ·  %d"%avg,_tight_gap(11,15),SILVER,0,align)

func _timeline(r:Rect2,g:Dictionary) -> void:
	_box(r,SURFACE,STROKE,2)
	var shades:=g.rounds as Array
	var pad:=_tight_gap(8,15)
	var title_w:=_tight_gap(112,164)
	var follow_w:=_tight_gap(144,182)
	var active:=selected_round if not following else 0
	_txt(_rect(r.position.x+pad,r.position.y,title_w,r.size.y),"РАУНДЫ  /  %d"%shades.size(),_tight_gap(11,14),SILVER,3)
	var b:=_rect(r.end.x-pad-follow_w,r.get_center().y-_tight_gap(12,17),follow_w,_tight_gap(24,34))
	_box(b,Color("#362114") if following else SURFACE_ALT,Color("#83441c") if following else FAINT,4)
	if following:
		_surface.draw_circle(Vector2(b.position.x+_tight_gap(13,17),b.get_center().y),3.1,FIRE,true,-1,true)
	_txt(_rect(b.position.x+6,b.position.y,b.size.x-5,b.size.y),("Итог матча" if g.finished else "Автослежение") if following else "К последнему",_tight_gap(12,15),WARM if following else WHITE,1,CENTER)
	var latest:=int(shades.back()["number"]) if not shades.is_empty() else 0
	_slot("LiveInspectLatest",b,"Закрепить раунд" if following else "Следить за текущим",choose_round.bind(latest if following else 0),latest>0)
	var x:=roundi(r.position.x+pad+title_w)
	var remaining:=b.position.x-pad-x
	if shades.is_empty():
		_txt(_rect(x,r.position.y,remaining,r.size.y),"Нет записи раундов",14,FAINT)
		return
	var total:=shades.size()
	var space:=_tight_gap(3,5)
	var half:=int(g.half)
	var separator_width:=_tight_gap(22,38)
	var slot_width:=_tight_gap(23,28)
	var first:=0
	var count:=total
	var tile_h:=_tight_gap(24,33)
	var tile_y:=roundf(r.get_center().y-tile_h*0.5)
	# If overtime outgrows the rail, page the history; never collapse a
	# recorded round to a blank sliver. Keep the inspected round in view.
	if total*(slot_width+space)-space+(separator_width if total>half else 0)>remaining:
		var step:=tile_h+space
		var budget:=remaining-step*2
		count=maxi(1,floori((budget-separator_width+space)/(slot_width+space)))
		var focus:=total-1
		if active>0:
			for i in total:
				if int(shades[i].number)==active:
					focus=i
					break
		first=clampi(_round_start if _round_start>=0 else focus-count+1,0,total-count)
		for j in 2:
			var hit:=_rect(x if j==0 else x+remaining-tile_h,tile_y,tile_h,tile_h)
			var enabled:=first>0 if j==0 else first+count<total
			_txt(hit,"‹" if j==0 else "›",20,WHITE if enabled else STROKE,1,CENTER)
			_slot("LiveRoundsPrev" if j==0 else "LiveRoundsNext",hit,"Предыдущие раунды" if j==0 else "Следующие раунды",
					_scroll_rounds.bind(clampi(first+(-count if j==0 else count),0,total-count)),enabled)
		x+=step
		remaining=budget
	var separators:=separator_width if first<half and first+count>half else 0
	var segment:=floori((remaining-separators-space*(count-1))/count)
	for i in range(first, first+count):
		var rr:Dictionary=shades[i]
		if i==half and separators>0:
			var cx:=x+separators*0.5-space*0.5
			var cy:=r.get_center().y
			for d in [-1,1]:
				var a:=Vector2(cx-6*d,cy-3*d)
				var e:=Vector2(cx+6*d,cy-3*d)
				_line(a,e,FAINT,1.7)
				_line(e,e-Vector2(3*d,3*d),FAINT,1.7)
			x+=separators
		var shade:=COOL if rr.winner_ct else WARM
		var picked:bool=(active==int(rr.number)) or (active==0 and i==total-1)
		var s:=_rect(x,r.get_center().y-tile_h*0.5,segment,tile_h)
		_box(s,shade if picked else SURFACE.lerp(shade,0.14),Color(shade,0.9 if picked else 0.33),3)
		_txt(s,str(rr.number),_tight_gap(12,15),BASE if picked else shade,2,CENTER)
		_slot("LiveInspectRound_%d"%rr.number,s,"Раунд %d · %s · %d:%d"%[rr.number,str(g.a if rr.winner==0 else g.b),rr.our_score,rr.enemy_score],choose_round.bind(int(rr.number)))
		x+=segment+space

func _scroll_rounds(first:int) -> void:
	_round_start=first
	_surface.queue_redraw()


func choose_round(number: int) -> void:
	_round_start=-1
	super.choose_round(number)


func _tabs(r:Rect2,g:Dictionary) -> void:
	var x:=int(r.position.x)
	var captions:=["Составы","Разбор раунда","Игроки","График","Чат  ·  %d"%g.chat.size()]
	_line(Vector2(r.position.x,r.end.y-1),Vector2(r.end.x,r.end.y-1),STROKE,1)
	var px:=_tight_gap(13,CHART_FONT_SIZE)
	for i in captions.size():
		var title:=str(captions[i])
		var w:=roundi(_bold.get_string_size(title,LEFT,-1,px).x)+_tight_gap(20,36)
		var b:=_rect(x,r.position.y,w,r.size.y)
		_txt(b,title,px,WARM if i==tab else SILVER,1,CENTER)
		if i==tab:
			_box(_rect(b.position.x,b.end.y-3,w,3),FIRE,Color.TRANSPARENT,1)
		_slot("LiveDetailTab%d"%i,b,title,change_tab.bind(i))
		x+=w+_tight_gap(5,8)
	var last:=int(g.round_count)
	if last>0 and not g.rounds.is_empty():
		var winner:=str(g.a if g.rounds.back().winner==0 else g.b)
		var tip:="Раунд %d   ·   Победа team_%s"%[last,winner] if following else "Закреплён раунд %d"%selected_round
		_txt(_rect(x,r.position.y,r.end.x-x-6,r.size.y),tip,_tight_gap(11,14),FAINT,0,RIGHT)

func _roster_table(r:Rect2,g:Dictionary,side:int) -> void:
	var players:Array=(g.players_a if side==0 else g.players_b).duplicate()
	players.sort_custom(func(a,b):
		var first:=str(a.kda).split("/")
		var second:=str(b.kda).split("/")
		return int(first[0])>int(second[0]) if first[0]!=second[0] else int(first[1])<int(second[1]))
	var ratings:=players.map(func(p): return float(p.rating))
	var tint:=_accent(g,side)
	var pad:=_tight_gap(8,15)
	var team_h:=_tight_gap(25,42)
	var head_h:=_tight_gap(19,31)
	var name:="team_"+str(g.a if side==0 else g.b)
	var side_title:=side_name(g,side)
	var top:=_rect(r.position.x,r.position.y,r.size.x,team_h)
	_box(r,SURFACE,STROKE)
	_box(top,SURFACE.lerp(tint,0.074),Color.TRANSPARENT,3)
	_box(_rect(top.position.x,top.position.y+2,3,team_h-4),tint,Color.TRANSPARENT,1)
	_txt(_rect(top.position.x+pad,top.position.y,top.size.x-90,top.size.y),name,_tight_gap(14,18),WHITE,1)
	_txt(_rect(top.end.x-74-pad,top.position.y,74,top.size.y),side_title,_tight_gap(12,15),tint,3,RIGHT)
	var star_w:=_tight_gap(24,36)
	var rtg_w:=_tight_gap(44,63)
	var adr_w:=_tight_gap(38,61)
	var kda_w:=_tight_gap(70,98)
	var elo_w:=_tight_gap(59,95)
	var star_x:=roundi(r.end.x-pad-star_w)
	var rtg_x:=star_x-rtg_w
	var adr_x:=rtg_x-adr_w
	var kda_x:=adr_x-kda_w
	var elo_x:=kda_x-elo_w
	var head:=_rect(r.position.x,top.end.y,r.size.x,head_h)
	_box(head,Color("#151619"),Color.TRANSPARENT,0)
	var columns:=[[r.position.x+pad,elo_x-r.position.x-pad,"Игрок",LEFT],[elo_x,elo_w,"ELO",CENTER],[kda_x,kda_w,"K / D / A",CENTER],[adr_x,adr_w,"ADR",CENTER],[rtg_x,rtg_w,"RTG",CENTER],[star_x,star_w,"☆",CENTER]]
	for c in columns:
		_txt(_rect(c[0],head.position.y,c[1],head_h),c[2],_tight_gap(11,13),FAINT,1,c[3])
	var y:=roundi(head.end.y)
	var row_h:float=(r.end.y-y)/maxi(5,players.size())
	if players.is_empty():
		_txt(_rect(r.position.x,y,r.size.x,row_h*2),"Состав не записан",14,FAINT,0,CENTER)
	for i in players.size():
		var p:Dictionary=players[i]
		var item:=_rect(r.position.x+1,y+i*row_h,r.size.x-2,roundf(y+(i+1)*row_h)-roundf(y+i*row_h))
		if i%2==1: _box(item,SURFACE_ALT,Color.TRANSPARENT,0)
		if i>0: _line(Vector2(item.position.x+pad,item.position.y),Vector2(item.end.x-pad,item.position.y),STROKE,1)
		var center:=item.get_center().y
		var avatar:=mini(_tight_gap(26,42),roundi(item.size.y-6))
		var rect:=_rect(r.position.x+pad,center-avatar/2.0,avatar,avatar)
		_art(p.avatar,rect)
		var nx:=roundi(rect.end.x+_tight_gap(6,11))
		var nw:=elo_x-nx-4
		var px:=_tight_gap(12,16)
		var role:=str(p.role)
		var role_ink:=FAINT
		if int(p.party)>0:
			role="P%d  ·  %s"%[p.party,role]
			role_ink=p.party_color
			_box(_rect(r.position.x,item.position.y+2,3,item.size.y-4),role_ink,Color.TRANSPARENT,1)
		var club_w:=0
		if is_instance_valid(p.club_badge):
			club_w=_tight_gap(19,25)
			var mark:=_rect(elo_x-club_w-3,center-club_w/2.0,club_w,club_w)
			_art(p.club_badge,mark.grow(-1))
			_slot("LiveClub_"+str(p.id),mark,p.club_title,invoke.bind("club",p.club),p.club_allowed)
			nw-=club_w+4
		var height:=_tight_gap(15,22)
		var subheight:=_tight_gap(12,18)
		_txt(_rect(nx,center-(height+subheight)*0.5,nw,height),str(p.name),px,WHITE if str(p.warning).is_empty() else BAD,1)
		_txt(_rect(nx,center+(height-subheight)*0.5,nw,subheight),role if str(p.warning).is_empty() else str(p.warning),_tight_gap(10,12),role_ink if str(p.warning).is_empty() else BAD,1)
		_slot("LivePlayer_%s"%p.id,_rect(item.position.x+pad,item.position.y,elo_x-club_w-3-pad-item.position.x,item.size.y),p.hint,invoke.bind("profile",p.id))
		var badge:=_tight_gap(18,25)
		var badge_r:=_rect(elo_x+_tight_gap(0,8),center-badge*0.5,badge,badge)
		if int(p.elo)>0: _art(Badge.texture(int(p.elo)),badge_r)
		_txt(_rect(badge_r.end.x+_tight_gap(3,6),item.position.y,elo_w-badge-4,item.size.y),str(p.elo) if int(p.elo)>0 else "—",_tight_gap(11,15),SILVER,1)
		_txt(_rect(kda_x,item.position.y,kda_w,item.size.y),str(p.kda),px,WHITE,1,CENTER)
		_txt(_rect(adr_x,item.position.y,adr_w,item.size.y),str(p.adr),px,SILVER,0,CENTER)
		var rtg:float=float(p.rating)
		var ink:=GOOD if rtg>=1.0 else BAD
		if rtg>=0 and rtg==ratings.max():
			_box(_rect(rtg_x+3,center-_tight_gap(9,13),rtg_w-6,_tight_gap(18,26)),Color(ink,0.09),Color.TRANSPARENT,4)
		_txt(_rect(rtg_x,item.position.y,rtg_w,item.size.y),"%.2f"%rtg if rtg>=0 else "—",px,ink if rtg>=0 else FAINT,1,CENTER)
		var starred:=bool(p.subscribed)
		var star_r:=_rect(star_x,center-_tight_gap(11,15),star_w,_tight_gap(22,30))
		_star(star_r.get_center(),_tight_gap(6,8),Color("#ffce6d") if starred else (FAINT if p.can_follow else STROKE),starred)
		_slot("LiveFollow_"+str(p.id),star_r,p.follow_hint,invoke.bind("star",p.id),p.can_follow)

func _star(c:Vector2,radius:float,color:Color,fill:bool) -> void:
	var path:=PackedVector2Array()
	for i in 10: path.append(c+Vector2.UP.rotated(i*TAU/10.0)*radius*(0.47 if i%2 else 1.0))
	if fill: _surface.draw_colored_polygon(path,color)
	path.append(path[0])
	_surface.draw_polyline(path,color,1.35,true)

func _plot(r:Rect2,g:Dictionary) -> void:
	var pad:=_tight_gap(9,16)
	var head_h:=_tight_gap(25,42)
	var cash:=metric=="CASH"
	_box(r,SURFACE,STROKE)
	var content:=r.grow(-pad)
	_txt(_rect(content.position.x,r.position.y,content.size.x,head_h),"Ход матча",_tight_gap(14,18),WHITE,1)
	var tabs_r:=_rect(content.position.x,r.position.y+head_h,content.size.x,_tight_gap(24,32))
	_box(tabs_r,BASE,STROKE,4)
	for i in 2:
		var b:=_rect(tabs_r.position.x+i*tabs_r.size.x/2,tabs_r.position.y,tabs_r.size.x/2,tabs_r.size.y)
		var act:bool=(i==1)==cash
		if act: _box(b,Color("#382319"),Color("#85401e"),4)
		_txt(b,"Счёт" if i==0 else "Экономика",_tight_gap(12,14),WARM if act else SILVER,1,CENTER)
		_slot("LiveChartScore" if i==0 else "LiveChartCash",b,"Счёт по раундам" if i==0 else "Деньги команд до закупки",_switch_metric.bind("SCORE" if i==0 else "CASH"))
	var legend_h:=_tight_gap(25,37)
	var footer:=_tight_gap(0,23)
	var legend:=_rect(content.position.x,content.end.y-legend_h-footer+4,content.size.x,legend_h)
	for side in 2:
		var t:=_accent(g,side)
		var w:=legend.size.x/2
		var x:=legend.position.x+float(side)*w
		_box(_rect(x,legend.get_center().y-2,_tight_gap(10,17),4),t,Color.TRANSPARENT,1)
		var off:=_tight_gap(15,24)
		_txt(_rect(x+off,legend.position.y,w-off-3,legend.size.y),str(g.a if side==0 else g.b),_tight_gap(11,14),SILVER,1)
	if footer>0:
		_txt(_rect(content.position.x,content.end.y-footer,content.size.x,footer),"Деньги команд до закупки" if cash else "Нажми на точку, чтобы открыть раунд",13,FAINT)
	var x_space:=_tight_gap(17,26)
	var y_space:=_tight_gap(21,29) if not cash else _tight_gap(26,40)
	var area:=_rect(content.position.x+y_space,tabs_r.end.y+_tight_gap(13,25),content.size.x-y_space-8,legend.position.y-tabs_r.end.y-_tight_gap(15,26)-x_space)
	var data:=Plot.series(g.rounds,metric)
	var max_value:=0.0
	var has_points:=false
	for point in data:
		for v in point["values"]:
			if v==null: continue
			max_value=maxf(max_value,float(v))
			has_points=true
	if not has_points:
		_txt(_rect(content.position.x,area.get_center().y-17,content.size.x,34),"Нет данных о бюджете" if cash else "Нет записи раундов",_tight_gap(12,16),FAINT,0,CENTER)
		return
	var unit:=10000.0 if cash else 4.0
	var upper:=maxf(unit,ceilf(max_value/unit)*unit)
	var divisions:=2 if cash else 4
	for i in divisions+1:
		var py:=roundf(area.end.y-area.size.y*i/float(divisions))
		var value:=upper*i/divisions
		_line(Vector2(area.position.x,py),Vector2(area.end.x,py),Color("#37383c"),1)
		_txt(_rect(content.position.x,py-10,y_space-5,20),"%dk"%roundi(value/1000.0) if cash else str(roundi(value)),_tight_gap(10,12),FAINT,0,RIGHT)
	var dx:=area.size.x/maxi(1,data.size()-1)
	for i in range(data.size()):
		var n:=int(data[i].number)
		var x:=area.get_center().x if data.size()==1 else area.position.x+dx*i
		if n==selected_round:
			_box(_rect(x-3,area.position.y,6,area.size.y),Color(WHITE,0.11),Color.TRANSPARENT,1)
		if i in [0,data.size()-1] or (n%5==0 and i+2<data.size()):
			_txt(_rect(x-16,area.end.y+1,32,x_space),str(n),_tight_gap(10,12),FAINT,0,CENTER)
		var tip:="Раунд %d · %d:%d"%[n,g.rounds[i].our_score,g.rounds[i].enemy_score]
		if cash:
			var vals:Array=data[i]["values"]
			tip="Раунд %d · %s / %s"%[n,"$%d"%vals[0] if vals[0]!=null else "—","$%d"%vals[1] if vals[1]!=null else "—"]
		var left_edge:=area.position.x if i==0 else x-dx/2
		var right_edge:=area.end.x if i==data.size()-1 else x+dx/2
		_slot("LiveChartRound%d"%n,_rect(left_edge,area.position.y,right_edge-left_edge,area.size.y),tip,choose_round.bind(n))
	for side in 2:
		var tint:=_accent(g,side)
		var previous:=Vector2.ZERO
		for i in data.size():
			var value:Variant=data[i]["values"][side]
			if value==null:
				previous=Vector2.ZERO
				continue
			var point:=Vector2(area.get_center().x if data.size()==1 else area.position.x+i*dx,area.end.y-area.size.y*float(value)/upper)
			if previous!=Vector2.ZERO:
				if not is_equal_approx(previous.y,area.end.y) or not is_equal_approx(point.y,area.end.y):
					var shape:=PackedVector2Array([previous,point])
					if not is_equal_approx(point.y,area.end.y): shape.append(Vector2(point.x,area.end.y))
					if not is_equal_approx(previous.y,area.end.y): shape.append(Vector2(previous.x,area.end.y))
					_surface.draw_colored_polygon(shape,Color(tint,0.052))
				_surface.draw_line(previous,point,tint,2.4,true)
			if i+1==data.size() or int(data[i].number)==selected_round:
				_surface.draw_circle(point,5.4,BASE,true,-1,true)
				_surface.draw_circle(point,3.8,tint,true,-1,true)
			previous=point

func _switch_metric(value:String) -> void:
	if value==metric: return
	metric=value
	invoke("metric",value)
	_surface.queue_redraw()

func _round_details(r:Rect2,g:Dictionary) -> void:
	_box(r,SURFACE,STROKE)
	if g.rounds.is_empty():
		_txt(r,"Нет записи раундов",16,FAINT,0,CENTER)
		return
	var current:Dictionary=g.rounds.back()
	if selected_round>0:
		for item in g.rounds:
			if item.number==selected_round:
				current=item
				break
	var a_won:bool=current.winner==0
	var left:=_rect(r.position.x,r.position.y,r.size.x*0.45,r.size.y)
	_art(g.map_texture,left,0.44)
	_surface.draw_texture_rect(_card_gradient,left,false)
	_txt(_rect(left.position.x+30,left.get_center().y-59,left.size.x-60,40),"РАУНД %d   /   %s"%[current.number,g.map],16,WARM,3)
	_txt(_rect(left.position.x+30,left.get_center().y-20,left.size.x-60,40),"Победа team_"+str(g.a if a_won else g.b),_tight_gap(20,28),WHITE,2)
	_txt(_rect(left.position.x+30,left.get_center().y+25,left.size.x-60,40),"Счёт после раунда   %s : %s"%[current.our_score,current.enemy_score],_tight_gap(15,20),SILVER)
	_plot(_rect(left.end.x,r.position.y,r.end.x-left.end.x,r.size.y),g)

func _chat(r:Rect2,g:Dictionary) -> void:
	_box(r,SURFACE,STROKE)
	_slot("LiveChatPreview",r,"Открыть публичный чат",change_tab.bind(4))
	var px:=_tight_gap(13,15)
	var label_width:=_tight_gap(124,175)
	_txt(_rect(r.position.x+15,r.position.y,label_width-16,r.size.y),"Чат матча",_tight_gap(14,17),WHITE,1)
	_line(Vector2(r.position.x+label_width,r.position.y+12),Vector2(r.position.x+label_width,r.end.y-12),STROKE)
	var msgs:Array=g.get("chat",[])
	if msgs.is_empty():
		_txt(_rect(r.position.x+label_width+20,r.position.y,r.size.x-label_width-44,r.size.y),"Публичных сообщений пока нет",px,FAINT)
	else:
		var n:=mini(2,msgs.size())
		for i in n:
			var tx:=r.position.x+label_width+23
			var h:=_tight_gap(22,25)
			var m:Array=msgs[msgs.size()-1-i]
			var y:=r.get_center().y-h*n*0.5+h*i
			_txt(_rect(tx,y,110,h),m[0],px,FAINT)
			if m.size()>1: _txt(_rect(tx+110,y,r.end.x-tx-125,h),m[1],px,SILVER,1)

func _player_list(r:Rect2,g:Dictionary) -> void:
	var all:Array=(g.players_a+g.players_b).duplicate()
	all.sort_custom(func(a,b): return float(a.rating)>float(b.rating))
	_box(r,SURFACE,STROKE)
	if all.is_empty():
		_txt(r,"Составы не записаны",16,FAINT,0,CENTER)
		return
	var headers:=["№","Игрок","Команда","Роль","ELO","K / D / A","ADR","RTG"]
	var widths:=[0.06,0.22,0.19,0.12,0.10,0.12,0.09,0.10]
	var height:=r.size.y/float(all.size()+1)
	var px:=_tight_gap(12,15)
	for i in range(-1,all.size()):
		var y:=r.position.y+height*(i+1)
		var values:Array=headers
		var colors:=[FAINT,FAINT,FAINT,FAINT,FAINT,FAINT,FAINT,FAINT]
		if i>=0:
			var p:Dictionary=all[i]
			var first_team:bool=p in g.players_a
			values=[str(i+1),str(p.name),"team_"+str(g.a if first_team else g.b),str(p.role),str(p.elo) if int(p.elo)>0 else "—",str(p.kda),str(p.adr),"%.2f"%float(p.rating) if float(p.rating)>=0 else "—"]
			colors=[FAINT,WHITE,_accent(g,0 if first_team else 1),SILVER,SILVER,WHITE,SILVER,GOOD if float(p.rating)>=1.0 else (BAD if float(p.rating)>=0 else FAINT)]
			if i%2==0: _box(_rect(r.position.x+1,y,r.size.x-2,height),SURFACE_ALT,Color.TRANSPARENT,0)
			_slot("LivePlayer_"+str(p.id),_rect(r.position.x+1,y,r.size.x-2,height),p.hint,invoke.bind("profile",p.id))
		var x:=r.position.x
		for j in values.size():
			var w:float=r.size.x*widths[j]
			_txt(_rect(x,y,w,height),str(values[j]),px,colors[j],1 if j in [1,7] else 0,LEFT if j in [1,2,3] else CENTER)
			x+=w
