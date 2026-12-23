extends "res://scripts/link_sections/kit.gd"

static func _link_busy(ui) -> bool:
	return ui._faceit_account_busy()

static func _link_eligible(c: Dictionary,slot: String) -> bool:
	var account: Variant=Accounts.state(c)["own"].get(slot)
	return account is Dictionary and account.get("account_uid") is String and LinkConnections.eligible(c,"you",slot,account["account_uid"])

static func _link_connected(c: Dictionary,slot: String) -> bool:
	Accounts.state(c)
	return LinkConnections.own_connected(c,slot)

static func _link_change(ui,slot: String,expected_uid: String,connect: bool) -> void:
	if _link_busy(ui): return
	var c: Dictionary=ui.career
	Accounts.state(c)
	if connect and not ui._faceit_can_resume(): return
	if LinkConnections.change_own(c,slot,expected_uid,"CONNECT" if connect else "DISCONNECT"):
		ui.social_notice=""
		ui._save_faceit_social()
	elif not connect and LinkConnections.pro_member(c,"you"):
		ui.social_notice="Пока действует профессиональный контракт или ожидается уже принятый переход, нужно оставить хотя бы одну привязку FACEIT к LINK."
		ui._show_page("SOCIAL")

static func _link_publish(ui,slot: String,expected_uid: String,publish: bool) -> void:
	if _link_busy(ui): return
	var c: Dictionary=ui.career
	Accounts.state(c)
	if publish and not ui._faceit_can_resume(): return
	if LinkConnections.change_own(c,slot,expected_uid,"PUBLISH" if publish else "HIDE"):
		ui._save_faceit_social()

static func faceit_connection(c: Dictionary,profile: Dictionary,verification: Variant=null) -> bool:
	Accounts.state(c)
	return LinkConnections.visible(c,profile,"you",verification)

static func _identity_banner(index: int,design: int=0,motif: int=0) -> Texture2D:
	index=clampi(index,0,LINK_ACCENTS.size()-1)
	design=clampi(design,0,LINK_COVER_COUNT-1)
	motif=clampi(motif,0,LINK_MOTIF_COUNT-1)
	var key:=(index*LINK_COVER_COUNT+design)*LINK_MOTIF_COUNT+motif
	if _identity_banners.has(key): return _identity_banners[key]
	var hex: String=Color(LINK_ACCENTS[index]).to_html(false)
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="180" viewBox="0 0 1000 180"><defs><linearGradient id="g"><stop stop-color="#131a31"/><stop offset="1" stop-color="#'+hex+'" stop-opacity=".48"/></linearGradient><pattern id="grid" width="36" height="36" patternUnits="userSpaceOnUse"><path d="M36 0H0V36" fill="none" stroke="#'+hex+'" stroke-opacity=".12"/></pattern></defs><rect width="1000" height="180" fill="#121726"/><rect width="1000" height="180" fill="url(#g)"/><rect width="1000" height="180" fill="url(#grid)"/><g fill="none" stroke="#'+hex+'" opacity=".65" stroke-width="2"><path d="M610 180L790 0M650 180L830 0M845 180L1000 25"/><circle cx="850" cy="90" r="63"/><circle cx="850" cy="90" r="49" stroke-dasharray="4 7"/><path d="M825 106l-8 8a18 18 0 0 1-25-25l27-27a18 18 0 0 1 25 0m31 12 8-8a18 18 0 0 1 25 25l-27 27a18 18 0 0 1-25 0m-26-12 40-40" stroke-width="8" stroke-linecap="round"/></g></svg>'
	if design==1:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".65" stroke-width="2"><path d="M0 150L120 30H220L300 110H460L570 0M0 172L135 42H209L289 122H480L602 0M30 180L160 65H199L280 145H500L645 0"/><circle cx="120" cy="30" r="6"/><circle cx="460" cy="110" r="5"/></g></svg>')
	elif design==2:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".55" stroke-width="2"><path d="M0 140Q90 20 180 140T360 140T540 140T720 140M0 120Q90 0 180 120T360 120T540 120T720 120M0 160Q90 40 180 160T360 160T540 160T720 160"/><circle cx="220" cy="90" r="72" stroke-dasharray="2 8"/></g></svg>')
	elif design==3:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".60" stroke-width="2"><path d="M25 180L160 45L240 125L365 0M75 180L160 95L240 175L415 0M290 180L470 0M350 180L530 0"/><path d="M0 30H90M0 42H55M510 145H600" stroke-width="5"/></g></svg>')
	elif design==4:
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".55" stroke-width="2"><circle cx="235" cy="90" r="67"/><circle cx="235" cy="90" r="49" stroke-dasharray="9 6"/><circle cx="235" cy="90" r="26"/><path d="M235 8V48M235 132V172M153 90H193M277 90H317M335 90H570M365 76H490"/></g></svg>')
	elif design==5:
		svg=svg.replace("</svg>",'<g fill="#'+hex+'" opacity=".18"><path d="M0 180L180 0H330L150 180Z"/><path d="M240 180L420 0H470L290 180Z"/><path d="M510 180L690 0H730L550 180Z"/></g><g stroke="#'+hex+'" stroke-width="2" opacity=".55"><path d="M30 154H170M100 26H260M320 154H460M395 26H555"/></g></svg>')
	# Small independent foreground marks; no names, account IDs or rank claims.
	var motif_shape := ""
	match motif:
		1: motif_shape='<path d="M66 54L106 30L146 54V102L106 126L66 102Z"/><path d="M90 78L106 62L122 78L106 94Z"/>'
		2: motif_shape='<path d="M66 108L106 40L146 108M80 108L106 64L132 108M94 108L106 88L118 108"/>'
		3: motif_shape='<circle cx="106" cy="78" r="44"/><circle cx="106" cy="78" r="26" stroke-dasharray="4 7"/><path d="M106 24V52M106 104V132M52 78H80M132 78H160"/>'
		4: motif_shape='<path d="M62 50H90L122 106H150M62 78H90L122 50H150M62 106H90L122 78H150"/>'
	if not motif_shape.is_empty():
		svg=svg.replace("</svg>",'<g fill="none" stroke="#'+hex+'" opacity=".82" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">'+motif_shape+'</g></svg>')
	var image:=Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture:=ImageTexture.create_from_image(image)
	# Bounded cosmetic cache; already visible controls retain their texture.
	if _identity_banners.size()>=LINK_BANNER_CACHE_LIMIT:
		_identity_banners.erase(_identity_banners.keys()[0])
	_identity_banners[key]=texture
	return texture

static func _identity_card(parent: Control,accent: Color,ratio: float=1.0) -> VBoxContainer:
	var body:=Desk.card(parent,ratio,Desk.SURFACE,14)
	body.add_theme_constant_override("separation",9)
	var skin:=Desk.box(Desk.SURFACE,Desk.LINE.lerp(accent,0.14),15,13,12)
	body.get_parent().add_theme_stylebox_override("panel",skin)
	return body

# Profession is attached to the public LINK person, never a FACEIT account.
static func _occupation_card(ui,parent: Control,person: Dictionary,club: String) -> void:
	var ru: bool=ui.ui_language=="ru"
	var occupation:=Occupations.describe(person,ru,club)
	if occupation.is_empty(): return
	var accent: Color=occupation["accent"]
	var card:=_identity_card(parent,accent)
	var frame:=card.get_parent() as PanelContainer
	frame.name="LinkOccupationCard"
	var skin:=style(Desk.SURFACE.lerp(accent,0.035),Desk.LINE.lerp(accent,0.18))
	skin.border_width_top=2
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=10
	skin.content_margin_bottom=10
	frame.add_theme_stylebox_override("panel",skin)
	var row:=_responsive_columns(ui,card,850.0,12)
	var image:=Art.view(Occupations.artwork(str(occupation["kind"]),int(occupation["variant"])),Vector2(154,87))
	image.name="LinkOccupationArtwork"
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(image)
	var copy:=VBoxContainer.new()
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation",5)
	row.add_child(copy)
	label(copy,"ЗАНЯТОСТЬ" if ru else "LINK  /  OCCUPATION & DAILY LIFE",11,accent,true)
	var job:=label(copy,str(occupation["title"]),20,INK,true)
	job.name="LinkPublicOccupation"
	job.tooltip_text="Отдельно от игровой роли и рейтинга CS2." if ru else "Separate from CS2 role and rating."
	label(copy,str(occupation["description"]),13,MUTED)

# Platform cards have their own surface, masthead and action treatment.
static func _platform_card(parent: Control,site: String,title: String,subtitle: String,accent: Color,bg: Color) -> VBoxContainer:
	var body := panel(parent,bg)
	var frame := body.get_parent() as PanelContainer
	frame.name="LinkPlatform_"+site
	# Each platform ends at its own content, even beside a taller card.
	frame.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var skin := style(bg,accent.darkened(0.65))
	skin.border_width_top=3
	skin.content_margin_left=15
	skin.content_margin_right=15
	skin.content_margin_top=12
	skin.content_margin_bottom=12
	skin.shadow_color=Color(0,0,0,0.22)
	skin.shadow_size=4
	skin.shadow_offset=Vector2(0,2)
	frame.add_theme_stylebox_override("panel",skin)
	body.add_theme_constant_override("separation",8)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	body.add_child(header)
	var mark := TextureRect.new()
	mark.texture=preload("res://scripts/browser_site_art.gd").icon(site)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size=Vector2(40,40)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(mark)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation",1)
	header.add_child(titles)
	label(titles,title,20,accent)
	label(titles,subtitle,14,MUTED)
	var rule := ColorRect.new()
	rule.color=accent.darkened(0.62)
	rule.custom_minimum_size.y=1
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.add_child(rule)
	return body

# Small graphite tiles belong to the FACEIT card, not the surrounding LINK theme.
static func _faceit_tile(parent: Control,caption: String,value: String,tint: Color) -> void:
	var tile := panel(parent,Color("#222222"))
	var skin := style(Color("#222222"),Color("#3b3b3b"))
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(7)
	skin.border_width_left=2
	skin.border_color=Color("#3b3b3b").lerp(tint,0.35)
	tile.get_parent().add_theme_stylebox_override("panel",skin)
	tile.add_theme_constant_override("separation",1)
	label(tile,caption,11,Color("#b0b0b0"))
	label(tile,value,20,tint)

static func _faceit_delta(value: Variant) -> String:
	if value==null: return "—"
	return ("+" if int(value)>0 else "")+str(int(value))

static func _faceit_match_preview(ui,parent: Control,entry: Dictionary) -> void:
	var has_result := entry.get("won") is bool
	var won := bool(entry.get("won",false))
	var score := str(entry.get("score",""))
	var scores := score.split(":")
	var draw := scores.size()==2 and scores[0].is_valid_int() and scores[1].is_valid_int() and int(scores[0])==int(scores[1])
	var tint := Color("#83d5a5") if has_result and won else Color("#ed8585") if has_result and not draw else Color("#b0b0b0")
	var tile := panel(parent,Color("#1c1c1c"))
	var skin := style(Color("#1c1c1c"),Color("#343434").lerp(tint,0.35))
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(7)
	skin.border_width_left=3
	tile.get_parent().add_theme_stylebox_override("panel",skin)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",6)
	tile.add_child(top)
	var map_name := str(entry.get("map",""))
	if not map_name.is_empty():
		top.add_child(Art.view(Art.map_art(map_name),Vector2(45,28)))
	var name := label(top,map_name.capitalize() if not map_name.is_empty() else "—",14,INK)
	name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name.autowrap_mode=TextServer.AUTOWRAP_OFF
	name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var outcome := "D" if draw else ("W" if won else "L") if has_result else "—"
	Desk.line(top,outcome+"  "+(score if not score.is_empty() else "—"),15,tint,false)
	var delta: Variant=preload("res://scripts/faceit_recent_stats.gd").last_match_delta(entry)
	var delta_tint := Color("#83d5a5") if delta!=null and int(delta)>0 else Color("#ed8585") if delta!=null and int(delta)<0 else Color("#b0b0b0")
	Desk.line(top,_faceit_delta(delta),15,delta_tint,false)
	var recent := preload("res://scripts/faceit_recent_stats.gd").stats({"history":[entry]})
	var details := HFlowContainer.new()
	details.add_theme_constant_override("h_separation",12)
	tile.add_child(details)
	Desk.line(details,"K/D  %d/%d"%[int(recent["kills"]),int(recent["deaths"])] if int(recent["count"])>0 else "K/D  —",14,INK,false)
	Desk.line(details,"ADR  %.0f"%float(recent["adr"]) if float(recent["adr"])>=0 else "ADR  —",14,INK,false)
	Desk.line(details,"RTG  %.2f"%float(recent["rating"]) if float(recent["rating"])>=0 else "RTG  —",14,INK,false)
	var timed: Dictionary=load("res://scripts/profile_match_details_ui.gd").timed_entry(ui.career,str(entry.get("id","")),entry)
	var clock:=preload("res://scripts/match_datetime.gd").interval(timed,ui.ui_language=="ru")
	label(tile,clock,13,Color("#a9a9a9"))

static func _faceit_microstats(ui,body: Control,profile: Dictionary,peak: int,baseline: int=0) -> void:
	var accent := Color("#ff864b")
	var recent_stats = preload("res://scripts/faceit_recent_stats.gd")
	var day := int(ui.career.get("day",1))
	var period := Rules.season_period(day)
	var season_max: int=recent_stats.season_peak(profile,period,(period-1)*Rules.SEASON_DAYS+1,day,baseline)
	var recent: Dictionary=recent_stats.stats(profile)
	var count := int(recent.get("count",0))
	var history: Array=profile.get("history",[]) if profile.get("history",[]) is Array else []
	var latest: Array=[]
	for i in range(history.size()-1,-1,-1):
		var raw: Variant=history[i]
		if not raw is Dictionary or str(raw.get("map","")).is_empty(): continue
		latest.append(raw)
		if latest.size()==2: break
	var delta_sum := 0
	var known := 0
	for entry in latest:
		var delta: Variant=recent_stats.last_match_delta(entry)
		if delta==null: continue
		known+=1
		delta_sum+=int(delta)
	var metrics := GridContainer.new()
	metrics.columns=2
	metrics.add_theme_constant_override("h_separation",5)
	metrics.add_theme_constant_override("v_separation",5)
	body.add_child(metrics)
	_faceit_tile(metrics,"ПИК СЕЗОНА · ЗАПИСАННЫЙ",str(season_max) if season_max>=100 else "—",accent)
	_faceit_tile(metrics,"МАКС. ELO ЗА КАРЬЕРУ",str(peak) if peak>=100 else "—",INK)
	_faceit_tile(metrics,"ELO · ПОСЛЕДНИЕ %d"%latest.size(),_faceit_delta(delta_sum) if known>0 and known==latest.size() else "—",Color("#83d5a5") if known>0 and known==latest.size() and delta_sum>0 else Color("#ed8585") if known>0 and known==latest.size() and delta_sum<0 else INK)
	_faceit_tile(metrics,"ПОБЕДЫ · %d МАТЧ."%count,"%.0f%%"%float(recent["winrate"]) if count>0 else "—",Color("#83d5a5") if count>0 and float(recent["winrate"])>=50.0 else INK)
	label(body,"ПОСЛЕДНИЕ МАТЧИ · %d/20"%count,11,Color("#b0b0b0"))
	var values := HFlowContainer.new()
	values.add_theme_constant_override("h_separation",12)
	body.add_child(values)
	for entry in [["K/D","%.2f"%float(recent["kd"]) if bool(recent["kd_available"]) else "—"],["ADR","%.0f"%float(recent["adr"]) if float(recent["adr"])>=0 else "—"],["RTG","%.2f"%float(recent["rating"]) if float(recent["rating"])>=0 else "—"],["K/R","%.2f"%float(recent["kr"]) if bool(recent["kr_available"]) else "—"]]:
		Desk.line(values,str(entry[0])+" "+str(entry[1]),14,INK,false)
	var form := HFlowContainer.new()
	form.add_theme_constant_override("h_separation",4)
	body.add_child(form)
	for entry in history.slice(maxi(0,history.size()-5)):
		if not entry is Dictionary or not entry.get("won") is bool: continue
		chip(form,"W" if bool(entry["won"]) else "L",Color("#83d5a5") if bool(entry["won"]) else Color("#ed8585"))
	label(body,"ПОСЛЕДНИЕ 2 МАТЧА",12,accent)
	if latest.is_empty():
		label(body,"История матчей пока недоступна",13,MUTED)
	else:
		for entry in latest: _faceit_match_preview(ui,body,entry)

static func _platform_action(ui,body: Control,title: String,callback: Callable,accent: Color) -> void:
	var action := button(ui,body,title,callback,accent,true)
	action.custom_minimum_size.y=40
	action.add_theme_stylebox_override("normal",style(accent.darkened(0.83),accent.darkened(0.42)))
	action.add_theme_stylebox_override("hover",style(accent.darkened(0.69),accent))

static func _identity_metric(parent: Control,caption: String,value: String,accent: Color) -> Label:
	var tile:=_identity_card(parent,accent)
	label(tile,caption,13,MUTED)
	return label(tile,value,21,accent)

static func _identity_account(ui,parent: Control,slot: String,account: Dictionary,registered: bool) -> void:
	var c: Dictionary=ui.career
	var accent:=Color("#ff9454")
	var eligible:=_link_eligible(c,slot)
	var connected:=_link_connected(c,slot)
	var active: bool=ui._faceit_can_resume() and Accounts.active_id(c)==slot
	var uid:=str(account.get("account_uid",""))
	var card:=_identity_card(parent,accent if connected else PURPLE.darkened(0.35))
	card.name="LinkFaceitAccount_"+slot
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	card.add_child(row)
	row.add_child(LinkVisuals.avatar(Art.account_avatar(c,"you",slot),58))
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	label(info,"FACEIT  /  CS2",11,accent)
	var nickname:=label(info,str(account.get("name","—")),19)
	nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var elo: Variant=Accounts.value(c,slot,"elo",null)
	var matches: Variant=Accounts.value(c,slot,"matches",null)
	var stats:=HBoxContainer.new()
	info.add_child(stats)
	if elo is int or elo is float:
		if int(elo)>=100:
			var badge=load("res://scripts/faceit_level_badge.gd")
			stats.add_child(badge.make(int(elo),ui.ui_language=="ru",24.0))
	label(stats,(str(int(elo))+" ELO" if elo is int or elo is float else "— ELO")+"  ·  "+(str(int(matches)) if matches is int or matches is float else "—")+" "+"матчей",12,MUTED)
	if connected:
		var account_history: Variant=Accounts.value(c,slot,"history",[])
		var account_peak: Variant=Accounts.value(c,slot,"peak_elo",0)
		var season: Dictionary=Accounts.value(c,slot,"faceit_season",{})
		var archive: Variant=Accounts.value(c,slot,"match_archive",[])
		var live_history: Variant=Accounts.value(c,slot,"faceit_history",[])
		if account_history is Array and account_history.is_empty() and live_history is Array: account_history=live_history
		_faceit_microstats(ui,card,{"history":account_history,"match_archive":archive,"elo":elo if elo!=null else 0},maxi(int(account_peak) if account_peak is int or account_peak is float else 0,int(elo) if elo is int or elo is float else 0),int(season.get("own_start",0)) if int(season.get("number",0))==Rules.season_number(c) else 0)
	var status:=HFlowContainer.new()
	status.add_theme_constant_override("h_separation",5)
	card.add_child(status)
	chip(status,"ПРИВЯЗАН" if connected else "НЕ ПРИВЯЗАН",CYAN if connected else MUTED)
	if active: chip(status,"ВХОД ВЫПОЛНЕН",Color("#8cdfaf"))
	var published := connected and LinkConnections.own_public(account)
	if connected: chip(status,"ПУБЛИЧНО" if published else "ПРИВАТНО",CYAN if published else PURPLE)
	var wins: Variant=Accounts.value(c,slot,"wins",null)
	var losses: Variant=Accounts.value(c,slot,"losses",null)
	if (wins is int or wins is float) and (losses is int or losses is float) and float(wins)>=0.0 and float(losses)>=0.0 and float(wins)+float(losses)>0.0:
		var ratio: float=float(wins)/(float(wins)+float(losses))
		var result:=HBoxContainer.new()
		card.add_child(result)
		var count:=label(result,"%d побед · %d поражений"%[int(wins),int(losses)],11,MUTED)
		count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(result,"%.1f%% WR"%(ratio*100.0),13,CYAN if ratio>=0.5 else RED)
		var track:=ProgressBar.new()
		track.max_value=1.0
		track.step=0.0
		track.value=ratio
		track.show_percentage=false
		track.custom_minimum_size.y=5
		var rail:=style(Color("#283348"),Color("#283348"))
		rail.set_content_margin_all(0)
		rail.set_corner_radius_all(3)
		var fill:=style(CYAN if ratio>=0.5 else RED,CYAN if ratio>=0.5 else RED)
		fill.set_content_margin_all(0)
		fill.set_corner_radius_all(3)
		track.add_theme_stylebox_override("background",rail)
		track.add_theme_stylebox_override("fill",fill)
		card.add_child(track)
	if not eligible:
		label(card,"Привязка недоступна: аккаунт заблокирован для операций, временно передан или владение не подтверждено.",12,MUTED)
	var action:=button(ui,card,"Отвязать аккаунт" if connected else "Привязать аккаунт",_link_change.bind(ui,slot,uid,not connected),CYAN if connected else PURPLE,not connected and eligible and active and registered)
	action.name="LinkAccountToggle_"+slot
	action.disabled=action.disabled or _link_busy(ui) or (not connected and (not eligible or not registered or not active))
	action.tooltip_text="Личная привязка. Не публикует связь между аккаунтами." if not action.disabled else "Для привязки войди в этот аккаунт FACEIT и создай профиль LINK."
	LinkVisuals.decorate(action,"LINK",CYAN if connected else PURPLE,18)
	if connected:
		var visibility := button(ui,card,"Скрыть связь с LINK" if published else "Показывать LINK в FACEIT",_link_publish.bind(ui,slot,uid,not published),PURPLE)
		visibility.name="LinkAccountVisibility_"+slot
		visibility.disabled=visibility.disabled or _link_busy(ui) or (not published and (not active or not registered or not eligible))
		visibility.tooltip_text="Публичная связь раскрывает только этот аккаунт. Остальные связи остаются приватными."
	if active and eligible:
		var open_profile:=button(ui,card,"Открыть профиль FACEIT ↗",Callable(ui,"_open_profile").bind("you","FACEIT"),accent)
		open_profile.disabled=open_profile.disabled or _link_busy(ui)

# Read only the public primary account and the canonical person, never an alias.
# The current viewer explicitly chooses which owned account to disclose to
# the already opened LINK person. No FACEIT friendship is inferred.
static func _share_account(ui,slot: String,uid: String,recipient: String,disclose: bool) -> void:
	if _link_busy(ui) or ui.active_page!="SOCIAL" or ui.social_tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))!=recipient: return
	if disclose and not ui._faceit_can_resume(): return
	if LinkConnections.share_own(ui.career,slot,uid,recipient,disclose):
		ui._save_faceit_social()

static func _disclosure_card(ui,parent: Control,recipient: String,nickname: String) -> void:
	var c: Dictionary=ui.career
	var state := Accounts.state(c)
	var recipient_uid := LinkConnections.recipient_uid(c,recipient)
	if recipient_uid.is_empty(): return
	var box: VBoxContainer=null
	for slot in state["own"]:
		var account: Dictionary=state["own"][slot]
		var uid := str(account.get("account_uid",""))
		var grants: Variant=account.get("link_disclosure",{})
		var shared: bool=grants is Dictionary and grants.get(recipient_uid)==uid
		var can_share := str(state.get("active",""))==str(slot) and bool(state.get("signed_in",false)) and _link_connected(c,str(slot))
		if not shared and not can_share: continue
		if box==null:
			box=_identity_card(parent,PURPLE)
			box.name="LinkSelectiveDisclosure"
			label(box,"Выборочное раскрытие",18,INK)
			label(box,"Разреши только этому пользователю увидеть связь с выбранным FACEIT-аккаунтом. Остальные связи не публикуются.",13,MUTED)
		var caption := str(account.get("name","FACEIT"))
		var action := button(ui,box,"Отозвать доступ: "+caption if shared else "Раскрыть для "+nickname+" · "+caption,_share_account.bind(ui,str(slot),uid,recipient,not shared),PURPLE)
		action.name="LinkDisclosure_"+str(slot)
		action.disabled=action.disabled or _link_busy(ui) or (not shared and not can_share)

# A private acknowledgement is a social event, not an access toggle.
static func _acknowledge_disclosure(ui,subject: String,slot: String,uid: String) -> void:
	if _link_busy(ui) or ui.active_page!="SOCIAL" or ui.faceit_workspace or ui.social_tab!="LINK_PROFILE" or str(ui.get_meta("link_public_identity","you"))!=subject: return
	if DisclosureMemory.acknowledge(ui.career,"you",subject,slot,uid):
		ui._save_faceit_social()
	else:
		ui._show_page("SOCIAL")

static func _disclosure_memory_action(ui,parent: Control,subject: String,slot: String,uid: String,history: Dictionary) -> void:
	if not DisclosureMemory.current_grant(ui.career,"you",subject,slot,uid): return
	if history.has(uid):
		chip(parent,"ЛИЧНОЕ РАСКРЫТИЕ · ДЕНЬ %d"%int(history[uid]),CYAN)
		return
	var action := button(ui,parent,"Запомнить личное раскрытие",_acknowledge_disclosure.bind(ui,subject,slot,uid),PURPLE)
	action.name="LinkRememberDisclosure_"+slot
	action.disabled=action.disabled or _link_busy(ui)
	action.tooltip_text="Сохранить факт, что ты узнал об этой связи. Это не публикует аккаунт и не создаёт дружбу."
