extends "res://scripts/faceit_ui/kit.gd"

# Before a first recorded match, use the actual account identity and
# connection actions in place of empty charts and all-zero metric cards.
const D = preload("res://scripts/faceit_profile_dossier.gd")
const Finish = preload("res://scripts/faceit_profile_finish.gd")
const Cover = preload("res://scripts/ui_cover_panel.gd")
const Connections = preload("res://scripts/faceit_ui/connections.gd")
const INK := Color("#eff5ff")
const DIM := Color("#b7bac2")
const ORANGE := Color("#ff691a")

static func _panel(parent: Control,fill: Color=Color.TRANSPARENT,edge: Color=Color.TRANSPARENT,x: int=0,y: int=0) -> PanelContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",D.skin(fill,edge,x,y,16))
	parent.add_child(panel)
	return panel

static func _action(parent: Control,b: Button,primary: bool=false) -> void:
	parent.add_child(b)
	b.custom_minimum_size.y=61
	b.add_theme_font_override("font",D.BOLD)
	b.add_theme_font_size_override("font_size",23)
	for entry in [["normal",ORANGE if primary else Color("#ffffff0c")],["hover",Color("#ff8849") if primary else D.EDGE],["pressed",Color("#e25811") if primary else D.PANEL],["disabled",D.LIFT]]:
		b.add_theme_stylebox_override(entry[0],D.skin(entry[1],Color.TRANSPARENT if primary else Color("#ffffff23"),24,9,9))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,D.BASE if primary else INK)
	b.add_theme_color_override("font_disabled_color",DIM)
	D.action_width(b)

static func _rating(ui,parent: Control,p: Dictionary) -> void:
	var panel:=_panel(parent,Color("#101012e8"),D.EDGE,29,25)
	panel.custom_minimum_size=Vector2(436,252)
	panel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var rating:=D.v(panel,13)
	rating.alignment=BoxContainer.ALIGNMENT_CENTER
	var elo:=int(p["elo"])
	var progress:=Finish.rank_progress(elo)
	var head:=D.h(rating)
	var label:=D.line(head,"РЕЙТИНГ FACEIT",19,ORANGE,true)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var chip:=_panel(head,Color("#ff691a21"),Color.TRANSPARENT,13,7)
	D.natural(D.line(chip,"Уровень %d"%progress.level,18,ORANGE,true))
	var line:=D.h(rating,12)
	var score:=D.line(line,str(elo),59,INK,true)
	score.name="ProfileHudElo"
	D.natural(score)
	score.add_theme_font_override("font",Cover.HEADING)
	var unit:=D.line(line,"ELO",19,DIM,true)
	unit.size_flags_vertical=Control.SIZE_SHRINK_END
	D.natural(unit)
	var meter:=Finish.meter(rating,float(progress.fraction),ORANGE)
	meter.name="ProfileHudRankMeter"
	meter.custom_minimum_size.y=10
	var footer:=D.h(rating)
	var gain:=Rules.season_gain(ui.career,p)
	D.line(footer,"Сезон    %+d"%gain,19,Finish.GREEN if gain>0 else Finish.RED if gain<0 else DIM).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var remaining:="Высший уровень" if int(progress.next)<0 else "До уровня %d    %d ELO"%[int(progress.level)+1,int(progress.remaining)]
	var next:=D.line(footer,remaining,19,DIM)
	next.name="ProfileHudRankProgress"
	D.natural(next)

static func mount(ui,p: Dictionary,rank: int) -> VBoxContainer:
	var compact:=RuntimeUI.workspace_size(ui).x<1510
	var surface:=_panel(ui.page_container,D.BASE,Color.TRANSPARENT,24 if compact else 70,25)
	surface.name="FaceitDossier"
	surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var work:=D.v(surface,13)
	work.name="FaceitDossierWorkspace"
	var frame:=_panel(work)
	frame.name="FaceitDossierPassport"
	var inset:=Cover.mount(frame,Art.map_art("MIRAGE"),Color("#191819"),26 if compact else 49,49)
	var hero:=BoxContainer.new()
	hero.name="FaceitProfileBanner"
	hero.add_theme_constant_override("separation",24 if compact else 39)
	inset.add_child(hero)
	var portrait:=_panel(hero,Color("#191919"))
	portrait.name="ProfileHudPortraitFrame"
	portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	portrait.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	portrait.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var side:=148 if compact else 223
	portrait.add_child(Art.view(Art.account_avatar(ui.career,"you"),Vector2(side,side)))
	var identity:=D.v(hero,7)
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var place:="EU #%d"%rank if rank>0 else "Место не определено"
	D.line(identity,"МОЙ ПРОФИЛЬ    /    "+place,19,ORANGE,true)
	var nick:=D.line(identity,str(p.name),56 if compact else 75,INK,true)
	nick.name="ProfileNickname"
	nick.add_theme_font_override("font",Cover.HEADING)
	nick.tooltip_text=nick.text
	nick.mouse_filter=Control.MOUSE_FILTER_PASS
	var details:=D.h(identity,18)
	var age:=AgeUI.chip(details,p,int(ui.career.day),ui.ui_language,INK,25)
	if age!=null: age.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	var role:=str(ui.career.get("preferred_role",""))
	var info:=" ·    "+Roles.Choice.title(role,true) if not role.is_empty() else ""
	var club:=ProfileLayout.club_tag(ui.career,p)
	info+="    ·    "+(ProfileLayout.club_name(club) if not club.is_empty() else str(ui._t(Rules.professional_label(ui.career,"you"))).replace("Свободный Агент","Свободный агент").replace("СВОБОДНЫЙ АГЕНТ","Свободный агент"))
	var subtitle:=D.line(details,info,25,INK)
	subtitle.name="ProfileCareerStatusBadge"
	subtitle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	subtitle.tooltip_text=info.strip_edges()
	subtitle.mouse_filter=Control.MOUSE_FILTER_PASS
	var gap:=Control.new()
	gap.custom_minimum_size.y=5
	identity.add_child(gap)
	var actions:=HFlowContainer.new()
	actions.name="ProfileHudPrimaryActions"
	actions.add_theme_constant_override("h_separation",17)
	actions.add_theme_constant_override("v_separation",8)
	identity.add_child(actions)
	if Accounts.signed_in(ui.career):
		var avatar: Button=ui._button("Аватар",Callable(ui,"_set_faceit_tab").bind("AVATARS"),false)
		avatar.disabled=ui.match_busy or ui.activity_busy or ui.room_open
		_action(actions,avatar)
	if not role.is_empty():
		var change: Button=ui._button("Сменить роль",Callable(ui,"_open_role_choice").bind(false),false)
		change.name="CharacterChangeRole"
		change.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
		_action(actions,change)
	var inventory: Button=ui._button("Инвентарь",func(): SkinUI.open_profile(ui,p),false)
	inventory.name="ProfileInventory"
	inventory.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	_action(actions,inventory)
	if not club.is_empty():
		var team: Button=ui._button("Клуб  ↗",Callable(ui,"_open_club_page").bind(club,0,"you"),false)
		team.name="FaceitProfileTeamLink"
		var refresh:=func():
			var reason:=LinkRequest.busy_reason(ui,true)
			if not ClubBadge.known(club): reason="Этого клуба нет в текущем рейтинге."
			team.disabled=not reason.is_empty()
			team.tooltip_text=reason if team.disabled else ProfileLayout.club_name(club)
		team.mouse_entered.connect(refresh)
		team.focus_entered.connect(refresh)
		refresh.call()
		_action(actions,team)
	_rating(ui,hero,p)
	var reflow:=func(): hero.vertical=frame.size.x<1150
	frame.resized.connect(reflow)
	var medical:=Injuries.describe(p,int(ui.career.day),true)
	if not medical.is_empty(): D.line(work,medical,18,Finish.RED,true).name="ProfileInjuryStatus"
	return work

static func tabs(t: TabContainer) -> void:
	for spec in [["tab_selected",D.BASE,ORANGE],["tab_hovered",D.LIFT,D.EDGE],["tab_unselected",D.BASE,D.EDGE]]:
		var skin:=D.skin(spec[1],spec[2],16,30,0)
		skin.set_border_width_all(0)
		skin.border_width_bottom=4 if spec[0]=="tab_selected" else 1
		t.add_theme_stylebox_override(spec[0],skin)
	t.add_theme_font_override("font",D.REGULAR)
	t.add_theme_font_size_override("font_size",25)
	t.add_theme_color_override("font_unselected_color",INK)
	t.add_theme_stylebox_override("panel",D.skin(Color.TRANSPARENT,Color.TRANSPARENT,0,31))

static func _connection(ui,row: Control,caption: String,count: int,key: String,node: String) -> void:
	var column:=D.v(row,6)
	column.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	column.custom_minimum_size.x=152
	D.line(column,caption,19,DIM)
	var open: Button=ui._button("%d    ↗"%count,Connections._open_connections.bind(ui,"you",key),false)
	open.name=node
	open.accessibility_name="%s · %d"%[caption,count]
	open.alignment=HORIZONTAL_ALIGNMENT_LEFT
	open.add_theme_font_override("font",Cover.HEADING)
	open.add_theme_font_size_override("font_size",36)
	for state in ["normal","hover","pressed"]: open.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	open.add_theme_color_override("font_color",INK)
	open.add_theme_color_override("font_hover_color",ORANGE)
	column.add_child(open)

static func overview(ui,parent: Control,p: Dictionary,verification: Dictionary) -> void:
	var row:=BoxContainer.new()
	parent.add_child(row)
	row.add_theme_constant_override("separation",29)
	row.resized.connect(func(): row.vertical=row.size.x<1140)
	var first:=_panel(row,Color("#191a1d"),D.EDGE)
	first.name="FaceitFirstMatch"
	first.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	first.size_flags_stretch_ratio=2
	first.custom_minimum_size.y=404
	var inset:=Cover.mount(first,load("res://assets/faceit/matchmaking.webp"),Color("#191a1d"),53,48)
	var copy:=D.v(inset,18)
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	D.line(copy,"СТАТИСТИКА     /     СТАРТ СЕЗОНА",19,ORANGE,true)
	var title:=D.line(copy,"Первый матч FACEIT",56,INK,true)
	title.add_theme_font_override("font",Cover.HEADING)
	title.clip_text=false
	title.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	title.custom_minimum_size.y=76
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var description:=D.line(copy,"После игры здесь появятся динамика ELO, статистика по картам и результаты раундов.",25,Color("#d0d1d5"))
	description.clip_text=false
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_constant_override("line_spacing",7)
	description.custom_minimum_size.y=84
	var fit:=func(): description.custom_minimum_size.x=minf(690,copy.size.x)
	description.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	copy.resized.connect(fit)
	var play: Button=ui._button("Перейти к игре    →",Callable(ui,"_faceit_open_play"),true)
	play.name="FaceitFirstPlay"
	play.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	play.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	_action(copy,play,true)
	var panel:=_panel(row,Color("#1c1c1e"),D.EDGE,38,38)
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var social:=D.v(panel,27)
	social.name="ProfileHudSocialSlot"
	var heading:=D.line(social,"Мои связи",27,INK,true)
	heading.add_theme_font_override("font",Cover.HEADING)
	var people:=D.h(social,16)
	_connection(ui,people,"Друзья",Connections._profile_friend_ids(ui,"you").size(),"FRIENDS","ProfileFriends")
	_connection(ui,people,"Подписчики",Rules.Followers.count(ui.career,Rules.Followers.key(ui.career,"you")),"FOLLOWERS","ProfileFollowers")
	var link:=LinkRequest.new()
	link.name="FaceitProfileLink"
	link.configure(ui,p,true,ui.career.get("faceit_social",{}),LinkSections.faceit_connection(ui.career,p,verification))
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.add_theme_font_override("font",D.REGULAR)
	link.add_theme_font_size_override("font_size",19)
	link.add_theme_color_override("font_disabled_color",DIM)
	link.add_theme_color_override("font_color",Color("#c1abff"))
	for state in ["disabled","normal","pressed"]: link.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	social.add_child(link)
	D.rule(social)
	var ban:=Moderation.ban_details(ui.career,"you")
	var status:=D.h(social,17)
	D.natural(D.line(status,"✓" if ban.is_empty() else "!",24,Finish.GREEN if ban.is_empty() else Finish.RED,true))
	var safety:=D.line(status,"Нет активных ограничений" if ban.is_empty() else "Матчмейкинг заблокирован",23,INK if ban.is_empty() else Finish.RED)
	safety.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	safety.clip_text=false
	safety.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	safety.custom_minimum_size.y=32
	safety.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
