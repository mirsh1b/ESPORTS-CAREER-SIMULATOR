extends RefCounted

# Public roster data is used as editorial context only. These are fictional
# game goals, not documented real intentions or psychological assessments.
# Canonical person IDs prevent renamed/sold FACEIT accounts from taking a voice.
const Lore = preload("res://scripts/player_lore_catalog.gd")
const Expansion = preload("res://scripts/roster_expansion.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const GOALS := {
	"npc_0043": [
	 "Снова хочу бороться за вершину HLTV",
	 "Want to fight for the HLTV summit again"
	],
	"npc_0322": [
	 "Хочу собрать сильный стак и чаще играть плотные матчи",
	 "Want a strong stack and more close games"
	],
	"npc_0323": [
	 "Хочу лучше понимать игру, а не только наблюдать за ней",
	 "Want to understand the game better, not just watch it"
	],
	"npc_0325": [
	 "Хочу больше весёлых каток с друзьями",
	 "Want more fun games with friends"
	],
	"npc_0326": [
	 "Хочу превращать агрессию в полезные первые контакты",
	 "Want to turn aggression into useful opening fights"
	],
	"npc_0327": [
	 "Хочу применять разборы матчей в собственной игре",
	 "Want to apply match analysis to my own play"
	],
	"npc_0328": [
	 "Хочу объяснять решения так, чтобы команда понимала друг друга",
	 "Want to explain decisions so teammates understand each other"
	],
	"npc_0329": [
	 "Хочу вернуть уверенность в решающих контактах",
	 "Want to regain confidence in decisive fights"
	],
	"npc_0330": [
	 "Хочу найти баланс между свободной игрой и дисциплиной",
	 "Want to balance free play and discipline"
	],
	"npc_0331": [
	 "Хочу хорошие катки и команду, с которой весело играть",
	 "Want good games and a fun team to play with"
	],
	"npc_0332": [
	 "Хочу точнее чувствовать индивидуальные дуэли",
	 "Want a better feel for individual duels"
	],
	"npc_0333": [
	 "Хочу не терять концентрацию в матчах с друзьями",
	 "Want to stay focused in games with friends"
	],
	"npc_0841": [
	 "Хочу закрепить надёжные позиции и прогрессировать на дистанции",
	 "Want reliable positions and steady progress"
	],
	"npc_0842": [
	 "Хочу больше полезной коммуникации и сильных командных раундов",
	 "Want better comms and strong team rounds"
	],
	"npc_900000": [
	 "Хочу собрать постоянную пятёрку и проверить её на LAN",
	 "Want a regular five and to test it on LAN"
	],
	"npc_900001": [
	 "Хочу держать высокий уровень в плотных лобби",
	 "Want to maintain a high level in tough lobbies"
	],
	"npc_900002": [
	 "Хочу меньше отдавать лёгкие раунды и вернуть свой лучший AWP",
	 "Want fewer thrown rounds and my best AWP back"
	],
	"npc_900003": [
	 "Хочу уверенно закрывать игры против сильных стаков",
	 "Want to close games confidently against strong stacks"
	],
	"npc_900004": [
	 "Хочу доказать, что могу стабильно играть на серьёзном уровне",
	 "Want to prove I can compete consistently at a serious level"
	],
	"npc_900005": [
	 "Хочу меньше лишних движений и больше точных решений",
	 "Want fewer unnecessary moves and more precise decisions"
	],
	"npc_900006": [
	 "Хочу найти свой темп и не зависеть от одной карты",
	 "Want my own pace without depending on one map"
	],
	"npc_900007": [
	 "Хочу отточить взаимодействие с постоянными напарниками",
	 "Want to refine coordination with regular teammates"
	],
	"npc_900008": [
	 "Хочу чаще создавать тиммейтам удобные размены",
	 "Want to set up easier trades for teammates"
	],
	"npc_900009": [
	 "Хочу научиться дожимать близкие игры без суеты",
	 "Want to close tight games without rushing"
	],
	"npc_900010": [
	 "Хочу собрать команду, с которой можно бороться за медийные кубки",
	 "Want a team that can compete for media cups"
	],
	"npc_900011": [
	 "Хочу сильнее играть в шоу-матчах и радовать зрителей",
	 "Want stronger showmatches and to entertain viewers"
	],
	"npc_900012": [
	 "Хочу больше интересных матчей и хороших разборов",
	 "Want more interesting matches and useful reviews"
	],
	"npc_900013": [
	 "Хочу стабильно приносить пользу в дружеском стаке",
	 "Want to contribute consistently in a friendly stack"
	],
	"npc_900014": [
	 "Хочу лучше читать составы и находить рабочие решения",
	 "Want better roster reads and practical solutions"
	],
	"npc_900015": [
	 "Хочу увереннее реализовывать моменты в середине раунда",
	 "Want to convert mid-round opportunities more confidently"
	],
	"npc_900016": [
	 "Хочу расширить пул удобных позиций",
	 "Want a broader pool of comfortable positions"
	],
	"npc_900017": [
	 "Хочу прибавить в командных выходах, а не только в стрельбе",
	 "Want better team executes, not just aim"
	],
	"npc_900018": [
	 "Хочу возвращать контроль над игрой даже после плохого начала",
	 "Want to regain control even after a rough start"
	],
	"npc_900019": [
	 "Хочу не терять темп в первых контактах против сильных соперников",
	 "Want to maintain opening tempo against strong opponents"
	],
	"npc_900020": [
	 "Хочу, чтобы в миксе было больше понятных коллов",
	 "Want clearer calls in the mix"
	],
	"npc_900021": [
	 "Хочу перенести стабильную механику на командные раунды",
	 "Want to carry consistent mechanics into team rounds"
	],
	"npc_900022": [
	 "Хочу видеть игру шире и помогать составу информацией",
	 "Want broader game awareness and useful information for the roster"
	],
	"npc_900023": [
	 "Хочу увереннее чувствовать себя в напряжённых концовках",
	 "Want more confidence in tense finishes"
	],
	"npc_900024": [
	 "Хочу чаще играть с проверенными напарниками и расти вместе",
	 "Want to play with trusted teammates and grow together"
	],
	"npc_900025": [
	 "Хочу закрепить агрессивный стиль без лишних смертей",
	 "Want to keep aggressive play without needless deaths"
	],
	"npc_900026": [
	 "Хочу чаще выигрывать ключевые контакты в сильных лобби",
	 "Want to win key fights more often in tough lobbies"
	],
	"npc_900027": [
	 "Хочу повысить качество игры на неудобных картах",
	 "Want better play on uncomfortable maps"
	],
	"npc_900028": [
	 "Хочу найти стабильную игру и меньше зависеть от настроения",
	 "Want consistent play without relying on mood"
	],
	"npc_900029": [
	 "Хочу собрать дружную команду и лучше помогать разменами",
	 "Want a friendly team and better trades"
	],
	"npc_900130": [
	 "Хочу выигрывать своим мастерством, без лишних разговоров",
	 "Want to win through my own skill, without extra talk"
	],
	"npc_900139": [
	 "Хочу сохранять удовольствие от шутеров и точность стрельбы",
	 "Want to keep enjoying shooters and precise aim"
	],
	"npc_900141": [
	 "Хочу весёлые миксы и больше полезных действий для друзей",
	 "Want fun mixes and more useful plays for friends"
	],
	"npc_900142": [
	 "Хочу открывать раунды увереннее и не терять темп",
	 "Want to open rounds confidently and keep tempo"
	],
	"npc_900143": [
	 "Хочу применять капитанский опыт в медийных составах",
	 "Want to apply captaincy experience in media rosters"
	],
	"npc_900144": [
	 "Хочу выигрывать снайперские дуэли за счёт выбора угла",
	 "Want to win AWP fights through angle choice"
	],
	"npc_900145": [
	 "Хочу перенести командное мышление в CS и освоить механику",
	 "Want to bring team thinking to CS and learn its mechanics"
	],
	"npc_900146": [
	 "Хочу играть свободно и лучше читать соперников",
	 "Want to play freely and read opponents better"
	],
	"npc_900147": [
	 "Хочу переносить анализ профессиональных демо в свои раунды",
	 "Want to apply pro demo analysis to my own rounds"
	],
	"npc_900148": [
	 "Хочу показывать на практике, как работают основы CS",
	 "Want to show how CS fundamentals work in practice"
	],
	"npc_900149": [
	 "Хочу выигрывать с AWP через опыт и тайминги",
	 "Want to win with AWP through experience and timings"
	],
	"npc_900150": [
	 "Хочу сочетать быстрые дуэли с дисциплиной команды",
	 "Want to combine quick duels with team discipline"
	],
	"npc_0011": [
	 "Хочу передавать опыт нового поколения через понятные решения",
	 "Want to pass experience to a new generation through clear decisions"
	],
	"npc_0012": [
	 "Хочу строить команду, которая не разваливается под давлением",
	 "Want a team that stays together under pressure"
	],
	"npc_0302": [
	 "Хочу сохранять лёгкость игры и стабильную механику",
	 "Want to preserve smooth play and consistent mechanics"
	],
	"npc_0303": [
	 "Хочу выигрывать поздние раунды чтением карты",
	 "Want to win late rounds through map reads"
	],
	"npc_0304": [
	 "Хочу показать ценность старой школы в современных раундах",
	 "Want to show the value of old-school play in modern rounds"
	],
	"npc_0305": [
	 "Хочу снова почувствовать азарт больших матчей",
	 "Want to feel the excitement of big games again"
	],
	"npc_0306": [
	 "Хочу точнее выбирать позицию вместо гонки за скоростью",
	 "Want better positioning rather than chasing speed"
	],
	"npc_0307": [
	 "Хочу восстановить чувство дистанции со снайперской винтовкой",
	 "Want to regain my feel for AWP distances"
	],
	"npc_0308": [
	 "Хочу использовать опыт в разменах и командном чтении карты",
	 "Want to use experience in trades and team map reads"
	],
	"npc_0309": [
	 "Хочу собрать дисциплинированную команду и бороться за раунды",
	 "Want a disciplined team that fights for rounds"
	],
	"npc_0311": [
	 "Хочу меньше лишнего риска в поздних раундах",
	 "Want less unnecessary risk in late rounds"
	],
	"npc_0312": [
	 "Хочу вернуть надёжность с AWP в длинных сериях",
	 "Want reliable AWP play in long series again"
	],
	"npc_0313": [
	 "Хочу снова получать удовольствие от быстрых снайперских решений",
	 "Want to enjoy fast AWP decisions again"
	],
	"npc_0314": [
	 "Хочу оставаться полезным в разных ролях и ситуациях",
	 "Want to remain useful across roles and situations"
	],
	"npc_0315": [
	 "Хочу выигрывать за счёт информации и нестандартных решений",
	 "Want to win through information and creative decisions"
	],
	"npc_0316": [
	 "Хочу оставаться гибким и уверенным на разных картах",
	 "Want to stay flexible and confident across maps"
	],
	"npc_0317": [
	 "Хочу спокойно дожимать сложные раунды",
	 "Want to close difficult rounds calmly"
	],
	"npc_0318": [
	 "Хочу поддерживать команду и не терять удовольствие от CS",
	 "Want to support the team and keep enjoying CS"
	],
	"npc_0319": [
	 "Хочу возвращать точность первого выстрела",
	 "Want to regain first-shot precision"
	],
	"npc_0320": [
	 "Хочу найти роль, в которой мой опыт даёт максимум пользы",
	 "Want a role where my experience contributes most"
	],
	"npc_0321": [
	 "Хочу читать соперника и уверенно играть концовки",
	 "Want to read opponents and play late rounds confidently"
	],
	"npc_0779": [
	 "Хочу снова быть надёжной опорой команды",
	 "Want to be a reliable pillar for the team again"
	],
	"npc_900131": [
	 "Хочу собирать раунды через чтение соперника и координацию",
	 "Want to build rounds through opponent reads and coordination"
	],
	"npc_900132": [
	 "Хочу точнее открывать раунды и использовать опыт на Inferno",
	 "Want cleaner opening fights and to use my Inferno experience"
	],
	"npc_900133": [
	 "Хочу выстроить дисциплину и понятные позиционные решения",
	 "Want to build discipline and clear positioning decisions"
	],
	"npc_900134": [
	 "Хочу лучше реализовывать поздние обходы и клатчи",
	 "Want to convert late flanks and clutches better"
	],
	"npc_900135": [
	 "Хочу быть полезным в разных ролях и закрывать пробелы состава",
	 "Want to contribute across roles and fill roster gaps"
	],
	"npc_900136": [
	 "Хочу надёжно держать точку и контролировать спрей",
	 "Want reliable site holds and spray control"
	],
	"npc_900137": [
	 "Хочу сохранять выдержку и точность в решающих раундах",
	 "Want composure and precision in deciding rounds"
	],
	"npc_900138": [
	 "Хочу использовать гибкость между винтовками и AWP",
	 "Want to use flexibility between rifles and AWP"
	],
	"npc_900140": [
	 "Хочу превращать опыт в размены и решения в поздних раундах",
	 "Want experience to translate into trades and late-round decisions"
	],
	"npc_900030": [
	 "Цель — собрать медийную пятёрку и выиграть LAN",
	 "Goal: assemble a media five and win a LAN"
	],
	"npc_900031": [
	 "Цель — закрепить место основного снайпера в постоянном стаке",
	 "Goal: secure the main AWP role in a regular stack"
	],
	"npc_900032": [
	 "Цель — сохранять концентрацию под вниманием зрителей",
	 "Goal: stay focused under audience attention"
	],
	"npc_900033": [
	 "Цель — создать узнаваемый состав для медийных турниров",
	 "Goal: build a recognizable media tournament roster"
	],
	"npc_900034": [
	 "Цель — поднять стабильность игры на нескольких картах",
	 "Goal: improve consistency across several maps"
	],
	"npc_900035": [
	 "Цель — перенести опыт командных решений в Counter-Strike",
	 "Goal: bring team decision-making experience to Counter-Strike"
	],
	"npc_900036": [
	 "Цель — совмещать быстрые решения с терпением в поздних раундах",
	 "Goal: combine quick decisions with late-round patience"
	],
	"npc_900037": [
	 "Цель — стать незаменимым напарником постоянного дуо",
	 "Goal: become a reliable regular duo partner"
	],
	"npc_900038": [
	 "Цель — выиграть длинную серию матчей без смены роли",
	 "Goal: win a long series without switching roles"
	],
	"npc_900039": [
	 "Цель — добиться стабильности снайперских дуэлей",
	 "Goal: build consistent AWP duels"
	],
	"npc_900040": [
	 "Цель — сформировать дружный микс и вывести его на турнир",
	 "Goal: form a friendly mix and take it to a tournament"
	],
	"npc_900041": [
	 "Цель — наработать надёжную игру на CT",
	 "Goal: develop reliable CT play"
	],
	"npc_900042": [
	 "Цель — набрать соревновательный опыт вне шоу-матчей",
	 "Goal: gain competitive experience beyond showmatches"
	],
	"npc_900043": [
	 "Цель — построить репутацию через размены и полезные гранаты",
	 "Goal: build a reputation through trades and useful utility"
	],
	"npc_900044": [
	 "Цель — найти постоянную позицию на каждой карте",
	 "Goal: find a regular position on every map"
	],
	"npc_900045": [
	 "Цель — собрать пати для вечерних каток",
	 "Goal: find a party for evening games"
	],
	"npc_900046": [
	 "Цель — подготовить команду к следующему медийному кубку",
	 "Goal: prepare the team for the next media cup"
	],
	"npc_900047": [
	 "Цель — улучшить первые дуэли без чрезмерного риска",
	 "Goal: improve opening fights without excessive risk"
	],
	"npc_900048": [
	 "Цель — научиться выигрывать экономные раунды со снайперской винтовкой",
	 "Goal: learn to win low-buy rounds with an AWP"
	],
	"npc_900049": [
	 "Цель — пройти путь от любительского стака к стабильной пятёрке",
	 "Goal: build an amateur stack into a stable five"
	],
	"npc_900050": [
	 "Цель — отработать взаимодействие с энтри и сократить лишние смерти",
	 "Goal: improve entry coordination and reduce unnecessary deaths"
	],
	"npc_900051": [
	 "Цель — повторять удачные выходы в разных матчах",
	 "Goal: repeat effective entries across games"
	],
	"npc_900052": [
	 "Цель — расширить пул карт и уверенно играть на выезде",
	 "Goal: expand the map pool and play confidently away"
	],
	"npc_900053": [
	 "Цель — доказать ценность своей игры против сильных лобби",
	 "Goal: prove my value in strong lobbies"
	],
	"npc_900054": [
	 "Цель — стать специалистом по полезной игре в меньшинстве",
	 "Goal: become useful in disadvantaged rounds"
	],
	"npc_900055": [
	 "Цель — освоить тайминги и выйти на устойчивый уровень FACEIT",
	 "Goal: learn timings and reach a consistent FACEIT level"
	],
	"npc_900056": [
	 "Цель — найти баланс между развлекательной и соревновательной игрой",
	 "Goal: balance entertainment and competition"
	],
	"npc_900057": [
	 "Цель — постепенно освоить гранаты и коммуникацию",
	 "Goal: gradually improve utility and communication"
	],
	"npc_900058": [
	 "Цель — подготовить универсальный набор позиций для медийных игр",
	 "Goal: develop versatile positions for media games"
	],
	"npc_900059": [
	 "Цель — сформировать круг напарников и поднять рейтинг",
	 "Goal: build a circle of teammates and climb the rating"
	],
	"npc_900060": [
	 "Цель — возглавить молодой дисциплинированный микс",
	 "Goal: lead a young disciplined mix"
	],
	"npc_900061": [
	 "Цель — передать опыт чтения карты и вернуть стабильность с AWP",
	 "Goal: pass on map-reading experience and regain AWP consistency"
	],
	"npc_900062": [
	 "Цель — проверить опыт капитана против нового поколения",
	 "Goal: test captaincy experience against the new generation"
	],
	"npc_900063": [
	 "Цель — воссоздать чувство дистанции в новой версии игры",
	 "Goal: rebuild distance awareness in the new game"
	],
	"npc_900064": [
	 "Цель — найти стабильное место в составе без гонки за статистикой",
	 "Goal: find a stable role without chasing stats"
	],
	"npc_900065": [
	 "Цель — усилить команду за счёт разменов и позиционной игры",
	 "Goal: strengthen a team through trades and positioning"
	],
	"npc_900066": [
	 "Цель — вернуться к любительским LAN и проверить себя",
	 "Goal: return to amateur LANs and test myself"
	],
	"npc_900067": [
	 "Цель — освоить новые углы и не полагаться на старые привычки",
	 "Goal: learn new angles instead of relying on old habits"
	],
	"npc_900068": [
	 "Цель — научиться навязывать темп молодым соперникам",
	 "Goal: learn to set the pace against younger opponents"
	],
	"npc_900069": [
	 "Цель — создать тактическую систему для игроков с разным опытом",
	 "Goal: build a tactical system for players with mixed experience"
	],
	"npc_900070": [
	 "Цель — доказать, что позиция компенсирует потерю скорости",
	 "Goal: show how positioning can offset slower play"
	],
	"npc_900071": [
	 "Цель — подготовить надёжные выходы под современный тайминг",
	 "Goal: prepare reliable entries for modern timings"
	],
	"npc_900072": [
	 "Цель — вырастить состав, принимающий решения как единое целое",
	 "Goal: develop a roster that makes decisions as one"
	],
	"npc_900073": [
	 "Хочу, чтобы команда умела перестраиваться по ходу матча",
	 "Goal: bring coaching logic into personal practice"
	],
	"npc_900074": [
	 "Цель — вернуть уверенность в индивидуальных дуэлях",
	 "Goal: regain confidence in individual fights"
	],
	"npc_900075": [
	 "Цель — создать систему снайперских позиций на новом пуле карт",
	 "Goal: build an AWP positioning system for the new map pool"
	],
	"npc_900076": [
	 "Цель — объединить опыт старой сцены с гранатами CS2",
	 "Goal: combine old-school experience with CS2 utility"
	],
	"npc_900077": [
	 "Цель — проверить влияние подготовки на исход равных матчей",
	 "Goal: test how preparation affects close matches"
	],
	"npc_900078": [
	 "Цель — показать молодым снайперам ценность терпения",
	 "Goal: show young AWPers the value of patience"
	],
	"npc_900079": [
	 "Цель — вернуть соревновательную стабильность и стать опорой состава",
	 "Goal: regain competitive consistency and become a roster pillar"
	]
}
const RESEARCH := {
	"npc_0036": [
	 "COMPETITIVE",
	 "https://www.hltv.org/news/42439",
	 [
	  "Хочу ставить новые командные рекорды, а не жить старыми победами",
	  "Want new team records rather than living on old wins"
	 ],
	 [
	  "Кайф от победы, но новую мотивацию надо найти уже сейчас",
	  "Love the win, but we need fresh motivation now"
	 ],
	 [
	  "Нужно вернуть командный ритм, а не оправдываться",
	  "Need to restore team rhythm, not make excuses"
	 ]
	],
	"npc_0310": [
	 "LOYAL",
	 "https://www.hltv.org/news/44414",
	 [
	  "Хочу приносить пользу молодым игрокам и делиться опытом",
	  "Want to help young players and share experience"
	 ],
	 [
	  "Горжусь тем, как команда выросла",
	  "Proud of how the team has grown"
	 ],
	 [
	  "Моя задача — помочь ребятам найти путь вперёд",
	  "My job is to help the guys find a way forward"
	 ]
	],
	"npc_0042": [
	 "ANALYTICAL",
	 "https://www.hltv.org/news/41253",
	 [
	  "Хочу системно адаптироваться к требованиям состава",
	  "Want to adapt systematically to the roster's needs"
	 ],
	 [
	  "Хочу сделать этот уровень нашей нормой",
	  "Want this level to become our standard"
	 ],
	 [
	  "Нужна конкретная работа над повторяющимися ошибками",
	  "Need concrete work on recurring mistakes"
	 ]
	],
	"npc_0025": [
	 "CALM",
	 "https://www.hltv.org/news/36261",
	 [
	  "Хочу играть с умом и находить комфортные моменты",
	  "Want to play smart and find comfortable opportunities"
	 ],
	 [
	  "Хороший результат всей команды, сохраняем скромность",
	  "Good result for the whole team, stay humble"
	 ],
	 [
	  "Нужно сосредоточиться на своей игре",
	  "Need to focus on our own play"
	 ]
	],
	"npc_0998": [
	 "AMBITIOUS",
	 "https://www.hltv.org/news/45612",
	 [
	  "Хочу добавить дисциплину к механике и стать стабильнее",
	  "Want to add discipline to my mechanics and become more consistent"
	 ],
	 [
	  "Приятно увидеть отдачу от работы, но нужно расти дальше",
	  "Nice to see the work pay off, still need to grow"
	 ],
	 [
	  "Нужно принимать более умные решения в сложных раундах",
	  "Need smarter decisions in tough rounds"
	 ]
	],
	"npc_0342": [
	 "CALM",
	 "https://www.hltv.org/news/45268",
	 [
	  "Хочу найти удобную роль и приносить команде пользу",
	  "Want a comfortable role and to contribute to the team"
	 ],
	 [
	  "Рад за ребят, спокойнее готовимся дальше",
	  "Happy for the guys, prepare calmly for what's next"
	 ],
	 [
	  "Разберём, где не смогли реализовать свои роли",
	  "Review where our roles didn't work out"
	 ]
	],
	"npc_0041": [
	 "ANALYTICAL",
	 "https://www.hltv.org/news/42497",
	 [
	  "Хочу чаще делать разницу в важных раундах",
	  "Want to make the difference in important rounds more often"
	 ],
	 [
	  "Результат есть, хочу повторять качество игры",
	  "Result secured, want to repeat the quality of play"
	 ],
	 [
	  "Посмотрю, в каких моментах мог сделать больше",
	  "I'll review where I could have done more"
	 ]
	],
	"npc_0327": [
	 "ANALYTICAL",
	 "https://blast.tv/article/pimp-interview-blast-spring-groups",
	 [
	  "Хочу разбирать игру и применять выводы на практике",
	  "Want to analyze games and apply the findings"
	 ],
	 [
	  "Интересно разобрать, какие решения принесли победу",
	  "Interested in which decisions brought the win"
	 ],
	 [
	  "Пора найти причины результата, а не только смотреть на счёт",
	  "Time to find the causes, not just look at the score"
	 ]
	],
	"npc_900147": [
	 "ANALYTICAL",
	 "https://www.hltv.org/news/41009",
	 [
	  "Хочу развивать интерес к LAN и анализировать качественный CS",
	  "Want to grow interest in LANs and analyze quality CS"
	 ],
	 [
	  "Хорошая игра, есть что разобрать и запомнить",
	  "Good game, plenty to review and remember"
	 ],
	 [
	  "Интересно понять, какие решения изменили исход",
	  "Want to understand which decisions changed the outcome"
	 ]
	],
	"npc_900148": [
	 "CALM",
	 "https://kwtd.gg/games/cs2?section=youtube",
	 [
	  "Хочу делать основы CS понятнее через собственную практику",
	  "Want to make CS fundamentals clearer through my own practice"
	 ],
	 [
	  "Хорошо, когда базовые принципы работают",
	  "Nice when the fundamentals work"
	 ],
	 [
	  "Возвращаюсь к позициям, гранатам и понятным решениям",
	  "Back to positioning, utility and clear decisions"
	 ]
	],
	"npc_900000": [
	 "WARM",
	 "https://t.me/s/wTeamCs?before=3150",
	 [
	  "Хочу собрать сильный стак и поиграть на LAN",
	  "Want a strong stack and some LAN games"
	 ],
	 [
	  "Кайф, что собрались и сыграли вместе",
	  "Feels good to get together and play well"
	 ],
	 [
	  "Обидно, но ещё соберёмся и попробуем",
	  "Hurts, but we'll get together and try again"
	 ]
	],
	"npc_900002": [
	 "IMPULSIVE",
	 "https://t.me/s/wTeamCs?before=3150",
	 [
	  "Хочу вернуть свой лучший AWP и меньше отдавать раунды",
	  "Want my best AWP back and fewer thrown rounds"
	 ],
	 [
	  "Кайф, забрали. Пора выдохнуть",
	  "Feels good, took it. Time to breathe"
	 ],
	 [
	  "Блин, надо возвращать форму",
	  "Damn, need to get my form back"
	 ]
	],
	"npc_900003": [
	 "COMPETITIVE",
	 "https://t.me/s/wTeamCs?before=3150",
	 [
	  "Хочу уверенно играть в сильном стаке и проверять себя на LAN",
	  "Want confident play in a strong stack and to test myself on LAN"
	 ],
	 [
	  "Хороший результат, надо держать уровень",
	  "Good result, need to keep the level"
	 ],
	 [
	  "Нужны более качественные контакты и размены",
	  "Need better fights and trades"
	 ]
	],
	"npc_900010": [
	 "WARM",
	 "https://taverna.gg/cs2/news/buster-i-evelone-sygrayut-na-rofl-streamers-battle-po-cs2-ot-shadowkek/",
	 [
	  "Хочу хороший состав для медийных турниров",
	  "Want a good media tournament roster"
	 ],
	 [
	  "Приятно выиграть вместе с ребятами",
	  "Nice to win with the guys"
	 ],
	 [
	  "Будем собираться и пробовать снова",
	  "We'll get together and try again"
	 ]
	],
	"npc_900011": [
	 "WARM",
	 "https://taverna.gg/cs2/news/buster-i-evelone-sygrayut-na-rofl-streamers-battle-po-cs2-ot-shadowkek/",
	 [
	  "Хочу интересные медийные матчи и сильные составы",
	  "Want interesting media games and strong rosters"
	 ],
	 [
	  "Классный момент для команды и зрителей",
	  "Great moment for the team and viewers"
	 ],
	 [
	  "Нужно сделать следующую игру интереснее и сильнее",
	  "Need a more interesting and stronger next game"
	 ]
	],
	"npc_900012": [
	 "ANALYTICAL",
	 "https://taverna.gg/cs2/news/buster-i-evelone-sygrayut-na-rofl-streamers-battle-po-cs2-ot-shadowkek/",
	 [
	  "Хочу больше интересных шоу-матчей и хороших командных историй",
	  "Want more interesting showmatches and team stories"
	 ],
	 [
	  "Такие игры хочется запомнить",
	  "Games like this are worth remembering"
	 ],
	 [
	  "Есть что обсуждать и улучшать к следующему матчу",
	  "Plenty to discuss and improve before the next game"
	 ]
	],
	"npc_900018": [
	 "IMPULSIVE",
	 "https://taverna.gg/cs2/news/buster-i-evelone-sygrayut-na-rofl-streamers-battle-po-cs2-ot-shadowkek/",
	 [
	  "Хочу держать темп даже после плохого начала",
	  "Want to keep tempo even after a rough start"
	 ],
	 [
	  "Кайф, наконец хороший результат",
	  "Feels great, finally a good result"
	 ],
	 [
	  "Пора остыть и возвращаться к игре",
	  "Time to cool down and get back to playing"
	 ]
	]
}
const ROLE_FOCUS := {
	"AWP": [
	 [
	  "точнее выбирать углы с AWP",
	  "choose AWP angles more accurately"
	 ],
	 [
	  "лучше читать пик соперника",
	  "read enemy peeks better"
	 ],
	 [
	  "сохранять хладнокровие с AWP",
	  "stay composed with the AWP"
	 ],
	 [
	  "увереннее менять снайперскую позицию",
	  "switch AWP positions confidently"
	 ],
	 [
	  "работать над первым выстрелом",
	  "work on the first shot"
	 ],
	 [
	  "меньше отдавать винтовку после контакта",
	  "lose the rifle less often after contact"
	 ],
	 [
	  "стабильнее играть с ограниченной экономикой",
	  "play more consistently on limited economy"
	 ],
	 [
	  "лучше чувствовать снайперские тайминги",
	  "read AWP timings better"
	 ]
	],
	"IGL": [
	 [
	  "упрощать сложные коллы",
	  "simplify complex calls"
	 ],
	 [
	  "выстраивать структуру раундов",
	  "build round structure"
	 ],
	 [
	  "лучше читать экономику соперника",
	  "read opponent economy better"
	 ],
	 [
	  "поддерживать дисциплину состава",
	  "maintain roster discipline"
	 ],
	 [
	  "слышать обратную связь тиммейтов",
	  "listen to teammate feedback"
	 ],
	 [
	  "находить решения в середине раунда",
	  "find mid-round solutions"
	 ],
	 [
	  "развивать адаптацию к сопернику",
	  "improve adaptation to opponents"
	 ],
	 [
	  "делать подготовку полезнее",
	  "make preparation more useful"
	 ]
	],
	"ENTRY": [
	 [
	  "выбирать более чистые первые контакты",
	  "choose cleaner opening fights"
	 ],
	 [
	  "синхронизировать выходы с разменами",
	  "synchronize entries with trades"
	 ],
	 [
	  "сохранять темп без лишнего риска",
	  "maintain tempo without unnecessary risk"
	 ],
	 [
	  "лучше читать защитные позиции",
	  "read defensive positions better"
	 ],
	 [
	  "создавать пространство для напарников",
	  "create space for teammates"
	 ],
	 [
	  "точнее выбирать момент выхода",
	  "time entries more accurately"
	 ],
	 [
	  "работать над движением в контактах",
	  "work on movement during fights"
	 ],
	 [
	  "сильнее открывать сложные раунды",
	  "open difficult rounds more effectively"
	 ]
	],
	"SUPPORT": [
	 [
	  "делать размены надёжнее",
	  "make trades more reliable"
	 ],
	 [
	  "давать более полезную информацию",
	  "give more useful information"
	 ],
	 [
	  "работать над таймингами гранат",
	  "work on utility timings"
	 ],
	 [
	  "лучше прикрывать напарников",
	  "cover teammates better"
	 ],
	 [
	  "сохранять полезность в меньшинстве",
	  "stay useful when outnumbered"
	 ],
	 [
	  "упрощать командные выходы",
	  "simplify team executes"
	 ],
	 [
	  "согласовывать флешки с первыми контактами",
	  "coordinate flashes with opening fights"
	 ],
	 [
	  "играть на пользу команды в сложных раундах",
	  "help the team in difficult rounds"
	 ]
	],
	"RIFLER": [
	 [
	  "точнее выбирать дистанцию контакта",
	  "choose fight distances more accurately"
	 ],
	 [
	  "стабильнее реализовывать размены",
	  "trade more consistently"
	 ],
	 [
	  "контролировать спрей под давлением",
	  "control spray under pressure"
	 ],
	 [
	  "работать над прицелом и движением",
	  "work on crosshair placement and movement"
	 ],
	 [
	  "лучше чувствовать поздние тайминги",
	  "read late timings better"
	 ],
	 [
	  "надёжнее держать свои позиции",
	  "hold positions more reliably"
	 ],
	 [
	  "расширять пул карт",
	  "expand the map pool"
	 ],
	 [
	  "меньше рисковать в выигрышных ситуациях",
	  "take fewer risks in winning positions"
	 ]
	]
}
const CATEGORY_GOALS := {
	"PRO": [
	 [
	  "Хочу бороться за место на большой сцене",
	  "Want a place on the big stage"
	 ],
	 [
	  "Цель — приносить пользу на длинных сериях",
	  "Goal: contribute in long series"
	 ],
	 [
	  "Хочу стабильную форму на турнирах",
	  "Want consistent tournament form"
	 ],
	 [
	  "Буду стремиться к сильным командным результатам",
	  "Aiming for strong team results"
	 ],
	 [
	  "Хочу выигрывать важные матчи, а не только раунды",
	  "Want to win important matches, not just rounds"
	 ],
	 [
	  "Нужен качественный прогресс на дистанции",
	  "Need meaningful long-term progress"
	 ],
	 [
	  "Хочу заслужить доверие сильного состава",
	  "Want to earn the trust of a strong roster"
	 ],
	 [
	  "Цель — играть лучше под давлением",
	  "Goal: play better under pressure"
	 ]
	],
	"COMPETITIVE": [
	 [
	  "Хочу перейти от рейтинговых игр к серьёзным соревнованиям",
	  "Want to move from ranked games to serious competition"
	 ],
	 [
	  "Буду доказывать уровень в сильных лобби",
	  "Want to prove my level in tough lobbies"
	 ],
	 [
	  "Цель — заслужить шанс в составе",
	  "Goal: earn a roster opportunity"
	 ],
	 [
	  "Хочу стабильно играть против разных соперников",
	  "Want consistent play against varied opponents"
	 ],
	 [
	  "Нужна длинная дистанция хороших матчей",
	  "Need a long run of good games"
	 ],
	 [
	  "Хочу расти через практику, а не слова",
	  "Want to grow through practice, not words"
	 ],
	 [
	  "Цель — перейти на следующий уровень",
	  "Goal: reach the next level"
	 ],
	 [
	  "Буду искать свой стиль в соревнованиях",
	  "Looking for my competitive style"
	 ]
	],
	"VETERAN": [
	 [
	  "Хочу использовать опыт вместо лишней спешки",
	  "Want to use experience instead of rushing"
	 ],
	 [
	  "Хочу адаптировать привычки к современному CS",
	  "Want to adapt old habits to modern CS"
	 ],
	 [
	  "Цель — быть полезным в новой главе карьеры",
	  "Goal: contribute in a new career chapter"
	 ],
	 [
	  "Хочу выигрывать умными решениями",
	  "Want to win through smart decisions"
	 ],
	 [
	  "Пусть опыт работает на команду",
	  "Want my experience to benefit the team"
	 ],
	 [
	  "Хочу проверить себя против нового поколения",
	  "Want to test myself against the new generation"
	 ],
	 [
	  "Цель — надёжность вместо погони за цифрами",
	  "Goal: reliability rather than chasing numbers"
	 ],
	 [
	  "Хочу сохранить удовольствие от соревновательной игры",
	  "Want to keep enjoying competition"
	 ]
	],
	"STREAMER": [
	 [
	  "Хочу интересные игры, в которых есть чему учиться",
	  "Want interesting games with something to learn"
	 ],
	 [
	  "Цель — хороший стак и сильные командные раунды",
	  "Goal: a good stack and strong team rounds"
	 ],
	 [
	  "Хочу совмещать удовольствие от игры с прогрессом",
	  "Want to balance enjoyment and progress"
	 ],
	 [
	  "Хочу чаще радовать зрителей качественной игрой",
	  "Want to entertain viewers with quality play"
	 ],
	 [
	  "Не хочу терять дружескую атмосферу в сложных матчах",
	  "Don't want to lose a friendly atmosphere in tough matches"
	 ],
	 [
	  "Хочу проверять себя в разных форматах игры",
	  "Want to test myself in different formats"
	 ],
	 [
	  "Цель — меньше суеты и больше полезной игры",
	  "Goal: less chaos, more useful play"
	 ],
	 [
	  "Хочу найти напарников, с которыми приятно расти",
	  "Want teammates who make progress enjoyable"
	 ]
	]
}
const REACTIONS := {
	"WIN": [
	 [
	  "Хочу закрепить этот результат",
	  "Want to build on this result"
	 ],
	 [
	  "Следующая цель уже впереди",
	  "Next goal is ahead"
	 ],
	 [
	  "Спасибо за поддержку, пора выдохнуть",
	  "Thanks for the support, time to breathe"
	 ],
	 [
	  "Победа не отменяет дальнейшую работу",
	  "Winning doesn't end the work"
	 ],
	 [
	  "Приятно, когда усилия дают результат",
	  "Nice when effort pays off"
	 ],
	 [
	  "Пора сохранить этот уровень",
	  "Time to maintain this level"
	 ],
	 [
	  "Рад за всех, кто помог",
	  "Happy for everyone who helped"
	 ],
	 [
	  "Хочу ещё раз почувствовать этот момент",
	  "Want to experience this again"
	 ]
	],
	"LOSS": [
	 [
	  "Нужно спокойно разобрать ошибки",
	  "Need a calm review of mistakes"
	 ],
	 [
	  "Не хочу останавливаться на этом результате",
	  "Don't want to stop at this result"
	 ],
	 [
	  "Хочу вернуться сильнее",
	  "Want to return stronger"
	 ],
	 [
	  "Извините, что не дожали",
	  "Sorry we fell short"
	 ],
	 [
	  "Буду искать решение, а не оправдания",
	  "Looking for solutions, not excuses"
	 ],
	 [
	  "Пора поменять подход к подготовке",
	  "Time to rethink preparation"
	 ],
	 [
	  "Следующий шанс надо использовать лучше",
	  "Need to use the next chance better"
	 ],
	 [
	  "Нужно вернуть уверенность",
	  "Need to regain confidence"
	 ]
	],
	"MVP": [
	 [
	  "Хочу, чтобы личный результат помогал составу",
	  "Want individual results to help the roster"
	 ],
	 [
	  "Надо подтвердить этот уровень на дистанции",
	  "Need to prove this level over time"
	 ],
	 [
	  "Ценю поддержку, продолжу работать",
	  "Appreciate the support, will keep working"
	 ],
	 [
	  "Хочу повторить качество игры",
	  "Want to repeat this quality of play"
	 ]
	],
	"TOP": [
	 [
	  "Хочу поднять планку ещё выше",
	  "Want to raise the bar further"
	 ],
	 [
	  "Цель — подтверждать уровень каждый сезон",
	  "Goal: confirm my level every season"
	 ],
	 [
	  "Спасибо тем, кто поддерживал",
	  "Thanks to everyone who supported me"
	 ],
	 [
	  "Новый год — новые цели",
	  "New year, new goals"
	 ]
	],
	"TEAM": [
	 [
	  "Хочу найти своё место в системе",
	  "Want to find my place in the system"
	 ],
	 [
	  "Пора выстроить взаимодействие",
	  "Time to build coordination"
	 ],
	 [
	  "Хочу заслужить доверие напарников",
	  "Want to earn teammates' trust"
	 ],
	 [
	  "Начинаю с работы над своей ролью",
	  "Starting with work on my role"
	 ]
	],
	"FREE": [
	 [
	  "Буду искать подходящую возможность",
	  "Looking for the right opportunity"
	 ],
	 [
	  "Хочу подготовиться к следующей главе",
	  "Want to prepare for the next chapter"
	 ],
	 [
	  "Пока сосредоточусь на личном прогрессе",
	  "Focusing on personal progress for now"
	 ],
	 [
	  "Не хочу торопить выбор",
	  "Don't want to rush the choice"
	 ]
	]
}

# Explicit permanent allocations, unique within catalog category and role.
# Do not renumber old identities if a future roster expansion adds players.
const PRO_SIGNATURES := {
	"npc_0004": 511,
	"npc_0005": 74,
	"npc_0006": 245,
	"npc_0007": 392,
	"npc_0008": 195,
	"npc_0009": 350,
	"npc_0010": 468,
	"npc_0013": 219,
	"npc_0014": 152,
	"npc_0015": 389,
	"npc_0016": 346,
	"npc_0017": 271,
	"npc_0018": 268,
	"npc_0019": 73,
	"npc_0020": 137,
	"npc_0021": 332,
	"npc_0022": 403,
	"npc_0023": 238,
	"npc_0024": 477,
	"npc_0025": 496,
	"npc_0026": 103,
	"npc_0027": 434,
	"npc_0028": 497,
	"npc_0029": 20,
	"npc_0030": 194,
	"npc_0031": 55,
	"npc_0032": 256,
	"npc_0033": 301,
	"npc_0034": 254,
	"npc_0035": 227,
	"npc_0036": 284,
	"npc_0037": 217,
	"npc_0038": 362,
	"npc_0039": 31,
	"npc_0040": 471,
	"npc_0041": 98,
	"npc_0042": 77,
	"npc_0044": 3,
	"npc_0045": 158,
	"npc_0046": 249,
	"npc_0047": 316,
	"npc_0048": 319,
	"npc_0049": 394,
	"npc_0050": 240,
	"npc_0051": 221,
	"npc_0052": 178,
	"npc_0053": 359,
	"npc_0054": 76,
	"npc_0055": 393,
	"npc_0056": 494,
	"npc_0057": 147,
	"npc_0058": 472,
	"npc_0059": 453,
	"npc_0060": 85,
	"npc_0061": 488,
	"npc_0062": 223,
	"npc_0063": 42,
	"npc_0064": 193,
	"npc_0065": 164,
	"npc_0066": 235,
	"npc_0067": 102,
	"npc_0068": 237,
	"npc_0069": 192,
	"npc_0070": 142,
	"npc_0071": 307,
	"npc_0072": 364,
	"npc_0073": 297,
	"npc_0074": 82,
	"npc_0075": 135,
	"npc_0076": 272,
	"npc_0077": 125,
	"npc_0078": 438,
	"npc_0079": 187,
	"npc_0080": 483,
	"npc_0081": 510,
	"npc_0082": 473,
	"npc_0083": 28,
	"npc_0084": 311,
	"npc_0085": 450,
	"npc_0086": 45,
	"npc_0087": 0,
	"npc_0088": 43,
	"npc_0089": 422,
	"npc_0090": 172,
	"npc_0091": 105,
	"npc_0092": 206,
	"npc_0093": 371,
	"npc_0094": 336,
	"npc_0095": 445,
	"npc_0096": 402,
	"npc_0097": 455,
	"npc_0098": 500,
	"npc_0099": 337,
	"npc_0100": 350,
	"npc_0101": 195,
	"npc_0102": 508,
	"npc_0103": 441,
	"npc_0104": 290,
	"npc_0105": 407,
	"npc_0106": 96,
	"npc_0107": 269,
	"npc_0108": 390,
	"npc_0109": 395,
	"npc_0110": 37,
	"npc_0111": 312,
	"npc_0112": 47,
	"npc_0113": 122,
	"npc_0114": 465,
	"npc_0115": 116,
	"npc_0116": 379,
	"npc_0117": 374,
	"npc_0118": 61,
	"npc_0119": 464,
	"npc_0120": 192,
	"npc_0121": 237,
	"npc_0122": 130,
	"npc_0123": 503,
	"npc_0124": 220,
	"npc_0125": 153,
	"npc_0126": 446,
	"npc_0127": 419,
	"npc_0128": 488,
	"npc_0129": 85,
	"npc_0130": 295,
	"npc_0131": 114,
	"npc_0132": 413,
	"npc_0133": 176,
	"npc_0134": 83,
	"npc_0135": 174,
	"npc_0136": 74,
	"npc_0137": 268,
	"npc_0138": 271,
	"npc_0139": 346,
	"npc_0140": 338,
	"npc_0141": 391,
	"npc_0142": 16,
	"npc_0143": 381,
	"npc_0144": 398,
	"npc_0145": 51,
	"npc_0146": 108,
	"npc_0147": 41,
	"npc_0148": 186,
	"npc_0149": 111,
	"npc_0150": 409,
	"npc_0151": 476,
	"npc_0152": 163,
	"npc_0153": 190,
	"npc_0154": 493,
	"npc_0155": 448,
	"npc_0156": 247,
	"npc_0157": 386,
	"npc_0158": 449,
	"npc_0159": 420,
	"npc_0160": 356,
	"npc_0161": 385,
	"npc_0162": 38,
	"npc_0163": 171,
	"npc_0164": 168,
	"npc_0165": 277,
	"npc_0166": 234,
	"npc_0167": 415,
	"npc_0168": 156,
	"npc_0169": 89,
	"npc_0170": 411,
	"npc_0171": 22,
	"npc_0172": 369,
	"npc_0173": 404,
	"npc_0174": 207,
	"npc_0175": 26,
	"npc_0176": 69,
	"npc_0177": 88,
	"npc_0178": 275,
	"npc_0179": 110,
	"npc_0180": 118,
	"npc_0181": 123,
	"npc_0182": 372,
	"npc_0183": 209,
	"npc_0184": 378,
	"npc_0185": 303,
	"npc_0186": 56,
	"npc_0187": 293,
	"npc_0188": 78,
	"npc_0189": 243,
	"npc_0190": 221,
	"npc_0191": 240,
	"npc_0192": 359,
	"npc_0193": 179,
	"npc_0194": 393,
	"npc_0195": 77,
	"npc_0196": 147,
	"npc_0197": 494,
	"npc_0198": 454,
	"npc_0199": 472,
	"npc_0200": 401,
	"npc_0201": 308,
	"npc_0202": 59,
	"npc_0203": 310,
	"npc_0204": 485,
	"npc_0205": 504,
	"npc_0206": 239,
	"npc_0207": 314,
	"npc_0208": 169,
	"npc_0209": 236,
	"npc_0210": 266,
	"npc_0211": 191,
	"npc_0212": 72,
	"npc_0213": 181,
	"npc_0214": 326,
	"npc_0215": 75,
	"npc_0216": 4,
	"npc_0217": 417,
	"npc_0218": 482,
	"npc_0219": 343,
	"npc_0220": 19,
	"npc_0221": 366,
	"npc_0222": 265,
	"npc_0223": 460,
	"npc_0224": 231,
	"npc_0225": 50,
	"npc_0226": 93,
	"npc_0227": 112,
	"npc_0228": 155,
	"npc_0229": 278,
	"npc_0230": 412,
	"npc_0231": 345,
	"npc_0232": 382,
	"npc_0233": 355,
	"npc_0234": 384,
	"npc_0235": 429,
	"npc_0236": 322,
	"npc_0237": 183,
	"npc_0238": 100,
	"npc_0239": 129,
	"npc_0240": 317,
	"npc_0241": 208,
	"npc_0242": 327,
	"npc_0243": 274,
	"npc_0244": 489,
	"npc_0245": 44,
	"npc_0246": 243,
	"npc_0247": 78,
	"npc_0248": 293,
	"npc_0249": 56,
	"npc_0250": 214,
	"npc_0251": 347,
	"npc_0252": 84,
	"npc_0253": 305,
	"npc_0254": 474,
	"npc_0255": 399,
	"npc_0256": 280,
	"npc_0257": 5,
	"npc_0258": 302,
	"npc_0259": 211,
	"npc_0260": 351,
	"npc_0261": 170,
	"npc_0262": 213,
	"npc_0263": 104,
	"npc_0264": 363,
	"npc_0265": 230,
	"npc_0266": 321,
	"npc_0267": 292,
	"npc_0268": 119,
	"npc_0269": 258,
	"npc_0270": 248,
	"npc_0271": 229,
	"npc_0272": 58,
	"npc_0273": 495,
	"npc_0274": 52,
	"npc_0275": 145,
	"npc_0276": 54,
	"npc_0277": 315,
	"npc_0278": 400,
	"npc_0279": 253,
	"npc_0280": 377,
	"npc_0281": 444,
	"npc_0282": 131,
	"npc_0283": 286,
	"npc_0284": 205,
	"npc_0285": 288,
	"npc_0286": 87,
	"npc_0287": 226,
	"npc_0288": 161,
	"npc_0289": 260,
	"npc_0290": 306,
	"npc_0291": 487,
	"npc_0292": 368,
	"npc_0293": 349,
	"npc_0294": 110,
	"npc_0295": 275,
	"npc_0296": 204,
	"npc_0297": 9,
	"npc_0298": 26,
	"npc_0299": 207,
	"npc_0300": 236,
	"npc_0301": 169,
	"npc_0310": 291,
	"npc_0324": 470,
	"npc_0335": 264,
	"npc_0342": 202,
	"npc_0346": 6,
	"npc_0385": 453,
	"npc_0409": 354,
	"npc_0443": 172,
	"npc_0445": 402,
	"npc_0446": 445,
	"npc_0449": 246,
	"npc_0450": 380,
	"npc_0466": 79,
	"npc_0520": 116,
	"npc_0534": 415,
	"npc_0540": 175,
	"npc_0554": 225,
	"npc_0579": 42,
	"npc_0618": 166,
	"npc_0620": 199,
	"npc_0621": 146,
	"npc_0666": 357,
	"npc_0673": 459,
	"npc_0705": 137,
	"npc_0817": 119,
	"npc_0894": 456,
	"npc_0915": 124,
	"npc_0917": 478,
	"npc_0925": 33,
	"npc_0961": 361,
	"npc_0963": 115,
	"npc_0996": 491,
	"npc_0997": 358,
	"npc_0998": 493,
	"npc_0999": 448
}
const METHODS := [["через разбор своих ошибок","by reviewing my own mistakes"],["через постоянную практику","through consistent practice"],["с упором на дисциплину","with a focus on discipline"],["с вниманием к деталям","with attention to detail"],["через работу над таймингами","by working on timings"],["через осознанную подготовку","through deliberate preparation"],["без погони за красивой статистикой","without chasing flashy stats"],["с упором на качество решений","with a focus on decision quality"]]

static func profile(person: Dictionary) -> Dictionary:
	var id := str(person.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return {}
	# New generations are fictional even when a handle matches a public figure.
	if person.has("debut_day") and not Lore.REFERENCE.has(id) and Expansion.lookup(id).is_empty() and Streamers.lookup_profile(id).is_empty(): return {}
	var record := Expansion.lookup(id)
	if not record.is_empty():
		var category := str(record.get("category",""))
		if CATEGORY_GOALS.has(category): return {"id":id,"name":record["name"],"role":record.get("role","RIFLER"),"category":category,"source":record.get("source","")}
		return {}
	var base := Streamers.lookup_profile(id)
	if not base.is_empty(): return {"id":id,"name":base["name"],"role":base.get("role","RIFLER"),"category":"STREAMER","source":base.get("source","")}
	if not Lore.REFERENCE.has(id): return {}
	var row: Array=Lore.REFERENCE[id]
	if not CATEGORY_GOALS.has(row[3]): return {}
	return {"id":id,"name":row[0],"role":row[4],"category":row[3],"source":row[2]}

static func _role(person: Dictionary,record: Dictionary) -> String:
	var role := str(person.get("role",person.get("preferred_role",record.get("role","RIFLER")))).to_upper()
	if role=="AWPER": role="AWP"
	return role if ROLE_FOCUS.has(role) else str(record.get("role","RIFLER"))

static func style(person: Dictionary,fallback: String) -> String:
	var record := profile(person)
	var row: Array=RESEARCH.get(str(record.get("id","")),[])
	return str(row[0]) if not row.is_empty() else fallback

static func phrase(person: Dictionary,topic: String,seed: int,language: String) -> String:
	var record := profile(person)
	if record.is_empty(): return ""
	var id: String=record["id"]
	var lang := 0 if language=="ru" else 1
	var signature := (id+"/link-profile-focus-v2").hash()
	var authored: Array=RESEARCH.get(id,[])
	# Preserve specific researched themes, but alternate with role and career
	# goals so an individual does not repeat one catchphrase every week.
	if not authored.is_empty() and posmod(seed,3)!=2:
		var group := 3 if topic=="WIN" else 4 if topic=="LOSS" else 2
		return str(authored[group][lang])
	if REACTIONS.has(topic) and posmod(seed,3)!=0:
		var responses: Array=REACTIONS[topic]
		return str(responses[posmod(signature+seed,responses.size())][lang])
	var goal: Array=GOALS.get(id,[])
	if not goal.is_empty() and posmod(seed,3)==0: return str(goal[lang])
	var role := _role(person,record)
	var pool: Array=ROLE_FOCUS.get(role,ROLE_FOCUS["RIFLER"])
	var fixed := int(PRO_SIGNATURES.get(id,-1))
	if fixed>=0:
		# Two stable independent dimensions plus a fixed training approach;
		# rotate weekly between the signature and context-specific reactions.
		var primary: Array=pool[fixed%8]
		var method: Array=METHODS[(fixed>>6)%8]
		var career: Array=CATEGORY_GOALS[record["category"]][(fixed>>3)%8]
		if posmod(seed,4)==0: return str(career[lang])
		if posmod(seed,4) in [1,2]: return ("Хочу " if lang==0 else "Want to ")+str(primary[lang])+" "+str(method[lang])
	var focus: Array=pool[posmod(signature+(seed>>2),pool.size())]
	if posmod(seed,4)!=3:
		return ("Хочу " if lang==0 else "Want to ")+str(focus[lang])
	var category_pool: Array=CATEGORY_GOALS[record["category"]]
	return str(category_pool[posmod((id+"/link-career-goal-v2").hash()+seed,category_pool.size())][lang])
