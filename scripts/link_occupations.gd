extends RefCounted

# LINK-only presentation. No new career state, no activity simulation, and no
# disclosure through FACEIT. Descriptions are derived from existing game data.
const Activity = preload("res://scripts/npc_activity.gd")
const Catalog = preload("res://scripts/russian_streamers.gd")
const Athlete = preload("res://scripts/athlete_life.gd")
const CACHE_LIMIT := 36
const THEMES := {
 "DOTA_PRO": [
  "#f47d68",
  "Профессиональный игрок в Доту",
  "Professional Dota 2 player",
  "Командные тренировки, разборы и турнирная подготовка в Dota 2.",
  "Team practice, reviews and tournament preparation in Dota 2.",
  "<path d=\"M37 158L117 88 199 158 117 204Z\" fill=\"#171c2c\" stroke=\"ACC\"/><path d=\"M71 160L117 119 165 160 117 185Z\" fill=\"ACC\" opacity=\".18\"/><path d=\"M117 88V44M199 158L274 93M37 158L82 81\" stroke=\"ACC\" stroke-dasharray=\"4 7\" opacity=\".55\"/><path d=\"M151 57L267 31 318 127 202 153Z\" fill=\"#201b28\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M194 70L267 54 290 113 216 129Z\" fill=\"ACC\" opacity=\".24\"/><path d=\"M212 72L226 62 273 105 258 115ZM259 64L277 60 281 78ZM209 110L228 116 214 126Z\" fill=\"ACC\"/><path d=\"M230 153L245 171H285\" stroke=\"ACC\" stroke-width=\"3\"/><g fill=\"#eaf4ff\"><circle cx=\"117\" cy=\"88\" r=\"4\"/><circle cx=\"199\" cy=\"158\" r=\"4\"/><circle cx=\"37\" cy=\"158\" r=\"4\"/></g>"
 ],
 "DOTA_STREAMER": [
  "#e087e2",
  "Стример Dota 2",
  "Dota 2 streamer",
  "Игровые эфиры, общение с аудиторией и подготовка контента по Dota 2.",
  "Dota 2 broadcasts, community interaction and content production.",
  "<rect x=\"34\" y=\"46\" width=\"207\" height=\"123\" rx=\"8\" fill=\"#15192b\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M47 58H227V153H47Z\" fill=\"ACC\" opacity=\".13\"/><path d=\"M65 136L102 100 135 118 173 79 209 93\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/><g fill=\"ACC\"><circle cx=\"103\" cy=\"100\" r=\"5\"/><circle cx=\"173\" cy=\"79\" r=\"5\"/></g><path d=\"M111 169V181H174V169\" stroke=\"ACC\" stroke-width=\"3\" fill=\"none\"/><rect x=\"258\" y=\"61\" width=\"91\" height=\"97\" rx=\"9\" fill=\"#24213b\" stroke=\"ACC\"/><path d=\"M270 79H332M270 96H313M282 116H338M270 135H319\" stroke=\"ACC\" stroke-width=\"5\" stroke-linecap=\"round\" opacity=\".7\"/><circle cx=\"327\" cy=\"42\" r=\"5\" fill=\"#ff746a\"/><path d=\"M246 187H350\" stroke=\"ACC\" opacity=\".55\"/>"
 ],
 "CS_PRO": [
  "#ffb266",
  "Профессиональный игрок CS2",
  "Professional CS2 player",
  "Клубная карьера, командные тренировки и официальные матчи.",
  "Club career, team practice and official matches.",
  "<path d=\"M38 184L75 76 112 55H271L309 76 346 184Z\" fill=\"#191d2c\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M75 76L101 182M309 76L283 182\" stroke=\"ACC\" opacity=\".5\"/><path d=\"M131 60H253L239 104H145Z\" fill=\"ACC\" opacity=\".22\"/><path d=\"M143 135L192 101 241 135 192 172Z\" fill=\"#272b36\" stroke=\"ACC\" stroke-width=\"2\"/><circle cx=\"192\" cy=\"135\" r=\"20\" fill=\"none\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M192 107V124M192 146V163M164 135H181M203 135H220\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M42 194H342\" stroke=\"ACC\" stroke-width=\"3\"/><g fill=\"ACC\" opacity=\".65\"><circle cx=\"91\" cy=\"55\" r=\"4\"/><circle cx=\"293\" cy=\"55\" r=\"4\"/></g>"
 ],
 "STREAMER": [
  "#a899ff",
  "Стример",
  "Streamer",
  "Игровые трансляции и общение с аудиторией.",
  "Live gaming broadcasts and community interaction.",
  "<rect x=\"35\" y=\"51\" width=\"201\" height=\"121\" rx=\"8\" fill=\"#181a2b\" stroke=\"ACC\" stroke-width=\"2\"/><rect x=\"47\" y=\"63\" width=\"177\" height=\"95\" rx=\"4\" fill=\"ACC\" opacity=\".15\"/><path d=\"M110 86L110 135 158 110Z\" fill=\"ACC\"/><path d=\"M102 172H168L185 188H85Z\" fill=\"#26304a\" stroke=\"ACC\"/><rect x=\"260\" y=\"65\" width=\"46\" height=\"76\" rx=\"23\" fill=\"#22273b\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M249 113V122A34 34 0 0 0 317 122V113M283 155V182M263 182H303\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/><path d=\"M270 87H296M270 100H296M270 113H296\" stroke=\"ACC\" opacity=\".5\"/><circle cx=\"322\" cy=\"41\" r=\"5\" fill=\"#ff6e7c\"/>"
 ],
 "MUSIC": [
  "#f2a0c9",
  "Музыкант",
  "Musician",
  "Музыкальные проекты, запись и выступления.",
  "Music projects, recording and performances.",
  "<g transform=\"translate(119 107)\"><circle r=\"77\" fill=\"#161925\" stroke=\"ACC\" stroke-width=\"2\"/><circle r=\"64\" fill=\"none\" stroke=\"ACC\" opacity=\".26\"/><circle r=\"51\" fill=\"none\" stroke=\"ACC\" opacity=\".26\"/><circle r=\"37\" fill=\"none\" stroke=\"ACC\" opacity=\".35\"/><circle r=\"23\" fill=\"ACC\" opacity=\".8\"/><circle r=\"5\" fill=\"#171725\"/><path d=\"M-50 -43A66 66 0 0 1 17 -63\" fill=\"none\" stroke=\"#fff\" opacity=\".35\"/></g><path d=\"M198 43H335V169H198Z\" fill=\"#1e2030\" stroke=\"ACC\"/><g stroke=\"ACC\" stroke-width=\"7\" stroke-linecap=\"round\"><path d=\"M216 109V126M232 91V144M248 70V156M264 100V131M280 83V148M296 61V159M312 94V135\"/></g><path d=\"M215 179H329\" stroke=\"ACC\" opacity=\".6\"/>"
 ],
 "ACTOR": [
  "#f5c27e",
  "Актёр",
  "Actor",
  "Съёмки, репетиции и работа над сценическими проектами.",
  "Filming, rehearsals and performance projects.",
  "<path d=\"M33 35H351V183H33Z\" fill=\"#211c2b\" stroke=\"ACC\"/><path d=\"M33 35H111L85 183H33ZM351 35H273L299 183H351Z\" fill=\"ACC\" opacity=\".18\"/><path d=\"M52 35L69 183M78 35L90 183M332 35L315 183M306 35L294 183\" stroke=\"ACC\" opacity=\".45\"/><path d=\"M102 51L172 94 102 137ZM282 51L212 94 282 137Z\" fill=\"ACC\" opacity=\".09\"/><rect x=\"131\" y=\"94\" width=\"122\" height=\"72\" rx=\"6\" fill=\"#141b28\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M129 94L119 67 237 40 245 68Z\" fill=\"#27252e\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M146 61L166 84M182 53L202 76M218 45L238 68\" stroke=\"ACC\" stroke-width=\"5\"/><path d=\"M148 116H236M148 134H200\" stroke=\"ACC\" stroke-width=\"3\" opacity=\".8\"/>"
 ],
 "COMEDY": [
  "#ff8e8f",
  "Комик",
  "Comedian",
  "Сценические проекты, юмор и развлекательные форматы.",
  "Comedy performances and entertainment projects.",
  "<path d=\"M34 185H350\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M60 44L169 179H94L45 44ZM324 44L215 179H290L339 44Z\" fill=\"ACC\" opacity=\".12\"/><ellipse cx=\"192\" cy=\"181\" rx=\"100\" ry=\"15\" fill=\"ACC\" opacity=\".15\"/><rect x=\"177\" y=\"49\" width=\"30\" height=\"59\" rx=\"15\" fill=\"#292638\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M166 90V100A26 26 0 0 0 218 100V90M192 126V176M170 176H214\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/><path d=\"M185 66H199M185 77H199M185 88H199\" stroke=\"ACC\" opacity=\".6\"/><path d=\"M62 65H126V108H98L87 122V108H62Z\" fill=\"#252436\" stroke=\"ACC\"/><circle cx=\"79\" cy=\"86\" r=\"3\" fill=\"ACC\"/><circle cx=\"94\" cy=\"86\" r=\"3\" fill=\"ACC\"/><circle cx=\"109\" cy=\"86\" r=\"3\" fill=\"ACC\"/>"
 ],
 "CREATOR": [
  "#62d5cc",
  "Контентмейкер",
  "Content creator",
  "Подготовка видео, съёмка и творческие проекты.",
  "Video production, filming and creative projects.",
  "<rect x=\"35\" y=\"42\" width=\"196\" height=\"119\" rx=\"8\" fill=\"#171e2a\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M48 54H219V124H48Z\" fill=\"ACC\" opacity=\".13\"/><path d=\"M103 69L103 109 142 89Z\" fill=\"ACC\"/><path d=\"M49 138H213\" stroke=\"ACC\" opacity=\".5\"/><g fill=\"ACC\" opacity=\".65\"><rect x=\"49\" y=\"132\" width=\"48\" height=\"12\" rx=\"2\"/><rect x=\"104\" y=\"132\" width=\"37\" height=\"12\" rx=\"2\"/><rect x=\"148\" y=\"132\" width=\"65\" height=\"12\" rx=\"2\"/></g><rect x=\"247\" y=\"79\" width=\"81\" height=\"51\" rx=\"7\" fill=\"#242d39\" stroke=\"ACC\"/><circle cx=\"287\" cy=\"104\" r=\"17\" stroke=\"ACC\" fill=\"#111a24\" stroke-width=\"3\"/><circle cx=\"287\" cy=\"104\" r=\"6\" fill=\"ACC\"/><path d=\"M287 130V152L260 190M287 152L315 190\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/>"
 ],
 "TECH": [
  "#7ebeff",
  "Автор технологического контента",
  "Technology creator",
  "Обзоры, технические эксперименты и подготовка материалов.",
  "Reviews, technical experiments and content production.",
  "<rect x=\"73\" y=\"37\" width=\"237\" height=\"145\" rx=\"9\" fill=\"#15222f\" stroke=\"ACC\" stroke-width=\"2\"/><rect x=\"134\" y=\"66\" width=\"116\" height=\"85\" rx=\"8\" fill=\"#26384a\" stroke=\"ACC\" stroke-width=\"2\"/><rect x=\"158\" y=\"83\" width=\"68\" height=\"51\" rx=\"5\" fill=\"ACC\" opacity=\".26\"/><g stroke=\"ACC\" stroke-width=\"3\" fill=\"none\"><path d=\"M148 66V51H94M175 66V43M202 66V43M228 66V51H290M148 151V169H94M175 151V178M202 151V178M228 151V169H290M134 86H94M134 110H82M134 134H94M250 86H290M250 110H301M250 134H290\"/></g><g fill=\"ACC\"><circle cx=\"94\" cy=\"51\" r=\"4\"/><circle cx=\"290\" cy=\"51\" r=\"4\"/><circle cx=\"94\" cy=\"169\" r=\"4\"/><circle cx=\"290\" cy=\"169\" r=\"4\"/></g><path d=\"M177 108L187 118 207 94\" stroke=\"ACC\" stroke-width=\"3\" fill=\"none\"/>"
 ],
 "MEDIA": [
  "#8dd8e9",
  "Ведущий и медийный автор",
  "Media host and creator",
  "Публичные проекты, интервью и подготовка материалов.",
  "Public projects, interviews and editorial production.",
  "<rect x=\"42\" y=\"42\" width=\"178\" height=\"130\" rx=\"7\" fill=\"#172533\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M58 62H202M58 77H202\" stroke=\"ACC\" stroke-width=\"3\"/><rect x=\"58\" y=\"92\" width=\"60\" height=\"56\" fill=\"ACC\" opacity=\".24\"/><path d=\"M130 97H201M130 111H201M130 125H186M130 139H198\" stroke=\"ACC\" stroke-width=\"3\" opacity=\".6\"/><path d=\"M249 79H331V139H249L234 151V79Z\" fill=\"#253646\" stroke=\"ACC\"/><path d=\"M260 95H319M260 110H308M260 125H317\" stroke=\"ACC\" stroke-width=\"4\" stroke-linecap=\"round\"/><path d=\"M49 184H333\" stroke=\"ACC\" opacity=\".6\"/>"
 ],
 "STYLE": [
  "#ed91c9",
  "Стилист",
  "Stylist",
  "Творческие проекты и работа с визуальным образом.",
  "Creative projects and visual styling.",
  "<path d=\"M192 40L164 58 128 54 87 88 113 119 137 105V178H247V105L271 119 297 88 256 54 220 58Z\" fill=\"#302236\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M164 58L192 90 220 58M192 90V178M146 117H178M206 117H238\" stroke=\"ACC\" stroke-width=\"2\" fill=\"none\"/><path d=\"M42 43V173M342 43V173\" stroke=\"ACC\" opacity=\".5\"/><g fill=\"ACC\" opacity=\".8\"><circle cx=\"42\" cy=\"62\" r=\"5\"/><circle cx=\"42\" cy=\"88\" r=\"5\"/><circle cx=\"42\" cy=\"114\" r=\"5\"/><circle cx=\"42\" cy=\"140\" r=\"5\"/><circle cx=\"342\" cy=\"62\" r=\"5\"/><circle cx=\"342\" cy=\"88\" r=\"5\"/><circle cx=\"342\" cy=\"114\" r=\"5\"/><circle cx=\"342\" cy=\"140\" r=\"5\"/></g>"
 ],
 "FOOTBALL": [
  "#80dcaa",
  "Профессиональный футболист",
  "Professional footballer",
  "Спортивные тренировки и футбольные матчи.",
  "Sports training and football matches.",
  "<rect x=\"29\" y=\"35\" width=\"326\" height=\"146\" rx=\"8\" fill=\"#173127\" stroke=\"ACC\"/><path d=\"M45 49H339V167H45ZM192 49V167M45 76H93V140H45M339 76H291V140H339\" stroke=\"ACC\" fill=\"none\" opacity=\".6\"/><circle cx=\"192\" cy=\"108\" r=\"35\" fill=\"none\" stroke=\"ACC\" opacity=\".65\"/><circle cx=\"192\" cy=\"108\" r=\"53\" fill=\"#dbe9df\" stroke=\"#0f2727\" stroke-width=\"3\"/><path d=\"M192 85L216 102 207 129H177L168 102ZM192 55L192 85M141 91L168 102M162 150L177 129M222 150L207 129M243 91L216 102\" fill=\"#213a37\" stroke=\"#213a37\" stroke-width=\"4\" stroke-linejoin=\"round\"/><path d=\"M29 193H355\" stroke=\"ACC\" opacity=\".7\"/>"
 ],
 "BASKETBALL": [
  "#ffb175",
  "Профессиональный баскетболист",
  "Professional basketball player",
  "Спортивные тренировки и баскетбольные матчи.",
  "Sports training and basketball games.",
  "<rect x=\"35\" y=\"38\" width=\"314\" height=\"139\" rx=\"8\" fill=\"#312820\" stroke=\"ACC\"/><path d=\"M49 52H335V163H49ZM192 52V163M49 81H101V134H49M335 81H283V134H335\" fill=\"none\" stroke=\"ACC\" opacity=\".5\"/><circle cx=\"192\" cy=\"108\" r=\"50\" fill=\"#df8747\" stroke=\"#472719\" stroke-width=\"3\"/><path d=\"M142 108H242M192 58V158M159 69C199 90 199 126 159 147M225 69C185 90 185 126 225 147\" stroke=\"#613821\" stroke-width=\"3\" fill=\"none\"/><path d=\"M35 190H349\" stroke=\"ACC\" opacity=\".7\"/>"
 ],
 "ATHLETE": [
  "#91d7a1",
  "Спортсмен",
  "Athlete",
  "Спортивная подготовка и соревнования.",
  "Sports training and competition.",
  "<path d=\"M39 170L109 45H275L345 170Z\" fill=\"#19312f\" stroke=\"ACC\"/><g stroke=\"ACC\" stroke-width=\"3\" opacity=\".75\"><path d=\"M69 170L131 45M117 170L153 45M165 170L177 45M219 170L207 45M267 170L231 45M315 170L253 45\"/></g><path d=\"M164 65H220V91C220 112 209 123 192 123C175 123 164 112 164 91ZM164 73H148V86C148 99 154 104 167 104M220 73H236V86C236 99 230 104 217 104M192 123V147M174 147H210\" fill=\"#283f35\" stroke=\"ACC\" stroke-width=\"3\"/>"
 ],
 "STUDENT": [
  "#81d6e5",
  "Учащийся / студент",
  "Student",
  "Учёба занимает часть дня; CS2 остаётся занятием в свободное время.",
  "Education takes part of the day; CS2 is a free-time activity.",
  "<path d=\"M43 69L192 49 341 69V172L192 192 43 172Z\" fill=\"#192a3a\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M192 49V192\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M58 81L175 65V156L58 172ZM209 65L326 81V172L209 156Z\" fill=\"ACC\" opacity=\".11\"/><g stroke=\"ACC\" stroke-width=\"3\" opacity=\".55\"><path d=\"M69 95L163 82M69 112L163 99M69 129L163 116M69 146L147 135M221 82L315 95M221 99L315 112M221 116L315 129M221 133L300 145\"/></g><path d=\"M282 50L292 40 341 89 331 99Z\" fill=\"#263d4b\" stroke=\"ACC\"/>"
 ],
 "WORK": [
  "#e8c68a",
  "Работа вне CS2",
  "Work outside CS2",
  "В расписании есть обычная работа. Конкретная должность не задана.",
  "The schedule includes regular work. No specific job title is defined.",
  "<rect x=\"38\" y=\"50\" width=\"172\" height=\"110\" rx=\"7\" fill=\"#272b34\" stroke=\"ACC\" stroke-width=\"2\"/><rect x=\"50\" y=\"62\" width=\"148\" height=\"83\" rx=\"3\" fill=\"ACC\" opacity=\".12\"/><path d=\"M64 82H184M64 99H171M64 116H184M104 160V175H145V160M82 176H166\" stroke=\"ACC\" stroke-width=\"3\" opacity=\".75\"/><rect x=\"239\" y=\"92\" width=\"110\" height=\"78\" rx=\"9\" fill=\"#302e35\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M273 92V79H315V92M239 117H349M285 111H303V125H285Z\" fill=\"none\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M38 188H349\" stroke=\"ACC\" opacity=\".55\"/>"
 ],
 "COMPETITIVE": [
  "#8fbaff",
  "Соревновательный игрок CS2",
  "Competitive CS2 player",
  "Регулярные тренировки и рейтинговые игры; отдельная профессия не задана.",
  "Regular practice and ranked games; no separate profession is defined.",
  "<path d=\"M53 40H331V176H53Z\" fill=\"#182538\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M66 54H318V162H66Z\" fill=\"ACC\" opacity=\".1\"/><circle cx=\"192\" cy=\"108\" r=\"38\" stroke=\"ACC\" fill=\"none\" stroke-width=\"2\"/><circle cx=\"192\" cy=\"108\" r=\"14\" stroke=\"ACC\" fill=\"none\" stroke-width=\"2\"/><path d=\"M192 58V86M192 130V158M142 108H170M214 108H242\" stroke=\"ACC\" stroke-width=\"3\"/><path d=\"M78 70H117M78 146H117M267 70H306M267 146H306\" stroke=\"ACC\" opacity=\".65\"/><path d=\"M141 176H243L260 191H124Z\" fill=\"#25354b\" stroke=\"ACC\"/>"
 ],
 "VETERAN": [
  "#b6bce5",
  "Ветеран Counter-Strike",
  "Counter-Strike veteran",
  "Опыт игры и сформированная карьера в CS; другая профессия не указана.",
  "Established Counter-Strike experience; no other profession is specified.",
  "<path d=\"M56 48H246V151H56Z\" fill=\"#272937\" stroke=\"ACC\" stroke-width=\"3\"/><rect x=\"68\" y=\"60\" width=\"166\" height=\"78\" rx=\"12\" fill=\"ACC\" opacity=\".13\"/><path d=\"M85 105L107 82 128 112 151 94 177 120 212 79\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/><path d=\"M110 151H192L205 171H97Z\" fill=\"#2a3146\" stroke=\"ACC\"/><path d=\"M265 51H339V174H265Z\" fill=\"#202536\" stroke=\"ACC\"/><path d=\"M276 66H327M276 80H327M276 94H327\" stroke=\"ACC\" opacity=\".5\"/><circle cx=\"302\" cy=\"150\" r=\"9\" stroke=\"ACC\" fill=\"none\" stroke-width=\"2\"/><path d=\"M56 186H339\" stroke=\"ACC\" opacity=\".6\"/>"
 ],
 "CASUAL": [
  "#9dc8b6",
  "Любитель CS2",
  "CS2 enthusiast",
  "Играет в свободное время; основная профессия не указана.",
  "Plays in free time; no main profession is specified.",
  "<path d=\"M36 157H348V177H36Z\" fill=\"#24332f\" stroke=\"ACC\"/><rect x=\"60\" y=\"47\" width=\"184\" height=\"105\" rx=\"7\" fill=\"#1b292b\" stroke=\"ACC\" stroke-width=\"2\"/><rect x=\"72\" y=\"59\" width=\"160\" height=\"81\" rx=\"4\" fill=\"ACC\" opacity=\".15\"/><path d=\"M84 120L111 95 138 114 163 82 203 112\" fill=\"none\" stroke=\"ACC\" stroke-width=\"3\"/><path d=\"M128 152V164H176V152\" stroke=\"ACC\" stroke-width=\"3\" fill=\"none\"/><path d=\"M278 105H324V145A12 12 0 0 1 312 157H290A12 12 0 0 1 278 145ZM324 111H336V133H324\" fill=\"#263a34\" stroke=\"ACC\" stroke-width=\"2\"/><path d=\"M289 95C278 83 302 82 291 68M308 95C297 83 321 82 310 68\" stroke=\"ACC\" fill=\"none\" opacity=\".5\"/>"
 ]
}
static var _art_cache: Dictionary = {}

static func _explicit_theme(text: String, schedule: String) -> String:
	var name := text.to_lower()
	if "стилист" in name or "stylist" in name: return "STYLE"
	if "музык" in name or "музыкант" in name or "песен" in name or "music" in name or "singer" in name or "rapper" in name or schedule=="MUSIC": return "MUSIC"
	if "комик" in name or "comedian" in name or "комеди" in name: return "COMEDY"
	if "актёр" in name or "актер" in name or "actor" in name or "кино" in name: return "ACTOR"
	if "техн" in name or "technology" in name or "tech" in name: return "TECH"
	if "стример" in name or "streamer" in name: return "STREAMER"
	if "публицист" in name or "ведущ" in name or "host" in name or "шоумен" in name: return "MEDIA"
	return "CREATOR"

static func describe(person: Dictionary, ru: bool, club: String = "") -> Dictionary:
	# Never resolve an alias into a hidden person's profession here.
	var id := str(person.get("id",""))
	if id.is_empty() or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return {}
	var staff_tag:=preload("res://scripts/club_staff.gd").staff_tag(person)
	if not staff_tag.is_empty():
		var scout:=preload("res://scripts/club_scout_staff.gd").for_club(staff_tag) if preload("res://scripts/club_staff.gd").job(person)=="Скаут" else {}
		return {"kind":"COACH" if scout.is_empty() else "SCOUT","title":preload("res://scripts/club_staff.gd").job(person)+" · "+preload("res://scripts/game_data.gd").club_display_name(staff_tag),
			"description":scout.work if not scout.is_empty() else "Выбирает стартовую пятёрку, распределяет роли и готовит команду к матчам.",
			"accent":Color(THEMES["CS_PRO"][0]),"variant":posmod(id.hash(),4)}
	var source: Dictionary = Catalog.roster_profile(id) if not person.has("generation_v2") else {}
	var explicit_kind := str(person.get("npc_occupation",source.get("occupation","")))
	var schedule := str(person.get("performer_schedule_profile",source.get("schedule_profile","")))
	var ru_label := str(person.get("npc_occupation_label_ru",source.get("occupation_label_ru","")))
	var en_label := str(person.get("npc_occupation_label_en",source.get("occupation_label_en","")))
	var exact := ru_label if ru else en_label
	var kind := "CASUAL"
	var dota := Activity.dota_occupation(person)
	if dota.is_empty() and explicit_kind in ["DOTA_PRO","DOTA_STREAMER"]: dota=explicit_kind
	var background := ""
	if not club.is_empty() or not str(person.get("career_life",{}).get("club","")).is_empty():
		kind="CS_PRO"
		background=exact
	elif not dota.is_empty():
		kind=dota
		# Use the canonical Dota label rather than obsolete migration strings.
		exact=""
	elif Athlete.is_athlete(person):
		var sport := str(Athlete.config(person).get("sport",""))
		kind="FOOTBALL" if sport=="FOOTBALL" else ("BASKETBALL" if sport=="BASKETBALL" else "ATHLETE")
		exact=""
	elif not exact.is_empty() or explicit_kind=="PERFORMER":
		kind=_explicit_theme(ru_label+" "+en_label,schedule)
	elif str(person.get("npc_category",""))=="STREAMER" or bool(person.get("streamer_pack",false)):
		kind="STREAMER"
	elif str(person.get("npc_category",""))=="ATHLETE":
		kind="ATHLETE"
	else:
		var category := Activity.category(person,true)
		var roster_category := str(person.get("npc_category",""))
		if roster_category=="VETERAN" or person.has("retired_day") or bool(person.get("retired",false)): kind="VETERAN"
		elif category=="STUDENT": kind="STUDENT"
		elif category in ["GRINDER","TALENT","SEMI_PRO"] or roster_category in ["PRO","COMPETITIVE"]: kind="COMPETITIVE"
		elif category=="CASUAL": kind="WORK"
		elif category in ["T1","T2","T3"]: kind="CS_PRO"
		# Age alone is not proof of retirement or of an outside occupation.
	var theme: Array = THEMES.get(kind,THEMES["CASUAL"])
	var title := str(theme[1 if ru else 2])
	if kind not in ["CS_PRO","DOTA_PRO","DOTA_STREAMER","FOOTBALL","BASKETBALL","ATHLETE"] and not exact.is_empty(): title=exact
	var description := str(theme[3 if ru else 4])
	if kind=="CS_PRO" and not background.is_empty():
		description+=("\nДругие занятия в биографии: " if ru else "\nOther work in biography: ")+background
	return {"kind":kind,"title":title,"description":description,"accent":Color(str(theme[0])),"variant":posmod((id+"/link-occupation-art").hash(),4)}

# Small shared cache: each profession has a custom scene and four identity-
# seeded framing variants. SVG textures are generated only on profile viewing.
static func artwork(kind: String, variant: int) -> Texture2D:
	if kind=="COACH": kind="CS_PRO"
	if not THEMES.has(kind): kind="CASUAL"
	variant=posmod(variant,4)
	var key := kind+":"+str(variant)
	if _art_cache.has(key): return _art_cache[key]
	var theme: Array=THEMES[kind]
	var accent := str(theme[0])
	var glow_x := 72+variant*80
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="384" height="216" viewBox="0 0 384 216"><defs><linearGradient id="bg" x2="1" y2="1"><stop stop-color="#101724"/><stop offset="1" stop-color="#202b3d"/></linearGradient><radialGradient id="glow"><stop stop-color="ACC" stop-opacity=".22"/><stop offset="1" stop-color="ACC" stop-opacity="0"/></radialGradient><pattern id="grid" width="24" height="24" patternUnits="userSpaceOnUse"><path d="M24 0H0V24" fill="none" stroke="ACC" stroke-opacity=".075"/></pattern></defs><rect width="384" height="216" rx="12" fill="url(#bg)"/><rect width="384" height="216" rx="12" fill="url(#grid)"/><ellipse cx="%d" cy="56" rx="215" ry="142" fill="url(#glow)"/><path d="M0 206L116 0H132L16 216ZM276 216L384 24V52L293 216Z" fill="ACC" opacity=".045"/><path d="M14 37V14H75M309 202H370V179" stroke="ACC" fill="none" stroke-width="2" opacity=".62"/>' % glow_x
	svg+=str(theme[5])
	for i in range(4):
		var x := 16+i*7
		svg+='<rect x="%d" y="200" width="4" height="4" rx="1" fill="ACC" opacity="%s"/>' % [x,".95" if i==variant else ".22"]
	svg+='</svg>'
	svg=svg.replace("ACC",accent)
	var image:=Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	var texture:=ImageTexture.create_from_image(image)
	if _art_cache.size()>=CACHE_LIMIT: _art_cache.erase(_art_cache.keys()[0])
	_art_cache[key]=texture
	return texture
