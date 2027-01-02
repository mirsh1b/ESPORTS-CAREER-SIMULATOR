extends "res://scripts/faceit_ui/kit.gd"

# Before a first recorded match, use the actual account identity and
# connection actions in place of empty charts and all-zero metric cards.
const D = preload("res://scripts/faceit_profile_dossier.gd")
const Cover = preload("res://scripts/ui_cover_panel.gd")
# The header, account controls and tabs stay identical after the first match.
static func overview(ui,parent: Control,p: Dictionary) -> void:
	var deck:=D.spread(parent,"ProfileStart")
	var first:=PanelContainer.new()
	first.name="FaceitFirstMatch"
	first.custom_minimum_size.y=310
	first.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	deck[0].add_child(first)
	var inset:=Cover.mount(first,load("res://assets/faceit/matchmaking.webp"),Color("#191a1d"),34,28)
	var copy:=D.v(inset,18)
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	var title:=D.line(copy,"Первый матч FACEIT" if int(p.get("matches",0))==0 else "Нет записанных матчей",36,D.TEXT,true)
	title.add_theme_font_override("font",Cover.HEADING)
	var description:=D.line(copy,"После матча здесь появятся график рейтинга, результаты и статистика по картам.",20,D.MUTED)
	description.clip_text=false
	description.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	description.custom_minimum_size.y=60
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var play: Button=ui._button("Перейти к игре   →",Callable(ui,"_faceit_open_play"),true)
	play.name="FaceitFirstPlay"
	play.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	play.disabled=ui.match_busy or ui.activity_busy or ui.room_open or ui.planner_running
	copy.add_child(play)
	play.custom_minimum_size.y=48
	play.add_theme_font_size_override("font_size",19)
	D.action_width(play,226)
	var season:=D.section(deck[1],"Текущий сезон")
	D.caption_row(season,"Сезон FACEIT",str(Rules.season_number(ui.career)))
	D.caption_row(season,"Осталось дней",str(Rules.season_days_left(ui.career)))
	D.caption_row(season,"Изменение ELO","%+d"%Rules.season_gain(ui.career,p))
	ProfileHUD.account_status(ui,deck[1],p)
