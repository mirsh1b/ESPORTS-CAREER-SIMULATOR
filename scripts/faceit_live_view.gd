extends MarginContainer
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
## Presentation-only LIVE center. All entries are supplied by the controller.
signal match_requested(id: String)
signal round_requested(number: int)
signal profile_requested(id: String)
signal favorite_requested(id: String)
signal follow_requested(enabled: bool)
const BG := Color("#101112")
const PANEL := Color("#191b1e")
const LINE := Color("#303238")
const INK := Color("#f0f1f3")
const MUTED := Color("#969ba5")
const ORANGE := Color("#ff5500")
const T := Color("#ffab60")
const CT := Color("#63b9ef")
const GREEN := Color("#72d5a0")
const RED := Color("#ef858b")
var games: Array = []
var chosen := ""
var selected_round := 0
var tab := 0
var filter := 0
var map_filter := ""
var elo_filter := 0
var following := true
var demo := false
# Production uses the controller's filtered page and pinned selection.
var external := false
var external_total := 0
var external_live := 0
var external_selected: Dictionary={}
var external_pin := false
var external_busy := false
var callbacks: Dictionary={}
var round_builder: Callable
var graph_builder: Callable
var roster_builder: Callable
var contacts_builder: Callable
var chat_builder: Callable
var notice_builder: Callable
var _narrow := false
var _layout_width := 0.0
var layout_source: Control
var _layout_band := -1
var _card_columns := 4
var page := 0
var favorite_ids: Dictionary = {}
var list_box: VBoxContainer
var detail_box: VBoxContainer
var toolbar: HFlowContainer
var status_label: Label
var _textures: Dictionary = {}
var _wide := false

func skin(fill: Color, edge: Color=LINE, pad: int=0, radius: int=5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=fill; s.border_color=edge; s.set_border_width_all(1)
	s.set_corner_radius_all(radius); s.set_content_margin_all(pad)
	s.set_meta("lobby_surface",true)
	return s

func label(text: String, px: int=14, tint: Color=INK, bold: bool=false) -> Label:
	var l := Label.new(); l.text=text; l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",px); l.add_theme_color_override("font_color",tint)
	if bold:
		var f := FontVariation.new(); f.base_font=l.get_theme_font("font"); f.variation_embolden=0.45
		l.add_theme_font_override("font",f)
	return l

func column(parent: Control, gap: int=8) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation",gap)
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(v); return v

func row(parent: Control, gap: int=8) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation",gap)
	parent.add_child(h); return h

func panel(parent: Control, pad: int=12, fill: Color=PANEL, edge: Color=LINE) -> VBoxContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel",skin(fill,edge,pad))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(p)
	return column(p,8)

func button(parent: Control, caption: String, cb: Callable, active: bool=false, tint: Color=ORANGE) -> Button:
	var b := Button.new(); b.text=caption; b.custom_minimum_size.y=34
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",13)
	var fill := Color("#202226").lerp(tint,0.17) if active else Color("#202226")
	b.add_theme_stylebox_override("normal",skin(fill,tint if active else LINE,7))
	b.add_theme_stylebox_override("hover",skin(fill.lightened(0.13),tint,7))
	b.add_theme_stylebox_override("pressed",skin(fill.darkened(0.12),tint,7))
	b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,tint,7))
	b.add_theme_stylebox_override("disabled",skin(BG,LINE,7))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,tint if active else INK)
	b.add_theme_color_override("font_disabled_color",Color("#737780"))
	b.pressed.connect(cb); parent.add_child(b); return b

func texture(path: String) -> Texture2D:
	if path.is_empty(): return null
	if _textures.has(path): return _textures[path]
	var result: Texture2D
	if ResourceLoader.exists(path,"Texture2D"): result=load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var image := Image.new()
		var code := image.load_svg_from_string(FileAccess.get_file_as_string(path)) if path.ends_with(".svg") else image.load(path)
		if code==OK and not image.is_empty(): result=ImageTexture.create_from_image(image)
	_textures[path]=result; return result

func photo(parent: Control, path: Variant, dimensions: Vector2, fallback: String, tint: Color=MUTED) -> void:
	var frame := PanelContainer.new(); frame.custom_minimum_size=dimensions
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN; frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel",skin(BG,LINE,0)); parent.add_child(frame)
	var tex: Texture2D=path if path is Texture2D else texture(str(path) if path!=null else "")
	if tex!=null:
		var image := TextureRect.new(); image.texture=tex; image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.clip_contents=true; frame.add_child(image)
	else:
		var l := label(fallback,12,tint,true); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; frame.add_child(l)

func map_path(name: String) -> String:
	return "res://assets/maps/"+name.to_lower()+str({"INFERNO":".png","NUKE":".jpg"}.get(name,".webp"))

func _ready() -> void:
	for edge in ["left","right","top","bottom"]: add_theme_constant_override("margin_"+edge,14)
	var root := column(self,10)
	var header := panel(root,12,Color("#191b1e"))
	var top := row(header,12)
	var title := column(top,2); title.add_child(label("FACEIT  /  ТРАНСЛЯЦИИ",12,ORANGE,true))
	title.add_child(label("LIVE / Матч-центр",28,INK,true))
	var status := panel(top,8,Color("#14271f"),Color("#31513e"))
	status.get_parent().size_flags_horizontal=Control.SIZE_SHRINK_END
	status.get_parent().size_flags_vertical=Control.SIZE_SHRINK_CENTER
	status_label=label("",13,GREEN,true); status_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; status.add_child(status_label)
	toolbar=HFlowContainer.new(); toolbar.add_theme_constant_override("h_separation",6); toolbar.add_theme_constant_override("v_separation",5); header.add_child(toolbar)
	var body: VBoxContainer
	if external:
		body=column(root,10)
	else:
		var sc := ScrollContainer.new()
		sc.size_flags_vertical=Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(sc)
		body=column(sc,10)
	list_box=column(body,7); detail_box=column(body,8)
	_update_layout()
	if is_instance_valid(layout_source): layout_source.resized.connect(_update_layout)
	else: resized.connect(_update_layout)
	_rebuild()

func _update_layout() -> void:
	var width := layout_source.size.x-30.0 if is_instance_valid(layout_source) else size.x
	if width<100.0: width=1280.0
	_layout_width=width
	_wide=width>=1500.0
	_narrow=width<940.0
	_card_columns=4 if width>=1080.0 else (2 if width>=540.0 else 1)
	var band := _card_columns*100+int(_wide)*10+int(_narrow)*2+int(width<710.0)
	if band!=_layout_band:
		var old := _layout_band
		_layout_band=band
		if old>=0: _rebuild.call_deferred()

func set_data(entries: Array, selected: String="") -> void:
	games=entries; chosen=selected
	if chosen.is_empty() and not games.is_empty(): chosen=str(games[0].get("id",""))
	selected_round=0; page=0
	if is_node_ready(): _rebuild()

func invoke(key: String,value: Variant=null) -> void:
	var cb: Callable=callbacks.get(key,Callable())
	if cb.is_valid():
		if value==null: cb.call_deferred()
		else: cb.call_deferred(value)

func change_filter(i: int) -> void:
	if external: invoke("filter",i)
	else:
		filter=i; page=0; chosen=""; _rebuild()

func change_page(i: int) -> void:
	if external: invoke("page",i)
	else:
		page=i; chosen=""; _rebuild()

func choose_round(n: int) -> void:
	if external: invoke("round",n)
	else:
		selected_round=n
		if n>0: tab=1
		round_requested.emit(n); _rebuild.call_deferred()

func change_tab(i: int) -> void:
	if tab==i: return
	tab=i
	if external:
		var cb: Callable=callbacks.get("tab",Callable())
		if cb.is_valid(): cb.call(i)
		rebuild_detail.call_deferred()
	else: _rebuild.call_deferred()

func clear(parent: Control) -> void:
	for child in parent.get_children(): parent.remove_child(child); child.queue_free()

func matches_filter(g: Dictionary) -> bool:
	if filter==1 and not bool(g.get("friends",false)): return false
	if filter==2 and not bool(g.get("pro",false)): return false
	if filter==3 and int(g.get("elo",0))<3000: return false
	if filter==4 and not bool(g.get("favorite",false)):
		var found := false
		for p in g.get("players_a",[])+g.get("players_b",[]):
			if favorite_ids.has(str(p.get("id",""))): found=true; break
		if not found: return false
	if filter==5 and not bool(g.get("finished",false)): return false
	if filter!=5 and bool(g.get("finished",false)): return false
	return (map_filter.is_empty() or map_filter==g.get("map")) and int(g.get("elo",0))>=elo_filter

func _rebuild() -> void:
	if not is_instance_valid(toolbar) or not is_inside_tree() or is_queued_for_deletion(): return
	clear(toolbar); clear(list_box); clear(detail_box)
	var live := 0
	for g in games:
		if not bool(g.get("finished",false)): live+=1
	status_label.text="●  В эфире: %d"%(external_live if external else live)
	for i in range(6):
		var f := button(toolbar,["Все","Друзья","PRO","Топ ELO","Избранные","Завершённые"][i],change_filter.bind(i),filter==i)
		f.name="LiveFilter"+["ALL","FRIENDS","PROFESSIONALS","TOPELO","FOLLOWING","RECENT"][i]
	var maps := OptionButton.new(); maps.name="LiveMapFilter"; maps.add_item("Все карты"); for_map(maps); toolbar.add_child(maps)
	maps.select(maxi(0,["","ANCIENT","MIRAGE","INFERNO","NUKE","ANUBIS"].find(map_filter)))
	maps.item_selected.connect(func(i: int):
		var value: String=["","ANCIENT","MIRAGE","INFERNO","NUKE","ANUBIS"][i]
		if external: invoke("map",value if not value.is_empty() else "ALL")
		else:
			map_filter=value; page=0; chosen=""; _rebuild()
	)
	var elo := OptionButton.new(); elo.name="LiveEloFilter"
	var ranges: Array=[0,250,500] if external else [0,2000,3000]
	for s in (["Любой ELO","Мой ELO ±250","Мой ELO ±500"] if external else ["Любой ELO","2000+","3000+"]): elo.add_item(s)
	elo.select(maxi(0,ranges.find(elo_filter))); toolbar.add_child(elo)
	elo.item_selected.connect(func(i: int):
		if external: invoke("elo",ranges[i])
		else:
			elo_filter=ranges[i]; page=0; chosen=""; _rebuild()
	)
	var reset := button(toolbar,"Сбросить",func():
		if external: invoke("reset")
		else:
			filter=0; map_filter=""; elo_filter=0; page=0; chosen=""; _rebuild()
	)
	reset.name="LiveResetFilters"
	reset.disabled=external and filter==0 and map_filter.is_empty() and elo_filter==0 and not external_pin
	for option in [maps,elo]:
		option.custom_minimum_size.y=34
		option.add_theme_font_size_override("font_size",13)
		option.add_theme_stylebox_override("normal",skin(Color("#202226"),LINE,7))
		option.add_theme_stylebox_override("hover",skin(Color("#2a2a2a"),ORANGE,7))
	var visible: Array=games if external else games.filter(matches_filter)
	var total := external_total if external else visible.size()
	var heading := row(list_box); var h := label("МАТЧИ   /   %d"%total,14,MUTED,true); h.name="LiveResultsCount"; h.size_flags_horizontal=Control.SIZE_EXPAND_FILL; heading.add_child(h)
	var pages := maxi(1,ceili(total/4.0)); page=clampi(page,0,pages-1)
	var prev := button(heading,"‹",change_page.bind(page-1)); prev.name="LivePrevPage"; prev.disabled=page==0
	heading.add_child(label("%d / %d"%[page+1,pages],13,MUTED)); var next := button(heading,"›",change_page.bind(page+1)); next.name="LiveNextPage"; next.disabled=page+1>=pages
	var selected: Dictionary=external_selected if external else {}
	if not external and not visible.is_empty():
		for g in visible:
			if str(g.get("id"))==chosen: selected=g; break
		if selected.is_empty(): selected=visible[page*4]; chosen=str(selected["id"]); selected_round=0
	var cards := GridContainer.new(); cards.name="LiveMatchStrip"; cards.columns=_card_columns; cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL; cards.add_theme_constant_override("h_separation",8); cards.add_theme_constant_override("v_separation",8); list_box.add_child(cards)
	for g in (visible if external else visible.slice(page*4,(page+1)*4)): match_card(cards,g)
	detail_box.name="LiveMatchDetail"
	_render_detail(selected)

func rebuild_detail() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(detail_box): return
	clear(detail_box)
	_render_detail(external_selected)

func _render_detail(selected: Dictionary) -> void:
	if selected.is_empty():
		var empty := panel(detail_box,24)
		empty.add_child(label("Матч недоступен" if external_pin else "Нет матчей по выбранным фильтрам",20,MUTED,true))
		var hint := label("Измени фильтры или продолжи игровое время.",13,MUTED)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; empty.add_child(hint)
		return
	if bool(selected.get("waiting",false)):
		panel(detail_box,20).add_child(label("Восстанавливаем историю матча…",16,MUTED,true))
		return
	show_match(selected)

func for_map(o: OptionButton) -> void:
	for m in ["ANCIENT","MIRAGE","INFERNO","NUKE","ANUBIS"]: o.add_item(m)

func match_card(parent: Control,g: Dictionary) -> void:
	var id := str(g["id"]); var active := id==chosen
	var b := button(parent,"",func():
		if external: invoke("match",id)
		else:
			chosen=id; selected_round=0; match_requested.emit(id); _rebuild()
	,active)
	b.name="FaceitWatch_"+id
	b.disabled=external and external_busy
	b.custom_minimum_size=Vector2(236,106); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.clip_contents=true
	if active:
		var active_skin := skin(Color("#302117"),ORANGE,7)
		active_skin.border_width_bottom=3
		b.add_theme_stylebox_override("normal",active_skin)
	var inner := HBoxContainer.new(); inner.mouse_filter=Control.MOUSE_FILTER_IGNORE; inner.add_theme_constant_override("separation",9); b.add_child(inner)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); inner.offset_left=7; inner.offset_right=-7; inner.offset_top=7; inner.offset_bottom=-7
	photo(inner,g.get("map_texture",map_path(str(g["map"]))),Vector2(58,82),str(g["map"]).left(3),ORANGE)
	var v := column(inner,3); v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var tag := label("",11,ORANGE,true); tag.name="LiveCardStatus"; v.add_child(tag)
	var matchup := row(v,5)
	var names := column(matchup,0)
	for side in range(2):
		var nick := label(str(g["a"] if side==0 else g["b"]),13,side_color(g,side),true)
		nick.name="LiveCardTeam%d"%side; nick.clip_text=true; nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; names.add_child(nick)
	var score := label("%s : %s"%[g["sa"],g["sb"]],19,INK,true)
	score.name="LiveCardScore"; score.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; matchup.add_child(score)
	var meta := label("",11,MUTED); meta.name="LiveCardMeta"
	meta.clip_text=true; meta.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(meta)
	ignore_tree(inner)
	update_card(b,g)

# Keep the actual clickable controls and images alive as rounds advance.
func update_card(b: Button,g: Dictionary) -> void:
	var tag := b.find_child("LiveCardStatus",true,false) as Label
	var score := b.find_child("LiveCardScore",true,false) as Label
	var meta := b.find_child("LiveCardMeta",true,false) as Label
	if tag==null or score==null or meta==null: return
	var final := bool(g.get("finished",false))
	var waiting := bool(g.get("waiting",false))
	tag.text=("ЗАГРУЗКА" if waiting else ("ИТОГ" if final else "● LIVE"))+"  ·  "+str(g["map"])
	tag.add_theme_color_override("font_color",MUTED if waiting or final else ORANGE)
	score.text="%s : %s"%[g["sa"],g["sb"]]
	meta.text="%d ELO · %s р."%[int(g["elo"]),str(g.get("round_count",g.get("rounds",[]).size()))]
	var date := str(g.get("compact_date",""))
	if not date.is_empty(): meta.text+=" · "+date
	for side in range(2):
		var nick := b.find_child("LiveCardTeam%d"%side,true,false) as Label
		if nick!=null: nick.add_theme_color_override("font_color",side_color(g,side))
	b.tooltip_text="%s · %s / %s\n%s\n%s"%[str(g["map"]),str(g["a"]),str(g["b"]),score.text,str(g.get("date",""))]
	b.set_meta("live_card_revision",g.get("revision",[]))

func ignore_tree(c: Control) -> void:
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in c.get_children():
		if child is Control: ignore_tree(child)

func show_match(g: Dictionary) -> void:
	var rounds: Array=g.get("rounds",[])
	var hero := panel(detail_box,12,Color("#161719"))
	var info := row(hero,8)
	photo(info,g.get("map_texture",map_path(str(g["map"]))),Vector2(54,30),str(g["map"]).left(3),ORANGE)
	var meta := label(("ЗАВЕРШЁН" if g.get("finished",false) else "● LIVE")+"   /   "+str(g["map"])+"   ·   "+str(g.get("format","BO1 · MR15")),13,ORANGE,true); meta.size_flags_horizontal=Control.SIZE_EXPAND_FILL; meta.clip_text=true; meta.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; info.add_child(meta)
	var follow_button := button(info,"Авто: "+("вкл." if following else "выкл."),func():
		if external: choose_round(rounds.size() if following else 0)
		else:
			following=not following; follow_requested.emit(following); _rebuild()
	,following)
	follow_button.disabled=rounds.is_empty()
	follow_button.tooltip_text="Закрепить последний сыгранный раунд или вернуться к текущему"
	var sides: BoxContainer=column(hero,8) if _layout_width<710 else row(hero,12)
	team(sides,g,0); var score := column(sides,0); score.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var score_row := row(score,6)
	score_row.name="LiveScoreValue"
	score_row.add_child(label(str(g["sa"]),43,side_color(g,0),true)); score_row.add_child(label(":",43,INK,true)); score_row.add_child(label(str(g["sb"]),43,side_color(g,1),true))
	var sub := label("%d раундов"%rounds.size(),12,MUTED); sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; score.add_child(sub)
	if bool(g.get("finished",false)):
		var final := label("ИТОГ МАТЧА",11,GREEN,true); final.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; score.add_child(final)
	team(sides,g,1)
	if notice_builder.is_valid(): notice_builder.call(hero)
	var round_head := row(hero); var rlabel := label("ИСТОРИЯ РАУНДОВ",12,MUTED,true); rlabel.size_flags_horizontal=Control.SIZE_EXPAND_FILL; round_head.add_child(rlabel)
	var mode := label(("Матч завершён" if bool(g.get("finished",false)) else "Автообновление") if following else "Раунд %d · архив"%selected_round,11,GREEN if following else ORANGE,true); mode.name="LiveRoundMode"; round_head.add_child(mode)
	var latest := button(round_head,"К последнему",choose_round.bind(0)); latest.name="LiveInspectLatest"; latest.disabled=external and following
	var timeline := HFlowContainer.new(); timeline.name="LiveRoundTimeline"; timeline.add_theme_constant_override("h_separation",4); timeline.add_theme_constant_override("v_separation",4); hero.add_child(timeline)
	for r in rounds:
		var n := int(r["number"]); var c := CT if bool(r.get("winner_ct",side_name(g,int(r["winner"]))=="CT")) else T
		var picked := n==(int(rounds.back()["number"]) if selected_round==0 else selected_round)
		var rb := button(timeline,str(n),choose_round.bind(n),picked,c); rb.name="LiveInspectRound_%d"%n; rb.custom_minimum_size=Vector2(30,30)
		var tile := skin(Color("#17191b").lerp(c,0.28 if picked else 0.13),INK if picked else c.darkened(0.42),5)
		tile.border_width_bottom=3 if picked else 2
		rb.add_theme_stylebox_override("normal",tile); rb.add_theme_color_override("font_color",c)
		rb.tooltip_text="Раунд %d · %s · %s:%s"%[n,g["a"] if int(r["winner"])==0 else g["b"],r["our_score"],r["enemy_score"]]
	if rounds.is_empty(): timeline.add_child(label("Первый раунд ещё не сыгран",12,MUTED))
	var tabs := HFlowContainer.new(); tabs.add_theme_constant_override("h_separation",5); detail_box.add_child(tabs)
	for i in range(4):
		var section := button(tabs,["Составы","Разбор раунда","Игроки","График"][i],change_tab.bind(i),i==tab)
		section.name="LiveDetailTab%d"%i
		if i==tab:
			var selected_skin := skin(Color("#25201c"),ORANGE,8); selected_skin.border_width_bottom=3
			section.add_theme_stylebox_override("normal",selected_skin)
	if tab==1 and round_builder.is_valid():
		round_builder.call(detail_box)
	elif tab==1:
		var picked := selected_round if selected_round>0 else rounds.size()
		var p := panel(detail_box,16); p.add_child(label("РАУНД %d"%picked,20,INK,true))
		if picked>0 and picked<=rounds.size():
			var r: Dictionary=rounds[picked-1]; p.add_child(label("Победитель: "+str(g["a"] if int(r["winner"])==0 else g["b"]),17,T if int(r["winner"])==0 else CT,true)); p.add_child(label("Счёт после раунда: %s : %s"%[r["our_score"],r["enemy_score"]],15,MUTED))
		else: p.add_child(label("Нет данных раунда",14,MUTED))
	elif tab==3:
		if graph_builder.is_valid(): graph_builder.call(detail_box)
		else: chart(detail_box,rounds,g)
	elif tab==2 and contacts_builder.is_valid():
		contacts_builder.call(detail_box)
	elif tab==2:
		var all := panel(detail_box,12); all.add_child(label("ИГРОКИ · СТАТИСТИКА МАТЧА",15,INK,true))
		var combined: Array=g.get("players_a",[])+g.get("players_b",[])
		combined.sort_custom(func(a: Dictionary,b: Dictionary): return float(a["rating"])>float(b["rating"]))
		for p in combined:
			var line := row(all,12); var profile := button(line,str(p["name"]),func(): profile_requested.emit(str(p["id"]))); profile.size_flags_horizontal=Control.SIZE_EXPAND_FILL; profile.alignment=HORIZONTAL_ALIGNMENT_LEFT
			stat(line,str(p["role"]),86,MUTED); stat(line,str(p["elo"]),58); stat(line,str(p["kda"]),80); stat(line,"%.2f"%float(p["rating"]),55,GREEN if float(p["rating"])>=1.0 else RED,true)
		if combined.is_empty(): all.add_child(label("Нет данных игроков",14,MUTED))
	else:
		var boards: BoxContainer=column(detail_box,8) if _narrow else row(detail_box,10)
		for side in range(2):
			if roster_builder.is_valid(): roster_builder.call(boards,side)
			else: roster(boards,g,side)
		if tab==0:
			if graph_builder.is_valid(): graph_builder.call(boards if _wide else detail_box)
			elif _wide: chart(boards,rounds,g,true)
			else: chart(detail_box,rounds,g)
	if chat_builder.is_valid(): chat_builder.call(detail_box)
	else:
		var chat := panel(detail_box,12); chat.add_child(label("ЧАТ МАТЧА   /   Только чтение",14,MUTED,true))
		for msg in g.get("chat",[]): chat.add_child(label(str(msg),14,INK))
		if g.get("chat",[]).is_empty(): chat.add_child(label("Публичных сообщений пока нет",13,MUTED))

func side_name(g: Dictionary,side: int) -> String:
	return "CT" if bool(g.get("a_ct",false))==(side==0) else "T"

func side_color(g: Dictionary,side: int) -> Color:
	return CT if side_name(g,side)=="CT" else T

func team(parent: Control,g: Dictionary,side: int) -> void:
	var tint := side_color(g,side)
	var v := panel(parent,12,Color("#191b1e").lerp(tint,0.07),tint.darkened(0.6))
	var h := row(v,12)
	var players: Array=g.get("players_a" if side==0 else "players_b",[])
	var leader: Dictionary=g.get("leader_a" if side==0 else "leader_b",players[0] if not players.is_empty() else {})
	var team_title := str(g["a"] if side==0 else g["b"])
	if side==0: photo(h,leader.get("avatar",""),Vector2(54 if _narrow else 70,54 if _narrow else 70),team_title.left(2).to_upper(),tint)
	var identity := column(h,4)
	var flag := label(side_name(g,side)+"  /  КОМАНДА "+str(side+1),12,tint,true)
	var n := label("team_"+team_title,21,INK,true); n.clip_text=true; n.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var avg := label("Средний ELO  ·  %d"%int(g.get("ea" if side==0 else "eb",0)),13,MUTED)
	avg.clip_text=true; avg.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if bool(g.get("finished",false)):
		var own := int(g["sa"] if side==0 else g["sb"])
		var other := int(g["sb"] if side==0 else g["sa"])
		flag.text+="  ·  "+("ПОБЕДА" if own>other else ("ПОРАЖЕНИЕ" if own<other else "НИЧЬЯ"))
		flag.add_theme_color_override("font_color",GREEN if own>other else (RED if own<other else MUTED))
	for l in [flag,n,avg]:
		if side==1: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		identity.add_child(l)
	if side==1: photo(h,leader.get("avatar",""),Vector2(54 if _narrow else 70,54 if _narrow else 70),team_title.left(2).to_upper(),tint)

func stat(parent: Control,value: String,w: int,tint: Color=INK,strong: bool=false) -> void:
	var l := label(value,13,tint,strong); l.custom_minimum_size.x=w; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; parent.add_child(l)

func roster(parent: Control,g: Dictionary,side: int) -> void:
	var tint := side_color(g,side)
	var v := panel(parent,8); v.add_theme_constant_override("separation",4); v.add_child(label(str(g["a"] if side==0 else g["b"])+"   /   "+side_name(g,side),17,tint,true))
	var header := row(v,6); var name := label("ИГРОК / РОЛЬ",11,MUTED,true); name.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(name)
	for spec in [["ELO",42],["K/D/A",64],["ADR",36],["RTG",40],["★",30]]: stat(header,spec[0],spec[1],MUTED,true)
	var players: Array=g.get("players_a" if side==0 else "players_b",[])
	if players.is_empty(): v.add_child(label("Нет данных состава",14,MUTED))
	for i in range(players.size()):
		var p: Dictionary=players[i]; var band := panel(v,3,Color("#202226") if i%2==0 else Color("#191b1e"),Color("#292b2e")); var r := row(band,6)
		photo(r,"res://assets/faceit/levels/%d.svg"%int(p["level"]),Vector2(26,26),str(p["level"]),tint)
		photo(r,str(p.get("avatar","")),Vector2(28,28),str(p["name"]).left(1),MUTED)
		var identity := column(r,0); var nick := button(identity,str(p["name"]),func(): profile_requested.emit(str(p["id"]))); nick.flat=true; nick.alignment=HORIZONTAL_ALIGNMENT_LEFT; nick.custom_minimum_size.y=21; nick.clip_text=true
		identity.add_child(label(str(p["role"])+" · "+str(p["age"])+" лет",11,MUTED))
		stat(r,str(p["elo"]),42); stat(r,str(p["kda"]),64); stat(r,str(p["adr"]),36,MUTED); stat(r,"%.2f"%float(p["rating"]),40,GREEN if float(p["rating"])>=1.0 else RED,true)
		var id := str(p["id"]); var toggle := func():
			if favorite_ids.has(id): favorite_ids.erase(id)
			else: favorite_ids[id]=true
			favorite_requested.emit(id)
			_rebuild()
		var fav := button(r,"★" if favorite_ids.has(id) else "☆",toggle,favorite_ids.has(id)); fav.custom_minimum_size=Vector2(30,26); fav.tooltip_text="Избранный игрок"

class ScorePlot extends Control:
	var rounds: Array=[]
	signal round_clicked(number: int)
	var colors: Array[Color]=[Color("#ffab60"),Color("#63b9ef")]
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and not rounds.is_empty():
			var index := clampi(roundi((event.position.x-34)/maxf(1,size.x-48)*rounds.size())-1,0,rounds.size()-1)
			round_clicked.emit(int(rounds[index]["number"]))
			accept_event()
	func _draw() -> void:
		var area:=Rect2(42,16,maxf(1,size.x-56),maxf(1,size.y-45)); var font:=get_theme_default_font(); var upper:=16.0
		for r in rounds: upper=maxf(upper,maxf(float(r["our_score"]),float(r["enemy_score"])))
		for i in range(5):
			var y:=area.end.y-area.size.y*i/4.0; draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Color("#303238")); draw_string(font,Vector2(0,y+4),str(roundi(upper*i/4.0)),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#969ba5"))
		for side in range(2):
			var points:=PackedVector2Array([Vector2(area.position.x,area.end.y)])
			for i in range(rounds.size()): points.append(Vector2(area.position.x+area.size.x*(i+1)/maxi(1,rounds.size()),area.end.y-area.size.y*float(rounds[i]["our_score" if side==0 else "enemy_score"])/upper))
			if points.size()>1:
				draw_polyline(points,colors[side],2.5,true)
				draw_circle(points[-1],4,colors[side],true,-1,true)
		if not rounds.is_empty():
			draw_string(font,Vector2(area.position.x,area.end.y+22),"R1",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#969ba5"))
			draw_string(font,Vector2(area.end.x-40,area.end.y+22),"R%d"%rounds.size(),HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#969ba5"))

func chart(parent: Control,rounds: Array,g: Dictionary,side_panel: bool=false) -> void:
	var v := panel(parent,12);
	if side_panel:
		v.get_parent().custom_minimum_size.x=295
		v.get_parent().size_flags_stretch_ratio=0.65
	var h := row(v); var title := label("ГРАФИК СЧЁТА",14,INK,true); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; h.add_child(title); h.add_child(label(str(g["a"]),12,side_color(g,0),true)); h.add_child(label(str(g["b"]),12,side_color(g,1),true))
	var plot := ScorePlot.new(); plot.rounds=rounds; plot.colors=[side_color(g,0),side_color(g,1)]; plot.custom_minimum_size.y=126; plot.size_flags_vertical=Control.SIZE_EXPAND_FILL; plot.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; v.add_child(plot)
	plot.round_clicked.connect(func(n: int): selected_round=n; round_requested.emit(n); tab=1; _rebuild.call_deferred())
