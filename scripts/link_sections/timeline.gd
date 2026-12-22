extends "res://scripts/link_sections/kit.gd"

const AccountsModule = preload("res://scripts/link_sections/accounts.gd")

static func _achievement_icon(kind: String,tint: Color) -> Texture2D:
	if _achievement_icons.has(kind): return _achievement_icons[kind]
	var shape := ""
	match kind:
		"faceit": shape="<path d='M32 13L50 22V42L32 51L14 42V22Z'/><path d='M24 39L32 23L40 39M27 33H37'/>"
		"dm": shape="<path d='M35 13L19 34H30L27 51L46 28H34Z' fill='currentColor' stroke='none'/>"
		"aim_peak": shape="<circle cx='32' cy='32' r='14'/><path d='M32 12V24M32 40V52M12 32H24M40 32H52'/><circle cx='32' cy='32' r='3' fill='currentColor'/>"
		"aim_cup": shape="<path d='M23 18H41V30Q41 40 32 40Q23 40 23 30ZM23 21H16V28Q16 35 25 35M41 21H48V28Q48 35 39 35M32 40V48M23 48H41'/>"
		"pro_title": shape="<path d='M14 24L24 31L32 17L40 31L50 24L44 43H20Z'/><path d='M21 48H43'/>"
		"mvp": shape="<path d='M32 15L37 26L49 28L40 37L42 49L32 43L22 49L24 37L15 28L27 26Z' fill='currentColor' fill-opacity='.25'/>"
		"top20": shape="<path d='M18 45Q7 29 20 17M46 45Q57 29 44 17M15 25L22 28M49 25L42 28M14 36L24 39M50 36L40 39M25 48H39'/><path d='M27 23H32V41M25 41H38'/>"
		"number_one": shape="<path d='M32 13L46 19V37L32 48L18 37V19Z'/><path d='M27 24L33 21V39M26 39H39'/><path d='M23 50L19 55M41 50L45 55'/>"
	if shape.is_empty(): return null
	var hex := "#"+tint.to_html(false)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='128' height='128' viewBox='0 0 64 64'><path d='M32 2L58 17V47L32 62L6 47V17Z' fill='#141a24' stroke='"+hex+"' stroke-opacity='.65'/><path d='M32 6L54 19V45L32 58L10 45V19Z' fill='"+hex+"' fill-opacity='.10'/><g stroke='"+hex+"' stroke-width='2.4' stroke-linejoin='round' stroke-linecap='round' fill='none'>"+shape.replace("currentColor",hex)+"</g></svg>"
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture := ImageTexture.create_from_image(image)
	_achievement_icons[kind]=texture
	return texture

static func _achievement_add(rows: Array,kind: String,caption: String,value: int,detail: String,tint: Color) -> void:
	if value>0: rows.append({"kind":kind,"caption":caption,"value":value,"detail":detail,"tint":tint})

# Read-only public career evidence. Retained history may be incomplete.
static func _career_event(rows: Array,seen: Dictionary,today: int,day: Variant,kind: String,caption: String,detail: String,key: String="") -> void:
	if not (day is int or day is float) or not is_finite(float(day)) or float(day)!=floorf(float(day)) or int(day)<1 or int(day)>today: return
	var token := "%d/%s/%s"%[int(day),kind,key if not key.is_empty() else detail]
	if seen.has(token): return
	seen[token]=true
	rows.append({"day":int(day),"kind":kind,"caption":caption,"detail":detail})

static func _career_timeline_rows(ui,c: Dictionary,id: String,person: Dictionary) -> Array:
	var today := int(c.get("day",1))
	var rows: Array=[]
	var seen := {}
	var destinations := {}
	var market: Array=c.get("club_market",{}).get("news",[])
	for raw in market:
		if not raw is Dictionary or raw.get("id")!=id or not raw.get("kind") in ["SIGN","TRANSFER","RELEASE","RETIREMENT"]: continue
		var origin := str(raw.get("from",""))
		var dest := str(raw.get("to",""))
		var day: Variant=raw.get("day")
		var kind := str(raw["kind"])
		var title := "Трансфер" if kind=="TRANSFER" else "Контракт" if kind=="SIGN" else "Уход из команды"
		if kind=="RETIREMENT": title="Завершение карьеры"
		var detail := ClubNames.club_display_name(origin)+" → "+ClubNames.club_display_name(dest) if kind=="TRANSFER" else ClubNames.club_display_name(dest) if kind=="SIGN" else ClubNames.club_display_name(origin)
		if detail.is_empty(): continue
		_career_event(rows,seen,today,day,"team",title,detail,origin+"/"+dest)
		destinations[str(day)+"/"+("" if dest=="FREE" else dest)]=true
	if id=="you":
		var pro: Dictionary=c.get("pro_career",{})
		for raw in pro.get("transfer_history",[]):
			if not raw is Dictionary: continue
			var origin := str(raw.get("from",""))
			var dest := str(raw.get("to",""))
			if origin.is_empty() or dest.is_empty() or origin==dest: continue
			_career_event(rows,seen,today,raw.get("day"),"team","Трансфер",ClubNames.club_display_name(origin)+" → "+ClubNames.club_display_name(dest),origin+"/"+dest)
			destinations[str(raw.get("day"))+"/"+dest]=true
		var deal: Dictionary=pro.get("contract",{})
		var membership := preload("res://scripts/identity_pro_dossier.gd").membership(c,id)
		var tag := str(deal.get("tag",""))
		if membership.get("status")=="ACTIVE" and membership.get("team")==tag and not destinations.has(str(deal.get("start"))+"/"+tag):
			_career_event(rows,seen,today,deal.get("start"),"team","Начало текущего контракта",ClubNames.club_display_name(tag),tag)
	else:
		# Chronicle rows are observations, not proof of the precise signing
		# date. Never interpret a recorded mix as a professional club.
		for raw in person.get("career_chronicle",{}).get("teams",[]):
			if not raw is Array or raw.size()!=2 or not raw[1] is String: continue
			var tag: String=raw[1]
			if tag.begins_with("MIX:") or destinations.has(str(raw[0])+"/"+tag): continue
			_career_event(rows,seen,today,raw[0],"team","Команда в хронике",ClubNames.club_display_name(tag) if not tag.is_empty() else "Без профессиональной команды",tag)
	# Named titles require actual event participation for the champion club.
	# Archive is bounded; aggregate honors stay in the achievement showcase.
	var events: Array=c.get("tournaments",{}).get("archive",[])
	for raw in events:
		if not raw is Dictionary or not bool(raw.get("finished",false)): continue
		var champion := str(raw.get("champion",""))
		var name := str(raw.get("name",""))
		var start: Variant=raw.get("start")
		if champion.is_empty() or name.is_empty() or not (start is int or start is float): continue
		var played: Dictionary=raw.get("award_players",{}).get(id,{})
		if int(played.get("clubs",{}).get(champion,0))<=0: continue
		_career_event(rows,seen,today,int(start)+3,"title","Победа в турнире",name+" · "+ClubNames.club_display_name(champion),str(raw.get("tier",""))+"/"+str(raw.get("edition",""))+"/"+str(start))
	var awards: Dictionary=c.get("annual_awards",{})
	for bucket in awards.get("active",{}).values()+awards.get("years",{}).values():
		if not bucket is Dictionary: continue
		for raw in bucket.get("events",[]):
			if not raw is Dictionary or raw.get("mvp",{}).get("id")!=id: continue
			_career_event(rows,seen,today,raw.get("day"),"mvp","MVP",str(raw.get("name","")),str(raw.get("key","")))
	# Earliest retained official map is not necessarily the actual debut.
	var first := {}
	var latest := {}
	var evidence = preload("res://scripts/identity_pro_evidence.gd")
	for raw in c.get("pro_stats",{}).get("maps",[]):
		if not raw is Dictionary or not raw.get("rows") is Array: continue
		var day: Variant=raw.get("day")
		if not (day is int or day is float) or int(day)<1 or int(day)>today: continue
		var personal: Array=[]
		for row in raw["rows"]:
			if row is Array and row.size()>=11 and row[0]==id: personal=row
		if personal.is_empty(): continue
		var board: Array=[]
		for row in raw["rows"]:
			if not row is Array or row.size()<11: break
			board.append({"id":row[0],"team":row[2],"rating":row[9]})
		if not evidence.board_valid(board): continue
		var tag := str(raw.get("a" if int(personal[2])==0 else "b",""))
		var detail := tag+" · "+str(raw.get("event",""))+" · "+str(raw.get("map",""))
		var item := {"day":int(day),"detail":detail,"serial":int(raw.get("id",0))}
		if first.is_empty() or item["day"]<first["day"] or (item["day"]==first["day"] and item["serial"]<first["serial"]): first=item
		if latest.is_empty() or item["day"]>latest["day"] or (item["day"]==latest["day"] and item["serial"]>latest["serial"]): latest=item
	if not first.is_empty():
		_career_event(rows,seen,today,first["day"],"map","Первая сохранённая официальная карта",first["detail"],str(first["serial"]))
	if not latest.is_empty() and latest!=first:
		_career_event(rows,seen,today,latest["day"],"map","Последняя официальная карта",latest["detail"],str(latest["serial"]))
	rows.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["day"])>int(b["day"]) if a["day"]!=b["day"] else str(a["kind"])+str(a["detail"])<str(b["kind"])+str(b["detail"]))
	return rows

static func _career_timeline(ui,parent: Control,id: String,person: Dictionary) -> void:
	if not preload("res://scripts/identity_pro_evidence.gd").person_id(id): return
	var card := AccountsModule._identity_card(parent,Color("#79b5e8"))
	card.name="LinkCareerTimeline"
	var head:=Desk.h(card)
	label(head,"История карьеры",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var detail:=VBoxContainer.new()
	var toggle:=button(ui,head,"Открыть хронологию",func(): pass,Color("#79b5e8"))
	toggle.name="LinkCareerExpand"
	Desk.action(toggle,false,"EVENTS",253)
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	card.add_child(detail)
	detail.hide()
	toggle.pressed.connect(func():
		if detail.visible:
			detail.hide()
			toggle.text="Открыть хронологию"
			return
		for child in detail.get_children():
			detail.remove_child(child)
			child.queue_free()
		var rows := _career_timeline_rows(ui,ui.career,id,person)
		if rows.is_empty():
			label(detail,"Здесь появятся контракты, официальные карты и турнирные награды, как только в карьере будут подтверждённые записи.",16,Desk.DIM)
		else:
			var calendar = preload("res://scripts/career_calendar.gd")
			var list := VBoxContainer.new()
			list.add_theme_constant_override("separation",6)
			detail.add_child(list)
			for event in rows.slice(0,40):
				var tint := Color("#efc36c") if event["kind"] in ["title","mvp"] else Color("#79b5e8") if event["kind"]=="map" else CYAN
				var tile := panel(list,Color("#151d2b"))
				var skin := style(Color("#151d2b"),tint.darkened(0.65))
				skin.border_width_left=3
				tile.get_parent().add_theme_stylebox_override("panel",skin)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation",10)
				tile.add_child(row)
				var mark := TextureRect.new()
				var emblem := "pro_title" if event["kind"]=="title" else "mvp" if event["kind"]=="mvp" else "top20" if event["kind"]=="map" else "aim_peak"
				mark.texture=_achievement_icon(emblem,Color("#efc36c") if emblem=="pro_title" else Color("#eaa1cb") if emblem=="mvp" else Color("#79b5e8") if emblem=="top20" else PURPLE)
				mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				mark.custom_minimum_size=Vector2(42,42)
				mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
				row.add_child(mark)
				var info := VBoxContainer.new()
				info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				info.add_theme_constant_override("separation",2)
				row.add_child(info)
				label(info,calendar.date_text(int(event["day"])),12,MUTED)
				label(info,str(event["caption"]),15,tint)
				label(info,str(event["detail"]),14,INK)
			label(detail,"Показано %d из %d сохранённых записей"%[mini(40,rows.size()),rows.size()],12,MUTED)
		detail.show()
		toggle.text="Свернуть хронологию")
	var load_timeline:=func():
		if card.is_visible_in_tree() and detail.get_child_count()==0 and not toggle.disabled:
			toggle.pressed.emit()
	card.visibility_changed.connect(load_timeline)
	load_timeline.call()

static func _career_view(ui,pane: Control,id: String,profile: Dictionary,person: Dictionary) -> void:
	var sections:=_profile_split(ui,pane,0.93)
	_achievement_showcase(ui,sections[0],id,profile)
	_career_timeline(ui,sections[1],id,person)

static func _achievement_showcase(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var c: Dictionary=ui.career
	var rows: Array=[]
	var orange := Color("#ff864b")
	var gold := Color("#efc36c")
	# An account peak is not a personal award. Never use a previous holder's
	# person-wide peak or merge separate accounts; show the account nickname.
	if id=="you":
		for slot in c.get("faceit_accounts",{}).get("own",{}):
			var account: Variant=c["faceit_accounts"]["own"][slot]
			if not account is Dictionary or not LinkConnections.own_public(account) or not LinkConnections.own_connected(c,str(slot)): continue
			var peak: Variant=Accounts.value(c,str(slot),"peak_elo",0)
			var played: Variant=Accounts.value(c,str(slot),"matches",0)
			if (peak is int or peak is float) and int(peak)>=100 and (played is int or played is float) and int(played)>0:
				_achievement_add(rows,"faceit","Пик FACEIT",int(peak),str(account.get("name","FACEIT"))+" · ELO",orange)
	elif LinkConnections.public_npc(c,p):
		var peak: Variant=p.get("peak_elo",p.get("faceit_account_payload",{}).get("peak_elo",0))
		if (peak is int or peak is float) and int(peak)>=100 and int(p.get("matches",0))>0:
			_achievement_add(rows,"faceit","Пик FACEIT",int(peak),str(p.get("name","FACEIT"))+" · ELO",orange)
	var dm: Dictionary=c.get("cybershoke",{}).get("records",{}).get(id,{})
	if dm.get("id")==id and int(dm.get("combat_version",0))==2 and int(dm.get("day",0))>0 and int(dm.get("day",0))<=int(c.get("day",1)):
		_achievement_add(rows,"dm","Рекорд DM · Классика",int(dm.get("k",0)),str(dm.get("map",""))+" · "+str(dm.get("weapon",""))+" · "+"убийств / 15 мин.",CYAN)
	var arena_book: Variant=c.get("cybershoke",{}).get("arena_records")
	if arena_book is Dictionary and arena_book.get("records") is Dictionary:
		var arena_pb: Variant=arena_book.records.get(id)
		if arena_pb is Dictionary and arena_pb.get("id")==id and int(arena_pb.get("combat_version",0))==3 and int(arena_pb.get("day",0))>0 and int(arena_pb["day"])<=int(c.get("day",1)):
			_achievement_add(rows,"dm","Рекорд DM · Арена",int(arena_pb.get("k",0)),str(arena_pb.get("map",""))+" · "+str(arena_pb.get("weapon",""))+" · убийств / 15 мин.",CYAN)
	var aim: Dictionary=c.get("aim_hub",{})
	var duels: Dictionary=aim if id=="you" else aim.get("npc_stats",{}).get(id,{})
	if int(duels.get("played",0))>0:
		_achievement_add(rows,"aim_peak","Пик AIM HUB",int(duels.get("peak",0)),"ELO · 1×1",PURPLE)
	_achievement_add(rows,"aim_cup","Кубки AIM HUB",int(duels.get("titles" if id=="you" else "cup_titles",0)),"Выигранные кубки",PURPLE)
	# Public professional honors already use person IDs, not account slots.
	var honors: Dictionary=c.get("annual_awards",{}).get("honors",{}).get(id,{})
	_achievement_add(rows,"pro_title","Титулы HLTV / PRO",int(honors.get("titles",0)),"Официальные турниры",gold)
	_achievement_add(rows,"mvp","MVP",int(honors.get("mvps",0)),"Награды турниров",Color("#eaa1cb"))
	_achievement_add(rows,"top20","HLTV TOP 20",int(honors.get("top20",0)),"Годовой рейтинг",Color("#79b5e8"))
	_achievement_add(rows,"number_one","HLTV #1",int(honors.get("number_one",0)),"Лучший игрок года",gold)
	# Editorial order only: prestigious actual honors first, then account
	# records. Do not rank players or compare unrelated units.
	var priority := ["number_one","pro_title","mvp","top20","aim_cup","dm","aim_peak","faceit"]
	var featured := 0
	if id=="you":
		var config: Variant=c.get("link_channels",{}).get("profile_style",{})
		if config is Dictionary: featured=clampi(int(config.get("showcase",0)),0,4)
	else:
		var person := Accounts.owner(c,id)
		if person.is_empty(): person=p
		featured=int(LinkIdentity.appearance(person,id)["showcase"])
	var groups := [[],["faceit"],["dm"],["aim_cup","aim_peak"],["number_one","pro_title","mvp","top20"]]
	var preferred: Array=groups[featured]
	for kind in preferred: priority.erase(kind)
	priority=preferred+priority
	rows.sort_custom(func(a: Dictionary,b: Dictionary): return priority.find(a["kind"])<priority.find(b["kind"]) if a["kind"]!=b["kind"] else str(a["detail"])<str(b["detail"]))
	var card := AccountsModule._identity_card(parent,gold)
	card.name="LinkAchievementShowcase"
	label(card,"Витрина достижений",22,INK)
	label(card,"Только сохранённые публичные рекорды и награды. Пики ELO относятся к аккаунтам.",13,MUTED)
	if rows.is_empty():
		label(card,"Пока нет доступных достижений.",14,MUTED)
		return
	var grid := GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	card.add_child(grid)
	for achievement in rows:
		var tint: Color=achievement["tint"]
		var bg := Color("#141a24").lerp(tint,0.07)
		var tile := panel(grid,bg)
		var skin := style(bg,tint.darkened(0.55))
		skin.border_width_top=2
		skin.set_corner_radius_all(8)
		tile.get_parent().add_theme_stylebox_override("panel",skin)
		var mark := TextureRect.new()
		mark.texture=_achievement_icon(str(achievement["kind"]),tint)
		mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size=Vector2(0,62)
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.add_child(mark)
		var caption := label(tile,str(achievement["caption"]),14,tint)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var number := label(tile,str(achievement["value"]),26,INK)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var detail := label(tile,str(achievement["detail"]),12,MUTED)
		detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_responsive_grid(card,grid,mini(rows.size(),3),mini(rows.size(),2),770.0)

static func _comparison_ratio(n: int,d: int,scale: float=1.0) -> Variant:
	return float(n)*scale/float(d) if d>0 else null

static func _comparison_faceit(ui,p: Dictionary,allowed: bool) -> Dictionary:
	if not allowed: return {}
	var recent := preload("res://scripts/faceit_recent_stats.gd").stats(p)
	var count := int(recent.get("count",0))
	var elo: Variant=p.get("elo")
	return {"elo":elo if elo is int or elo is float else null,"count":count,"kd":recent["kd"] if bool(recent["kd_available"]) else null,"wr":recent["winrate"] if count>0 else null,"adr":recent["adr"] if float(recent["adr"])>=0 else null}

static func _comparison_dm(c: Dictionary,id: String) -> Dictionary:
	var report := preload("res://scripts/mode_daily_stats.gd").report(c.get("cybershoke",{}),id,int(c.get("day",1)),30)
	var minutes := 0
	var kills := 0
	var deaths := 0
	var hs := 0
	for entry in report["days"].values():
		for row in entry.get("weapons",{}).values():
			if not row is Array or row.size()<4: continue
			minutes+=int(row[0])
			kills+=int(row[1])
			deaths+=int(row[2])
			hs+=int(row[3])
	if minutes<=0: return {}
	return {"minutes":minutes,"kills":kills,"kd":_comparison_ratio(kills,deaths),"hs":_comparison_ratio(hs,kills,100.0),"kpm":_comparison_ratio(kills,minutes)}

static func _comparison_aim(c: Dictionary,p: Dictionary,id: String) -> Dictionary:
	var s: Dictionary=c.get("aim_hub",{})
	var r: Dictionary=s if id=="you" else s.get("npc_stats",{}).get(id,{})
	var played := int(r.get("played",0))
	var rating := int(preload("res://scripts/aim_hub.gd").rating(c,p))
	return {"elo":rating if rating>0 else null,"peak":r.get("peak") if played>0 else null,"played":played,"wr":_comparison_ratio(int(r.get("wins",0)),played,100.0),"titles":int(r.get("titles" if id=="you" else "cup_titles",0))}

static func _comparison_pro(c: Dictionary,id: String) -> Dictionary:
	var report := preload("res://scripts/identity_pro_dossier.gd").build(c,id)
	if report.is_empty(): return {}
	var maps := int(report.get("maps",0))
	return {"maps":maps,"wr":_comparison_ratio(int(report.get("wins",0)),maps,100.0),"rating":report.get("rating") if maps>0 else null,"titles":report.get("honors",{}).get("titles"),"mvps":report.get("honors",{}).get("mvps")}

static func _comparison_value(value: Variant,format: String) -> String:
	if value==null or not (value is int or value is float) or not is_finite(float(value)): return "—"
	return format%value

static func _comparison_section(parent: Control,title: String,period: String,accent: Color,bg: Color,ours: Dictionary,theirs: Dictionary,metrics: Array,opponent: String) -> void:
	var card:=Desk.card(parent,1.0,bg,12)
	card.add_theme_constant_override("separation",4)
	var skin:=Desk.box(bg,accent.darkened(0.65),15,12)
	skin.border_width_top=2
	card.get_parent().add_theme_stylebox_override("panel",skin)
	var heading:=Desk.h(card)
	Desk.line(heading,title,20,accent,false)
	Desk.line(heading,period,14,Desk.DIM).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var head:=Desk.h(card,6)
	for caption in ["Показатель","Ты",opponent]:
		var item:=Desk.line(head,caption,16,Desk.DIM)
		if head.get_child_count()>1: item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		item.tooltip_text=caption
		item.mouse_filter=Control.MOUSE_FILTER_PASS
	divider(card)
	for metric in metrics:
		var line:=Desk.h(card,6)
		line.custom_minimum_size.y=34
		var caption:=Desk.line(line,str(metric[0]),16,Desk.DIM)
		caption.tooltip_text=metric[0]
		caption.mouse_filter=Control.MOUSE_FILTER_PASS
		var left: Variant=ours.get(metric[1])
		var right: Variant=theirs.get(metric[1])
		var comparable := (left is int or left is float) and (right is int or right is float)
		for index in range(2):
			var value: Variant=left if index==0 else right
			var other: Variant=right if index==0 else left
			var tint:=accent if comparable and float(value)>float(other) else INK
			var item:=Desk.line(line,_comparison_value(value,str(metric[2])),18,tint if value!=null else Desk.DIM)
			item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			if tint==accent: item.add_theme_font_override("font",heading_font(item.get_theme_default_font()))

static func _comparison_card(ui,parent: Control,id: String,p: Dictionary) -> void:
	if id=="you" or id.is_empty() or id.begins_with("npc_alt_") or bool(p.get("is_alias",false)): return
	var card := AccountsModule._identity_card(parent,PURPLE)
	var heading:=Desk.h(card)
	label(heading,"Сравнение игроков",22,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var toggle:=button(ui,heading,"Сравнить с собой",func(): pass,PURPLE)
	Desk.action(toggle,false,"",225)
	toggle.size_flags_horizontal=Control.SIZE_SHRINK_END
	toggle.name="LinkCompareToggle"
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation",8)
	card.add_child(detail)
	detail.hide()
	toggle.pressed.connect(func():
		if detail.visible:
			detail.hide()
			toggle.text="Сравнить с собой"
			return
		for child in detail.get_children():
			detail.remove_child(child)
			child.queue_free()
		var c: Dictionary=ui.career
		var own := World.profile(c,"you")
		var slot := Accounts.active_id(c)
		var account: Variant=c.get("faceit_accounts",{}).get("own",{}).get(slot)
		var verification := LinkConnections.visibility_snapshot(c)
		var own_public := account is Dictionary and LinkConnections.own_public(account) and LinkConnections.own_connected(c,slot,verification)
		var npc_public := LinkConnections.public_npc(c,p,verification)
		var player: Dictionary=preload("res://scripts/link_private_inbox.gd").author(c,id,true)
		var nickname:=str(player.get("name","Собеседник"))
		var grid:=GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",12)
		grid.add_theme_constant_override("v_separation",12)
		detail.add_child(grid)
		_responsive_grid(detail,grid,2,1,1180)
		var face_note := "Текущий аккаунт · последние 20 матчей"
		if not own_public or not npc_public:
			face_note+=" · "+"Скрытые аккаунты: —"
		_comparison_section(grid,"FACEIT",face_note,Color("#ff864b"),Color("#211916"),_comparison_faceit(ui,own,own_public),_comparison_faceit(ui,p,npc_public),[
			["ELO","elo","%d"],["Матчи в выборке","count","%d"],["K/D","kd","%.2f"],["WR","wr","%.1f%%"],["ADR","adr","%.0f"]],nickname)
		_comparison_section(grid,"CYBERSHOKE","Последние 30 игровых дней · записанные тренировки",CYAN,Color("#102326"),_comparison_dm(c,"you"),_comparison_dm(c,id),[
			["Минуты","minutes","%d"],["Убийства","kills","%d"],["K/D","kd","%.2f"],["HS%","hs","%.1f%%"],["K/MIN","kpm","%.2f"]],nickname)
		_comparison_section(grid,"AIM HUB","Карьерная статистика дуэлей",PURPLE,Color("#20182d"),_comparison_aim(c,own,"you"),_comparison_aim(c,p,id),[
			["ELO","elo","%d"],["Макс. ELO","peak","%d"],["Дуэли","played","%d"],["WR","wr","%.1f%%"],["Кубки","titles","%d"]],nickname)
		_comparison_section(grid,"HLTV / PRO","Сохранённые официальные карты · награды",Color("#79b5e8"),Color("#162332"),_comparison_pro(c,"you"),_comparison_pro(c,id),[
			["Карты","maps","%d"],["WR","wr","%.1f%%"],["RATING","rating","%.2f"],["Титулы","titles","%d"],["MVP","mvps","%d"]],nickname)
		label(detail,"Только открытые показатели. Цветом отмечено большее значение. Прочерк означает, что данных нет.",15,Desk.DIM)
		detail.show()
		toggle.text="Свернуть сравнение")
	var show_compare:=func():
		if card.is_visible_in_tree() and not detail.visible and not toggle.disabled:
			toggle.pressed.emit()
	card.visibility_changed.connect(show_compare)
	show_compare.call()
