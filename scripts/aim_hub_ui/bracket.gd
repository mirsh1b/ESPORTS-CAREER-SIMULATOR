extends "res://scripts/aim_hub_ui/kit.gd"

const CupCards = preload("res://scripts/aim_hub_ui/cup_cards.gd")

class CupTreeCanvas extends Control:
	const CARD_W := 334.0
	const CARD_H := 128.0
	const PITCH := 136.0
	const GAP := 32.0
	const HEAD := 35.0
	var stages: Array=[]
	var ink := Color("#ff993d")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_PASS
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		resized.connect(arrange)
		queue_redraw()
	func card_width() -> float:
		var count:=maxi(1,stages.size())
		return clampf(floorf((size.x-(count-1)*GAP)/count),CARD_W,570.)
	func column_x(stage:int) -> float:
		var width:=card_width()
		var start:=maxf(0.,floorf((size.x-stages.size()*(width+GAP)+GAP)*.5))
		return start+stage*(width+GAP)
	func arrange() -> void:
		var width:=card_width()
		for stage in stages.size():
			var heading:=get_node_or_null("Round%d"%stage) as Label
			if is_instance_valid(heading):
				heading.position=Vector2(column_x(stage),0)
				heading.size=Vector2(width,HEAD-6)
			for index in stages[stage].size():
				var slot:=get_node_or_null("AimMatch_%d_%d"%[stage,index]) as Control
				if not is_instance_valid(slot): continue
				slot.position=match_center(stage,index)-Vector2(width,CARD_H)*.5
				slot.size=Vector2(width,CARD_H)
		queue_redraw()
	func match_center(stage:int,index:int) -> Vector2:
		var factor := float(1<<stage)
		return Vector2(column_x(stage)+card_width()*.5,HEAD+(float(index)+0.5)*PITCH*factor)
	func seat_y(stage:int,index:int,side:int) -> float:
		var seat:=get_node_or_null("AimMatch_%d_%d/Card/Players/Seat%d"%[stage,index,side]) as Control
		if not is_instance_valid(seat) or seat.size.y<=0.: return match_center(stage,index).y
		return roundf(seat.get_global_rect().get_center().y-global_position.y)
	func _draw() -> void:
		if stages.is_empty(): return
		var width:=card_width()
		# Distinct column lanes make a 64-person draw readable at a glance.
		for stage in range(stages.size()):
			var x := column_x(stage)
			var lane := Rect2(Vector2(x,0),Vector2(width,size.y))
			draw_rect(lane,Color(ink,0.035 if stage==stages.size()-1 else 0.015))
			draw_line(Vector2(x,HEAD-8),Vector2(x+width,HEAD-8),Color(ink,0.55 if stage==stages.size()-1 else 0.18),1.0,true)
		for stage in range(stages.size()-1):
			for i in range(stages[stage].size()):
				var src := match_center(stage,i)+Vector2(width*0.5,0)
				var dst := match_center(stage+1,i>>1)-Vector2(width*0.5,0)
				var middle := src.x+GAP*0.5
				var match_row: Dictionary=stages[stage][i]
				var winner := str(match_row.get("winner",""))
				var bye := bool(match_row.get("bye",false))
				var tint := Color("#3b516c") if winner.is_empty() else (Color("#ff993d") if winner=="you" else (Color("#7f9e97") if bye else ink))
				# Stop at each next-round input separately, rather than drawing
				# the two paths over one shared vertical segment.
				dst.y=seat_y(stage+1,i>>1,i%2)
				if not winner.is_empty():
					src.y=seat_y(stage,i,0 if winner==str(match_row.get("a","")) else 1)
				var points := PackedVector2Array([src,Vector2(middle,src.y),Vector2(middle,dst.y),dst])
				if not winner.is_empty(): draw_polyline(points,Color(tint,0.12),6.0,true)
				draw_polyline(points,tint,2.2 if not winner.is_empty() else 1.2,true)
				draw_circle(src,2.5,tint,true,-1.0,true)
				var tip:=dst-Vector2(1,0)
				draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-6,-4),tip+Vector2(-6,4)]),tint)

# Read-only navigation overview of the real canvas. No polling and no
# per-frame redraw: only data changes, resizing or scrollbar movement.
class CupMiniMap extends Control:
	var canvas: CupTreeCanvas
	var viewport_scroll: ScrollContainer
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		resized.connect(queue_redraw)
	func area() -> Rect2:
		return Rect2(Vector2(8,7),Vector2(maxf(1.0,size.x-16.0),maxf(1.0,size.y-14.0)))
	func _draw() -> void:
		if not is_instance_valid(canvas) or not is_instance_valid(viewport_scroll): return
		var field := area()
		var extent := canvas.size
		if extent.x<=0 or extent.y<=0: return
		var ratio := field.size/extent
		draw_style_box(_background(),Rect2(Vector2.ZERO,size))
		for stage in range(canvas.stages.size()):
			for i in range(canvas.stages[stage].size()):
				var pair: Dictionary=canvas.stages[stage][i]
				var center := field.position+canvas.match_center(stage,i)*ratio
				var own: bool=pair.get("a","")=="you" or pair.get("b","")=="you"
				var resolved: bool=not str(pair.get("winner","")).is_empty()
				var tint := Color("#ff993d") if own else (Color("#4cdba9") if resolved else Color("#4b576b"))
				var width := maxf(2.0,canvas.card_width()*ratio.x*0.78)
				var height := maxf(1.0,CupTreeCanvas.CARD_H*ratio.y*0.65)
				draw_rect(Rect2(center-Vector2(width,height)*0.5,Vector2(width,height)),tint)
		var horizontal := viewport_scroll.get_h_scroll_bar()
		var vertical := viewport_scroll.get_v_scroll_bar()
		# Hidden axes may retain the page length from the preceding layout.
		var origin := Vector2(horizontal.value if horizontal.visible else 0.,vertical.value if vertical.visible else 0.)
		var visible_size := Vector2(horizontal.page if horizontal.visible else extent.x,vertical.page if vertical.visible else extent.y).min(extent)
		var visible_box := Rect2(field.position+origin*ratio,visible_size*ratio).intersection(field)
		draw_rect(visible_box,Color(canvas.ink,0.12))
		draw_rect(visible_box,canvas.ink,false,1.5,true)
	func _background() -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color=Color("#101722")
		box.border_color=Color("#374359")
		box.set_border_width_all(1)
		box.set_corner_radius_all(6)
		return box
	func _gui_input(event:InputEvent) -> void:
		if not is_instance_valid(canvas) or not is_instance_valid(viewport_scroll): return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			_go(event.position)
			accept_event()
		elif event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
			_go(event.position)
			accept_event()
	func _go(point:Vector2) -> void:
		var field := area()
		var fraction := ((point-field.position)/field.size).clamp(Vector2.ZERO,Vector2.ONE)
		var pos := fraction*canvas.size
		viewport_scroll.scroll_horizontal=roundi(pos.x-viewport_scroll.get_h_scroll_bar().page*0.5)
		viewport_scroll.scroll_vertical=roundi(pos.y-viewport_scroll.get_v_scroll_bar().page*0.5)
		queue_redraw()

static func _round_captions(_ui,capacity: int) -> Array:
	var captions: Array=[]
	for stage in range(Aim.rounds_for(capacity)):
		var left := capacity>>stage
		match left:
			2: captions.append("Финал · BO3")
			4: captions.append("Полуфинал")
			8: captions.append("Четвертьфинал")
			_: captions.append("1/%d финала" % (left>>1))
	return captions

# Large brackets are interactive: draw the selected round only, or open
# the whole connected tree in a two-axis scroll area.
# Projection only: path indices come from the original draw, and the path
# stops at the actual elimination. Unknown future opponents stay unknown.
static func player_path(cup: Dictionary,stages: Array) -> Array:
	var roster: Array=cup.get("roster",[])
	var slot := roster.find("you")
	var path: Array=[]
	if slot<0: return path
	for stage in range(stages.size()):
		var index := slot>>(stage+1)
		if index>=stages[stage].size(): break
		var pair: Dictionary=stages[stage][index]
		path.append(pair)
		if not str(pair.get("winner","")).is_empty() and pair["winner"]!="you": break
	return path

static func _match_key(pair: Dictionary) -> String:
	return "%d:%d"%[int(pair.get("stage",0)),int(pair.get("match_index",0))]

static func _cup_participant_profile(ui,id:String) -> Dictionary:
	if id.is_empty(): return {}
	return ui.career if id=="you" else World.profile(ui.career,id)

# Cup results archive scores and entry fees, not historical FACEIT ratings.
# Never pass an absent account or a fabricated starting Elo to the rank helper.
static func _cup_faceit_badge(ui,parent:Control,id:String) -> HBoxContainer:
	var elo:=_primary_faceit_elo(ui.career,id)
	var group:=row(parent,6)
	group.name="AimCupPlayerFaceitLevel"
	group.size_flags_horizontal=Control.SIZE_SHRINK_END
	group.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	group.alignment=BoxContainer.ALIGNMENT_CENTER
	group.custom_minimum_size.x=111
	var tip:="FACEIT · нет данных об уровне"
	if elo>=100:
		var profile:=_cup_participant_profile(ui,id)
		var archived:=profile.has("retired_day") or bool(profile.get("retired",false))
		var badge:=FaceitBadge.make(elo,ui.ui_language=="ru",40.0)
		tip=("FACEIT · последний известный рейтинг" if archived else "FACEIT · текущий рейтинг")+"\n"+badge.tooltip_text
		badge.tooltip_text=tip
		group.add_child(badge)
	var rank:=column(group,0)
	rank.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	rank.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rank.add_child(fixed_label("FACEIT",13,MUTED,65))
	var points:=fixed_label("%d ELO"%elo if elo>=100 else "—",15,WHITE if elo>=100 else MUTED,65)
	points.name="AimCupPlayerFaceitElo"
	rank.add_child(points)
	group.tooltip_text=tip
	group.mouse_filter=Control.MOUSE_FILTER_PASS
	return group

static func _cup_aim_record(career:Dictionary,id:String) -> Dictionary:
	var hub: Dictionary=career.get("aim_hub",{})
	var stats: Dictionary=hub if id=="you" else hub.get("npc_stats",{}).get(id,{})
	var played := maxi(0,int(stats.get("played",0)))
	var wins := clampi(int(stats.get("wins",0)),0,played)
	var modes: Dictionary=stats.get("mode_stats",{}) if stats.get("mode_stats",{}) is Dictionary else {}
	var mode_rows := {}
	for mode in ["RIFLE","PISTOL","AWP"]:
		var item: Dictionary=modes.get(mode,{})
		var count := maxi(0,int(item.get("played",0)))
		var won := clampi(int(item.get("wins",0)),0,count)
		mode_rows[mode]={"played":count,"wins":won,"winrate":100.0*float(won)/float(count) if count>0 else -1.0}
	return {"played":played,"wins":wins,"losses":played-wins,"winrate":100.0*float(wins)/float(played) if played>0 else -1.0,"modes":mode_rows}

static func _cup_aim_rating(ui,id:String) -> int:
	if id.is_empty(): return -1
	var profile:=_cup_participant_profile(ui,id)
	if profile.is_empty(): return -1
	# The hub already normalized this state. Do not rescan the active
	# tournament and registration for each portrait in a 64-player draw.
	var state:Dictionary=ui.career.get("aim_hub",{})
	if state.has("rating_version") and state.has("npc_delta") and state.has("elo"):
		return Aim._rating_from_state(state,profile)
	return Aim.rating(ui.career,profile)

static func _cup_player_signature(ui,id:String) -> Array:
	if id.is_empty(): return [id]
	var state:Dictionary=ui.career.get("aim_hub",{})
	var record:Dictionary=state if id=="you" else state.get("npc_stats",{}).get(id,{})
	return [id,_primary_faceit_elo(ui.career,id),_cup_aim_rating(ui,id),int(record.get("played",0)),int(record.get("wins",0))]

static func _cup_entrant_card(ui,parent:Control,id:String,seed:int) -> VBoxContainer:
	# A number denotes roster order, never a promised seed or opponent.
	var own:=id=="you"
	var card:=CupCards._cup_section(parent,Color("#33261f") if own else ALT,8,4)
	card.name="AimCupEntrant_%02d"%seed
	var main:=row(card,10)
	var position:=fixed_label("%02d"%seed,15,ORANGE if own else MUTED,25)
	position.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	main.add_child(position)
	avatar(main,ui,id,38)
	var identity:=column(main,2)
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var nick:=profile_link(ui,identity,id,name_for(ui,id),17,ORANGE if own else WHITE)
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var aim:=_cup_aim_rating(ui,id)
	var ratings:=row(identity,7)
	var aim_text:=label("AIM Elo  "+(str(aim) if aim>=0 else "—"),14,MUTED)
	aim_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	aim_text.name="AimCupAimElo"
	ratings.add_child(aim_text)
	var account:=_cup_faceit_badge(ui,main,id)
	account.name="AimCupFaceitLevel"
	var stats:=column(main,5)
	stats.size_flags_horizontal=Control.SIZE_SHRINK_END
	stats.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stats.custom_minimum_size.x=152
	var record:=_cup_aim_record(ui.career,id)
	var played:=int(record["played"])
	var wins:=int(record["wins"])
	var win_text:="%.1f%% побед"%float(record["winrate"]) if played>0 else "Нет дуэлей"
	var wr:=fixed_label(win_text,15,GREEN if played>0 and wins*2>=played else MUTED)
	wr.name="AimCupAimWinrate"
	wr.mouse_filter=Control.MOUSE_FILTER_PASS
	var tips:=PackedStringArray(["Дуэли AIM: %d побед из %d"%[wins,played]])
	for mode in ["RIFLE","PISTOL","AWP"]:
		var part:Dictionary=record["modes"][mode]
		if int(part["played"])>0: tips.append("%s  %.1f%%  (%d/%d)"%[mode,part["winrate"],part["wins"],part["played"]])
	wr.tooltip_text="\n".join(tips)
	stats.add_child(wr)
	var bar:=CupCards._cup_bar(stats,float(wins),float(played),GREEN,4)
	bar.name="AimCupWinrateBar"
	bar.tooltip_text=wr.tooltip_text
	return card

static func _cup_bracket_player(ui,parent:Control,id:String,score:String,won:bool,empty_caption:String) -> HBoxContainer:
	var own:=id=="you"
	var strip:=row(parent,6)
	strip.custom_minimum_size.y=40
	strip.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if id.is_empty():
		var waiting:=label(empty_caption,15,MUTED)
		waiting.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		waiting.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		strip.add_child(waiting)
	else:
		avatar(strip,ui,id,32)
		var identity:=column(strip,0)
		identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var name_color:=ORANGE if own else (GREEN if won else WHITE)
		var nick:=profile_link(ui,identity,id,name_for(ui,id),17,name_color)
		nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var record:=_cup_aim_record(ui.career,id)
		var aim:=_cup_aim_rating(ui,id)
		var percent:="—" if int(record["played"])==0 else "%.1f%%"%float(record["winrate"])
		var prefix:="AIM Elo" if score.is_empty() else "AIM"
		var stats:=label("%s %s · %s"%[prefix,str(aim) if aim>=0 else "—",percent],14,MUTED)
		stats.name="AimCupPlayerAimWinrate"
		stats.tooltip_text="AIM Elo: %s · победы: %s\n%d побед, %d поражений"%[str(aim) if aim>=0 else "—",percent,record["wins"],record["losses"]]
		stats.mouse_filter=Control.MOUSE_FILTER_PASS
		identity.add_child(stats)
		_cup_faceit_badge(ui,strip,id)
	if not score.is_empty():
		var result:=fixed_label(score,20,GREEN if won else (MUTED if score=="—" else WHITE),32)
		result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if score!="—":
			result.add_theme_stylebox_override("normal",CupCards._cup_skin(Color(GREEN,.12) if won else Color(BG,.42),2,3,6))
		strip.add_child(result)
	return strip

static func _pair_signature(pair: Dictionary,cup: Dictionary) -> Array:
	var scores: Array=[]
	for map_result in pair.get("maps",[]):
		scores.append([int(map_result.get("our_score",0)),int(map_result.get("enemy_score",0))])
	var projected: Array=cup.get("projected",[])
	return [pair.get("a",""),pair.get("b",""),pair.get("winner",""),pair.get("score",""),bool(pair.get("bye",false)),bool(pair.get("forfeit",false)),int(pair.get("best_of",1)),scores,pair.get("a","") in projected,pair.get("b","") in projected,int(pair.get("stage",-1))==int(cup.get("stage",-2)) and cup.get("status","")=="ACTIVE",bool(cup.get("display_live",false)) and int(pair.get("stage",-1))==int(cup.get("stage",-2)) and (pair.get("a","")=="you" or pair.get("b","")=="you")]

static func _bracket_items(cup:Dictionary,stages:Array,selection:int) -> Array:
	if selection==stages.size()+1: return player_path(cup,stages)
	if selection>0:
		var pairs: Array=stages[selection-1].duplicate()
		pairs.sort_custom(func(a:Dictionary,b:Dictionary) -> bool:
			var own_a: bool=a.get("a","")=="you" or a.get("b","")=="you"
			var own_b: bool=b.get("a","")=="you" or b.get("b","")=="you"
			return own_a if own_a!=own_b else int(a["match_index"])<int(b["match_index"]))
		return pairs
	var all: Array=[]
	for stage in stages: all.append_array(stage)
	return all

# Fit the bracket scroll to the actual tab viewport, not a percentage of
# the whole window. The bracket frame survives live refresh/reparenting.
class CupScrollBudget extends Node:
	var target: ScrollContainer
	var outer: ScrollContainer
	var pending: bool=false
	func _ready() -> void:
		target.item_rect_changed.connect(schedule)
		target.visibility_changed.connect(schedule)
		schedule()
	func bind(view: ScrollContainer) -> void:
		if outer!=view:
			if is_instance_valid(outer) and outer.resized.is_connected(schedule):
				outer.resized.disconnect(schedule)
			outer=view
			if is_instance_valid(outer): outer.resized.connect(schedule)
		schedule()
	func schedule() -> void:
		if pending or not is_inside_tree(): return
		pending=true
		fit.call_deferred()
	func fit() -> void:
		pending=false
		if not is_instance_valid(target) or not is_instance_valid(outer): return
		if not target.is_visible_in_tree() or not outer.is_ancestor_of(target): return
		var top:=target.get_global_rect().position.y-outer.get_global_rect().position.y+float(outer.scroll_vertical)
		var bar:=outer.get_h_scroll_bar()
		var reserve:=bar.size.y if bar.visible else 0.0
		var available:=maxf(168.0,floorf(outer.size.y-top-reserve-12.0))
		if absf(target.custom_minimum_size.y-available)>0.5: target.custom_minimum_size.y=available

static func _bind_cup_scroll_budget(bracket: Control,scroll: ScrollContainer) -> void:
	var ancestor: Node=bracket.get_parent()
	while is_instance_valid(ancestor) and not ancestor is ScrollContainer:
		ancestor=ancestor.get_parent()
	if not ancestor is ScrollContainer: return
	var budget:=scroll.get_node_or_null("AimCupScrollBudget") as CupScrollBudget
	if not is_instance_valid(budget):
		budget=CupScrollBudget.new()
		budget.name="AimCupScrollBudget"
		budget.target=scroll
		scroll.add_child(budget)
	budget.bind(ancestor as ScrollContainer)
