extends "res://scripts/cybershoke_ui/kit.gd"

# Tree paints a cell style above the podium/own-row background and below the
# club logo. Keep the native status string for accessibility and tooltips.
class SeasonStatus extends StyleBox:
	var prefix := TextLine.new()
	var plan := TextLine.new()
	var career_ink: Color
	var plan_ink: Color
	var inset: float
	var prefix_width: float
	var plan_width: float

	func _draw(canvas: RID,rect: Rect2) -> void:
		var available := rect.size.x-inset
		if available<=0: return
		# Keep the plan visible when the status column is narrow.
		plan.width=minf(available,plan_width)
		prefix.width=minf(maxf(0,available-plan.width),prefix_width)
		var padding := Vector2(available-prefix.width-plan.width,rect.size.y-plan.get_size().y)*0.5
		var pos := rect.position+Vector2(inset,0)+padding.floor()
		if prefix.width>0: prefix.draw(canvas,pos,career_ink)
		plan.draw(canvas,pos+Vector2(prefix.width,0),plan_ink)

static func _points_hint(version: int) -> String:
	if version<2: return "Сезон завершён по старым правилам."
	if version==2: return "Результат относительно ожидаемой эффективности оружия против реальных соперников с поправкой на стабильность."
	return "\n".join([
		"Убийства · 50% — до 1 000 очков. Лидер по фрагам получает максимум,",
		"остальные — пропорционально числу убийств.",
		"K/D · 35% — до 700 очков за долю побед в дуэлях, K / (K + D).",
		"Сила соперников · 10% — до 200 очков с учётом оружия.",
		"Стабильность · 5% — до 100 очков за ровные результаты.",
		"Нужно хотя бы три дня с 50 и более контактами в каждом."
	])

static func _season_status(item: TreeItem,col: int) -> void:
	var status := item.get_text(col).split(" · ",true,1)
	if status.size()!=2:
		item.set_custom_color(col,display_status_color(status[0]))
		return
	var tree := item.get_tree()
	var font := tree.get_theme_font("font")
	var size := tree.get_theme_font_size("font_size")
	var skin := SeasonStatus.new()
	skin.prefix.add_string(status[0]+" · ",font,size)
	skin.prefix.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	skin.plan.add_string(status[1],font,size)
	skin.prefix_width=skin.prefix.get_line_width()
	skin.plan_width=skin.plan.get_line_width()
	skin.career_ink=career_status_color(status[0])
	skin.plan_ink=membership_color(status[1])
	skin.inset=tree.get_theme_constant("h_separation")
	var logo := item.get_icon(col)
	if logo!=null:
		skin.inset+=mini(logo.get_width(),item.get_icon_max_width(col))+tree.get_theme_constant("icon_h_separation")
	item.set_custom_stylebox(col,skin)
	item.set_custom_color(col,Color.TRANSPARENT)

static func _build_season(ui,root: Control,s: Dictionary) -> void:
	var day := int(ui.career.get("day",1))
	var first := Dates.month_bounds(day).x
	var width: float = UISizes.workspace_size(ui).x
	var banner := studio_panel(root,PANEL,EDGE,11)
	var banner_row := studio_layout(ui,banner)
	Studio.title(banner_row,"Сезонная лига","Рейтинг обновляется по ходу месяца. Выбери сезон, чтобы посмотреть архив и выплаты.")
	var banner_period := stack(banner_row,1)
	banner_period.size_flags_horizontal=Control.SIZE_FILL
	banner_period.custom_minimum_size.x=220
	var banner_period_caption := Studio.copy(banner_period,"ТЕКУЩИЙ СЕЗОН",14,MUTED,true)
	var banner_period_title := Studio.copy(banner_period,Dates.month_title(day,ui.ui_language),21,GREEN,true)
	var layout := studio_layout(ui,root)
	var side_width := 396 if width>=1640 else 310
	var side := studio_side(layout,side_width)
	var table_width := width-30.0-(side_width+9.0 if layout is HBoxContainer else 0.0)
	Studio.copy(side,"Мой сезон",22,WHITE,true)
	var filters := stack(side,8)
	var card := studio_panel(layout)
	var catalogue := row(card,9)
	Studio.copy(catalogue,"Рейтинг игроков",20,WHITE,true)
	var picker := studio_picker(OptionButton.new())
	picker.name="DMSeasonPicker"
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(picker)
	var award_book := CareerDM.award_state(s,day)
	var archive: Dictionary=award_book["archive"]
	var months: Array = s.get("career_seasons",{}).keys()
	for key in archive:
		if not key in months: months.append(key)
	if not str(first) in months: months.append(str(first))
	months.sort_custom(func(a,b): return int(a)>int(b))
	for key in months:
		picker.add_item(Dates.month_title(int(key),ui.ui_language))
		picker.set_item_metadata(picker.item_count-1,int(key))
	var legacy_months: Array=s.get("legacy_career_seasons",{}).keys()
	legacy_months.sort_custom(func(a,b): return int(a)>int(b))
	for key in legacy_months:
		picker.add_item(Dates.month_title(int(key),ui.ui_language)+" · "+"старые правила")
		picker.set_item_metadata(picker.item_count-1,-int(key))
	var search := studio_field(LineEdit.new())
	search.name="DMSeasonSearch"
	search.placeholder_text="Ник в DM"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.clear_button_enabled=true
	catalogue.add_child(search)
	var rules := label("",15,STUDIO_MUTE,true)
	rules.mouse_filter=Control.MOUSE_FILTER_STOP
	side.add_child(rules)
	var fund_card := studio_panel(side,Color("#362f24"),Color("#746244"),10)
	studio_kicker(fund_card,"ПРИЗОВОЙ ФОНД",Color("#ffcf83"))
	var fund_value := server_strong("",36,Studio.GOLD)
	fund_card.add_child(fund_value)
	var fund_note := label("",12,STUDIO_MUTE,true)
	fund_card.add_child(fund_note)
	var prize_strip: Control
	var prize_grid := GridContainer.new()
	prize_grid.columns=5 if width>=1640 else 3
	prize_grid.add_theme_constant_override("h_separation",5)
	prize_grid.add_theme_constant_override("v_separation",5)
	prize_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fund_card.add_child(prize_grid)
	prize_strip=prize_grid
	var pool_labels: Array[Label]=[]
	for i in range(CareerDM.PRIZES.size()):
		var slot := studio_panel(prize_strip,PANEL,Color("#594d3b") if i==0 else STUDIO_EDGE,4)
		var prize_label := server_strong("#%d\n$%d"%[i+1,CareerDM.prize(i+1)],16,Color("#ffcf83") if i==0 else STUDIO_INK)
		prize_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(prize_label)
		pool_labels.append(prize_label)
	var earned := label("",13,STUDIO_MINT,true)
	fund_card.add_child(earned)
	var podium: Control
	if table_width>=760.0:
		podium=row(card,8)
	else:
		podium=stack(card,7)
	var leaders: Array[Button]=[]
	var leader_scores: Array[Label]=[]
	var leader_prizes: Array[Label]=[]
	var faces: Array[TextureRect]=[]
	var positions: Array[Control]=[]
	var leader_logos: Array[TextureRect]=[]
	var leader_levels: Array[TextureRect]=[]
	var leader_ratings: Array[Label]=[]
	for i in range(3):
		var accent: Color=SeasonIdentity.INKS[i]
		var place := Studio.tile(podium,BG.lerp(accent,0.11),9,accent.darkened(0.55))
		positions.append(place.get_parent())
		var group := row(place,8)
		var portrait := TextureRect.new()
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size=Vector2(84,84) if table_width>=1100 else Vector2(48,48)
		portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		group.add_child(portrait)
		faces.append(portrait)
		var caption := stack(group,2)
		var medal := row(caption,4)
		var icon := Art.view(SeasonIdentity.MEDALS[i],Vector2(32,32))
		icon.name="DMSeasonMedal%d"%(i+1)
		medal.add_child(icon)
		var place_text := "#%d"%[i+1]
		if table_width>=1220: place_text+="  "+str(SeasonIdentity.NAMES[i])
		Studio.copy(medal,place_text,16,accent,true)
		var club_mark := Art.view(null,Vector2(23,23))
		club_mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		club_mark.mouse_filter=Control.MOUSE_FILTER_PASS
		medal.add_child(club_mark)
		leader_logos.append(club_mark)
		var reward := server_strong("—",18,accent)
		reward.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		reward.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		medal.add_child(reward)
		leader_prizes.append(reward)
		var leader := studio_button(caption,"—",func(): pass,"DMSeasonLeader%d"%i)
		var normal := style(Color.TRANSPARENT,Color.TRANSPARENT,0)
		leader.add_theme_stylebox_override("normal",normal)
		leader.add_theme_font_size_override("font_size",17 if width<1200.0 else 24)
		leader.alignment=HORIZONTAL_ALIGNMENT_LEFT
		ProfileHover.button(leader,STUDIO_MINT)
		leader.pressed.connect(func():
			var id := str(leader.get_meta("profile_id",""))
			if not id.is_empty(): ui.call_deferred("_dm_open_platform_profile",id))
		leaders.append(leader)
		var stats := row(caption,5)
		var score := server_strong("—",16,GREEN)
		score.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stats.add_child(score)
		leader_scores.append(score)
		var level := Art.view(null,Vector2(23,23))
		level.mouse_filter=Control.MOUSE_FILTER_PASS
		level.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		stats.add_child(level)
		leader_levels.append(level)
		var rating := Studio.copy(stats,"—",15,WHITE,true)
		rating.mouse_filter=Control.MOUSE_FILTER_PASS
		leader_ratings.append(rating)
	studio_rule(side)
	studio_kicker(side,"МОЯ ПОЗИЦИЯ")
	var note := server_strong("",22,GREEN,true)
	note.name="DMSeasonSummary"
	side.add_child(note)
	var qualifying := label("",16,STUDIO_MUTE,true)
	side.add_child(qualifying)
	var qualify_bar := studio_bar(side,0.0)
	studio_rule(side)
	var season_dates := label("",15,STUDIO_MUTE,true)
	side.add_child(season_dates)
	var month_bar := studio_bar(side,0.0,STUDIO_ICE)
	var compact_board := table_width<875.0
	var board_headers := ["#","Игрок","Клуб","FACEIT","K","D","Очки DM","Приз"] if compact_board else ["#","Игрок","Статус","FACEIT ELO","Мин.","K","D","K/D","HS%","Очки DM","Призовые"]
	var widths := [56,125,49,89,55,55,81,73] if compact_board else [56,120,112,98,53,55,55,55,55,76,86]
	var kills_column := 4 if compact_board else 5
	var points_column := board_headers.size()-2
	var prize_column := board_headers.size()-1
	var empty_board := Studio.banner(card,"DMSeasonEmpty",ArtLoader.map_texture(ui,str(DM.MAPS[2])),"РЕЙТИНГ    /    DM","Пока нет участников","Место в таблице получают прошедшие квалификацию игроки. Прогресс и условия указаны в карточке сезона.")
	var season_servers := Studio.banner_action(empty_board,"DMSeasonServers","Выбрать сервер   ›",Callable(ui,"_dm_tab").bind("SERVERS"),ui.activity_busy or ui.match_busy)
	var empty_search := Studio.empty(card,ui,"DMSeasonNoMatches","Игрок не найден","Проверь ник или очисти поиск. Фильтр не меняет позиции в рейтинге.",false)
	var tree := _table(card,board_headers,"DMSeasonBoard",508)
	tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
	studio_tree(tree)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,1,STUDIO_MINT,true)
	if table_width<1000:
		tree.add_theme_constant_override("h_separation",4)
	for col in range(widths.size()):
		tree.set_column_expand(col,col!=0)
		tree.set_column_custom_minimum_width(col,int(widths[col]))
		tree.set_column_expand_ratio(col,3 if col==1 else (2 if col==2 and not compact_board else 1))
		tree.set_column_clip_content(col,true)
	tree.set_column_title_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
	var explanation := "Клуб, статус и FACEIT показаны на сегодня. K и D — убийства и смерти за выбранный сезон."
	if compact_board: explanation+=" Минуты, K/D и HS% — в подсказке игрока."
	card.add_child(label(explanation,14,STUDIO_MUTE,true))
	var footer := row(card,7)
	var page_info := label("",13,STUDIO_MUTE)
	page_info.name="DMSeasonPage"
	page_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(page_info)
	var prev := studio_button(footer,"‹  Назад",func(): pass,"DMSeasonPrev")
	var next := studio_button(footer,"Далее  ›",func(): pass,"DMSeasonNext")
	for button in [prev,next]:
		button.custom_minimum_size.x=113
		button.size_flags_horizontal=Control.SIZE_FILL
	var mine := studio_button(side,"Найти себя",func(): pass,"DMSeasonMine",true)
	var pager := {"page":int(ui.get_meta("dm_season_page",0)),"pages":1,"rank":0}
	var page_size := 30
	# Local to this view: compare the full source, not a hash or a clock stamp.
	# Rebuild after any real scoring change, month change, or archive transition.
	var ranking_cache := {"month":-1,"source":{},"bans":{},"rows":[]}
	var render := func():
		var selected_key := int(picker.get_item_metadata(picker.selected))
		var legacy := selected_key<0
		var key := absi(selected_key)
		ui.set_meta("dm_season_month",selected_key)
		ui.set_meta("dm_season_query",search.text)
		var snapshot: Dictionary=CareerDM.legacy_snapshot(s,key) if legacy else archive.get(str(key),{})
		var closed := not snapshot.is_empty()
		banner_period_caption.text="АРХИВ СЕЗОНА" if closed or legacy else "ТЕКУЩИЙ СЕЗОН"
		banner_period_title.text=Dates.month_title(key,ui.ui_language)
		var version := int(snapshot.get("ranking_version",1)) if closed else CareerDM.RANK_VERSION
		var ladder: Array
		if closed:
			ladder=snapshot["rows"] if snapshot.get("rows") is Array else []
			ranking_cache["month"]=-1
		else:
			var source: Dictionary=s.get("career_seasons",{}).get(str(key),{})
			var bans: Dictionary=ui.career.get("faceit_moderation",{}).get("bans",{})
			if int(ranking_cache["month"])!=key or ranking_cache["source"]!=source or ranking_cache["bans"]!=bans:
				ranking_cache["month"]=key
				ranking_cache["source"]=source.duplicate(true)
				ranking_cache["bans"]=bans.duplicate(true)
				ranking_cache["rows"]=CareerDM.ladder(s,key,ui.career)
			ladder=ranking_cache["rows"]
		rules.text=("%d мин. · %d контактов · %d дней · 6+ игроков"%[CareerDM.MIN_RANK_MINUTES,CareerDM.MIN_RANK_ENCOUNTERS,CareerDM.MIN_RANK_DAYS]) if version>=2 else "Старые правила · 120 мин. · 100 контактов"
		var points_hint := _points_hint(version)
		rules.tooltip_text=points_hint
		if version>=2:
			rules.tooltip_text+="\nДля зачёта дня нужны 15 минут и 20 контактов. Активный бан исключает из призового рейтинга."
		var prize_season := not legacy and (closed or (key==first and key>=int(award_book["first"])))
		var receipts := SeasonReceipt.prizes(award_book,snapshot,key,day,ladder,prize_season)
		fund_value.text=receipts["fund"]
		prize_strip.visible=prize_season
		if prize_season:
			for i in range(pool_labels.size()):
				pool_labels[i].text="#%d\n%s"%[i+1,receipts["pool"][i]]
		fund_note.text="Архив до ребаланса · без новых выплат" if legacy else str(receipts["hint"])
		var paid_book: Variant=award_book.get("earned")
		var paid_to_you := CareerDM._whole(paid_book.get("you")) if paid_book is Dictionary else -1
		earned.text="За карьеру получено: "+SeasonReceipt.cash(paid_to_you)
		podium.visible=not ladder.is_empty()
		empty_board.visible=ladder.is_empty()
		season_servers.visible=not closed and not legacy
		var identities := SeasonIdentity.new()
		var listing := StandingView.new()
		var needle := search.text.strip_edges().to_lower()
		var focus_id := str(pager.get("profile_focus",""))
		# Search may inspect all public names. Otherwise resolve only the
		# podium and the requested page, never the entire ladder per row.
		if needle.is_empty() and focus_id.is_empty() and ladder.size()>page_size:
			var page_max := ceili(float(ladder.size())/page_size)-1
			var start := clampi(int(pager["page"]),0,page_max)*page_size
			var visible_rows := ladder.slice(start,mini(start+page_size,ladder.size()))
			if start>0: visible_rows.append_array(ladder.slice(0,3))
			listing.snapshot(ui.career,visible_rows)
		else:
			listing.snapshot(ui.career,ladder)
		for i in range(3):
			var occupant := str(ladder[i]["id"]) if i<ladder.size() else ""
			var visible_player := listing.names.has(occupant)
			faces[i].texture=listing.portrait(ui.career,occupant)
			positions[i].visible=i<ladder.size()
			leaders[i].text=listing.caption(occupant) if i<ladder.size() else "—"
			leaders[i].set_meta("profile_id",occupant if visible_player else "")
			leaders[i].disabled=not visible_player
			leaders[i].tooltip_text=""
			if i<ladder.size():
				var identity := identities.entry(ui,occupant,listing.people)
				leader_logos[i].texture=identity["logo"]
				leader_logos[i].visible=leader_logos[i].texture!=null
				leader_logos[i].tooltip_text=str(identity["club"])
				leader_levels[i].texture=identity["badge"]
				leader_levels[i].visible=leader_levels[i].texture!=null
				leader_levels[i].tooltip_text=str(identity["hint"])
				leader_ratings[i].text=str(identity["elo"])+" ELO"
				leader_ratings[i].tooltip_text=str(identity["hint"])
				var kills := SeasonIdentity.counter(ladder[i],1)
				var deaths := SeasonIdentity.counter(ladder[i],2)
				leaders[i].tooltip_text=listing.caption(occupant)+" · Открыть профиль DM" if visible_player else StandingView.HIDDEN
				if kills>=0 and deaths>=0: leaders[i].tooltip_text+="\nУбийства: %d · Смерти: %d"%[kills,deaths]
				var points := CareerDM._whole(ladder[i].get("points"))
				leader_scores[i].text=("%d очков DM" if table_width>=1050 else "%d DM")%points if points>=0 else "—"
				leader_scores[i].tooltip_text=leader_scores[i].text+"\n"+points_hint
			var leader_receipt: Dictionary=receipts["entries"].get(occupant,receipts["empty"])
			leader_prizes[i].text=leader_receipt["text"]
			leader_prizes[i].tooltip_text=leader_receipt["hint"]
		tree.clear()
		var head := tree.create_item()
		var rank := 0
		var matched := []
		var focus_item: TreeItem=null
		pager.erase("profile_focus")
		for i in range(ladder.size()):
			var r: Dictionary=ladder[i]
			var id := str(r["id"])
			if id=="you": rank=i+1
			if not listing.matches(id,needle): continue
			if not focus_id.is_empty() and id==focus_id and listing.names.has(id): pager["page"]=floori(float(matched.size())/page_size)
			matched.append(i)
		tree.visible=not matched.is_empty()
		empty_search.visible=matched.is_empty() and not ladder.is_empty()
		pager["pages"]=maxi(1,ceili(float(matched.size())/page_size))
		pager["page"]=clampi(int(pager["page"]),0,int(pager["pages"])-1)
		ui.set_meta("dm_season_page",pager["page"])
		var offset := int(pager["page"])*page_size
		for i in matched.slice(offset,offset+page_size):
			var r: Dictionary=ladder[i]
			var id := str(r["id"])
			var accessible := listing.names.has(id)
			var nickname := listing.caption(id)
			var identity := identities.entry(ui,id,listing.people)
			var member := str(identity["status"])
			var kills := SeasonIdentity.counter(r,1)
			var deaths := SeasonIdentity.counter(r,2)
			var k := str(kills) if kills>=0 else "—"
			var d := str(deaths) if deaths>=0 else "—"
			var played := SeasonIdentity.counter(r,0)
			var minutes := str(played) if played>=0 else "—"
			var kd := DMScores.ratio(kills,deaths)
			var hs := DMScores.hs_percent(kills,SeasonIdentity.counter(r,3))
			var item := tree.create_item(head)
			var receipt: Dictionary=receipts["entries"].get(id,receipts["empty"])
			var amount := int(receipt["amount"])
			var reward_text := str(receipt["text"])
			var points := CareerDM._whole(r.get("points"))
			var score := str(points) if points>=0 else "—"
			var values: Array
			if compact_board:
				values=[i+1,nickname,"" if identity["logo"]!=null else "—",identity["elo"],k,d,score,reward_text]
			else:
				values=[i+1,nickname,member,identity["elo"],minutes,k,d,kd,hs,score,reward_text]
			var tint := ICE if id=="you" else WHITE
			for j in range(values.size()):
				_cell(item,j,str(values[j]),tint)
			item.set_metadata(0,id if accessible else "")
			for col in range(tree.columns): item.set_selectable(col,accessible)
			var profile_hint := nickname+" · Открыть профиль DM" if accessible else StandingView.HIDDEN
			item.set_tooltip_text(1,"%s\n%s мин. · K/D %s · HS %s"%[profile_hint,minutes,kd,hs])
			item.set_tooltip_text(2,(str(identity["club"])+" · " if not str(identity["club"]).is_empty() else "")+member)
			if identity["logo"]!=null:
				item.set_icon(2,identity["logo"])
				item.set_icon_max_width(2,22)
			if not compact_board: _season_status(item,2)
			if identity["badge"]!=null:
				item.set_icon(3,identity["badge"])
				item.set_icon_max_width(3,LevelBadge.DM_SIZE)
			item.set_tooltip_text(3,str(identity["hint"]))
			item.set_tooltip_text(kills_column,"Убийства за сезон: "+k)
			item.set_tooltip_text(kills_column+1,"Смерти за сезон: "+d)
			item.set_text_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
			item.set_icon(1,listing.portrait(ui.career,id))
			item.set_icon_max_width(1,25)
			item.set_custom_color(points_column,STUDIO_MINT)
			item.set_tooltip_text(points_column,points_hint)
			item.set_custom_color(prize_column,STUDIO_MINT if receipt["paid"] else (Color("#ffcf83") if amount>0 else STUDIO_MUTE))
			item.set_tooltip_text(prize_column,str(receipt["hint"]))
			if amount>0 or i<3 or id=="you":
				for col in range(tree.columns): item.set_custom_bg_color(col,Color("#20453f") if id=="you" else (Color("#362f24") if i==0 and amount>0 else Color("#1b353b")))
			if i<3:
				# Use absolute position in the unfiltered ladder, not the visible row.
				item.set_icon(0,SeasonIdentity.MEDALS[i])
				item.set_icon_max_width(0,25)
				item.set_custom_color(0,SeasonIdentity.INKS[i])
				item.set_custom_font(0,UISizes.strong_font(UISizes.make_theme().default_font))
				item.set_tooltip_text(0,"%d место · %s"%[i+1,SeasonIdentity.NAMES[i]])
			if accessible and not focus_id.is_empty() and id==focus_id: focus_item=item
		if focus_item!=null:
			focus_item.select(0)
			tree.scroll_to_item(focus_item,true)
		footer.visible=not matched.is_empty()
		page_info.text="%d–%d из %d · клик: профиль DM"%[offset+1 if not matched.is_empty() else 0,mini(offset+page_size,matched.size()),matched.size()]
		prev.disabled=int(pager["page"])==0
		next.disabled=int(pager["page"])>=int(pager["pages"])-1
		pager["rank"]=rank
		mine.disabled=rank==0
		mine.tooltip_text="Позиция появится после квалификации." if rank==0 else "Показать моё место в таблице"
		note.text=("#%d"%rank if rank>0 else "—")+"\n"+"Участников: %d"%ladder.size()
		var own_receipt: Dictionary=receipts["entries"].get("you",receipts["empty"])
		if not str(own_receipt["note"]).is_empty(): note.text+="\n"+str(own_receipt["note"])
		var ranking_row: Dictionary=ladder[rank-1] if rank>0 else {}
		var active_month := not closed and not legacy and key==first
		var qualification := SeasonReceipt.qualification(s,key,day,snapshot,legacy,version,ranking_row,active_month,active_month and Moderation.banned(ui.career,"you"))
		qualifying.text=qualification["text"]
		qualify_bar.visible=float(qualification["progress"])>=0.0
		qualify_bar.value=clampf(float(qualification["progress"]),0.0,1.0)
		var bounds := Dates.month_bounds(key)
		season_dates.text=Calendar.date_text(bounds.x)+" — "+Calendar.date_text(bounds.y)+"\n"+("Дней до конца: %d"%maxi(0,bounds.y-day+1) if day<=bounds.y else "Сезон завершён")
		month_bar.value=clampf(float(day-bounds.x+1)/float(bounds.y-bounds.x+1),0.0,1.0)
		if legacy:
			season_dates.text+="\n"+"Архив до ребаланса"
		elif version>=2:
			var tracked := int(snapshot.get("tracked_from",key)) if closed else maxi(key,int(s.get("ranking_started_day",key)))
			if tracked>key: season_dates.text+="\n"+"Новые правила с %s"%Calendar.date_text(tracked)
		if ladder.is_empty() and str(own_receipt["note"]).is_empty(): note.text="Без места"
	picker.select(0)
	for i in range(picker.item_count):
		if int(picker.get_item_metadata(i))==int(ui.get_meta("dm_season_month",first)):
			picker.select(i)
			break
	search.text=str(ui.get_meta("dm_season_query",""))
	# Explicit profile button only. Re-evaluate the exact player on the
	# selected month's actual rows rather than a stale rank or nickname.
	var focus: Variant=ui.get_meta("dm_profile_season_focus",{})
	if ui.has_meta("dm_profile_season_focus"): ui.remove_meta("dm_profile_season_focus")
	if focus is Dictionary and not focus.is_empty() and focus.get("id")==ui.get_meta("dm_platform_profile","you"):
		for i in picker.item_count:
			if int(picker.get_item_metadata(i))!=int(focus.get("month",0)): continue
			picker.select(i)
			search.text=""
			pager["page"]=0
			pager["profile_focus"]=str(focus["id"])
			break
	picker.item_selected.connect(func(_i):
		pager["page"]=0
		render.call())
	search.text_changed.connect(func(_q):
		pager["page"]=0
		render.call())
	prev.pressed.connect(func():
		pager["page"]=int(pager["page"])-1
		render.call())
	next.pressed.connect(func():
		pager["page"]=int(pager["page"])+1
		render.call())
	mine.pressed.connect(func():
		search.text=""
		pager["page"]=floori(float(int(pager["rank"])-1)/page_size)
		render.call()
		var item := tree.get_root().get_first_child()
		while item!=null:
			if str(item.get_metadata(0))=="you":
				item.select(0)
				tree.scroll_to_item(item,true)
				break
			item=item.get_next())
	var open_selected := func():
		var item := tree.get_selected()
		if item!=null: ui.call_deferred("_dm_open_platform_profile",str(item.get_metadata(0)))
	tree.item_mouse_selected.connect(func(_position: Vector2,mouse_button: int):
		if mouse_button==MOUSE_BUTTON_LEFT: open_selected.call())
	tree.item_activated.connect(open_selected)
	render.call()
